@tool
class_name MakeArmorCatalog
extends RefCounted

const FORMAT := "sa-armor-catalog-v1"
const DEFAULT_PATH := "res://../server/docs/item.armor.catalog.yaml"
const PREVIEW_PREFIX := "res://addons/make_armor/assets/previews/"
const TEXT_FIELDS := [
    "分类", "匹配状态", "name", "secretname", "effectstring", "argument", "acode",
    "initfunc", "usefunc", "attachfunc", "detachfunc", "dropfunc", "pickupfunc",
    "relifefunc", "arr", "seqce", "iapi", "ingname0", "ingname1", "ingname2",
    "ingname3", "ingname4",
]

var data: Dictionary = {}
var file_path := ""
var source_fingerprint := ""
var last_error := ""

var _record_by_key: Dictionary = {}
var _saved_record_by_key: Dictionary = {}
var _saved_next_custom_key := 1
var _changed_keys: Dictionary = {}
var _columns_by_name: Dictionary = {}
var _keys_by_original_id: Dictionary = {}
var _key_by_modern_id: Dictionary = {}
var _published_count := 0
var _search_by_key: Dictionary = {}
var _history: Array[Dictionary] = []
var _history_position := 0

# 原版 ID 存在重复和空值, 使用工作表/行号组成的稳定键定位记录.
# 单元格保持原始字符串、整数和缺省状态, 不在资料迁移时套用运行配置的默认值.
func load_file(path := DEFAULT_PATH) -> Error:
    var absolute_path := ProjectSettings.globalize_path(path)
    if not FileAccess.file_exists(absolute_path):
        return _fail("装备目录不存在: %s" % absolute_path, ERR_FILE_NOT_FOUND)
    return load_text(FileAccess.get_file_as_string(absolute_path), absolute_path)

func load_text(text: String, path := "") -> Error:
    var result = YAML.parse(text)
    if result.has_error():
        return _fail("装备目录 YAML 解析失败: %s" % result.get_error(), ERR_PARSE_ERROR)
    var candidate = result.get_data()
    var error := _validate_structure(candidate)
    if not error.is_empty():
        return _fail(error, ERR_INVALID_DATA)
    data = candidate
    file_path = path
    _columns_by_name.clear()
    for column in data["columns"]:
        _columns_by_name[str(column["name"])] = column
    _history.clear()
    _history_position = 0
    _rebuild_indexes()
    accept_saved(text)
    last_error = ""
    return OK

func get_records() -> Array:
    return data.get("records", []) as Array

func get_record(key: String) -> Dictionary:
    return _record_by_key.get(key, {}) as Dictionary

func get_modern_id_owner(modern_id: int) -> String:
    return str(_key_by_modern_id.get(modern_id, ""))

func get_published_count() -> int:
    return _published_count

func get_sheets() -> Array:
    return data.get("sheets", []) as Array

func get_columns() -> Array:
    return data.get("columns", []) as Array

func is_dirty() -> bool:
    return not _changed_keys.is_empty() or int(data.get("nextCustomKey", 1)) != _saved_next_custom_key

func has_external_change() -> bool:
    return (
        file_path.is_empty()
        or not FileAccess.file_exists(file_path)
        or FileAccess.get_file_as_string(file_path).sha256_text() != source_fingerprint
    )

func accept_saved(text: String) -> void:
    source_fingerprint = text.sha256_text()
    _saved_record_by_key.clear()
    for record in get_records():
        _saved_record_by_key[str(record["key"])] = record.duplicate(true)
    _saved_next_custom_key = int(data["nextCustomKey"])
    _changed_keys.clear()

func get_categories() -> Array[String]:
    var categories: Dictionary = {}
    for record in get_records():
        var category := value_text(record["values"].get("分类"))
        if not category.is_empty():
            categories[category] = true
    var result: Array[String] = []
    for category in categories:
        result.append(str(category))
    result.sort()
    return result

# 搜索缓存随已应用的编辑更新, 列表分页只影响显示, 不会丢掉筛选外的记录.
func find_records(query := "", sheet := "", category := "", id_filter := 0, status := "") -> Array:
    var result: Array = []
    var needle := query.strip_edges().to_lower()
    for record in get_records():
        var values: Dictionary = record["values"]
        if not sheet.is_empty() and str(record["sheet"]) != sheet:
            continue
        if not category.is_empty() and value_text(values.get("分类")) != category:
            continue
        var has_id := not value_text(values.get("id")).is_empty()
        if (id_filter == 1 and not has_id) or (id_filter == 2 and has_id):
            continue
        if not status.is_empty() and str(record.get("status", "draft")) != status:
            continue
        if not needle.is_empty() and not str(_search_by_key[record["key"]]).contains(needle):
            continue
        result.append(record)
    return result

