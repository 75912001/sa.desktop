class_name ConfigItem
extends RefCounted

const Proto := preload("res://proto/sa.pb.gd")

# 合并读取普通道具、武器和首饰三个配置文件的 items.<group>.<id> 配置.
# 分组只约束配置阶段的 ID 区间, 运行期仍按 ID 扁平查询并预挂载对应图集帧元数据.

static var _item_groups := {
    "item": [Proto.AssetIDRange.AssetIDRange_Item_Item_Start, Proto.AssetIDRange.AssetIDRange_Item_Item_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unknow],
    "accessory": [Proto.AssetIDRange.AssetIDRange_Item_Equipment_Accessory_Start, Proto.AssetIDRange.AssetIDRange_Item_Equipment_Accessory_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unknow],
    "weaponClaw": [Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Claw_Start, Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Claw_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Claw],
    "weaponAxe": [Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Axe_Start, Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Axe_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Axe],
    "weaponStaff": [Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Staff_Start, Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Staff_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Stick],
    "weaponSpear": [Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Spear_Start, Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Spear_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Spear],
    "weaponBow": [Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Bow_Start, Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Bow_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Bow],
    "weaponBoomerang": [Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Boomerang_Start, Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_Boomerang_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Boomerang],
    "weaponThrowingAxe": [Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_ThrowingAxe_Start, Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_ThrowingAxe_End, true, Proto.CharacterWeaponType.CharacterWeaponType_ThrowingAxe],
    "weaponThrowingStone": [Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_ThrowingStone_Start, Proto.AssetIDRange.AssetIDRange_Item_Equipment_Weapon_ThrowingStone_End, true, Proto.CharacterWeaponType.CharacterWeaponType_ThrowingStone],
}

class Entry extends RefCounted:
    var id: int
    var group_name: String
    var name: String
    var secret_name: String
    var effect_string: String
    var sprite: int
    var atlas_name: String
    var cost: int
    var level: int
    var profession: int
    var other_damage: int
    var other_defense: int
    var suit_code: int
    var weapon_type: int
    var accessory_type: int
    var attack_number_min: int
    var attack_number_max: int
    var modifier_range_by_key: Dictionary[int, Vector2i] = {}
    var magic_id: int
    var magic_use_mp: int
    var attribute: int
    var attribute_value: int
    var use_target: String
    var use_exp: int
    var use_loyalty: int
    var frame_table: AssetsConfig.FrameTable
    var texture: AtlasTexture

    func show() -> String:
        return name

    func get_display_name() -> String:
        return secret_name if not secret_name.is_empty() else name

    func is_pet_exp_item() -> bool:
        return use_target == "pet" and use_exp > 0

    func is_character_exp_item() -> bool:
        return use_target == "character" and use_exp > 0

    func is_pet_loyalty_item() -> bool:
        return use_target == "pet" and use_loyalty > 0

    func is_weapon() -> bool:
        return weapon_type > Proto.CharacterWeaponType.CharacterWeaponType_Unknow and weapon_type < Proto.CharacterWeaponType.CharacterWeaponType_Max

    func is_accessory() -> bool:
        return AccessoryRules.matches_id(accessory_type, id)

    func is_equipment() -> bool:
        return is_weapon() or is_accessory()

    func get_modifier_range(record_base_key: int) -> Vector2i:
        var modifier_range: Vector2i = modifier_range_by_key.get(record_base_key, Vector2i.ZERO)
        return modifier_range

    func get_texture() -> AtlasTexture:
        if sprite == 0:
            return null
        assert(frame_table != null, "道具资源尚未装配: ID:%d atlas:%s" % [id, atlas_name])
        if frame_table == null:
            return null
        if texture == null:
            var frame := frame_table.frame_by_id.get(sprite, null) as TexturePackerFrame
            assert(frame != null, "道具图集帧不存在: ID:%d atlas:%s frame:%d" % [id, atlas_name, sprite])
            if frame == null:
                return null
            texture = AtlasTexture.new()
            texture.atlas = frame_table.get_atlas()
            texture.region = frame.region
        return texture

