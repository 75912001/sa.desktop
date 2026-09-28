extends Node

# GRecord 保存当前登录会话和服务端权威 AccountRecord.
# 桌面端不再创建本地默认账号记录; 登录必须完成 HTTP, gateway TCP verify,
# 以及 AccountRecordReq/CharacterCreateReq 服务端档案流程后, 才能继续执行角色上线和场景创建流程.

var account_record = null
var login_session: Dictionary = {}
var character_effective_attribute_by_uuid: Dictionary = {}

signal pet_carry_status_changed(character_uuid: int, change_list: Array)
signal pet_warehouse_changed(character_uuid: int, pet_uuid: int, deposited: bool)
signal character_changed(character_uuid: int)
signal pet_changed(character_uuid: int, pet_uuid_list: Array)
signal item_changed(character_uuid: int, item_id_list: Array)
signal item_warehouse_changed(character_uuid: int, item_id: int, equipment_uuid: int, deposited: bool)
signal equipment_changed(character_uuid: int, equipment_uuid_list: Array)
signal character_effective_attribute_changed(character_uuid: int)
signal task_changed(character_uuid: int, task_id_list: Array)

const EQUIPMENT_ATTRIBUTE_KEYS: Array[int] = [
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Attack,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Defence,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Quick,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_MaxHP,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_MaxMP,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Luck,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Charm,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Avoid,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_PoisonResistance,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_ParalysisResistance,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_SleepResistance,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_StoneResistance,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_DrunkResistance,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_ConfusionResistance,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Critical,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_Counter,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_DamageBonusPercent,
    GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_CritDamageBonusPercent,
]

const STATUS_SPIRIT_RESISTANCE_ATTRIBUTE_BY_KIND := {
    "poisonSpirit": GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_PoisonResistance,
    "sleepSpirit": GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_SleepResistance,
    "stoneSpirit": GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_StoneResistance,
    "drunkSpirit": GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_DrunkResistance,
    "confusionSpirit": GPB.EquipmentRecordAttribute.EquipmentRecordAttribute_ConfusionResistance,
}

# 根据实例唯一附加技能实时派生五系抗性. 命中异常精灵类别时该类别固定+10, 其他四类固定-10;
# 配置自带技能和麻痹抗性不参与, 因而不需要增加或持久化装备实例字段.
func equipment_skill_resistance_modifiers(equipment_record) -> Dictionary[int, int]:
    if equipment_record == null:
        return {}
    var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(int(equipment_record.get_additional_skill_id()))
    if skill_entry == null:
        return {}
    var active_attribute_key := int(STATUS_SPIRIT_RESISTANCE_ATTRIBUTE_BY_KIND.get(skill_entry.status_spirit_kind, 0))
    if active_attribute_key == 0:
        return {}
    var modifiers: Dictionary[int, int] = {}
    for raw_attribute_key in STATUS_SPIRIT_RESISTANCE_ATTRIBUTE_BY_KIND.values():
        var attribute_key := int(raw_attribute_key)
        modifiers[attribute_key] = 10 if attribute_key == active_attribute_key else -10
    return modifiers

func create_record_with_login_session(session: Dictionary) -> void:
    _validate_login_session(session)
    login_session = session.duplicate(true)
    account_record = session["accountRecord"]
    var effective_error := _replace_initial_character_effective_attributes(
        Array(session.get("characterEffectiveAttributeList", []))
    )
    assert(effective_error.is_empty(), effective_error)

func update_account_record(updated_account_record) -> void:
    assert(not login_session.is_empty(), "尚未登录, 无法更新 AccountRecord.")
    assert(updated_account_record != null, "更新 AccountRecord 不能为空.")
    assert(int(updated_account_record.get_aid()) == int(login_session["aid"]), "更新 AccountRecord.aid 与当前登录 session.aid 不一致.")
    account_record = updated_account_record
    login_session["accountRecord"] = updated_account_record

