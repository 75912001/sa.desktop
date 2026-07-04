class_name CombatBattleStartFactory
extends RefCounted

# 生成 CombatBattleStart 的本地兼容工厂.
# 战斗权威后续放在 server/online 中实现, 这里不再作为自动遇敌入口使用.
# 暂时保留快照生成能力, 仅用于迁移期排查协议和配置映射问题.

const MAX_CARRIED_PETS := 5
const INITIATOR_CHARACTER_POSITION_START := 0
const CARRIED_PET_POSITION_START := 5

var rng := RandomNumberGenerator.new()

func _init() -> void:
    rng.randomize()

func create_for_current_record():
    assert(GRecord.account_record != null, "生成开战快照前必须存在服务端账号档案.")

    var battle_start = GPB.CombatBattleStart.new()
    var battle_id := _new_battle_id()
    battle_start.set_battle_id(battle_id)

    var aid := int(GRecord.account_record.get_aid())
    var character_record = _default_character_record()
    var character_uuid := int(character_record.get_uuid())
    var character_asset_records: Dictionary = character_record.get_asset_id_record_map()
    var character_id := int(character_record.get_asset_id())
    assert(Share.is_character_id(character_id), "开战角色资源 ID 非法: %d" % character_id)

    _add_character_unit(battle_start, aid, character_uuid, character_id, character_asset_records)
    _add_pet_units(battle_start, aid, character_record, character_uuid, character_id)
    _add_enemy_units(battle_start, battle_id, _random_enemy_group(), character_asset_records)

    assert(not battle_start.get_unit_list().is_empty(), "开战快照没有任何可见单位.")
    return battle_start

func _new_battle_id() -> int:
    var unix_msec := int(Time.get_unix_time_from_system() * 1000.0)
    return unix_msec * 1000 + rng.randi_range(1, 999)

func _default_character_record():
    var character_list: Array = GRecord.account_record.get_character_record_list()
    assert(not character_list.is_empty(), "生成开战快照失败: 没有角色记录.")

    for character_record in character_list:
        if character_record != null and int(character_record.get_uuid()) != 0:
            return character_record
    return null

func _add_character_unit(battle_start, aid: int, character_uuid: int, character_id: int, asset_records: Dictionary) -> void:
    var unit = battle_start.add_unit_list()
    _set_unit_key(unit, aid, character_uuid, 0)
    unit.set_camp(GPB.CombatCamp.CombatCamp_Initiator)
    unit.set_position(INITIATOR_CHARACTER_POSITION_START)
    unit.set_character_id(character_id)
    unit.set_pet_id(0)
    unit.set_mount_pet_id(0)

    var vitality := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Vitality)
    var strength := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Strength)
    var toughness := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Toughness)
    var dexterity := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Dexterity)
    var hp := _character_hp(vitality, strength, toughness, dexterity)

    var attribute = unit.new_attribute()
    attribute.set_exp(_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Exp))
    attribute.set_hp(hp)
    attribute.set_attack(maxi(1, int(float(strength) + float(toughness) * 0.1 + float(vitality) * 0.1 + float(dexterity) * 0.05)))
    attribute.set_defense(maxi(1, int(float(toughness) + float(strength) * 0.1 + float(vitality) * 0.1 + float(dexterity) * 0.05)))
    attribute.set_agility(maxi(1, dexterity))
    attribute.set_loyalty(0)

