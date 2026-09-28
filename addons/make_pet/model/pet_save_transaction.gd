@tool
class_name MakePetSaveTransaction
extends RefCounted

const DEFAULT_SKILL_PATH := "res://config.raw/技能.yaml"
const DEFAULT_GROWTH_ATTRIBUTE_PATH := "res://config.raw/growth.attribute.yaml"
const CLIENT_PET_PATH := "res://config/pet.yaml"
const CLIENT_SPRITE_PATH := "res://config/pet.sprite.yaml"
const SERVER_PET_PATH := "res://../server/config/pet.yaml"
const SERVER_SPRITE_PATH := "res://../server/config/pet.sprite.yaml"

var last_error := ""
var last_warnings: Array[String] = []
var _runtime_fingerprints: Dictionary = {}

func runtime_paths() -> Array[String]:
    return [CLIENT_PET_PATH, CLIENT_SPRITE_PATH, SERVER_PET_PATH, SERVER_SPRITE_PATH]

func capture_runtime_targets(paths: Array = []) -> void:
    _runtime_fingerprints.clear()
    for path in (runtime_paths() if paths.is_empty() else paths):
        var absolute := ProjectSettings.globalize_path(str(path)).simplify_path()
        _runtime_fingerprints[absolute] = _fingerprint(absolute)

func save_raw(
    document: MakePetEditorDocument,
    pet_frame_tables = null,
    skill_path := ProjectSettings.globalize_path(DEFAULT_SKILL_PATH)
) -> Error:
    var error := _validate(document, pet_frame_tables, skill_path)
    if error != OK:
        return error
    if not document.is_dirty():
        last_error = ""
        return OK
    if document.has_external_change():
        return _fail(
            "宠物RAW已被外部修改. 请先重新加载并重新应用当前编辑.",
            ERR_FILE_ALREADY_IN_USE
        )

    var pet_render := document.pet_yaml.render()
    if pet_render.has("error"):
        return _fail(str(pet_render["error"]), ERR_INVALID_DATA)
    var sprite_render := document.sprite_yaml.render()
    if sprite_render.has("error"):
        return _fail(str(sprite_render["error"]), ERR_INVALID_DATA)
    var pet_text := str(pet_render["text"])
    var sprite_text := str(sprite_render["text"])
    if not _matches_yaml_data(pet_text, document.pet_yaml.data) \
        or not _matches_yaml_data(sprite_text, document.sprite_yaml.data):
        return _fail("待保存宠物RAW重新解析后与内存数据不一致.", ERR_INVALID_DATA)

    var entries: Array[Dictionary] = []
    if document.pet_yaml.is_dirty():
        entries.append(_entry(document.pet_yaml.file_path, pet_text))
    if document.sprite_yaml.is_dirty():
        entries.append(_entry(document.sprite_yaml.file_path, sprite_text))
    error = _commit(entries, document.has_external_change)
    if error != OK:
        return error
    error = document.accept_saved(pet_text, sprite_text)
    if error != OK:
        return _fail("宠物RAW已保存, 但编辑器接受保存状态失败: %s" % document.last_error, error)
    last_error = ""
    return OK

func sync_runtime(
    document: MakePetEditorDocument,
    pet_frame_tables = null,
    skill_path := ProjectSettings.globalize_path(DEFAULT_SKILL_PATH),
    override_paths: Array = []
) -> Error:
    if document == null:
        return _fail("宠物编辑文档为空.", ERR_UNCONFIGURED)
    if document.is_dirty():
        return _fail("宠物RAW存在未保存修改. 请先保存RAW再同步C/S.", ERR_BUSY)
    if document.has_external_change():
        return _fail("宠物RAW已被外部修改, 请重新加载后再同步.", ERR_FILE_ALREADY_IN_USE)
    var error := _validate(document, pet_frame_tables, skill_path)
    if error != OK:
        return error
    var rendered := render_runtime_outputs(document, override_paths)
    if rendered.has("error"):
        return _fail(str(rendered["error"]), ERR_INVALID_DATA)

    for output in rendered["outputs"] as Array:
        var output_path := ProjectSettings.globalize_path(str(output["path"])).simplify_path()
        if _runtime_fingerprints.has(output_path) \
            and str(_runtime_fingerprints[output_path]) != _fingerprint(output_path):
            return _fail(
                "宠物运行配置已被外部修改, 请重新加载后再同步: %s" % output_path,
                ERR_FILE_ALREADY_IN_USE
            )
    var entries: Array[Dictionary] = []
    for output in rendered["outputs"] as Array:
        entries.append(_entry(str(output["path"]), str(output["text"])))
    error = _commit(entries)
    if error != OK:
        return error
    capture_runtime_targets(override_paths)
    last_error = ""
    return OK

func render_runtime_outputs(
    document: MakePetEditorDocument,
    override_paths: Array = []
) -> Dictionary:
    if document == null:
        return {"error": "宠物编辑文档为空."}
    var rendered := document.render_runtime()
    if rendered.has("error"):
        return rendered
    var paths: Array = runtime_paths()
    if not override_paths.is_empty():
        if override_paths.size() != 4:
            return {"error": "宠物运行配置覆盖路径必须包含client/server各两个目标."}
        paths = override_paths.duplicate()
    return {"outputs": [
        {"path": paths[0], "text": rendered["pet_text"]},
        {"path": paths[1], "text": rendered["sprite_text"]},
        {"path": paths[2], "text": rendered["pet_text"]},
        {"path": paths[3], "text": rendered["sprite_text"]},
    ]}