# 表单一次提交完整候选, 先校验改动字段, 再改变内存和撤销历史.
# 未触碰的原版异常范围仍作为调研资料保留, 不阻止编辑其他字段.
func apply_values(key: String, values: Dictionary) -> Error:
    return apply_record(key, values, get_record(key).get("modernId"))

# 现代 ID 与原表字段作为一次编辑提交, 避免 ID 校验失败后留下半次表单修改.
func apply_record(key: String, values: Dictionary, modern_id, accessory_type = null) -> Error:
    var record := get_record(key)
    if record.is_empty():
        return _fail("装备记录不存在: %s" % key, ERR_DOES_NOT_EXIST)
    var candidate := record.duplicate(true)
    candidate["values"] = values.duplicate(true)
    if accessory_type != null:
        candidate["accessoryType"] = accessory_type
    if is_accessory_record(candidate) and not candidate.has("accessoryType"):
        candidate["accessoryType"] = 0
    var type_error := accessory_type_error(candidate)
    if not type_error.is_empty():
        return _fail(type_error, ERR_INVALID_DATA)
    var id_error := MakeArmorRuntime.modern_id_error(modern_id, candidate)
    if not id_error.is_empty():
        return _fail(id_error, ERR_INVALID_DATA)
    if modern_id is int:
        var owner := get_modern_id_owner(int(modern_id))
        if not owner.is_empty() and owner != key:
            return _fail("现代装备 ID %d 已被 %s 使用." % [int(modern_id), owner], ERR_ALREADY_EXISTS)
    for field in values:
        if not _columns_by_name.has(field) or str(field) == "帧图片":
            return _fail("未知或不可编辑的装备字段: %s" % field, ERR_INVALID_PARAMETER)
        var value = values[field]
        if value is not String and value is not int:
            return _fail("装备字段必须是字符串或整数: %s" % field, ERR_INVALID_DATA)
        var previous_value = record["values"].get(field)
        if typeof(value) == typeof(previous_value) and value == previous_value:
            continue
        if str(field) not in TEXT_FIELDS and not value_text(value).is_valid_int():
            return _fail("字段 %s 必须填写整数或留空." % field, ERR_INVALID_DATA)
        if str(field) in ["id", "帧ID"] and int(value) <= 0:
            return _fail("字段 %s 必须大于 0 或留空." % field, ERR_INVALID_DATA)
    if modern_id != null or candidate.has("modernId"):
        candidate["modernId"] = modern_id
    if candidate == record:
        last_error = ""
        return OK
    if str(candidate.get("status", "draft")) == "published":
        var blockers := MakeArmorRuntime.new().get_publish_blockers(self, candidate)
        if not blockers.is_empty():
            return _fail("已发布装备未通过校验, 可先撤回发布再编辑:\n" + "\n".join(blockers), ERR_INVALID_DATA)
    _commit_change(record, candidate, get_records().find(record), int(data["nextCustomKey"]))
    last_error = ""
    return OK

# 发布状态只改变目录内存, 与保存目录、导出运行配置分别执行, 并参与同一撤销历史.
func set_published(key: String, published: bool) -> Error:
    var record := get_record(key)
    if record.is_empty():
        return _fail("装备记录不存在: %s" % key, ERR_DOES_NOT_EXIST)
    var status := "published" if published else "draft"
    if str(record.get("status", "draft")) == status:
        last_error = ""
        return OK
    if published:
        var blockers := MakeArmorRuntime.new().get_publish_blockers(self, record)
        if not blockers.is_empty():
            return _fail("装备尚不能发布:\n" + "\n".join(blockers), ERR_INVALID_DATA)
    var candidate := record.duplicate(true)
    candidate["status"] = status
    _commit_change(record, candidate, get_records().find(record), int(data["nextCustomKey"]))
    last_error = ""
    return OK

func add_record(sheet: String) -> Dictionary:
    if sheet not in get_sheets():
        _fail("新增装备的工作表分组无效: %s" % sheet, ERR_INVALID_PARAMETER)
        return {}
    var sequence := int(data["nextCustomKey"])
    var record := {
        "key": "custom:%d" % sequence,
        "status": "draft",
        "sheet": sheet,
        "sourceRow": 0,
        "values": {},
    }
    if sheet == "首饰":
        record["accessoryType"] = 0
    _commit_change({}, record, get_records().size(), sequence + 1)
    last_error = ""
    return record

