@tool
class_name MakeSkillSaveTransaction
extends RefCounted

const TRANSACTION_ROOT := "user://make_skill_transaction"

var last_error := ""

func save(
    catalog: MakeSkillCatalogDocument,
    runtime: MakeSkillRuntimeDocument
) -> Error:
    if catalog == null or runtime == null:
        return _fail("技能编辑文档为空.", ERR_UNCONFIGURED)
    if not catalog.is_dirty() and not runtime.is_dirty():
        last_error = ""
        return OK
    if catalog.has_external_change() or runtime.has_external_change():
        return _fail("技能目录或运行配置已被外部修改. 请重新加载后再保存.", ERR_FILE_ALREADY_IN_USE)
    var cross_file_error := _validate_cross_file(catalog, runtime)
    if not cross_file_error.is_empty():
        return _fail(cross_file_error, ERR_INVALID_DATA)

    catalog.refresh_statistics(runtime.get_ids())
    var catalog_render := catalog.render()
    if catalog_render.has("error"):
        return _fail(str(catalog_render["error"]), ERR_INVALID_DATA)
    var runtime_render := runtime.render()
    if runtime_render.has("error"):
        return _fail(str(runtime_render["error"]), ERR_INVALID_DATA)
    var catalog_text := str(catalog_render["text"])
    var runtime_text := str(runtime_render["text"])
    var transaction_dir := _new_transaction_dir()
    if transaction_dir.is_empty():
        return _fail("无法创建技能配置保存暂存目录.", ERR_CANT_CREATE)
    var staged_catalog := transaction_dir.path_join("skill.catalog.yaml")
    var staged_runtime := transaction_dir.path_join("skill.yaml")
    var write_error := _write_text(staged_catalog, catalog_text)
    if write_error == OK:
        write_error = _write_text(staged_runtime, runtime_text)
    if write_error != OK:
        _remove_transaction_dir(transaction_dir)
        return write_error

    var checked_catalog := MakeSkillCatalogDocument.new()
    var checked_runtime := MakeSkillRuntimeDocument.new()
    var load_error := checked_catalog.load_file(staged_catalog)
    if load_error == OK:
        load_error = checked_runtime.load_file(staged_runtime)
    if load_error != OK:
        var detail := checked_catalog.last_error if not checked_catalog.last_error.is_empty() else checked_runtime.last_error
        _remove_transaction_dir(transaction_dir)
        return _fail("暂存技能配置重新解析失败: %s" % detail, ERR_PARSE_ERROR)
    if checked_catalog.data != catalog.data or checked_runtime.data != runtime.data:
        _remove_transaction_dir(transaction_dir)
        return _fail("暂存技能配置重新解析后与内存数据不一致.", ERR_INVALID_DATA)
    if catalog.has_external_change() or runtime.has_external_change():
        _remove_transaction_dir(transaction_dir)
        return _fail("暂存期间技能配置被外部修改, 已取消提交.", ERR_FILE_ALREADY_IN_USE)

    var entries: Array[Dictionary] = []
    if catalog.is_dirty():
        entries.append({"source": staged_catalog, "target": catalog.file_path})
    if runtime.is_dirty():
        entries.append({"source": staged_runtime, "target": runtime.file_path})
    var commit_error := _commit_files(entries, transaction_dir.path_join("backup"))
    if commit_error != OK:
        _remove_transaction_dir(transaction_dir)
        return commit_error
    var accept_error := catalog.accept_saved(catalog_text)
    if accept_error == OK:
        accept_error = runtime.accept_saved(runtime_text)
    _remove_transaction_dir(transaction_dir)
    if accept_error != OK:
        return _fail("提交后接受内存状态失败.", accept_error)
    last_error = ""
    return OK

func _commit_files(entries: Array[Dictionary], backup_dir: String) -> Error:
    var make_error := DirAccess.make_dir_recursive_absolute(backup_dir)
    if make_error != OK and make_error != ERR_ALREADY_EXISTS:
        return _fail("无法创建保存备份目录.", make_error)
    var committed: Array[Dictionary] = []
    for index in range(entries.size()):
        var source := str(entries[index]["source"])
        var target := str(entries[index]["target"])
        var precommit_error := _before_commit_file(index, target)
        if precommit_error != OK:
            _rollback(committed)
            return _fail("提交前检查失败: %s" % target, precommit_error)
        if not FileAccess.file_exists(target):
            _rollback(committed)
            return _fail("保存目标文件不存在: %s" % target, ERR_FILE_NOT_FOUND)
        var backup := backup_dir.path_join(str(index))
        if DirAccess.copy_absolute(target, backup) != OK:
            _rollback(committed)
            return _fail("无法备份待替换文件: %s" % target, ERR_FILE_CANT_WRITE)
        var pending := target + ".make_skill_pending"
        if FileAccess.file_exists(pending):
            DirAccess.remove_absolute(pending)
        var copy_error := DirAccess.copy_absolute(source, pending)
        if copy_error != OK:
            _rollback(committed)
            return _fail("无法准备目标文件: %s" % target, copy_error)
        if DirAccess.remove_absolute(target) != OK:
            DirAccess.remove_absolute(pending)
            _rollback(committed)
            return _fail("无法替换目标文件: %s" % target, ERR_FILE_CANT_WRITE)
        var rename_error := DirAccess.rename_absolute(pending, target)
        if rename_error != OK:
            DirAccess.copy_absolute(backup, target)
            _rollback(committed)
            return _fail("无法提交目标文件: %s" % target, rename_error)
        committed.append({"target": target, "backup": backup})
    return OK

# 生产保存流程不注入额外状态, 测试可在指定文件提交前稳定模拟失败并验证回滚.
func _before_commit_file(_index: int, _target: String) -> Error:
    return OK

func _validate_cross_file(
    catalog: MakeSkillCatalogDocument,
    runtime: MakeSkillRuntimeDocument
) -> String:
    for raw_entry in catalog.get_skills():
        var entry := raw_entry as Dictionary
        var status := str(catalog.get_effective_value(entry, "implementationStatus", "unimplemented"))
        if status == "unimplemented":
            continue
        var modern_id = catalog.get_effective_value(entry, "modernId")
        if modern_id is not int or not runtime.has_id(int(modern_id)):
            return "已配置或已实现的目录技能必须引用存在的运行技能: %s" % str(entry.get("key", ""))
    return ""

func _rollback(committed: Array[Dictionary]) -> void:
    for index in range(committed.size() - 1, -1, -1):
        var target := str(committed[index]["target"])
        if FileAccess.file_exists(target):
            DirAccess.remove_absolute(target)
        DirAccess.copy_absolute(str(committed[index]["backup"]), target)

func _new_transaction_dir() -> String:
    var root := ProjectSettings.globalize_path(TRANSACTION_ROOT)
    var path := root.path_join("save-%d" % Time.get_ticks_msec())
    var make_error := DirAccess.make_dir_recursive_absolute(path)
    if make_error != OK and make_error != ERR_ALREADY_EXISTS:
        return ""
    return path

func _remove_transaction_dir(path: String) -> void:
    var root := ProjectSettings.globalize_path(TRANSACTION_ROOT).trim_suffix("/") + "/"
    var normalized := ProjectSettings.globalize_path(path).trim_suffix("/") + "/"
    if not normalized.begins_with(root):
        push_error("拒绝清理技能配置事务根目录以外的路径: %s" % path)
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
