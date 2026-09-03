@tool
class_name MakeArmorStorage
extends RefCounted

var last_error := ""
var last_warning := ""
var last_output_sha256 := ""

# 单文件提交先完整校验和重解析, 再在同目录准备候选.
# 原文件改名为事务备份后才提交候选; 提交失败显式回滚, 回滚失败保留备份并报告路径.
func save(catalog: MakeArmorCatalog) -> Error:
    last_error = ""
    last_warning = ""
    if catalog == null or catalog.file_path.is_empty():
        return _fail("装备目录尚未从文件加载.", ERR_UNCONFIGURED)
    if catalog.has_external_change():
        return _fail("装备目录已被外部修改, 请重新加载后再保存.", ERR_FILE_ALREADY_IN_USE)
    if not catalog.is_dirty():
        return OK
    var rendered := catalog.render()
    if rendered.has("error"):
        return _fail(str(rendered["error"]), ERR_INVALID_DATA)
    var publication_errors := MakeArmorRuntime.new().validate_published(catalog)
    if not publication_errors.is_empty():
        return _fail("已发布装备未通过校验:\n" + "\n".join(publication_errors), ERR_INVALID_DATA)
    var images := MakeArmorPreviews.new().validate_all(catalog)
    if images.has("error"):
        return _fail(str(images["error"]), ERR_INVALID_DATA)
    var text := str(rendered["text"])
    var error := _commit_text(catalog, catalog.file_path, text, catalog.data, "装备目录")
    if error == OK:
        catalog.accept_saved(text)
    return error

func export_runtime(catalog: MakeArmorCatalog, output_path := MakeArmorRuntime.DEFAULT_OUTPUT_PATH) -> Error:
    last_error = ""
    last_warning = ""
    last_output_sha256 = ""
    if catalog == null or catalog.file_path.is_empty():
        return _fail("装备目录尚未从文件加载.", ERR_UNCONFIGURED)
    if catalog.is_dirty():
        return _fail("装备目录有未保存修改, 请先保存目录再导出.", ERR_BUSY)
    if catalog.has_external_change():
        return _fail("装备目录已被外部修改, 请重新加载后再导出.", ERR_FILE_ALREADY_IN_USE)
    var target := ProjectSettings.globalize_path(output_path)
    if target.replace("\\", "/").simplify_path().to_lower() == catalog.file_path.replace("\\", "/").simplify_path().to_lower():
        return _fail("装备导出目标不能覆盖源目录文件.", ERR_INVALID_PARAMETER)
    var rendered := MakeArmorRuntime.new().render(catalog)
    if rendered.has("error"):
        return _fail(str(rendered["error"]), ERR_INVALID_DATA)
    var text := str(rendered["text"])
    var error := _commit_text(catalog, target, text, rendered["data"], "装备运行配置")
    if error == OK:
        last_output_sha256 = text.sha256_text()
    return error

# 保存与导出共用候选校验和替换流程. 目标可能首次创建, 源目录和已有目标均需复查指纹.
func _commit_text(catalog: MakeArmorCatalog, target: String, text: String, expected_data: Dictionary, operation: String) -> Error:
    if not DirAccess.dir_exists_absolute(target.get_base_dir()):
        return _fail("%s目标目录不存在: %s" % [operation, target.get_base_dir()], ERR_FILE_BAD_PATH)
    var target_existed := FileAccess.file_exists(target)
    var target_fingerprint := FileAccess.get_sha256(target) if target_existed else ""
    if target_existed and target_fingerprint.is_empty():
        return _fail("无法读取%s的现有目标: %s" % [operation, target], ERR_FILE_CANT_READ)
    var suffix := ".make_armor_%d" % Time.get_ticks_usec()
    var pending := target + suffix + ".pending"
    var backup := target + suffix + ".backup"
    if FileAccess.file_exists(pending) or FileAccess.file_exists(backup):
        return _fail("%s事务文件已存在, 已取消写入." % operation, ERR_ALREADY_EXISTS)
    var output := FileAccess.open(pending, FileAccess.WRITE)
    if output == null:
        return _fail("无法写入%s候选文件: %s" % [operation, pending], FileAccess.get_open_error())
    output.store_string(text)
    output.flush()
    var write_error := output.get_error()
    output.close()
    if write_error != OK or FileAccess.get_file_as_string(pending) != text:
        _remove_pending(pending)
        return _fail("%s候选文件写入校验失败." % operation, ERR_FILE_CANT_WRITE)
    var checked = YAML.parse(FileAccess.get_file_as_string(pending))
    if checked.has_error() or checked.get_data() != expected_data:
        _remove_pending(pending)
        return _fail("%s候选文件重新解析不一致." % operation, ERR_INVALID_DATA)
    if catalog.has_external_change():
        _remove_pending(pending)
        return _fail("暂存期间装备目录被外部修改, 已取消写入.", ERR_FILE_ALREADY_IN_USE)
    if FileAccess.file_exists(target) != target_existed or (target_existed and FileAccess.get_sha256(target) != target_fingerprint):
        _remove_pending(pending)
        return _fail("暂存期间%s目标被外部修改, 已取消写入." % operation, ERR_FILE_ALREADY_IN_USE)
    if target_existed:
        var backup_error := DirAccess.rename_absolute(target, backup)
        if backup_error != OK:
            _remove_pending(pending)
            return _fail("无法建立%s事务备份." % operation, backup_error)
    var commit_error := DirAccess.rename_absolute(pending, target)
    if commit_error != OK:
        var rollback_error := DirAccess.rename_absolute(backup, target) if target_existed else OK
        _remove_pending(pending)
        if rollback_error != OK:
            return _fail("%s提交及回滚失败, 原文件保留于: %s" % [operation, backup], rollback_error)
        return _fail("%s提交失败, 已恢复写入前状态." % operation, commit_error)
    if FileAccess.get_file_as_string(target) != text:
        if DirAccess.remove_absolute(target) != OK:
            return _fail("%s提交校验失败, 无法回滚. 事务备份路径: %s" % [operation, backup], ERR_FILE_CORRUPT)
        var rollback_error := DirAccess.rename_absolute(backup, target) if target_existed else OK
        if rollback_error != OK:
            return _fail("%s提交校验和回滚失败, 原文件保留于: %s" % [operation, backup], rollback_error)
        return _fail("%s提交校验失败, 已恢复写入前状态." % operation, ERR_FILE_CORRUPT)
    if target_existed and DirAccess.remove_absolute(backup) != OK:
        last_warning = "%s已写入, 事务备份未能清理: %s" % [operation, backup]
    return OK

func _remove_pending(path: String) -> void:
    if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
        last_warning = "装备目录候选文件未能清理: %s" % path

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
