@tool
class_name MakeTaskRemovalHistory
extends RefCounted

const DEFAULT_PATH := "user://make_task.removed_tasks.cfg"

var file_path := ""
var task_ids: Dictionary = {}
var last_error := ""

var _loaded := false
var _source_text := ""
var _source_exists := false

# 这里只保存已移除的原版任务 ID, 与运行任务的后续改名或删除无关.
# 原版 YAML 和证据文件始终保留, 本地记录在编辑器重启后继续生效.
func load_file(path: String = DEFAULT_PATH) -> Error:
    _loaded = false
    task_ids.clear()
    if path.strip_edges().is_empty():
        return _fail("原版资料移除记录路径不能为空.", ERR_INVALID_PARAMETER)
    file_path = ProjectSettings.globalize_path(path)
    _source_exists = FileAccess.file_exists(file_path)
    _source_text = ""
    if not _source_exists and not DirAccess.dir_exists_absolute(file_path):
        _loaded = true
        last_error = ""
        return OK
    var config := ConfigFile.new()
    var error := config.load(file_path)
    if error != OK:
        return _fail("无法加载原版资料移除记录: %s." % file_path, error)
    var stored_ids = config.get_value("removed_tasks", "ids", null)
    if stored_ids is not PackedStringArray:
        return _fail("原版资料移除记录的 ids 必须是字符串数组: %s." % file_path, ERR_INVALID_DATA)
    for task_id in stored_ids:
        if task_id.is_empty() or task_id != task_id.strip_edges() or task_ids.has(task_id):
            task_ids.clear()
            return _fail("原版资料移除记录包含空白或重复任务 ID: %s." % file_path, ERR_INVALID_DATA)
        task_ids[task_id] = true
    _source_text = FileAccess.get_file_as_string(file_path)
    _loaded = true
    last_error = ""
    return OK

# 只追加已成功保存到运行配置的任务. 先写入并校验同目录暂存文件,
# 再替换旧记录; 失败时保留旧记录, 不把本次移除当作已完成.
func record_task_ids(ids: Array[String]) -> Error:
    if not _loaded:
        return _fail("原版资料移除记录尚未加载.", ERR_UNCONFIGURED)
    var candidate := task_ids.duplicate()
    for task_id in ids:
        if task_id.is_empty() or task_id != task_id.strip_edges():
            return _fail("待移除的原版任务 ID 不能为空或包含首尾空白.", ERR_INVALID_PARAMETER)
        candidate[task_id] = true
    if candidate == task_ids:
        last_error = ""
        return OK
    if FileAccess.file_exists(file_path) != _source_exists or (_source_exists and FileAccess.get_file_as_string(file_path) != _source_text):
        return _fail("原版资料移除记录已被外部修改, 请重新加载后再保存.", ERR_FILE_ALREADY_IN_USE)
    var pending := file_path + ".pending"
    if FileAccess.file_exists(pending) or DirAccess.dir_exists_absolute(pending):
        return _fail("存在未处理的原版资料移除暂存记录, 请先检查: %s." % pending, ERR_FILE_ALREADY_IN_USE)
    var stored_ids := PackedStringArray(candidate.keys())
    stored_ids.sort()
    var config := ConfigFile.new()
    config.set_value("removed_tasks", "ids", stored_ids)
    var error := config.save(pending)
    if error != OK:
        return _fail("无法写入原版资料移除暂存记录: %s." % pending, error)
    var checked := ConfigFile.new()
    if checked.load(pending) != OK or checked.get_value("removed_tasks", "ids", null) != stored_ids:
        return _fail("原版资料移除暂存记录校验失败, 旧记录未替换: %s." % pending, ERR_FILE_CORRUPT)
    error = DirAccess.rename_absolute(pending, file_path)
    if error != OK:
        return _fail("原版资料移除记录替换失败, 暂存记录保留在: %s." % pending, error)
    task_ids = candidate
    _source_exists = true
    _source_text = FileAccess.get_file_as_string(file_path)
    last_error = ""
    return OK

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