# 道具 ID -> Entry.
var _by_id: Dictionary[int, Entry] = {}

# 配置装配后生成的分组索引和属性过滤项, 供商店等只读界面直接查询.
var _ids_by_group: Dictionary[String, Array] = {}
var _attribute_values_by_group: Dictionary[String, Array] = {}

# 未被道具, 武器和首饰配置使用的资源明细, 供测试和调试报告读取.
var _unused_atlas_names: Array[String] = []
var _unused_frame_ids_by_atlas: Dictionary[String, Array] = {}

func load() -> void:
    _by_id.clear()
    _ids_by_group.clear()
    _attribute_values_by_group.clear()
    _load_config_file(Constants.CONFIG_ITEM_PATH)
    _load_config_file(Constants.CONFIG_ITEM_WEAPON_PATH)
    _load_config_file(Constants.CONFIG_ITEM_ACCESSORY_PATH)
    assert(not _by_id.is_empty(), "道具配置没有可用条目: %s,%s" % [Constants.CONFIG_ITEM_PATH, Constants.CONFIG_ITEM_WEAPON_PATH])

func _load_config_file(config_path: String) -> void:
    var config_data := ConfigManager.load_yaml(config_path)
    assert(config_data.has("items"), "道具配置缺少 items 段: %s" % config_path)
    var raw_items = config_data.get("items", {})
    assert(raw_items is Dictionary, "道具配置 items 段不是对象: %s" % config_path)
    if not (raw_items is Dictionary):
        return
    var item_groups := raw_items as Dictionary
    assert(not item_groups.is_empty(), "道具配置中没有解析到 items 数据: %s" % config_path)

    for raw_group_name in item_groups.keys():
        var group_name := str(raw_group_name)
        assert(_item_groups.has(group_name), "道具分组无效: file:%s group:%s" % [config_path, group_name])
        if not _item_groups.has(group_name):
            continue
        var expected_path := Constants.CONFIG_ITEM_WEAPON_PATH
        if group_name == "item":
            expected_path = Constants.CONFIG_ITEM_PATH
        elif group_name == "accessory":
            expected_path = Constants.CONFIG_ITEM_ACCESSORY_PATH
        assert(config_path == expected_path, "道具分组所属文件错误: file:%s group:%s" % [config_path, group_name])
        if config_path != expected_path:
            continue
        var raw_group_entries = item_groups[raw_group_name]
        assert(raw_group_entries is Dictionary, "道具分组必须是对象: file:%s group:%s" % [config_path, group_name])
        if not (raw_group_entries is Dictionary):
            continue
        var group_entries := raw_group_entries as Dictionary
        assert(group_name == "accessory" or not group_entries.is_empty(), "道具分组不能为空: file:%s group:%s" % [config_path, group_name])
        _load_group(group_name, group_entries)

