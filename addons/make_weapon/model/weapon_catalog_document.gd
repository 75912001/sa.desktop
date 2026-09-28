@tool
class_name MakeWeaponCatalogDocument
extends RefCounted

var file_path := ""
var source_text := ""
var source_fingerprint := ""
var original_data: Dictionary = {}
var data: Dictionary = {}
var last_error := ""

var _record_by_identity: Dictionary = {}
var weapon_type := ""

const HEADER := """# 武器-源配置
# 由 sa.desktop/addons/make_weapon 编辑器确定性生成, 不要手工编辑.
# 本文件只维护一种武器及其可配置字段导出归属; 保存目录与导出双版本会统一处理全部8个文件.
#
# 顶层字段:
#   format         配置格式版本, 当前 sa-weapon-catalog-v3.
#   status         武器目录整体编辑状态: published 发布 / draft 草稿.
#   note           武器目录整体备注, 不进入C/S运行配置.
#   field_targets  可配置字段归属: both 双端都写 / server 仅服务端 / client 仅客户端.
#   weapons        武器记录数组.
#
# 记录字段:
#   status       published 已发布(才会导出运行配置) / draft 草稿; 删除操作直接移除记录, 保存后永久生效.
#   weaponType   武器分类: weaponClaw 爪 / weaponAxe 斧 / weaponStaff 棍 / weaponSpear 枪 /
#                weaponBow 弓 / weaponBoomerang 回旋镖 / weaponThrowingAxe 投掷斧 /
#                weaponThrowingStone 投掷石.
#   idTier       武器等级: 1 原版直迁 / 2 扩展.
#   originalId   原版资料 ID; 没有对应资料时为 null 或省略.
#   id           程序使用的唯一 ID, 必须落在所属分类区间(爪 3900000-3909999, 斧 3910000-3919999, ...).
#   frameId      图集帧 ID, 决定 sprite 输出与列表缩略图.
#   范围字段     使用 [min, max] 二元素数组; 确定性归属见 weapon_schema.gd, 其余见 field_targets."""

func load_file(path: String, expected_weapon_type := "") -> Error:
    if not FileAccess.file_exists(path):
        return _fail("武器目录不存在: %s" % path, ERR_FILE_NOT_FOUND)
    return load_text(FileAccess.get_file_as_string(path), path, expected_weapon_type)

func load_text(text: String, path := "", expected_weapon_type := "") -> Error:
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
    if not expected_weapon_type.is_empty():
        for raw_record in root["weapons"]:
            if str((raw_record as Dictionary)["weaponType"]) != expected_weapon_type:
                return _fail("武器目录包含其他类型记录, 文件类型:%s 记录类型:%s" % [
                    expected_weapon_type,
                    str((raw_record as Dictionary)["weaponType"]),
                ], ERR_INVALID_DATA)
    weapon_type = expected_weapon_type
    if weapon_type.is_empty() and not (root["weapons"] as Array).is_empty():
        weapon_type = str((root["weapons"][0] as Dictionary)["weaponType"])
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

func get_record(identity: String) -> Dictionary:
    return _record_by_identity.get(identity, {}) as Dictionary

func get_record_identity(record: Dictionary) -> String:
    if record.get("id") is int:
        return "id:%d" % int(record["id"])
    if record.get("originalId") is int:
        return "original:%d" % int(record["originalId"])
    return ""

func get_count_by_status(status: String) -> int:
    var count := 0
    for raw_record in get_records():
        if str((raw_record as Dictionary).get("status", "")) == status:
            count += 1
    return count

