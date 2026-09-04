@tool
class_name MakePetSaveTransaction
extends RefCounted

const TRANSACTION_ROOT := "user://make_pet_transaction"
const DEFAULT_SKILL_PATH := "res://../server/config/skill.yaml"

var last_error := ""
var last_warnings: Array[String] = []

func save(
    document: MakePetEditorDocument,
    pet_frame_tables = null,
    skill_path := ProjectSettings.globalize_path(DEFAULT_SKILL_PATH)
) -> Error:
    last_warnings.clear()
    if document == null:
        return _fail("宠物编辑文档为空.", ERR_UNCONFIGURED)
    if not document.is_dirty():
        last_error = ""
        return OK
    if document.has_external_change():
        return _fail(
            "pet.yaml或pet.sprite.yaml已被外部修改. 请先重新加载并重新应用当前编辑.",
            ERR_FILE_ALREADY_IN_USE
        )

    var skill_result := MakePetValidator.load_skill_ids(skill_path)
    if skill_result.has("error"):
        return _fail(str(skill_result["error"]), ERR_INVALID_DATA)
    var validation := MakePetValidator.new().validate(
        document,
        pet_frame_tables,
        skill_result["ids"]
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

    var pet_render := document.pet_yaml.render()
    if pet_render.has("error"):
        return _fail(str(pet_render["error"]), ERR_INVALID_DATA)
    var sprite_render := document.sprite_yaml.render()
    if sprite_render.has("error"):
        return _fail(str(sprite_render["error"]), ERR_INVALID_DATA)
    var pet_text := str(pet_render["text"])
    var sprite_text := str(sprite_render["text"])
    var transaction_dir := _new_transaction_dir()
    if transaction_dir.is_empty():
        return _fail("无法创建宠物配置保存暂存目录.", ERR_CANT_CREATE)
    var staged_pet := transaction_dir.path_join("pet.yaml")
    var staged_sprite := transaction_dir.path_join("pet.sprite.yaml")
    var write_error := _write_text(staged_pet, pet_text)
    if write_error == OK:
        write_error = _write_text(staged_sprite, sprite_text)
    if write_error != OK:
        _remove_transaction_dir(transaction_dir)
        return write_error

    var staged_document := MakePetEditorDocument.new()
    var load_error := staged_document.load_files(staged_pet, staged_sprite)
    if load_error != OK:
        _remove_transaction_dir(transaction_dir)
        return _fail(
            "暂存配置重新解析失败: %s" % staged_document.last_error,
            ERR_PARSE_ERROR
        )
    if staged_document.pet_yaml.data != document.pet_yaml.data \
        or staged_document.sprite_yaml.data != document.sprite_yaml.data:
        _remove_transaction_dir(transaction_dir)
        return _fail(
            "暂存配置重新解析后与已严格校验的内存数据不一致.",
            ERR_INVALID_DATA
        )
    if document.has_external_change():
        _remove_transaction_dir(transaction_dir)
        return _fail(
            "暂存期间pet.yaml或pet.sprite.yaml被外部修改, 已取消提交.",
            ERR_FILE_ALREADY_IN_USE
        )

    var entries: Array[Dictionary] = []
    if document.pet_yaml.is_dirty():
        entries.append({
            "source": staged_pet,
            "target": document.pet_yaml.file_path,
        })
    if document.sprite_yaml.is_dirty():
        entries.append({
            "source": staged_sprite,
            "target": document.sprite_yaml.file_path,
        })
    var commit_error := _commit_files(entries, transaction_dir.path_join("backup"))
    if commit_error != OK:
        _remove_transaction_dir(transaction_dir)
        return commit_error
    var accept_error := document.accept_saved(pet_text, sprite_text)
    _remove_transaction_dir(transaction_dir)
    if accept_error != OK:
        return _fail("提交后接受内存状态失败: %s" % document.last_error, accept_error)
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
        var backup := backup_dir.path_join(str(index))
        if not FileAccess.file_exists(target):
            _rollback(committed)
            return _fail("保存目标文件不存在: %s" % target, ERR_FILE_NOT_FOUND)
        if DirAccess.copy_absolute(target, backup) != OK:
            _rollback(committed)
            return _fail("无法备份待替换文件: %s" % target, ERR_FILE_CANT_WRITE)
        var pending := target + ".make_pet_pending"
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

# 保持生产保存流程无额外状态, 同时允许事务测试在指定文件提交前稳定注入失败.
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
        push_error("拒绝清理宠物配置事务根目录以外的路径: %s" % path)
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
