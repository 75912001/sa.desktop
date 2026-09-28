@tool
class_name MakeWeaponStorage
extends RefCounted

const TRANSACTION_ROOT := "user://make_weapon_transaction"

var last_error := ""
var last_output_sha256 := ""
var last_client_output_sha256 := ""

func save_catalog(
    catalog,
    validator: MakeWeaponValidator,
    assets: MakeWeaponAssetCatalog
) -> Error:
    if catalog == null or validator == null:
        return _fail("武器目录保存组件未初始化.", ERR_UNCONFIGURED)
    if not catalog.is_dirty():
        last_error = ""
        return OK
    if catalog.has_external_change():
        return _fail("武器目录已被外部修改. 请重新加载后再保存.", ERR_FILE_ALREADY_IN_USE)
    var validation_errors := validator.validate_catalog_for_save(catalog, assets)
    if not validation_errors.is_empty():
        return _fail("已发布武器未通过完整校验:\n%s" % "\n".join(validation_errors), ERR_INVALID_DATA)

    var transaction_dir := _new_transaction_dir("save-catalog")
    if transaction_dir.is_empty():
        return _fail("无法创建武器目录保存暂存目录.", ERR_CANT_CREATE)
    var candidates: Array[Dictionary] = []
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        var document = catalog.get_document(weapon_type)
        var rendered = document.render()
        if rendered.has("error"):
            _remove_transaction_dir(transaction_dir)
            return _fail(str(rendered["error"]), ERR_INVALID_DATA)
        var rendered_text := str(rendered["text"])
        var staged_path := transaction_dir.path_join(MakeWeaponSchema.catalog_path(weapon_type).get_file())
        if _write_text(staged_path, rendered_text) != OK:
            _remove_transaction_dir(transaction_dir)
            return ERR_FILE_CANT_WRITE
        var checked := MakeWeaponCatalogDocument.new()
        var load_error := checked.load_file(staged_path, weapon_type)
        if load_error != OK or checked.data != rendered["data"]:
            _remove_transaction_dir(transaction_dir)
            return _fail("暂存武器目录重新解析失败或与候选不一致: %s" % weapon_type, ERR_INVALID_DATA)
        candidates.append({
            "type": weapon_type,
            "staged": staged_path,
            "target": document.file_path,
            "text": rendered_text,
        })
    if catalog.has_external_change():
        _remove_transaction_dir(transaction_dir)
        return _fail("暂存期间武器目录被外部修改, 已取消提交.", ERR_FILE_ALREADY_IN_USE)
    var commit_error := _commit_batch(candidates)
    if commit_error != OK:
        _remove_transaction_dir(transaction_dir)
        return commit_error
    for candidate in candidates:
        var accept_error = catalog.accept_saved(str(candidate["type"]), str(candidate["text"]))
        if accept_error != OK:
            _remove_transaction_dir(transaction_dir)
            return _fail("武器目录提交后接受内存状态失败: %s" % catalog.last_error, accept_error)
    _remove_transaction_dir(transaction_dir)
    last_error = ""
    return OK