func set_record_value(identity: String, field: String, value) -> Error:
    if field not in MakeWeaponSchema.RECORD_FIELDS:
        return _fail("未知武器目录字段: %s" % field, ERR_INVALID_PARAMETER)
    if field in ["originalId", "originalPrice"]:
        return _fail("原版参考字段不可修改: %s" % field, ERR_UNAUTHORIZED)
    var record := get_record(identity)
    if record.is_empty():
        return _fail("武器目录条目不存在: %s" % identity, ERR_DOES_NOT_EXIST)
    var previous = record.get(field)
    record[field] = value
    var validation_error := _validate_structure(data)
    if not validation_error.is_empty():
        record[field] = previous
        return _fail(validation_error, ERR_INVALID_DATA)
    if field == "id":
        _rebuild_index()
    last_error = ""
    return OK

func set_status(identity: String, status: String) -> Error:
    if status not in ["draft", "published"]:
        return _fail("武器状态必须是draft/published.", ERR_INVALID_PARAMETER)
    return set_record_value(identity, "status", status)

func add_weapon(weapon_type: String, id: int) -> Dictionary:
    if weapon_type not in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        _fail("新增武器类型无效: %s" % weapon_type, ERR_INVALID_PARAMETER)
        return {}
    if not MakeWeaponSchema.is_id_in_type(id, weapon_type):
        _fail("新增武器ID不属于所选武器类型: %d" % id, ERR_INVALID_PARAMETER)
        return {}
    if _record_by_identity.has("id:%d" % id):
        _fail("武器ID重复: %d" % id, ERR_ALREADY_EXISTS)
        return {}
    var record := MakeWeaponSchema.new_record(weapon_type, id)
    get_records().append(record)
    _rebuild_index()
    last_error = ""
    return record

func remove_weapon(identity: String) -> Error:
    var record := get_record(identity)
    if record.is_empty():
        return _fail("武器目录条目不存在: %s" % identity, ERR_DOES_NOT_EXIST)
    var records := get_records()
    for index in range(records.size()):
        if records[index] == record:
            records.remove_at(index)
            _rebuild_index()
            last_error = ""
            return OK
    return _fail("武器目录索引不一致: %s" % identity, ERR_BUG)

func render() -> Dictionary:
    var validation_error := _validate_structure(data)
    if not validation_error.is_empty():
        return {"error": validation_error}
    var records := get_records().duplicate(true)
    records.sort_custom(_record_less)
    var lines := PackedStringArray()
    lines.append_array(HEADER.trim_suffix("\n").split("\n"))
    lines.append_array([
        "format: %s" % _yaml_string(MakeWeaponSchema.CATALOG_FORMAT),
        "status: %s" % _yaml_string(str(data.get("status", "draft"))),
        "note: %s" % _yaml_string(str(data.get("note", ""))),
        "field_targets:",
    ])
    for field in MakeWeaponSchema.FIELD_TARGETS:
        var label := str(MakeWeaponSchema.FIELD_LABELS.get(field, ""))
        var line := "  %s: %s" % [field, str((data["field_targets"] as Dictionary).get(field, MakeWeaponSchema.field_target(field)))]
        if not label.is_empty():
            line += "  # %s" % label
        lines.append(line)
    lines.append("weapons:")
    for raw_record in records:
        _append_rendered_record(lines, raw_record as Dictionary)
    var text := "\n".join(lines) + "\n"
    var checked := MakeWeaponCatalogDocument.new()
    var check_error := checked.load_text(text)
    if check_error != OK:
        return {"error": "武器目录渲染结果无法重新解析: %s" % checked.last_error}
    return {"text": text, "data": checked.data}

func accept_saved(rendered_text: String) -> Error:
    return load_text(rendered_text, file_path, weapon_type)