func remove_record(key: String) -> Error:
    var record := get_record(key)
    if record.is_empty():
        return _fail("待删除的装备记录不存在: %s" % key, ERR_DOES_NOT_EXIST)
    _commit_change(record, {}, get_records().find(record), int(data["nextCustomKey"]))
    last_error = ""
    return OK

func can_undo() -> bool:
    return _history_position > 0

func can_redo() -> bool:
    return _history_position < _history.size()

func undo() -> String:
    if not can_undo():
        return ""
    _history_position -= 1
    var command := _history[_history_position]
    _apply_history(command, false)
    return str(command["key"])

func redo() -> String:
    if not can_redo():
        return ""
    var command := _history[_history_position]
    _history_position += 1
    _apply_history(command, true)
    return str(command["key"])

func get_record_issues(key: String) -> PackedStringArray:
    var record := get_record(key)
    var issues := PackedStringArray()
    if record.is_empty():
        return issues
    var values: Dictionary = record["values"]
    if is_accessory_record(record) and not AccessoryRules.is_valid(int(record.get("accessoryType", 0))):
        issues.append("首饰类型尚未确认, 请选择类型后再配置现代 ID 和发布.")
    var original_id := value_text(values.get("id"))
    if original_id.is_empty():
        issues.append("没有原版道具 ID, 当前保留为资源资料.")
    elif (_keys_by_original_id.get(original_id, []) as Array).size() > 1:
        issues.append("原版 ID %s 有多条来源记录, 请按来源行核对." % original_id)
    var frame_id := value_text(values.get("帧ID"))
    if not data["frames"].has(frame_id):
        issues.append("帧 ID 没有对应的已迁移图片.")
    if value_text(values.get("分类")).contains("未确定"):
        issues.append("原表分类尚未确定.")
    for field in values:
        var name := str(field)
        if name.ends_with("_min"):
            var maximum_name := name.trim_suffix("_min") + "_max"
            if (
                values.has(maximum_name)
                and value_text(values[field]).is_valid_int()
                and value_text(values[maximum_name]).is_valid_int()
                and int(values[field]) > int(values[maximum_name])
            ):
                issues.append("原始范围 %s=%s, %s=%s 需要核对." % [
                    name, values[field], maximum_name, values[maximum_name],
                ])
    return issues

func render() -> Dictionary:
    var error := _validate_structure(data)
    if not error.is_empty():
        return {"error": error}
    var lines := PackedStringArray()
    for field in ["format", "sourceWorkbook", "sourceSha256", "nextCustomKey"]:
        lines.append("%s: %s" % [field, JSON.stringify(data[field])])
    lines.append("sheets:")
    for sheet in get_sheets():
        lines.append("  - %s" % JSON.stringify(sheet))
    lines.append("columns:")
    for column in get_columns():
        lines.append("  - name: %s" % JSON.stringify(column["name"]))
        lines.append("    description: %s" % JSON.stringify(column["description"]))
    lines.append("frames:")
    for frame_id in data["frames"]:
        lines.append("  %s:" % JSON.stringify(frame_id))
        var resource: Dictionary = data["frames"][frame_id]
        if resource.has("atlas"):
            lines.append("    atlas: %s" % JSON.stringify(resource["atlas"]))
        else:
            lines.append("    path: %s" % JSON.stringify(resource["path"]))
            lines.append("    sha256: %s" % JSON.stringify(resource["sha256"]))
    lines.append("records:%s" % (" []" if get_records().is_empty() else ""))
    for record in get_records():
        lines.append("  - key: %s" % JSON.stringify(record["key"]))
        if record.has("modernId"):
            lines.append("    modernId: %s" % JSON.stringify(record["modernId"]))
        if record.has("status"):
            lines.append("    status: %s" % JSON.stringify(record["status"]))
        if record.has("accessoryType"):
            lines.append("    accessoryType: %d" % int(record["accessoryType"]))
        lines.append("    sheet: %s" % JSON.stringify(record["sheet"]))
        lines.append("    sourceRow: %d" % int(record["sourceRow"]))
        var values: Dictionary = record["values"]
        lines.append("    values:%s" % (" {}" if values.is_empty() else ""))
        for column in get_columns():
            var field := str(column["name"])
            if values.has(field):
                lines.append("      %s: %s" % [JSON.stringify(field), JSON.stringify(values[field])])
    var text := "\n".join(lines) + "\n"
    var parsed = YAML.parse(text)
    if parsed.has_error() or parsed.get_data() != data:
        return {"error": "装备目录序列化后数据不一致, 已取消保存."}
    return {"text": text}

