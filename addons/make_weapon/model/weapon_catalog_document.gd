@tool
class_name MakeWeaponCatalogDocument
extends RefCounted

var file_path := ""
var source_text := ""
var source_fingerprint := ""
var original_data: Dictionary = {}
var data: Dictionary = {}
var last_error := ""

var _record_by_key: Dictionary = {}

func load_default_file() -> Error:
    return load_file(ProjectSettings.globalize_path(MakeWeaponSchema.DEFAULT_CATALOG_PATH))

func load_file(path: String) -> Error:
    if not FileAccess.file_exists(path):
        return _fail("武器目录不存在: %s" % path, ERR_FILE_NOT_FOUND)
    return load_text(FileAccess.get_file_as_string(path), path)

func load_text(text: String, path := "") -> Error:
    var parsed := _parse_yaml(text, path if not path.is_empty() else "内存武器目录")
    if parsed.has("error"):
        return _fail(str(parsed["error"]), ERR_PARSE_ERROR)
    var normalized := _normalize_root(parsed["data"] as Dictionary)
    if normalized.has("error"):
        return _fail(str(normalized["error"]), ERR_INVALID_DATA)
    var root := normalized["data"] as Dictionary
    var validation_error := _validate_structure(root)
    if not validation_error.is_empty():
        return _fail(validation_error, ERR_INVALID_DATA)
    file_path = path
    source_text = text
    source_fingerprint = text.sha256_text()
    original_data = root.duplicate(true)
    data = root.duplicate(true)
    _rebuild_index()
    last_error = ""
    return OK

func is_dirty() -> bool:
    return data != original_data

func has_external_change() -> bool:
    if file_path.is_empty() or not FileAccess.file_exists(file_path):
        return true
    return FileAccess.get_file_as_string(file_path).sha256_text() != source_fingerprint

func get_records() -> Array:
    return data.get("weapons", []) as Array

func get_record(key: String) -> Dictionary:
    return _record_by_key.get(key, {}) as Dictionary

func get_count_by_status(status: String) -> int:
    var count := 0
    for raw_record in get_records():
        if str((raw_record as Dictionary).get("status", "")) == status:
            count += 1
    return count

func set_record_value(key: String, field: String, value) -> Error:
    if field not in MakeWeaponSchema.RECORD_FIELDS:
        return _fail("未知武器目录字段: %s" % field, ERR_INVALID_PARAMETER)
    if field in ["key", "originalId"]:
        return _fail("稳定键和原版ID不可修改: %s" % field, ERR_UNAUTHORIZED)
    var record := get_record(key)
    if record.is_empty():
        return _fail("武器目录条目不存在: %s" % key, ERR_DOES_NOT_EXIST)
    var previous = record.get(field)
    record[field] = value
    var validation_error := _validate_structure(data)
    if not validation_error.is_empty():
        record[field] = previous
        return _fail(validation_error, ERR_INVALID_DATA)
    last_error = ""
    return OK

func set_status(key: String, status: String) -> Error:
    if status not in ["draft", "published"]:
        return _fail("武器状态必须是draft或published.", ERR_INVALID_PARAMETER)
    return set_record_value(key, "status", status)

func add_weapon(weapon_type: String) -> Dictionary:
    if weapon_type not in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        _fail("新增武器类型无效: %s" % weapon_type, ERR_INVALID_PARAMETER)
        return {}
    var sequence := int(data.get("nextCustomKey", 1))
    var key := "custom:%d" % sequence
    while _record_by_key.has(key):
        sequence += 1
        key = "custom:%d" % sequence
    var record := MakeWeaponSchema.new_record(key, weapon_type)
    get_records().append(record)
    data["nextCustomKey"] = sequence + 1
    _rebuild_index()
    last_error = ""
    return record

func remove_weapon(key: String) -> Error:
    if not _record_by_key.has(key):
        return _fail("武器目录条目不存在: %s" % key, ERR_DOES_NOT_EXIST)
    var records := get_records()
    for index in range(records.size()):
        if str((records[index] as Dictionary).get("key", "")) == key:
            records.remove_at(index)
            _rebuild_index()
            last_error = ""
            return OK
    return _fail("武器目录索引不一致: %s" % key, ERR_BUG)

func render() -> Dictionary:
    var validation_error := _validate_structure(data)
    if not validation_error.is_empty():
        return {"error": validation_error}
    var records := get_records().duplicate(true)
    records.sort_custom(_record_less)
    var lines := PackedStringArray([
        "format: %s" % _yaml_string(MakeWeaponSchema.CATALOG_FORMAT),
        "nextCustomKey: %d" % int(data["nextCustomKey"]),
        "weapons:",
    ])
    for raw_record in records:
        _append_rendered_record(lines, raw_record as Dictionary)
    var text := "\n".join(lines) + "\n"
    var checked := MakeWeaponCatalogDocument.new()
    var check_error := checked.load_text(text)
    if check_error != OK:
        return {"error": "武器目录渲染结果无法重新解析: %s" % checked.last_error}
    return {"text": text, "data": checked.data}

func accept_saved(rendered_text: String) -> Error:
    return load_text(rendered_text, file_path)

