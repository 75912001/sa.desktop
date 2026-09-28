@tool
class_name MakeSkillSaveTransaction
extends RefCounted

const TRANSACTION_ROOT := "user://make_skill_transaction"
const SERVER_RUNTIME_PATH := "res://../server/config/技能.yaml"
const CLIENT_RUNTIME_PATH := "res://config/技能.yaml"
const TARGET_SERVER := "server"
const TARGET_CLIENT := "client"

var last_error := ""
var _export_fingerprints: Dictionary = {}

func capture_export_targets() -> void:
    _export_fingerprints.clear()
    for path in [
        ProjectSettings.globalize_path(SERVER_RUNTIME_PATH),
        ProjectSettings.globalize_path(CLIENT_RUNTIME_PATH),
    ]:
        _export_fingerprints[path] = _file_fingerprint(path)

func save_raw(
    catalog: MakeSkillCatalogDocument,
    runtime: MakeSkillRuntimeDocument
) -> Error:
    if catalog == null or runtime == null:
        return _fail("技能编辑文档为空.", ERR_UNCONFIGURED)
    if not catalog.is_dirty() and not runtime.is_dirty():
        last_error = ""
        return OK
    if catalog.has_external_change():
        return _fail("技能RAW配置已被外部修改. 请重新加载后再保存.", ERR_FILE_ALREADY_IN_USE)
    var cross_file_error := _validate_cross_file(catalog, runtime)
    if not cross_file_error.is_empty():
        return _fail(cross_file_error, ERR_INVALID_DATA)

    catalog.refresh_statistics(runtime.get_ids())
    var catalog_render := catalog.render_catalog_section()
    if catalog_render.has("error"):
        return _fail(str(catalog_render["error"]), ERR_INVALID_DATA)
    var runtime_render := runtime.render_raw_section()
    if runtime_render.has("error"):
        return _fail(str(runtime_render["error"]), ERR_INVALID_DATA)
    var catalog_text := str(catalog_render["text"]) + str(runtime_render["text"])
    var transaction_dir := _new_transaction_dir()
    if transaction_dir.is_empty():
        return _fail("无法创建技能配置保存暂存目录.", ERR_CANT_CREATE)
    var staged_catalog := transaction_dir.path_join("技能.yaml")
    var write_error := _write_text(staged_catalog, catalog_text)
    if write_error != OK:
        _remove_transaction_dir(transaction_dir)
        return write_error

    var checked_catalog := MakeSkillCatalogDocument.new()
    var checked_runtime := MakeSkillRuntimeDocument.new()
    var load_error := checked_catalog.load_file(staged_catalog)
    if load_error == OK:
        load_error = checked_runtime.load_file(staged_catalog)
    if load_error != OK:
        var detail := checked_catalog.last_error if not checked_catalog.last_error.is_empty() else checked_runtime.last_error
        _remove_transaction_dir(transaction_dir)
        return _fail("暂存技能配置重新解析失败: %s" % detail, ERR_PARSE_ERROR)
    var expected_catalog := catalog.data.duplicate(true)
    expected_catalog["runtimeSkills"] = runtime.get_entries()
    if checked_catalog.data != expected_catalog or checked_runtime.data != runtime.data:
        _remove_transaction_dir(transaction_dir)
        return _fail("暂存技能配置重新解析后与内存数据不一致.", ERR_INVALID_DATA)
    if catalog.has_external_change():
        _remove_transaction_dir(transaction_dir)
        return _fail("暂存期间技能配置被外部修改, 已取消提交.", ERR_FILE_ALREADY_IN_USE)

    var entries: Array[Dictionary] = [{"source": staged_catalog, "target": catalog.file_path}]
    var commit_error := _commit_files(entries, transaction_dir.path_join("backup"))
    if commit_error != OK:
        _remove_transaction_dir(transaction_dir)
        return commit_error
    var accept_error := catalog.accept_saved(catalog_text)
    if accept_error == OK:
        accept_error = runtime.load_raw_text(catalog_text, catalog.file_path)
    _remove_transaction_dir(transaction_dir)
    if accept_error != OK:
        return _fail("提交后接受内存状态失败.", accept_error)
    last_error = ""
    return OK

func save(catalog: MakeSkillCatalogDocument, runtime: MakeSkillRuntimeDocument) -> Error:
    return save_raw(catalog, runtime)