func _add_pet_units(battle_start, aid: int, character_record, character_uuid: int, character_id: int) -> void:
    var pet_list: Array = character_record.get_pet_record_list()
    if pet_list.is_empty():
        return

    var pet_position_index := 0
    for pet_record in pet_list:
        if pet_record == null:
            continue
        if pet_position_index >= MAX_CARRIED_PETS:
            break

        var pet_uuid := int(pet_record.get_uuid())
        var asset_records: Dictionary = pet_record.get_asset_record_base_map()
        var pet_id := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_AssetID)
        assert(Share.is_pet_id(pet_id), "开战宠物资源 ID 非法: %d" % pet_id)
        var pet_entry: ConfigPet.Entry = GCfgMgr.pet_config.get_by_id(pet_id)
        assert(pet_entry != null, "开战宠物配置不存在: %d" % pet_id)

        var unit = battle_start.add_unit_list()
        _set_unit_key(unit, aid, character_uuid, pet_uuid)
        unit.set_camp(GPB.CombatCamp.CombatCamp_Initiator)
        unit.set_position(CARRIED_PET_POSITION_START + pet_position_index)
        unit.set_character_id(character_id)
        unit.set_pet_id(pet_id)
        unit.set_mount_pet_id(0)

        var pet_exp := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Exp)
        var raw_vital := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Pet_Raw_Vitality)
        var raw_str := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Pet_Raw_Strength)
        var raw_tough := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Pet_Raw_Toughness)
        var raw_dex := _record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Pet_Raw_Dexterity)

        var attribute = unit.new_attribute()
        attribute.set_exp(pet_exp)
        attribute.set_hp(GPetCalculator.calculate_pet_hp(raw_vital, raw_str, raw_tough, raw_dex))
        attribute.set_attack(GPetCalculator.calculate_pet_attack(raw_vital, raw_str, raw_tough, raw_dex))
        attribute.set_defense(GPetCalculator.calculate_pet_defense(raw_vital, raw_str, raw_tough, raw_dex))
        attribute.set_agility(GPetCalculator.calculate_pet_agility(raw_vital, raw_str, raw_tough, raw_dex))
        attribute.set_loyalty(_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Pet_Loyalty))
        pet_position_index += 1

func _add_enemy_units(battle_start, battle_id: int, enemy_group: ConfigEnemyGroup.EnemyGroupEntry, character_asset_records: Dictionary) -> void:
    assert(enemy_group != null, "自动遇敌敌人组不能为空.")
    var selected_enemies := _select_enemies(enemy_group)
    for index in range(mini(selected_enemies.size(), PB.CombatCampPosition.CombatCampPosition_Count)):
        var enemy = selected_enemies[index]
        assert(enemy != null, "自动遇敌敌人选择结果包含空值: group=%d index=%d" % [enemy_group.id, index])

        var pet_id := int(enemy.id)
        var pet_entry: ConfigPet.Entry = GCfgMgr.pet_config.get_by_id(pet_id)
        assert(pet_entry != null, "自动遇敌敌人宠物配置不存在: %d" % pet_id)

        var level := _enemy_level(enemy_group, enemy, character_asset_records)
        var generated_attributes := GPetCalculator.create_pet(pet_id, level)
        var raw_vital := int(generated_attributes[GPetCalculator.KEY_RAW_VITAL])
        var raw_str := int(generated_attributes[GPetCalculator.KEY_RAW_STR])
        var raw_tough := int(generated_attributes[GPetCalculator.KEY_RAW_TOUGH])
        var raw_dex := int(generated_attributes[GPetCalculator.KEY_RAW_DEX])

        var unit = battle_start.add_unit_list()
        _set_unit_key(unit, 0, 0, _enemy_pet_uuid(battle_id, index))
        unit.set_camp(GPB.CombatCamp.CombatCamp_Defender)
        unit.set_position(index)
        unit.set_character_id(0)
        unit.set_pet_id(pet_id)
        unit.set_mount_pet_id(0)

        var attribute = unit.new_attribute()
        attribute.set_exp(GCfgMgr.experience.get_level_min_exp(level))
        attribute.set_hp(GPetCalculator.calculate_pet_hp(raw_vital, raw_str, raw_tough, raw_dex))
        attribute.set_attack(GPetCalculator.calculate_pet_attack(raw_vital, raw_str, raw_tough, raw_dex))
        attribute.set_defense(GPetCalculator.calculate_pet_defense(raw_vital, raw_str, raw_tough, raw_dex))
        attribute.set_agility(GPetCalculator.calculate_pet_agility(raw_vital, raw_str, raw_tough, raw_dex))
        attribute.set_loyalty(0)

func _set_unit_key(unit, aid: int, character_uuid: int, pet_uuid: int) -> void:
    var key = unit.new_key()
    key.set_aid(aid)
    key.set_character_uuid(character_uuid)
    key.set_pet_uuid(pet_uuid)

func _enemy_pet_uuid(battle_id: int, index: int) -> int:
    return battle_id * 100 + index + 1

