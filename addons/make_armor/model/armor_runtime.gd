@tool
class_name MakeArmorRuntime
extends RefCounted

var previews := MakeArmorPreviews.new()

const Proto := preload("res://proto/sa.pb.gd")
const ID_MIN := Proto.AssetID.AssetIDRange_Item_Equipment_Start
const ID_MAX := Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Start - 1
const TEXT_FIELDS := ["name", "secretname", "effectstring"]
const INTEGER_FIELDS := [
    "idTier", "cost", "level", "neprof", "otdmags", "otdefcs", "setId",
    "attacknum_min", "attacknum_max", "attack_min", "attack_max", "defence_min", "defence_max",
    "quick_min", "quick_max", "hp_min", "hp_max", "mp_min", "mp_max", "luck_min", "luck_max",
    "charm_min", "charm_max", "avoid_min", "avoid_max", "attrib", "attribvalue", "magicid", "magicusemp",
    "poison_min", "poison_max", "paralysis_min", "paralysis_max", "sleep_min", "sleep_max",
    "stone_min", "stone_max", "drunk_min", "drunk_max", "confusion_min", "confusion_max",
    "critical_min", "critical_max",
    "counter_modifier_min", "counter_modifier_max",
    "damage_bonus_percent_min", "damage_bonus_percent_max",
    "crit_damage_bonus_percent_min", "crit_damage_bonus_percent_max",
]
const NON_NEGATIVE_FIELDS := [
    "idTier", "cost", "level", "neprof", "setId", "attacknum_min", "attacknum_max",
    "attrib", "attribvalue", "magicid", "magicusemp",
]
const RANGE_FIELDS := [
    "attacknum", "attack", "defence", "quick", "hp", "mp", "luck", "charm", "avoid",
    "poison", "paralysis", "sleep", "stone", "drunk", "confusion", "critical",
    "counter_modifier", "damage_bonus_percent", "crit_damage_bonus_percent",
]
# 原版 ID 只供追溯. 普通防具按目录类型使用协议子区间, 首饰继续按 AccessoryType 子区间;
# 宠装和参考资料没有运行协议区间, 不能配置导出 ID.
static func modern_id_error(value, record: Dictionary = {}) -> String:
    if value == null:
        return ""
    if value is not int:
        return "装备 ID 必须填写整数或留空."
    if int(value) < ID_MIN or int(value) > ID_MAX:
        return "装备 ID 必须位于 %d-%d." % [ID_MIN, ID_MAX]
    if record.is_empty():
        return "" if MakeArmorSchema.matches_equipment_id(int(value)) else "装备 ID 不属于任一普通防具子区间."
    if MakeArmorCatalog.is_accessory_record(record):
        var accessory_type := int(record.get("accessoryType", 0))
        if not AccessoryRules.is_valid(accessory_type):
            return "请先确认首饰类型, 再填写该类型的装备 ID."
        if not AccessoryRules.matches_id(accessory_type, int(value)):
            var bounds := AccessoryRules.id_range(accessory_type)
            return "%s ID 必须位于 %d-%d." % [AccessoryRules.type_name(accessory_type), bounds.x, bounds.y]
    else:
        var armor_type := MakeArmorSchema.type_for_category(MakeArmorCatalog.value_text(record.get("values", {}).get("分类")))
        var bounds := MakeArmorSchema.id_range(armor_type)
        if bounds == Vector2i.ZERO:
            return "%s没有可用的协议 ID 区间." % MakeArmorSchema.type_label(armor_type)
        if not MakeArmorSchema.matches_id(armor_type, int(value)):
            return "%s ID 必须位于 %d-%d." % [MakeArmorSchema.type_label(armor_type), bounds.x, bounds.y]
    return ""

