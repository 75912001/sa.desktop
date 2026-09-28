class_name CombatDeveloperLog
extends RefCounted

const MAX_TEXT_BYTES := 1024 * 1024
const TRUNCATED_MARKER := "===日志已截断==="

var battle_id := ""
var text := ""
var truncated := false
var _unit_label_by_token: Dictionary = {}

func begin(battle_start, round_number: int) -> void:
    battle_id = str(battle_start.get_battle_id())
    text = ""
    truncated = false
    _unit_label_by_token.clear()

    var lines: Array[String] = [
        "===战斗开始===",
        "战斗ID: %s" % battle_id,
        "当前回合: %d" % round_number,
    ]
    for unit in battle_start.get_unit_list():
        if unit == null or unit.get_key() == null:
            lines.append("单位: <协议中的空单位>")
            continue
        var label := _build_unit_label(unit)
        _unit_label_by_token[_unit_key_token(unit.get_key())] = label
        lines.append(_format_start_unit(unit, label))
    _append_block("\n".join(lines))

func append_round(result) -> void:
    if truncated or result == null or str(result.get_battle_id()) != battle_id:
        return

    var lines: Array[String] = ["===%d回合===" % int(result.get_round())]
    var event_list: Array = result.get_event_list()
    if event_list.is_empty():
        lines.append("无战斗事件.")
    for event_index in range(event_list.size()):
        _append_event_lines(lines, event_list[event_index], event_index + 1)

    if result.has_settlement():
        lines.append("===战斗结束===")
        _append_settlement_lines(lines, result.get_settlement())
    _append_block("\n".join(lines))

func _format_start_unit(unit, label: String) -> String:
    var key = unit.get_key()
    var attribute = unit.get_attribute()
    var lines: Array[String] = [
        "单位: %s key=%s 阵营=%s 站位=%d 角色ID=%d 宠物ID=%d 骑宠ID=%d" % [
            label,
            _unit_key_token(key),
            _camp_text(int(unit.get_camp())),
            int(unit.get_position()),
            int(unit.get_character_id()),
            int(unit.get_pet_id()),
            int(unit.get_mount_pet_id()),
        ],
    ]
    if attribute != null:
        var elemental = attribute.get_elemental()
        lines.append(
            "  属性: 等级=%d HP=%d 攻击=%d 防御=%d 敏捷=%d 忠诚=%d MP上限=%d 元素=地%d水%d火%d风%d" % [
                int(attribute.get_level()),
                int(attribute.get_hp()),
                int(attribute.get_attack()),
                int(attribute.get_defense()),
                int(attribute.get_agility()),
                int(attribute.get_loyalty()),
                int(attribute.get_max_mp()),
                int(elemental.get_earth()) if elemental != null else 0,
                int(elemental.get_water()) if elemental != null else 0,
                int(elemental.get_fire()) if elemental != null else 0,
                int(elemental.get_wind()) if elemental != null else 0,
            ]
        )
        var luck = attribute.get_luck()
        if luck != null:
            lines.append(
                "  运气: 基础=%d 装备修正=%d 最终=%d" % [
                    int(luck.get_base_luck()),
                    int(luck.get_equipment_modifier()),
                    int(luck.get_effective_luck()),
                ]
            )
    var equipment_ids: Array[String] = []
    var equipment_record = unit.get_equipment()
    var equipped_items = [] if equipment_record == null else [
        equipment_record.get_accessory1(),
        equipment_record.get_helmet(),
        equipment_record.get_accessory2(),
        equipment_record.get_weapon(),
        equipment_record.get_chest(),
        equipment_record.get_shield(),
        equipment_record.get_gloves(),
        equipment_record.get_belt(),
        equipment_record.get_boots(),
    ]
    for equipment in equipped_items:
        if equipment != null:
            equipment_ids.append(str(int(equipment.get_asset_id())))
    if not equipment_ids.is_empty():
        lines.append("  装备ID: %s" % ", ".join(equipment_ids))
    return "\n".join(lines)