static func value_text(value) -> String:
    return "" if value == null else str(value)

static func record_title(record: Dictionary) -> String:
    var values: Dictionary = record.get("values", {})
    var title := value_text(values.get("name"))
    return title if not title.is_empty() else "帧 %s" % value_text(values.get("帧ID"))

# 来源工作表和原表分类用于识别首饰资料; 穿戴类型只读取单独保存的 accessoryType.
static func is_accessory_record(record: Dictionary) -> bool:
    return str(record.get("sheet", "")) == "首饰" or value_text(record.get("values", {}).get("分类")).begins_with("首饰.")

static func accessory_type_error(record: Dictionary) -> String:
    if not is_accessory_record(record):
        return "非首饰记录不能配置首饰类型." if record.has("accessoryType") else ""
    var accessory_type = record.get("accessoryType")
    if accessory_type is not int or (int(accessory_type) != 0 and not AccessoryRules.is_valid(int(accessory_type))):
        return "首饰记录必须配置 accessoryType, 只允许六种协议类型或未确认值 0."
    return ""

static func is_valid_atlas(atlas_name: String) -> bool:
    if not atlas_name.begins_with("item/") or atlas_name != atlas_name.strip_edges():
        return false
    var base_name := atlas_name.trim_prefix("item/")
    return (
        not base_name.is_empty() and base_name not in [".", ".."]
        and not base_name.contains("/") and not base_name.contains("\\") and not base_name.contains(":")
        and not base_name.to_lower().ends_with(".png") and not base_name.to_lower().ends_with(".tpsheet")
    )

func _commit_change(before: Dictionary, after: Dictionary, position: int, next_key: int) -> void:
    _history.resize(_history_position)
    var command := {
        "key": str(after["key"] if not after.is_empty() else before["key"]),
        "before": before.duplicate(true),
        "after": after.duplicate(true),
        "position": position,
        "nextBefore": int(data["nextCustomKey"]),
        "nextAfter": next_key,
    }
    _history.append(command)
    _history_position += 1
    _apply_history(command, true)

func _apply_history(command: Dictionary, forward: bool) -> void:
    var key := str(command["key"])
    var current := get_record(key)
    var records := get_records()
    if not current.is_empty():
        records.erase(current)
    var replacement: Dictionary = command["after"] if forward else command["before"]
    if not replacement.is_empty():
        records.insert(mini(int(command["position"]), records.size()), replacement.duplicate(true))
    data["nextCustomKey"] = command["nextAfter"] if forward else command["nextBefore"]
    _rebuild_indexes()
    if get_record(key) == (_saved_record_by_key.get(key, {}) as Dictionary):
        _changed_keys.erase(key)
    else:
        _changed_keys[key] = true

func _rebuild_indexes() -> void:
    _record_by_key.clear()
    _keys_by_original_id.clear()
    _key_by_modern_id.clear()
    _published_count = 0
    _search_by_key.clear()
    for record in get_records():
        var key := str(record["key"])
        _record_by_key[key] = record
        if record.get("modernId") is int:
            _key_by_modern_id[int(record["modernId"])] = key
        if str(record.get("status", "draft")) == "published":
            _published_count += 1
        var values: Dictionary = record["values"]
        var original_id := value_text(values.get("id"))
        if not original_id.is_empty():
            if not _keys_by_original_id.has(original_id):
                _keys_by_original_id[original_id] = []
            _keys_by_original_id[original_id].append(key)
        var terms := PackedStringArray([key, str(record["sheet"]), value_text(record.get("modernId"))])
        if is_accessory_record(record):
            terms.append(AccessoryRules.type_name(int(record.get("accessoryType", 0))))
        for value in values.values():
            terms.append(value_text(value))
        _search_by_key[key] = " ".join(terms).to_lower()