# 发布要求最终图集已存在. 未打包 PNG 仍可编辑和保存为未发布资料, 不导出预览路径.
func get_publish_blockers(catalog: MakeArmorCatalog, record: Dictionary) -> PackedStringArray:
    var blockers := PackedStringArray()
    if catalog == null or record.is_empty():
        return PackedStringArray(["装备记录尚未加载."])
    var modern_id = record.get("modernId")
    var id_error := modern_id_error(modern_id, record)
    var type_error := MakeArmorCatalog.accessory_type_error(record)
    if not type_error.is_empty():
        blockers.append(type_error)
    elif MakeArmorCatalog.is_accessory_record(record) and not AccessoryRules.is_valid(int(record.get("accessoryType", 0))):
        blockers.append("请确认首饰类型: 耳环, 护身符, 戒指, 乐器, 手环或项链.")
    if modern_id == null:
        blockers.append("请填写装备 ID.")
    elif not id_error.is_empty():
        blockers.append(id_error)
    else:
        var owner := catalog.get_modern_id_owner(int(modern_id))
        if not owner.is_empty() and owner != str(record["key"]):
            blockers.append("装备 ID %d 已被 %s 使用." % [int(modern_id), owner])
    var values: Dictionary = record["values"]
    if MakeArmorCatalog.value_text(values.get("name")).strip_edges().is_empty():
        blockers.append("请填写装备名称.")
    blockers.append_array(_value_errors(values))
    for field in ["hirt", "neguard"]:
        if MakeArmorCatalog.value_text(values.get(field, 0)) != "0":
            blockers.append("原版字段 %s 尚未接入运行配置, 非零值不能发布." % field)
    var frame_id := MakeArmorCatalog.value_text(values.get("帧ID"))
    if not frame_id.is_valid_int() or int(frame_id) <= 0:
        blockers.append("请填写有效的帧 ID.")
    else:
        var resource: Dictionary = catalog.data["frames"].get(frame_id, {})
        if resource.is_empty():
            blockers.append("帧 %s 没有对应图片." % frame_id)
        elif not resource.has("atlas"):
            blockers.append("帧 %s 尚未打包到 assets/item, 请打包并更新图集引用后发布." % frame_id)
    if not blockers.is_empty():
        return blockers
    if previews.get_texture(catalog, frame_id) == null:
        blockers.append(previews.last_error)
    return blockers

func validate_published(catalog: MakeArmorCatalog) -> PackedStringArray:
    var errors := PackedStringArray()
    for record in catalog.get_records():
        if str(record.get("status", "draft")) != "published":
            continue
        for blocker in get_publish_blockers(catalog, record):
            errors.append("%s: %s" % [str(record["key"]), blocker])
    return errors