func _normalize_root(root: Dictionary) -> Dictionary:
    var allowed_root_fields := ["format", "status", "note", "weapons", "field_targets"]
    for raw_field in root.keys():
        if str(raw_field) not in allowed_root_fields:
            return {"error": "武器目录根节点包含未知字段: %s" % str(raw_field)}
    if root.get("format") != MakeWeaponSchema.CATALOG_FORMAT:
        return {"error": "武器目录格式版本无效: %s" % str(root.get("format"))}
    var status = root.get("status", "draft")
    if status is not String or str(status) not in ["published", "draft"]:
        return {"error": "武器目录顶层status必须是published/draft."}
    var note = root.get("note", "")
    if note is not String:
        return {"error": "武器目录顶层note必须是字符串."}
    var field_targets := _normalize_field_targets(root.get("field_targets"))
    if field_targets.has("error"):
        return field_targets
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
            "status": str(status),
            "note": str(note),
            "field_targets": field_targets["data"],
            "weapons": records,
        }
    }

func get_document_status() -> String:
    return str(data.get("status", "draft"))

func set_document_status(status: String) -> Error:
    if status not in ["published", "draft"]:
        return _fail("武器目录整体状态必须是published/draft.", ERR_INVALID_PARAMETER)
    data["status"] = status
    last_error = ""
    return OK

func get_note() -> String:
    return str(data.get("note", ""))

func set_note(note: String) -> void:
    data["note"] = note

func _normalize_field_targets(raw_targets) -> Dictionary:
    var result := MakeWeaponSchema.FIELD_TARGETS.duplicate(true)
    if raw_targets == null:
        return {"data": result}
    if raw_targets is not Dictionary:
        return {"error": "武器目录 field_targets 必须是对象."}
    for raw_field in raw_targets.keys():
        var field := str(raw_field)
        if field not in MakeWeaponSchema.FIELD_TARGETS:
            return {"error": "武器目录 field_targets 包含固定或未知字段: %s" % field}
        var target := str(raw_targets[raw_field])
        if target not in ["client", "server", "both"]:
            return {"error": "武器目录 field_targets.%s 必须是 client/server/both." % field}
        result[field] = target
    return {"data": result}

# 可配置字段读取当前目录归属; 确定性字段始终返回 schema 固定值.
func get_field_target(field: String) -> String:
    if not MakeWeaponSchema.is_field_target_configurable(field):
        return MakeWeaponSchema.field_target(field)
    return str(data.get("field_targets", {}).get(field, MakeWeaponSchema.field_target(field)))

func set_field_target(field: String, target: String) -> Error:
    if not MakeWeaponSchema.is_field_target_configurable(field):
        return _fail("固定或未知武器运行字段不可设置导出归属: %s" % field, ERR_INVALID_PARAMETER)
    if target not in ["client", "server", "both"]:
        return _fail("字段归属必须是 client/server/both: %s" % target, ERR_INVALID_PARAMETER)
    (data["field_targets"] as Dictionary)[field] = target
    last_error = ""
    return OK

func _normalize_record(raw_record: Dictionary, index: int) -> Dictionary:
    for raw_field in raw_record.keys():
        if str(raw_field) not in MakeWeaponSchema.RECORD_FIELDS:
            return {"error": "武器目录第%d条记录包含未知字段: %s" % [index + 1, str(raw_field)]}
    for required_field in ["status", "weaponType", "idTier"]:
        if not raw_record.has(required_field):
            return {"error": "武器目录第%d条记录缺少%s." % [index + 1, required_field]}
    var type_value = raw_record.get("weaponType")
    if type_value is not String:
        return {"error": "武器目录第%d条记录的weaponType必须是字符串." % (index + 1)}
    var record := MakeWeaponSchema.new_record(str(type_value), raw_record.get("id"))
    for field in MakeWeaponSchema.RECORD_FIELDS:
        if raw_record.has(field):
            record[field] = raw_record[field]
    return {"data": record}

