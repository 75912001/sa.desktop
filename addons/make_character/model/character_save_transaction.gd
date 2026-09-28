@tool
class_name MakeCharacterSaveTransaction
extends RefCounted

const TRANSACTION_ROOT := "user://make_character_transaction"
const CLIENT_CHARACTER_PATH := "res://config/character.yaml"
const CLIENT_SPRITE_PATH := "res://config/character.sprite.yaml"
const SERVER_CHARACTER_PATH := "res://../server/config/character.yaml"
const SERVER_SPRITE_PATH := "res://../server/config/character.sprite.yaml"

var last_error := ""
var last_warnings: Array[String] = []
var _runtime_fingerprints: Dictionary = {}

func runtime_paths() -> Array[String]:
    return [
        CLIENT_CHARACTER_PATH,
        CLIENT_SPRITE_PATH,
        SERVER_CHARACTER_PATH,
        SERVER_SPRITE_PATH,
    ]

func capture_runtime_targets(paths: Array = []) -> void:
    _runtime_fingerprints.clear()
    for path in (runtime_paths() if paths.is_empty() else paths):
        var absolute := ProjectSettings.globalize_path(str(path)).simplify_path()
        _runtime_fingerprints[absolute] = _fingerprint(absolute)

func save(
    document: MakeCharacterEditorDocument,
    asset_catalog: MakeCharacterAssetCatalog
) -> Error:
    last_warnings.clear()
    if document == null or asset_catalog == null:
        return _fail("角色编辑文档或资源目录为空.", ERR_UNCONFIGURED)
    if not document.is_dirty():
        last_error = ""
        return OK
    if document.has_external_change():
        return _fail(
            "character.yaml或character.sprite.yaml已被外部修改. 请重新加载后再应用当前编辑.",
            ERR_FILE_ALREADY_IN_USE
        )

    var validation := MakeCharacterValidator.new().validate(document, asset_catalog)
    var validation_errors := validation["errors"] as Array[String]
    last_warnings.assign(validation["warnings"])
    if not validation_errors.is_empty():
        return _fail(
            "配置校验失败, 共%d项:\n%s" % [
                validation_errors.size(), "\n".join(validation_errors),
            ],
            ERR_INVALID_DATA
        )

    var character_render := document.character_yaml.render()
    if character_render.has("error"):
        return _fail(str(character_render["error"]), ERR_INVALID_DATA)
    var sprite_render := document.sprite_yaml.render()
    if sprite_render.has("error"):
        return _fail(str(sprite_render["error"]), ERR_INVALID_DATA)
    var character_text := str(character_render["text"])
    var sprite_text := str(sprite_render["text"])

    var transaction_dir := _new_transaction_dir()
    if transaction_dir.is_empty():
        return _fail("无法创建角色配置保存暂存目录.", ERR_CANT_CREATE)
    var staged_character := transaction_dir.path_join("character.yaml")
    var staged_sprite := transaction_dir.path_join("character.sprite.yaml")
    var write_error := _write_text(staged_character, character_text)
    if write_error == OK:
        write_error = _write_text(staged_sprite, sprite_text)
    if write_error != OK:
        _remove_transaction_dir(transaction_dir)
        return write_error

    var staged_document := MakeCharacterEditorDocument.new()
    var load_error := staged_document.load_files(staged_character, staged_sprite)
    if load_error != OK:
        _remove_transaction_dir(transaction_dir)
        return _fail(
            "暂存配置重新解析失败: %s" % staged_document.last_error,
            ERR_PARSE_ERROR
        )
    if staged_document.character_yaml.data != document.character_yaml.data \
        or staged_document.sprite_yaml.data != document.sprite_yaml.data:
        _remove_transaction_dir(transaction_dir)
        return _fail(
            "暂存配置重新解析后与已严格校验的内存数据不一致.",
            ERR_INVALID_DATA
        )
    if document.has_external_change():
        _remove_transaction_dir(transaction_dir)
        return _fail(
            "暂存期间character.yaml或character.sprite.yaml被外部修改, 已取消提交.",
            ERR_FILE_ALREADY_IN_USE
        )

    var entries: Array[Dictionary] = []
    if document.character_yaml.is_dirty():
        entries.append({
            "source": staged_character,
            "target": document.character_yaml.file_path,
            "expected_fingerprint": document.character_yaml.source_fingerprint,
        })
    if document.sprite_yaml.is_dirty():
        entries.append({
            "source": staged_sprite,
            "target": document.sprite_yaml.file_path,
            "expected_fingerprint": document.sprite_yaml.source_fingerprint,
        })
    var commit_error := _commit_files(entries, transaction_dir.path_join("backup"))
    if commit_error != OK:
        _remove_transaction_dir(transaction_dir)
        return commit_error
    var accept_error := document.accept_saved(character_text, sprite_text)
    _remove_transaction_dir(transaction_dir)
    if accept_error != OK:
        return _fail("提交后接受内存状态失败: %s" % document.last_error, accept_error)
    last_error = ""
    return OK