func _load_group(group_name: String, group_entries: Dictionary) -> void:
    var group_definition := _item_groups[group_name] as Array
    var group_start := int(group_definition[0])
    var group_end := int(group_definition[1])
    var is_weapon := bool(group_definition[2])
    var group_atlas := ""

    for raw_item_id in group_entries.keys():
        var item_id := _parse_item_id(raw_item_id)
        assert(item_id >= group_start and item_id <= group_end, "道具ID不属于配置分组: group:%s ID:%d range:[%d,%d]" % [group_name, item_id, group_start, group_end])
        assert(not _by_id.has(item_id), "道具ID跨分组重复: ID:%d group:%s" % [item_id, group_name])
        var raw_item_data = group_entries[raw_item_id]
        assert(raw_item_data is Dictionary, "道具配置条目须为对象: group:%s ID:%d" % [group_name, item_id])
        if not (raw_item_data is Dictionary):
            continue
        var item_data := raw_item_data as Dictionary

        var entry := Entry.new()
        entry.id = item_id
        entry.group_name = group_name
        entry.name = str(item_data.get("name", "")).strip_edges()
        assert(not entry.name.is_empty(), "道具名称为空: ID:%d" % item_id)
        entry.secret_name = _parse_optional_string(item_data, "secretname", item_id)
        entry.effect_string = _parse_optional_string(item_data, "effectstring", item_id)
        entry.cost = _parse_non_negative_int(item_data.get("cost", 0), item_id, "cost")
        entry.level = _parse_non_negative_int(item_data.get("level", 0), item_id, "level")
        entry.profession = _parse_non_negative_int(item_data.get("neprof", 0), item_id, "neprof")
        assert(entry.profession <= Proto.CharacterProfession.CharacterProfession_Hunter, "道具职业限制无效: ID:%d neprof:%d" % [item_id, entry.profession])
        entry.other_damage = _parse_int(item_data.get("otdmags", 0), item_id, "otdmags")
        entry.other_defense = _parse_int(item_data.get("otdefcs", 0), item_id, "otdefcs")
        entry.suit_code = _parse_non_negative_int(item_data.get("nsuit", 0), item_id, "nsuit")
        entry.weapon_type = int(group_definition[3])
        entry.accessory_type = _parse_non_negative_int(item_data.get("accessory_type", 0), item_id, "accessory_type")
        if group_name == "accessory":
            assert(AccessoryRules.matches_id(entry.accessory_type, item_id), "首饰类型与 ID 区间不符: ID:%d accessory_type:%d" % [item_id, entry.accessory_type])
            if not AccessoryRules.matches_id(entry.accessory_type, item_id):
                continue
        else:
            assert(entry.accessory_type == 0, "非首饰分组不能配置首饰类型: ID:%d" % item_id)
            if entry.accessory_type != 0:
                continue
        entry.attack_number_min = _parse_non_negative_int(item_data.get("attacknum_min", 0), item_id, "attacknum_min")
        entry.attack_number_max = _parse_non_negative_int(item_data.get("attacknum_max", 0), item_id, "attacknum_max")
        assert(entry.attack_number_min <= entry.attack_number_max, "道具攻击次数范围无效: ID:%d min:%d max:%d" % [item_id, entry.attack_number_min, entry.attack_number_max])
        entry.modifier_range_by_key = {
            Proto.EquipmentRecordBase.EquipmentRecordBase_AttackModifier: _parse_modifier_range(item_data, item_id, "attack"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_DefenceModifier: _parse_modifier_range(item_data, item_id, "defence"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_QuickModifier: _parse_modifier_range(item_data, item_id, "quick"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_MaxHPModifier: _parse_modifier_range(item_data, item_id, "hp"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_MaxMPModifier: _parse_modifier_range(item_data, item_id, "mp"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_LuckModifier: _parse_modifier_range(item_data, item_id, "luck"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_CharmModifier: _parse_modifier_range(item_data, item_id, "charm"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_AvoidModifier: _parse_modifier_range(item_data, item_id, "avoid"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_PoisonResistanceModifier: _parse_modifier_range(item_data, item_id, "poison"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_ParalysisResistanceModifier: _parse_modifier_range(item_data, item_id, "paralysis"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_SleepResistanceModifier: _parse_modifier_range(item_data, item_id, "sleep"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_StoneResistanceModifier: _parse_modifier_range(item_data, item_id, "stone"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_DrunkResistanceModifier: _parse_modifier_range(item_data, item_id, "drunk"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_ConfusionResistanceModifier: _parse_modifier_range(item_data, item_id, "confusion"),
            Proto.EquipmentRecordBase.EquipmentRecordBase_CriticalModifier: _parse_modifier_range(item_data, item_id, "critical"),
        }
        entry.magic_id = _parse_non_negative_int(item_data.get("magicid", 0), item_id, "magicid")
        entry.magic_use_mp = _parse_non_negative_int(item_data.get("magicusemp", 0), item_id, "magicusemp")
        assert(entry.magic_id != 0 or entry.magic_use_mp == 0, "无附带魔法的道具不能配置魔法消耗: ID:%d magicusemp:%d" % [item_id, entry.magic_use_mp])
        entry.attribute = _parse_non_negative_int(item_data.get("attrib", 0), item_id, "attrib")
        entry.attribute_value = _parse_non_negative_int(item_data.get("attribvalue", 0), item_id, "attribvalue")
        assert(entry.attribute <= 4, "道具元素类型无效: ID:%d attrib:%d" % [item_id, entry.attribute])
        assert(entry.attribute_value <= 10, "道具元素值无效: ID:%d attribvalue:%d" % [item_id, entry.attribute_value])
        assert(entry.attribute != 0 or entry.attribute_value == 0, "无元素道具不能配置元素值: ID:%d attribvalue:%d" % [item_id, entry.attribute_value])
        assert(item_data.has("sprite"), "道具配置缺少 sprite: ID:%d" % item_id)
        entry.sprite = _parse_sprite(item_data.get("sprite", null), item_id)
        assert(entry.sprite >= 0, "道具sprite不能为负数: ID:%d sprite:%d" % [item_id, entry.sprite])

        if entry.sprite == 0:
            assert(not entry.is_equipment(), "装备sprite必须大于0: group:%s ID:%d" % [group_name, item_id])
            assert(not item_data.has("atlas"), "sprite为0的道具不能配置atlas: ID:%d" % item_id)
        else:
            assert(item_data.has("atlas"), "sprite大于0的道具必须配置atlas: ID:%d" % item_id)
            var raw_atlas_name = item_data.get("atlas", null)
            assert(raw_atlas_name is String, "道具atlas必须是字符串: ID:%d atlas:%s" % [item_id, str(raw_atlas_name)])
            entry.atlas_name = str(raw_atlas_name)
            assert(_is_valid_atlas_path(entry.atlas_name), "道具atlas路径无效: ID:%d atlas:%s" % [item_id, entry.atlas_name])
            if is_weapon:
                if group_atlas.is_empty():
                    group_atlas = entry.atlas_name
                else:
                    assert(group_atlas == entry.atlas_name, "武器分组不能混用atlas: group:%s atlas:%s duplicate_atlas:%s" % [group_name, group_atlas, entry.atlas_name])

        _load_use(entry, item_data.get("use", null), entry.is_equipment())
        _by_id[item_id] = entry

func _load_use(entry: Entry, raw_use, is_equipment: bool) -> void:
    if raw_use == null:
        return
    assert(not is_equipment, "装备不能配置使用效果: ID:%d" % entry.id)
    assert(raw_use is Dictionary, "道具 use 配置须为对象: ID:%d" % entry.id)
    if not (raw_use is Dictionary):
        return
    var use_data := raw_use as Dictionary
    entry.use_target = str(use_data.get("target", "")).strip_edges()
    assert(entry.use_target in ["character", "pet"], "道具使用目标无效: ID:%d target:%s" % [entry.id, entry.use_target])
    var effect_count := int(use_data.has("exp")) + int(use_data.has("loyalty"))
    assert(effect_count == 1, "道具必须且只能配置一种使用效果: ID:%d" % entry.id)
    if use_data.has("exp"):
        entry.use_exp = _parse_positive_use_value(use_data.get("exp", null), entry.id, "经验值")
    elif use_data.has("loyalty"):
        assert(entry.use_target == "pet", "忠诚度道具只能用于宠物: ID:%d" % entry.id)
        entry.use_loyalty = _parse_positive_use_value(use_data.get("loyalty", null), entry.id, "忠诚度")

func check(assets_config: AssetsConfig) -> void:
    assert(assets_config != null, "道具资源管理器不能为空.")
    var used_frame_ids_by_atlas: Dictionary[String, Dictionary] = {}
    for item_id in _by_id.keys():
        var entry := _by_id[item_id] as Entry
        if entry.sprite == 0:
            continue
        var frame_table := assets_config.get_frame_table(entry.atlas_name)
        assert(frame_table != null, "道具引用了不存在的图集: ID:%d atlas:%s" % [entry.id, entry.atlas_name])
        if frame_table == null:
            continue
        assert(frame_table.frame_by_id.has(entry.sprite), "道具引用了图集中不存在的帧: ID:%d atlas:%s frame:%d" % [entry.id, entry.atlas_name, entry.sprite])
        var used_frame_ids := used_frame_ids_by_atlas.get(entry.atlas_name, {}) as Dictionary
        used_frame_ids[entry.sprite] = true
        used_frame_ids_by_atlas[entry.atlas_name] = used_frame_ids
    _audit_unused_item_resources(assets_config, used_frame_ids_by_atlas)

func assemble(assets_config: AssetsConfig) -> void:
    assert(assets_config != null, "道具资源未通过校验.")
    for item_id in _by_id.keys():
        var entry := _by_id[item_id] as Entry
        if entry.sprite > 0:
            entry.frame_table = assets_config.get_frame_table(entry.atlas_name)
            assert(entry.frame_table != null, "道具资源装配失败: ID:%d atlas:%s" % [entry.id, entry.atlas_name])
    _rebuild_group_indexes()

func _rebuild_group_indexes() -> void:
    _ids_by_group.clear()
    _attribute_values_by_group.clear()
    for raw_group_name in _item_groups.keys():
        var group_name := str(raw_group_name)
        var group_ids: Array[int] = []
        var attribute_value_set: Dictionary[int, bool] = {}
        for item_id in _by_id.keys():
            var entry := _by_id[item_id] as Entry
            if entry.group_name != group_name:
                continue
            group_ids.append(entry.id)
            attribute_value_set[entry.attribute] = true
        group_ids.sort()
        var attribute_values: Array[int] = []
        for attribute_value in attribute_value_set.keys():
            attribute_values.append(int(attribute_value))
        attribute_values.sort()
        _ids_by_group[group_name] = group_ids
        _attribute_values_by_group[group_name] = attribute_values

func _audit_unused_item_resources(assets_config: AssetsConfig, used_frame_ids_by_atlas: Dictionary[String, Dictionary]) -> void:
    _unused_atlas_names.clear()
    _unused_frame_ids_by_atlas.clear()
    var unused_frame_count := 0
    for atlas_name in assets_config.item_frame_table_by_name.keys():
        var frame_table := assets_config.item_frame_table_by_name[atlas_name] as AssetsConfig.FrameTable
        var used_frame_ids := used_frame_ids_by_atlas.get(atlas_name, {}) as Dictionary
        if used_frame_ids.is_empty():
            _unused_atlas_names.append(atlas_name)
        var unused_frame_ids: Array[int] = []
        for raw_frame_id in frame_table.frame_by_id.keys():
            var frame_id := int(raw_frame_id)
            if not used_frame_ids.has(frame_id):
                unused_frame_ids.append(frame_id)
        unused_frame_ids.sort()
        if not unused_frame_ids.is_empty():
            _unused_frame_ids_by_atlas[atlas_name] = unused_frame_ids
            unused_frame_count += unused_frame_ids.size()
    _unused_atlas_names.sort()
    if not _unused_atlas_names.is_empty() or unused_frame_count > 0:
        print("道具资源未引用报告: atlas=%d frame=%d" % [_unused_atlas_names.size(), unused_frame_count])

func get_by_id(item_id: int) -> Entry:
    return _by_id.get(item_id, null) as Entry

func has_id(item_id: int) -> bool:
    return _by_id.has(item_id)

func get_ids() -> Array[int]:
    var ids: Array[int] = []
    for item_id in _by_id.keys():
        ids.append(int(item_id))
    return ids

func get_ids_by_group(group_name: String) -> Array[int]:
    assert(_item_groups.has(group_name), "道具分组无效: group:%s" % group_name)
    var ids: Array[int] = []
    for item_id in _ids_by_group.get(group_name, []):
        ids.append(int(item_id))
    return ids

func get_attribute_values_by_group(group_name: String) -> Array[int]:
    assert(_item_groups.has(group_name), "道具分组无效: group:%s" % group_name)
    var attribute_values: Array[int] = []
    for attribute_value in _attribute_values_by_group.get(group_name, []):
        attribute_values.append(int(attribute_value))
    return attribute_values

func get_unused_atlas_names() -> Array[String]:
    return _unused_atlas_names.duplicate()

func get_unused_frame_ids_by_atlas() -> Dictionary[String, Array]:
    return _unused_frame_ids_by_atlas.duplicate(true)

func get_unused_frame_count() -> int:
    var count := 0
    for frame_ids in _unused_frame_ids_by_atlas.values():
        count += (frame_ids as Array).size()
    return count

func _parse_item_id(value) -> int:
    if value is int:
        return int(value)
    if value is String and (value as String).strip_edges().is_valid_int():
        return int(value)
    assert(false, "道具ID必须是整数: %s" % str(value))
    return 0

func _parse_sprite(value, item_id: int) -> int:
    assert(value is int, "道具sprite必须是整数: ID:%d value:%s" % [item_id, str(value)])
    return int(value)

func _parse_optional_string(item_data: Dictionary, field_name: String, item_id: int) -> String:
    if not item_data.has(field_name):
        return ""
    var value = item_data[field_name]
    assert(value is String, "道具%s必须是字符串: ID:%d value:%s" % [field_name, item_id, str(value)])
    return str(value).strip_edges()

func _parse_non_negative_int(value, item_id: int, field_name: String) -> int:
    assert(value is int, "道具%s必须是整数: ID:%d value:%s" % [field_name, item_id, str(value)])
    var result := int(value)
    assert(result >= 0, "道具%s不能为负数: ID:%d value:%d" % [field_name, item_id, result])
    return result

func _parse_int(value, item_id: int, field_name: String) -> int:
    assert(value is int, "道具%s必须是整数: ID:%d value:%s" % [field_name, item_id, str(value)])
    return int(value)

func _parse_modifier_range(item_data: Dictionary, item_id: int, field_name: String) -> Vector2i:
    var minimum := _parse_int(item_data.get("%s_min" % field_name, 0), item_id, "%s_min" % field_name)
    var maximum := _parse_int(item_data.get("%s_max" % field_name, 0), item_id, "%s_max" % field_name)
    assert(minimum <= maximum, "道具属性范围无效: ID:%d field:%s min:%d max:%d" % [item_id, field_name, minimum, maximum])
    return Vector2i(minimum, maximum)

func _parse_positive_use_value(value, item_id: int, effect_name: String) -> int:
    assert(value is int, "道具使用%s必须是整数: ID:%d value:%s" % [effect_name, item_id, str(value)])
    var result := int(value)
    assert(result > 0, "道具使用%s必须大于0: ID:%d value:%d" % [effect_name, item_id, result])
    return result

func _is_valid_atlas_path(atlas_name: String) -> bool:
    if atlas_name.is_empty() or atlas_name != atlas_name.strip_edges() or not atlas_name.begins_with("item/"):
        return false
    if atlas_name.contains("\\") or atlas_name.contains(":") or atlas_name.ends_with("/"):
        return false
    var lower_name := atlas_name.to_lower()
    if lower_name.ends_with(".png") or lower_name.ends_with(".tpsheet"):
        return false
    for segment in atlas_name.split("/", true):
        if segment.is_empty() or segment == "." or segment == "..":
            return false
    return true
