@tool
class_name MakeWeaponRuntimeRenderer
extends RefCounted

const TARGET_SERVER := "server"
const TARGET_CLIENT := "client"

const HEADER := """# 武器-配置
# 本文件由 sa.desktop/addons/make_weapon 从对应的 config.raw/道具.武器.xxx.yaml 确定性生成, 不要手工编辑.
# 仅导出 status=published 且通过完整字段和资源校验的条目; 确定性字段与RAW可配置字段共同裁剪出双版本.
# 字段契约、ID区间和商店规则见 config/README.md.

"""

var last_error := ""

func render(catalog: MakeWeaponCatalogDocument, target := TARGET_SERVER) -> Dictionary:
    if catalog == null:
        return _fail_result("武器目录文档为空.")
    var weapon_type := catalog.weapon_type
    if weapon_type.is_empty() and not catalog.get_records().is_empty():
        weapon_type = str((catalog.get_records()[0] as Dictionary).get("weaponType", ""))
    if weapon_type not in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        return _fail_result("武器目录文件类型无效: %s" % weapon_type)
    var lines := PackedStringArray()
    lines.append_array(HEADER.trim_suffix("\n").split("\n"))
    lines.append("items:")
    var definition := MakeWeaponSchema.type_definition(weapon_type)
    lines.append("  # 武器.%s" % str(definition["label"]))
    lines.append("  # 数据源: %s" % MakeWeaponSchema.catalog_path(weapon_type).get_file())
    lines.append("  %s:" % weapon_type)
    var records := _published_records(catalog, weapon_type)
    for record in records:
        _append_runtime_record(lines, record, catalog, target)
    var text := "\n".join(lines) + "\n"
    var parsed := parse(text, weapon_type)
    if parsed.has("error"):
        return parsed
    last_error = ""
    return {"text": text, "data": parsed["data"]}

func render_entry_preview(
    record: Dictionary,
    catalog: MakeWeaponCatalogDocument = null,
    target := TARGET_SERVER
) -> String:
    var lines := PackedStringArray()
    if record.get("id") is not int:
        lines.append("# 旧草稿尚未设置ID, 以下仅显示候选字段.")
        _append_runtime_fields(lines, record, "#   ", catalog, target)
        return "\n".join(lines) + "\n"
    lines.append("%d:" % int(record["id"]))
    _append_runtime_fields(lines, record, "  ", catalog, target)
    return "\n".join(lines) + "\n"

func parse(text: String, expected_weapon_type := "") -> Dictionary:
    var result = YAML.parse(text)
    if result.has_error():
        return _fail_result("运行武器YAML解析失败: %s" % result.get_error())
    var root = result.get_data()
    if root is not Dictionary:
        return _fail_result("运行武器YAML根节点必须是对象.")
    var raw_items = (root as Dictionary).get("items")
    if raw_items is not Dictionary:
        return _fail_result("运行武器YAML缺少items对象.")
    var items := raw_items as Dictionary
    if items.size() != 1:
        return _fail_result("单个运行武器YAML必须且只能包含1类武器.")
    var weapon_type := str(items.keys()[0])
    if weapon_type not in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        return _fail_result("运行武器YAML分组无效: %s" % weapon_type)
    if not expected_weapon_type.is_empty() and weapon_type != expected_weapon_type:
        return _fail_result("运行武器YAML分组所属文件错误: 期望:%s 实际:%s" % [expected_weapon_type, weapon_type])
    if items[weapon_type] is not Dictionary or (items[weapon_type] as Dictionary).is_empty():
        return _fail_result("运行武器YAML分组不能为空: %s" % weapon_type)
    last_error = ""
    return {"data": root}

func semantic_equals(left_text: String, right_text: String, expected_weapon_type := "") -> Dictionary:
    var left := parse(left_text, expected_weapon_type)
    if left.has("error"):
        return left
    var right := parse(right_text, expected_weapon_type)
    if right.has("error"):
        return right
    return {"equal": left["data"] == right["data"]}

func _published_records(catalog: MakeWeaponCatalogDocument, weapon_type: String) -> Array[Dictionary]:
    var records: Array[Dictionary] = []
    for raw_record in catalog.get_records():
        var record := raw_record as Dictionary
        if (
            str(record.get("status", "")) == "published"
            and str(record.get("weaponType", "")) == weapon_type
        ):
            records.append(record)
    records.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
        return int(left.get("id", 0)) < int(right.get("id", 0))
    )
    return records

func _append_runtime_record(
    lines: PackedStringArray,
    record: Dictionary,
    catalog: MakeWeaponCatalogDocument,
    target: String
) -> void:
    lines.append("    %d:" % int(record["id"]))
    _append_runtime_fields(lines, record, "      ", catalog, target)

func _field_for_target(
    catalog: MakeWeaponCatalogDocument,
    field: String,
    target: String
) -> bool:
    var field_target: String = catalog.get_field_target(field) if catalog != null else MakeWeaponSchema.field_target(field)
    return field_target == "both" or field_target == target

func _append_runtime_fields(
    lines: PackedStringArray,
    record: Dictionary,
    indent: String,
    catalog: MakeWeaponCatalogDocument = null,
    target := ""
) -> void:
    if catalog == null or target.is_empty():
        catalog = MakeWeaponCatalogDocument.new()
    var effective_target := target if not target.is_empty() else TARGET_SERVER
    if _field_for_target(catalog, "name", effective_target):
        var name := str(record.get("name", ""))
        lines.append("%sname: %s" % [indent, _yaml_string(name)])
    var effect_string := str(record.get("effectString", ""))
    if not effect_string.is_empty() and _field_for_target(catalog, "effectString", effective_target):
        lines.append("%seffectstring: %s" % [indent, _yaml_string(effect_string)])
    if _field_for_target(catalog, "atlas", effective_target):
        lines.append("%satlas: %s" % [
            indent,
            _yaml_string(MakeWeaponSchema.atlas_name(str(record.get("weaponType", "")))),
        ])
    if _field_for_target(catalog, "frameId", effective_target):
        if record.get("frameId") is int:
            lines.append("%ssprite: %d" % [indent, int(record["frameId"])])
        else:
            lines.append("%ssprite: 0" % indent)
    for field_definition in MakeWeaponSchema.RUNTIME_INTEGER_FIELDS:
        var catalog_field := str(field_definition[0])
        var runtime_field := str(field_definition[1])
        if not _field_for_target(catalog, catalog_field, effective_target):
            continue
        var value := int(record.get(catalog_field, 0))
        if value != 0 or catalog_field == "idTier":
            lines.append("%s%s: %d" % [indent, runtime_field, value])
    for field_definition in MakeWeaponSchema.RUNTIME_RANGE_FIELDS:
        var catalog_field := str(field_definition[0])
        var runtime_field := str(field_definition[1])
        if not _field_for_target(catalog, catalog_field, effective_target):
            continue
        var range_value := record.get(catalog_field, [0, 0]) as Array
        if int(range_value[0]) != 0 or int(range_value[1]) != 0:
            lines.append("%s%s: [%d, %d]" % [
                indent,
                runtime_field,
                int(range_value[0]),
                int(range_value[1]),
            ])

func _yaml_string(value: String) -> String:
    return JSON.stringify(value)

func _fail_result(message: String) -> Dictionary:
    last_error = message
    return {"error": message}