func _normalize_root(root: Dictionary) -> Dictionary:
    var allowed_root_fields := ["format", "nextCustomKey", "weapons"]
    for raw_field in root.keys():
        if str(raw_field) not in allowed_root_fields:
            return {"error": "武器目录根节点包含未知字段: %s" % str(raw_field)}
    if root.get("format") != MakeWeaponSchema.CATALOG_FORMAT:
        return {"error": "武器目录格式版本无效: %s" % str(root.get("format"))}
    if root.get("nextCustomKey") is not int:
        return {"error": "武器目录nextCustomKey必须是整数."}
    var raw_records = root.get("weapons")
    if raw_records is not Array:
        return {"error": "武器目录weapons必须是数组."}
    var records: Array = []
    for index in range((raw_records as Array).size()):
        var raw_record = (raw_records as Array)[index]
        if raw_record is not Dictionary:
            return {"error": "武器目录第%d条记录必须是对象." % (index + 1)}
        var normalized := _normalize_record(raw_record as Dictionary, index)
        if normalized.has("error"):
            return normalized
        records.append(normalized["data"])
    return {
        "data": {
            "format": MakeWeaponSchema.CATALOG_FORMAT,
            "nextCustomKey": int(root["nextCustomKey"]),
            "weapons": records,
        }
    }

func _normalize_record(raw_record: Dictionary, index: int) -> Dictionary:
    for raw_field in raw_record.keys():
        if str(raw_field) not in MakeWeaponSchema.RECORD_FIELDS:
            return {"error": "武器目录第%d条记录包含未知字段: %s" % [index + 1, str(raw_field)]}
    for required_field in ["key", "status", "weaponType", "idTier"]:
        if not raw_record.has(required_field):
            return {"error": "武器目录第%d条记录缺少%s." % [index + 1, required_field]}
    var key_value = raw_record.get("key")
    var type_value = raw_record.get("weaponType")
    if key_value is not String or type_value is not String:
        return {"error": "武器目录第%d条记录的key和weaponType必须是字符串." % (index + 1)}
    var record := MakeWeaponSchema.new_record(str(key_value), str(type_value))
    for field in MakeWeaponSchema.RECORD_FIELDS:
        if raw_record.has(field):
            record[field] = raw_record[field]
    return {"data": record}

func _validate_structure(root: Dictionary) -> String:
    if root.get("format") != MakeWeaponSchema.CATALOG_FORMAT:
        return "武器目录格式版本无效."
    var next_custom_key = root.get("nextCustomKey")
    if next_custom_key is not int or int(next_custom_key) <= 0:
        return "武器目录nextCustomKey必须是正整数."
    var records = root.get("weapons")
    if records is not Array or (records as Array).is_empty():
        return "武器目录weapons必须是非空数组."

    var keys: Dictionary = {}
    var original_ids: Dictionary = {}
    var modern_ids: Dictionary = {}
    var max_custom_sequence := 0
    for index in range((records as Array).size()):
        var raw_record = (records as Array)[index]
        if raw_record is not Dictionary:
            return "武器目录第%d条记录必须是对象." % (index + 1)
        var record := raw_record as Dictionary
        var label := "武器目录第%d条" % (index + 1)
        var key_value = record.get("key")
        if key_value is not String or str(key_value).is_empty():
            return "%s稳定键必须是非空字符串." % label
        var key := str(key_value)
        if keys.has(key):
            return "武器目录稳定键重复: %s" % key
        keys[key] = true

        var status_value = record.get("status")
        if status_value is not String or str(status_value) not in ["draft", "published"]:
            return "%s状态无效: %s" % [key, str(status_value)]
        var weapon_type_value = record.get("weaponType")
        if weapon_type_value is not String or str(weapon_type_value) not in MakeWeaponSchema.WEAPON_TYPE_ORDER:
            return "%s武器类型无效: %s" % [key, str(weapon_type_value)]
        var weapon_type := str(weapon_type_value)
        var id_tier = record.get("idTier")
        if id_tier is not int or int(id_tier) < 0 or int(id_tier) > 99:
            return "%s ID层级必须是[0,99]整数." % key

        var original_id = record.get("originalId")
        if key.begins_with("legacy:"):
            var suffix := key.trim_prefix("legacy:")
            if not suffix.is_valid_int() or int(suffix) < 0:
                return "原版武器稳定键无效: %s" % key
            if original_id is not int or int(original_id) != int(suffix):
                return "%s的originalId必须与稳定键一致." % key
            if original_ids.has(int(original_id)):
                return "原版武器ID重复: %d" % int(original_id)
            original_ids[int(original_id)] = true
        elif key.begins_with("custom:"):
            var suffix := key.trim_prefix("custom:")
            if not suffix.is_valid_int() or int(suffix) <= 0:
                return "自定义武器稳定键无效: %s" % key
            if original_id != null:
                return "%s自定义武器不能配置originalId." % key
            max_custom_sequence = maxi(max_custom_sequence, int(suffix))
        else:
            return "武器稳定键必须以legacy:或custom:开头: %s" % key

        var modern_id = record.get("modernId")
        if modern_id != null:
            if modern_id is not int:
                return "%s modernId必须是整数或null." % key
            if not MakeWeaponSchema.is_modern_id_in_type(int(modern_id), weapon_type):
                var definition := MakeWeaponSchema.type_definition(weapon_type)
                return "%s modernId越界: %d, 允许[%d,%d]." % [
                    key,
                    int(modern_id),
                    int(definition["idMin"]),
                    int(definition["idMax"]),
                ]
            if modern_ids.has(int(modern_id)):
                return "现代武器ID重复: %d" % int(modern_id)
            modern_ids[int(modern_id)] = key

        var frame_id = record.get("frameId")
        if frame_id != null and (frame_id is not int or int(frame_id) <= 0):
            return "%s frameId必须是正整数或null." % key
        for field in MakeWeaponSchema.TEXT_FIELDS:
            if record.get(field) is not String:
                return "%s %s必须是字符串." % [key, field]
        for field in MakeWeaponSchema.INTEGER_FIELDS:
            if record.get(field) is not int:
                return "%s %s必须是整数." % [key, field]
        for field in MakeWeaponSchema.NON_NEGATIVE_FIELDS:
            if int(record.get(field, 0)) < 0:
                return "%s %s不能为负数." % [key, field]
        if int(record["profession"]) > 3:
            return "%s profession必须位于[0,3]." % key
        if int(record["elementType"]) > 4:
            return "%s elementType必须位于[0,4]." % key
        if int(record["elementValue"]) > 10:
            return "%s elementValue必须位于[0,10]." % key
        if int(record["elementType"]) == 0 and int(record["elementValue"]) != 0:
            return "%s无元素时elementValue必须为0." % key
        if int(record["magicId"]) == 0 and int(record["magicMp"]) != 0:
            return "%s无附带魔法时magicMp必须为0." % key
        for range_definition in MakeWeaponSchema.RANGE_FIELDS:
            var minimum_field := str(range_definition[0])
            var maximum_field := str(range_definition[1])
            if int(record[minimum_field]) > int(record[maximum_field]):
                return "%s %s范围无效: min=%d, max=%d." % [
                    key,
                    str(range_definition[2]),
                    int(record[minimum_field]),
                    int(record[maximum_field]),
                ]
    if int(next_custom_key) <= max_custom_sequence:
        return "nextCustomKey必须大于现有自定义武器序号%d." % max_custom_sequence
    return ""