func export_runtime(
    catalog,
    validator: MakeWeaponValidator,
    assets: MakeWeaponAssetCatalog,
    renderer: MakeWeaponRuntimeRenderer,
    server_output_directory := "",
    client_output_directory := ""
) -> Error:
    if catalog == null or validator == null or renderer == null:
        return _fail("武器运行配置导出组件未初始化.", ERR_UNCONFIGURED)
    if catalog.is_dirty():
        return _fail("武器目录存在未保存修改. 请先保存RAW再导出.", ERR_BUSY)
    if catalog.has_external_change():
        return _fail("武器目录已被外部修改. 请重新加载后再导出.", ERR_FILE_ALREADY_IN_USE)
    var validation_errors := validator.validate_catalog_for_export(catalog, assets)
    if not validation_errors.is_empty():
        return _fail("武器运行配置导出校验失败:\n%s" % "\n".join(validation_errors), ERR_INVALID_DATA)

    var transaction_dir := _new_transaction_dir("export-runtime")
    if transaction_dir.is_empty():
        return _fail("无法创建武器运行配置导出暂存目录.", ERR_CANT_CREATE)
    var candidates: Array[Dictionary] = []
    var server_texts := PackedStringArray()
    var client_texts := PackedStringArray()
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        var document = catalog.get_document(weapon_type)
        for target in [MakeWeaponRuntimeRenderer.TARGET_SERVER, MakeWeaponRuntimeRenderer.TARGET_CLIENT]:
            var rendered := renderer.render(document, target)
            if rendered.has("error"):
                _remove_transaction_dir(transaction_dir)
                return _fail(str(rendered["error"]), ERR_INVALID_DATA)
            var rendered_text := str(rendered["text"])
            var tag := "%s.%s" % [target, MakeWeaponSchema.WEAPON_TYPE_FILE_SUFFIXES[weapon_type]]
            var staged_path := transaction_dir.path_join("%s.yaml" % tag)
            if _write_text(staged_path, rendered_text) != OK:
                _remove_transaction_dir(transaction_dir)
                return ERR_FILE_CANT_WRITE
            var checked := renderer.parse(FileAccess.get_file_as_string(staged_path), weapon_type)
            if checked.has("error") or checked.get("data") != rendered.get("data"):
                _remove_transaction_dir(transaction_dir)
                return _fail("暂存武器运行配置重新解析失败或与候选不一致: %s/%s" % [target, weapon_type], ERR_INVALID_DATA)
            var output_directory := server_output_directory if target == MakeWeaponRuntimeRenderer.TARGET_SERVER else client_output_directory
            var target_path := ProjectSettings.globalize_path(MakeWeaponSchema.runtime_path(weapon_type, target))
            if not output_directory.is_empty():
                target_path = ProjectSettings.globalize_path(output_directory).path_join(MakeWeaponSchema.runtime_path(weapon_type, target).get_file())
            candidates.append({"staged": staged_path, "target": target_path, "text": rendered_text})
            if target == MakeWeaponRuntimeRenderer.TARGET_SERVER:
                server_texts.append(rendered_text)
            else:
                client_texts.append(rendered_text)
    if catalog.has_external_change():
        _remove_transaction_dir(transaction_dir)
        return _fail("导出暂存期间武器目录被外部修改, 已取消提交.", ERR_FILE_ALREADY_IN_USE)
    var commit_error := _commit_batch(candidates)
    _remove_transaction_dir(transaction_dir)
    if commit_error != OK:
        return commit_error
    last_output_sha256 = "".join(server_texts).sha256_text()
    last_client_output_sha256 = "".join(client_texts).sha256_text()
    last_error = ""
    return OK

# 全部候选先完成解析和校验, 再在一个批次中替换目标; 任一目标失败都会恢复本批次的全部文件.
func _commit_batch(candidates: Array[Dictionary]) -> Error:
    var snapshots: Dictionary = {}
    for candidate in candidates:
        var target := str(candidate["target"])
        var target_directory := target.get_base_dir()
        var make_error := DirAccess.make_dir_recursive_absolute(target_directory)
        if make_error != OK and make_error != ERR_ALREADY_EXISTS:
            return _fail("无法创建目标目录: %s" % target_directory, make_error)
        snapshots[target] = _snapshot_file(target)
    for candidate in candidates:
        var target := str(candidate["target"])
        if not _matches_snapshot(target, snapshots[target] as Dictionary):
            return _fail("提交前目标文件被外部修改, 已取消批次: %s" % target, ERR_FILE_ALREADY_IN_USE)
    var committed: Array[String] = []
    for candidate in candidates:
        var target := str(candidate["target"])
        var commit_error := _replace_target(str(candidate["staged"]), target, str(candidate["text"]))
        if commit_error != OK:
            _restore_snapshot(target, snapshots[target] as Dictionary)
            for committed_target in committed:
                _restore_snapshot(committed_target, snapshots[committed_target] as Dictionary)
            return commit_error
        committed.append(target)
    return OK