func sync_runtime(
    document: MakeCharacterEditorDocument,
    asset_catalog: MakeCharacterAssetCatalog,
    override_paths: Array = []
) -> Error:
    if document == null or asset_catalog == null:
        return _fail("角色编辑文档或资源目录为空.", ERR_UNCONFIGURED)
    if document.is_dirty():
        return _fail("角色RAW存在未保存修改. 请先保存RAW再同步C/S.", ERR_BUSY)
    if document.has_external_change():
        return _fail("角色RAW已被外部修改, 请重新加载后再同步.", ERR_FILE_ALREADY_IN_USE)
    var validation := MakeCharacterValidator.new().validate(document, asset_catalog)
    var validation_errors := validation["errors"] as Array[String]
    last_warnings.assign(validation["warnings"])
    if not validation_errors.is_empty():
        return _fail(
            "配置校验失败, 共%d项:\n%s" % [
                validation_errors.size(), "\n".join(validation_errors),
            ],
            ERR_INVALID_DATA
        )
    var rendered := render_runtime_outputs(document, override_paths)
    if rendered.has("error"):
        return _fail(str(rendered["error"]), ERR_INVALID_DATA)
    for output in rendered["outputs"] as Array:
        var output_path := ProjectSettings.globalize_path(str(output["path"])).simplify_path()
        if _runtime_fingerprints.has(output_path) \
            and str(_runtime_fingerprints[output_path]) != _fingerprint(output_path):
            return _fail(
                "角色运行配置已被外部修改, 请重新加载后再同步: %s" % output_path,
                ERR_FILE_ALREADY_IN_USE
            )

    var transaction_dir := _new_transaction_dir()
    if transaction_dir.is_empty():
        return _fail("无法创建角色运行配置同步暂存目录.", ERR_CANT_CREATE)
    var staged_character := transaction_dir.path_join("character.yaml")
    var staged_sprite := transaction_dir.path_join("character.sprite.yaml")
    var outputs := rendered["outputs"] as Array
    var write_error := _write_text(staged_character, str(outputs[0]["text"]))
    if write_error == OK:
        write_error = _write_text(staged_sprite, str(outputs[1]["text"]))
    if write_error != OK:
        _remove_transaction_dir(transaction_dir)
        return write_error
    var entries: Array[Dictionary] = []
    for index in range(outputs.size()):
        var target := ProjectSettings.globalize_path(str(outputs[index]["path"])).simplify_path()
        entries.append({
            "source": staged_character if index % 2 == 0 else staged_sprite,
            "target": target,
            "expected_fingerprint": _fingerprint(target),
        })
    var commit_error := _commit_files(entries, transaction_dir.path_join("backup"))
    _remove_transaction_dir(transaction_dir)
    if commit_error != OK:
        return commit_error
    capture_runtime_targets(override_paths)
    last_error = ""
    return OK

func render_runtime_outputs(
    document: MakeCharacterEditorDocument,
    override_paths: Array = []
) -> Dictionary:
    if document == null:
        return {"error": "角色编辑文档为空."}
    var character_render := document.character_yaml.render()
    if character_render.has("error"):
        return {"error": character_render["error"]}
    var sprite_render := document.sprite_yaml.render()
    if sprite_render.has("error"):
        return {"error": sprite_render["error"]}
    var paths: Array = runtime_paths()
    if not override_paths.is_empty():
        if override_paths.size() != 4:
            return {"error": "角色运行配置覆盖路径必须包含client/server各两个目标."}
        paths = override_paths.duplicate()
    return {"outputs": [
        {"path": paths[0], "text": str(character_render["text"])},
        {"path": paths[1], "text": str(sprite_render["text"])},
        {"path": paths[2], "text": str(character_render["text"])},
        {"path": paths[3], "text": str(sprite_render["text"])},
    ]}

func _commit_files(entries: Array[Dictionary], backup_dir: String) -> Error:
    var make_error := DirAccess.make_dir_recursive_absolute(backup_dir)
    if make_error != OK and make_error != ERR_ALREADY_EXISTS:
        return _fail("无法创建保存备份目录.", make_error)
    var committed: Array[Dictionary] = []
    for index in range(entries.size()):
        var source := str(entries[index]["source"])
        var target := str(entries[index]["target"])
        var expected_fingerprint := str(entries[index]["expected_fingerprint"])
        var precommit_error := _before_commit_file(index, target)
        if precommit_error != OK:
            _rollback(committed)
            return _fail("提交前检查失败: %s" % target, precommit_error)
        if not FileAccess.file_exists(target):
            _rollback(committed)
            return _fail("保存目标文件不存在: %s" % target, ERR_FILE_NOT_FOUND)
        if FileAccess.get_file_as_string(target).sha256_text() != expected_fingerprint:
            _rollback(committed)
            return _fail(
                "提交前目标文件已被外部修改: %s" % target,
                ERR_FILE_ALREADY_IN_USE
            )
        var backup := backup_dir.path_join(str(index))
        if DirAccess.copy_absolute(target, backup) != OK:
            _rollback(committed)
            return _fail("无法备份待替换文件: %s" % target, ERR_FILE_CANT_WRITE)
        var pending := target + ".make_character_pending"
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

# 生产保存流程不携带测试状态, 事务回归测试可在指定文件提交前稳定注入失败.
func _before_commit_file(_index: int, _target: String) -> Error:
    return OK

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
        push_error("拒绝清理角色配置事务根目录以外的路径: %s" % path)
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

func _fingerprint(path: String) -> String:
    return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "<missing>"

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
