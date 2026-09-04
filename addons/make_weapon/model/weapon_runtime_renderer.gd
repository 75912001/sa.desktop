@tool
class_name MakeWeaponRuntimeRenderer
extends RefCounted

const HEADER := """# 武器-配置
# 本文件由 sa.desktop/addons/make_weapon 从 docs/item.weapon.catalog.yaml 确定性生成, 不要手工编辑.
# 仅导出 status=published 且通过完整字段和资源校验的条目.
# 字段契约、ID区间和商店规则见 config/README.md.

"""

var last_error := ""

func render(catalog: MakeWeaponCatalogDocument) -> Dictionary:
    if catalog == null:
        return _fail_result("武器目录文档为空.")
    var lines := PackedStringArray()
    lines.append_array(HEADER.trim_suffix("\n").split("\n"))
    lines.append("items:")
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        var definition := MakeWeaponSchema.type_definition(weapon_type)
        lines.append("  # 武器.%s" % str(definition["label"]))
        lines.append("  # 数据源: docs/item.weapon.catalog.yaml")
        lines.append("  %s:" % weapon_type)
        var records := _published_records(catalog, weapon_type)
        for record in records:
            _append_runtime_record(lines, record)
    var text := "\n".join(lines) + "\n"
    var parsed := parse(text)
    if parsed.has("error"):
        return parsed
    last_error = ""
    return {"text": text, "data": parsed["data"]}

func render_entry_preview(record: Dictionary) -> String:
    var lines := PackedStringArray()
    if record.get("modernId") is not int:
        lines.append("# 草稿尚未设置modernId, 以下仅显示候选字段.")
        lines.append("# %s:" % str(record.get("key", "")))
        _append_runtime_fields(lines, record, "#   ")
        return "\n".join(lines) + "\n"
    lines.append("%d:" % int(record["modernId"]))
    _append_runtime_fields(lines, record, "  ")
    return "\n".join(lines) + "\n"

func parse(text: String) -> Dictionary:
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
    if items.size() != MakeWeaponSchema.WEAPON_TYPE_ORDER.size():
        return _fail_result("运行武器YAML必须且只能包含8类武器.")
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        if items.get(weapon_type) is not Dictionary:
            return _fail_result("运行武器YAML分组无效: %s" % weapon_type)
        if (items[weapon_type] as Dictionary).is_empty():
            return _fail_result("运行武器YAML分组不能为空: %s" % weapon_type)
    last_error = ""
    return {"data": root}

func semantic_equals(left_text: String, right_text: String) -> Dictionary:
    var left := parse(left_text)
    if left.has("error"):
        return left
    var right := parse(right_text)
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
        return int(left.get("modernId", 0)) < int(right.get("modernId", 0))
    )
    return records

func _append_runtime_record(lines: PackedStringArray, record: Dictionary) -> void:
    lines.append("    %d:" % int(record["modernId"]))
    _append_runtime_fields(lines, record, "      ")

func _append_runtime_fields(
    lines: PackedStringArray,
    record: Dictionary,
    indent: String
) -> void:
    var name := str(record.get("name", ""))
    lines.append("%sname: %s" % [indent, _yaml_string(name)])
    var secret_name := str(record.get("secretName", ""))
    if not secret_name.is_empty():
        lines.append("%ssecretname: %s" % [indent, _yaml_string(secret_name)])
    var effect_string := str(record.get("effectString", ""))
    if not effect_string.is_empty():
        lines.append("%seffectstring: %s" % [indent, _yaml_string(effect_string)])
    lines.append("%satlas: %s" % [
        indent,
        _yaml_string(MakeWeaponSchema.atlas_name(str(record.get("weaponType", "")))),
    ])
    if record.get("frameId") is int:
        lines.append("%ssprite: %d" % [indent, int(record["frameId"])])
    else:
        lines.append("%ssprite: 0" % indent)
    for field_definition in MakeWeaponSchema.RUNTIME_INTEGER_FIELDS:
        var catalog_field := str(field_definition[0])
        var runtime_field := str(field_definition[1])
        var value := int(record.get(catalog_field, 0))
        if value != 0:
            lines.append("%s%s: %d" % [indent, runtime_field, value])

func _yaml_string(value: String) -> String:
    return JSON.stringify(value)

func _fail_result(message: String) -> Dictionary:
    last_error = message
    return {"error": message}