# 编辑器和 CLI 共用同一份确定性输出, 按 ID 排序, 草稿和原版追溯字段留在目录中.
func render(catalog: MakeArmorCatalog, armor_type: String, target := MakeArmorSchema.TARGET_SERVER) -> Dictionary:
    if catalog == null:
        return {"error": "装备目录尚未加载."}
    if armor_type not in MakeArmorSchema.RUNTIME_TYPE_ORDER:
        return {"error": "装备运行配置类型无效: %s" % armor_type}
    if target not in [MakeArmorSchema.TARGET_CLIENT, MakeArmorSchema.TARGET_SERVER]:
        return {"error": "装备运行配置导出目标无效: %s" % target}
    var errors := validate_published(catalog)
    if not errors.is_empty():
        return {"error": "已发布装备校验失败:\n" + "\n".join(errors)}
    var records: Array[Dictionary] = []
    for record in catalog.get_records():
        if str(record.get("status", "draft")) == "published" and catalog.get_record_type(record) == armor_type:
            records.append(record)
    records.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
        return int(left["modernId"]) < int(right["modernId"])
    )
    var entries: Dictionary = {}
    var accessory := armor_type == "accessory"
    var group := MakeArmorSchema.runtime_group(armor_type)
    var header := "# %s配置, 由 Godot make_armor 导出.\n# 仅包含已发布记录, 请在装备插件中编辑并重新导出.\n" % MakeArmorSchema.type_label(armor_type)
    var lines := PackedStringArray([header.trim_suffix("\n"), "items:"])
    lines.append("  %s:%s" % [group, " {}" if records.is_empty() else ""])
    for record in records:
        var modern_id := int(record["modernId"])
        var values: Dictionary = record["values"]
        var record_type := catalog.get_record_type(record)
        var frame_id := MakeArmorCatalog.value_text(values["帧ID"])
        var entry: Dictionary = {}
        for field in TEXT_FIELDS:
            var text_value := MakeArmorCatalog.value_text(values.get(field))
            if not text_value.is_empty() and _field_for_target(catalog, record_type, field, target):
                entry[field] = text_value
        if _field_for_target(catalog, record_type, "atlas", target):
            entry["atlas"] = str(catalog.data["frames"][frame_id]["atlas"])
        if _field_for_target(catalog, record_type, "sprite", target):
            entry["sprite"] = int(frame_id)
        if accessory and _field_for_target(catalog, record_type, "accessory_type", target):
            entry["accessory_type"] = int(record["accessoryType"])
        entry["idTier"] = int(record.get("idTier", 0))
        for field in INTEGER_FIELDS:
            if field == "idTier":
                continue
            var numeric_value := int(values.get(field, 0))
            if numeric_value != 0 and _field_for_target(catalog, record_type, field, target):
                entry[field] = numeric_value
        entries[str(modern_id)] = entry
        lines.append("    %d:%s" % [modern_id, " {}" if entry.is_empty() else ""])
        for field in entry:
            lines.append("      %s: %s" % [field, JSON.stringify(entry[field])])
    var text := "\n".join(lines) + "\n"
    var parsed := parse(text, armor_type, true)
    var expected := {"items": {group: entries}}
    if parsed.has("error"):
        return parsed
    if parsed.get("data") != expected:
        return {"error": "装备导出数据重解析不一致, 已取消导出."}
    return {"text": text, "data": expected, "published": records.size()}

func parse(text: String, armor_type: String, allow_partial := false) -> Dictionary:
    if armor_type not in MakeArmorSchema.RUNTIME_TYPE_ORDER:
        return {"error": "装备运行配置类型无效: %s" % armor_type}
    var parsed = YAML.parse(text)
    if parsed.has_error():
        return {"error": "装备运行 YAML 解析失败: %s" % parsed.get_error()}
    var root = parsed.get_data()
    if root is not Dictionary or root.size() != 1 or root.get("items") is not Dictionary:
        return {"error": "装备运行配置必须包含 items 对象."}
    var items: Dictionary = root["items"]
    var accessory := armor_type == "accessory"
    var group := MakeArmorSchema.runtime_group(armor_type)
    if items.size() != 1 or items.get(group) is not Dictionary:
        return {"error": "装备运行配置必须使用 items.%s 分组." % group}
    var seen_ids: Dictionary = {}
    # YAML 字典键允许由库返回数字文本, 与 ConfigItem 一样显式解析后检查 ID.
    for raw_id in items[group]:
        if (raw_id is not int and raw_id is not String) or not str(raw_id).is_valid_int():
            return {"error": "装备运行配置 ID 无效: %s" % str(raw_id)}
        var modern_id := int(raw_id)
        var entry = items[group][raw_id]
        if entry is not Dictionary:
            return {"error": "装备运行配置条目必须是对象."}
        var metadata := {"sheet": "首饰", "accessoryType": entry.get("accessory_type")} if accessory else {}
        var partial_accessory: bool = accessory and allow_partial and not entry.has("accessory_type")
        if accessory and not partial_accessory and not MakeArmorCatalog.accessory_type_error(metadata).is_empty():
            return {"error": "首饰运行配置必须包含有效的 accessory_type."}
        var invalid_id := false
        if accessory:
            invalid_id = (modern_id < ID_MIN or modern_id > ID_MAX) if partial_accessory else not modern_id_error(modern_id, metadata).is_empty()
        else:
            invalid_id = not MakeArmorSchema.matches_id(armor_type, modern_id)
        if invalid_id or seen_ids.has(modern_id):
            return {"error": "装备运行配置 ID 越界、重复或与类型不符: %s" % str(raw_id)}
        if not allow_partial and (entry.get("name") is not String or str(entry["name"]).strip_edges().is_empty()):
            return {"error": "装备运行配置名称不能为空."}
        if entry.has("name") and (entry["name"] is not String or str(entry["name"]).strip_edges().is_empty()):
            return {"error": "装备运行配置名称不能为空."}
        if not allow_partial and (entry.get("sprite") is not int or int(entry["sprite"]) <= 0):
            return {"error": "装备运行配置 sprite 必须为正整数."}
        if entry.has("sprite") and (entry["sprite"] is not int or int(entry["sprite"]) <= 0):
            return {"error": "装备运行配置 sprite 必须为正整数."}
        if not allow_partial and (entry.get("atlas") is not String or not MakeArmorCatalog.is_valid_atlas(str(entry["atlas"]))):
            return {"error": "装备运行配置必须引用 item/ 下的图集."}
        if entry.has("atlas") and (entry["atlas"] is not String or not MakeArmorCatalog.is_valid_atlas(str(entry["atlas"]))):
            return {"error": "装备运行配置必须引用 item/ 下的图集."}
        if not allow_partial and (entry.get("idTier") is not int or int(entry["idTier"]) < 0 or int(entry["idTier"]) > 99):
            return {"error": "装备运行配置 idTier 必须是0-99的整数."}
        for field in entry:
            if field in TEXT_FIELDS:
                if entry[field] is not String:
                    return {"error": "装备运行配置 %s 必须为字符串." % field}
            elif field in INTEGER_FIELDS:
                if entry[field] is not int:
                    return {"error": "装备运行配置 %s 必须为整数." % field}
            elif field not in ["atlas", "sprite"] and not (accessory and field == "accessory_type"):
                return {"error": "装备运行配置包含未知字段: %s" % field}
        var errors := _value_errors(entry)
        if not errors.is_empty():
            return {"error": "\n".join(errors)}
        seen_ids[modern_id] = true
    return {"data": root}