func _random_enemy_group() -> ConfigEnemyGroup.EnemyGroupEntry:
    var group_ids: Array[int] = GCfgMgr.enemy_group_config.get_enemy_group_ids()
    assert(not group_ids.is_empty(), "自动遇敌没有可用敌人组.")

    var group_id := group_ids[rng.randi_range(0, group_ids.size() - 1)]
    var enemy_group: ConfigEnemyGroup.EnemyGroupEntry = GCfgMgr.enemy_group_config.get_enemy_group(group_id)
    assert(enemy_group != null, "自动遇敌随机到不存在的敌人组: %d" % group_id)
    return enemy_group

func _select_enemies(enemy_group: ConfigEnemyGroup.EnemyGroupEntry) -> Array:
    var enemies: Array = enemy_group.enemies
    assert(not enemies.is_empty(), "自动遇敌敌人组没有 enemies: %d" % enemy_group.id)

    if enemy_group.is_boss:
        return enemies.slice(0, mini(enemies.size(), PB.CombatCampPosition.CombatCampPosition_Count))

    var target_count := _enemy_target_count(enemy_group)
    var required := []
    var weighted := []
    for enemy in enemies:
        assert(enemy != null, "自动遇敌敌人组包含空 enemy: %d" % enemy_group.id)
        var weight := int(enemy.weight)
        if weight <= 0:
            required.append(enemy)
        else:
            weighted.append(enemy)

    var selected := []
    for enemy in required:
        if selected.size() >= PB.CombatCampPosition.CombatCampPosition_Count:
            break
        selected.append(enemy)

    target_count = clampi(maxi(target_count, selected.size()), 1, PB.CombatCampPosition.CombatCampPosition_Count)
    while selected.size() < target_count:
        var next_enemy = _choose_weighted_enemy(weighted)
        if next_enemy == null:
            next_enemy = required[selected.size() % required.size()] if not required.is_empty() else null
        assert(next_enemy != null, "自动遇敌敌人组无法选择下一个 enemy: %d" % enemy_group.id)
        selected.append(next_enemy)

    return selected

func _enemy_target_count(enemy_group: ConfigEnemyGroup.EnemyGroupEntry) -> int:
    var min_count := clampi(enemy_group.count_range.x, 1, PB.CombatCampPosition.CombatCampPosition_Count)
    var max_count := clampi(enemy_group.count_range.y, min_count, PB.CombatCampPosition.CombatCampPosition_Count)
    return rng.randi_range(min_count, max_count)

func _enemy_level(enemy_group: ConfigEnemyGroup.EnemyGroupEntry, enemy: ConfigEnemyGroup.EnemyEntry, character_asset_records: Dictionary) -> int:
    if enemy.level > 0:
        return enemy.level

    if enemy_group.role_level_offset != Vector2i.ZERO:
        var character_exp := _record_value(character_asset_records, GPB.AssetIDRecord.AssetIDRecord_Exp)
        var character_level := GCfgMgr.experience.get_level(character_exp)
        var offset := rng.randi_range(enemy_group.role_level_offset.x, enemy_group.role_level_offset.y)
        return clampi(character_level + offset, GPB.LevelRange.LevelRange_Min, GPB.LevelRange.LevelRange_Max)

    return rng.randi_range(enemy_group.level_range.x, enemy_group.level_range.y)

func _choose_weighted_enemy(weighted: Array):
    var total_weight := 0
    for enemy in weighted:
        assert(enemy != null, "自动遇敌权重敌人列表包含空 enemy.")
        total_weight += max(int(enemy.weight), 0)

    if total_weight <= 0:
        return null

    var roll := rng.randi_range(1, total_weight)
    var current := 0
    for enemy in weighted:
        assert(enemy != null, "自动遇敌权重敌人列表包含空 enemy.")
        current += max(int(enemy.weight), 0)
        if roll <= current:
            return enemy

    return null

func _record_value(asset_records: Dictionary, key: int, default_value: int = 0) -> int:
    return int(asset_records.get(key, default_value))

func _character_hp(vitality: int, strength: int, toughness: int, dexterity: int) -> int:
    return vitality * 4 + strength + toughness + dexterity