func _validate_structure(root: Dictionary) -> String:
    if root.get("format") != MakeWeaponSchema.CATALOG_FORMAT:
        return "武器目录格式版本无效."
    if root.get("status") is not String or str(root.get("status")) not in ["published", "draft"]:
        return "武器目录顶层status必须是published/draft."
    if root.get("note") is not String:
        return "武器目录顶层note必须是字符串."
    var records = root.get("weapons")
    if records is not Array or (records as Array).is_empty():
        return "武器目录weapons必须是非空数组."

    var original_ids: Dictionary = {}
    var ids: Dictionary = {}
    for index in range((records as Array).size()):
        var raw_record = (records as Array)[index]
        if raw_record is not Dictionary:
            return "武器目录第%d条记录必须是对象." % (index + 1)
        var record := raw_record as Dictionary
        var label := "武器目录第%d条" % (index + 1)
        var identity := get_record_identity(record)
        if identity.is_empty():
            return "%s必须至少配置ID或原版ID." % label

        var status_value = record.get("status")
        if status_value is not String or str(status_value) not in ["draft", "published"]:
            return "%s状态无效: %s" % [identity, str(status_value)]
        var is_published := str(status_value) == "published"
        var weapon_type_value = record.get("weaponType")
        if weapon_type_value is not String or str(weapon_type_value) not in MakeWeaponSchema.WEAPON_TYPE_ORDER:
            return "%s武器类型无效: %s" % [identity, str(weapon_type_value)]
        var weapon_type := str(weapon_type_value)
        var id_tier = record.get("idTier")
        if id_tier is not int:
            return "%s武器等级必须是整数." % identity
        if is_published and (int(id_tier) < 0 or int(id_tier) > 99):
            return "%s武器等级必须是[0,99]整数." % identity

        var original_id = record.get("originalId")
        if original_id != null:
            if original_id is not int:
                return "%s originalId必须是整数或null." % identity
            if is_published and int(original_id) < 0:
                return "%s originalId必须是非负整数或null." % identity
            if original_ids.has(int(original_id)):
                return "原版武器ID重复: %d" % int(original_id)
            original_ids[int(original_id)] = true

        var original_price = record.get("originalPrice")
        if original_price != null and (original_price is not int or int(original_price) < 0):
            return "%s originalPrice必须是非负整数或null." % identity

        var id = record.get("id")
        if id != null:
            if id is not int:
                return "%s ID必须是整数或null." % identity
            if is_published and not MakeWeaponSchema.is_id_in_type(int(id), weapon_type):
                var definition := MakeWeaponSchema.type_definition(weapon_type)
                return "%s ID越界: %d, 允许[%d,%d]." % [
                    identity,
                    int(id),
                    int(definition["idMin"]),
                    int(definition["idMax"]),
                ]
            if ids.has(int(id)):
                return "武器ID重复: %d" % int(id)
            ids[int(id)] = identity

        var frame_id = record.get("frameId")
        if frame_id != null and frame_id is not int:
            return "%s frameId必须是整数或null." % identity
        if is_published and frame_id is int and int(frame_id) <= 0:
            return "%s frameId必须是正整数或null." % identity
        for field in MakeWeaponSchema.TEXT_FIELDS:
            if record.get(field) is not String:
                return "%s %s必须是字符串." % [identity, field]
        for field in MakeWeaponSchema.INTEGER_FIELDS:
            if record.get(field) is not int:
                return "%s %s必须是整数." % [identity, field]
        if is_published:
            for field in MakeWeaponSchema.NON_NEGATIVE_FIELDS:
                if int(record.get(field, 0)) < 0:
                    return "%s %s不能为负数." % [identity, field]
        for field in MakeWeaponSchema.RANGE_FIELDS:
            var range_value = record.get(field)
            if range_value is not Array or (range_value as Array).size() != 2:
                return "%s %s必须是包含最小值和最大值的二元素数组." % [identity, field]
            if range_value[0] is not int or range_value[1] is not int:
                return "%s %s的最小值和最大值必须是整数." % [identity, field]
            if is_published and field in MakeWeaponSchema.NON_NEGATIVE_RANGE_FIELDS and (
                int(range_value[0]) < 0 or int(range_value[1]) < 0
            ):
                return "%s %s不能为负数." % [identity, field]
            if is_published and int(range_value[0]) > int(range_value[1]):
                return "%s %s范围无效: min=%d, max=%d." % [
                    identity,
                    str(MakeWeaponSchema.FIELD_LABELS[field]),
                    int(range_value[0]),
                    int(range_value[1]),
                ]
        if is_published and int(record["profession"]) > 3:
            return "%s profession必须位于[0,3]." % identity
        if is_published and int(record["elementType"]) > 4:
            return "%s elementType必须位于[0,4]." % identity
        if is_published and not MakeWeaponSchema.is_element_value_valid(
            int(record["elementType"]), int(record["elementValue"])
        ):
            return "%s无元素时elementValue必须为0; 非无元素时必须是[10,100]内10的整数倍." % identity
        if is_published and int(record["magicId"]) == 0 and int(record["magicMp"]) != 0:
            return "%s无附带魔法时magicMp必须为0." % identity
    return ""