# 创建回复只携带一个角色, 必须合并到所有角色共用的当前 AccountRecord.
# 在校验和复制新记录后只替换目标空槽, 保留其他角色已经提交的资产, 背包和穿戴状态;
# 回复不携带账号 used_uuid, 因此不能从角色或宠物 UUID 推导或回退当前游标.
func apply_character_create(slot_index: int, character_record) -> String:
    if account_record == null:
        return "本地账号档案为空, 无法应用创建角色响应."
    var character_record_list: Array = account_record.get_character_record_list()
    if slot_index < 0 or slot_index >= character_record_list.size():
        return "创建角色响应对应的本地槽位无效."
    var current_character = character_record_list[slot_index]
    if current_character == null or (current_character.get_base() != null and int(current_character.get_base().get_uuid()) != 0):
        return "创建角色响应对应的本地槽位已被占用."
    if character_record == null or character_record.get_base() == null:
        return "创建角色响应缺少角色基础档案."
    var base_record = character_record.get_base()
    var character_uuid := int(base_record.get_uuid())
    if character_uuid <= 0:
        return "创建角色响应的角色 UUID 无效."
    var character_id := int(base_record.get_asset_id())
    if character_id < GPB.AssetID.AssetIDRange_Character_Start or character_id > GPB.AssetID.AssetIDRange_Character_End:
        return "创建角色响应的角色资源 ID 无效."
    if int(base_record.get_create_timestamp_ms()) <= 0:
        return "创建角色响应缺少角色创建时间."
    if not _is_valid_base_elemental(base_record.get_elemental()):
        return "创建角色响应的基础元素百分比分配无效."
    if character_record.get_item_bag() == null or character_record.get_equipment() == null:
        return "创建角色响应缺少背包或穿戴结构."
    for existing_character in character_record_list:
        if existing_character != null and existing_character.get_base() != null and int(existing_character.get_base().get_uuid()) == character_uuid:
            return "创建角色响应包含重复角色 UUID."
    var pet_record_list: Array = character_record.get_pet_record_list()
    if pet_record_list.size() > int(GPB.PetRecordLimit.PetRecordLimit_MaxCarryCount):
        return "创建角色响应的随身宠物超过容量上限."
    var pet_uuid_set: Dictionary = {}
    for pet_record in pet_record_list:
        if pet_record == null or int(pet_record.get_uuid()) <= 0 or pet_uuid_set.has(int(pet_record.get_uuid())):
            return "创建角色响应包含非法或重复宠物 UUID."
        if not _is_valid_pet_skill_id_list(pet_record.get_skill_id_list()):
            return "创建角色响应包含非法宠物技能槽."
        if not _is_valid_pet_growth_attribute(pet_record):
            return "创建角色响应包含非法宠物成长属性引用."
        pet_uuid_set[int(pet_record.get_uuid())] = true
    var verified_character = GPB.CharacterRecord.new()
    if verified_character.from_bytes(character_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "创建角色响应无法序列化."

    character_record_list[slot_index] = verified_character
    login_session["accountRecord"] = account_record
    character_changed.emit(character_uuid)
    return ""

func get_character_effective_attribute(character_uuid: int):
    return character_effective_attribute_by_uuid.get(int(character_uuid), null)


func apply_character_effective_attribute(effective_attribute) -> String:
    var effective_error := _validate_character_effective_attribute(effective_attribute)
    if not effective_error.is_empty():
        return effective_error
    var verified_effective = GPB.CharacterEffectiveAttribute.new()
    if verified_effective.from_bytes(effective_attribute.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "角色有效属性无法序列化."
    var character_uuid := int(verified_effective.get_character_uuid())
    character_effective_attribute_by_uuid[character_uuid] = verified_effective
    login_session["characterEffectiveAttributeList"] = character_effective_attribute_by_uuid.values()
    character_effective_attribute_changed.emit(character_uuid)
    return ""

func apply_character_equipment_replace(response) -> String:
    if response == null or account_record == null:
        return "换装响应或本地账号档案为空."
    var character_uuid := int(response.get_character_uuid())
    var equipment_type := int(response.get_equipment_type())
    if character_uuid <= 0 or equipment_type not in [
        GPB.EquipmentType.EquipmentType_Weapon,
        GPB.EquipmentType.EquipmentType_Chest,
        GPB.EquipmentType.EquipmentType_Helmet,
        GPB.EquipmentType.EquipmentType_Shield,
        GPB.EquipmentType.EquipmentType_Belt,
        GPB.EquipmentType.EquipmentType_Boots,
        GPB.EquipmentType.EquipmentType_Accessory1,
        GPB.EquipmentType.EquipmentType_Accessory2,
    ]:
        return "换装响应的角色或装备位置无效."
    var item_bag = response.get_item_bag()
    var equipment = response.get_equipment()
    var effective_attribute = response.get_effective_attribute()
    if item_bag == null or effective_attribute == null:
        return "换装响应缺少背包或有效属性."

    var next_account_record = GPB.AccountRecord.new()
    if next_account_record.from_bytes(account_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "本地账号档案无法复制换装结果."
    var next_character = _find_character_record_in(next_account_record, character_uuid)
    if next_character == null:
        return "本地账号档案找不到换装角色."
    next_character.clear_item_bag()
    if next_character.new_item_bag().from_bytes(item_bag.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "换装响应的背包无法写入账号副本."
    var next_equipment = next_character.get_equipment()
    if next_equipment == null:
        return "本地账号档案的穿戴状态为空."
    var target_equipment = null
    match equipment_type:
        GPB.EquipmentType.EquipmentType_Weapon:
            next_equipment.clear_weapon()
            target_equipment = next_equipment.new_weapon() if equipment != null else null
        GPB.EquipmentType.EquipmentType_Chest:
            next_equipment.clear_chest()
            target_equipment = next_equipment.new_chest() if equipment != null else null
        GPB.EquipmentType.EquipmentType_Helmet:
            next_equipment.clear_helmet()
            target_equipment = next_equipment.new_helmet() if equipment != null else null
        GPB.EquipmentType.EquipmentType_Shield:
            next_equipment.clear_shield()
            target_equipment = next_equipment.new_shield() if equipment != null else null
        GPB.EquipmentType.EquipmentType_Belt:
            next_equipment.clear_belt()
            target_equipment = next_equipment.new_belt() if equipment != null else null
        GPB.EquipmentType.EquipmentType_Boots:
            next_equipment.clear_boots()
            target_equipment = next_equipment.new_boots() if equipment != null else null
        GPB.EquipmentType.EquipmentType_Accessory1:
            next_equipment.clear_accessory1()
            target_equipment = next_equipment.new_accessory1() if equipment != null else null
        GPB.EquipmentType.EquipmentType_Accessory2:
            next_equipment.clear_accessory2()
            target_equipment = next_equipment.new_accessory2() if equipment != null else null
    if target_equipment != null and target_equipment.from_bytes(equipment.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "换装响应的目标部位装备无法写入账号副本."
    var state_error := _validate_character_equipment_state(item_bag, next_equipment)
    if not state_error.is_empty():
        return state_error
    var effective_error := _validate_character_effective_attribute(effective_attribute, next_equipment)
    if not effective_error.is_empty() or int(effective_attribute.get_character_uuid()) != character_uuid:
        return effective_error if not effective_error.is_empty() else "换装响应的有效属性角色不一致."
    var verified_effective = GPB.CharacterEffectiveAttribute.new()
    if verified_effective.from_bytes(effective_attribute.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "换装响应的有效属性无法序列化."

    account_record = next_account_record
    login_session["accountRecord"] = next_account_record
    character_effective_attribute_by_uuid[character_uuid] = verified_effective
    login_session["characterEffectiveAttributeList"] = character_effective_attribute_by_uuid.values()
    var equipment_uuid_list: Array = []
    for raw_equipment_uuid in item_bag.get_equipment_record_map().keys():
        equipment_uuid_list.append(int(raw_equipment_uuid))
    for equipped in [
        next_equipment.get_weapon(),
        next_equipment.get_chest(),
        next_equipment.get_helmet(),
        next_equipment.get_shield(),
        next_equipment.get_belt(),
        next_equipment.get_boots(),
        next_equipment.get_accessory1(),
        next_equipment.get_accessory2(),
    ]:
        if equipped != null:
            equipment_uuid_list.append(int(equipped.get_uuid()))
    equipment_uuid_list.sort()
    character_changed.emit(character_uuid)
    equipment_changed.emit(character_uuid, equipment_uuid_list)
    character_effective_attribute_changed.emit(character_uuid)
    return ""

func apply_character_combat_equipment_changed(character_uuid: int, change) -> String:
    if account_record == null or character_uuid <= 0 or change == null or change.get_item_bag() == null \
        or change.get_equipment() == null or change.get_effective_attribute() == null:
        return "战斗换装通知或本地账号档案为空."
    var next_account_record = GPB.AccountRecord.new()
    if next_account_record.from_bytes(account_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "本地账号档案无法复制战斗换装结果."
    var next_character = _find_character_record_in(next_account_record, character_uuid)
    if next_character == null:
        return "本地账号档案找不到战斗换装角色."
    next_character.clear_item_bag()
    next_character.clear_equipment()
    if next_character.new_item_bag().from_bytes(change.get_item_bag().to_bytes()) != GPB.PB_ERR.NO_ERRORS \
        or next_character.new_equipment().from_bytes(change.get_equipment().to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "战斗换装通知无法复制背包或装备."
    var state_error := _validate_character_equipment_state(next_character.get_item_bag(), next_character.get_equipment())
    if not state_error.is_empty():
        return state_error
    var effective = change.get_effective_attribute()
    var effective_error := _validate_character_effective_attribute(effective, next_character.get_equipment())
    if not effective_error.is_empty() or int(effective.get_character_uuid()) != character_uuid:
        return effective_error if not effective_error.is_empty() else "战斗换装有效属性角色不一致."
    var verified_effective = GPB.CharacterEffectiveAttribute.new()
    if verified_effective.from_bytes(effective.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "战斗换装有效属性无法复制."
    account_record = next_account_record
    login_session["accountRecord"] = next_account_record
    character_effective_attribute_by_uuid[character_uuid] = verified_effective
    login_session["characterEffectiveAttributeList"] = character_effective_attribute_by_uuid.values()
    var equipment_uuid_list: Array = []
    for raw_equipment_uuid in next_character.get_item_bag().get_equipment_record_map().keys():
        equipment_uuid_list.append(int(raw_equipment_uuid))
    for equipped in [
        next_character.get_equipment().get_weapon(),
        next_character.get_equipment().get_chest(),
        next_character.get_equipment().get_helmet(),
        next_character.get_equipment().get_shield(),
        next_character.get_equipment().get_belt(),
        next_character.get_equipment().get_boots(),
        next_character.get_equipment().get_accessory1(),
        next_character.get_equipment().get_accessory2(),
    ]:
        if equipped != null:
            equipment_uuid_list.append(int(equipped.get_uuid()))
    equipment_uuid_list.sort()
    character_changed.emit(character_uuid)
    equipment_changed.emit(character_uuid, equipment_uuid_list)
    character_effective_attribute_changed.emit(character_uuid)
    return ""

func _replace_initial_character_effective_attributes(effective_attribute_list: Array) -> String:
    var expected_character_uuid_set: Dictionary = {}
    for character_record in account_record.get_character_record_list():
        if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) > 0:
            if not _is_valid_base_elemental(character_record.get_base().get_elemental()):
                return "账号档案包含非法的角色基础元素百分比分配."
            var equipment_state_error := _validate_character_equipment_state(character_record.get_item_bag(), character_record.get_equipment())
            if not equipment_state_error.is_empty():
                return equipment_state_error
            expected_character_uuid_set[int(character_record.get_base().get_uuid())] = true
    var item_warehouse = account_record.get_item_warehouse()
    if item_warehouse == null:
        return "账号物品仓库为空."
    for raw_equipment_uuid in item_warehouse.get_equipment_record_map().keys():
        var equipment_uuid := int(raw_equipment_uuid)
        var equipment_error := _validate_equipment_record(item_warehouse.get_equipment_record_map()[raw_equipment_uuid], equipment_uuid)
        if not equipment_error.is_empty():
            return equipment_error
    if effective_attribute_list.size() != expected_character_uuid_set.size():
        return "账号档案的角色有效属性数量不一致."
    var next_effective_by_uuid: Dictionary = {}
    for effective_attribute in effective_attribute_list:
        var effective_error := _validate_character_effective_attribute(effective_attribute)
        if not effective_error.is_empty():
            return effective_error
        var character_uuid := int(effective_attribute.get_character_uuid())
        if not expected_character_uuid_set.has(character_uuid) or next_effective_by_uuid.has(character_uuid):
            return "账号档案包含未知或重复的角色有效属性."
        var verified_effective = GPB.CharacterEffectiveAttribute.new()
        if verified_effective.from_bytes(effective_attribute.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
            return "账号档案的角色有效属性无法序列化."
        next_effective_by_uuid[character_uuid] = verified_effective
    character_effective_attribute_by_uuid = next_effective_by_uuid
    login_session["characterEffectiveAttributeList"] = next_effective_by_uuid.values()
    return ""

func _is_valid_base_elemental(elemental) -> bool:
    if elemental == null:
        return false
    var values: Array[int] = [
        int(elemental.get_earth()),
        int(elemental.get_water()),
        int(elemental.get_fire()),
        int(elemental.get_wind()),
    ]
    var total := 0
    var active_indexes: Array[int] = []
    for index in range(values.size()):
        var value := values[index]
        if value < 0 or value > int(GPB.Constants.Constants_Elemental_Total_Point):
            return false
        total += value
        if value > 0:
            active_indexes.append(index)
    if total != int(GPB.Constants.Constants_Elemental_Total_Point):
        return false
    if active_indexes.size() == 1:
        return true
    if active_indexes.size() != int(GPB.Constants.Constants_Elemental_Max_Active_Type_Count):
        return false
    var distance: int = abs(active_indexes[0] - active_indexes[1])
    return distance == 1 or distance == values.size() - 1

func _validate_character_effective_attribute(effective_attribute, equipment_override = null) -> String:
    if effective_attribute == null:
        return "角色有效属性为空."
    var character_uuid := int(effective_attribute.get_character_uuid())
    var character_record = _find_character_record(character_uuid)
    if character_record == null:
        return "角色有效属性引用了不存在的角色."
    var elemental = effective_attribute.get_elemental()
    var elemental_max := int(GPB.Constants.Constants_Elemental_Total_Point)
    if elemental == null or int(elemental.get_earth()) > elemental_max or int(elemental.get_water()) > elemental_max or int(elemental.get_fire()) > elemental_max or int(elemental.get_wind()) > elemental_max:
        return "角色有效属性的元素百分比无效."
    if int(effective_attribute.get_max_mp()) > 1000:
        return "角色有效属性的魔法上限无效."
    if int(effective_attribute.get_effective_luck()) < 1 or int(effective_attribute.get_effective_luck()) > 5:
        return "角色有效属性的运气无效."
    if int(effective_attribute.get_effective_charm()) > 100:
        return "角色有效属性的魅力无效."
    if int(effective_attribute.get_defense()) < -100 or int(effective_attribute.get_agility()) < -100:
        return "角色有效属性的防御或敏捷无效."
    for modifier in [
        int(effective_attribute.get_critical_modifier()),
        int(effective_attribute.get_crit_damage_bonus_percent()),
        int(effective_attribute.get_paralysis_resistance_modifier()),
        int(effective_attribute.get_sleep_resistance_modifier()),
        int(effective_attribute.get_stone_resistance_modifier()),
        int(effective_attribute.get_drunk_resistance_modifier()),
        int(effective_attribute.get_confusion_resistance_modifier()),
        int(effective_attribute.get_damage_bonus_percent()),
    ]:
        if modifier < -2147483648 or modifier > 2147483647:
            return "角色有效属性的战斗修正值超出int32范围."
    var equipment = equipment_override if equipment_override != null else character_record.get_equipment()
    if equipment == null:
        return "角色有效属性对应的穿戴状态为空."
    var expected_weapon_type: int = GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
    if equipment.get_weapon() != null:
        var item_entry = GCfgMgr.item_config.get_by_id(int(equipment.get_weapon().get_asset_id()))
        if item_entry == null or not item_entry.is_weapon():
            return "角色有效属性对应的武器配置无效."
        expected_weapon_type = int(item_entry.weapon_type)
    if int(effective_attribute.get_weapon_type()) != expected_weapon_type:
        return "角色有效属性的武器类型与穿戴状态不一致."
    return ""

func _validate_character_equipment_state(item_bag, equipment) -> String:
    if item_bag == null or equipment == null:
        return "角色背包或穿戴状态为空."
    var equipment_record_map: Dictionary = item_bag.get_equipment_record_map()
    if item_bag.get_item_count_map().size() + equipment_record_map.size() > int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
        return "角色背包超过容量上限."
    var seen_uuid: Dictionary = {}
    for raw_equipment_uuid in equipment_record_map.keys():
        var equipment_uuid := int(raw_equipment_uuid)
        var equipment_error := _validate_equipment_record(equipment_record_map[raw_equipment_uuid], equipment_uuid)
        if not equipment_error.is_empty() or seen_uuid.has(equipment_uuid):
            return equipment_error if not equipment_error.is_empty() else "角色背包含有重复装备 UUID."
        seen_uuid[equipment_uuid] = true
    for unsupported_record in [equipment.get_gloves()]:
        if unsupported_record != null:
            return "角色穿戴状态包含尚未支持的装备位置."
    var weapon = equipment.get_weapon()
    if weapon != null:
        var weapon_uuid := int(weapon.get_uuid())
        var weapon_error := _validate_equipment_record(weapon, weapon_uuid)
        var weapon_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(weapon.get_asset_id()))
        if not weapon_error.is_empty():
            return weapon_error
        if weapon_entry == null or not weapon_entry.is_weapon():
            return "角色武器位引用了非武器装备."
        if seen_uuid.has(weapon_uuid):
            return "角色武器 UUID 同时存在于背包中."
        seen_uuid[weapon_uuid] = true
    var chest = equipment.get_chest()
    if chest != null:
        var chest_uuid := int(chest.get_uuid())
        var chest_error := _validate_equipment_record(chest, chest_uuid)
        var chest_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(chest.get_asset_id()))
        if not chest_error.is_empty():
            return chest_error
        if chest_entry == null or not chest_entry.is_chest():
            return "角色胸甲位引用了非铠甲装备."
        if seen_uuid.has(chest_uuid):
            return "角色胸甲 UUID 同时存在于背包或其他穿戴位中."
        seen_uuid[chest_uuid] = true
    var helmet = equipment.get_helmet()
    if helmet != null:
        var helmet_uuid := int(helmet.get_uuid())
        var helmet_error := _validate_equipment_record(helmet, helmet_uuid)
        var helmet_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(helmet.get_asset_id()))
        if not helmet_error.is_empty():
            return helmet_error
        if helmet_entry == null or not helmet_entry.is_helmet():
            return "角色头盔位引用了非头盔装备."
        if seen_uuid.has(helmet_uuid):
            return "角色头盔 UUID 同时存在于背包或其他穿戴位中."
        seen_uuid[helmet_uuid] = true
    var shield = equipment.get_shield()
    if shield != null:
        var shield_uuid := int(shield.get_uuid())
        var shield_error := _validate_equipment_record(shield, shield_uuid)
        var shield_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(shield.get_asset_id()))
        if not shield_error.is_empty():
            return shield_error
        if shield_entry == null or not shield_entry.is_shield():
            return "角色盾牌位引用了非盾牌装备."
        if seen_uuid.has(shield_uuid):
            return "角色盾牌 UUID 同时存在于背包或其他穿戴位中."
        seen_uuid[shield_uuid] = true
    var belt = equipment.get_belt()
    if belt != null:
        var belt_uuid := int(belt.get_uuid())
        var belt_error := _validate_equipment_record(belt, belt_uuid)
        var belt_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(belt.get_asset_id()))
        if not belt_error.is_empty():
            return belt_error
        if belt_entry == null or not belt_entry.is_belt():
            return "角色腰带位引用了非腰带装备."
        if seen_uuid.has(belt_uuid):
            return "角色腰带 UUID 同时存在于背包或其他穿戴位中."
        seen_uuid[belt_uuid] = true
    var boots = equipment.get_boots()
    if boots != null:
        var boots_uuid := int(boots.get_uuid())
        var boots_error := _validate_equipment_record(boots, boots_uuid)
        var boots_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(boots.get_asset_id()))
        if not boots_error.is_empty():
            return boots_error
        if boots_entry == null or not boots_entry.is_boots():
            return "角色靴子位引用了非靴子装备."
        if seen_uuid.has(boots_uuid):
            return "角色靴子 UUID 同时存在于背包或其他穿戴位中."
        seen_uuid[boots_uuid] = true
    var accessory_type_set: Dictionary = {}
    for accessory in [equipment.get_accessory1(), equipment.get_accessory2()]:
        if accessory == null:
            continue
        var accessory_uuid := int(accessory.get_uuid())
        var accessory_error := _validate_equipment_record(accessory, accessory_uuid)
        var accessory_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(accessory.get_asset_id()))
        if not accessory_error.is_empty():
            return accessory_error
        if accessory_entry == null or not accessory_entry.is_accessory():
            return "角色首饰位引用了非首饰装备."
        if seen_uuid.has(accessory_uuid):
            return "角色首饰 UUID 同时存在于背包或其他穿戴位中."
        if accessory_type_set.has(accessory_entry.accessory_type):
            return "角色两个首饰位不能装备同类首饰."
        seen_uuid[accessory_uuid] = true
        accessory_type_set[accessory_entry.accessory_type] = true
    return ""

func _validate_equipment_record(equipment_record, expected_uuid: int) -> String:
    if equipment_record == null or expected_uuid <= 0 or int(equipment_record.get_uuid()) != expected_uuid:
        return "装备实例 UUID 无效."
    var asset_id := int(equipment_record.get_asset_id())
    var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(asset_id)
    if item_entry == null:
        return "装备实例引用了不存在的装备配置: ID=%d." % asset_id
    if not item_entry.is_equipment():
        return "装备实例引用了非装备道具配置: ID=%d." % asset_id
    var record_base_map: Dictionary = equipment_record.get_record_base_map()
    var record_modifier_map: Dictionary = equipment_record.get_record_modifier_map()
    if not equipment_record.get_record_map().is_empty():
        return "装备实例的固化属性结构无效."
    for raw_key in record_base_map:
        var record_base_key := int(raw_key)
        var record_base_value := int(record_base_map[raw_key])
        if record_base_value == 0:
            return "装备实例不能显式保存0值: key=%d." % record_base_key
        if record_base_key not in EQUIPMENT_ATTRIBUTE_KEYS:
            return "装备实例包含未知基础属性: key=%d." % record_base_key
        # 基础属性范围仅由服务端配置决定, 客户端只校验协议安全边界.
        if record_base_value < -2147483648 or record_base_value > 2147483647:
            return "装备实例基础属性超出int32范围: key=%d value=%d." % [record_base_key, record_base_value]
    for raw_key in record_modifier_map:
        var modifier_key := int(raw_key)
        var modifier_value := int(record_modifier_map[raw_key])
        if modifier_key not in EQUIPMENT_ATTRIBUTE_KEYS:
            return "装备实例包含未知附加修正: key=%d." % modifier_key
        if modifier_value == 0:
            return "装备实例不能显式保存0修正: key=%d." % modifier_key
        if modifier_value < -2147483648 or modifier_value > 2147483647:
            return "装备实例附加修正超出int32范围: key=%d value=%d." % [modifier_key, modifier_value]
    var skill_id := int(equipment_record.get_additional_skill_id())
    if skill_id > 0:
        if skill_id == item_entry.granted_skill_id:
            return "装备实例附加技能无效或已由配置提供: skill=%d." % skill_id
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
        if skill_entry == null or not skill_entry.usable_by_character:
            return "装备实例附加技能不存在或不能由角色使用: skill=%d." % skill_id
    if equipment_record.has_element_attribute():
        var element_attribute = equipment_record.get_element_attribute()
        var element := int(element_attribute.get_element())
        var element_value := int(element_attribute.get_value())
        if element < GPB.AssetElemental.AssetElemental_Earth or element >= GPB.AssetElemental.AssetElemental_Max:
            return "装备实例元素类型无效: element=%d." % element
        if element_value < 1 or element_value > GPB.Constants.Constants_Elemental_Total_Point:
            return "装备实例元素数值无效: value=%d." % element_value
    return ""

func _find_character_record_in(source_account_record, character_uuid: int):
    if source_account_record == null or character_uuid <= 0:
        return null
    for candidate in source_account_record.get_character_record_list():
        if candidate != null and candidate.get_base() != null and int(candidate.get_base().get_uuid()) == character_uuid:
            return candidate
    return null

func apply_character_base_changed(base_record) -> String:
    if base_record == null:
        return "角色基础变化为空."
    var character_record = _find_character_record(int(base_record.get_uuid()))
    if character_record == null:
        return "本地账号档案找不到变化角色."
    var base_bytes: PackedByteArray = base_record.to_bytes()
    var verified_base = GPB.CharacterBaseRecord.new()
    if verified_base.from_bytes(base_bytes) != GPB.PB_ERR.NO_ERRORS:
        return "角色基础变化无法序列化."
    character_record.clear_base()
    var next_base = character_record.new_base()
    if next_base.from_bytes(base_bytes) != GPB.PB_ERR.NO_ERRORS:
        return "角色基础变化无法应用."
    login_session["accountRecord"] = account_record
    character_changed.emit(int(base_record.get_uuid()))
    return ""


# 角色上线回复中的 luck_state 已由服务端刷新并持久化, 必须先写回档案再创建角色场景.
func apply_character_online_luck_state(character_uuid: int, luck_state) -> String:
    if account_record == null:
        return "本地账号档案为空, 无法更新角色上线运气."
    if character_uuid <= 0 or luck_state == null:
        return "角色上线运气变化参数非法."
    var base_luck := int(luck_state.get_base_luck())
    var refresh_timestamp_ms := int(luck_state.get_last_refresh_timestamp_ms())
    if base_luck < 1 or base_luck > 5 or refresh_timestamp_ms <= 0:
        return "角色上线运气变化数值非法."
    var luck_state_bytes: PackedByteArray = luck_state.to_bytes()
    var verified_luck_state = GPB.CharacterLuckState.new()
    if verified_luck_state.from_bytes(luck_state_bytes) != GPB.PB_ERR.NO_ERRORS:
        return "角色上线运气变化无法序列化."
    var character_record = _find_character_record(character_uuid)
    if character_record == null or character_record.get_base() == null:
        return "本地账号档案找不到上线运气变化角色."
    var base_record = character_record.get_base()
    var current_luck_state = base_record.get_luck_state()
    if (
        current_luck_state != null
        and int(current_luck_state.get_base_luck()) == base_luck
        and int(current_luck_state.get_last_refresh_timestamp_ms()) == refresh_timestamp_ms
    ):
        return ""
    base_record.clear_luck_state()
    var next_luck_state = base_record.new_luck_state()
    if next_luck_state.from_bytes(luck_state_bytes) != GPB.PB_ERR.NO_ERRORS:
        return "角色上线运气变化无法应用."
    login_session["accountRecord"] = account_record
    character_changed.emit(character_uuid)
    return ""

func apply_character_pet_changed(character_uuid: int, changed_pet_record_list: Array) -> String:
    var character_record = _find_character_record(character_uuid)
    if character_record == null or changed_pet_record_list.is_empty():
        return "角色或宠物变化为空."
    var pet_slot_by_uuid: Dictionary = {}
    var pet_record_list: Array = character_record.get_pet_record_list()
    for slot in range(pet_record_list.size()):
        var pet_record = pet_record_list[slot]
        if pet_record == null or int(pet_record.get_uuid()) <= 0 or pet_slot_by_uuid.has(int(pet_record.get_uuid())):
            return "本地随身宠物档案包含非法或重复记录."
        pet_slot_by_uuid[int(pet_record.get_uuid())] = slot
    var verified_pet_record_list: Array = []
    var changed_uuid_list: Array = []
    var added_pet_count := 0
    for changed_pet_record in changed_pet_record_list:
        if changed_pet_record == null:
            return "服务端宠物变化记录为空."
        var verified_pet_record = GPB.PetRecord.new()
        if verified_pet_record.from_bytes(changed_pet_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
            return "服务端宠物变化记录无法序列化."
        var pet_uuid := int(verified_pet_record.get_uuid())
        if pet_uuid <= 0 or changed_uuid_list.has(pet_uuid):
            return "服务端宠物变化记录包含非法或重复 UUID."
        if not _is_valid_pet_skill_id_list(verified_pet_record.get_skill_id_list()):
            return "服务端宠物变化记录包含非法技能槽."
        if not _is_valid_pet_growth_attribute(verified_pet_record):
            return "服务端宠物变化记录包含非法成长属性引用."
        if not pet_slot_by_uuid.has(pet_uuid):
            if not _is_valid_new_carried_pet_record(verified_pet_record):
                return "服务端新增随身宠物记录不完整."
            if _account_contains_pet_uuid(pet_uuid):
                return "服务端新增随身宠物 UUID 非法或已存在."
            added_pet_count += 1
        verified_pet_record_list.append(verified_pet_record)
        changed_uuid_list.append(pet_uuid)
    if pet_record_list.size() + added_pet_count > int(GPB.PetRecordLimit.PetRecordLimit_MaxCarryCount):
        return "服务端新增随身宠物超过本地容量上限."
    for verified_pet_record in verified_pet_record_list:
        var pet_uuid := int(verified_pet_record.get_uuid())
        if pet_slot_by_uuid.has(pet_uuid):
            pet_record_list[pet_slot_by_uuid[pet_uuid]] = verified_pet_record
            continue
        pet_slot_by_uuid[pet_uuid] = pet_record_list.size()
        pet_record_list.append(verified_pet_record)
    login_session["accountRecord"] = account_record
    pet_changed.emit(character_uuid, changed_uuid_list)
    return ""

# 未知 UUID 表示服务端新增宠物. 只有完整且能关联本地配置的权威记录才允许追加,
# 避免畸形增量污染 AccountRecord 后再由其他界面或战斗流程消费.
func _is_valid_new_carried_pet_record(pet_record) -> bool:
    if pet_record == null:
        return false
    var pet_id := int(pet_record.get_asset_id())
    var pet_grade := int(pet_record.get_grade())
    var carry_status := int(pet_record.get_carry_status())
    var raw_vitality := int(pet_record.get_raw_vitality())
    var raw_strength := int(pet_record.get_raw_strength())
    var raw_toughness := int(pet_record.get_raw_toughness())
    var raw_dexterity := int(pet_record.get_raw_dexterity())
    # SavedBase和Raw四维使用int32, 0或负数本身不是残缺档案; 只拒绝无法生成有效生命和攻击的组合.
    var panel_hp := GPetCalculator.calculate_pet_hp(raw_vitality, raw_strength, raw_toughness, raw_dexterity)
    var panel_attack := GPetCalculator.calculate_pet_attack(raw_vitality, raw_strength, raw_toughness, raw_dexterity)
    return (
        int(pet_record.get_uuid()) > 0
        and pet_id >= GPB.AssetID.AssetIDRange_Pet_Start
        and pet_id <= GPB.AssetID.AssetIDRange_Pet_End
        and GCfgMgr.pet_config.has_id(pet_id)
        and pet_grade > GPB.PetGrade.PetGrade_Unspecified
        and pet_grade < GPB.PetGrade.PetGrade_Max
        and carry_status > GPB.PetCarryStatus.PetCarryStatus_Unspecified
        and carry_status < GPB.PetCarryStatus.PetCarryStatus_Max
        and int(pet_record.get_create_timestamp_ms()) > 0
        and int(pet_record.get_loyalty()) >= 0
        and int(pet_record.get_loyalty()) <= 100
        and int(pet_record.get_growth_baseline_level()) > 0
        and int(pet_record.get_growth_baseline_hp()) > 0
        and int(pet_record.get_growth_baseline_attack()) > 0
        and _is_valid_pet_growth_attribute(pet_record)
        and _is_valid_pet_skill_id_list(pet_record.get_skill_id_list())
        and panel_hp > 0
        and panel_attack > 0
    )

func _is_valid_pet_skill_id_list(skill_id_list: Array) -> bool:
    if skill_id_list.size() != int(GPB.PetSkillLimit.PetSkillLimit_MaxSlotCount):
        return false
    for raw_skill_id in skill_id_list:
        var skill_id := int(raw_skill_id)
        if skill_id != 0:
            var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
            if not Share.is_skill_id(skill_id) or skill_entry == null or not skill_entry.usable_by_pet:
                return false
    return true

# 宠物档案必须冻结创建或捕获时选定的成长属性. 禁止回退到pet.yaml默认值,
# 否则修改默认引用会悄然改变既有宠物的元素和固有战斗特性.
func _is_valid_pet_growth_attribute(pet_record) -> bool:
    if pet_record == null:
        return false
    var growth_attribute_id := int(pet_record.get_growth_attribute_id())
    return growth_attribute_id > 0 and GCfgMgr.growth_attribute.has_id(growth_attribute_id)

func _account_contains_pet_uuid(pet_uuid: int) -> bool:
    for candidate_character in account_record.get_character_record_list():
        if candidate_character == null:
            continue
        for candidate_pet in candidate_character.get_pet_record_list():
            if candidate_pet != null and int(candidate_pet.get_uuid()) == pet_uuid:
                return true
    return account_record.get_pet_warehouse_record_map().has(pet_uuid)

func apply_pet_nick_set(character_uuid: int, pet_uuid: int, nick: String) -> String:
    var character_record = _find_character_record(character_uuid)
    if character_record == null or pet_uuid <= 0:
        return "宠物昵称修改响应的角色或宠物 UUID 无效."
    if nick != nick.strip_edges() or nick.length() > int(GPB.Constants.Constants_Character_Name_Max_Length):
        return "宠物昵称修改响应包含非法昵称."
    var target_pet_record = null
    var seen_pet_uuid: Dictionary = {}
    for pet_record in character_record.get_pet_record_list():
        var current_pet_uuid := 0 if pet_record == null else int(pet_record.get_uuid())
        if current_pet_uuid <= 0 or seen_pet_uuid.has(current_pet_uuid):
            return "本地随身宠物档案包含非法或重复记录."
        seen_pet_uuid[current_pet_uuid] = true
        if current_pet_uuid == pet_uuid:
            target_pet_record = pet_record
    if target_pet_record == null:
        return "本地账号档案找不到改名宠物."
    target_pet_record.set_nick(nick)
    login_session["accountRecord"] = account_record
    pet_changed.emit(character_uuid, [pet_uuid])
    return ""

# 技能学习响应携带目标槽位增量和全部消耗资源终值. 全部校验与写入先在账号副本完成,
# 再一次性替换本地权威快照, 防止宠物技能已变但支付资源仍是旧值或相反.
func apply_pet_skill_set(response) -> String:
    if response == null or account_record == null:
        return "宠物技能响应或本地账号档案为空."
    var character_uuid := int(response.get_character_uuid())
    var pet_uuid := int(response.get_pet_uuid())
    var slot_index := int(response.get_slot_index())
    var skill_id := int(response.get_skill_id())
    if character_uuid <= 0 or pet_uuid <= 0:
        return "宠物技能响应的角色或宠物 UUID 无效."
    if slot_index < 0 or slot_index >= int(GPB.PetSkillLimit.PetSkillLimit_MaxSlotCount):
        return "宠物技能响应的槽位下标无效."
    var expected_costs: Dictionary = {}
    if skill_id != 0:
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
        var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(skill_id)
        if skill_entry == null or not skill_entry.usable_by_pet or store_entry == null or store_entry.type != ConfigStore.STORE_TYPE_PET_SKILL or not store_entry.is_purchasable():
            return "宠物技能响应引用了不可学习技能."
        expected_costs = store_entry.total_costs(1)

    var current_character = _find_character_record(character_uuid)
    if current_character == null:
        return "本地账号档案找不到宠物所属角色."
    var current_pet_record = null
    var current_pet_index := -1
    var seen_pet_uuid: Dictionary = {}
    for index in range(current_character.get_pet_record_list().size()):
        var candidate = current_character.get_pet_record_list()[index]
        var candidate_uuid := 0 if candidate == null else int(candidate.get_uuid())
        if candidate_uuid <= 0 or seen_pet_uuid.has(candidate_uuid):
            return "本地随身宠物档案包含非法或重复记录."
        seen_pet_uuid[candidate_uuid] = true
        if candidate_uuid == pet_uuid:
            current_pet_record = candidate
            current_pet_index = index
    if current_pet_record == null:
        return "本地账号档案找不到对应宠物实例."
    if not _is_valid_pet_skill_id_list(current_pet_record.get_skill_id_list()):
        return "本地宠物实例的技能槽无效."
    var final_cost_counts: Dictionary = {}
    var cost_error := _validate_item_cost_results(expected_costs, response.get_cost_result_list(), current_character, final_cost_counts)
    if not cost_error.is_empty():
        return "宠物技能响应的支付资源变化无效: %s" % cost_error

    var next_account_record = GPB.AccountRecord.new()
    if next_account_record.from_bytes(account_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "本地账号档案无法复制宠物技能结果."
    var next_character = _find_character_record_in(next_account_record, character_uuid)
    if next_character == null or current_pet_index >= next_character.get_pet_record_list().size():
        return "账号副本找不到宠物技能目标."
    var next_pet_record = next_character.get_pet_record_list()[current_pet_index]
    if next_pet_record == null or int(next_pet_record.get_uuid()) != pet_uuid or not _is_valid_pet_skill_id_list(next_pet_record.get_skill_id_list()):
        return "账号副本中的宠物技能目标无效."
    next_pet_record.get_skill_id_list()[slot_index] = skill_id
    for item_id in final_cost_counts:
        var item_error := set_character_item_count(next_character, int(item_id), int(final_cost_counts[item_id]))
        if not item_error.is_empty():
            return "宠物技能响应的支付资源无法写入账号副本: %s" % item_error

    update_account_record(next_account_record)
    pet_changed.emit(character_uuid, [pet_uuid])
    if not final_cost_counts.is_empty():
        item_changed.emit(character_uuid, final_cost_counts.keys())
    return ""

func _validate_item_cost_results(expected_costs: Dictionary, cost_result_list: Array, character_record, final_counts: Dictionary) -> String:
    if cost_result_list.size() != expected_costs.size():
        return "消耗资源项数量不一致."
    for result in cost_result_list:
        if result == null:
            return "消耗资源项为空."
        var item_id := int(result.get_item_id())
        var consumed_count := int(result.get_consumed_count())
        var remaining_count := int(result.get_remaining_count())
        if not expected_costs.has(item_id) or final_counts.has(item_id) or consumed_count != int(expected_costs[item_id]):
            return "消耗资源项与商店配置不一致."
        var current_count := get_character_item_count(character_record, item_id)
        if consumed_count <= 0 or consumed_count > current_count or remaining_count != current_count - consumed_count:
            return "消耗资源余额不一致."
        final_counts[item_id] = remaining_count
    return ""

func get_character_item_count(character_record, item_id: int) -> int:
    item_id = int(item_id)
    if character_record == null or item_id < GPB.AssetID.AssetIDRange_Item_Start or item_id >= GPB.AssetID.AssetIDRange_Item_Equipment_Start:
        return 0
    if _is_character_asset_item_id(item_id):
        return int(character_record.get_asset_count_map().get(item_id, 0))
    var item_bag = character_record.get_item_bag()
    return 0 if item_bag == null else int(item_bag.get_item_count_map().get(item_id, 0))

func set_character_item_count(character_record, item_id: int, final_count: int) -> String:
    item_id = int(item_id)
    final_count = int(final_count)
    if character_record == null or item_id < GPB.AssetID.AssetIDRange_Item_Start or item_id >= GPB.AssetID.AssetIDRange_Item_Equipment_Start:
        return "角色或道具 ID 无效."
    if final_count < 0:
        return "道具最终数量无效."
    if GCfgMgr.item_config.get_by_id(item_id) == null:
        return "道具配置不存在."
    if _is_character_asset_item_id(item_id):
        var next_asset_count_map: Dictionary = character_record.get_asset_count_map().duplicate()
        if final_count == 0:
            next_asset_count_map.erase(item_id)
        else:
            next_asset_count_map[item_id] = final_count
        _replace_character_asset_count_map(character_record, next_asset_count_map)
        return ""
    var item_bag = character_record.get_item_bag()
    if item_bag == null:
        return "角色背包为空."
    var next_item_count_map: Dictionary = item_bag.get_item_count_map().duplicate()
    if final_count == 0:
        next_item_count_map.erase(item_id)
    else:
        next_item_count_map[item_id] = final_count
    _replace_item_container_count_map(item_bag, next_item_count_map)
    return ""

func apply_character_item_changed(character_uuid: int, changed_item_count_map: Dictionary) -> String:
    var character_record = _find_character_record(character_uuid)
    if character_record == null or changed_item_count_map.is_empty():
        return "角色或道具变化为空."
    var item_bag = character_record.get_item_bag()
    var next_item_count_map: Dictionary = {} if item_bag == null else item_bag.get_item_count_map().duplicate()
    var next_asset_count_map: Dictionary = character_record.get_asset_count_map().duplicate()
    var item_bag_changed := false
    var asset_changed := false
    var changed_item_id_list: Array = []
    for raw_item_id in changed_item_count_map:
        var item_id := int(raw_item_id)
        if item_id < GPB.AssetID.AssetIDRange_Item_Start or item_id >= GPB.AssetID.AssetIDRange_Item_Equipment_Start:
            return "服务端道具变化包含非法 ID."
        var count := int(changed_item_count_map[raw_item_id])
        if count < 0:
            return "服务端道具变化包含非法数量."
        if GCfgMgr.item_config.get_by_id(item_id) == null:
            return "服务端道具变化引用了不存在的配置."
        changed_item_id_list.append(item_id)
        if _is_character_asset_item_id(item_id):
            asset_changed = true
            if count == 0:
                next_asset_count_map.erase(item_id)
            else:
                next_asset_count_map[item_id] = count
        else:
            if item_bag == null:
                return "角色背包为空."
            item_bag_changed = true
            if count == 0:
                next_item_count_map.erase(item_id)
            else:
                next_item_count_map[item_id] = count
    if item_bag_changed:
        _replace_item_container_count_map(item_bag, next_item_count_map)
    if asset_changed:
        _replace_character_asset_count_map(character_record, next_asset_count_map)
    login_session["accountRecord"] = account_record
    item_changed.emit(character_uuid, changed_item_id_list)
    return ""

# 服务端下发完整背包容器快照(CharacterNotify.container_changed).
# 用于装备实例增删、任务结算等结构性背包变化: 完整校验后原位替换目标角色的背包,
# 保留 CharacterRecord 对象身份, 让已经打开的角色页和加工页继续读取同一权威记录.
func apply_character_container_changed(character_uuid: int, item_bag, used_uuid: int) -> String:
    if account_record == null or character_uuid <= 0 or item_bag == null:
        return "角色背包通知或本地账号档案为空."
    var current_character = _find_character_record(character_uuid)
    if current_character == null:
        return "本地账号档案找不到背包变化角色."
    if used_uuid != 0 and used_uuid < int(account_record.get_used_uuid()):
        return "角色背包通知的账号UUID游标发生回退."
    for raw_item_id in item_bag.get_item_count_map():
        var item_id := int(raw_item_id)
        if not Share.is_item_id(item_id) or _is_character_asset_item_id(item_id) or int(item_bag.get_item_count_map()[raw_item_id]) <= 0 or GCfgMgr.item_config.get_by_id(item_id) == null:
            return "角色背包通知包含非法背包道具."
    var equipment_state_error := _validate_character_equipment_state(item_bag, current_character.get_equipment())
    if not equipment_state_error.is_empty():
        return "角色背包通知的装备状态无效: %s" % equipment_state_error
    for raw_equipment_uuid in item_bag.get_equipment_record_map():
        var equipment_uuid := int(raw_equipment_uuid)
        if used_uuid != 0 and equipment_uuid > used_uuid:
            return "角色背包通知包含超出账号游标的装备UUID."
        if equipment_uuid <= 0:
            return "角色背包通知包含非法装备UUID."

    var changed_item_ids: Array = []
    for source in [current_character.get_item_bag().get_item_count_map(), item_bag.get_item_count_map()]:
        for raw_item_id in source:
            var item_id := int(raw_item_id)
            if not changed_item_ids.has(item_id):
                changed_item_ids.append(item_id)
    var changed_equipment_uuids: Array = []
    for source in [current_character.get_item_bag().get_equipment_record_map(), item_bag.get_equipment_record_map()]:
        for raw_equipment_uuid in source:
            var equipment_uuid := int(raw_equipment_uuid)
            if not changed_equipment_uuids.has(equipment_uuid):
                changed_equipment_uuids.append(equipment_uuid)

    var verified_item_bag = GPB.ItemContainerRecord.new()
    if verified_item_bag.from_bytes(item_bag.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "背包通知无法复制为本地权威快照."

    # 不能替换整个 AccountRecord. 场景和设置面板会长期持有其中的 CharacterRecord;
    # 替换根对象会让这些引用静默停留在旧背包, 即使变化信号已经正常发出也无法重绘新数据.
    var previous_item_bag_bytes: PackedByteArray = current_character.get_item_bag().to_bytes()
    current_character.clear_item_bag()
    if current_character.new_item_bag().from_bytes(verified_item_bag.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        current_character.clear_item_bag()
        var rollback_error: int = current_character.new_item_bag().from_bytes(previous_item_bag_bytes)
        assert(rollback_error == GPB.PB_ERR.NO_ERRORS, "角色背包通知提交失败后无法恢复本地旧快照.")
        return "背包通知无法写入本地角色档案."
    if used_uuid != 0:
        account_record.set_used_uuid(used_uuid)
    login_session["accountRecord"] = account_record
    changed_item_ids.sort()
    changed_equipment_uuids.sort()
    character_changed.emit(character_uuid)
    if not changed_item_ids.is_empty():
        item_changed.emit(character_uuid, changed_item_ids)
    if not changed_equipment_uuids.is_empty():
        equipment_changed.emit(character_uuid, changed_equipment_uuids)
    return ""

# 服务端下发被移出随身列表的宠物 UUID(CharacterNotify.pet_changed.removed_pet_uuid_list).
# 校验 UUID 属于本地随身列表后从档案移除并发出宠物变化信号.
func apply_character_pet_removed(character_uuid: int, removed_pet_uuid_list: Array) -> String:
    if account_record == null or character_uuid <= 0 or removed_pet_uuid_list.is_empty():
        return "角色宠物移除通知为空."
    var current_character = _find_character_record(character_uuid)
    if current_character == null:
        return "本地账号档案找不到宠物移除角色."
    var removed_uuid_set: Dictionary = {}
    for raw_removed_uuid in removed_pet_uuid_list:
        var removed_uuid := int(raw_removed_uuid)
        if removed_uuid <= 0 or removed_uuid_set.has(removed_uuid):
            return "角色宠物移除通知包含非法或重复UUID."
        removed_uuid_set[removed_uuid] = true
    var kept_pet_list: Array = []
    var removed_any := false
    for pet_record in current_character.get_pet_record_list():
        if pet_record != null and removed_uuid_set.has(int(pet_record.get_uuid())):
            removed_any = true
            continue
        kept_pet_list.append(pet_record)
    if not removed_any:
        return "角色宠物移除通知的 UUID 不在本地随身列表中."
    var next_account_record = GPB.AccountRecord.new()
    if next_account_record.from_bytes(account_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "本地账号档案无法复制宠物移除结果."
    var next_character = _find_character_record_in(next_account_record, character_uuid)
    if next_character == null:
        return "账号副本找不到宠物移除角色."
    next_character.get_pet_record_list().clear()
    for pet_record in kept_pet_list:
        if pet_record == null:
            continue
        if next_character.add_pet_record_list().from_bytes(pet_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
            return "宠物移除结果无法写入账号副本."
    update_account_record(next_account_record)
    var removed_uuid_list: Array = removed_uuid_set.keys()
    removed_uuid_list.sort()
    pet_changed.emit(character_uuid, removed_uuid_list)
    return ""

func apply_character_task_changed(character_uuid: int, changed_task_record_map: Dictionary) -> String:
    if account_record == null or character_uuid <= 0 or changed_task_record_map.is_empty():
        return "角色或任务变化为空."
    var current_character = _find_character_record(character_uuid)
    if current_character == null:
        return "本地账号档案找不到任务所属角色."

    var verified_task_record_by_id: Dictionary[int, Object] = {}
    var changed_task_id_list: Array[int] = []
    for raw_task_id in changed_task_record_map.keys():
        var task_id := int(raw_task_id)
        var task_record = changed_task_record_map[raw_task_id]
        var task_error := _validate_character_task_record(task_id, task_record)
        if not task_error.is_empty():
            return task_error
        var verified_task_record = GPB.CharacterTaskRecord.new()
        if verified_task_record.from_bytes(task_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
            return "服务端任务变化记录无法序列化: task:%d." % task_id
        verified_task_record_by_id[task_id] = verified_task_record
        changed_task_id_list.append(task_id)

    var next_account_record = GPB.AccountRecord.new()
    if next_account_record.from_bytes(account_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "本地账号档案无法复制任务变化结果."
    var next_character = _find_character_record_in(next_account_record, character_uuid)
    if next_character == null:
        return "账号副本找不到任务所属角色."
    for task_id in changed_task_id_list:
        var destination = next_character.add_task_record_map(task_id)
        if destination.from_bytes(verified_task_record_by_id[task_id].to_bytes()) != GPB.PB_ERR.NO_ERRORS:
            return "任务变化记录无法写入账号副本: task:%d." % task_id

    var merged_error := _validate_character_task_record_map(next_character)
    if not merged_error.is_empty():
        return merged_error
    changed_task_id_list.sort()
    update_account_record(next_account_record)
    task_changed.emit(character_uuid, changed_task_id_list)
    return ""

# 商店购买响应携带全部支付资源的最终数量、可堆叠商品最终数量、账号 UUID 游标和完整装备实例列表.
# 响应以道具 ID 定位商品, 期望消耗和交付数量按本地 store 配置校验.
# 这里先在账号副本上完成全部校验和写入, 再一次性替换本地权威快照, 避免部分应用.
func apply_shop_purchase(response) -> String:
    if response == null or account_record == null:
        return "商店购买响应或本地账号档案为空."
    var character_uuid := int(response.get_character_uuid())
    var item_id := int(response.get_item_id())
    var item_count := int(response.get_item_count())
    var quantity := int(response.get_quantity())
    var used_uuid := int(response.get_used_uuid())
    var equipment_record_list: Array = response.get_equipment_record_list()
    if character_uuid <= 0 or quantity <= 0 or quantity > int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
        return "商店购买响应的角色或数量无效."
    var store_entry = GCfgMgr.store_config.get_entry(item_id)
    if store_entry == null or store_entry.type == ConfigStore.STORE_TYPE_PET_SKILL:
        return "商店购买响应引用了不存在的商店商品."
    if (
        item_count != store_entry.item_count
        or not store_entry.is_purchasable()
    ):
        return "商店购买响应与本地商店配置不一致."
    var item_entry = GCfgMgr.item_config.get_by_id(item_id)
    if item_entry == null:
        return "商店购买响应引用了不存在的商品道具."
    var total_delivered := item_count * quantity
    var total_equipment := total_delivered if item_entry.is_equipment() else 0
    if equipment_record_list.size() != total_equipment:
        return "商店购买响应的装备数量无效."

    var current_character = _find_character_record(character_uuid)
    if current_character == null or current_character.get_item_bag() == null:
        return "本地账号档案找不到购买角色或角色背包."
    var final_cost_counts: Dictionary = {}
    var cost_error := _validate_item_cost_results(store_entry.total_costs(quantity), response.get_cost_result_list(), current_character, final_cost_counts)
    if not cost_error.is_empty():
        return "商店购买响应的支付资源变化无效: %s" % cost_error
    var current_item_bag = current_character.get_item_bag()
    var current_bag_count: int = current_item_bag.get_item_count_map().size() + current_item_bag.get_equipment_record_map().size()
    var current_item_count := get_character_item_count(current_character, item_id)
    var item_remaining_count := int(response.get_item_remaining_count())
    var required_item_slots := int(not item_entry.is_equipment() and current_item_count == 0)
    if current_bag_count + total_equipment + required_item_slots > int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
        return "商店购买响应会使角色背包超过容量上限."
    if item_entry.is_equipment():
        if item_remaining_count != 0:
            return "装备购买响应不能包含可堆叠商品数量."
    elif item_remaining_count <= 0 or item_remaining_count != current_item_count + total_delivered:
        return "商店购买响应的可堆叠商品最终数量无效."
    var equipment_bytes_list: Array[PackedByteArray] = []
    var equipment_uuid_list: Array = []
    for equipment_record in equipment_record_list:
        var equipment_uuid := int(equipment_record.get_uuid()) if equipment_record != null else 0
        if (
            equipment_record == null
            or int(equipment_record.get_asset_id()) != item_id
        ):
            return "商店购买响应包含无效装备实例."
        var verified_equipment = GPB.EquipmentRecord.new()
        var equipment_bytes: PackedByteArray = equipment_record.to_bytes()
        if verified_equipment.from_bytes(equipment_bytes) != GPB.PB_ERR.NO_ERRORS:
            return "商店购买响应的装备实例无法序列化."
        equipment_bytes_list.append(equipment_bytes)
        equipment_uuid_list.append(equipment_uuid)

    var next_account_record = GPB.AccountRecord.new()
    if next_account_record.from_bytes(account_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "本地账号档案无法复制购买结果."
    var next_character = null
    for candidate in next_account_record.get_character_record_list():
        if candidate != null and candidate.get_base() != null and int(candidate.get_base().get_uuid()) == character_uuid:
            next_character = candidate
            break
    if next_character == null or next_character.get_item_bag() == null:
        return "账号副本找不到购买角色或角色背包."
    var next_item_bag = next_character.get_item_bag()
    for index in range(equipment_uuid_list.size()):
        var equipment_uuid := int(equipment_uuid_list[index])
        var next_equipment = next_item_bag.add_equipment_record_map(equipment_uuid)
        if next_equipment.from_bytes(equipment_bytes_list[index]) != GPB.PB_ERR.NO_ERRORS:
            return "商店购买装备无法写入账号副本."
    if not item_entry.is_equipment():
        var delivered_item_error := set_character_item_count(next_character, item_id, item_remaining_count)
        if not delivered_item_error.is_empty():
            return "商店购买商品无法写入账号副本: %s" % delivered_item_error
    for cost_item_id in final_cost_counts:
        var item_error := set_character_item_count(next_character, int(cost_item_id), int(final_cost_counts[cost_item_id]))
        if not item_error.is_empty():
            return "商店购买响应的支付资源无法写入账号副本: %s" % item_error
    next_account_record.set_used_uuid(used_uuid)
    update_account_record(next_account_record)
    character_changed.emit(character_uuid)
    var changed_item_ids: Array = final_cost_counts.keys()
    if not item_entry.is_equipment() and not changed_item_ids.has(item_id):
        changed_item_ids.append(item_id)
    changed_item_ids.sort()
    if not changed_item_ids.is_empty():
        item_changed.emit(character_uuid, changed_item_ids)
    if not equipment_uuid_list.is_empty():
        equipment_changed.emit(character_uuid, equipment_uuid_list)
    return ""

func apply_item_warehouse_deposit(character_uuid: int, item_id: int, count: int, equipment_uuid: int) -> String:
    return _apply_item_warehouse_transfer(character_uuid, item_id, count, equipment_uuid, true)

func apply_item_warehouse_withdraw(character_uuid: int, item_id: int, count: int, equipment_uuid: int) -> String:
    return _apply_item_warehouse_transfer(character_uuid, item_id, count, equipment_uuid, false)

func _apply_item_warehouse_transfer(character_uuid: int, item_id: int, count: int, equipment_uuid: int, deposited: bool) -> String:
    var character_record = _find_character_record(character_uuid)
    if character_record == null or character_record.get_item_bag() == null or account_record.get_item_warehouse() == null:
        return "物品仓库响应对应的角色背包或账号仓库不存在."
    var bag = character_record.get_item_bag()
    var warehouse = account_record.get_item_warehouse()
    var source = bag if deposited else warehouse
    var target = warehouse if deposited else bag
    if item_id > 0:
        if count <= 0 or equipment_uuid != 0:
            return "物品仓库响应包含非法道具变化."
        if _is_character_asset_item_id(item_id):
            return "角色独立资产不能通过物品仓库转移."
        var source_count := int(source.get_item_count_map().get(item_id, 0))
        var target_count := int(target.get_item_count_map().get(item_id, 0))
        if source_count < count:
            return "物品仓库响应的来源道具数量不足."
        _set_item_container_count(source, item_id, source_count - count)
        _set_item_container_count(target, item_id, target_count + count)
        login_session["accountRecord"] = account_record
        item_changed.emit(character_uuid, [item_id])
        item_warehouse_changed.emit(character_uuid, item_id, 0, deposited)
        return ""
    if equipment_uuid <= 0 or count != 0:
        return "物品仓库响应包含非法装备变化."
    var source_equipment_map: Dictionary = source.get_equipment_record_map()
    if not source_equipment_map.has(equipment_uuid) or target.get_equipment_record_map().has(equipment_uuid):
        return "物品仓库响应的装备来源或目标状态无效."
    var equipment_record = source_equipment_map[equipment_uuid]
    if equipment_record == null:
        return "物品仓库响应的来源装备为空."
    var equipment_bytes: PackedByteArray = equipment_record.to_bytes()
    var source_raw_map: Array = source.get_raw_equipment_record_map()
    var source_raw_index := _item_container_raw_map_index(source_raw_map, equipment_uuid)
    if source_raw_index < 0:
        return "物品仓库响应无法定位来源装备."
    source_raw_map.remove_at(source_raw_index)
    var target_equipment = target.add_equipment_record_map(equipment_uuid)
    if target_equipment.from_bytes(equipment_bytes) != GPB.PB_ERR.NO_ERRORS:
        _remove_item_container_raw_map_entry(target.get_raw_equipment_record_map(), equipment_uuid)
        var restored_equipment = source.add_equipment_record_map(equipment_uuid)
        restored_equipment.from_bytes(equipment_bytes)
        return "物品仓库响应的装备无法写入目标容器."
    login_session["accountRecord"] = account_record
    item_warehouse_changed.emit(character_uuid, 0, equipment_uuid, deposited)
    return ""

func _set_item_container_count(container, item_id: int, count: int) -> void:
    var next_item_count_map: Dictionary = container.get_item_count_map().duplicate()
    if count == 0:
        next_item_count_map.erase(item_id)
    else:
        next_item_count_map[item_id] = count
    _replace_item_container_count_map(container, next_item_count_map)

# Godobuf 的 map clear 方法会引用只读默认数组, 所以统一清空消息实例持有的可变 entry 数组后重建稀疏映射.
func _replace_item_container_count_map(container, item_count_map: Dictionary) -> void:
    var raw_item_count_map: Array = container.get_raw_item_count_map()
    raw_item_count_map.clear()
    for item_id in item_count_map:
        container.add_item_count_map(item_id, item_count_map[item_id])

func _replace_character_asset_count_map(character_record, asset_count_map: Dictionary) -> void:
    var raw_asset_count_map: Array = character_record.get_raw_asset_count_map()
    raw_asset_count_map.clear()
    for asset_id in asset_count_map:
        character_record.add_asset_count_map(asset_id, asset_count_map[asset_id])

func _is_character_asset_item_id(item_id: int) -> bool:
    return (
        item_id == GPB.AssetID.AssetID_Currency_Stone
        or item_id == GPB.AssetID.AssetID_Currency_Silver
        or item_id == GPB.AssetID.AssetID_Currency_Gold
    )

func _item_container_raw_map_index(raw_map: Array, key: int) -> int:
    for index in range(raw_map.size()):
        if int(raw_map[index].get_key()) == key:
            return index
    return -1

func _remove_item_container_raw_map_entry(raw_map: Array, key: int) -> void:
    var index := _item_container_raw_map_index(raw_map, key)
    if index >= 0:
        raw_map.remove_at(index)

func apply_pet_warehouse_deposit(character_uuid: int, pet_uuid: int) -> String:
    var character_record = _find_character_record(character_uuid)
    if character_record == null or pet_uuid <= 0:
        return "宠物入库响应的角色或宠物 UUID 无效."

    var warehouse: Dictionary = account_record.get_pet_warehouse_record_map()
    if warehouse.has(pet_uuid):
        return "入库宠物已存在于本地宠物仓库."
    if warehouse.size() >= int(GPB.AccountRecordLimit.AccountRecordLimit_MaxPetWarehouseCount):
        return "本地宠物仓库已满."

    var carried_pet_list: Array = character_record.get_pet_record_list()
    var carried_index := -1
    for index in range(carried_pet_list.size()):
        var carried_pet = carried_pet_list[index]
        if carried_pet == null or int(carried_pet.get_uuid()) <= 0:
            return "本地随身宠物档案包含非法记录."
        if int(carried_pet.get_uuid()) == pet_uuid:
            if carried_index >= 0:
                return "本地随身宠物 UUID 重复."
            carried_index = index
    if carried_index < 0:
        return "本地随身宠物列表找不到入库宠物."

    var pet_record = _verified_pet_warehouse_transfer_record(carried_pet_list[carried_index])
    if pet_record == null or int(pet_record.get_uuid()) != pet_uuid:
        return "本地随身宠物列表中的入库宠物记录无效."
    pet_record.set_carry_status(GPB.PetCarryStatus.PetCarryStatus_Rest)
    var pet_bytes: PackedByteArray = pet_record.to_bytes()
    var previous_carried_pet = carried_pet_list[carried_index]
    carried_pet_list.remove_at(carried_index)
    var warehouse_pet = account_record.add_pet_warehouse_record_map(pet_uuid)
    if warehouse_pet.from_bytes(pet_bytes) != GPB.PB_ERR.NO_ERRORS:
        var raw_warehouse: Array = account_record.get_raw_pet_warehouse_record_map()
        for index in range(raw_warehouse.size() - 1, -1, -1):
            if int(raw_warehouse[index].get_key()) == pet_uuid:
                raw_warehouse.remove_at(index)
        carried_pet_list.insert(carried_index, previous_carried_pet)
        return "入库宠物记录无法写入本地仓库."
    login_session["accountRecord"] = account_record
    pet_changed.emit(character_uuid, [pet_uuid])
    pet_warehouse_changed.emit(character_uuid, pet_uuid, true)
    return ""

func apply_pet_warehouse_withdraw(character_uuid: int, pet_uuid: int) -> String:
    var character_record = _find_character_record(character_uuid)
    if character_record == null or pet_uuid <= 0:
        return "宠物取出响应的角色或宠物 UUID 无效."

    var carried_pet_list: Array = character_record.get_pet_record_list()
    if carried_pet_list.size() >= int(GPB.PetRecordLimit.PetRecordLimit_MaxCarryCount):
        return "本地随身宠物数量已达上限."
    for carried_pet in carried_pet_list:
        if carried_pet == null or int(carried_pet.get_uuid()) <= 0:
            return "本地随身宠物档案包含非法记录."
        if int(carried_pet.get_uuid()) == pet_uuid:
            return "取出宠物已存在于本地随身列表."

    var raw_warehouse: Array = account_record.get_raw_pet_warehouse_record_map()
    var warehouse_index := -1
    for index in range(raw_warehouse.size()):
        var warehouse_entry = raw_warehouse[index]
        if warehouse_entry != null and int(warehouse_entry.get_key()) == pet_uuid:
            if warehouse_index >= 0:
                return "本地宠物仓库 UUID 重复."
            warehouse_index = index
    if warehouse_index < 0:
        return "本地宠物仓库找不到取出宠物."

    var warehouse_pet = raw_warehouse[warehouse_index].get_value()
    var pet_record = _verified_pet_warehouse_transfer_record(warehouse_pet)
    if pet_record == null or int(pet_record.get_uuid()) != pet_uuid:
        return "本地宠物仓库中的取出宠物记录无效."
    var pet_bytes: PackedByteArray = pet_record.to_bytes()
    var previous_warehouse_entry = raw_warehouse[warehouse_index]
    raw_warehouse.remove_at(warehouse_index)
    var carried_pet = character_record.add_pet_record_list()
    if carried_pet.from_bytes(pet_bytes) != GPB.PB_ERR.NO_ERRORS:
        carried_pet_list.remove_at(carried_pet_list.size() - 1)
        raw_warehouse.insert(warehouse_index, previous_warehouse_entry)
        return "取出宠物记录无法写入本地随身列表."
    login_session["accountRecord"] = account_record
    pet_changed.emit(character_uuid, [pet_uuid])
    pet_warehouse_changed.emit(character_uuid, pet_uuid, false)
    return ""

func _verified_pet_warehouse_transfer_record(pet_record):
    if pet_record == null or int(pet_record.get_uuid()) <= 0 or not _is_valid_pet_growth_attribute(pet_record):
        return null
    var verified_pet_record = GPB.PetRecord.new()
    if verified_pet_record.from_bytes(pet_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return null
    return verified_pet_record

func _find_character_record(character_uuid: int):
    if account_record == null or character_uuid <= 0:
        return null
    for candidate in account_record.get_character_record_list():
        if candidate != null and candidate.get_base() != null and int(candidate.get_base().get_uuid()) == character_uuid:
            return candidate
    return null

# 服务端成功响应到达后先校验整批增量, 全部合法才一次性修改本地档案并发布统一信号.
# 订阅方可以独立刷新资产窗口、战斗设置或其他模块, 无需彼此直接调用.
func apply_pet_carry_status_changes(character_uuid: int, change_list: Array) -> String:
    if account_record == null:
        return "本地账号档案为空, 无法应用宠物状态变更."
    if character_uuid <= 0:
        return "宠物状态变更的角色 UUID 无效."

    var character_record = null
    for candidate in account_record.get_character_record_list():
        if candidate != null and candidate.get_base() != null and int(candidate.get_base().get_uuid()) == character_uuid:
            character_record = candidate
            break
    if character_record == null:
        return "本地账号档案找不到宠物所属角色."

    var pet_by_uuid: Dictionary = {}
    for pet_record in character_record.get_pet_record_list():
        if pet_record == null or int(pet_record.get_uuid()) <= 0:
            return "本地随身宠物档案包含非法记录."
        var pet_uuid := int(pet_record.get_uuid())
        if pet_by_uuid.has(pet_uuid):
            return "本地随身宠物 UUID 重复."
        pet_by_uuid[pet_uuid] = pet_record

    var status_by_pet_uuid: Dictionary = {}
    for raw_change in change_list:
        if not (raw_change is Dictionary):
            return "服务端宠物状态变更格式无效."
        var change := raw_change as Dictionary
        var pet_uuid := int(change.get("pet_uuid", 0))
        var carry_status := int(change.get("carry_status", GPB.PetCarryStatus.PetCarryStatus_Unspecified))
        if pet_uuid <= 0 or status_by_pet_uuid.has(pet_uuid):
            return "服务端宠物状态变更包含非法或重复 UUID."
        if not pet_by_uuid.has(pet_uuid):
            return "服务端返回了不属于该角色的宠物状态变更."
        if not _is_pet_carry_status_valid(carry_status):
            return "服务端返回了非法宠物状态."
        var pet_record = pet_by_uuid[pet_uuid]
        if carry_status == GPB.PetCarryStatus.PetCarryStatus_Mount and int(pet_record.get_loyalty()) != 100:
            return "服务端返回的骑乘宠物忠诚度不是 100."
        status_by_pet_uuid[pet_uuid] = carry_status

    var battle_count := 0
    var mount_count := 0
    for pet_uuid in pet_by_uuid:
        var pet_record = pet_by_uuid[pet_uuid]
        var carry_status := int(status_by_pet_uuid.get(pet_uuid, pet_record.get_carry_status()))
        if not _is_pet_carry_status_valid(carry_status):
            return "应用服务端变更后的宠物状态无效."
        if carry_status == GPB.PetCarryStatus.PetCarryStatus_Battle:
            battle_count += 1
        elif carry_status == GPB.PetCarryStatus.PetCarryStatus_Mount:
            mount_count += 1
    if battle_count > 1 or mount_count > 1:
        return "应用服务端变更后存在多个战斗或骑乘宠物."

    for pet_uuid in status_by_pet_uuid:
        pet_by_uuid[pet_uuid].set_carry_status(int(status_by_pet_uuid[pet_uuid]))
    if not status_by_pet_uuid.is_empty():
        pet_carry_status_changed.emit(character_uuid, change_list.duplicate(true))
    return ""

func _is_pet_carry_status_valid(carry_status: int) -> bool:
    return carry_status in [
        GPB.PetCarryStatus.PetCarryStatus_Rest,
        GPB.PetCarryStatus.PetCarryStatus_Battle,
        GPB.PetCarryStatus.PetCarryStatus_Wait,
        GPB.PetCarryStatus.PetCarryStatus_Mount,
    ]

func _validate_login_session(session: Dictionary) -> void:
    var required_string_keys := [
        "account",
        "connectTicket",
        "gatewayKey",
        "gatewayAddr",
        "heartbeatSession",
    ]
    for key in required_string_keys:
        assert(session.has(key), "登录 session 缺少字段: %s" % key)
        assert(session[key] is String and not str(session[key]).is_empty(), "登录 session 字段必须是非空字符串: %s" % key)

    for key in ["aid", "ticketExpireTimestampMs", "serverTimestampMs"]:
        assert(session.has(key), "登录 session 缺少字段: %s" % key)
        assert(session[key] is int or session[key] is float, "登录 session 字段必须是数字: %s" % key)
        assert(int(session[key]) > 0, "登录 session 数字字段必须大于 0: %s" % key)

    assert(bool(session.get("gatewayVerified", false)), "登录 session 尚未完成 gateway 验证.")
    assert(session.has("accountRecord") and session["accountRecord"] != null, "登录 session 缺少服务端 AccountRecord.")
    var session_account_record = session["accountRecord"]
    assert(int(session_account_record.get_aid()) == int(session["aid"]), "AccountRecord.aid 与登录 session.aid 不一致.")
    var character_list: Array = session_account_record.get_character_record_list()
    for slot in range(character_list.size()):
        var character_record = character_list[slot]
        assert(character_record != null, "AccountRecord 包含空角色槽位.")
        var base_record = character_record.get_base()
        if base_record == null:
            continue
        assert(int(base_record.get_uuid()) > 0, "AccountRecord 角色 UUID 无效, 请清理旧 cache 后重新创建账号.")
        assert(Share.is_character_id(int(base_record.get_asset_id())), "AccountRecord 角色资源 ID 无效, 请清理旧 cache 后重新创建账号.")
        var task_error := _validate_character_task_record_map(character_record)
        assert(task_error.is_empty(), task_error)

func _validate_character_task_record_map(character_record) -> String:
    if character_record == null:
        return "角色任务档案为空."
    var task_record_map: Dictionary = character_record.get_task_record_map()
    for raw_task_id in task_record_map.keys():
        var task_error := _validate_character_task_record(int(raw_task_id), task_record_map[raw_task_id])
        if not task_error.is_empty():
            return task_error
    return ""

func _validate_character_task_record(task_id: int, task_record) -> String:
    var task_config := GCfgMgr.task_config.get_by_id(task_id)
    if task_id <= 0 or task_config == null:
        return "角色任务档案引用了不存在的任务配置: task:%d." % task_id
    if task_record == null or int(task_record.get_accepted_at_ms()) <= 0:
        return "角色任务档案缺少有效接取时间: task:%d." % task_id
    var step_record_list: Array = task_record.get_step_record_list()
    if step_record_list.size() != task_config.steps.size():
        return "角色任务档案步骤数量与配置不一致: task:%d." % task_id

    var accepted_at_ms := int(task_record.get_accepted_at_ms())
    var previous_completed_at_ms := accepted_at_ms
    var incomplete_step_seen := false
    for step_index in range(step_record_list.size()):
        var step_record = step_record_list[step_index]
        var step_config = task_config.steps[step_index]
        if step_record == null or int(step_record.get_step_id()) != step_index + 1:
            return "角色任务档案步骤ID与配置不一致: task:%d step:%d." % [task_id, step_index + 1]
        var started_at_ms := int(step_record.get_started_at_ms())
        var completed_at_ms := int(step_record.get_completed_at_ms())
        var reward_claimed_at_ms := int(step_record.get_reward_claimed_at_ms())
        if started_at_ms < 0 or completed_at_ms < 0 or reward_claimed_at_ms < 0:
            return "角色任务档案包含负数时间戳: task:%d step:%d." % [task_id, step_index + 1]
        if incomplete_step_seen and (started_at_ms != 0 or completed_at_ms != 0 or reward_claimed_at_ms != 0):
            return "角色任务档案违反步骤串行顺序: task:%d step:%d." % [task_id, step_index + 1]
        if started_at_ms == 0:
            if completed_at_ms != 0 or reward_claimed_at_ms != 0:
                return "角色任务档案未开始步骤包含完成状态: task:%d step:%d." % [task_id, step_index + 1]
            incomplete_step_seen = true
            continue
        if started_at_ms < previous_completed_at_ms:
            return "角色任务档案步骤开始时间早于前置状态: task:%d step:%d." % [task_id, step_index + 1]
        if completed_at_ms == 0:
            if reward_claimed_at_ms != 0:
                return "角色任务档案未完成步骤已领取奖励: task:%d step:%d." % [task_id, step_index + 1]
            incomplete_step_seen = true
            continue
        if completed_at_ms < started_at_ms:
            return "角色任务档案步骤完成时间早于开始时间: task:%d step:%d." % [task_id, step_index + 1]
        if reward_claimed_at_ms != 0 and reward_claimed_at_ms < completed_at_ms:
            return "角色任务档案奖励领取时间早于完成时间: task:%d step:%d." % [task_id, step_index + 1]
        if step_config.reward_id == 0 and reward_claimed_at_ms != completed_at_ms:
            return "无奖励步骤必须在完成时标记为已领取: task:%d step:%d." % [task_id, step_index + 1]
        previous_completed_at_ms = completed_at_ms
    return ""