func export_runtime(
    catalog: MakeSkillCatalogDocument,
    runtime: MakeSkillRuntimeDocument,
    server_path := "",
    client_path := ""
) -> Error:
    if catalog == null or runtime == null:
        return _fail("技能编辑文档为空.", ERR_UNCONFIGURED)
    if catalog.is_dirty() or runtime.is_dirty():
        return _fail("技能RAW存在未保存修改. 请先保存RAW再导出C/S.", ERR_BUSY)
    var validation_error := _validate_cross_file(catalog, runtime)
    if not validation_error.is_empty():
        return _fail(validation_error, ERR_INVALID_DATA)
    var server_rendered := render_export(catalog, runtime, TARGET_SERVER)
    if server_rendered.has("error"):
        return _fail(str(server_rendered["error"]), ERR_INVALID_DATA)
    var client_rendered := render_export(catalog, runtime, TARGET_CLIENT)
    if client_rendered.has("error"):
        return _fail(str(client_rendered["error"]), ERR_INVALID_DATA)
    var resolved_server := server_path if not server_path.is_empty() else ProjectSettings.globalize_path(SERVER_RUNTIME_PATH)
    var resolved_client := client_path if not client_path.is_empty() else ProjectSettings.globalize_path(CLIENT_RUNTIME_PATH)
    if server_path.is_empty() and client_path.is_empty():
        for path in [resolved_server, resolved_client]:
            if _export_fingerprints.has(path) and str(_export_fingerprints[path]) != _file_fingerprint(path):
                return _fail("技能运行配置已被外部修改. 请重新加载后再导出: %s" % path, ERR_FILE_ALREADY_IN_USE)
    var transaction_dir := _new_transaction_dir()
    if transaction_dir.is_empty():
        return _fail("无法创建技能配置导出暂存目录.", ERR_CANT_CREATE)
    var staged_server := transaction_dir.path_join("server.skill.yaml")
    var staged_client := transaction_dir.path_join("client.skill.yaml")
    var write_error := _write_text(staged_server, str(server_rendered["text"]))
    if write_error == OK:
        write_error = _write_text(staged_client, str(client_rendered["text"]))
    if write_error != OK:
        _remove_transaction_dir(transaction_dir)
        return write_error
    var entries: Array[Dictionary] = [
        {"source": staged_server, "target": resolved_server},
        {"source": staged_client, "target": resolved_client},
    ]
    var commit_error := _commit_files(entries, transaction_dir.path_join("backup"))
    _remove_transaction_dir(transaction_dir)
    if commit_error != OK:
        return commit_error
    if server_path.is_empty() and client_path.is_empty():
        capture_export_targets()
    last_error = ""
    return OK

func render_export(
    catalog: MakeSkillCatalogDocument,
    runtime: MakeSkillRuntimeDocument,
    target: String
) -> Dictionary:
    if target not in [TARGET_SERVER, TARGET_CLIENT]:
        return {"error": "未知技能导出目标: %s" % target}
    var published_by_id: Dictionary = {}
    for raw_entity in catalog.get_skill_entities():
        var entity := raw_entity as Dictionary
        if str(entity.get("implementationStatus", "")) == "published":
            published_by_id[int(entity["modernId"])] = entity
    var exported: Array = []
    for skill_id in runtime.get_ids():
        if not published_by_id.has(skill_id):
            continue
        exported.append(_export_entry(
            runtime.get_entry(skill_id),
            published_by_id[skill_id] as Dictionary,
            target
        ))
    return _render_export_entries(exported, target)

func render_entry_preview(
    catalog: MakeSkillCatalogDocument,
    runtime: MakeSkillRuntimeDocument,
    skill_id: int
) -> Dictionary:
    var entity := catalog.get_skill_entity("id:%d" % skill_id)
    if entity.is_empty() or not runtime.has_id(skill_id):
        return {"error": "无法生成技能完整YAML: %d" % skill_id}
    return _render_export_entries(
        [_export_entry(runtime.get_entry(skill_id), entity, TARGET_CLIENT)],
        TARGET_CLIENT,
        false
    )

func _export_entry(entry: Dictionary, entity: Dictionary, target: String) -> Dictionary:
    var exported := entry.duplicate(true)
    exported["usableBy"] = (entity.get("usableBy", []) as Array).duplicate()
    if target == TARGET_SERVER:
        exported.erase("name")
        exported.erase("description")
    return exported

func _render_export_entries(entries: Array, target: String, include_header := true) -> Dictionary:
    var expected := {"skill": entries}
    var result = YAML.stringify(expected)
    if result.has_error():
        return {"error": "技能%s配置序列化失败: %s" % [target, result.get_error()]}
    var text := str(result.get_data())
    if include_header:
        text = (
            "# 本文件由技能编辑器从config.raw/技能.yaml中的已发布技能确定性生成, 不要手工编辑.\n"
            + text
        )
    if not text.ends_with("\n"):
        text += "\n"
    var checked = YAML.parse(text)
    if checked.has_error():
        return {"error": "技能%s配置重新解析失败: %s" % [target, checked.get_error()]}
    if checked.get_data() != expected:
        return {"error": "技能%s配置重新解析后与候选数据不一致." % target}
    return {"text": text, "data": expected}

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
        var status := MakeSkillCatalogDocument.visible_implementation_status(
            catalog.get_effective_value(entry, "implementationStatus", "draft")
        )
        if status != "published":
            continue
        var modern_id = catalog.get_effective_value(entry, "modernId")
        if modern_id is not int or not runtime.has_id(int(modern_id)):
            return "已发布技能必须引用存在的运行技能: %s" % str(entry.get("key", ""))
    for raw_entity in catalog.get_skill_entities():
        var entity := raw_entity as Dictionary
        if str(entity.get("implementationStatus", "")) != "published":
            continue
        if entity.get("modernId") is not int:
            return "已发布技能必须分配现代ID: %s" % str(entity.get("key", ""))
        if (entity.get("usableBy", []) as Array).is_empty():
            return "已发布技能必须至少勾选角色或宠物: %s" % str(entity.get("key", ""))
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

func _file_fingerprint(path: String) -> String:
    return FileAccess.get_file_as_string(path).sha256_text() if FileAccess.file_exists(path) else "<missing>"

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