func _append_rendered_record(lines: PackedStringArray, record: Dictionary) -> void:
    lines.append("  - status: %s" % _yaml_string(str(record["status"])))
    lines.append("    weaponType: %s" % _yaml_string(str(record["weaponType"])))
    lines.append("    idTier: %d" % int(record["idTier"]))
    if record.get("originalId") is int:
        lines.append("    originalId: %d" % int(record["originalId"]))
    if record.get("id") is int:
        lines.append("    id: %d" % int(record["id"]))
    if record.get("frameId") is int:
        lines.append("    frameId: %d" % int(record["frameId"]))
    if record.get("originalPrice") is int:
        lines.append("    originalPrice: %d" % int(record["originalPrice"]))
    for field in MakeWeaponSchema.TEXT_FIELDS:
        var value := str(record[field])
        if not value.is_empty():
            lines.append("    %s: %s" % [field, _yaml_string(value)])
    for field in MakeWeaponSchema.INTEGER_FIELDS:
        var value := int(record[field])
        if value != 0:
            lines.append("    %s: %d" % [field, value])
    for field in MakeWeaponSchema.RANGE_FIELDS:
        var range_value := record[field] as Array
        if int(range_value[0]) != 0 or int(range_value[1]) != 0:
            lines.append("    %s: [%d, %d]" % [field, int(range_value[0]), int(range_value[1])])

func _record_less(left_value, right_value) -> bool:
    var left := left_value as Dictionary
    var right := right_value as Dictionary
    var left_type := MakeWeaponSchema.type_index(str(left["weaponType"]))
    var right_type := MakeWeaponSchema.type_index(str(right["weaponType"]))
    if left_type != right_type:
        return left_type < right_type
    if int(left["idTier"]) != int(right["idTier"]):
        return int(left["idTier"]) < int(right["idTier"])
    var left_id := int(left["id"]) if left.get("id") is int else 2_147_483_647
    var right_id := int(right["id"]) if right.get("id") is int else 2_147_483_647
    if left_id != right_id:
        return left_id < right_id
    var left_original := int(left["originalId"]) if left.get("originalId") is int else 2_147_483_647
    var right_original := int(right["originalId"]) if right.get("originalId") is int else 2_147_483_647
    if left_original != right_original:
        return left_original < right_original
    return get_record_identity(left) < get_record_identity(right)

func _parse_yaml(text: String, label: String) -> Dictionary:
    var result = YAML.parse(text)
    if result.has_error():
        return {"error": "YAML解析失败: %s, %s" % [label, result.get_error()]}
    var root = result.get_data()
    if root is not Dictionary:
        return {"error": "YAML根节点必须是对象: %s" % label}
    return {"data": root}

func _rebuild_index() -> void:
    _record_by_identity.clear()
    for raw_record in get_records():
        var record := raw_record as Dictionary
        _record_by_identity[get_record_identity(record)] = record

func _yaml_string(value: String) -> String:
    return JSON.stringify(value)

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