func _append_event_lines(lines: Array[String], event, event_order: int) -> void:
    if event == null:
        lines.append("事件: <协议中的空事件>")
        return
    var event_kind := "合击" if event.get_declared_source_unit_key_list().size() > 1 else "动作"
    lines.append(
        "事件%d [%s] 来源=%s 目标=%s" % [
            event_order,
            event_kind,
            _unit_key_list_text(event.get_declared_source_unit_key_list()),
            _unit_key_list_text(event.get_declared_target_unit_key_list()),
        ]
    )
    var step_list: Array = event.get_action_step_list()
    if step_list.is_empty():
        lines.append("  无步骤.")
    for step_index in range(step_list.size()):
        var step = step_list[step_index]
        if step == null:
            lines.append("  步骤%d: <协议中的空步骤>" % (step_index + 1))
            continue
        var source_keys: Array = []
        if step.get_actor_unit_key() != null:
            source_keys.append(step.get_actor_unit_key())
        lines.append(
            "  步骤%d [%s] 技能=%s 来源=%s 目标=%s" % [
                step_index + 1,
                _action_cause_text(int(step.get_cause())),
                _skill_text(int(step.get_skill_id())),
                _unit_key_list_text(source_keys),
                _unit_key_list_text(step.get_action_target_unit_key_list()),
            ]
        )
        var effect_list: Array = step.get_effect_list()
        if effect_list.is_empty():
            lines.append("    无效果.")
        for effect_index in range(effect_list.size()):
            _append_effect_lines(lines, effect_list[effect_index], effect_index + 1)

