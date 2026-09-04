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

const EQUIPMENT_FIXED_MODIFIER_KEYS: Array[int] = [
    GPB.EquipmentRecordBase.EquipmentRecordBase_AttackModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_DefenceModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_QuickModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_MaxHPModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_MaxMPModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_LuckModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_CharmModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_AvoidModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_PoisonResistanceModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_ParalysisResistanceModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_SleepResistanceModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_StoneResistanceModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_DrunkResistanceModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_ConfusionResistanceModifier,
    GPB.EquipmentRecordBase.EquipmentRecordBase_CriticalModifier,
]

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
    if character_id < GPB.AssetIDRange.AssetIDRange_Character_Start or character_id > GPB.AssetIDRange.AssetIDRange_Character_End:
        return "创建角色响应的角色资源 ID 无效."
    if int(base_record.get_create_timestamp_ms()) <= 0:
        return "创建角色响应缺少角色创建时间."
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
    if character_uuid <= 0 or not Constants.CHARACTER_EQUIPMENT_SLOT_FIELDS.has(equipment_type):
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
    var slot_field := str(Constants.CHARACTER_EQUIPMENT_SLOT_FIELDS[equipment_type])
    next_equipment.call("clear_" + slot_field)
    if equipment != null:
        var target_equipment = next_equipment.call("new_" + slot_field)
        if target_equipment.from_bytes(equipment.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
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
    for field in Constants.CHARACTER_EQUIPMENT_SLOT_FIELDS.values():
        var equipped = next_equipment.call("get_" + str(field))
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

func _validate_character_effective_attribute(effective_attribute, equipment_override = null) -> String:
    if effective_attribute == null:
        return "角色有效属性为空."
    var character_uuid := int(effective_attribute.get_character_uuid())
    var character_record = _find_character_record(character_uuid)
    if character_record == null:
        return "角色有效属性引用了不存在的角色."
    var elemental = effective_attribute.get_elemental()
    if elemental == null or int(elemental.get_earth()) > 10 or int(elemental.get_water()) > 10 or int(elemental.get_fire()) > 10 or int(elemental.get_wind()) > 10:
        return "角色有效属性的元素点数无效."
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
        int(effective_attribute.get_poison_resistance_modifier()),
        int(effective_attribute.get_paralysis_resistance_modifier()),
        int(effective_attribute.get_sleep_resistance_modifier()),
        int(effective_attribute.get_stone_resistance_modifier()),
        int(effective_attribute.get_drunk_resistance_modifier()),
        int(effective_attribute.get_confusion_resistance_modifier()),
        int(effective_attribute.get_other_damage_modifier()),
        int(effective_attribute.get_other_defense_modifier()),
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
    for unsupported_record in [
        equipment.get_helmet(), equipment.get_chest(),
        equipment.get_shield(), equipment.get_gloves(), equipment.get_belt(), equipment.get_boots(),
    ]:
        if unsupported_record != null:
            return "角色穿戴状态包含尚未支持的装备位置."
    var seen_accessory_type: Dictionary = {}
    for equipment_type in Constants.CHARACTER_EQUIPMENT_SLOT_FIELDS:
        var equipped = equipment.call("get_" + str(Constants.CHARACTER_EQUIPMENT_SLOT_FIELDS[equipment_type]))
        if equipped == null:
            continue
        var equipment_uuid := int(equipped.get_uuid())
        var equipment_error := _validate_equipment_record(equipped, equipment_uuid)
        if not equipment_error.is_empty() or seen_uuid.has(equipment_uuid):
            return equipment_error if not equipment_error.is_empty() else "装备 UUID 在背包或穿戴部位中重复."
        var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(equipped.get_asset_id()))
        if equipment_type == GPB.EquipmentType.EquipmentType_Weapon:
            if not entry.is_weapon():
                return "武器位只能穿戴武器."
        else:
            if not entry.is_accessory():
                return "首饰位只能穿戴首饰."
            if seen_accessory_type.has(entry.accessory_type):
                return "两个首饰位不能穿戴相同类型的首饰."
            seen_accessory_type[entry.accessory_type] = true
        seen_uuid[equipment_uuid] = true
    return ""

