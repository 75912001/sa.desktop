@tool
class_name MakeArmorStorage
extends RefCounted

var last_error := ""
var last_warning := ""
var last_output_sha256 := ""
var last_accessory_output_sha256 := ""

# 保存和导出先完整校验和重解析, 再在各目标的同目录准备全部候选.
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
    var error := _commit_outputs(catalog, [{"target": catalog.file_path, "text": text, "data": catalog.data}])
    if error == OK:
        catalog.accept_saved(text)
    return error

func export_runtime(catalog: MakeArmorCatalog, output_path := MakeArmorRuntime.DEFAULT_OUTPUT_PATH, accessory_output_path := MakeArmorRuntime.DEFAULT_ACCESSORY_OUTPUT_PATH) -> Error:
    last_error = ""
    last_warning = ""
    last_output_sha256 = ""
    last_accessory_output_sha256 = ""
    if catalog == null or catalog.file_path.is_empty():
        return _fail("装备目录尚未从文件加载.", ERR_UNCONFIGURED)
    if catalog.is_dirty():
        return _fail("装备目录有未保存修改, 请先保存目录再导出.", ERR_BUSY)
    if catalog.has_external_change():
        return _fail("装备目录已被外部修改, 请重新加载后再导出.", ERR_FILE_ALREADY_IN_USE)
    var paths := [output_path, accessory_output_path]
    var seen_paths := {catalog.file_path.replace("\\", "/").simplify_path().to_lower(): true}
    var outputs: Array[Dictionary] = []
    for index in range(paths.size()):
        var target := ProjectSettings.globalize_path(str(paths[index])).simplify_path()
        var normalized := target.replace("\\", "/").to_lower()
        if seen_paths.has(normalized):
            return _fail("装备导出目标不能重复或覆盖源目录文件.", ERR_INVALID_PARAMETER)
        seen_paths[normalized] = true
        var rendered := MakeArmorRuntime.new().render(catalog, index == 1)
        if rendered.has("error"):
            return _fail(str(rendered["error"]), ERR_INVALID_DATA)
        outputs.append({"target": target, "text": rendered["text"], "data": rendered["data"]})
    var error := _commit_outputs(catalog, outputs)
    if error == OK:
        last_output_sha256 = str(outputs[0]["text"]).sha256_text()
        last_accessory_output_sha256 = str(outputs[1]["text"]).sha256_text()
    return error

# 两份运行配置全部暂存成功后才替换目标. 任一步失败都会回滚已替换文件, 避免首饰同时残留在旧分组.
func _commit_outputs(catalog: MakeArmorCatalog, outputs: Array[Dictionary]) -> Error:
    var suffix := ".make_armor_%d" % Time.get_ticks_usec()
    for entry in outputs:
        var target := str(entry["target"])
        if not DirAccess.dir_exists_absolute(target.get_base_dir()) or DirAccess.dir_exists_absolute(target):
            return _fail("装备配置目标路径无效: %s" % target, ERR_FILE_BAD_PATH)
        entry["existed"] = FileAccess.file_exists(target)
        entry["fingerprint"] = FileAccess.get_sha256(target) if entry["existed"] else ""
        if entry["existed"] and str(entry["fingerprint"]).is_empty():
            return _fail("无法读取装备配置的现有目标: %s" % target, ERR_FILE_CANT_READ)
        entry["pending"] = target + suffix + ".pending"
        entry["backup"] = target + suffix + ".backup"
        entry["backedUp"] = false
        entry["committed"] = false
        if FileAccess.file_exists(entry["pending"]) or FileAccess.file_exists(entry["backup"]):
            return _fail("装备配置事务文件已存在: %s" % target, ERR_ALREADY_EXISTS)
    for entry in outputs:
        var pending := str(entry["pending"])
        var output := FileAccess.open(pending, FileAccess.WRITE)
        if output == null:
            return _cancel_outputs(outputs, "无法写入装备配置候选: %s" % pending, FileAccess.get_open_error())
        output.store_string(str(entry["text"]))
        output.flush()
        var write_error := output.get_error()
        output.close()
        if write_error != OK or FileAccess.get_file_as_string(pending) != str(entry["text"]):
            return _cancel_outputs(outputs, "装备配置候选写入校验失败: %s" % pending, ERR_FILE_CANT_WRITE)
        var checked = YAML.parse(FileAccess.get_file_as_string(pending))
        if checked.has_error() or checked.get_data() != entry["data"]:
            return _cancel_outputs(outputs, "装备配置候选重新解析不一致: %s" % pending, ERR_INVALID_DATA)
    if catalog.has_external_change():
        return _cancel_outputs(outputs, "暂存期间装备目录被外部修改, 已取消写入.", ERR_FILE_ALREADY_IN_USE)
    for entry in outputs:
        var target := str(entry["target"])
        if FileAccess.file_exists(target) != bool(entry["existed"]) or (entry["existed"] and FileAccess.get_sha256(target) != str(entry["fingerprint"])):
            return _cancel_outputs(outputs, "暂存期间装备配置目标被外部修改: %s" % target, ERR_FILE_ALREADY_IN_USE)
        if entry["existed"]:
            var backup_error := DirAccess.rename_absolute(target, str(entry["backup"]))
            if backup_error != OK:
                return _cancel_outputs(outputs, "无法建立装备配置事务备份: %s" % target, backup_error)
            entry["backedUp"] = true
        var commit_error := DirAccess.rename_absolute(str(entry["pending"]), target)
        if commit_error != OK:
            return _cancel_outputs(outputs, "装备配置提交失败: %s" % target, commit_error)
        entry["committed"] = true
        if FileAccess.get_file_as_string(target) != str(entry["text"]):
            return _cancel_outputs(outputs, "装备配置提交校验失败: %s" % target, ERR_FILE_CORRUPT)
    for entry in outputs:
        if entry["backedUp"] and DirAccess.remove_absolute(str(entry["backup"])) != OK:
            last_warning += "装备配置已写入, 事务备份未能清理: %s\n" % entry["backup"]
    return OK

# 只撤销本次写入的内容; 提交后若出现外部编辑则保留目标及备份, 明确报告未完成的回滚.
func _cancel_outputs(outputs: Array[Dictionary], message: String, error: Error) -> Error:
    for index in range(outputs.size() - 1, -1, -1):
        var entry := outputs[index]
        var target := str(entry["target"])
        var can_restore := true
        if entry["committed"] and FileAccess.file_exists(target):
            can_restore = FileAccess.get_sha256(target) == str(entry["text"]).sha256_text()
            if can_restore:
                can_restore = DirAccess.remove_absolute(target) == OK
        if entry["backedUp"]:
            can_restore = can_restore and not FileAccess.file_exists(target)
            if can_restore:
                can_restore = DirAccess.rename_absolute(str(entry["backup"]), target) == OK
        if not can_restore:
            message += "\n回滚失败, 请核对目标及备份: %s, %s" % [target, entry["backup"]]
        _remove_pending(str(entry["pending"]))
    return _fail(message, error)

func _remove_pending(path: String) -> void:
    if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
        last_warning = "装备目录候选文件未能清理: %s" % path

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