func _field_for_target(catalog: MakeArmorCatalog, armor_type: String, field: String, target: String) -> bool:
    return MakeArmorSchema.field_target_matches(catalog.get_field_target(armor_type, field), target)

func _value_errors(values: Dictionary) -> PackedStringArray:
    var errors := PackedStringArray()
    var numbers: Dictionary = {}
    for field in INTEGER_FIELDS:
        var value := MakeArmorCatalog.value_text(values.get(field, 0))
        if not value.is_valid_int():
            errors.append("字段 %s 必须是整数." % field)
            continue
        var number := int(value)
        if number < -2_147_483_648 or number > 2_147_483_647:
            errors.append("字段 %s 超出运行配置的整数范围." % field)
        if field in NON_NEGATIVE_FIELDS and number < 0:
            errors.append("字段 %s 不能为负数." % field)
        numbers[field] = number
    if not errors.is_empty():
        return errors
    for prefix in RANGE_FIELDS:
        if int(numbers[prefix + "_min"]) > int(numbers[prefix + "_max"]):
            errors.append("字段 %s 的最小值不能大于最大值." % prefix)
    if int(numbers["neprof"]) > Proto.CharacterProfession.CharacterProfession_Hunter:
        errors.append("职业限制 neprof 不属于当前协议枚举.")
    if int(numbers["attrib"]) > 4 or int(numbers["attribvalue"]) > Proto.Constants.Constants_Elemental_Total_Point:
        errors.append("运行配置要求 attrib 为 0-4, attribvalue 为原版 0-100 百分比值.")
    if int(numbers["attrib"]) == 0 and int(numbers["attribvalue"]) != 0:
        errors.append("没有元素类型时, 属性值必须为 0.")
    if int(numbers["magicid"]) == 0 and int(numbers["magicusemp"]) != 0:
        errors.append("没有附带魔法时, 魔法耗蓝必须为 0.")
    return errors
