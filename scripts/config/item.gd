class_name ConfigItem
extends RefCounted

const Proto := preload("res://proto/sa.pb.gd")

# 合并读取普通道具、素材、货币、8类武器和7类装备配置文件的 items.<group>.<id> 配置.
# 分组只约束配置阶段的 ID 区间, 运行期仍按 ID 扁平查询并预挂载对应图集帧元数据.

static var _item_groups := {
    "item": [Proto.AssetID.AssetIDRange_Item_Start, Proto.AssetID.AssetIDRange_Item_Material_Start - 1, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "material": [Proto.AssetID.AssetIDRange_Item_Material_Start, Proto.AssetID.AssetIDRange_Item_Material_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "currency": [Proto.AssetID.AssetIDRange_Item_Currency_Start, Proto.AssetID.AssetIDRange_Item_Currency_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "equipmentChest": [Proto.AssetID.AssetIDRange_Item_Equipment_Chest_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Chest_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "equipmentHelmet": [Proto.AssetID.AssetIDRange_Item_Equipment_Helmet_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Helmet_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "equipmentShield": [Proto.AssetID.AssetIDRange_Item_Equipment_Shield_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Shield_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "equipmentGloves": [Proto.AssetID.AssetIDRange_Item_Equipment_Gloves_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Gloves_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "equipmentBelt": [Proto.AssetID.AssetIDRange_Item_Equipment_Belt_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Belt_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "equipmentBoots": [Proto.AssetID.AssetIDRange_Item_Equipment_Boots_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Boots_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "equipmentAccessory": [Proto.AssetID.AssetIDRange_Item_Equipment_Accessory_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Accessory_End, false, Proto.CharacterWeaponType.CharacterWeaponType_Unspecified],
    "weaponClaw": [Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Claw_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Claw_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Claw],
    "weaponAxe": [Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Axe_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Axe_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Axe],
    "weaponStaff": [Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Staff_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Staff_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Stick],
    "weaponSpear": [Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Spear_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Spear_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Spear],
    "weaponBow": [Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Bow_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Bow_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Bow],
    "weaponBoomerang": [Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Boomerang_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_Boomerang_End, true, Proto.CharacterWeaponType.CharacterWeaponType_Boomerang],
    "weaponThrowingAxe": [Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_ThrowingAxe_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_ThrowingAxe_End, true, Proto.CharacterWeaponType.CharacterWeaponType_ThrowingAxe],
    "weaponThrowingStone": [Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_ThrowingStone_Start, Proto.AssetID.AssetIDRange_Item_Equipment_Weapon_ThrowingStone_End, true, Proto.CharacterWeaponType.CharacterWeaponType_ThrowingStone],
}

static var _config_path_by_group := {
    "item": Constants.CONFIG_ITEM_PATH,
    "material": Constants.CONFIG_ITEM_MATERIAL_PATH,
    "currency": Constants.CONFIG_ITEM_CURRENCY_PATH,
    "weaponClaw": Constants.CONFIG_ITEM_WEAPON_PATHS[0],
    "weaponAxe": Constants.CONFIG_ITEM_WEAPON_PATHS[1],
    "weaponStaff": Constants.CONFIG_ITEM_WEAPON_PATHS[2],
    "weaponSpear": Constants.CONFIG_ITEM_WEAPON_PATHS[3],
    "weaponBow": Constants.CONFIG_ITEM_WEAPON_PATHS[4],
    "weaponBoomerang": Constants.CONFIG_ITEM_WEAPON_PATHS[5],
    "weaponThrowingAxe": Constants.CONFIG_ITEM_WEAPON_PATHS[6],
    "weaponThrowingStone": Constants.CONFIG_ITEM_WEAPON_PATHS[7],
    "equipmentChest": Constants.CONFIG_ITEM_EQUIPMENT_PATHS[0],
    "equipmentHelmet": Constants.CONFIG_ITEM_EQUIPMENT_PATHS[1],
    "equipmentShield": Constants.CONFIG_ITEM_EQUIPMENT_PATHS[2],
    "equipmentGloves": Constants.CONFIG_ITEM_EQUIPMENT_PATHS[3],
    "equipmentBelt": Constants.CONFIG_ITEM_EQUIPMENT_PATHS[4],
    "equipmentBoots": Constants.CONFIG_ITEM_EQUIPMENT_PATHS[5],
    "equipmentAccessory": Constants.CONFIG_ITEM_EQUIPMENT_PATHS[6],
}

# 装备说明由可验证的配置区间生成; effect_string 仅追加无法结构化表达的补充说明.
# 数组项依次为 EquipmentRecordAttribute、显示名称、是否按万分比转换为百分比.
const EQUIPMENT_EFFECT_ATTRIBUTE_DEFINITIONS := [
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Attack, "攻", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Defence, "防", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Quick, "敏", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_MaxHP, "HP", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_MaxMP, "MP", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Luck, "运", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Charm, "魅", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Avoid, "回避", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_PoisonResistance, "毒抗", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_ParalysisResistance, "麻抗", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_SleepResistance, "睡抗", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_StoneResistance, "石抗", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_DrunkResistance, "醉抗", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_ConfusionResistance, "乱抗", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Critical, "暴击", false],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Counter, "反击", true],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_DamageBonusPercent, "伤害加成", true],
    [Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_CritDamageBonusPercent, "暴击伤害加成", true],
]

# 附加异常精灵只保存在装备实例中. 名称前缀按原版技能段起始ID确定,
# 每段连续5个ID依次对应Lv1-Lv5, 不依赖技能显示名文本.
const WEAPON_SPIRIT_NAME_DEFINITIONS := [
    [8_200_130, "贝诺美斯"],
    [8_200_135, "贝洛萨"],
    [8_200_150, "威金尼尔"],
    [8_200_155, "威金娜斯"],
    [8_200_160, "迪所斯"],
    [8_200_165, "贝所金"],
    [8_200_170, "莱伊卡"],
    [8_200_175, "莱伊萨"],
    [8_200_180, "特洛西"],
    [8_200_185, "特洛金"],
]

const WEAPON_ELEMENT_NAME_BY_TYPE := {
    Proto.AssetElemental.AssetElemental_Earth: "塔耳塔",
    Proto.AssetElemental.AssetElemental_Water: "尼克斯",
    Proto.AssetElemental.AssetElemental_Fire: "弗烈顿",
    Proto.AssetElemental.AssetElemental_Wind: "亚伊欧",
}

# 铠甲实例只为正式制造流程可附加的Lv1-Lv5回复精灵生成名称前缀.
# 更高等级回复技能、异常精灵和配置自带技能均不参与铠甲实例命名.
const CHEST_SPIRIT_NAME_DEFINITIONS := [
    [8_200_000, "哈鲁"],
    [8_200_010, "芙雷雅"],
    [8_200_020, "提欧"],
]

# 头盔实例按五类净化精灵技能段生成名称前缀. 当前配置只有Lv1-Lv2,
# 这里按命名约定预留每段连续5个ID, 依次对应Lv1-Lv5.
const HELMET_SPIRIT_NAME_DEFINITIONS := [
    [8_200_070, "美鲁菲"],
    [8_200_090, "爱鲁菲"],
    [8_200_100, "所鲁菲"],
    [8_200_110, "渥鲁菲"],
    [8_200_120, "米鲁菲"],
]

# 铠甲和头盔使用相同的防具元素名称, 但各自使用独立的精灵技能段.
const ARMOR_ELEMENT_NAME_BY_TYPE := {
    Proto.AssetElemental.AssetElemental_Earth: "泰尔克斯",
    Proto.AssetElemental.AssetElemental_Water: "阿葵丽雅",
    Proto.AssetElemental.AssetElemental_Fire: "沙拉曼达",
    Proto.AssetElemental.AssetElemental_Wind: "弗斯温蒂",
}

class Entry extends RefCounted:
    var id: int
    var group_name: String
    var name: String
    var secret_name: String
    var effect_string: String
    var sprite: int
    var atlas_name: String
    var id_tier: int
    var level: int
    var profession: int
    var other_damage: int
    var other_defense: int
    var set_id: int
    var weapon_type: int
    var accessory_type: int
    var attack_number_min: int
    var attack_number_max: int
    var modifier_range_by_key: Dictionary[int, Vector2i] = {}
    # 装备只授予技能ID, 技能耗蓝统一从技能.yaml读取.
    var granted_skill_id: int
    var attribute: int
    var attribute_value: int
    var use_target: String
    var use_exp: int
    var use_loyalty: int
    var reward_id: int
    var battle_target_scope: String
    var battle_user_effect_id: int
    var battle_receive_effect_id: int
    var battle_effect_kind: String
    var battle_effect_value: int
    var battle_status_id: int
    var battle_duration: int
    var battle_base_success: int
    var battle_level_difference_range: int
    var battle_element: int
    var battle_power: int
    var frame_table: AssetsConfig.FrameTable
    var texture: AtlasTexture

    func show() -> String:
        return name

    func get_display_name() -> String:
        return secret_name if not secret_name.is_empty() else name

    ## 武器、铠甲与头盔实例名称由各自允许的附加精灵和元素实时派生, 不写回配置或档案.
    ## 具体实例统一使用name; 无实例目录及其他装备继续保留原有显示规则.
    func get_instance_display_name(equipment_record) -> String:
        if not is_weapon() and not is_chest() and not is_helmet():
            return get_display_name()
        if equipment_record == null:
            return name if is_weapon() else get_display_name()

        var prefix := ""
        var additional_skill_id := int(equipment_record.get_additional_skill_id())
        var spirit_definitions: Array = WEAPON_SPIRIT_NAME_DEFINITIONS
        var element_names: Dictionary = WEAPON_ELEMENT_NAME_BY_TYPE
        if is_chest():
            spirit_definitions = CHEST_SPIRIT_NAME_DEFINITIONS
            element_names = ARMOR_ELEMENT_NAME_BY_TYPE
        elif is_helmet():
            spirit_definitions = HELMET_SPIRIT_NAME_DEFINITIONS
            element_names = ARMOR_ELEMENT_NAME_BY_TYPE
        for definition in spirit_definitions:
            var first_skill_id := int(definition[0])
            if additional_skill_id >= first_skill_id and additional_skill_id <= first_skill_id + 4:
                prefix = "%sLv%d" % [str(definition[1]), additional_skill_id - first_skill_id + 1]
                break

        if equipment_record.has_element_attribute():
            var element_attribute = equipment_record.get_element_attribute()
            prefix += str(element_names.get(int(element_attribute.get_element()), ""))
        return prefix + name

    ## 商店等模板展示使用配置区间的中值; 区间不固定时追加问号.
    func get_catalog_effect_description() -> String:
        if not is_equipment():
            return effect_string
        var parts: Array[String] = []
        for definition in EQUIPMENT_EFFECT_ATTRIBUTE_DEFINITIONS:
            var attribute_key := int(definition[0])
            var value_range := get_modifier_range(attribute_key)
            var range_text := ConfigItem._format_weapon_catalog_range(
                str(definition[1]),
                value_range,
                bool(definition[2])
            )
            if not range_text.is_empty():
                parts.append(range_text)
            if attribute_key == Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Attack:
                var attack_count_text := ConfigItem._format_weapon_attack_count(
                    Vector2i(attack_number_min, attack_number_max),
                    false
                )
                if not attack_count_text.is_empty():
                    parts.append(attack_count_text)
        if other_damage != 0:
            parts.append("额外伤害%s" % ConfigItem._format_weapon_signed_value(other_damage, false))
        if other_defense != 0:
            parts.append("额外防御%s" % ConfigItem._format_weapon_signed_value(other_defense, false))
        if attribute != 0:
            parts.append("[%s] %d" % [ConfigItem.element_label(attribute), attribute_value])
        if granted_skill_id > 0:
            var skill_entry: ConfigSkill.Entry = ConfigManager.get_shared().skill.get_by_id(granted_skill_id)
            var skill_text := skill_entry.show() if skill_entry != null else str(granted_skill_id)
            var granted_skill_text := "授予技能 %s" % skill_text
            if skill_entry != null and skill_entry.mp_cost > 0:
                granted_skill_text = "%s, 消耗MP %d" % [granted_skill_text, skill_entry.mp_cost]
            parts.append(granted_skill_text)
        var supplemental_description := effect_string.strip_edges()
        if not supplemental_description.is_empty():
            parts.append(supplemental_description)
        return " ".join(parts)

    ## 实例属性值来自服务端 EquipmentRecord, 客户端配置区间只作为末尾范围提示.
    func format_weapon_instance_attribute(attribute_key: int, value: int) -> String:
        for definition in EQUIPMENT_EFFECT_ATTRIBUTE_DEFINITIONS:
            if int(definition[0]) != attribute_key:
                continue
            var percentage := bool(definition[2])
            return "%s%s %s" % [
                str(definition[1]),
                format_weapon_instance_value(attribute_key, value),
                ConfigItem._format_weapon_range(get_modifier_range(attribute_key), percentage),
            ]
        return ""

    func format_weapon_instance_value(attribute_key: int, value: int) -> String:
        for definition in EQUIPMENT_EFFECT_ATTRIBUTE_DEFINITIONS:
            if int(definition[0]) == attribute_key:
                return ConfigItem._format_weapon_signed_value(value, bool(definition[2]))
        return ConfigItem._format_weapon_signed_value(value, false)

    func get_weapon_instance_attack_count_description() -> String:
        return ConfigItem._format_weapon_attack_count(
            Vector2i(attack_number_min, attack_number_max),
            true
        )

    func is_pet_exp_item() -> bool:
        return use_target == "pet" and use_exp > 0

    func is_character_exp_item() -> bool:
        return use_target == "character" and use_exp > 0

    func is_pet_loyalty_item() -> bool:
        return use_target == "pet" and use_loyalty > 0

    func is_reward_item() -> bool:
        return use_target == "character" and reward_id > 0

    func is_battle_item() -> bool:
        return not battle_effect_kind.is_empty()

    func is_weapon() -> bool:
        return weapon_type > Proto.CharacterWeaponType.CharacterWeaponType_Unspecified and weapon_type < Proto.CharacterWeaponType.CharacterWeaponType_Max

    func is_accessory() -> bool:
        return AccessoryRules.matches_id(accessory_type, id)

    func is_chest() -> bool:
        return group_name == "equipmentChest"

    func is_helmet() -> bool:
        return group_name == "equipmentHelmet"

    func is_shield() -> bool:
        return group_name == "equipmentShield"

    func is_belt() -> bool:
        return group_name == "equipmentBelt"

    func is_boots() -> bool:
        return group_name == "equipmentBoots"

    # 穿戴部位按配置分组严格匹配, 防止仅凭“属于装备”把防具放入错误部位.
    func matches_equipment_type(equipment_type: int) -> bool:
        match equipment_type:
            Proto.EquipmentType.EquipmentType_Weapon:
                return is_weapon()
            Proto.EquipmentType.EquipmentType_Chest:
                return is_chest()
            Proto.EquipmentType.EquipmentType_Helmet:
                return is_helmet()
            Proto.EquipmentType.EquipmentType_Shield:
                return is_shield()
            Proto.EquipmentType.EquipmentType_Belt:
                return is_belt()
            Proto.EquipmentType.EquipmentType_Boots:
                return is_boots()
            Proto.EquipmentType.EquipmentType_Accessory1, Proto.EquipmentType.EquipmentType_Accessory2:
                return is_accessory()
            _:
                return false

    func is_equipment() -> bool:
        return is_weapon() or group_name.begins_with("equipment")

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

static func _format_weapon_catalog_range(label: String, value_range: Vector2i, percentage: bool) -> String:
    if value_range == Vector2i.ZERO:
        return ""
    var midpoint := int((value_range.x + value_range.y) / 2.0)
    var uncertainty := "?" if value_range.x != value_range.y else ""
    return "%s%s%s" % [label, _format_weapon_signed_value(midpoint, percentage), uncertainty]

static func _format_weapon_attack_count(value_range: Vector2i, include_range: bool) -> String:
    if value_range == Vector2i.ZERO or value_range == Vector2i.ONE:
        return ""
    var midpoint := int((value_range.x + value_range.y) / 2.0)
    var uncertainty := "?" if value_range.x != value_range.y else ""
    var text := "(x%d%s)" % [midpoint, uncertainty]
    if include_range:
        text += " [%d,%d]" % [value_range.x, value_range.y]
    return text

static func _format_weapon_signed_value(value: int, percentage: bool) -> String:
    var value_text := _format_basis_points(value) if percentage else str(value)
    return "+%s" % value_text if value > 0 else value_text

static func _format_weapon_range(value_range: Vector2i, percentage: bool) -> String:
    if percentage:
        return "[%s,%s]" % [_format_basis_points(value_range.x), _format_basis_points(value_range.y)]
    return "[%d,%d]" % [value_range.x, value_range.y]

static func _format_basis_points(value: int) -> String:
    var absolute_value := absi(value)
    var whole := int(absolute_value / 100.0)
    var fraction := absolute_value % 100
    var value_text := str(whole)
    if fraction != 0:
        value_text += ".%02d" % fraction
        value_text = value_text.trim_suffix("0")
    return ("-" if value < 0 else "") + value_text + "%"

static func element_label(element: int) -> String:
    match element:
        1:
            return "地"
        2:
            return "水"
        3:
            return "火"
        4:
            return "风"
        _:
            return "无元素"

# 道具 ID -> Entry.
var _by_id: Dictionary[int, Entry] = {}

# 配置装配后生成的分组索引和属性过滤项, 供商店等只读界面直接查询.
var _ids_by_group: Dictionary[String, Array] = {}
var _attribute_values_by_group: Dictionary[String, Array] = {}

# 未被道具、素材、货币、武器和装备配置使用的资源明细, 供测试和调试报告读取.
var _unused_atlas_names: Array[String] = []
var _unused_frame_ids_by_atlas: Dictionary[String, Array] = {}

func load() -> void:
    _by_id.clear()
    _ids_by_group.clear()
    _attribute_values_by_group.clear()
    _load_config_file(Constants.CONFIG_ITEM_PATH)
    _load_config_file(Constants.CONFIG_ITEM_MATERIAL_PATH)
    _load_config_file(Constants.CONFIG_ITEM_CURRENCY_PATH)
    for config_path in Constants.CONFIG_ITEM_WEAPON_PATHS:
        _load_config_file(config_path)
    for config_path in Constants.CONFIG_ITEM_EQUIPMENT_PATHS:
        _load_config_file(config_path)
    assert(not _by_id.is_empty(), "道具配置没有可用条目: 普通道具、素材、货币、8个武器文件、7个装备文件")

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
        var expected_path := str(_config_path_by_group.get(group_name, ""))
        assert(config_path == expected_path, "道具分组所属文件错误: file:%s group:%s" % [config_path, group_name])
        if config_path != expected_path:
            continue
        var raw_group_entries = item_groups[raw_group_name]
        assert(raw_group_entries is Dictionary, "道具分组必须是对象: file:%s group:%s" % [config_path, group_name])
        if not (raw_group_entries is Dictionary):
            continue
        var group_entries := raw_group_entries as Dictionary
        assert(group_name.begins_with("equipment") or not group_entries.is_empty(), "道具分组不能为空: file:%s group:%s" % [config_path, group_name])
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
        entry.id_tier = _parse_non_negative_int(item_data.get("idTier", 0), item_id, "idTier")
        assert(entry.id_tier <= 99, "道具武器等级超出范围: ID:%d idTier:%d" % [item_id, entry.id_tier])
        entry.level = _parse_non_negative_int(item_data.get("level", 0), item_id, "level")
        entry.profession = _parse_non_negative_int(item_data.get("neprof", 0), item_id, "neprof")
        assert(entry.profession <= Proto.CharacterProfession.CharacterProfession_Hunter, "道具职业限制无效: ID:%d neprof:%d" % [item_id, entry.profession])
        entry.other_damage = _parse_int(item_data.get("otdmags", 0), item_id, "otdmags")
        entry.other_defense = _parse_int(item_data.get("otdefcs", 0), item_id, "otdefcs")
        entry.set_id = _parse_non_negative_int(item_data.get("setId", 0), item_id, "setId")
        entry.weapon_type = int(group_definition[3])
        entry.accessory_type = _parse_non_negative_int(item_data.get("accessory_type", 0), item_id, "accessory_type")
        if group_name == "equipmentAccessory":
            assert(AccessoryRules.matches_id(entry.accessory_type, item_id), "首饰类型与 ID 区间不符: ID:%d accessory_type:%d" % [item_id, entry.accessory_type])
            if not AccessoryRules.matches_id(entry.accessory_type, item_id):
                continue
        else:
            assert(entry.accessory_type == 0, "非首饰分组不能配置首饰类型: ID:%d" % item_id)
            if entry.accessory_type != 0:
                continue
        var attack_number_range := _parse_item_range(item_data, item_id, "attacknum", is_weapon, true)
        entry.attack_number_min = attack_number_range.x
        entry.attack_number_max = attack_number_range.y
        assert(entry.attack_number_min <= entry.attack_number_max, "道具攻击次数范围无效: ID:%d min:%d max:%d" % [item_id, entry.attack_number_min, entry.attack_number_max])
        entry.modifier_range_by_key = {
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Attack: _parse_item_range(item_data, item_id, "attack", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Defence: _parse_item_range(item_data, item_id, "defence", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Quick: _parse_item_range(item_data, item_id, "quick", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_MaxHP: _parse_item_range(item_data, item_id, "hp", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_MaxMP: _parse_item_range(item_data, item_id, "mp", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Luck: _parse_item_range(item_data, item_id, "luck", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Charm: _parse_item_range(item_data, item_id, "charm", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Avoid: _parse_item_range(item_data, item_id, "avoid", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_PoisonResistance: _parse_item_range(item_data, item_id, "poison", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_ParalysisResistance: _parse_item_range(item_data, item_id, "paralysis", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_SleepResistance: _parse_item_range(item_data, item_id, "sleep", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_StoneResistance: _parse_item_range(item_data, item_id, "stone", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_DrunkResistance: _parse_item_range(item_data, item_id, "drunk", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_ConfusionResistance: _parse_item_range(item_data, item_id, "confusion", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Critical: _parse_item_range(item_data, item_id, "critical", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_Counter: _parse_item_range(item_data, item_id, "counter_modifier", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_DamageBonusPercent: _parse_item_range(item_data, item_id, "damage_bonus_percent", is_weapon),
            Proto.EquipmentRecordAttribute.EquipmentRecordAttribute_CritDamageBonusPercent: _parse_item_range(item_data, item_id, "crit_damage_bonus_percent", is_weapon),
        }
        entry.granted_skill_id = _parse_non_negative_int(item_data.get("magicid", 0), item_id, "magicid")
        assert(entry.granted_skill_id == 0 or Share.is_skill_id(entry.granted_skill_id), "装备授予技能ID超出范围: ID:%d skill:%d" % [item_id, entry.granted_skill_id])
        entry.attribute = _parse_non_negative_int(item_data.get("attrib", 0), item_id, "attrib")
        entry.attribute_value = _parse_non_negative_int(item_data.get("attribvalue", 0), item_id, "attribvalue")
        assert(entry.attribute <= 4, "道具元素类型无效: ID:%d attrib:%d" % [item_id, entry.attribute])
        assert(entry.attribute_value <= Proto.Constants.Constants_Elemental_Total_Point, "道具元素值无效: ID:%d attribvalue:%d" % [item_id, entry.attribute_value])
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
        _load_battle_use(entry, item_data.get("battleUse", null), entry.is_equipment())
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
    var effect_count := int(use_data.has("exp")) + int(use_data.has("loyalty")) + int(use_data.has("rewardId"))
    assert(effect_count == 1, "道具必须且只能配置一种使用效果: ID:%d" % entry.id)
    if use_data.has("exp"):
        entry.use_exp = _parse_positive_use_value(use_data.get("exp", null), entry.id, "经验值")
    elif use_data.has("loyalty"):
        assert(entry.use_target == "pet", "忠诚度道具只能用于宠物: ID:%d" % entry.id)
        entry.use_loyalty = _parse_positive_use_value(use_data.get("loyalty", null), entry.id, "忠诚度")
    elif use_data.has("rewardId"):
        assert(entry.use_target == "character", "奖励包道具只能用于角色: ID:%d" % entry.id)
        entry.reward_id = _parse_positive_use_value(use_data.get("rewardId", null), entry.id, "奖励包ID")

func _load_battle_use(entry: Entry, raw_use, is_equipment: bool) -> void:
    if raw_use == null:
        return
    assert(not is_equipment and raw_use is Dictionary, "装备不能配置战斗使用效果: ID:%d" % entry.id)
    if not (raw_use is Dictionary):
        return
    var data := raw_use as Dictionary
    entry.battle_target_scope = str(data.get("targetScope", ""))
    assert(entry.battle_target_scope in ["singleAlly", "singleDeadAlly", "singleOpponent", "none"], "战斗道具目标范围无效: ID:%d" % entry.id)
    entry.battle_user_effect_id = _parse_non_negative_int(data.get("userEffectId", 0), entry.id, "battleUse.userEffectId")
    entry.battle_receive_effect_id = _parse_non_negative_int(data.get("receiveEffectId", 0), entry.id, "battleUse.receiveEffectId")
    for definition in [["hpRecovery", "hp"], ["mpRecovery", "mp"], ["resurrection", "resurrection"]]:
        if data.has(definition[0]):
            assert(entry.battle_effect_kind.is_empty(), "战斗道具只能配置一种效果: ID:%d" % entry.id)
            entry.battle_effect_kind = definition[1]
            entry.battle_effect_value = _parse_positive_use_value(data[definition[0]], entry.id, definition[0])
    if data.has("statusRecovery"):
        entry.battle_effect_kind = "statusRecovery"
        entry.battle_status_id = _parse_positive_use_value((data["statusRecovery"] as Dictionary).get("statusId"), entry.id, "statusRecovery.statusId")
    elif data.has("statusChange"):
        var status := data["statusChange"] as Dictionary
        entry.battle_effect_kind = "statusChange"
        entry.battle_status_id = _parse_positive_use_value(status.get("statusId"), entry.id, "statusChange.statusId")
        entry.battle_duration = _parse_positive_use_value(status.get("durationActions"), entry.id, "statusChange.durationActions")
        entry.battle_base_success = _parse_positive_use_value(status.get("baseSuccess"), entry.id, "statusChange.baseSuccess")
        entry.battle_level_difference_range = _parse_positive_use_value(status.get("levelDifferenceRange"), entry.id, "statusChange.levelDifferenceRange")
    elif data.has("fieldAttribute"):
        var field := data["fieldAttribute"] as Dictionary
        entry.battle_effect_kind = "fieldAttribute"
        entry.battle_element = _parse_positive_use_value(field.get("element"), entry.id, "fieldAttribute.element")
        entry.battle_power = _parse_positive_use_value(field.get("power"), entry.id, "fieldAttribute.power")
        entry.battle_duration = _parse_positive_use_value(field.get("durationRounds"), entry.id, "fieldAttribute.durationRounds")
    assert(entry.is_battle_item(), "战斗道具缺少效果: ID:%d" % entry.id)

func check(assets_config: AssetsConfig, reward_config: ConfigReward = null) -> void:
    assert(assets_config != null, "道具资源管理器不能为空.")
    var used_frame_ids_by_atlas: Dictionary[String, Dictionary] = {}
    for item_id in _by_id.keys():
        var entry := _by_id[item_id] as Entry
        if entry.reward_id > 0:
            assert(reward_config != null and reward_config.get_by_id(entry.reward_id) != null, "道具引用了未定义奖励包: item:%d reward:%d" % [entry.id, entry.reward_id])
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

func _parse_item_range(
    item_data: Dictionary,
    item_id: int,
    field_name: String,
    array_format: bool,
    non_negative := false
) -> Vector2i:
    if array_format:
        var legacy_minimum := "%s_min" % field_name
        var legacy_maximum := "%s_max" % field_name
        assert(not item_data.has(legacy_minimum) and not item_data.has(legacy_maximum), "武器%s必须使用二元素数组, 不再接受%s/%s: ID:%d" % [field_name, legacy_minimum, legacy_maximum, item_id])
        if not item_data.has(field_name):
            return Vector2i.ZERO
        var value = item_data[field_name]
        assert(value is Array and (value as Array).size() == 2, "武器%s必须是包含最小值和最大值的二元素数组: ID:%d value:%s" % [field_name, item_id, str(value)])
        if value is not Array or (value as Array).size() != 2:
            return Vector2i.ZERO
        var values := value as Array
        var minimum := _parse_int(values[0], item_id, "%s[0]" % field_name)
        var maximum := _parse_int(values[1], item_id, "%s[1]" % field_name)
        if non_negative:
            assert(minimum >= 0 and maximum >= 0, "武器%s不能为负数: ID:%d value:%s" % [field_name, item_id, str(value)])
        assert(minimum <= maximum, "道具属性范围无效: ID:%d field:%s min:%d max:%d" % [item_id, field_name, minimum, maximum])
        return Vector2i(minimum, maximum)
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