func _append_effect_lines(lines: Array[String], effect, effect_order: int) -> void:
    if effect == null:
        lines.append("    效果%d: <协议中的空效果>" % effect_order)
        return
    lines.append(
        "    效果%d [%s] 来源=%s 目标=%s" % [
            effect_order,
            _effect_detail_text(int(effect.get_detail_case())),
            _unit_key_text(effect.get_effect_source_unit_key()),
            _unit_key_list_text(effect.get_affected_unit_key_list()),
        ]
    )
    var detail_case := int(effect.get_detail_case())
    match detail_case:
        GPB.CombatEffect.DetailCase.DAMAGE:
            var damage = effect.get_damage()
            if damage != null:
                lines.append(
                    "      伤害: 显示=%d 命中=%s 暴击=%s 防御=%s" % [
                        int(damage.get_displayed_damage()),
                        _hit_outcome_text(int(damage.get_outcome())),
                        str(bool(damage.get_critical())),
                        str(bool(damage.get_guarded())),
                    ]
                )
        GPB.CombatEffect.DetailCase.KNOCKDOWN:
            var knockdown = effect.get_knockdown()
            if knockdown != null:
                lines.append(
                    "      倒地: 位置=%s 先回位=%s" % [
                        _position_text(knockdown.get_fall_position()),
                        str(bool(knockdown.get_return_home_before_fall())),
                    ]
                )
        GPB.CombatEffect.DetailCase.KNOCKBACK:
            var knockback = effect.get_knockback()
            if knockback != null:
                lines.append(
                    "      击飞: 类型=%s 起点=%s" % [
                        _knockback_type_text(int(knockback.get_knockback_type())),
                        _position_text(knockback.get_from_position()),
                    ]
                )
        GPB.CombatEffect.DetailCase.ESCAPE:
            var escape = effect.get_escape()
            lines.append(
                "      逃跑: 成功=%s" % str(escape != null and bool(escape.get_success()))
            )
        GPB.CombatEffect.DetailCase.REACTION:
            var reaction = effect.get_reaction()
            if reaction != null:
                lines.append(
                    "      反应: 类型=%d 阶段=%d 剩余=%s" % [
                        int(reaction.get_reaction_type()),
                        int(reaction.get_phase()),
                        _duration_text(reaction.get_duration_after()),
                    ]
                )
        GPB.CombatEffect.DetailCase.ELEMENT_REVERSE:
            var reverse = effect.get_element_reverse()
            if reverse != null:
                lines.append("      属性反转: %s" % str(bool(reverse.get_enabled())))
        GPB.CombatEffect.DetailCase.FIELD_ATTRIBUTE:
            var field_attribute = effect.get_field_attribute()
            if field_attribute != null:
                lines.append(
                    "      场地属性: 元素=%d 强度=%d 剩余=%s 清除=%s" % [
                        int(field_attribute.get_element()),
                        int(field_attribute.get_power()),
                        _duration_text(field_attribute.get_duration_after()),
                        str(bool(field_attribute.get_cleared())),
                    ]
                )
        GPB.CombatEffect.DetailCase.ATTACK_ELEMENT:
            var attack_element = effect.get_attack_element()
            if attack_element != null:
                lines.append(
                    "      攻击属性: 元素=%d 强度=%d" % [
                        int(attack_element.get_element()),
                        int(attack_element.get_power()),
                    ]
                )
        GPB.CombatEffect.DetailCase.UNIT_LEAVE:
            var unit_leave = effect.get_unit_leave()
            if unit_leave != null:
                lines.append("      单位离场: 原因=%s" % _unit_leave_reason_text(int(unit_leave.get_reason())))
        GPB.CombatEffect.DetailCase.ATTRIBUTE_MODIFIER:
            var modifier = effect.get_attribute_modifier()
            if modifier != null:
                lines.append(
                    "      属性修正: 属性=%s 比例=%+d%% 启用=%s 剩余=%s" % [
                        _attribute_type_text(int(modifier.get_attribute_type())),
                        int(modifier.get_percent_modifier()),
                        str(bool(modifier.get_enabled())),
                        _duration_text(modifier.get_duration_after()),
                    ]
                )
        GPB.CombatEffect.DetailCase.DODGE_BOOST:
            var dodge_boost = effect.get_dodge_boost()
            if dodge_boost != null:
                lines.append(
                    "      闪避提升: 成功阈值=0-%d 启用=%s 剩余=%s" % [
                        int(dodge_boost.get_success_threshold_inclusive()),
                        str(bool(dodge_boost.get_enabled())),
                        _duration_text(dodge_boost.get_duration_after()),
                    ]
                )
        GPB.CombatEffect.DetailCase.TRANSFORMATION:
            var transformation = effect.get_transformation()
            if transformation != null:
                lines.append(
                    "      变身: 类型=%s 启用=%s 攻=%+d%% 防=%+d%% 敏=%+d%% 剩余=%s" % [
                        _transformation_type_text(int(transformation.get_transformation_type())),
                        str(bool(transformation.get_enabled())),
                        int(transformation.get_attack_percent_modifier()),
                        int(transformation.get_defense_percent_modifier()),
                        int(transformation.get_agility_percent_modifier()),
                        _duration_text(transformation.get_duration_after()),
                    ]
                )
    for unit_delta in effect.get_unit_delta_list():
        _append_unit_delta_lines(lines, unit_delta)

func _append_unit_delta_lines(lines: Array[String], unit_delta) -> void:
    if unit_delta == null:
        lines.append("    单位变化: <协议中的空变化>")
        return
    lines.append("    单位变化: %s" % _unit_key_text(unit_delta.get_unit_key()))
    for asset_delta in unit_delta.get_asset_delta_list():
        if asset_delta == null:
            continue
        lines.append(
            "      数值: %s delta=%+d after=%d" % [
                _asset_type_text(int(asset_delta.get_asset_type())),
                int(asset_delta.get_delta()),
                int(asset_delta.get_after()),
            ]
        )
    for status_delta in unit_delta.get_status_delta_list():
        if status_delta == null:
            continue
        lines.append(
            "      状态: 类型=%d 变化=%s 剩余=%s" % [
                int(status_delta.get_status_type()),
                _status_delta_type_text(int(status_delta.get_delta_type())),
                _duration_text(status_delta.get_duration_after()),
            ]
        )
    if bool(unit_delta.get_alive_changed()):
        lines.append("      存活: %s" % str(bool(unit_delta.get_alive())))
    if bool(unit_delta.get_escaped_changed()):
        lines.append("      已离场: %s" % str(bool(unit_delta.get_escaped())))