func _append_rendered_record(lines: PackedStringArray, record: Dictionary) -> void:
    lines.append("  - key: %s" % _yaml_string(str(record["key"])))
    lines.append("    status: %s" % _yaml_string(str(record["status"])))
    lines.append("    weaponType: %s" % _yaml_string(str(record["weaponType"])))
    lines.append("    idTier: %d" % int(record["idTier"]))
    if record.get("originalId") is int:
        lines.append("    originalId: %d" % int(record["originalId"]))
    if record.get("modernId") is int:
        lines.append("    modernId: %d" % int(record["modernId"]))
    if record.get("frameId") is int:
        lines.append("    frameId: %d" % int(record["frameId"]))
    for field in MakeWeaponSchema.TEXT_FIELDS:
        var value := str(record[field])
        if not value.is_empty():
            lines.append("    %s: %s" % [field, _yaml_string(value)])
    for field in MakeWeaponSchema.INTEGER_FIELDS:
        var value := int(record[field])
        if value != 0:
            lines.append("    %s: %d" % [field, value])

func _record_less(left_value, right_value) -> bool:
    var left := left_value as Dictionary
    var right := right_value as Dictionary
    var left_type := MakeWeaponSchema.type_index(str(left["weaponType"]))
    var right_type := MakeWeaponSchema.type_index(str(right["weaponType"]))
    if left_type != right_type:
        return left_type < right_type
    if int(left["idTier"]) != int(right["idTier"]):
        return int(left["idTier"]) < int(right["idTier"])
    var left_modern := int(left["modernId"]) if left.get("modernId") is int else 2_147_483_647
    var right_modern := int(right["modernId"]) if right.get("modernId") is int else 2_147_483_647
    if left_modern != right_modern:
        return left_modern < right_modern
    var left_original := int(left["originalId"]) if left.get("originalId") is int else 2_147_483_647
    var right_original := int(right["originalId"]) if right.get("originalId") is int else 2_147_483_647
    if left_original != right_original:
        return left_original < right_original
    return str(left["key"]) < str(right["key"])

func _parse_yaml(text: String, label: String) -> Dictionary:
    var result = YAML.parse(text)
    if result.has_error():
        return {"error": "YAML解析失败: %s, %s" % [label, result.get_error()]}
    var root = result.get_data()
    if root is not Dictionary:
        return {"error": "YAML根节点必须是对象: %s" % label}
    return {"data": root}

func _rebuild_index() -> void:
    _record_by_key.clear()
    for raw_record in get_records():
        var record := raw_record as Dictionary
        _record_by_key[str(record["key"])] = record

func _yaml_string(value: String) -> String:
    return JSON.stringify(value)

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