func _replace_target(staged_path: String, target_path: String, expected_text: String) -> Error:
    var pending_path := "%s.make_weapon_pending_%d" % [target_path, Time.get_ticks_usec()]
    if FileAccess.file_exists(pending_path):
        return _fail("武器配置候选路径意外存在: %s" % pending_path, ERR_ALREADY_EXISTS)
    var copy_error := DirAccess.copy_absolute(staged_path, pending_path)
    if copy_error != OK:
        return _fail("无法准备武器配置候选文件: %s" % target_path, copy_error)
    if FileAccess.file_exists(target_path) and DirAccess.remove_absolute(target_path) != OK:
        DirAccess.remove_absolute(pending_path)
        return _fail("无法替换武器配置目标文件: %s" % target_path, ERR_FILE_CANT_WRITE)
    var rename_error := DirAccess.rename_absolute(pending_path, target_path)
    if rename_error != OK:
        DirAccess.remove_absolute(pending_path)
        return _fail("无法提交武器配置目标文件: %s" % target_path, rename_error)
    if FileAccess.get_file_as_string(target_path) != expected_text:
        return _fail("武器配置写入后内容校验失败: %s" % target_path, ERR_FILE_CORRUPT)
    return OK

func _snapshot_file(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {"exists": false, "text": "", "fingerprint": ""}
    var text := FileAccess.get_file_as_string(path)
    return {"exists": true, "text": text, "fingerprint": text.sha256_text()}

func _restore_snapshot(path: String, snapshot: Dictionary) -> void:
    if not bool(snapshot.get("exists", false)):
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(path)
        return
    var output := FileAccess.open(path, FileAccess.WRITE)
    if output != null:
        output.store_string(str(snapshot.get("text", "")))
        output.close()

func _matches_snapshot(path: String, snapshot: Dictionary) -> bool:
    var exists_now := FileAccess.file_exists(path)
    if exists_now != bool(snapshot["exists"]):
        return false
    if not exists_now:
        return true
    return FileAccess.get_file_as_string(path).sha256_text() == str(snapshot["fingerprint"])

func _new_transaction_dir(operation: String) -> String:
    var root := ProjectSettings.globalize_path(TRANSACTION_ROOT)
    var path := root.path_join("%s-%d" % [operation, Time.get_ticks_usec()])
    var make_error := DirAccess.make_dir_recursive_absolute(path)
    if make_error != OK and make_error != ERR_ALREADY_EXISTS:
        return ""
    return path

func _remove_transaction_dir(path: String) -> void:
    var root := ProjectSettings.globalize_path(TRANSACTION_ROOT).trim_suffix("/") + "/"
    var normalized := ProjectSettings.globalize_path(path).trim_suffix("/") + "/"
    if not normalized.begins_with(root):
        push_error("拒绝清理武器配置事务根目录以外的路径: %s" % path)
        return
    _remove_tree(normalized.trim_suffix("/"))

func _remove_tree(path: String) -> void:
    var directory := DirAccess.open(path)
    if directory == null:
        return
    directory.list_dir_begin()
    var name := directory.get_next()
    while not name.is_empty():
        var child := path.path_join(name)
        if directory.current_is_dir():
            _remove_tree(child)
        else:
            DirAccess.remove_absolute(child)
        name = directory.get_next()
    directory.list_dir_end()
    DirAccess.remove_absolute(path)

func _write_text(path: String, content: String) -> Error:
    var output := FileAccess.open(path, FileAccess.WRITE)
    if output == null:
        return _fail("无法写入暂存文件: %s" % path, FileAccess.get_open_error())
    output.store_string(content)
    output.close()
    return OK

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