func _append_settlement_lines(lines: Array[String], settlement) -> void:
    if settlement == null:
        lines.append("结算: <协议未携带结算>")
        return
    lines.append("战斗结果: %s" % _battle_result_text(int(settlement.get_battle_result())))
    for reward in settlement.get_exp_reward_list():
        if reward == null:
            continue
        lines.append("经验: 单位=%s EXP=%d" % [_unit_key_text(reward.get_unit_key()), int(reward.get_exp_delta())])
    if settlement.has_duel_point_change():
        var duel_point_change = settlement.get_duel_point_change()
        if duel_point_change != null:
            lines.append(
                "DP: 单位=%s delta=%+d after=%d" % [
                    _unit_key_text(duel_point_change.get_unit_key()),
                    int(duel_point_change.get_delta()),
                    int(duel_point_change.get_after()),
                ]
            )
    for reward in settlement.get_item_reward_list():
        if reward == null:
            continue
        lines.append(
            "道具: 单位=%s item_id=%d count=%d" % [
                _unit_key_text(reward.get_unit_key()),
                int(reward.get_item_id()),
                int(reward.get_count()),
            ]
        )

func _append_block(block: String) -> void:
    if truncated or block.is_empty():
        return
    var separator := "" if text.is_empty() else "\n"
    var candidate := text + separator + block
    if candidate.to_utf8_buffer().size() <= MAX_TEXT_BYTES:
        text = candidate
        return

    var marker := separator + TRUNCATED_MARKER
    while not text.is_empty() and (text + marker).to_utf8_buffer().size() > MAX_TEXT_BYTES:
        text = text.left(text.length() - 1)
    text += marker
    truncated = true

func _build_unit_label(unit) -> String:
    var base_name := str(unit.get_display_name()).strip_edges()
    if not base_name.is_empty():
        return "%s(%s)" % [base_name, _unit_key_token(unit.get_key())]
    base_name = "未知单位"
    if int(unit.get_pet_id()) != 0:
        var pet_entry = GCfgMgr.pet_config.get_by_id(int(unit.get_pet_id()))
        base_name = pet_entry.name if pet_entry != null else "宠物%d" % int(unit.get_pet_id())
    elif int(unit.get_character_id()) != 0:
        var character_entry = GCfgMgr.character_config.get_by_id(int(unit.get_character_id()))
        base_name = character_entry.name if character_entry != null else "角色%d" % int(unit.get_character_id())
    return "%s(%s)" % [base_name, _unit_key_token(unit.get_key())]

func _unit_key_list_text(key_list: Array) -> String:
    if key_list.is_empty():
        return "无"
    var labels: Array[String] = []
    for key in key_list:
        labels.append(_unit_key_text(key))
    return " + ".join(labels)

func _unit_key_text(key) -> String:
    if key == null:
        return "未知单位"
    var token := _unit_key_token(key)
    return str(_unit_label_by_token.get(token, token))

func _unit_key_token(key) -> String:
    if key == null:
        return "0:0:0"
    return "%d:%d:%d" % [int(key.get_aid()), int(key.get_character_uuid()), int(key.get_pet_uuid())]

func _skill_text(skill_id: int) -> String:
    if skill_id == 0:
        return "0"
    var skill_entry = GCfgMgr.skill.get_by_id(skill_id)
    return "%d(%s)" % [skill_id, skill_entry.show()] if skill_entry != null else str(skill_id)