func _validate(document: MakePetEditorDocument, pet_frame_tables, skill_path: String) -> Error:
    last_warnings.clear()
    if document == null:
        return _fail("宠物编辑文档为空.", ERR_UNCONFIGURED)
    var skill_result := MakePetValidator.load_skill_ids(skill_path)
    if skill_result.has("error"):
        return _fail(str(skill_result["error"]), ERR_INVALID_DATA)
    var growth_result := MakePetValidator.load_growth_attribute_ids(
        ProjectSettings.globalize_path(DEFAULT_GROWTH_ATTRIBUTE_PATH)
    )
    if growth_result.has("error"):
        return _fail(str(growth_result["error"]), ERR_INVALID_DATA)
    var validation := MakePetValidator.new().validate(
        document,
        pet_frame_tables,
        skill_result["ids"],
        growth_result["ids"]
    )
    var validation_errors := validation["errors"] as Array[String]
    last_warnings.assign(validation["warnings"])
    if not validation_errors.is_empty():
        return _fail(
            "配置校验失败, 共%d项:\n%s" % [
                validation_errors.size(), "\n".join(validation_errors)
            ],
            ERR_INVALID_DATA
        )
    last_error = ""
    return OK

func _entry(path: String, text: String) -> Dictionary:
    var target := ProjectSettings.globalize_path(path).simplify_path()
    return {
        "target": target,
        "pending": (target + ".make_pet_pending").simplify_path(),
        "backup": (target + ".make_pet_backup").simplify_path(),
        "text": text,
        "existed": FileAccess.file_exists(target),
    }

func _commit(entries: Array[Dictionary], external_check := Callable()) -> Error:
    for entry in entries:
        if FileAccess.file_exists(str(entry["pending"])) or FileAccess.file_exists(str(entry["backup"])):
            return _fail("存在未处理的宠物配置事务文件: %s" % entry["target"], ERR_FILE_ALREADY_IN_USE)
        var parent := str(entry["target"]).get_base_dir()
        var make_error := DirAccess.make_dir_recursive_absolute(parent)
        if make_error != OK and make_error != ERR_ALREADY_EXISTS:
            return _fail("无法创建宠物配置目标目录: %s" % parent, make_error)
    for entry in entries:
        var file := FileAccess.open(str(entry["pending"]), FileAccess.WRITE)
        if file == null:
            _cleanup(entries)
            return _fail("无法写入宠物配置暂存文件: %s" % entry["pending"], FileAccess.get_open_error())
        file.store_string(str(entry["text"]))
        file.close()
        if FileAccess.get_file_as_string(str(entry["pending"])) != str(entry["text"]):
            _cleanup(entries)
            return _fail("宠物配置暂存文件写入后内容不一致: %s" % entry["pending"], ERR_FILE_CORRUPT)
    if external_check.is_valid() and bool(external_check.call()):
        _cleanup(entries)
        return _fail("暂存期间宠物RAW被外部修改, 已取消保存.", ERR_FILE_ALREADY_IN_USE)

    var committed: Array[Dictionary] = []
    for index in range(entries.size()):
        var entry := entries[index]
        var error := _before_commit_file(index, str(entry["target"]))
        if error == OK and bool(entry["existed"]):
            error = DirAccess.rename_absolute(str(entry["target"]), str(entry["backup"]))
        if error == OK:
            committed.append(entry)
            error = DirAccess.rename_absolute(str(entry["pending"]), str(entry["target"]))
        if error != OK:
            var rollback_error := _rollback(committed)
            _cleanup(entries)
            return _fail("宠物配置提交失败: %s. %s" % [
                entry["target"],
                "已回滚原文件." if rollback_error.is_empty() else rollback_error,
            ], error)
    for entry in entries:
        if bool(entry["existed"]) and DirAccess.remove_absolute(str(entry["backup"])) != OK:
            return _fail("宠物配置已提交, 但旧文件备份清理失败: %s" % entry["backup"], ERR_CANT_CREATE)
    return OK

# 生产事务不附加额外状态, 测试可在指定文件提交前稳定注入失败.
func _before_commit_file(_index: int, _target: String) -> Error:
    return OK

func _rollback(entries: Array[Dictionary]) -> String:
    var failures: Array[String] = []
    for index in range(entries.size() - 1, -1, -1):
        var entry := entries[index]
        var target := str(entry["target"])
        if FileAccess.file_exists(target) and DirAccess.remove_absolute(target) != OK:
            failures.append("无法移除失败目标%s" % target)
            continue
        if bool(entry["existed"]) and DirAccess.rename_absolute(str(entry["backup"]), target) != OK:
            failures.append("恢复失败, 原文件保留在%s" % entry["backup"])
    return " ".join(failures)

func _cleanup(entries: Array[Dictionary]) -> void:
    for entry in entries:
        if FileAccess.file_exists(str(entry["pending"])):
            DirAccess.remove_absolute(str(entry["pending"]))

func _matches_yaml_data(text: String, expected: Dictionary) -> bool:
    var parsed = YAML.parse(text)
    return not parsed.has_error() and parsed.get_data() == expected

func _fingerprint(path: String) -> String:
    return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "<missing>"

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