func _validate_equipment_record(equipment_record, expected_uuid: int) -> String:
    if equipment_record == null or expected_uuid <= 0 or int(equipment_record.get_uuid()) != expected_uuid:
        return "装备实例 UUID 无效."
    var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(equipment_record.get_asset_id()))
    if item_entry == null or not item_entry.is_equipment():
        return "装备实例引用了不存在的装备配置."
    var record_base_map: Dictionary = equipment_record.get_record_base_map()
    if record_base_map.size() != EQUIPMENT_FIXED_MODIFIER_KEYS.size() or not equipment_record.get_record_map().is_empty():
        return "装备实例的固化属性结构无效."
    for modifier_key in EQUIPMENT_FIXED_MODIFIER_KEYS:
        if not record_base_map.has(modifier_key):
            return "装备实例缺少固化属性: key=%d." % modifier_key
        var modifier_range := item_entry.get_modifier_range(modifier_key)
        var modifier_value := int(record_base_map[modifier_key])
        if modifier_value < modifier_range.x or modifier_value > modifier_range.y:
            return "装备实例固化属性超出当前配置范围: key=%d value=%d range=[%d,%d]." % [modifier_key, modifier_value, modifier_range.x, modifier_range.y]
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
        and pet_id >= GPB.AssetIDRange.AssetIDRange_Pet_Start
        and pet_id <= GPB.AssetIDRange.AssetIDRange_Pet_End
        and GCfgMgr.pet_config.has_id(pet_id)
        and pet_grade > GPB.PetGrade.PetGrade_Unknow
        and pet_grade < GPB.PetGrade.PetGrade_Max
        and carry_status > GPB.PetCarryStatus.PetCarryStatus_Unknow
        and carry_status < GPB.PetCarryStatus.PetCarryStatus_Max
        and int(pet_record.get_create_timestamp_ms()) > 0
        and int(pet_record.get_loyalty()) >= 0
        and int(pet_record.get_loyalty()) <= 100
        and int(pet_record.get_growth_baseline_level()) > 0
        and int(pet_record.get_growth_baseline_hp()) > 0
        and int(pet_record.get_growth_baseline_attack()) > 0
        and _is_valid_pet_skill_id_list(pet_record.get_skill_id_list())
        and panel_hp > 0
        and panel_attack > 0
    )

func _is_valid_pet_skill_id_list(skill_id_list: Array) -> bool:
    if skill_id_list.size() != int(GPB.PetSkillLimit.PetSkillLimit_MaxSlotCount):
        return false
    for raw_skill_id in skill_id_list:
        var skill_id := int(raw_skill_id)
        if skill_id != 0 and (not Share.is_skill_id(skill_id) or not GCfgMgr.skill.has_id(skill_id)):
            return false
    return true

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

# 技能学习响应只携带目标槽位增量和石币终值. 全部校验与写入先在账号副本完成,
# 再一次性替换本地权威快照, 防止宠物技能已变但石币仍是旧值或相反.
func apply_pet_skill_set(response) -> String:
    if response == null or account_record == null:
        return "宠物技能响应或本地账号档案为空."
    var character_uuid := int(response.get_character_uuid())
    var pet_uuid := int(response.get_pet_uuid())
    var slot_index := int(response.get_slot_index())
    var skill_id := int(response.get_skill_id())
    var cost := int(response.get_cost())
    var affected_item = response.get_affected_item()
    var affected_item_id := 0 if affected_item == null else int(affected_item.get_asset_id())
    var affected_item_count := -1 if affected_item == null else int(affected_item.get_count())
    if character_uuid <= 0 or pet_uuid <= 0:
        return "宠物技能响应的角色或宠物 UUID 无效."
    if slot_index < 0 or slot_index >= int(GPB.PetSkillLimit.PetSkillLimit_MaxSlotCount):
        return "宠物技能响应的槽位下标无效."
    if cost < 0 or affected_item_id != GPB.AssetID.AssetID_Stone or affected_item_count < 0:
        return "宠物技能响应的价格或石币状态无效."
    var expected_cost := 0
    if skill_id != 0:
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
        if skill_entry == null or not skill_entry.pet_learnable:
            return "宠物技能响应引用了不可学习技能."
        expected_cost = skill_entry.cost
    if cost != expected_cost:
        return "宠物技能响应价格与共享配置不一致."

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
    var current_stone := get_character_item_count(current_character, GPB.AssetID.AssetID_Stone)
    if cost > current_stone or affected_item_count != current_stone - cost:
        return "宠物技能响应的石币变化无效."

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
    var affected_item_error := set_character_item_count(next_character, affected_item_id, affected_item_count)
    if not affected_item_error.is_empty():
        return "宠物技能响应的石币无法写入账号副本: %s" % affected_item_error

    update_account_record(next_account_record)
    pet_changed.emit(character_uuid, [pet_uuid])
    item_changed.emit(character_uuid, [affected_item_id])
    return ""