func _position_text(position) -> String:
    if position == null:
        return "无"
    return "%s:%d" % [_camp_text(int(position.get_camp())), int(position.get_position())]

func _camp_text(value: int) -> String:
    return "发起方" if value == GPB.CombatCamp.CombatCamp_Initiator else "防守方" if value == GPB.CombatCamp.CombatCamp_Defender else "未知(%d)" % value

func _action_cause_text(value: int) -> String:
    var names := ["未知", "动作", "反击", "状态", "被动"]
    return names[value] if value >= 0 and value < names.size() else "未知(%d)" % value

func _effect_detail_text(value: int) -> String:
    var names := {
        0: "未知",
        10: "伤害",
        11: "治疗",
        12: "防御",
        14: "状态",
        17: "倒地",
        18: "击飞",
        19: "逃跑",
        20: "装备",
        21: "特殊反应",
        22: "属性反转",
        23: "场地属性",
        24: "攻击属性",
        25: "捕获",
        26: "单位入场",
        27: "单位离场",
        28: "道具使用",
        29: "属性修正",
        30: "闪避提升",
        31: "变身",
    }
    return str(names.get(value, "未知(%d)" % value))

func _hit_outcome_text(value: int) -> String:
    var names := ["未知", "命中", "未命中", "闪避"]
    return names[value] if value >= 0 and value < names.size() else "未知(%d)" % value

func _duration_text(duration) -> String:
    if duration == null:
        return "无"
    return "%d:%d" % [int(duration.get_unit()), int(duration.get_remaining())]

func _knockback_type_text(value: int) -> String:
    return "累计过量" if value == GPB.CombatKnockbackType.CombatKnockbackType_AccumulatedOverkill else "单次过量" if value == GPB.CombatKnockbackType.CombatKnockbackType_SingleHitOverkill else "未知(%d)" % value

func _asset_type_text(value: int) -> String:
    return "HP" if value == GPB.CombatAssetType.CombatAssetType_HP else "MP" if value == GPB.CombatAssetType.CombatAssetType_MP else "怒气" if value == GPB.CombatAssetType.CombatAssetType_Rage else "未知(%d)" % value

func _status_delta_type_text(value: int) -> String:
    return "新增" if value == GPB.CombatStatusDeltaType.CombatStatusDeltaType_Add else "移除" if value == GPB.CombatStatusDeltaType.CombatStatusDeltaType_Remove else "更新" if value == GPB.CombatStatusDeltaType.CombatStatusDeltaType_Update else "未知(%d)" % value

func _battle_result_text(value: int) -> String:
    match value:
        GPB.CombatBattleResult.CombatBattleResult_InitiatorWin:
            return "发起方胜利"
        GPB.CombatBattleResult.CombatBattleResult_DefenderWin:
            return "防守方胜利"
        _:
            return "未知(%d)" % value

func _attribute_type_text(value: int) -> String:
    match value:
        GPB.CombatAttributeType.CombatAttributeType_Attack:
            return "攻击"
        GPB.CombatAttributeType.CombatAttributeType_Defense:
            return "防御"
        GPB.CombatAttributeType.CombatAttributeType_Agility:
            return "敏捷"
        _:
            return "未知(%d)" % value

func _transformation_type_text(value: int) -> String:
    match value:
        GPB.CombatTransformationType.CombatTransformationType_Fox:
            return "狐狸"
        GPB.CombatTransformationType.CombatTransformationType_Wolf:
            return "狼"
        _:
            return "未知(%d)" % value

func _unit_leave_reason_text(value: int) -> String:
    match value:
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Escape:
            return "逃跑"
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Switch:
            return "换宠"
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Captured:
            return "被捕获"
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Defeated:
            return "战败"
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Intimidated:
            return "被恐吓"
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Detached:
            return "脱离"
        _:
            return "未知(%d)" % value