func _validate_structure(root) -> String:
    if root is not Dictionary or root.get("format") is not String or root["format"] != FORMAT:
        return "装备目录格式必须是 %s." % FORMAT
    var root_fields := [
        "format", "sourceWorkbook", "sourceSha256", "nextCustomKey", "sheets", "columns", "frames", "records",
    ]
    if root.size() != root_fields.size():
        return "装备目录的根字段不完整或包含未知字段."
    for field in root_fields:
        if not root.has(field):
            return "装备目录缺少字段: %s" % field
    if root["sourceWorkbook"] is not String or root["sourceSha256"] is not String:
        return "装备目录来源信息必须是字符串."
    if root["nextCustomKey"] is not int or int(root["nextCustomKey"]) < 1:
        return "装备目录 nextCustomKey 必须是正整数."
    if root["sheets"] is not Array or root["sheets"].is_empty():
        return "装备目录必须包含工作表分组."
    var sheets: Dictionary = {}
    for sheet in root["sheets"]:
        if sheet is not String or str(sheet).is_empty() or sheets.has(sheet):
            return "装备目录工作表分组无效或重复."
        sheets[sheet] = true
    if root["columns"] is not Array or root["columns"].size() != 89:
        return "装备目录必须保留原表的 89 个字段定义."
    var fields: Dictionary = {}
    for column in root["columns"]:
        if (
            column is not Dictionary or column.size() != 2
            or column.get("name") is not String or column.get("description") is not String
            or str(column["name"]).is_empty() or fields.has(column["name"])
        ):
            return "装备目录字段定义无效或重复."
        fields[column["name"]] = true
    for required_field in ["帧ID", "帧图片", "分类", "匹配状态", "id", "name"]:
        if not fields.has(required_field):
            return "装备目录缺少原始字段: %s" % required_field
    if root["frames"] is not Dictionary:
        return "装备图片索引必须是对象."
    for frame_id in root["frames"]:
        var resource = root["frames"][frame_id]
        if frame_id is not String or not str(frame_id).is_valid_int() or int(frame_id) <= 0:
            return "装备图片索引的帧 ID 必须是正整数字符串."
        if resource is not Dictionary:
            return "装备图片索引必须是对象."
        if resource.has("atlas"):
            var atlas_name = resource["atlas"]
            if resource.size() != 1 or atlas_name is not String or not is_valid_atlas(str(atlas_name)):
                return "装备图集引用必须使用 item/<图集名>."
            continue
        if resource.size() != 2:
            return "装备单张 PNG 索引必须包含 path 和 sha256."
        if resource.get("path") is not String or resource["path"] != PREVIEW_PREFIX + str(frame_id) + ".png":
            return "装备图片必须使用 previews/<帧 ID>.png 路径."
        if resource.get("sha256") is not String or str(resource["sha256"]).length() != 64:
            return "装备图片必须保留完整 SHA256."
        for character in str(resource["sha256"]):
            if character not in "0123456789abcdef":
                return "装备图片 SHA256 包含非法字符."
    if root["records"] is not Array:
        return "装备目录 records 必须是数组."
    var keys: Dictionary = {}
    var modern_ids: Dictionary = {}
    for record in root["records"]:
        if record is not Dictionary or record.size() < 4 or record.size() > 7:
            return "装备记录必须包含 key, sheet, sourceRow 和 values."
        for field in record:
            if str(field) not in ["key", "sheet", "sourceRow", "values", "modernId", "status", "accessoryType"]:
                return "装备记录包含未知字段: %s" % str(field)
        var key = record.get("key")
        if key is not String or str(key).is_empty() or keys.has(key):
            return "装备记录稳定键无效或重复."
        keys[key] = true
        var status = record.get("status", "draft")
        if status is not String or str(status) not in ["draft", "published"]:
            return "装备记录 %s 的状态必须是 draft 或 published." % key
        if record.get("values") is not Dictionary:
            return "装备记录 %s 的字段值必须是对象." % key
        var type_error := accessory_type_error(record)
        if not type_error.is_empty():
            return "%s: %s" % [key, type_error]
        var modern_id = record.get("modernId")
        var id_error := MakeArmorRuntime.modern_id_error(modern_id, record)
        if not id_error.is_empty():
            return "%s: %s" % [key, id_error]
        if modern_id is int:
            if modern_ids.has(modern_id):
                return "现代装备 ID %d 重复: %s, %s." % [int(modern_id), modern_ids[modern_id], key]
            modern_ids[modern_id] = key
        if record.get("sheet") is not String or not sheets.has(record["sheet"]):
            return "装备记录 %s 的工作表分组无效." % key
        if record.get("sourceRow") is not int or int(record["sourceRow"]) < 0:
            return "装备记录 %s 的来源行必须是非负整数." % key
        if str(key).begins_with("custom:"):
            var sequence := str(key).trim_prefix("custom:")
            if not sequence.is_valid_int() or int(sequence) <= 0 or int(sequence) >= int(root["nextCustomKey"]):
                return "装备记录 %s 超出自定义键序列." % key
        elif not str(key).begins_with("source:"):
            return "装备记录 %s 使用未知稳定键格式." % key
        for field in record["values"]:
            var value = record["values"][field]
            if not fields.has(field) or (value is not String and value is not int):
                return "装备记录 %s 包含未知字段或非文本/整数值." % key
    return ""

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