func get_character_item_count(character_record, item_id: int) -> int:
    item_id = int(item_id)
    if character_record == null or item_id < GPB.AssetIDRange.AssetIDRange_Item_Item_Start or item_id > GPB.AssetIDRange.AssetIDRange_Item_Item_End:
        return 0
    if _is_character_asset_item_id(item_id):
        return int(character_record.get_asset_count_map().get(item_id, 0))
    var item_bag = character_record.get_item_bag()
    return 0 if item_bag == null else int(item_bag.get_item_count_map().get(item_id, 0))

func set_character_item_count(character_record, item_id: int, final_count: int) -> String:
    item_id = int(item_id)
    final_count = int(final_count)
    if character_record == null or item_id < GPB.AssetIDRange.AssetIDRange_Item_Item_Start or item_id > GPB.AssetIDRange.AssetIDRange_Item_Item_End:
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
        if item_id < GPB.AssetIDRange.AssetIDRange_Item_Item_Start or item_id > GPB.AssetIDRange.AssetIDRange_Item_Item_End:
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

# 任务提交和领奖可同时改变普通道具、装备实例、宠物实例和账号UUID游标.
# 服务端发送完整库存快照, 客户端在账号副本中校验并一次替换, 防止复合结算只应用一部分.
func apply_character_task_inventory_changed(notify) -> String:
    if notify == null or account_record == null:
        return "任务库存通知或本地账号档案为空."
    var character_uuid := int(notify.get_character_uuid())
    var item_bag = notify.get_item_bag()
    var pet_record_list: Array = notify.get_pet_record_list()
    var asset_count_map: Dictionary = notify.get_asset_count_map()
    var used_uuid := int(notify.get_used_uuid())
    var current_character = _find_character_record(character_uuid)
    if character_uuid <= 0 or current_character == null or item_bag == null:
        return "任务库存通知缺少有效角色或背包."
    if used_uuid < int(account_record.get_used_uuid()):
        return "任务库存通知的账号UUID游标发生回退."
    if pet_record_list.size() > int(GPB.PetRecordLimit.PetRecordLimit_MaxCarryCount):
        return "任务库存通知的随身宠物超过容量上限."
    for raw_item_id in asset_count_map:
        var item_id := int(raw_item_id)
        if not _is_character_asset_item_id(item_id) or int(asset_count_map[raw_item_id]) <= 0 or GCfgMgr.item_config.get_by_id(item_id) == null:
            return "任务库存通知包含非法角色资产."
    for raw_item_id in item_bag.get_item_count_map():
        var item_id := int(raw_item_id)
        if not Share.is_item_id(item_id) or _is_character_asset_item_id(item_id) or int(item_bag.get_item_count_map()[raw_item_id]) <= 0 or GCfgMgr.item_config.get_by_id(item_id) == null:
            return "任务库存通知包含非法背包道具."
    var equipment_state_error := _validate_character_equipment_state(item_bag, current_character.get_equipment())
    if not equipment_state_error.is_empty():
        return "任务库存通知的装备状态无效: %s" % equipment_state_error
    var pet_uuid_set: Dictionary = {}
    var pet_bytes_list: Array[PackedByteArray] = []
    for pet_record in pet_record_list:
        if pet_record == null or not _is_valid_new_carried_pet_record(pet_record):
            return "任务库存通知包含无效宠物实例."
        var pet_uuid := int(pet_record.get_uuid())
        if pet_uuid_set.has(pet_uuid) or pet_uuid > used_uuid:
            return "任务库存通知包含重复宠物UUID或UUID超出游标."
        pet_uuid_set[pet_uuid] = true
        pet_bytes_list.append(pet_record.to_bytes())
    for raw_equipment_uuid in item_bag.get_equipment_record_map():
        if int(raw_equipment_uuid) > used_uuid:
            return "任务库存通知包含超出账号游标的装备UUID."

    var changed_item_ids: Array = []
    for source in [current_character.get_asset_count_map(), current_character.get_item_bag().get_item_count_map(), asset_count_map, item_bag.get_item_count_map()]:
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
    var changed_pet_uuids: Array = []
    for source in [current_character.get_pet_record_list(), pet_record_list]:
        for pet_record in source:
            var pet_uuid := int(pet_record.get_uuid())
            if not changed_pet_uuids.has(pet_uuid):
                changed_pet_uuids.append(pet_uuid)

    var next_account_record = GPB.AccountRecord.new()
    if next_account_record.from_bytes(account_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "本地账号档案无法复制任务库存结果."
    var next_character = _find_character_record_in(next_account_record, character_uuid)
    if next_character == null:
        return "账号副本找不到任务库存所属角色."
    next_character.clear_item_bag()
    if next_character.new_item_bag().from_bytes(item_bag.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        return "任务库存背包无法写入账号副本."
    _replace_character_asset_count_map(next_character, asset_count_map)
    next_character.get_pet_record_list().clear()
    for pet_bytes in pet_bytes_list:
        if next_character.add_pet_record_list().from_bytes(pet_bytes) != GPB.PB_ERR.NO_ERRORS:
            return "任务库存宠物无法写入账号副本."
    next_account_record.set_used_uuid(used_uuid)
    update_account_record(next_account_record)
    changed_item_ids.sort()
    changed_equipment_uuids.sort()
    changed_pet_uuids.sort()
    character_changed.emit(character_uuid)
    if not changed_item_ids.is_empty():
        item_changed.emit(character_uuid, changed_item_ids)
    if not changed_equipment_uuids.is_empty():
        equipment_changed.emit(character_uuid, changed_equipment_uuids)
    if not changed_pet_uuids.is_empty():
        pet_changed.emit(character_uuid, changed_pet_uuids)
    return ""

# 商店购买响应携带支付道具的最终数量、账号 UUID 游标和完整装备实例列表.
# 这里先在账号副本上完成全部校验和写入, 再一次性替换本地权威快照, 避免部分应用.
func apply_shop_purchase(response) -> String:
    if response == null or account_record == null:
        return "商店购买响应或本地账号档案为空."
    var character_uuid := int(response.get_character_uuid())
    var item_id := int(response.get_item_id())
    var quantity := int(response.get_quantity())
    var total_cost := int(response.get_total_cost())
    var affected_item = response.get_affected_item()
    var affected_item_id := 0 if affected_item == null else int(affected_item.get_asset_id())
    var affected_item_count := -1 if affected_item == null else int(affected_item.get_count())
    var used_uuid := int(response.get_used_uuid())
    var equipment_record_list: Array = response.get_equipment_record_list()
    if character_uuid <= 0 or quantity <= 0 or quantity > int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
        return "商店购买响应的角色或数量无效."
    var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
    if item_entry == null or not item_entry.is_equipment():
        return "商店购买响应的装备 ID 无效."
    if total_cost <= 0:
        return "商店购买响应的总价无效."
    if affected_item_id != GPB.AssetID.AssetID_Stone or affected_item_count < 0:
        return "商店购买响应的支付道具无效."
    if equipment_record_list.size() != quantity:
        return "商店购买响应的装备数量无效."

    var current_character = _find_character_record(character_uuid)
    if current_character == null or current_character.get_item_bag() == null:
        return "本地账号档案找不到购买角色或角色背包."
    var current_stone := get_character_item_count(current_character, GPB.AssetID.AssetID_Stone)
    if total_cost > current_stone or affected_item_count != current_stone - total_cost:
        return "商店购买响应的角色石币变化无效."
    var current_item_bag = current_character.get_item_bag()
    var current_bag_count: int = current_item_bag.get_item_count_map().size() + current_item_bag.get_equipment_record_map().size()
    if current_bag_count + quantity > int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
        return "商店购买响应会使角色背包超过容量上限."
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
    var affected_item_error := set_character_item_count(next_character, affected_item_id, affected_item_count)
    if not affected_item_error.is_empty():
        return "商店购买响应的支付道具无法写入账号副本: %s" % affected_item_error
    next_account_record.set_used_uuid(used_uuid)
    update_account_record(next_account_record)
    character_changed.emit(character_uuid)
    item_changed.emit(character_uuid, [affected_item_id])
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
    return item_id >= GPB.AssetIDRange.AssetIDRange_CharacterAsset_Start and item_id <= GPB.AssetIDRange.AssetIDRange_CharacterAsset_End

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
    if pet_record == null or int(pet_record.get_uuid()) <= 0:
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
        var carry_status := int(change.get("carry_status", GPB.PetCarryStatus.PetCarryStatus_Unknow))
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
