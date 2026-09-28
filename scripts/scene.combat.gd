class_name CombatScene
extends Node2D

const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")
const CombatActionPanelScript := preload("res://scripts/combat/combat.action.panel.gd")

# 仅报告当前角色的捕获条件或保存失败, 由所属窗口展示提示.
signal capture_failure_reported(message: String)

const FINISH_SETTLE_SECONDS := 0.3
const CLIENT_ROUND_DURATION_MS := 50_000
const ROUND_COUNTDOWN_SPRITE_ID := 900000100
const ROUND_COUNTDOWN_GAP_PIXELS := 10.0
const ROUND_COUNTDOWN_Z_INDEX := 2000
const TARGET_HOVER_BREATH_SECONDS := 1.3
const TARGET_HOVER_MIN_ALPHA := 0.42
const TARGET_HOVER_MAX_ALPHA := 0.95
const ATTACK_RETURN_WAIT_UPDATES := 0x14
const ORIGINAL_HIT_EFFECT_OFFSET := Vector2(0.0, -32.0)
# 客户端战斗表现固定60Hz. 原版8/32次14ms停顿按最接近原时长映射为7/27个渲染帧.
# 每个渲染帧只更新一次可见位置, 避免同一帧补算两次4px往返后在画面上互相抵消.
const NORMAL_HITSTOP_RENDER_FRAMES := 7
const EXTENDED_HITSTOP_RENDER_FRAMES := 27
const ESCAPE_ATTEMPT_PROMPT_EFFECT_ID := 8819
const CAPTURE_ATTEMPT_PROMPT_EFFECT_ID := 8820
const CAPTURE_SUCCESS_PROMPT_EFFECT_ID := 8814
const CAPTURE_FAILURE_PROMPT_EFFECT_ID := 8813
const CAPTURE_ATTACK_HOLD_UPDATES := 60
const CAPTURE_FAILURE_HOLD_UPDATES := 100
const CAPTURE_SUCCESS_HOLD_UPDATES := 255
const CAPTURE_APPROACH_SPEED_CODE := 32
const CAPTURE_DRAG_SPEED_CODE := 8
const CAPTURE_TARGET_RETURN_SPEED_CODE := 16
const ABDUCT_OUTSIDE_MARGIN := 106.0
const GUARDIAN_INTERCEPT_SPEED_CODE := 16
const GUARDIAN_OUTSIDE_MARGIN := 106.0
const CAPTURE_SPIN_DIRECTIONS := [
    GPB.AssetDirection.AssetDirection_Down, GPB.AssetDirection.AssetDirection_DownLeft,
    GPB.AssetDirection.AssetDirection_Left, GPB.AssetDirection.AssetDirection_UpLeft,
    GPB.AssetDirection.AssetDirection_Up, GPB.AssetDirection.AssetDirection_UpRight,
    GPB.AssetDirection.AssetDirection_Right, GPB.AssetDirection.AssetDirection_DownRight,
]
const ESCAPE_FAILURE_PROMPT_EFFECT_ID := 8813
const ESCAPE_WALK_MIN_FRAME_DELAY_UPDATES := 1
const ESCAPE_WALK_MAX_FRAME_DELAY_UPDATES := 12
const ESCAPE_WALK_SPEED_STAGE_UPDATES := 8
const ESCAPE_FAILURE_HOLD_UPDATES := 60
const ESCAPE_OUTSIDE_MARGIN := 106.0
const ORIGINAL_HITSTOP_SHAKE_SPEED_CODE := 0x10
const ORIGINAL_NORMAL_HITSTOP_UPDATES := 8
const ORIGINAL_EXTENDED_HITSTOP_UPDATES := 32
const ORIGINAL_POST_HIT_NORMAL_RETREAT_SPEED_CODE := 0x1c
const ORIGINAL_POST_HIT_CRITICAL_RETREAT_SPEED_CODE := 0x23
const ORIGINAL_POST_HIT_RETREAT_SPEED_DECREMENT := 2
const ORIGINAL_POST_HIT_HOLD_UPDATES := 0x10
const ORIGINAL_POST_HIT_RETURN_SPEED_CODE := 0x0a
const ORIGINAL_KNOCKDOWN_RETURN_SPEED_CODE := 0x04
const COMBAT_RENDER_FRAMES_PER_SECOND := 60.0
# 原版BD直接毒伤固定停在Hurt首帧60次14ms更新, 840ms量化为50个60Hz渲染帧.
const POISON_HURT_HOLD_RENDER_FRAMES := 50
const ORIGINAL_POISON_HEAD_OFFSET := Vector2(0.0, -64.0)
# 60Hz一帧约等于原版25/21次14ms更新. 这里只采样原版状态, 不启动14ms计时器.
const ORIGINAL_UPDATES_PER_RENDER_FRAME_NUMERATOR := 25
const ORIGINAL_UPDATES_PER_RENDER_FRAME_DENOMINATOR := 21
const ORIGINAL_SOUND_PAN_PIXELS_PER_STEP := 5.0
const ORIGINAL_SOUND_PAN_MAX := 0x7f
# 原版每次成功请求声音后设置5次14ms逻辑更新冷却, 相同音效ID在冷却期间不再叠播.
const ORIGINAL_SOUND_COOLDOWN_MSEC := 70
const BOW_LAUNCH_FRAME_NUMBER := 12
const BOW_SEQUENCE_REWIND_ENTRY_COUNT := 3
const BOW_REWIND_FIRST_FRAME_NUMBER := BOW_LAUNCH_FRAME_NUMBER + 1 - BOW_SEQUENCE_REWIND_ENTRY_COUNT
const BOOMERANG_CATCH_SOUND_ID := 14
const BOOMERANG_CATCH_RECOVERY_SECONDS := 16.0 * 0.014
const MELEE_ACTION_MIN_SECONDS := 0.25
const CAMP_ENTRANCE_MOVEMENT_PIXELS_PER_SECOND := 300.0
const COMBAT_MOVEMENT_PIXELS_PER_SECOND := 600.0
# 原版换宠提示后等待40次14ms更新, 再用speed code 12(每次约3px)移动宠物.
const PET_SWITCH_WAIT_UPDATES := 0x28
const PET_SWITCH_PIXELS_PER_UPDATE := 3.0
const DODGE_DISTANCE_PIXELS := 24.0
const DODGE_MOVE_SECONDS := 0.12
const STONE_HIT_SHAKE_SECONDS := 0.18
const STONE_HIT_SHAKE_OSCILLATIONS := 2
const STONE_HIT_SHAKE_INITIAL_PIXELS := 3.0
# 旧客户端每14ms推进一次击飞, speed=63对应每次15.75px.
# 运动方向使用32等分角度, 仅轨迹比八方向动画更细, 不需要新增动画资源.
const KNOCKBACK_STEP_PIXELS := 15.75
const KNOCKBACK_DIRECTION_COUNT := 32
const KNOCKBACK_DIRECTION_DEGREES := 11.25
const KNOCKBACK_QUARTER_TURN := 8
const KNOCKBACK_HALF_TURN := 16
const KNOCKBACK_THREE_QUARTER_TURN := 24
const KNOCKBACK_BOUNCE_LIMIT := 3
const KNOCKBACK_OUTSIDE_MARGIN := 106.0
const ORIGINAL_BATTLE_VIEWPORT_RECT := Rect2(0.0, 0.0, 640.0, 480.0)
# 原版注视方向每2次14ms更新最多转动一个32方向扇区; 当前仍由60Hz渲染循环驱动,
# 每帧最多推进一次, 不建立独立14ms更新器.
const ACTION_FOCUS_TURN_SECONDS := 0.028
const ACTION_FOCUS_SOURCE_MIN := Vector2(64.0, -64.0)
const ACTION_FOCUS_SOURCE_MAX := Vector2(640.0, 480.0)
const DAMAGE_NUMBER_RISE_PIXELS := 50.0
const DAMAGE_NUMBER_RISE_SECONDS := 0.8
const DAMAGE_NUMBER_FALL_SECONDS := 0.8
const DAMAGE_NUMBER_HOLD_SECONDS := 0.8
const COMBAT_NUMBER_SCALE := 0.5
const RECOVERY_NUMBER_STACK_GAP_PIXELS := 4.0
const NORMAL_DAMAGE_NUMBER_SPRITE_ID := 900000100
const CRITICAL_DAMAGE_NUMBER_SPRITE_ID := 900000110
const HP_RECOVERY_NUMBER_SPRITE_ID := 900000120
const MP_RECOVERY_NUMBER_SPRITE_ID := 900000130
const SKILL_ATTACK := 8000001
const SKILL_DEFENSE := 8000002
const SKILL_ESCAPE := 8000003
const SKILL_CAPTURE := 8000004
const SKILL_SWITCH_PET := 8000005
const SKILL_ITEM := 8000006
const SKILL_EQUIPMENT := 8000007
const SKILL_STANDBY := 8100000
const SKILL_GUARD_BREAK := 8100003
const UI_INVALID_SOUND_ID := 202
const UI_MAIN_BUTTON_SOUND_ID := 217
const UI_SELECTION_SOUND_ID := UI_MAIN_BUTTON_SOUND_ID
const EARTH_ROUND_INITIATOR_START := Vector2(-106.0, 8.0)
const EARTH_ROUND_DEFENDER_START := Vector2(746.0, 472.0)
# 自动战斗模拟手动按敌方阵型逐个点选: 每排均从屏幕右上到左下, 前排5-9优先于后排0-4.
# 这里只决定请求的初始目标; 请求不携带自动标记, 执行时目标失效仍由服务端按手动规则随机改选.
const AUTO_ENEMY_TARGET_POSITION_PRIORITY: Array[int] = [9, 7, 5, 6, 8, 4, 2, 0, 1, 3]
const CAST_HEAL_LARGE_SKILL_IDS := [9000059, 9000114, 9000123, 9000166, 9000180, 9000208, 9000045]
const CAST_HEAL_MEDIUM_SKILL_IDS := [9000044]
const CAST_CLEANSE_SKILL_IDS := [9000036, 9000160, 9000240, 9000241, 9000047]
const CAST_ELEMENT_REVERSE_SKILL_IDS := [9000031, 9000077, 9000234]
const CAST_REACTION_SKILL_IDS := [9000235, 9000236, 9000237]
const CAST_VARIABLE_RESULT_SKILL_IDS := [9000026, 9000028]
const DIRECT_KNOCKBACK_SOUND := preload("res://assets/audio/sfx/sap_11.wav")
const BOUNCE_KNOCKBACK_SOUND := preload("res://assets/audio/sfx/sae_16.wav")
const KNOCKDOWN_STAR_SOUND := preload("res://assets/audio/sfx/sap_06.wav")
const ORIGINAL_HIT_REACTION_SOUND := preload("res://assets/audio/sfx/sap_08.wav")
const DIRECT_KNOCKBACK_SOUND_ID := 11
const BOUNCE_KNOCKBACK_SOUND_ID := 66
const KNOCKDOWN_STAR_SOUND_ID := 6
const ORIGINAL_HIT_REACTION_SOUND_ID := 8
const PET_RECALL_PROMPT_EFFECT_ID := 8809
const PET_DEPLOY_PROMPT_EFFECT_ID := 8810
const PET_SWITCH_SOUND_ID := 216

enum DeathPresentation {
    NONE,
    KNOCKDOWN,
    DIRECT_KNOCKBACK,
    BOUNCE_KNOCKBACK,
}

@onready var unit_root: Node2D = $UnitRoot

var battle_start = null
var character_slot_index := -1
var character_uuid := 0
var battle_id := ""
var current_round := 0
var round_deadline_ticks_ms := 0
var battle_settlement = null
var capture_success_music_active := false

var player_character_unit = null
var player_pet_unit = null
var enemy_units: Array = []
var combat_units := []
var unit_view_by_token: Dictionary = {}
var unit_state_by_token: Dictionary = {}
var character_submitted := false
var pet_submitted := false
var character_action_pending := false
var pet_action_pending := false
var round_default_submission_attempted := false
var result_animation_playing := false
var presentation_active := false
var status_bars_phase_visible := false
var pending_round_results: Array = []
var camp_entrance_generation := 0
# 标签切换或新战斗准备时只需停止当前Tween, 不再维护逐帧移动状态.
var camp_entrance_tween: Tween = null
var action_log_lines: Array[String] = []
var combat_number_displays: Array[CombatNumberDisplay] = []
var bow_projectiles: Array[CombatBowProjectile] = []
var boomerang_projectiles: Array[CombatBoomerangProjectile] = []
var throwing_stone_projectiles: Array[CombatThrowingStoneProjectile] = []
var throwing_axe_projectiles: Array[CombatThrowingAxeProjectile] = []
var effect_controller: CombatEffectController
var warned_unsupported_status_ids: Dictionary[int, bool] = {}
var status_effect_id_override_by_status: Dictionary[int, int] = {}
# 原版声音冷却按音效ID独立记录, 命中、动作和击飞声音共同使用同一份战斗内状态.
var _original_sound_cooldown_until_msec_by_id: Dictionary[int, int] = {}
# 调试模式显示最近一次普通近战接近动作最终停下的实际锚点.
var debug_attack_points: Array[Vector2] = []
# 当前行动者只影响对方阵营的空闲单位. 32方向状态跨反击和合击成员切换保留,
# 整条近战动作结束后统一清理.
var action_focus_source_token := ""
var action_focus_source_view: Dictionary = {}
var action_focus_observer_state_by_token: Dictionary = {}
var action_focus_elapsed_seconds := 0.0

var round_label: Label
var round_countdown_display: CombatNumberDisplay
var displayed_round_countdown_seconds := -1
var action_panel
var remembered_character_action := "attack"
var manual_target_actor := ""
var manual_target_skill_id := 0
var manual_target_item_id := 0
var manual_target_return_mode := ""
var manual_target_action := ""
var manual_target_action_text := ""
var hovered_target_token := ""
var target_hover_breath_elapsed_seconds := 0.0

func prepare_combat(slot_index: int, target_character_uuid: int, start_snapshot) -> void:
    assert(slot_index >= 0, "战斗角色槽位下标无效: %d." % slot_index)
    assert(target_character_uuid > 0, "战斗角色 UUID 无效: %d." % target_character_uuid)
    assert(start_snapshot != null, "开战快照不能为空.")
    cancel_camp_entrance()
    _set_status_bars_phase_visible(false)
    debug_attack_points.clear()
    _queue_main_window_debug_redraw()
    _clear_units()
    _ensure_ui()
    _ensure_effect_controller()

    battle_start = start_snapshot
    character_slot_index = slot_index
    character_uuid = target_character_uuid
    battle_id = battle_start.get_battle_id()
    current_round = 1
    round_deadline_ticks_ms = 0
    battle_settlement = null
    capture_success_music_active = false
    player_character_unit = null
    player_pet_unit = null
    enemy_units.clear()
    unit_view_by_token.clear()
    unit_state_by_token.clear()
    character_submitted = false
    pet_submitted = false
    character_action_pending = false
    pet_action_pending = false
    remembered_character_action = "attack"
    round_default_submission_attempted = false
    result_animation_playing = false
    presentation_active = false
    pending_round_results.clear()
    action_log_lines.clear()
    warned_unsupported_status_ids.clear()
    status_effect_id_override_by_status.clear()
    _original_sound_cooldown_until_msec_by_id.clear()

    var unit_list: Array = battle_start.get_unit_list()
    assert(not unit_list.is_empty(), "开战快照没有可见单位: battle_id=%s" % str(battle_id))
    for unit_snapshot in unit_list:
        assert(unit_snapshot != null, "开战快照包含空单位.")
        _collect_combat_unit(unit_snapshot)
        _spawn_combat_unit(unit_snapshot)
        _initialize_unit_state(unit_snapshot)

    if player_character_unit != null:
        var player_camp := int(player_character_unit.get_camp())
        for unit_snapshot in unit_list:
            if int(unit_snapshot.get_camp()) != player_camp:
                enemy_units.append(unit_snapshot)
    _create_unit_status_bars(unit_list)

    var debug_context := ""
    if player_character_unit == null or enemy_units.is_empty():
        var debug_unit_list: Array[String] = []
        for unit_snapshot in unit_list:
            var unit_key = unit_snapshot.get_key()
            debug_unit_list.append(
                "camp=%d character_id=%d pet_id=%d key=%d:%d:%d" % [
                    int(unit_snapshot.get_camp()),
                    int(unit_snapshot.get_character_id()),
                    int(unit_snapshot.get_pet_id()),
                    int(unit_key.get_aid()) if unit_key != null else 0,
                    int(unit_key.get_character_uuid()) if unit_key != null else 0,
                    int(unit_key.get_pet_uuid()) if unit_key != null else 0,
                ]
            )
        debug_context = "routed_character_uuid=%d record_aid=%d units=[%s]" % [
            character_uuid,
            int(GRecord.account_record.get_aid()),
            "; ".join(debug_unit_list),
        ]
        push_warning("[DEBUG-combat-start] %s" % debug_context)

    assert(player_character_unit != null, "开战快照缺少玩家角色单位. %s" % debug_context)
    assert(not enemy_units.is_empty(), "开战快照缺少敌方单位. %s" % debug_context)
    _append_action_log("战斗开始.")
    round_deadline_ticks_ms = Time.get_ticks_msec() + CLIENT_ROUND_DURATION_MS
    _update_round_ui()
    round_label.visible = false
    round_countdown_display.visible = false
    _clear_manual_target_selection()
    if action_panel != null and is_instance_valid(action_panel):
        action_panel.hide_panel(false)
    set_process(false)
    queue_redraw()

# 后台角色或转场失败时直接把全部单位放回站位, 再开放回合处理.
func activate_prepared_combat_without_entrance() -> void:
    cancel_camp_entrance()
    activate_prepared_combat()

# 当前可见角色在截图转场结束后, 双方从最终站位的右下/左上各偏移300px.
# 入场只播放一次配置 FPS 的 Walk, 再以300px/s的60Hz物理Tween同步移动到最终站位.
func play_camp_entrance() -> bool:
    if presentation_active:
        return true

    _set_status_bars_phase_visible(false)
    cancel_camp_entrance()
    var generation := camp_entrance_generation
    var moving_units: Array[Dictionary] = []
    for token in unit_view_by_token.keys():
        var unit_view_value = unit_view_by_token[token]
        if not (unit_view_value is Dictionary):
            continue
        var unit_view := unit_view_value as Dictionary
        var player := _frame_player_from_view(unit_view)
        if player == null:
            continue

        var home_anchor := _home_anchor(unit_view)
        var camp := int(unit_view.get("camp", GPB.CombatCamp.CombatCamp_Defender))
        var entrance_offset := GCombatFormation.CAMP_ENTRANCE_OFFSET
        if camp == GPB.CombatCamp.CombatCamp_Defender:
            entrance_offset = -GCombatFormation.CAMP_ENTRANCE_OFFSET
        var start_anchor := home_anchor + entrance_offset
        _set_view_anchor(unit_view, start_anchor)
        player.visible = true
        var visible_direction := _direction_between(
            start_anchor,
            home_anchor,
            int(unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )
        _play_unit_walk(unit_view, visible_direction)
        moving_units.append(
            {
                "view": unit_view,
                "home_anchor": home_anchor,
            }
        )
        # 入场路径可能位于画布外侧, 绘制层级固定使用最终站位, 避免负坐标把防守方压到场景后方.
        player.z_index = int(home_anchor.y)

    if moving_units.is_empty():
        cancel_camp_entrance()
        return false

    var entrance_tween := create_tween()
    camp_entrance_tween = entrance_tween
    entrance_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    entrance_tween.set_parallel(true)
    for moving_unit in moving_units:
        var moving_view := moving_unit["view"] as Dictionary
        var moving_player := _frame_player_from_view(moving_view)
        if moving_player == null:
            continue
        var moving_home_anchor := moving_unit["home_anchor"] as Vector2
        entrance_tween.tween_method(
            Callable(self, "_render_movement_position").bind(moving_player),
            moving_player.position,
            moving_home_anchor,
            _unit_movement_duration(
                moving_player.position,
                moving_home_anchor,
                CAMP_ENTRANCE_MOVEMENT_PIXELS_PER_SECOND
            )
        ).set_trans(Tween.TRANS_LINEAR)

    while entrance_tween.is_running():
        await get_tree().process_frame
        if generation != camp_entrance_generation or not is_inside_tree():
            return false
    camp_entrance_tween = null
    for moving_unit in moving_units:
        _set_view_anchor(moving_unit["view"] as Dictionary, moving_unit["home_anchor"] as Vector2)

    _place_units_at_home()
    return true

func cancel_camp_entrance() -> void:
    camp_entrance_generation += 1
    if camp_entrance_tween != null and camp_entrance_tween.is_valid():
        camp_entrance_tween.kill()
    camp_entrance_tween = null

func activate_prepared_combat() -> void:
    if presentation_active or battle_settlement != null:
        return

    _place_units_at_home()
    presentation_active = true
    _set_status_bars_phase_visible(true)
    round_label.visible = true
    _update_round_ui()
    _update_round_countdown_ui()
    _update_round_countdown_visibility()
    set_process(true)

    if pending_round_results.is_empty():
        if round_deadline_ticks_ms > 0 and Time.get_ticks_msec() >= round_deadline_ticks_ms:
            round_default_submission_attempted = true
            _submit_missing_default_actions()
        else:
            _try_submit_auto_battle_actions()
    _refresh_manual_action_ui(true)
    _try_play_next_round_result()

func _place_units_at_home() -> void:
    for token in unit_view_by_token.keys():
        var unit_view_value = unit_view_by_token[token]
        if not (unit_view_value is Dictionary):
            continue
        var unit_view := unit_view_value as Dictionary
        var player := _frame_player_from_view(unit_view)
        if player == null:
            continue
        var state: Dictionary = unit_state_by_token.get(str(token), {})
        player.visible = not bool(state.get("hidden", false))
        _set_view_anchor(unit_view, _home_anchor(unit_view))
        _play_unit_stand(
            unit_view,
            int(unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )

func _begin_client_round(round_number: int, auto_action_unit_keys: Array = []) -> void:
    current_round = round_number
    round_deadline_ticks_ms = Time.get_ticks_msec() + CLIENT_ROUND_DURATION_MS
    character_submitted = false
    pet_submitted = false
    character_action_pending = false
    pet_action_pending = false
    _clear_manual_target_selection()
    # 战报中的续招列表由服务端决定. 必须先锁定再启动自动战斗, 无动画回合也不能先补交新指令.
    # 蓄力及释放回合统一复用已提交标记跳过宠物选择, 客户端不自行推算剩余回合数.
    for unit_key in auto_action_unit_keys:
        _mark_unit_action_submitted(unit_key)
    round_default_submission_attempted = false
    _update_round_ui()
    _update_round_countdown_ui()
    _set_status_bars_phase_visible(presentation_active)
    if presentation_active:
        round_label.visible = true
        _update_round_countdown_visibility()
        if pending_round_results.is_empty():
            _try_submit_auto_battle_actions()
        _refresh_manual_action_ui(true)
        set_process(true)

func on_combat_round_action_accepted(_battle_id: String, round_number: int, unit_key) -> void:
    if _battle_id != battle_id or round_number != current_round:
        return

    _mark_unit_action_submitted(unit_key)
    var token := _unit_key_token(unit_key)
    if player_character_unit != null and token == _unit_key_token(player_character_unit.get_key()):
        character_action_pending = false
    if player_pet_unit != null and token == _unit_key_token(player_pet_unit.get_key()):
        pet_action_pending = false
    _update_round_countdown_visibility()
    _append_action_log("已提交: %s." % _unit_label_by_key(unit_key))
    _refresh_manual_action_ui(true)

# 普通指令确认和服务端自动续招共用本地输入锁定; 同房间其他角色的单位不会锁定本角色.
func _mark_unit_action_submitted(unit_key) -> void:
    var token := _unit_key_token(unit_key)
    if player_character_unit != null and token == _unit_key_token(player_character_unit.get_key()):
        character_submitted = true
    if player_pet_unit != null and token == _unit_key_token(player_pet_unit.get_key()):
        pet_submitted = true

func apply_round_result(result) -> void:
    if result == null or result.get_battle_id() != battle_id or battle_settlement != null:
        return

    pending_round_results.append(result)
    _try_play_next_round_result()

func _try_play_next_round_result() -> void:
    if not presentation_active or result_animation_playing or battle_settlement != null or pending_round_results.is_empty():
        return
    var result = pending_round_results.pop_front()
    _play_round_result_async(result)

func _play_round_result_async(result) -> void:
    result_animation_playing = true
    _clear_manual_target_selection()
    _refresh_manual_action_ui()
    _set_status_bars_phase_visible(false)
    round_deadline_ticks_ms = 0
    _update_round_countdown_visibility()
    var participant_leave_reason := _result_character_unit_leave_reason(result, character_uuid)
    _apply_detached_unit_leaves_before_round(result)
    _append_round_result(result)

    var event_list: Array = result.get_event_list()
    if event_list.is_empty():
        _apply_result_state_deltas(result)
        _sync_unit_view_alive_from_states()
    else:
        await _play_result_events(result)

    result_animation_playing = false
    if participant_leave_reason != GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Unspecified:
        presentation_active = false
        pending_round_results.clear()
        set_process(false)
        _return_to_game_after_participant_leave()
        return
    if result.has_settlement():
        battle_settlement = result.get_settlement()
        pending_round_results.clear()
        set_process(false)
        if battle_settlement == null or int(battle_settlement.get_battle_result()) == GPB.CombatBattleResult.CombatBattleResult_Unspecified:
            push_error("战斗最终结算缺少有效胜负结果: battle=%s." % battle_id)
            return
        if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window):
            GMainWindow.main_window.play_combat_end_music_for_slot(character_slot_index)
        _return_to_game_after_finish()
        return

    _begin_client_round(int(result.get_round()) + 1, result.get_next_round_auto_action_unit_key_list())
    _try_play_next_round_result()

func try_submit_auto_battle_actions_now() -> void:
    if not presentation_active or battle_settlement != null or current_round <= 0:
        return

    if result_animation_playing:
        return

    _try_submit_auto_battle_actions()

func _process(delta: float) -> void:
    if not presentation_active:
        set_process(false)
        return
    _update_action_focus(delta)
    _update_manual_target_hover()
    _update_target_hover_breath(delta)
    var now_ticks_ms := Time.get_ticks_msec()
    _update_round_countdown_ui(now_ticks_ms)
    if round_deadline_ticks_ms > 0 and now_ticks_ms >= round_deadline_ticks_ms and not round_default_submission_attempted:
        round_default_submission_attempted = true
        _submit_missing_default_actions()

func _set_action_focus_source(source_key, source_view: Dictionary) -> void:
    if source_key == null or source_view.is_empty():
        return
    var source_player := _frame_player_from_view(source_view)
    if source_player == null:
        return
    var source_token := _unit_key_token(source_key)
    if source_token.is_empty():
        return
    source_view["token"] = source_token
    if action_focus_source_token == source_token:
        action_focus_source_view = source_view
        return
    action_focus_source_token = source_token
    action_focus_source_view = source_view
    action_focus_elapsed_seconds = 0.0

func _finish_action_focus_for_source(source_view: Dictionary, restore_default_direction: bool) -> void:
    var source_token := str(source_view.get("token", ""))
    if source_token.is_empty() or source_token != action_focus_source_token:
        return
    _clear_action_focus(restore_default_direction)

func _clear_action_focus(restore_default_direction: bool) -> void:
    if restore_default_direction and not action_focus_source_view.is_empty():
        var source_camp := int(action_focus_source_view.get("camp", GPB.CombatCamp.CombatCamp_Defender))
        for token_value in unit_view_by_token.keys():
            var token := str(token_value)
            var unit_view_value = unit_view_by_token.get(token_value, null)
            if not (unit_view_value is Dictionary):
                continue
            var unit_view := unit_view_value as Dictionary
            if not _action_focus_observer_is_eligible(token, unit_view, source_camp):
                continue
            _play_unit_stand(
                unit_view,
                int(unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
            )
    action_focus_source_token = ""
    action_focus_source_view = {}
    action_focus_observer_state_by_token.clear()
    action_focus_elapsed_seconds = 0.0

func _update_action_focus(delta: float) -> void:
    if action_focus_source_token.is_empty() or action_focus_source_view.is_empty():
        return
    var source_player := _frame_player_from_view(action_focus_source_view)
    if source_player == null:
        _clear_action_focus(false)
        return
    if not source_player.visible:
        _clear_action_focus(false)
        return
    var source_anchor := _live_view_anchor(action_focus_source_view)
    if not _action_focus_source_is_inside_original_bounds(source_anchor):
        return
    action_focus_elapsed_seconds += maxf(0.0, delta)
    if action_focus_elapsed_seconds < ACTION_FOCUS_TURN_SECONDS:
        return
    action_focus_elapsed_seconds = fposmod(
        action_focus_elapsed_seconds,
        ACTION_FOCUS_TURN_SECONDS
    )
    _advance_action_focus_direction(source_anchor)

func _action_focus_source_is_inside_original_bounds(source_anchor: Vector2) -> bool:
    return (
        source_anchor.x > ACTION_FOCUS_SOURCE_MIN.x
        and source_anchor.x < ACTION_FOCUS_SOURCE_MAX.x
        and source_anchor.y > ACTION_FOCUS_SOURCE_MIN.y
        and source_anchor.y < ACTION_FOCUS_SOURCE_MAX.y
    )

func _advance_action_focus_direction(source_anchor: Vector2) -> void:
    var source_camp := int(action_focus_source_view.get("camp", GPB.CombatCamp.CombatCamp_Defender))
    for token_value in unit_view_by_token.keys():
        var token := str(token_value)
        var unit_view_value = unit_view_by_token[token_value]
        if not (unit_view_value is Dictionary):
            continue
        var unit_view := unit_view_value as Dictionary
        if not _action_focus_observer_is_eligible(token, unit_view, source_camp):
            action_focus_observer_state_by_token.erase(token)
            continue
        var observer_anchor := _live_view_anchor(unit_view)
        if observer_anchor.distance_squared_to(source_anchor) <= 0.0001:
            continue
        var direction_state_value = action_focus_observer_state_by_token.get(token, null)
        var direction_state: Dictionary
        if direction_state_value is Dictionary:
            direction_state = direction_state_value as Dictionary
        else:
            var animation_direction := int(unit_view.get(
                "direction",
                unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)
            ))
            var initial_direction_index := GCombatFormation.movement_direction_index_from_animation(
                animation_direction
            )
            direction_state = {
                "current_direction_index": initial_direction_index,
                "displayed_direction_index": initial_direction_index,
            }
            action_focus_observer_state_by_token[token] = direction_state

        var desired_direction_index := GCombatFormation.movement_direction_index(
            observer_anchor,
            source_anchor
        )
        var next_direction_index := GCombatFormation.turn_movement_direction_towards(
            int(direction_state["current_direction_index"]),
            desired_direction_index
        )
        direction_state["current_direction_index"] = next_direction_index
        if not GCombatFormation.should_update_movement_animation_direction(
            int(direction_state["displayed_direction_index"]),
            next_direction_index
        ):
            continue
        direction_state["displayed_direction_index"] = next_direction_index
        var next_animation_direction := GCombatFormation.movement_animation_direction(
            next_direction_index
        )
        if (
            int(unit_view.get("direction", GPB.AssetDirection.AssetDirection_Down))
            == next_animation_direction
        ):
            continue
        _play_unit_stand(unit_view, next_animation_direction)

func _action_focus_observer_is_eligible(
    token: String,
    unit_view: Dictionary,
    source_camp: int
) -> bool:
    if (
        int(unit_view.get("camp", source_camp)) == source_camp
        or not _view_alive(unit_view)
        or not bool(unit_view.get("is_standing", true))
        or bool(unit_view.get("action_focus_blocked", false))
        or bool(unit_view.get("faint_pose_locked", false))
    ):
        return false
    var player := _frame_player_from_view(unit_view)
    if player == null or not player.visible:
        return false
    var unit_state_value = unit_state_by_token.get(token, null)
    if (
        unit_state_value is Dictionary
        and bool((unit_state_value as Dictionary).get("escaped", false))
    ):
        return false
    return (
        effect_controller == null
        or not is_instance_valid(effect_controller)
        or not effect_controller.has_status(token, 4)
    )

func clear_combat() -> void:
    cancel_camp_entrance()
    presentation_active = false
    _set_status_bars_phase_visible(false)
    pending_round_results.clear()
    debug_attack_points.clear()
    _queue_main_window_debug_redraw()
    _clear_units()
    character_action_pending = false
    pet_action_pending = false
    _clear_manual_target_selection()
    if action_panel != null and is_instance_valid(action_panel):
        action_panel.hide_panel(false)
    set_process(false)
    queue_redraw()

func _ensure_effect_controller() -> void:
    if effect_controller != null and is_instance_valid(effect_controller):
        return
    var root := unit_root
    if root == null:
        root = get_node_or_null("UnitRoot") as Node2D
    assert(root != null, "战斗场景缺少 UnitRoot, 无法挂载战斗特效.")
    if root == null:
        return
    effect_controller = CombatEffectController.new()
    effect_controller.name = "CombatEffectController"
    effect_controller.sound_requested.connect(_play_status_sound)
    root.add_child(effect_controller)

func _spawn_combat_unit(unit_snapshot) -> void:
    var position_index := int(unit_snapshot.get_position())
    assert(position_index >= 0 and position_index < GPB.CombatCampPosition.CombatCampPosition_Count, "战斗单位站位越界: %d" % position_index)
    var key = unit_snapshot.get_key()
    assert(key != null, "战斗单位缺少 key.")

    var token := _unit_key_token(key)
    var camp := int(unit_snapshot.get_camp())
    var direction := _default_direction_for_camp(camp)

    var character_id := int(unit_snapshot.get_character_id())
    var pet_id := int(unit_snapshot.get_pet_id())
    assert(character_id != 0 or pet_id != 0, "战斗单位 character_id 和 pet_id 不能同时为空.")

    var unit_id := pet_id
    if unit_id == 0:
        unit_id = character_id
    assert(Share.is_pet_id(unit_id) or Share.is_character_id(unit_id), "战斗单位 ID 不在已知配置范围内: id=%d" % unit_id)

    var target_anchor_position: Vector2 = GCombatFormation.position_for(camp, position_index)
    var weapon_type := _combat_unit_weapon_type(unit_snapshot)
    var unit: FramePlayer
    if Share.is_pet_id(unit_id):
        unit = PetFramePlayer.new()
        unit.frame_entered.connect(_on_pet_walk_frame_entered.bind(unit))
    else:
        unit = CharacterFramePlayer.new()
    unit.name = "camp_%d_%d_%d" % [camp, unit_id, position_index]
    unit_root.add_child(unit)

    if unit is PetFramePlayer:
        (unit as PetFramePlayer).play_pet(unit_id, direction, GPB.PetAction.PetAction_Stand, target_anchor_position)
    else:
        (unit as CharacterFramePlayer).play_character(
            unit_id,
            weapon_type,
            direction,
            GPB.CharacterAction.CharacterAction_Stand,
            target_anchor_position
        )

    unit.z_index = GCombatFormation.z_index_for(camp, position_index)
    unit.visible = false
    combat_units.append(unit)
    unit_view_by_token[token] = {
        "player": unit,
        "token": token,
        "unit_id": unit_id,
        "is_pet": Share.is_pet_id(unit_id),
        "weapon_type": weapon_type,
        "camp": camp,
        "position_index": position_index,
        "home_anchor": target_anchor_position,
        "current_anchor": target_anchor_position,
        "default_direction": direction,
        "direction": direction,
        "is_standing": true,
        "action_focus_blocked": false,
        "alive": true,
        "faint_pose_locked": false,
        "hit_shake_offset": Vector2.ZERO,
        "attack_reaction_revision": 0,
    }

func _combat_unit_weapon_type(unit_snapshot) -> int:
    if unit_snapshot == null or int(unit_snapshot.get_character_id()) == 0:
        return GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
    # 服务端入场快照是角色敌人和玩家角色的权威武器类型; 角色敌人没有equipment.
    var snapshot_weapon_type := int(unit_snapshot.get_weapon_type())
    if snapshot_weapon_type > GPB.CharacterWeaponType.CharacterWeaponType_Unspecified \
        and snapshot_weapon_type < GPB.CharacterWeaponType.CharacterWeaponType_Max:
        return snapshot_weapon_type
    # 兼容尚未携带weapon_type的旧战斗快照, 仅玩家角色可从装备派生.
    var equipment = unit_snapshot.get_equipment()
    if equipment == null or equipment.get_weapon() == null:
        return GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
    var weapon_record = equipment.get_weapon()
    var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(weapon_record.get_asset_id()))
    if item_entry == null or not item_entry.is_weapon():
        push_error("战斗单位武器配置不存在: item=%d." % int(weapon_record.get_asset_id()))
        return GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
    return int(item_entry.weapon_type)

func _clear_units() -> void:
    _clear_action_focus(false)
    if effect_controller != null and is_instance_valid(effect_controller):
        effect_controller.clear_all()
    for projectile in bow_projectiles:
        if is_instance_valid(projectile):
            projectile.queue_free()
    bow_projectiles.clear()
    for projectile in boomerang_projectiles:
        if is_instance_valid(projectile):
            projectile.queue_free()
    boomerang_projectiles.clear()
    for projectile in throwing_stone_projectiles:
        if is_instance_valid(projectile):
            projectile.queue_free()
    throwing_stone_projectiles.clear()
    for projectile in throwing_axe_projectiles:
        if is_instance_valid(projectile):
            projectile.queue_free()
    throwing_axe_projectiles.clear()
    for display in combat_number_displays:
        if is_instance_valid(display):
            display.queue_free()
    combat_number_displays.clear()
    for unit in combat_units:
        if is_instance_valid(unit):
            unit.queue_free()
    combat_units.clear()
    unit_view_by_token.clear()

func _collect_combat_unit(unit_snapshot) -> void:
    var key = unit_snapshot.get_key()
    if key == null:
        return

    if int(key.get_aid()) != int(GRecord.account_record.get_aid()) or int(key.get_character_uuid()) != character_uuid:
        return

    if int(key.get_pet_uuid()) == 0:
        player_character_unit = unit_snapshot
    else:
        player_pet_unit = unit_snapshot

func _initialize_unit_state(unit_snapshot) -> void:
    var key = unit_snapshot.get_key()
    var attribute = unit_snapshot.get_attribute()
    if key == null or attribute == null:
        return
    var hp := int(attribute.get_hp())
    var mp := int(attribute.get_max_mp())
    unit_state_by_token[_unit_key_token(key)] = {
        "hp": hp,
        # 当前服务端按满状态创建战斗运行态, 所以开战HP同时是本场最大HP.
        # 将来支持非满HP入场时, 必须由协议明确下发max_hp, 不能在客户端猜测.
        "max_hp": hp,
        "mp": mp,
        "max_mp": mp,
        "alive": hp > 0,
        "escaped": false,
        "left": false,
        "hidden": false,
    }

func _create_unit_status_bars(unit_list: Array) -> void:
    if player_character_unit == null or player_character_unit.get_key() == null:
        return

    var assets_config := ConfigManager.get_shared().assets

    var player_camp := int(player_character_unit.get_camp())
    var local_character_token := _unit_key_token(player_character_unit.get_key())
    var local_pet_token := ""
    if player_pet_unit != null and player_pet_unit.get_key() != null:
        local_pet_token = _unit_key_token(player_pet_unit.get_key())

    for unit_snapshot in unit_list:
        if unit_snapshot == null \
            or int(unit_snapshot.get_camp()) != player_camp \
            or unit_snapshot.get_key() == null:
            continue
        var token := _unit_key_token(unit_snapshot.get_key())
        var unit_view: Dictionary = unit_view_by_token.get(token, {})
        var state: Dictionary = unit_state_by_token.get(token, {})
        var unit_player := _frame_player_from_view(unit_view)
        if unit_player == null or int(state.get("max_hp", 0)) <= 0:
            continue

        var status_frame_id := CombatStatusBar.ALLY_FRAME_ID
        var shows_mp := false
        if token == local_character_token:
            status_frame_id = CombatStatusBar.LOCAL_CHARACTER_FRAME_ID
            shows_mp = true
        elif token == local_pet_token:
            status_frame_id = CombatStatusBar.LOCAL_PET_FRAME_ID

        var frame_table := assets_config.get_common_frame_table(status_frame_id)
        assert(frame_table != null, "战斗状态条帧不存在: %d." % status_frame_id)
        if frame_table == null:
            continue

        var status_bar := CombatStatusBar.new()
        status_bar.name = "StatusBar"
        status_bar.position = CombatStatusBar.UNIT_ANCHOR_OFFSET
        status_bar.z_index = 1
        unit_player.add_child(status_bar)
        if not status_bar.configure(frame_table, status_frame_id, shows_mp):
            status_bar.queue_free()
            continue
        status_bar.set_phase_visible(status_bars_phase_visible)
        unit_view["status_bar"] = status_bar
        unit_view_by_token[token] = unit_view
        _refresh_unit_status_bar(token)

func _refresh_unit_status_bar(token: String) -> void:
    var unit_view: Dictionary = unit_view_by_token.get(token, {})
    var state: Dictionary = unit_state_by_token.get(token, {})
    var status_bar = unit_view.get("status_bar", null)
    if not (status_bar is CombatStatusBar) or state.is_empty():
        return
    (status_bar as CombatStatusBar).set_values(
        int(state.get("hp", 0)),
        int(state.get("max_hp", 0)),
        int(state.get("mp", 0)),
        int(state.get("max_mp", 0))
    )

func _set_status_bars_phase_visible(should_be_visible: bool) -> void:
    status_bars_phase_visible = should_be_visible
    for token in unit_view_by_token.keys():
        var unit_view_value = unit_view_by_token[token]
        if not (unit_view_value is Dictionary):
            continue
        var unit_view := unit_view_value as Dictionary
        var status_bar = unit_view.get("status_bar", null)
        if status_bar is CombatStatusBar:
            var state: Dictionary = unit_state_by_token.get(str(token), {})
            (status_bar as CombatStatusBar).set_phase_visible(should_be_visible and not bool(state.get("hidden", false)))

func _ensure_ui() -> void:
    if round_label != null and is_instance_valid(round_label) \
        and round_countdown_display != null and is_instance_valid(round_countdown_display) \
        and action_panel != null and is_instance_valid(action_panel):
        return

    if round_label == null or not is_instance_valid(round_label):
        round_label = Label.new()
        round_label.name = "RoundLabel"
        round_label.text = "第 0 回合"
        round_label.position = Vector2(0.0, 16.0)
        round_label.size = Vector2(ORIGINAL_BATTLE_VIEWPORT_RECT.size.x, round_label.get_combined_minimum_size().y)
        round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        round_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(round_label)

    if round_countdown_display == null or not is_instance_valid(round_countdown_display):
        var config_entry := GCfgMgr.common_sprite_config.get_by_id(ROUND_COUNTDOWN_SPRITE_ID)
        assert(config_entry != null, "回合倒计时数字配置不存在: sprite=%d." % ROUND_COUNTDOWN_SPRITE_ID)
        round_countdown_display = CombatNumberDisplay.new()
        round_countdown_display.name = "RoundCountdownDisplay"
        if config_entry == null or not round_countdown_display.configure(config_entry, 0):
            round_countdown_display.free()
            round_countdown_display = null
            return
        round_countdown_display.position = Vector2(
            ORIGINAL_BATTLE_VIEWPORT_RECT.size.x * 0.5,
            round_label.position.y + round_label.size.y + ROUND_COUNTDOWN_GAP_PIXELS + round_countdown_display.content_size.y
        )
        round_countdown_display.z_index = ROUND_COUNTDOWN_Z_INDEX
        round_countdown_display.visible = false
        add_child(round_countdown_display)
        displayed_round_countdown_seconds = 0

    if action_panel == null or not is_instance_valid(action_panel):
        action_panel = CombatActionPanelScript.new()
        action_panel.name = "CombatActionPanel"
        action_panel.action_selected.connect(_on_manual_action_selected)
        action_panel.main_button_clicked.connect(_on_manual_main_button_clicked)
        action_panel.skill_selected.connect(_on_manual_skill_selected)
        action_panel.invalid_selection.connect(_on_manual_invalid_selection)
        action_panel.item_selected.connect(_on_manual_item_selected)
        action_panel.equipment_selected.connect(_on_manual_equipment_selected)
        action_panel.pet_switch_selected.connect(_on_manual_pet_switch_selected)
        action_panel.canceled.connect(_cancel_manual_selection)
        action_panel.hide_completed.connect(_on_action_panel_hide_completed)
        add_child(action_panel)
        if not action_panel.configure(ConfigManager.get_shared().assets):
            action_panel.queue_free()
            action_panel = null

func _update_round_ui() -> void:
    round_label.text = "第 %d 回合" % current_round

# 倒计时向上取整, 让每个整数完整显示一秒; 截止时显示0并触发现有默认动作流程.
func _round_countdown_seconds(now_ticks_ms: int) -> int:
    if round_deadline_ticks_ms <= 0:
        return 0
    var remaining_milliseconds := maxi(round_deadline_ticks_ms - now_ticks_ms, 0)
    return ceili(float(remaining_milliseconds) / 1000.0)

func _update_round_countdown_ui(now_ticks_ms: int = Time.get_ticks_msec()) -> void:
    if round_countdown_display == null or not is_instance_valid(round_countdown_display):
        return
    var remaining_seconds := _round_countdown_seconds(now_ticks_ms)
    if displayed_round_countdown_seconds == remaining_seconds:
        return
    var config_entry := GCfgMgr.common_sprite_config.get_by_id(ROUND_COUNTDOWN_SPRITE_ID)
    assert(config_entry != null, "回合倒计时数字配置不存在: sprite=%d." % ROUND_COUNTDOWN_SPRITE_ID)
    if config_entry == null or not round_countdown_display.configure(config_entry, remaining_seconds):
        return
    displayed_round_countdown_seconds = remaining_seconds

func _update_round_countdown_visibility() -> void:
    if round_countdown_display == null or not is_instance_valid(round_countdown_display):
        return
    round_countdown_display.visible = presentation_active \
        and not result_animation_playing \
        and battle_settlement == null \
        and _has_pending_local_round_action()

func _has_pending_local_round_action() -> bool:
    if not character_submitted and player_character_unit != null and _unit_alive(player_character_unit.get_key()):
        return true
    return not pet_submitted and player_pet_unit != null and _unit_alive(player_pet_unit.get_key())

func _try_submit_auto_battle_actions() -> void:
    var character_settings := _auto_battle_character_settings()
    if character_settings.is_empty():
        return

    if not character_submitted and not character_action_pending:
        _try_submit_auto_character_action(character_settings)

    if not pet_submitted and not pet_action_pending:
        _try_submit_auto_pet_action(character_settings)

func _auto_battle_character_settings() -> Dictionary:
    if not GTray.is_auto_combat_enabled(character_uuid):
        return {}
    return GTrayConfig.get_character_battle_setting(character_uuid)

func _try_submit_auto_character_action(character_settings: Dictionary) -> void:
    if _try_submit_auto_low_hp_spirit(character_settings):
        character_action_pending = true
        _append_action_log("自动战斗: 已按贫血设置提交治疗精灵.")
        return
    var action_text := _auto_character_action_text(character_settings)
    var submitted := false
    match action_text:
        "攻击":
            submitted = _submit_character_skill_action(SKILL_ATTACK)
        "防御":
            submitted = _submit_character_skill_action(SKILL_DEFENSE)
        "捕获":
            submitted = _submit_character_skill_action(SKILL_CAPTURE)
        "逃跑":
            # 自动战斗直接复用统一的角色技能提交入口, 保证生成标准CombatRoundActionReq.
            # 客户端不根据角色等级、运气或失败次数决定是否允许逃跑, 这些都是服务端权威结算输入.
            submitted = _submit_character_skill_action(SKILL_ESCAPE)
        "使用魔法", "使用精灵":
            var spirit_key := "first_spirit_target" if current_round == 1 and bool(character_settings.get("first_action_enabled", false)) else "normal_spirit_target"
            var equipped_skill_id := _equipped_skill_id_for_setting(str(character_settings.get(spirit_key, "武器精灵")))
            if equipped_skill_id > 0:
                submitted = _submit_character_skill_action(equipped_skill_id)
    if submitted:
        character_action_pending = true
        _append_action_log("自动战斗: 已按人物设置提交角色 `%s`." % action_text)
        return
    _append_action_log("自动战斗: 角色动作 `%s` 当前不可提交." % action_text)

func _try_submit_auto_pet_action(character_settings: Dictionary) -> void:
    var skill_text := _auto_pet_skill_text(character_settings)
    var skill_id := _pet_skill_id_from_setting_text(skill_text)
    if not _is_supported_pet_combat_skill(skill_id):
        skill_id = _first_battle_pet_skill_id()
    if not _is_supported_pet_combat_skill(skill_id):
        _append_action_log("自动战斗: 没有可用宠物技能, 未提交.")
        return

    if not _submit_pet_skill_action(skill_id):
        _append_action_log("自动战斗: 宠物技能 `%s` 当前不可提交." % _skill_text(skill_id))
        return

    pet_action_pending = true
    _append_action_log("自动战斗: 已按人物设置提交宠物 `%s`." % _skill_text(skill_id))

func _auto_character_action_text(character_settings: Dictionary) -> String:
    if current_round == 1 and bool(character_settings.get("first_action_enabled", false)):
        return str(character_settings.get("first_action_type", "攻击"))
    return str(character_settings.get("normal_action_type", "攻击"))

func _auto_pet_skill_text(character_settings: Dictionary) -> String:
    if current_round == 1 and bool(character_settings.get("pet_first_action_enabled", false)):
        return str(character_settings.get("pet_first_skill", "1. 无"))
    return str(character_settings.get("pet_normal_skill", "1. 无"))

func _pet_skill_id_from_setting_text(skill_text: String) -> int:
    var dot_index := skill_text.find(".")
    if dot_index < 0:
        return 0
    return int(skill_text.substr(0, dot_index).strip_edges())

func _first_battle_pet_skill_id() -> int:
    if player_pet_unit == null:
        return 0

    for skill_id in player_pet_unit.get_skill_id_list():
        var parsed_skill_id := int(skill_id)
        if _is_supported_pet_combat_skill(parsed_skill_id):
            return parsed_skill_id
    return 0

func _submit_pet_skill_action(skill_id: int) -> bool:
    # 防御是服务端允许的兜底动作, 超时提交时不要求宠物技能栏持有.
    if pet_submitted or player_pet_unit == null or not _unit_alive(player_pet_unit.get_key()) \
            or (skill_id != SKILL_DEFENSE and not _pet_has_skill(skill_id)):
        return false

    var target_unit = null
    if skill_id in [SKILL_STANDBY, SKILL_DEFENSE] or _is_no_guard_skill(skill_id):
        pass
    elif _is_abduct_skill(skill_id):
        target_unit = _first_alive_abduct_enemy_key()
        if target_unit == null:
            return false
    elif skill_id in [SKILL_ATTACK, SKILL_GUARD_BREAK] or _is_continuation_attack_skill(skill_id) or _is_mighty_attack_skill(skill_id) or _is_poison_attack_skill(skill_id) or _is_deep_poison_attack_skill(skill_id) or _is_stone_attack_skill(skill_id) or _is_confusion_attack_skill(skill_id) or _is_drunk_attack_skill(skill_id) or _is_sleep_attack_skill(skill_id) or _is_charge_attack_skill(skill_id) or _is_earth_round_skill(skill_id) or _is_guardian_skill(skill_id) or _is_power_balance_skill(skill_id) or _is_show_mercy_skill(skill_id):
        target_unit = _first_alive_enemy_key()
        if target_unit == null:
            return false
    else:
        return false
    if not GTray.send_combat_round_action(
        character_uuid,
        battle_id,
        current_round,
        player_pet_unit.get_key(),
        skill_id,
        target_unit
    ):
        return false
    return true

# 手动入口必须保留玩家实际点选的目标. 自动入口继续通过上面的函数选择原有首目标,
# 两条路径最终发送相同 CombatRoundActionReq, 不改变协议和服务端结算.
func _submit_manual_pet_skill_action(skill_id: int, target_unit = null) -> bool:
    if pet_action_pending or pet_submitted or player_pet_unit == null \
        or not _unit_alive(player_pet_unit.get_key()) or not _pet_has_skill(skill_id):
        return false
    if skill_id in [SKILL_STANDBY, SKILL_DEFENSE] or _is_no_guard_skill(skill_id):
        if target_unit != null:
            return false
    elif _is_abduct_skill(skill_id):
        if not _is_alive_abduct_enemy_key(target_unit):
            return false
    elif _pet_skill_requires_target(skill_id):
        if not _is_alive_enemy_key(target_unit):
            return false
    else:
        return false
    if not GTray.send_combat_round_action(
        character_uuid,
        battle_id,
        current_round,
        player_pet_unit.get_key(),
        skill_id,
        target_unit
    ):
        return false
    pet_action_pending = true
    return true

func _submit_character_skill_action(skill_id: int, preferred_target = null) -> bool:
    if character_submitted or player_character_unit == null or not _unit_alive(player_character_unit.get_key()):
        return false

    var target_unit = null
    var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    match skill_id:
        SKILL_ATTACK, SKILL_CAPTURE:
            target_unit = _first_alive_enemy_key()
            if target_unit == null:
                return false
        SKILL_DEFENSE:
            pass
        SKILL_ESCAPE:
            # 逃离技能没有客户端目标. 服务端通过unit_key确定尝试逃跑的角色,
            # 成功时由UnitDeltaList下发escaped状态, UnitLeave明确移除角色和当前战宠.
            pass
        _:
            if skill_entry == null or not _is_character_spirit_skill(skill_entry) or not _character_has_equipped_skill(skill_id):
                return false
            if not skill_entry.status_spirit_kind.is_empty() and skill_entry.target_scope == "singleOpponent":
                target_unit = _first_alive_enemy_key()
                if target_unit == null:
                    return false
            elif not skill_entry.status_spirit_kind.is_empty() and skill_entry.target_scope != "opponentCamp":
                return false
            elif not skill_entry.healing_spirit_kind.is_empty():
                match skill_entry.target_scope:
                    "self", "allyCamp": pass
                    "singleAlly":
                        target_unit = preferred_target if _is_alive_ally_key(preferred_target) else _first_alive_ally_key()
                        if target_unit == null:
                            return false
                    _: return false
            elif not skill_entry.status_recovery_kind.is_empty():
                match skill_entry.target_scope:
                    "allyCamp": pass
                    "singleAlly":
                        target_unit = preferred_target if _is_alive_ally_key(preferred_target) else _first_alive_ally_key()
                        if target_unit == null:
                            return false
                    _: return false
    if not GTray.send_combat_round_action(
        character_uuid,
        battle_id,
        current_round,
        player_character_unit.get_key(),
        skill_id,
        target_unit
    ):
        return false
    return true

func _submit_manual_character_skill_action(skill_id: int, target_unit = null) -> bool:
    if character_action_pending or character_submitted or player_character_unit == null \
        or not _unit_alive(player_character_unit.get_key()):
        return false

    var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    match skill_id:
        SKILL_ATTACK, SKILL_CAPTURE:
            if not _is_alive_enemy_key(target_unit):
                return false
        SKILL_DEFENSE, SKILL_ESCAPE:
            if target_unit != null:
                return false
        _:
            if skill_entry == null or not _is_character_spirit_skill(skill_entry) \
                or not _character_has_equipped_skill(skill_id):
                return false
            if _current_character_mp() < skill_entry.mp_cost:
                return false
            if skill_entry.target_scope == "singleOpponent":
                if not _is_alive_enemy_key(target_unit):
                    return false
            elif skill_entry.target_scope == "singleAlly":
                if not _is_alive_ally_key(target_unit):
                    return false
            elif skill_entry.target_scope in ["opponentCamp", "self", "allyCamp"]:
                if target_unit != null:
                    return false
            else:
                return false
    if not GTray.send_combat_round_action(
        character_uuid,
        battle_id,
        current_round,
        player_character_unit.get_key(),
        skill_id,
        target_unit
    ):
        return false
    character_action_pending = true
    match skill_id:
        SKILL_ATTACK:
            remembered_character_action = "attack"
        SKILL_CAPTURE:
            remembered_character_action = "capture"
        SKILL_DEFENSE, SKILL_ESCAPE:
            remembered_character_action = ""
        _:
            remembered_character_action = "spell"
    return true

func _pet_skill_requires_target(skill_id: int) -> bool:
    return skill_id in [SKILL_ATTACK, SKILL_GUARD_BREAK] \
        or _is_continuation_attack_skill(skill_id) \
        or _is_mighty_attack_skill(skill_id) \
        or _is_poison_attack_skill(skill_id) \
        or _is_stone_attack_skill(skill_id) \
        or _is_confusion_attack_skill(skill_id) \
        or _is_drunk_attack_skill(skill_id) \
        or _is_sleep_attack_skill(skill_id) \
        or _is_deep_poison_attack_skill(skill_id) \
        or _is_charge_attack_skill(skill_id) \
        or _is_earth_round_skill(skill_id) \
        or _is_guardian_skill(skill_id) \
        or _is_power_balance_skill(skill_id) \
        or _is_show_mercy_skill(skill_id) \
        or _is_abduct_skill(skill_id)

func _is_alive_enemy_key(unit_key) -> bool:
    if unit_key == null or not _unit_alive(unit_key):
        return false
    var state: Dictionary = unit_state_by_token.get(_unit_key_token(unit_key), {})
    if bool(state.get("hidden", false)):
        return false
    var target_token := _unit_key_token(unit_key)
    for enemy_unit in enemy_units:
        if enemy_unit != null and _unit_key_token(enemy_unit.get_key()) == target_token:
            return true
    return false

func _is_alive_ally_key(unit_key) -> bool:
    if unit_key == null or player_character_unit == null or not _unit_alive(unit_key):
        return false
    var target_view := _unit_view_by_key(unit_key)
    return not target_view.is_empty() and int(target_view.get("camp", -1)) == int(player_character_unit.get_camp())

func _is_dead_ally_key(unit_key) -> bool:
    if unit_key == null or player_character_unit == null or _unit_alive(unit_key):
        return false
    var target_view := _unit_view_by_key(unit_key)
    return not target_view.is_empty() and int(target_view.get("camp", -1)) == int(player_character_unit.get_camp())

func _first_alive_ally_key():
    if battle_start == null or player_character_unit == null:
        return null
    for unit in battle_start.get_unit_list():
        if unit != null and int(unit.get_camp()) == int(player_character_unit.get_camp()) and _unit_alive(unit.get_key()):
            return unit.get_key()
    return null

func _is_character_spirit_skill(entry: ConfigSkill.Entry) -> bool:
    return entry != null and (
        not entry.status_spirit_kind.is_empty()
        or not entry.healing_spirit_kind.is_empty()
        or not entry.status_recovery_kind.is_empty()
    )

func _current_character_mp() -> int:
    if player_character_unit == null or player_character_unit.get_key() == null:
        return 0
    var state: Dictionary = unit_state_by_token.get(_unit_key_token(player_character_unit.get_key()), {})
    return int(state.get("mp", 0))

func _local_character_record():
    if GRecord.account_record == null:
        return null
    for character_record in GRecord.account_record.get_character_record_list():
        if character_record != null and character_record.get_base() != null \
            and int(character_record.get_base().get_uuid()) == character_uuid:
            return character_record
    return null

func _carried_pet_slots_full() -> bool:
    var character_record = _local_character_record()
    return character_record != null and character_record.get_pet_record_list().size() \
        >= int(GPB.PetRecordLimit.PetRecordLimit_MaxCarryCount)

func _refresh_manual_action_ui(animate := false) -> void:
    if action_panel == null or not is_instance_valid(action_panel):
        return
    if not presentation_active or result_animation_playing or battle_settlement != null \
        or not pending_round_results.is_empty():
        action_panel.hide_panel(true)
        return
    if not manual_target_actor.is_empty():
        return

    var pet_slots_full := _carried_pet_slots_full()
    action_panel.set_action_disabled(
        "capture",
        pet_slots_full,
        "携带宠物已满" if pet_slots_full else ""
    )
    var has_battle_items := not _character_battle_item_entries().is_empty()
    action_panel.set_action_disabled("item", not has_battle_items, "没有可用的战斗道具" if not has_battle_items else "")

    var character_can_act := player_character_unit != null \
        and _unit_alive(player_character_unit.get_key()) and not character_submitted
    if character_can_act:
        if character_action_pending:
            action_panel.show_locked("人物行动等待确认")
        else:
            _restore_remembered_character_action(animate)
        return

    var pet_can_act := player_pet_unit != null \
        and _unit_alive(player_pet_unit.get_key()) and not pet_submitted
    if pet_can_act:
        if pet_action_pending:
            action_panel.show_locked("战宠行动等待确认")
        elif action_panel.is_sliding_out():
            # 人物操作刚发送成功时先让原面板完整移出. hide_completed会重新刷新,
            # 再从右侧移入宠物技能窗口, 快速服务端响应也不能截断退出动画.
            return
        else:
            _show_current_pet_skills(animate)
        return
    if action_panel.is_sliding_out():
        return
    action_panel.hide_panel(true)

func _on_action_panel_hide_completed() -> void:
    if not presentation_active or result_animation_playing or battle_settlement != null \
        or not pending_round_results.is_empty() or character_action_pending or pet_action_pending:
        return
    if _has_pending_local_round_action():
        _refresh_manual_action_ui(true)

func _show_current_pet_skills(animate := false) -> void:
    if action_panel == null or player_pet_unit == null:
        return
    action_panel.show_pet_skills(
        _pet_skill_slot_entries(),
        animate,
        _unit_label_by_key(player_pet_unit.get_key())
    )

# 每场战斗只恢复上一次成功提交的指令入口, 不恢复具体精灵、道具或目标.
func _restore_remembered_character_action(animate := false) -> void:
    match remembered_character_action:
        "attack":
            action_panel.show_character_main(animate, "attack")
            _begin_manual_target_selection(
                "character", SKILL_ATTACK, CombatActionPanelScript.MODE_CHARACTER_MAIN, "攻击", "attack"
            )
        "spell":
            action_panel.show_character_skills(_character_skill_entries(), animate)
        "item":
            # 原版维持道具窗口, 即使本回合已经没有可用道具.
            action_panel.show_character_items(_character_battle_item_entries(), animate)
        "capture":
            if _carried_pet_slots_full():
                remembered_character_action = ""
                action_panel.show_character_main(animate)
            else:
                action_panel.show_character_main(animate, "capture")
                _begin_manual_target_selection(
                    "character", SKILL_CAPTURE, CombatActionPanelScript.MODE_CHARACTER_MAIN, "捕捉", "capture"
                )
        _:
            action_panel.show_character_main(animate)

func _character_skill_entries() -> Array:
    var entries: Array = []
    var current_mp := _current_character_mp()
    for source in _equipped_character_skill_sources():
        var skill_id := int(source.get("skill_id", 0))
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
        if skill_entry == null or not _is_character_spirit_skill(skill_entry):
            continue
        var item_entry: ConfigItem.Entry = source.get("item_entry", null) as ConfigItem.Entry
        var enough_mp := current_mp >= skill_entry.mp_cost
        entries.append({
            "skill_id": skill_id,
            "text": skill_entry.name,
            "enabled": enough_mp,
            "tooltip": skill_entry.description if enough_mp else "MP不足",
            "item_texture": item_entry.get_texture() if item_entry != null else null,
            "mp_cost": skill_entry.mp_cost,
            "current_mp": current_mp,
            "description": skill_entry.description,
        })
    return entries

func _character_battle_item_entries() -> Array:
    var entries: Array = []
    var character_record = _local_character_record()
    if character_record == null or character_record.get_item_bag() == null:
        return entries
    var item_count_map: Dictionary = character_record.get_item_bag().get_item_count_map()
    var item_ids: Array = item_count_map.keys()
    item_ids.sort()
    for raw_item_id in item_ids:
        var item_id := int(raw_item_id)
        var count := int(item_count_map.get(raw_item_id, 0))
        var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
        if count <= 0 or entry == null or not entry.is_battle_item():
            continue
        entries.append({
            "kind": "item",
            "item_id": item_id,
            "text": "%s  x%d" % [entry.get_display_name(), count],
            "texture": entry.get_texture(),
            "count": count,
            "enabled": true,
            "tooltip": entry.effect_string,
        })
    var equipment_record_map: Dictionary = character_record.get_item_bag().get_equipment_record_map()
    var equipment_uuids: Array = equipment_record_map.keys()
    equipment_uuids.sort()
    for raw_equipment_uuid in equipment_uuids:
        var equipment_record = equipment_record_map.get(raw_equipment_uuid)
        if equipment_record == null:
            continue
        var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(equipment_record.get_asset_id()))
        var equipment_type := _automatic_battle_equipment_type(item_entry, character_record.get_equipment())
        if item_entry == null or equipment_type == 0:
            continue
        entries.append({
            "kind": "equipment",
            "equipment_uuid": int(equipment_record.get_uuid()),
            "equipment_type": equipment_type,
            "texture": item_entry.get_texture(),
            "count": "",
            "enabled": true,
            "tooltip": "%s\n更换装备" % item_entry.get_display_name(),
        })
    return entries

func _automatic_battle_equipment_type(entry: ConfigItem.Entry, equipment) -> int:
    if entry == null or equipment == null:
        return 0
    for equipment_type in [
        GPB.EquipmentType.EquipmentType_Weapon,
        GPB.EquipmentType.EquipmentType_Chest,
        GPB.EquipmentType.EquipmentType_Helmet,
        GPB.EquipmentType.EquipmentType_Shield,
        GPB.EquipmentType.EquipmentType_Belt,
        GPB.EquipmentType.EquipmentType_Boots,
    ]:
        if entry.matches_equipment_type(equipment_type):
            return equipment_type
    if not entry.is_accessory():
        return 0
    var slots := [GPB.EquipmentType.EquipmentType_Accessory1, GPB.EquipmentType.EquipmentType_Accessory2]
    var records := [equipment.get_accessory1(), equipment.get_accessory2()]
    for index in range(records.size()):
        var equipped = records[index]
        if equipped == null:
            continue
        var equipped_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(equipped.get_asset_id()))
        if equipped_entry != null and equipped_entry.accessory_type == entry.accessory_type:
            return slots[index]
    for index in range(records.size()):
        if records[index] == null:
            return slots[index]
    return GPB.EquipmentType.EquipmentType_Accessory1

func _pet_skill_slot_entries() -> Array:
    var entries: Array = []
    var skill_ids: Array = player_pet_unit.get_skill_id_list() if player_pet_unit != null else []
    for slot_index in range(7):
        var skill_id := int(skill_ids[slot_index]) if slot_index < skill_ids.size() else 0
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id) if skill_id > 0 else null
        var supported := skill_id > 0 and skill_entry != null and _is_supported_pet_combat_skill(skill_id)
        var text := "%d. 空槽" % (slot_index + 1)
        var tooltip := "空槽"
        if skill_id > 0:
            text = "%d. %s" % [slot_index + 1, skill_entry.name if skill_entry != null else "未知技能 %d" % skill_id]
            tooltip = skill_entry.description if supported else "客户端尚不支持该技能"
        entries.append({
            "skill_id": skill_id,
            "name": skill_entry.name if skill_entry != null else "",
            "text": text,
            "enabled": supported,
            "tooltip": tooltip,
        })
    return entries

func _pet_switch_entries() -> Array:
    var entries: Array = []
    var character_record = _local_character_record()
    if character_record == null:
        return entries
    var active_uuid := int(player_pet_unit.get_key().get_pet_uuid()) if player_pet_unit != null and player_pet_unit.get_key() != null else 0
    for pet_record in character_record.get_pet_record_list():
        if pet_record == null:
            continue
        var carry_status := int(pet_record.get_carry_status())
        if carry_status not in [GPB.PetCarryStatus.PetCarryStatus_Battle, GPB.PetCarryStatus.PetCarryStatus_Wait]:
            continue
        var pet_uuid := int(pet_record.get_uuid())
        var max_hp := GPetCalculator.calculate_pet_hp(
            int(pet_record.get_raw_vitality()), int(pet_record.get_raw_strength()),
            int(pet_record.get_raw_toughness()), int(pet_record.get_raw_dexterity())
        )
        var hp := max_hp
        var token := "%d:%d:%d" % [int(GRecord.account_record.get_aid()), character_uuid, pet_uuid]
        var state: Dictionary = unit_state_by_token.get(token, {})
        if not state.is_empty():
            hp = int(state.get("hp", max_hp))
            max_hp = int(state.get("max_hp", max_hp))
        var pet_entry: ConfigPet.Entry = GCfgMgr.pet_config.get_by_id(int(pet_record.get_asset_id()))
        var pet_name := str(pet_record.get_nick()).strip_edges()
        if pet_name.is_empty():
            pet_name = pet_entry.name if pet_entry != null else "宠物%d" % int(pet_record.get_asset_id())
        entries.append({
            "pet_uuid": pet_uuid,
            "name": pet_name,
            "level": GCfgMgr.experience.get_level(int(pet_record.get_exp())),
            "hp": hp,
            "max_hp": max_hp,
            "loyalty": int(pet_record.get_loyalty()),
            "is_active": pet_uuid == active_uuid,
            "enabled": pet_uuid != active_uuid and hp > 0 and carry_status == GPB.PetCarryStatus.PetCarryStatus_Wait,
            "element_frames": _pet_switch_element_frames(int(pet_record.get_growth_attribute_id())),
        })
    return entries

func _pet_switch_element_frames(growth_attribute_id: int) -> Array[int]:
    var frames: Array[int] = []
    var growth_attribute = GCfgMgr.growth_attribute.get_by_id(growth_attribute_id)
    if growth_attribute == null:
        return frames
    var high_frames := [347502, 347505, 347508, 347511]
    var low_frames := [347504, 347507, 347510, 347513]
    for element_index in range(mini(growth_attribute.elemental.size(), 4)):
        var value := int(growth_attribute.elemental[element_index])
        if value <= 0:
            continue
        frames.append(high_frames[element_index] if value >= 51 else low_frames[element_index])
        if frames.size() == 2:
            break
    return frames

func _on_manual_action_selected(action: String) -> void:
    if not _manual_input_available() or character_submitted or character_action_pending:
        return
    if not manual_target_actor.is_empty():
        # 角色咒术、道具、攻击和捕获等待目标时九宫仍可见, 可直接切换主指令.
        # 战宠技能阶段没有角色九宫, 不允许由此入口中断战宠目标选择.
        if manual_target_actor == "pet":
            return
        _clear_manual_target_selection()
    match action:
        "attack":
            _begin_manual_target_selection("character", SKILL_ATTACK, CombatActionPanelScript.MODE_CHARACTER_MAIN, "攻击", "attack")
        "spell":
            action_panel.show_character_skills(_character_skill_entries())
        "item":
            action_panel.show_character_items(_character_battle_item_entries())
        "capture":
            if _carried_pet_slots_full():
                action_panel.show_notice("携带宠物已满")
                return
            _begin_manual_target_selection("character", SKILL_CAPTURE, CombatActionPanelScript.MODE_CHARACTER_MAIN, "捕捉", "capture")
        "pet":
            action_panel.show_pet_switch(_pet_switch_entries(), player_pet_unit != null)
        "defense":
            _submit_manual_character_without_target(SKILL_DEFENSE)
        "escape":
            _submit_manual_character_without_target(SKILL_ESCAPE)

func _on_manual_skill_selected(skill_id: int) -> void:
    if not _manual_input_available():
        return
    if action_panel.mode == CombatActionPanelScript.MODE_CHARACTER_SKILLS:
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
        if skill_entry == null or not _character_has_equipped_skill(skill_id) \
            or _current_character_mp() < skill_entry.mp_cost:
            return
        if skill_entry.target_scope == "singleOpponent":
            _begin_manual_target_selection("character", skill_id, CombatActionPanelScript.MODE_CHARACTER_SKILLS, skill_entry.name, "spell")
        elif skill_entry.target_scope == "singleAlly":
            _begin_manual_target_selection("character", skill_id, CombatActionPanelScript.MODE_CHARACTER_SKILLS, skill_entry.name, "spell")
        elif skill_entry.target_scope in ["opponentCamp", "self", "allyCamp"]:
            _submit_manual_character_without_target(skill_id)
        return
    if action_panel.mode == CombatActionPanelScript.MODE_PET_SKILLS:
        if not _pet_has_skill(skill_id) or not _is_supported_pet_combat_skill(skill_id):
            return
        _play_sound_stream(UI_SELECTION_SOUND_ID, OriginalAudioCatalog.sfx_stream(UI_SELECTION_SOUND_ID), "战宠技能选择")
        if _pet_skill_requires_target(skill_id):
            _begin_manual_target_selection("pet", skill_id, CombatActionPanelScript.MODE_PET_SKILLS, _skill_text(skill_id))
        else:
            _submit_manual_pet_without_target(skill_id)

func _on_manual_item_selected(item_id: int) -> void:
    if not _manual_input_available():
        return
    var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
    if entry == null or not entry.is_battle_item():
        return
    if entry.battle_target_scope == "none":
        _submit_manual_character_item_action(item_id, null)
        return
    manual_target_item_id = item_id
    _begin_manual_target_selection("item", SKILL_ITEM, CombatActionPanelScript.MODE_CHARACTER_ITEMS, entry.get_display_name(), "item")

func _on_manual_invalid_selection() -> void:
    _play_sound_stream(
        UI_INVALID_SOUND_ID,
        OriginalAudioCatalog.sfx_stream(UI_INVALID_SOUND_ID),
        "无效操作"
    )

func _on_manual_main_button_clicked() -> void:
    _play_sound_stream(
        UI_MAIN_BUTTON_SOUND_ID,
        OriginalAudioCatalog.sfx_stream(UI_MAIN_BUTTON_SOUND_ID),
        "战斗一级菜单点击"
    )

func _on_manual_equipment_selected(equipment_type: int, equipment_uuid: int) -> void:
    if not _manual_input_available() or character_action_pending or character_submitted \
        or player_character_unit == null or not _unit_alive(player_character_unit.get_key()) \
        or equipment_type <= 0 or equipment_uuid <= 0:
        return
    if not GTray.send_combat_round_action(
        character_uuid, battle_id, current_round, player_character_unit.get_key(),
        SKILL_EQUIPMENT, null, 0, 0, 0, 0, equipment_type, equipment_uuid
    ):
        action_panel.show_notice("发送失败, 请重试")
        return
    character_action_pending = true
    remembered_character_action = "item"
    action_panel.hide_panel(true)

func _submit_manual_character_item_action(item_id: int, target_unit = null) -> bool:
    if character_action_pending or character_submitted or player_character_unit == null \
        or not _unit_alive(player_character_unit.get_key()):
        return false
    var entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
    var character_record = _local_character_record()
    if entry == null or not entry.is_battle_item() or character_record == null \
        or character_record.get_item_bag() == null \
        or int(character_record.get_item_bag().get_item_count_map().get(item_id, 0)) <= 0:
        return false
    match entry.battle_target_scope:
        "singleAlly":
            if not _is_alive_ally_key(target_unit): return false
        "singleDeadAlly":
            if not _is_dead_ally_key(target_unit): return false
        "singleOpponent":
            if not _is_alive_enemy_key(target_unit): return false
        "none":
            if target_unit != null: return false
        _: return false
    if not GTray.send_combat_round_action(
        character_uuid, battle_id, current_round, player_character_unit.get_key(),
        SKILL_ITEM, target_unit, 0, item_id, 0, 1
    ):
        return false
    character_action_pending = true
    remembered_character_action = "item"
    action_panel.hide_panel(true)
    return true

func _on_manual_pet_switch_selected(pet_uuid: int) -> void:
    if not _manual_input_available() or character_action_pending or character_submitted \
        or player_character_unit == null or not _unit_alive(player_character_unit.get_key()):
        return
    if not GTray.send_combat_round_action(
        character_uuid, battle_id, current_round, player_character_unit.get_key(),
        SKILL_SWITCH_PET, null, pet_uuid
    ):
        action_panel.show_notice("发送失败, 请重试")
        return
    character_action_pending = true
    remembered_character_action = ""
    action_panel.hide_panel(true)

func _submit_manual_character_without_target(skill_id: int) -> void:
    if _submit_manual_character_skill_action(skill_id):
        _clear_manual_target_selection()
        action_panel.hide_panel(true)
        return
    action_panel.show_notice("发送失败, 请重试")

func _submit_manual_pet_without_target(skill_id: int) -> void:
    if _submit_manual_pet_skill_action(skill_id):
        _clear_manual_target_selection()
        action_panel.hide_panel(true)
        return
    action_panel.show_notice("发送失败, 请重试")

func _begin_manual_target_selection(
    actor: String,
    skill_id: int,
    return_mode: String,
    action_text: String,
    action := ""
) -> void:
    manual_target_actor = actor
    manual_target_skill_id = skill_id
    manual_target_return_mode = return_mode
    manual_target_action = action
    manual_target_action_text = action_text
    hovered_target_token = ""
    action_panel.show_target_prompt(action, "%s: 请选择目标" % action_text)
    queue_redraw()

func _cancel_manual_selection() -> void:
    if not _manual_input_available():
        return
    var was_target_selection := not manual_target_actor.is_empty()
    var return_mode := manual_target_return_mode
    _clear_manual_target_selection()
    if was_target_selection and return_mode == CombatActionPanelScript.MODE_CHARACTER_SKILLS:
        action_panel.show_character_skills(_character_skill_entries(), false)
    elif was_target_selection and return_mode == CombatActionPanelScript.MODE_CHARACTER_ITEMS:
        action_panel.show_character_items(_character_battle_item_entries(), false)
    elif was_target_selection and return_mode == CombatActionPanelScript.MODE_PET_SKILLS:
        _show_current_pet_skills(false)
    elif was_target_selection:
        action_panel.show_character_main(false)
    elif action_panel.mode == CombatActionPanelScript.MODE_CHARACTER_SKILLS:
        action_panel.show_character_main(false)
    elif action_panel.mode == CombatActionPanelScript.MODE_PET_SWITCH:
        action_panel.show_character_main(false)
    elif action_panel.mode == CombatActionPanelScript.MODE_CHARACTER_ITEMS:
        action_panel.show_character_main(false)
    elif action_panel.mode == CombatActionPanelScript.MODE_PET_SKILLS:
        # 宠物技能主窗口不可关闭. 只有具体目标选择可以取消并回到此窗口.
        pass
    else:
        _refresh_manual_action_ui()

func _clear_manual_target_selection() -> void:
    manual_target_actor = ""
    manual_target_skill_id = 0
    manual_target_item_id = 0
    manual_target_return_mode = ""
    manual_target_action = ""
    manual_target_action_text = ""
    hovered_target_token = ""
    target_hover_breath_elapsed_seconds = 0.0
    queue_redraw()

func _manual_input_available() -> bool:
    return presentation_active and is_visible_in_tree() and not result_animation_playing \
        and battle_settlement == null and pending_round_results.is_empty() \
        and action_panel != null and is_instance_valid(action_panel) and action_panel.visible

func _unhandled_input(event: InputEvent) -> void:
    if not _manual_input_available():
        return
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        action_panel.request_cancel()
        get_viewport().set_input_as_handled()
        return
    if not (event is InputEventMouseButton) or not event.pressed:
        return
    if event.button_index == MOUSE_BUTTON_RIGHT:
        action_panel.request_cancel()
        get_viewport().set_input_as_handled()
        return
    if event.button_index != MOUSE_BUTTON_LEFT or manual_target_actor.is_empty():
        return
    var target_key = _manual_target_key_at_position(event.position)
    if target_key == null:
        return
    var submitted := false
    if manual_target_actor == "character":
        submitted = _submit_manual_character_skill_action(manual_target_skill_id, target_key)
    elif manual_target_actor == "item":
        submitted = _submit_manual_character_item_action(manual_target_item_id, target_key)
    elif manual_target_actor == "pet":
        submitted = _submit_manual_pet_skill_action(manual_target_skill_id, target_key)
    if not submitted:
        action_panel.show_notice("发送失败, 请重新选择")
        return
    _play_sound_stream(UI_SELECTION_SOUND_ID, OriginalAudioCatalog.sfx_stream(UI_SELECTION_SOUND_ID), "战斗目标选择")
    get_viewport().set_input_as_handled()
    _clear_manual_target_selection()
    action_panel.hide_panel(true)

func _update_manual_target_hover() -> void:
    if manual_target_actor.is_empty() or not _manual_input_available():
        if not hovered_target_token.is_empty():
            hovered_target_token = ""
            target_hover_breath_elapsed_seconds = 0.0
            queue_redraw()
        return
    var target_key = _manual_target_key_at_position(get_viewport().get_mouse_position())
    var next_token := _unit_key_token(target_key) if target_key != null else ""
    if next_token == hovered_target_token:
        return
    hovered_target_token = next_token
    target_hover_breath_elapsed_seconds = 0.0
    var prompt := "%s: 请选择目标" % manual_target_action_text
    if target_key != null:
        prompt = "%s: %s" % [manual_target_action_text, _unit_label_by_key(target_key)]
    action_panel.show_target_prompt(manual_target_action, prompt)
    queue_redraw()

func _update_target_hover_breath(delta: float) -> void:
    if hovered_target_token.is_empty():
        target_hover_breath_elapsed_seconds = 0.0
        return
    target_hover_breath_elapsed_seconds = fmod(
        target_hover_breath_elapsed_seconds + maxf(delta, 0.0),
        TARGET_HOVER_BREATH_SECONDS
    )
    queue_redraw()

func _target_hover_border_alpha() -> float:
    var phase := target_hover_breath_elapsed_seconds / TARGET_HOVER_BREATH_SECONDS
    var breath := 0.5 - 0.5 * cos(TAU * phase)
    return lerpf(TARGET_HOVER_MIN_ALPHA, TARGET_HOVER_MAX_ALPHA, breath)

func _manual_target_key_at_position(viewport_position: Vector2):
    var candidates: Array[Dictionary] = []
    var target_units: Array = enemy_units
    var allow_dead := false
    if manual_target_actor == "character":
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(manual_target_skill_id)
        if skill_entry != null and skill_entry.target_scope == "singleAlly" and battle_start != null:
            target_units = []
            for unit in battle_start.get_unit_list():
                if unit != null and player_character_unit != null and int(unit.get_camp()) == int(player_character_unit.get_camp()):
                    target_units.append(unit)
    elif manual_target_actor == "item":
        var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(manual_target_item_id)
        if item_entry != null and item_entry.battle_target_scope in ["singleAlly", "singleDeadAlly"] and battle_start != null:
            target_units = []
            allow_dead = item_entry.battle_target_scope == "singleDeadAlly"
            for unit in battle_start.get_unit_list():
                if unit != null and player_character_unit != null and int(unit.get_camp()) == int(player_character_unit.get_camp()):
                    target_units.append(unit)
    for target_unit in target_units:
        if target_unit == null or (_unit_alive(target_unit.get_key()) == allow_dead):
            continue
        if manual_target_actor == "pet" and _is_abduct_skill(manual_target_skill_id) \
                and not _is_alive_abduct_enemy_key(target_unit.get_key()):
            continue
        var token := _unit_key_token(target_unit.get_key())
        var unit_view: Dictionary = unit_view_by_token.get(token, {})
        var player := _frame_player_from_view(unit_view)
        if player == null or not player.visible:
            continue
        var local_rect := player.get_current_frame_rect()
        if local_rect.size == Vector2.ZERO:
            continue
        var global_rect := Rect2(player.to_global(local_rect.position), local_rect.size * player.global_scale.abs())
        if global_rect.has_point(viewport_position):
            candidates.append({"key": target_unit.get_key(), "z": player.z_index, "order": player.get_index()})
    candidates.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
        var left_z := int(left["z"])
        var right_z := int(right["z"])
        return left_z > right_z or (left_z == right_z and int(left["order"]) > int(right["order"]))
    )
    return candidates[0]["key"] if not candidates.is_empty() else null

func _draw() -> void:
    if hovered_target_token.is_empty():
        return
    var unit_view: Dictionary = unit_view_by_token.get(hovered_target_token, {})
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return
    var frame_rect := player.get_current_frame_rect()
    var top_left := to_local(player.to_global(frame_rect.position))
    draw_rect(
        Rect2(top_left, frame_rect.size * player.global_scale.abs()),
        Color(1.0, 0.88, 0.25, _target_hover_border_alpha()),
        false,
        2.0
    )

func _character_has_equipped_skill(skill_id: int) -> bool:
    return _equipped_character_skill_ids().has(skill_id)

func _equipped_character_skill_ids() -> Array[int]:
    var result: Array[int] = []
    for source in _equipped_character_skill_sources():
        result.append(int(source.get("skill_id", 0)))
    return result

# 同一技能只保留装备遍历顺序中的首个来源, 让精灵详情稳定显示实际授予它的道具.
func _equipped_character_skill_sources() -> Array:
    var result: Array = []
    var seen_skill_ids: Dictionary[int, bool] = {}
    if player_character_unit == null or player_character_unit.get_equipment() == null:
        return result
    var equipment = player_character_unit.get_equipment()
    for record in [
        equipment.get_accessory1(), equipment.get_helmet(), equipment.get_accessory2(),
        equipment.get_weapon(), equipment.get_chest(), equipment.get_shield(),
        equipment.get_gloves(), equipment.get_belt(), equipment.get_boots(),
    ]:
        if record == null:
            continue
        var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(record.get_asset_id()))
        var skill_ids: Array[int] = []
        if item_entry != null and item_entry.granted_skill_id > 0:
            skill_ids.append(item_entry.granted_skill_id)
        var additional_skill_id := int(record.get_additional_skill_id())
        if additional_skill_id > 0:
            skill_ids.append(additional_skill_id)
        for skill_id in skill_ids:
            if seen_skill_ids.has(skill_id):
                continue
            seen_skill_ids[skill_id] = true
            result.append({"skill_id": skill_id, "item_entry": item_entry})
    return result

func _equipped_skill_id_for_setting(setting: String) -> int:
    if player_character_unit == null or player_character_unit.get_equipment() == null:
        return 0
    var equipment = player_character_unit.get_equipment()
    var record = null
    match setting:
        "帽子精灵": record = equipment.get_helmet()
        "衣服精灵": record = equipment.get_chest()
        "武器精灵": record = equipment.get_weapon()
        "左饰精灵": record = equipment.get_accessory1()
        "右饰精灵": record = equipment.get_accessory2()
        "水之滋润":
            for skill_id in _equipped_character_skill_ids():
                var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
                if skill_entry != null and skill_entry.healing_spirit_kind == "moistureSpirit":
                    return skill_id
            return 0
        _: return 0
    if record == null:
        return 0
    var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(record.get_asset_id()))
    return item_entry.granted_skill_id if item_entry != null else 0

func _try_submit_auto_low_hp_spirit(character_settings: Dictionary) -> bool:
    if not bool(character_settings.get("low_hp_spirit_enabled", false)):
        return false
    var skill_id := _equipped_skill_id_for_setting(str(character_settings.get("low_hp_spirit_skill", "衣服精灵")))
    var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    if skill_entry == null or skill_entry.healing_spirit_kind.is_empty() or _current_character_mp() < skill_entry.mp_cost:
        return false
    var character_low := _unit_below_hp_percent(player_character_unit, int(character_settings.get("low_hp_spirit_character_percent", 0)))
    var pet_low := _unit_below_hp_percent(player_pet_unit, int(character_settings.get("low_hp_spirit_pet_percent", 0)))
    match skill_entry.target_scope:
        "self":
            return character_low and _submit_character_skill_action(skill_id)
        "singleAlly":
            # 两者同时贫血时固定优先角色, 与原版外挂设置的角色优先顺序一致.
            if character_low:
                return _submit_character_skill_action(skill_id, player_character_unit.get_key())
            if pet_low:
                return _submit_character_skill_action(skill_id, player_pet_unit.get_key())
        "allyCamp":
            return (character_low or pet_low) and _submit_character_skill_action(skill_id)
    return false

func _unit_below_hp_percent(unit, threshold: int) -> bool:
    if unit == null or unit.get_key() == null or not _unit_alive(unit.get_key()):
        return false
    var state: Dictionary = unit_state_by_token.get(_unit_key_token(unit.get_key()), {})
    var max_hp := int(state.get("max_hp", 0))
    return max_hp > 0 and int(state.get("hp", 0)) * 100 <= max_hp * clampi(threshold, 0, 100)

func _submit_missing_default_actions() -> void:
    round_deadline_ticks_ms = 0
    if not character_submitted and not character_action_pending \
        and player_character_unit != null and _unit_alive(player_character_unit.get_key()):
        character_action_pending = _submit_character_skill_action(SKILL_DEFENSE)
    if not pet_submitted and not pet_action_pending \
        and player_pet_unit != null and _unit_alive(player_pet_unit.get_key()):
        pet_action_pending = _submit_pet_skill_action(SKILL_DEFENSE)
    _refresh_manual_action_ui()

func _is_supported_pet_combat_skill(skill_id: int) -> bool:
    return skill_id in [SKILL_STANDBY, SKILL_ATTACK, SKILL_DEFENSE, SKILL_GUARD_BREAK] \
        or _is_continuation_attack_skill(skill_id) or _is_mighty_attack_skill(skill_id) or _is_poison_attack_skill(skill_id) or _is_stone_attack_skill(skill_id) or _is_confusion_attack_skill(skill_id) or _is_drunk_attack_skill(skill_id) or _is_sleep_attack_skill(skill_id) or _is_deep_poison_attack_skill(skill_id) or _is_charge_attack_skill(skill_id) or _is_earth_round_skill(skill_id) or _is_guardian_skill(skill_id) or _is_no_guard_skill(skill_id) or _is_power_balance_skill(skill_id) or _is_show_mercy_skill(skill_id) or _is_abduct_skill(skill_id)

func _is_continuation_attack_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.continuation_attack_segment_count > 0

func _is_mighty_attack_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.mighty_attack_damage_multiplier > 0

func _is_poison_attack_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.poison_attack_duration_actions > 0

func _is_stone_attack_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.stone_attack_duration_actions > 0

func _is_confusion_attack_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.confusion_attack_duration_actions > 0

func _is_drunk_attack_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.drunk_attack_duration_actions > 0

func _is_sleep_attack_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.sleep_attack_duration_actions > 0

func _is_deep_poison_attack_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.deep_poison_attack_duration_actions > 0

func _is_charge_attack_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.charge_attack_rounds > 0

func _is_earth_round_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.is_earth_round

func _is_guardian_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.is_guardian

func _is_no_guard_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.is_no_guard

func _is_power_balance_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.is_power_balance

func _is_show_mercy_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.show_mercy

func _is_abduct_skill(skill_id: int) -> bool:
    var entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return entry != null and entry.is_abduct

func _pet_has_skill(skill_id: int) -> bool:
    if player_pet_unit == null:
        return false
    for configured_skill_id in player_pet_unit.get_skill_id_list():
        if int(configured_skill_id) == skill_id:
            return true
    return false

func _first_alive_enemy_key():
    for target_position in AUTO_ENEMY_TARGET_POSITION_PRIORITY:
        for enemy_unit in enemy_units:
            if enemy_unit == null or int(enemy_unit.get_position()) != target_position:
                continue
            var enemy_key = enemy_unit.get_key()
            if enemy_key != null and _is_alive_enemy_key(enemy_key):
                return enemy_key
    return null

func _first_alive_abduct_enemy_key():
    for target_position in AUTO_ENEMY_TARGET_POSITION_PRIORITY:
        for enemy_unit in enemy_units:
            if enemy_unit == null or int(enemy_unit.get_position()) != target_position:
                continue
            var enemy_key = enemy_unit.get_key()
            if enemy_key != null and _is_alive_abduct_enemy_key(enemy_key):
                return enemy_key
    return null

func _is_alive_abduct_enemy_key(unit_key) -> bool:
    if not _is_alive_enemy_key(unit_key):
        return false
    var target_token := _unit_key_token(unit_key)
    for enemy_unit in enemy_units:
        if enemy_unit != null and _unit_key_token(enemy_unit.get_key()) == target_token:
            return int(enemy_unit.get_character_id()) == 0 and int(enemy_unit.get_pet_id()) != 0
    return false

func _unit_alive(unit_key) -> bool:
    var state: Dictionary = unit_state_by_token.get(_unit_key_token(unit_key), {})
    # alive、escaped和left分别表达存活、逃跑状态及实际在场资格. UnitLeave会移除角色和战宠,
    # 后续输入、目标选择及队伍PVE行动都必须以仍在场为前提.
    return not state.is_empty() \
        and bool(state.get("alive", false)) \
        and not bool(state.get("escaped", false)) \
        and not bool(state.get("left", false))

func _result_character_unit_leave_reason(result, target_character_uuid: int) -> int:
    if result == null or target_character_uuid <= 0:
        return GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Unspecified
    for event in result.get_event_list():
        var reason := _event_character_unit_leave_reason(event, target_character_uuid)
        if reason != GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Unspecified:
            return reason
    return GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Unspecified

func _event_character_unit_leave_reason(event, target_character_uuid: int) -> int:
    if event == null or target_character_uuid <= 0:
        return GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Unspecified
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.UNIT_LEAVE:
            continue
        var unit_leave = effect.get_unit_leave()
        if unit_leave == null or not _participant_leave_reason(int(unit_leave.get_reason())):
            continue
        for key in effect.get_affected_unit_key_list():
            if key != null \
                and int(key.get_character_uuid()) == target_character_uuid \
                and int(key.get_pet_uuid()) == 0:
                return int(unit_leave.get_reason())
    return GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Unspecified

func _participant_leave_reason(reason: int) -> bool:
    return reason in [
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Escape,
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Defeated,
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Detached,
    ]

func _apply_detached_unit_leaves_before_round(result) -> void:
    if result == null:
        return
    for event in result.get_event_list():
        _apply_event_unit_leaves(event, true)

func _apply_event_unit_leaves(event, detached_only: bool = false) -> void:
    if event == null:
        return
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.UNIT_LEAVE:
            continue
        var unit_leave = effect.get_unit_leave()
        if unit_leave == null:
            continue
        var reason := int(unit_leave.get_reason())
        if (not _participant_leave_reason(reason) and reason not in [
            GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Switch,
            GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Captured,
            GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Intimidated,
            GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Abducted,
        ]) \
            or (detached_only and reason != GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Detached):
            continue
        for key in effect.get_affected_unit_key_list():
            _remove_combat_unit_from_battle(key, reason)

func _remove_combat_unit_from_battle(unit_key, reason: int) -> void:
    if unit_key == null:
        return
    var token := _unit_key_token(unit_key)
    var state_value = unit_state_by_token.get(token, null)
    if not (state_value is Dictionary):
        push_warning("UnitLeave引用了未知战斗单位: battle=%s unit=%s." % [battle_id, token])
        return
    var state := state_value as Dictionary
    if bool(state.get("left", false)):
        return
    state["left"] = true
    if reason == GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Escape:
        state["escaped"] = true
    unit_state_by_token[token] = state

    if player_pet_unit != null and player_pet_unit.get_key() != null \
        and _unit_key_token(player_pet_unit.get_key()) == token:
        player_pet_unit = null

    if action_focus_source_token == token:
        _clear_action_focus(false)
    action_focus_observer_state_by_token.erase(token)
    if effect_controller != null and is_instance_valid(effect_controller):
        effect_controller.clear_unit(token)

    var unit_view_value = unit_view_by_token.get(token, null)
    if unit_view_value is Dictionary:
        var player := _frame_player_from_view(unit_view_value as Dictionary)
        if player != null:
            player.visible = false
            combat_units.erase(player)
            player.queue_free()
    unit_view_by_token.erase(token)

func _play_result_events(result) -> void:
    var event_list: Array = result.get_event_list()
    for event in event_list:
        if event == null:
            continue
        if event.get_declared_source_unit_key_list().size() > 1:
            await _play_combo_event(event)
        else:
            await _play_single_source_step_groups(_combat_step_groups(event.get_action_step_list()))
        _apply_event_unit_leaves(event)
        if _event_character_unit_leave_reason(event, character_uuid) \
            != GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Unspecified:
            return
    _restore_living_units_to_stand()

func _play_single_source_step_groups(step_groups: Array) -> void:
    var group_index := 0
    while group_index < step_groups.size():
        var step_group: Array = step_groups[group_index]
        var counter_chain_follows := not step_group.is_empty() \
            and _step_is_active_direct_attack(step_group[0]) \
            and group_index + 1 < step_groups.size() \
            and _step_group_is_counter_attack(step_groups[group_index + 1])
        if not counter_chain_follows:
            await _play_step_group(step_group)
            group_index += 1
            continue

        var original_source_key = step_group[0].get_actor_unit_key()
        var original_source_token := _unit_key_token(original_source_key)
        await _play_attack_sequence_with_return(step_group, false)
        group_index += 1
        while group_index < step_groups.size() \
            and _step_group_is_counter_attack(step_groups[group_index]):
            var final_counter := group_index + 1 == step_groups.size() \
                or not _step_group_is_counter_attack(step_groups[group_index + 1])
            var counter_source_token := _unit_key_token(
                step_groups[group_index][0].get_actor_unit_key()
            )
            await _play_attack_sequence_with_return(
                step_groups[group_index],
                false,
                original_source_token if final_counter else "",
                final_counter and counter_source_token != original_source_token
            )
            group_index += 1
        await _return_melee_chain_source(original_source_key)

func _play_step_group(step_group: Array) -> void:
    if _step_group_is_boomerang_attack(step_group):
        await _play_boomerang_attack_sequence(step_group)
    elif _step_group_is_throwing_stone_attack(step_group):
        await _play_throwing_stone_attack_sequence(step_group)
    elif _step_group_is_throwing_axe_attack(step_group):
        await _play_throwing_axe_attack_sequence(step_group)
    elif _step_group_is_bow_attack(step_group):
        await _play_bow_attack_sequence(step_group)
    elif step_group.size() > 1:
        await _play_attack_sequence(step_group)
    elif step_group.size() == 1:
        await _play_event_animation(step_group)

func _step_group_is_counter_attack(step_group: Array) -> bool:
    return step_group.size() == 1 and _step_is_counter_direct_attack(step_group[0])

func _step_group_is_boomerang_attack(step_group: Array) -> bool:
    if step_group.is_empty() or not _step_is_active_direct_attack(step_group[0]):
        return false
    var source_key = step_group[0].get_actor_unit_key()
    var source_token := _unit_key_token(source_key)
    var source_view := _unit_view_by_key(source_key)
    if source_view.is_empty() \
        or bool(source_view.get("is_pet", false)) \
        or int(source_view.get("weapon_type", GPB.CharacterWeaponType.CharacterWeaponType_Unarmed)) \
            != GPB.CharacterWeaponType.CharacterWeaponType_Boomerang:
        return false
    for step in step_group:
        if not _step_is_active_direct_attack(step) \
            or _unit_key_token(step.get_actor_unit_key()) != source_token:
            return false
    return true

func _step_group_is_bow_attack(step_group: Array) -> bool:
    if step_group.is_empty() or not _step_is_active_direct_attack(step_group[0]):
        return false
    var source_key = step_group[0].get_actor_unit_key()
    var source_token := _unit_key_token(source_key)
    var source_view := _unit_view_by_key(source_key)
    if source_view.is_empty() \
        or bool(source_view.get("is_pet", false)) \
        or int(source_view.get("weapon_type", GPB.CharacterWeaponType.CharacterWeaponType_Unarmed)) \
            != GPB.CharacterWeaponType.CharacterWeaponType_Bow:
        return false
    for step in step_group:
        if not _step_is_active_direct_attack(step) \
            or _unit_key_token(step.get_actor_unit_key()) != source_token:
            return false
    return true

func _step_group_is_throwing_stone_attack(step_group: Array) -> bool:
    if step_group.is_empty() or not _step_is_active_direct_attack(step_group[0]):
        return false
    var source_key = step_group[0].get_actor_unit_key()
    var source_token := _unit_key_token(source_key)
    var source_view := _unit_view_by_key(source_key)
    if source_view.is_empty() \
        or bool(source_view.get("is_pet", false)) \
        or int(source_view.get("weapon_type", GPB.CharacterWeaponType.CharacterWeaponType_Unarmed)) \
            != GPB.CharacterWeaponType.CharacterWeaponType_ThrowingStone:
        return false
    for step in step_group:
        if not _step_is_active_direct_attack(step) \
            or _unit_key_token(step.get_actor_unit_key()) != source_token:
            return false
    return true

func _step_group_is_throwing_axe_attack(step_group: Array) -> bool:
    if step_group.is_empty() or not _step_is_active_direct_attack(step_group[0]):
        return false
    var source_key = step_group[0].get_actor_unit_key()
    var source_token := _unit_key_token(source_key)
    var source_view := _unit_view_by_key(source_key)
    if source_view.is_empty() \
        or bool(source_view.get("is_pet", false)) \
        or int(source_view.get("weapon_type", GPB.CharacterWeaponType.CharacterWeaponType_Unarmed)) \
            != GPB.CharacterWeaponType.CharacterWeaponType_ThrowingAxe:
        return false
    for step in step_group:
        if not _step_is_active_direct_attack(step) \
            or _unit_key_token(step.get_actor_unit_key()) != source_token:
            return false
    return true

# 同一CombatEvent中相邻、同来源、同技能的主动直接伤害步骤属于一次连续攻击.
# 其他状态、反击和合击成员仍保持独立组, 避免把派生伤害误并为攻击段.
func _combat_step_groups(action_step_list: Array) -> Array:
    var groups: Array = []
    var current_group: Array = []
    for step in action_step_list:
        if step == null:
            continue
        if not current_group.is_empty() \
            and _attack_steps_share_sequence(current_group[0], step):
            current_group.append(step)
            continue
        if not current_group.is_empty():
            groups.append(current_group)
        current_group = [step]
    if not current_group.is_empty():
        groups.append(current_group)
    return groups

func _attack_steps_share_sequence(first_step, next_step) -> bool:
    if not _step_is_active_direct_attack(first_step) \
        or not _step_is_active_direct_attack(next_step):
        return false
    return int(first_step.get_skill_id()) == int(next_step.get_skill_id()) \
        and _unit_key_token(first_step.get_actor_unit_key()) \
            == _unit_key_token(next_step.get_actor_unit_key())

func _step_is_active_direct_attack(step) -> bool:
    return _step_is_direct_attack_with_cause(
        step,
        GPB.CombatActionCause.CombatActionCause_Active
    )

func _step_is_counter_direct_attack(step) -> bool:
    return _step_is_direct_attack_with_cause(
        step,
        GPB.CombatActionCause.CombatActionCause_Counter
    )

func _step_is_direct_attack_with_cause(step, action_cause: int) -> bool:
    if step == null \
        or int(step.get_cause()) != action_cause \
        or step.get_actor_unit_key() == null \
        or _event_is_cast([step]):
        return false
    var source_token := _unit_key_token(step.get_actor_unit_key())
    for target_key in step.get_action_target_unit_key_list():
        var target_token := _unit_key_token(target_key)
        if _find_damage_effect([step], source_token, target_token) != null \
            or not _guardian_redirect_data([step], source_token, target_token).is_empty():
            return true
    return false

# 连续攻击的每段继续独立消费权威效果, 但攻击者只在首段接近. 原目标死亡后,
# 目标token变化会从攻击者当前坐标直接接近新目标; 仅最后一个实际步骤允许归位.
func _play_attack_sequence(step_group: Array) -> void:
    await _play_attack_sequence_with_return(step_group, true)

# 反击链只在末段传入原主动来源token, 让该目标从受击后退处直接归位;
# 中途仍有反击时不传入, 避免归位后再次接近而打断交战位置.
func _play_attack_sequence_with_return(
    step_group: Array,
    return_home_after_sequence: bool,
    home_return_target_token: String = "",
    restore_source_stand_after_attack: bool = false
) -> void:
    var applied_delta_keys: Dictionary = {}
    var group_reaction_state_by_target: Dictionary = {}
    var target_reaction_tracker := {"pending": 0}
    var previous_target_token := ""
    var previous_target_context: Dictionary = {}
    for step_index in range(step_group.size()):
        var step = step_group[step_index]
        var step_event: Array = [step]
        var source_key_list := _event_source_key_list(step_event)
        var target_key_list := _event_target_key_list(step_event)
        if source_key_list.is_empty() or target_key_list.is_empty():
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue

        var source_key = source_key_list[0]
        var source_view := _unit_view_by_key(source_key)
        if source_view.is_empty() or not _view_alive(source_view):
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_contexts := _build_attack_target_contexts(
            step_event,
            source_key,
            target_key_list,
            group_reaction_state_by_target
        )
        if target_contexts.is_empty():
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue

        for target_context in target_contexts:
            target_context["return_home_after_reaction"] = \
                str(target_context["target_token"]) == home_return_target_token
        var target_token := str(target_contexts[0]["target_token"])
        # 原版状态5只等待同一目标恢复空闲. 复用上一段的存活目标收尾标记,
        # 让归位和Stand完成后再出手; 换目标时旧目标仍可独立完成恢复.
        if target_token == previous_target_token:
            while not bool(previous_target_context.get("living_finish_done", true)):
                if not is_inside_tree():
                    return
                await get_tree().process_frame
        var terminal_step := step_index == step_group.size() - 1
        await _play_attack_source(
            step_event,
            source_key,
            source_view,
            target_contexts,
            applied_delta_keys,
            previous_target_token.is_empty() or previous_target_token != target_token,
            terminal_step and return_home_after_sequence,
            true,
            terminal_step,
            target_reaction_tracker,
            {},
            terminal_step and restore_source_stand_after_attack
        )
        _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
        previous_target_token = target_token
        previous_target_context = target_contexts[0]

# 回旋镖只播放一次投掷动作, 随后由一个投射物依次消费服务端已经排序的同排目标步骤.
# 每个目标的命中停顿会暂停镖体, 受击收尾则可与下一段飞行并行; 镖体回到来源后本动作组才结束.
func _play_boomerang_attack_sequence(step_group: Array) -> void:
    assert(
        _step_group_is_boomerang_attack(step_group),
        "回旋镖攻击序列必须由同一角色的主动回旋镖步骤组成."
    )
    if step_group.is_empty():
        return

    var source_key = step_group[0].get_actor_unit_key()
    var source_token := _unit_key_token(source_key)
    var source_view := _unit_view_by_key(source_key)
    var applied_delta_keys: Dictionary = {}
    if source_view.is_empty() or not _view_alive(source_view):
        for step in step_group:
            _apply_event_remaining_state_deltas([step], applied_delta_keys, false)
        return

    var group_reaction_state_by_target: Dictionary = {}
    var jobs: Array[Dictionary] = []
    var target_row := -1
    for step in step_group:
        var step_event: Array = [step]
        var target_key_list := _event_target_key_list(step_event)
        assert(
            target_key_list.size() == 1,
            "回旋镖的每个权威攻击步骤必须只有一个目标: count=%d." % target_key_list.size()
        )
        if target_key_list.size() != 1:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_contexts := _build_attack_target_contexts(
            step_event,
            source_key,
            target_key_list,
            group_reaction_state_by_target
        )
        assert(
            target_contexts.size() == 1,
            "回旋镖的每个权威攻击步骤必须解析到一个伤害目标: count=%d." \
                % target_contexts.size()
        )
        if target_contexts.size() != 1:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_view := target_contexts[0]["target_view"] as Dictionary
        var target_position := int(target_view.get("position_index", -1))
        assert(
            target_position >= 0 \
                and target_position < GPB.CombatCampPosition.CombatCampPosition_Count,
            "回旋镖目标站位无效: position=%d." % target_position
        )
        if target_position < 0 \
            or target_position >= GPB.CombatCampPosition.CombatCampPosition_Count:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var current_target_row := floori(float(target_position) / 5.0)
        if target_row < 0:
            target_row = current_target_row
        assert(
            current_target_row == target_row,
            "一次回旋镖攻击的服务端步骤必须位于同一排: first=%d current=%d." \
                % [target_row, current_target_row]
        )
        if current_target_row != target_row:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        jobs.append({
            "event": step_event,
            "target_context": target_contexts[0],
            "target_view": target_view,
        })
    if jobs.is_empty():
        return

    var source_player := _frame_player_from_view(source_view)
    assert(source_player is CharacterFramePlayer, "回旋镖攻击来源必须使用角色播放器.")
    if not (source_player is CharacterFramePlayer):
        for job in jobs:
            _apply_event_remaining_state_deltas(job["event"], applied_delta_keys, false)
        return
    var attacker_camp := int(source_view.get("camp", -1))
    assert(
        attacker_camp == GPB.CombatCamp.CombatCamp_Initiator \
            or attacker_camp == GPB.CombatCamp.CombatCamp_Defender,
        "回旋镖来源阵营无效: camp=%d." % attacker_camp
    )
    var attacker_position := int(source_view.get("position_index", -1))
    assert(
        attacker_position >= 0 \
            and attacker_position < CombatBoomerangProjectile.POSITION_COUNT_PER_ROW,
        "回旋镖来源站位无效: position=%d." % attacker_position
    )
    if attacker_position < 0 \
        or attacker_position >= CombatBoomerangProjectile.POSITION_COUNT_PER_ROW:
        for job in jobs:
            _apply_event_remaining_state_deltas(job["event"], applied_delta_keys, false)
        return
    var throw_direction := CombatBoomerangProjectile.throw_animation_direction(
        _live_view_anchor(source_view),
        attacker_camp,
        attacker_position,
        target_row
    )
    var sequence_context := {
        "source_token": source_token,
        "source_view": source_view,
        "source_player": source_player,
        "jobs": jobs,
        "target_row": target_row,
        "attacker_camp": attacker_camp,
        "attacker_position": attacker_position,
        "release_frame_number": _throw_release_frame_number(
            source_view,
            throw_direction,
            "回旋镖"
        ),
        "launched": false,
        "projectile": null,
        "returned": false,
        "catch_started": false,
        "catch_recovery_pending": false,
        "pending_results": 0,
        "applied_delta_keys": applied_delta_keys,
    }
    var frame_callable := Callable(self, "_on_boomerang_throw_frame_entered").bind(
        sequence_context
    )
    source_player.frame_entered.connect(frame_callable)
    _play_unit_throw(source_view, throw_direction)

    while not bool(sequence_context.get("launched", false)) and source_player.playing:
        if not is_inside_tree() or not is_instance_valid(source_player):
            if is_instance_valid(source_player) \
                and source_player.frame_entered.is_connected(frame_callable):
                source_player.frame_entered.disconnect(frame_callable)
            return
        await get_tree().process_frame
    if source_player.frame_entered.is_connected(frame_callable):
        source_player.frame_entered.disconnect(frame_callable)
    if not bool(sequence_context.get("launched", false)):
        _launch_boomerang_for_sequence(sequence_context)

    await _wait_for_player_playback(source_player)
    var projectile = sequence_context.get("projectile", null) as CombatBoomerangProjectile
    if projectile == null:
        for job in jobs:
            sequence_context["pending_results"] = int(sequence_context["pending_results"]) + 1
            await _resolve_boomerang_target_result_async(null, job, sequence_context)
        sequence_context["returned"] = true
    else:
        while not bool(sequence_context.get("returned", false)):
            if not is_inside_tree():
                return
            if _view_alive(source_view) \
                and is_instance_valid(projectile) \
                and not bool(sequence_context.get("catch_started", false)):
                var tracking_direction := _direction_between(
                    _live_view_anchor(source_view),
                    projectile.position,
                    int(source_view.get("direction", throw_direction))
                )
                if tracking_direction != int(source_view.get("direction", tracking_direction)):
                    _play_unit_stand(source_view, tracking_direction)
            await get_tree().process_frame

    while int(sequence_context.get("pending_results", 0)) > 0 \
        or bool(sequence_context.get("catch_recovery_pending", false)):
        if not is_inside_tree():
            return
        await get_tree().process_frame

    # 受击收尾可以跨目标并行, 因此最终仍按服务端步骤顺序重放绝对after值,
    # 只校准权威末状态而不重复播放飘字、音效或动作.
    var authoritative_delta_keys: Dictionary = {}
    for job in jobs:
        _apply_event_remaining_state_deltas(job["event"], authoritative_delta_keys, false)
    if _view_alive(source_view):
        _play_unit_stand(
            source_view,
            int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )

func _boomerang_release_frame_number(source_view: Dictionary, direction: int) -> int:
    return _throw_release_frame_number(source_view, direction, "回旋镖")

func _throw_release_frame_number(
    source_view: Dictionary,
    direction: int,
    weapon_name: String
) -> int:
    var character_id := int(source_view.get("unit_id", 0))
    var character_entry: ConfigCharacter.Entry = GCfgMgr.character.get_by_id(character_id)
    assert(character_entry != null, "%s角色配置不存在: character=%d." % [weapon_name, character_id])
    if character_entry == null:
        return 0
    var play_info := character_entry.get_play_info(
        direction,
        Constants.character_animation_weapon_type(
            int(source_view.get("weapon_type", GPB.CharacterWeaponType.CharacterWeaponType_Unarmed))
        ),
        GPB.CharacterAction.CharacterAction_Throw
    )
    var release_frame_number := play_info.throw_release_frame_number
    assert(
        release_frame_number > 0 and release_frame_number <= play_info.ids.size(),
        "%s角色的Throw动作缺少有效原版释放事件: character=%d frameNumber=%d frameCount=%d." \
            % [weapon_name, character_id, release_frame_number, play_info.ids.size()]
    )
    return release_frame_number

func _on_boomerang_throw_frame_entered(
    frame_number: int,
    _frame_id: int,
    sequence_context: Dictionary
) -> void:
    var source_player := sequence_context.get("source_player", null) as CharacterFramePlayer
    var source_view := sequence_context.get("source_view", {}) as Dictionary
    if source_player == null or source_view.is_empty():
        return
    var action_sound_id := _throw_action_sound_id(source_player, frame_number)
    if action_sound_id > 0:
        _play_attack_action_sound_for_player(
            source_player,
            action_sound_id,
            _live_view_anchor(source_view).x
        )
    if frame_number == int(sequence_context.get("release_frame_number", -1)):
        _launch_boomerang_for_sequence(sequence_context)

func _launch_boomerang_for_sequence(sequence_context: Dictionary) -> void:
    if bool(sequence_context.get("launched", false)):
        return
    sequence_context["launched"] = true
    var projectile := _spawn_boomerang_projectile(
        sequence_context["source_view"] as Dictionary,
        sequence_context["jobs"] as Array[Dictionary],
        int(sequence_context["attacker_camp"]),
        int(sequence_context["attacker_position"]),
        int(sequence_context["target_row"])
    )
    sequence_context["projectile"] = projectile
    if projectile == null:
        return
    projectile.target_reached.connect(
        Callable(self, "_on_boomerang_target_reached").bind(sequence_context)
    )
    projectile.catch_started.connect(
        Callable(self, "_on_boomerang_catch_started").bind(sequence_context),
        CONNECT_ONE_SHOT
    )
    projectile.returned.connect(
        Callable(self, "_on_boomerang_returned").bind(sequence_context),
        CONNECT_ONE_SHOT
    )
    projectile.tree_exited.connect(
        Callable(self, "_on_boomerang_projectile_tree_exited").bind(
            projectile,
            sequence_context
        ),
        CONNECT_ONE_SHOT
    )

func _spawn_boomerang_projectile(
    source_view: Dictionary,
    jobs: Array[Dictionary],
    attacker_camp: int,
    attacker_position: int,
    target_row: int
) -> CombatBoomerangProjectile:
    var root := unit_root
    if root == null:
        root = get_node_or_null("UnitRoot") as Node2D
    assert(root != null, "战斗场景缺少UnitRoot, 无法创建回旋镖.")
    if root == null:
        return null
    var target_anchor_providers: Array[Callable] = []
    for job in jobs:
        target_anchor_providers.append(
            Callable(self, "_live_view_anchor").bind(job["target_view"] as Dictionary)
        )
    var projectile := CombatBoomerangProjectile.new()
    projectile.name = "BoomerangProjectile"
    root.add_child(projectile)
    if not projectile.launch(
        _live_view_anchor(source_view),
        attacker_camp,
        attacker_position,
        target_row,
        target_anchor_providers,
        Callable(self, "_live_view_anchor").bind(source_view)
    ):
        projectile.queue_free()
        return null
    boomerang_projectiles.append(projectile)
    return projectile

func _on_boomerang_target_reached(
    projectile: CombatBoomerangProjectile,
    target_index: int,
    sequence_context: Dictionary
) -> void:
    var jobs := sequence_context["jobs"] as Array[Dictionary]
    assert(
        target_index >= 0 and target_index < jobs.size(),
        "回旋镖命中步骤游标越界: index=%d count=%d." % [target_index, jobs.size()]
    )
    if target_index < 0 or target_index >= jobs.size():
        return
    sequence_context["pending_results"] = int(sequence_context["pending_results"]) + 1
    _resolve_boomerang_target_result_async(
        projectile,
        jobs[target_index] as Dictionary,
        sequence_context
    )

func _on_boomerang_catch_started(
    projectile: CombatBoomerangProjectile,
    sequence_context: Dictionary
) -> void:
    var source_view := sequence_context["source_view"] as Dictionary
    sequence_context["catch_started"] = true
    if source_view.is_empty() or not _view_alive(source_view):
        return
    var source_player := sequence_context["source_player"] as CharacterFramePlayer
    var catch_direction := _direction_between(
        _live_view_anchor(source_view),
        projectile.position,
        int(source_view.get("direction", source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    )
    _play_unit_wave(source_view, catch_direction)
    # 原版只推进一次动画更新以显示Wave首帧, 随后的16个战斗更新拍保持该帧.
    source_player.pause()
    _play_attack_action_sound_for_player(
        source_player,
        BOOMERANG_CATCH_SOUND_ID,
        projectile.position.x
    )
    sequence_context["catch_recovery_pending"] = true
    _finish_boomerang_catch_recovery_async(sequence_context)

func _finish_boomerang_catch_recovery_async(sequence_context: Dictionary) -> void:
    await _wait_seconds(BOOMERANG_CATCH_RECOVERY_SECONDS)
    sequence_context["catch_recovery_pending"] = false

func _on_boomerang_returned(
    projectile: CombatBoomerangProjectile,
    sequence_context: Dictionary
) -> void:
    boomerang_projectiles.erase(projectile)
    sequence_context["returned"] = true

func _on_boomerang_projectile_tree_exited(
    projectile: CombatBoomerangProjectile,
    sequence_context: Dictionary
) -> void:
    boomerang_projectiles.erase(projectile)
    if sequence_context.get("projectile", null) == projectile:
        sequence_context["returned"] = true

func _resolve_boomerang_target_result_async(
    projectile: CombatBoomerangProjectile,
    job: Dictionary,
    sequence_context: Dictionary
) -> void:
    var source_view := sequence_context["source_view"] as Dictionary
    var source_player := sequence_context["source_player"] as CharacterFramePlayer
    var target_context := job["target_context"] as Dictionary
    var attack_context := {
        "event": job["event"],
        "source_token": sequence_context["source_token"],
        "source_view": source_view,
        "source_player": source_player,
        "target_contexts": [target_context] as Array[Dictionary],
        "applied_delta_keys": sequence_context["applied_delta_keys"],
        "complete_target_reactions": true,
        "target_reaction_tracker": {"pending": 0},
        "pause_source_during_hitstop": false,
        "accept_impacts": false,
        "source_results_applied": false,
        "pending_tasks": 0,
        "pending_hitstops": 0,
        "pending_special_results": 0,
    }
    target_context["finishing_hitstop"] = true
    var hitstop_target_contexts: Array[Dictionary] = []
    var hitstop_frames := _attack_hitstop_frame_count(target_context, true)
    if hitstop_frames > 0:
        target_context["hitstop_frames"] = hitstop_frames
        target_context["hitstop_finished"] = false
        hitstop_target_contexts.append(target_context)
    _play_attack_impact_for_target(attack_context, target_context, true)
    _start_attack_hitstop_async(attack_context, hitstop_target_contexts)
    _apply_attack_source_heals(attack_context)

    while int(attack_context.get("pending_hitstops", 0)) > 0 \
        or int(attack_context.get("pending_special_results", 0)) > 0:
        if not is_inside_tree():
            _finish_boomerang_target_result(sequence_context)
            return
        await get_tree().process_frame
    if projectile != null and is_instance_valid(projectile):
        projectile.resume_after_target()
    if bool(target_context.get("dodge", false)):
        _start_dodge_return_async(attack_context, target_context)
    elif not bool(target_context.get("death", false)) \
        and _view_alive(target_context["target_view"] as Dictionary):
        _start_living_target_finish_async(attack_context, target_context)

    while int(attack_context.get("pending_tasks", 0)) > 0 \
        or int(attack_context.get("pending_special_results", 0)) > 0 \
        or _target_reaction_tasks_pending(attack_context["target_reaction_tracker"] as Dictionary):
        if not is_inside_tree():
            _finish_boomerang_target_result(sequence_context)
            return
        await get_tree().process_frame
    _apply_event_remaining_state_deltas(
        job["event"],
        sequence_context["applied_delta_keys"],
        false
    )
    _finish_boomerang_target_result(sequence_context)

func _finish_boomerang_target_result(sequence_context: Dictionary) -> void:
    sequence_context["pending_results"] = maxi(
        0,
        int(sequence_context.get("pending_results", 0)) - 1
    )

# 弓在原站位按动作第12项连续创建箭体. 每支箭独立飞行并在到达时消费自己的
# 权威步骤, 发射游标与命中结果互不等待; 全部箭和受击结果结束后才退出本动作组.
func _play_bow_attack_sequence(step_group: Array) -> void:
    assert(_step_group_is_bow_attack(step_group), "弓攻击序列必须由同一角色的主动弓步骤组成.")
    if step_group.is_empty():
        return
    var source_key = step_group[0].get_actor_unit_key()
    var source_token := _unit_key_token(source_key)
    var source_view := _unit_view_by_key(source_key)
    var applied_delta_keys: Dictionary = {}
    if source_view.is_empty() or not _view_alive(source_view):
        for step in step_group:
            _apply_event_remaining_state_deltas([step], applied_delta_keys, false)
        return

    var group_reaction_state_by_target: Dictionary = {}
    var jobs: Array[Dictionary] = []
    for step in step_group:
        var step_event: Array = [step]
        var target_key_list := _event_target_key_list(step_event)
        assert(target_key_list.size() == 1, "弓的每个权威攻击步骤必须只有一个目标: count=%d." % target_key_list.size())
        if target_key_list.size() != 1:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_contexts := _build_attack_target_contexts(
            step_event,
            source_key,
            target_key_list,
            group_reaction_state_by_target
        )
        assert(target_contexts.size() == 1, "弓的每个权威攻击步骤必须解析到一个伤害目标: count=%d." % target_contexts.size())
        if target_contexts.size() != 1:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_view := target_contexts[0]["target_view"] as Dictionary
        jobs.append({
            "event": step_event,
            "target_context": target_contexts[0],
            "target_view": target_view,
            "direction": _direction_between(
                _view_anchor(source_view),
                _view_anchor(target_view),
                int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
            ),
        })
    if jobs.is_empty():
        return

    var source_player := _frame_player_from_view(source_view)
    assert(source_player is CharacterFramePlayer, "弓攻击来源必须使用角色播放器.")
    if not (source_player is CharacterFramePlayer):
        for job in jobs:
            _apply_event_remaining_state_deltas(job["event"], applied_delta_keys, false)
        return
    var sequence_context := {
        "source_token": source_token,
        "source_view": source_view,
        "source_player": source_player,
        "jobs": jobs,
        "next_job_index": 0,
        "pending_results": 0,
        "pending_direction": -1,
        "applied_delta_keys": applied_delta_keys,
    }
    var frame_callable := Callable(self, "_on_bow_attack_frame_entered").bind(sequence_context)
    source_player.frame_entered.connect(frame_callable)
    _play_unit_attack(source_view, int(jobs[0]["direction"]))
    assert(source_player.frame_ids.size() >= BOW_LAUNCH_FRAME_NUMBER, "弓攻击动作不足12项: count=%d." % source_player.frame_ids.size())

    while int(sequence_context["next_job_index"]) < jobs.size() or source_player.playing:
        if not is_inside_tree() or not is_instance_valid(source_player):
            if is_instance_valid(source_player) and source_player.frame_entered.is_connected(frame_callable):
                source_player.frame_entered.disconnect(frame_callable)
            return
        # 反射等并发表现若改写了来源动画, 仍以服务端已经下发的弓步骤为准继续发射.
        if not source_player.playing and int(sequence_context["next_job_index"]) < jobs.size():
            var next_job := jobs[int(sequence_context["next_job_index"])] as Dictionary
            _play_unit_attack(source_view, int(next_job["direction"]))
        await get_tree().process_frame
    if source_player.frame_entered.is_connected(frame_callable):
        source_player.frame_entered.disconnect(frame_callable)

    while int(sequence_context.get("pending_results", 0)) > 0:
        if not is_inside_tree():
            return
        await get_tree().process_frame

    # 箭可以按距离改变到达顺序. 表现结束后按服务端步骤顺序重放绝对after值,
    # 保证来源吸血或反射等跨箭差量最终仍落在权威末状态, 且不重复飘字.
    var authoritative_delta_keys: Dictionary = {}
    for job in jobs:
        _apply_event_remaining_state_deltas(job["event"], authoritative_delta_keys, false)
    if _view_alive(source_view):
        _play_unit_stand(source_view, int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))

func _on_bow_attack_frame_entered(
    frame_number: int,
    _frame_id: int,
    sequence_context: Dictionary
) -> void:
    var source_player := sequence_context.get("source_player", null) as CharacterFramePlayer
    var source_view := sequence_context.get("source_view", {}) as Dictionary
    if source_player == null or source_view.is_empty():
        return

    var pending_direction := int(sequence_context.get("pending_direction", -1))
    if frame_number == BOW_REWIND_FIRST_FRAME_NUMBER and pending_direction >= 0:
        _set_bow_attack_direction_preserving_sequence(source_view, pending_direction)
        sequence_context["pending_direction"] = -1

    var action_sound_id := _attack_action_sound_id(source_player, frame_number)
    if action_sound_id > 0:
        _play_attack_action_sound_for_player(
            source_player,
            action_sound_id,
            _live_view_anchor(source_view).x
        )
    if frame_number != BOW_LAUNCH_FRAME_NUMBER:
        return

    var jobs := sequence_context["jobs"] as Array[Dictionary]
    var job_index := int(sequence_context["next_job_index"])
    if job_index < 0 or job_index >= jobs.size():
        return
    var job := jobs[job_index] as Dictionary
    sequence_context["next_job_index"] = job_index + 1
    sequence_context["pending_results"] = int(sequence_context["pending_results"]) + 1
    var projectile := _spawn_bow_projectile(source_view, job["target_view"] as Dictionary)
    if projectile != null:
        projectile.arrived.connect(
            Callable(self, "_on_bow_projectile_arrived").bind(job, sequence_context),
            CONNECT_ONE_SHOT
        )
    else:
        _resolve_bow_projectile_result_async(job, sequence_context)

    if job_index + 1 >= jobs.size():
        return
    var next_direction := int(jobs[job_index + 1]["direction"])
    if next_direction != int(source_view.get("direction", next_direction)):
        sequence_context["pending_direction"] = next_direction
    source_player.rewind_sequence_cursor_after_current(BOW_SEQUENCE_REWIND_ENTRY_COUNT)

func _set_bow_attack_direction_preserving_sequence(source_view: Dictionary, direction: int) -> void:
    var player := _frame_player_from_view(source_view) as CharacterFramePlayer
    if player == null:
        return
    var character_id := int(source_view.get("unit_id", 0))
    var weapon_type := Constants.character_animation_weapon_type(
        int(source_view.get("weapon_type", GPB.CharacterWeaponType.CharacterWeaponType_Unarmed))
    )
    var character_entry: ConfigCharacter.Entry = GCfgMgr.character.get_by_id(character_id)
    assert(character_entry != null, "弓角色配置不存在: character=%d." % character_id)
    if character_entry == null:
        return
    var play_info := character_entry.get_play_info(
        direction,
        weapon_type,
        GPB.CharacterAction.CharacterAction_Attack
    )
    assert(play_info.ids.size() == player.frame_ids.size(), "弓切换方向后的攻击序列长度变化: before=%d after=%d." % [player.frame_ids.size(), play_info.ids.size()])
    if play_info.ids.size() != player.frame_ids.size():
        return
    player.atlas = character_entry.atlas
    player.frame_by_id = character_entry.frame_by_id
    player.frame_ids = play_info.ids
    player.speed = play_info.frames_per_second
    player.attack_action_sound_frame_numbers = play_info.attack_action_sound_frame_numbers.duplicate()
    player.attack_action_sound_ids = play_info.attack_action_sound_ids.duplicate()
    player.attack_impact_frame_numbers = play_info.attack_impact_frame_numbers.duplicate()
    player.attack_impact_sound_ids = play_info.attack_impact_sound_ids.duplicate()
    player.queue_redraw()
    source_view["direction"] = direction

func _spawn_bow_projectile(
    source_view: Dictionary,
    target_view: Dictionary
) -> CombatBowProjectile:
    var root := unit_root
    if root == null:
        root = get_node_or_null("UnitRoot") as Node2D
    assert(root != null, "战斗场景缺少UnitRoot, 无法创建弓箭.")
    if root == null:
        return null
    var projectile := CombatBowProjectile.new()
    projectile.name = "BowProjectile"
    root.add_child(projectile)
    if not projectile.launch(
        _live_view_anchor(source_view),
        _live_view_anchor(target_view),
        Callable(self, "_live_view_anchor").bind(target_view)
    ):
        projectile.queue_free()
        return null
    bow_projectiles.append(projectile)
    projectile.tree_exited.connect(
        Callable(self, "_on_bow_projectile_tree_exited").bind(projectile),
        CONNECT_ONE_SHOT
    )
    return projectile

func _on_bow_projectile_tree_exited(projectile: CombatBowProjectile) -> void:
    bow_projectiles.erase(projectile)

func _on_bow_projectile_arrived(
    projectile: CombatBowProjectile,
    job: Dictionary,
    sequence_context: Dictionary
) -> void:
    bow_projectiles.erase(projectile)
    _resolve_bow_projectile_result_async(job, sequence_context)

func _resolve_bow_projectile_result_async(
    job: Dictionary,
    sequence_context: Dictionary
) -> void:
    var source_view := sequence_context["source_view"] as Dictionary
    var source_player := sequence_context["source_player"] as CharacterFramePlayer
    var target_context := job["target_context"] as Dictionary
    var attack_context := {
        "event": job["event"],
        "source_token": sequence_context["source_token"],
        "source_view": source_view,
        "source_player": source_player,
        "target_contexts": [target_context] as Array[Dictionary],
        "applied_delta_keys": sequence_context["applied_delta_keys"],
        "complete_target_reactions": true,
        "target_reaction_tracker": {"pending": 0},
        "pause_source_during_hitstop": false,
        "accept_impacts": false,
        "source_results_applied": false,
        "pending_tasks": 0,
        "pending_hitstops": 0,
        "pending_special_results": 0,
    }
    target_context["finishing_hitstop"] = true
    var hitstop_target_contexts: Array[Dictionary] = []
    var hitstop_frames := _attack_hitstop_frame_count(target_context, true)
    if hitstop_frames > 0:
        target_context["hitstop_frames"] = hitstop_frames
        target_context["hitstop_finished"] = false
        hitstop_target_contexts.append(target_context)
    _play_attack_impact_for_target(attack_context, target_context, true)
    _start_attack_hitstop_async(attack_context, hitstop_target_contexts)
    _apply_attack_source_heals(attack_context)

    while int(attack_context.get("pending_hitstops", 0)) > 0 \
        or int(attack_context.get("pending_special_results", 0)) > 0:
        if not is_inside_tree():
            _finish_bow_projectile_result(sequence_context)
            return
        await get_tree().process_frame
    if bool(target_context.get("dodge", false)):
        _start_dodge_return_async(attack_context, target_context)
    elif not bool(target_context.get("death", false)) \
        and _view_alive(target_context["target_view"] as Dictionary):
        _start_living_target_finish_async(attack_context, target_context)

    while int(attack_context.get("pending_tasks", 0)) > 0 \
        or int(attack_context.get("pending_special_results", 0)) > 0 \
        or _target_reaction_tasks_pending(attack_context["target_reaction_tracker"] as Dictionary):
        if not is_inside_tree():
            _finish_bow_projectile_result(sequence_context)
            return
        await get_tree().process_frame
    _apply_event_remaining_state_deltas(
        job["event"],
        sequence_context["applied_delta_keys"],
        false
    )
    _finish_bow_projectile_result(sequence_context)

func _finish_bow_projectile_result(sequence_context: Dictionary) -> void:
    sequence_context["pending_results"] = maxi(
        0,
        int(sequence_context.get("pending_results", 0)) - 1
    )

# 投掷斧的每个服务端攻击步骤各自完整执行一次Throw、飞行和结算.
# 角色始终留在阵位, 多段攻击严格保持服务端步骤顺序, 最后只恢复一次Stand.
func _play_throwing_axe_attack_sequence(step_group: Array) -> void:
    assert(_step_group_is_throwing_axe_attack(step_group), "投掷斧序列必须由同一角色的主动直接攻击组成.")
    if step_group.is_empty():
        return
    var source_key = step_group[0].get_actor_unit_key()
    var source_token := _unit_key_token(source_key)
    var source_view := _unit_view_by_key(source_key)
    var applied_delta_keys: Dictionary = {}
    if source_view.is_empty() or not _view_alive(source_view):
        for step in step_group:
            _apply_event_remaining_state_deltas([step], applied_delta_keys, false)
        return

    var source_player := _frame_player_from_view(source_view)
    assert(source_player is CharacterFramePlayer, "投掷斧攻击来源必须使用角色播放器.")
    if not (source_player is CharacterFramePlayer):
        for step in step_group:
            _apply_event_remaining_state_deltas([step], applied_delta_keys, false)
        return
    var group_reaction_state_by_target: Dictionary = {}
    for step in step_group:
        var step_event: Array = [step]
        if not _view_alive(source_view):
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_key_list := _event_target_key_list(step_event)
        assert(target_key_list.size() == 1, "投掷斧的每个权威攻击步骤必须只有一个目标: count=%d." % target_key_list.size())
        if target_key_list.size() != 1:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_contexts := _build_attack_target_contexts(
            step_event,
            source_key,
            target_key_list,
            group_reaction_state_by_target
        )
        assert(target_contexts.size() == 1, "投掷斧的每个权威攻击步骤必须解析到一个伤害目标: count=%d." % target_contexts.size())
        if target_contexts.size() != 1:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_view := target_contexts[0]["target_view"] as Dictionary
        var throw_direction := _direction_between(
            _live_view_anchor(source_view),
            _live_view_anchor(target_view),
            int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )
        var job := {
            "event": step_event,
            "target_context": target_contexts[0],
            "target_view": target_view,
        }
        var sequence_context := {
            "source_token": source_token,
            "source_view": source_view,
            "source_player": source_player,
            "job": job,
            "release_frame_number": _throw_release_frame_number(
                source_view,
                throw_direction,
                "投掷斧"
            ),
            "launched": false,
            "arrived": false,
            "finished": false,
            "result_started": false,
            "pending_results": 0,
            "projectile": null,
            "applied_delta_keys": applied_delta_keys,
        }
        var frame_callable := Callable(self, "_on_throwing_axe_frame_entered").bind(sequence_context)
        source_player.frame_entered.connect(frame_callable)
        _play_unit_throw(source_view, throw_direction)
        while not bool(sequence_context["launched"]) and source_player.playing:
            if not is_inside_tree() or not is_instance_valid(source_player):
                if is_instance_valid(source_player) and source_player.frame_entered.is_connected(frame_callable):
                    source_player.frame_entered.disconnect(frame_callable)
                return
            await get_tree().process_frame
        if source_player.frame_entered.is_connected(frame_callable):
            source_player.frame_entered.disconnect(frame_callable)
        if not bool(sequence_context["launched"]):
            _launch_throwing_axe_for_sequence(sequence_context)
        # 近目标可能在Throw收势前到达. 若反伤等权威结果接管了来源动作并切到
        # 循环姿态, 不能继续等待已经被替换的Throw完成信号.
        while is_instance_valid(source_player) and source_player.playing and not source_player.loop:
            if not is_inside_tree() or not is_instance_valid(source_player):
                return
            await get_tree().process_frame
        if not is_instance_valid(source_player):
            return
        while int(sequence_context["pending_results"]) > 0 \
            or not bool(sequence_context["finished"]):
            if not is_inside_tree():
                return
            await get_tree().process_frame

    if _view_alive(source_view):
        _play_unit_stand(
            source_view,
            int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )

func _on_throwing_axe_frame_entered(
    frame_number: int,
    _frame_id: int,
    sequence_context: Dictionary
) -> void:
    var source_player := sequence_context.get("source_player", null) as CharacterFramePlayer
    var source_view := sequence_context.get("source_view", {}) as Dictionary
    if source_player == null or source_view.is_empty():
        return
    var action_sound_id := _throw_action_sound_id(source_player, frame_number)
    if action_sound_id > 0:
        _play_attack_action_sound_for_player(
            source_player,
            action_sound_id,
            _live_view_anchor(source_view).x
        )
    if frame_number == int(sequence_context["release_frame_number"]):
        _launch_throwing_axe_for_sequence(sequence_context)

func _launch_throwing_axe_for_sequence(sequence_context: Dictionary) -> void:
    if bool(sequence_context["launched"]):
        return
    sequence_context["launched"] = true
    var job := sequence_context["job"] as Dictionary
    var projectile := _spawn_throwing_axe_projectile(
        sequence_context["source_view"] as Dictionary,
        job["target_view"] as Dictionary
    )
    sequence_context["projectile"] = projectile
    sequence_context["pending_results"] = 1
    if projectile == null:
        sequence_context["finished"] = true
        _start_throwing_axe_result(sequence_context)
        return
    projectile.arrived.connect(
        Callable(self, "_on_throwing_axe_arrived").bind(sequence_context),
        CONNECT_ONE_SHOT
    )
    projectile.tree_exited.connect(
        Callable(self, "_on_throwing_axe_tree_exited").bind(projectile, sequence_context),
        CONNECT_ONE_SHOT
    )

func _spawn_throwing_axe_projectile(
    source_view: Dictionary,
    target_view: Dictionary
) -> CombatThrowingAxeProjectile:
    var root := unit_root
    if root == null:
        root = get_node_or_null("UnitRoot") as Node2D
    assert(root != null, "战斗场景缺少UnitRoot, 无法创建投掷斧.")
    if root == null:
        return null
    var projectile := CombatThrowingAxeProjectile.new()
    projectile.name = "ThrowingAxeProjectile"
    root.add_child(projectile)
    if not projectile.launch(
        _live_view_anchor(source_view),
        _live_view_anchor(target_view),
        Callable(self, "_live_view_anchor").bind(target_view)
    ):
        projectile.queue_free()
        return null
    throwing_axe_projectiles.append(projectile)
    return projectile

func _on_throwing_axe_arrived(
    _projectile: CombatThrowingAxeProjectile,
    sequence_context: Dictionary
) -> void:
    sequence_context["arrived"] = true
    _start_throwing_axe_result(sequence_context)

func _on_throwing_axe_tree_exited(
    projectile: CombatThrowingAxeProjectile,
    sequence_context: Dictionary
) -> void:
    throwing_axe_projectiles.erase(projectile)
    sequence_context["finished"] = true
    # 清场或节点异常退出时仍消费对应权威结果, 避免动作组永久等待.
    _start_throwing_axe_result(sequence_context)

func _start_throwing_axe_result(sequence_context: Dictionary) -> void:
    if bool(sequence_context.get("result_started", false)):
        return
    sequence_context["result_started"] = true
    _resolve_throwing_axe_projectile_result_async(
        sequence_context["job"] as Dictionary,
        sequence_context
    )

func _resolve_throwing_axe_projectile_result_async(
    job: Dictionary,
    sequence_context: Dictionary
) -> void:
    # 投掷斧与弓箭共享权威命中、闪避、伤害、死亡和剩余状态差量处理.
    await _resolve_bow_projectile_result_async(job, sequence_context)

# 投掷石的每个服务端攻击步骤各自完整执行一次Throw、飞行、结算和碎裂.
# 角色始终留在阵位, 多段攻击严格保持服务端步骤顺序, 最后只恢复一次Stand.
func _play_throwing_stone_attack_sequence(step_group: Array) -> void:
    assert(_step_group_is_throwing_stone_attack(step_group), "投掷石序列必须由同一角色的主动直接攻击组成.")
    if step_group.is_empty():
        return
    var source_key = step_group[0].get_actor_unit_key()
    var source_token := _unit_key_token(source_key)
    var source_view := _unit_view_by_key(source_key)
    var applied_delta_keys: Dictionary = {}
    if source_view.is_empty() or not _view_alive(source_view):
        for step in step_group:
            _apply_event_remaining_state_deltas([step], applied_delta_keys, false)
        return

    var source_player := _frame_player_from_view(source_view)
    assert(source_player is CharacterFramePlayer, "投掷石攻击来源必须使用角色播放器.")
    if not (source_player is CharacterFramePlayer):
        for step in step_group:
            _apply_event_remaining_state_deltas([step], applied_delta_keys, false)
        return
    var group_reaction_state_by_target: Dictionary = {}
    for step in step_group:
        var step_event: Array = [step]
        if not _view_alive(source_view):
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_key_list := _event_target_key_list(step_event)
        assert(target_key_list.size() == 1, "投掷石的每个权威攻击步骤必须只有一个目标: count=%d." % target_key_list.size())
        if target_key_list.size() != 1:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_contexts := _build_attack_target_contexts(
            step_event,
            source_key,
            target_key_list,
            group_reaction_state_by_target
        )
        assert(target_contexts.size() == 1, "投掷石的每个权威攻击步骤必须解析到一个伤害目标: count=%d." % target_contexts.size())
        if target_contexts.size() != 1:
            _apply_event_remaining_state_deltas(step_event, applied_delta_keys, false)
            continue
        var target_view := target_contexts[0]["target_view"] as Dictionary
        var throw_direction := _direction_between(
            _live_view_anchor(source_view),
            _live_view_anchor(target_view),
            int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )
        var job := {
            "event": step_event,
            "target_context": target_contexts[0],
            "target_view": target_view,
        }
        var sequence_context := {
            "source_token": source_token,
            "source_view": source_view,
            "source_player": source_player,
            "job": job,
            "release_frame_number": _throw_release_frame_number(
                source_view,
                throw_direction,
				"投掷石"
            ),
            "launched": false,
            "arrived": false,
            "finished": false,
            "result_started": false,
            "pending_results": 0,
            "projectile": null,
            "applied_delta_keys": applied_delta_keys,
        }
        var frame_callable := Callable(self, "_on_throwing_stone_frame_entered").bind(sequence_context)
        source_player.frame_entered.connect(frame_callable)
        _play_unit_throw(source_view, throw_direction)
        while not bool(sequence_context["launched"]) and source_player.playing:
            if not is_inside_tree() or not is_instance_valid(source_player):
                if is_instance_valid(source_player) and source_player.frame_entered.is_connected(frame_callable):
                    source_player.frame_entered.disconnect(frame_callable)
                return
            await get_tree().process_frame
        if source_player.frame_entered.is_connected(frame_callable):
            source_player.frame_entered.disconnect(frame_callable)
        if not bool(sequence_context["launched"]):
            _launch_throwing_stone_for_sequence(sequence_context)
        # 近目标可能在Throw收势前到达. 若反伤等权威结果接管了来源动作并切到
        # 循环姿态, 不能继续等待已经被替换的Throw完成信号.
        while is_instance_valid(source_player) and source_player.playing and not source_player.loop:
            if not is_inside_tree() or not is_instance_valid(source_player):
                return
            await get_tree().process_frame
        if not is_instance_valid(source_player):
            return
        while int(sequence_context["pending_results"]) > 0 \
            or not bool(sequence_context["finished"]):
            if not is_inside_tree():
                return
            await get_tree().process_frame

    if _view_alive(source_view):
        _play_unit_stand(
            source_view,
            int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )

func _on_throwing_stone_frame_entered(
    frame_number: int,
    _frame_id: int,
    sequence_context: Dictionary
) -> void:
    var source_player := sequence_context.get("source_player", null) as CharacterFramePlayer
    var source_view := sequence_context.get("source_view", {}) as Dictionary
    if source_player == null or source_view.is_empty():
        return
    var action_sound_id := _throw_action_sound_id(source_player, frame_number)
    if action_sound_id > 0:
        _play_attack_action_sound_for_player(
            source_player,
            action_sound_id,
            _live_view_anchor(source_view).x
        )
    if frame_number == int(sequence_context["release_frame_number"]):
        _launch_throwing_stone_for_sequence(sequence_context)

func _launch_throwing_stone_for_sequence(sequence_context: Dictionary) -> void:
    if bool(sequence_context["launched"]):
        return
    sequence_context["launched"] = true
    var job := sequence_context["job"] as Dictionary
    var projectile := _spawn_throwing_stone_projectile(
        sequence_context["source_view"] as Dictionary,
        job["target_view"] as Dictionary
    )
    sequence_context["projectile"] = projectile
    sequence_context["pending_results"] = 1
    if projectile == null:
        sequence_context["finished"] = true
        _start_throwing_stone_result(sequence_context)
        return
    projectile.arrived.connect(
        Callable(self, "_on_throwing_stone_arrived").bind(sequence_context),
        CONNECT_ONE_SHOT
    )
    projectile.finished.connect(
        Callable(self, "_on_throwing_stone_finished").bind(sequence_context),
        CONNECT_ONE_SHOT
    )
    projectile.tree_exited.connect(
        Callable(self, "_on_throwing_stone_tree_exited").bind(projectile, sequence_context),
        CONNECT_ONE_SHOT
    )

func _spawn_throwing_stone_projectile(
    source_view: Dictionary,
    target_view: Dictionary
) -> CombatThrowingStoneProjectile:
    var root := unit_root
    if root == null:
        root = get_node_or_null("UnitRoot") as Node2D
    assert(root != null, "战斗场景缺少UnitRoot, 无法创建投掷石.")
    if root == null:
        return null
    var projectile := CombatThrowingStoneProjectile.new()
    projectile.name = "ThrowingStoneProjectile"
    root.add_child(projectile)
    if not projectile.launch(
        _live_view_anchor(source_view),
        _live_view_anchor(target_view),
        Callable(self, "_live_view_anchor").bind(target_view)
    ):
        projectile.queue_free()
        return null
    throwing_stone_projectiles.append(projectile)
    return projectile

func _on_throwing_stone_arrived(
    _projectile: CombatThrowingStoneProjectile,
    sequence_context: Dictionary
) -> void:
    sequence_context["arrived"] = true
    _start_throwing_stone_result(sequence_context)

func _on_throwing_stone_finished(
    _projectile: CombatThrowingStoneProjectile,
    sequence_context: Dictionary
) -> void:
    sequence_context["finished"] = true

func _on_throwing_stone_tree_exited(
    projectile: CombatThrowingStoneProjectile,
    sequence_context: Dictionary
) -> void:
    throwing_stone_projectiles.erase(projectile)
    sequence_context["finished"] = true
    # 清场或节点异常退出时仍消费对应权威结果, 避免动作组永久等待.
    _start_throwing_stone_result(sequence_context)

func _start_throwing_stone_result(sequence_context: Dictionary) -> void:
    if bool(sequence_context.get("result_started", false)):
        return
    sequence_context["result_started"] = true
    _resolve_throwing_stone_projectile_result_async(
        sequence_context["job"] as Dictionary,
        sequence_context
    )

func _resolve_throwing_stone_projectile_result_async(
    job: Dictionary,
    sequence_context: Dictionary
) -> void:
    # 投掷石与弓箭共享权威命中、闪避、伤害、死亡和剩余状态差量处理.
    await _resolve_bow_projectile_result_async(job, sequence_context)

# 主动近战和随后反击共用一条原版动作链. 中间步骤只切换攻守方动作,
# 最终受击已将主动攻击者送回原阵位时只清理注视; 其他结果仍统一执行归位等待和移动.
func _return_melee_chain_source(source_key) -> void:
    var source_view := _unit_view_by_key(source_key)
    if source_view.is_empty() or not _view_alive(source_view) \
        or _view_anchor(source_view).is_equal_approx(_home_anchor(source_view)):
        _clear_action_focus(false)
        return
    _set_action_focus_source(source_key, source_view)
    var attack_context := {
        "pending_tasks": 1,
    }
    await _finish_source_return_async(attack_context, source_view, true)

# 合击的成员顺序来自CombatEvent.declared_source_unit_key_list. 协议只提供逻辑事实,
# 接近、逐人攻击和归位的并发关系由客户端在这里自行编排.
func _play_combo_event(event) -> void:
    var source_keys: Array = event.get_declared_source_unit_key_list()
    # 服务端先结算全部合击成员的行动前毒伤. 必须在接近敌人前按顺序播放,
    # 并从成员攻击列表中排除, 防止把状态步骤的自身目标当作合击接近目标.
    var all_steps: Array = event.get_action_step_list()
    var first_action_index := 0
    while first_action_index < all_steps.size():
        var status_step = all_steps[first_action_index]
        if status_step == null or int(status_step.get_cause()) != GPB.CombatActionCause.CombatActionCause_Status:
            break
        await _play_event_animation([status_step])
        first_action_index += 1
    var action_steps := all_steps.slice(first_action_index)
    # 声明目标保留状态处理前的玩家选择, 目标死亡后可以与实际结算目标不同.
    # 合击接近和成员播放必须统一使用首名成员ActionStep中的权威实际目标.
    var target_keys: Array = _event_target_key_list(action_steps)
    if source_keys.is_empty() or target_keys.is_empty():
        for step_group in _combat_step_groups(action_steps):
            await _play_event_animation(step_group)
        return

    var approach_counter := {"remaining": 0}
    var focus_started := false
    var group_reaction_state_by_target: Dictionary = {}
    var primary_target_view := _unit_view_by_key(target_keys[0])
    if not primary_target_view.is_empty():
        for source_key in source_keys:
            var source_view := _unit_view_by_key(source_key)
            if source_view.is_empty() or not _view_alive(source_view):
                continue
            if not focus_started:
                _set_action_focus_source(source_key, source_view)
                focus_started = true
            approach_counter["remaining"] = int(approach_counter["remaining"]) + 1
            _move_combo_source_async(source_view, primary_target_view, approach_counter)
    await _wait_for_task_counter(approach_counter)

    var member_counter := {"remaining": 0}
    for source_index in range(source_keys.size()):
        var source_key = source_keys[source_index]
        var member_steps := _combo_member_steps(action_steps, source_keys, source_index)
        var handoff_counter := {"remaining": 1, "released": false}
        var current_source_view := _unit_view_by_key(source_key)
        if not current_source_view.is_empty() and _view_alive(current_source_view):
            _set_action_focus_source(source_key, current_source_view)

        # 原版在非末成员的最后命中事件直接启动下一成员, 当前成员继续完成
        # 命中停顿、余下攻击动画、收招等待和归位, 两条成员状态机彼此独立.
        member_counter["remaining"] = int(member_counter["remaining"]) + 1
        _play_combo_member_async(
            source_key,
            member_steps,
            target_keys,
            member_counter,
            source_index == source_keys.size() - 1,
            group_reaction_state_by_target,
            handoff_counter
        )
        await _wait_for_task_counter(handoff_counter)

    await _wait_for_task_counter(member_counter)

    _clear_action_focus(false)

func _combo_member_steps(event, source_keys: Array, member_index: int) -> Array:
    var result: Array = []
    var active_member_index := -1
    for step in _action_step_list(event):
        if step == null:
            continue
        var step_source_index := _combo_source_index(source_keys, step.get_actor_unit_key())
        if step_source_index >= 0:
            active_member_index = step_source_index
        if active_member_index == member_index:
            result.append(step)
    return result

func _combo_source_index(source_keys: Array, source_key) -> int:
    if source_key == null:
        return -1
    var source_token := _unit_key_token(source_key)
    for index in range(source_keys.size()):
        if _unit_key_token(source_keys[index]) == source_token:
            return index
    return -1

func _move_combo_source_async(source_view: Dictionary, target_view: Dictionary, counter: Dictionary) -> void:
    await _move_unit_view_to_attack_range(source_view, target_view)
    # 原版合击成员到达攻击位置后会进入站立等待, 并保持接近目标后的朝向.
    # 只有成员归位完成时才恢复阵营默认朝向.
    _play_unit_stand(
        source_view,
        int(source_view.get("direction", source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    )
    counter["remaining"] = maxi(0, int(counter["remaining"]) - 1)

func _return_combo_source_async(source_view: Dictionary, counter: Dictionary) -> void:
    if not _view_alive(source_view):
        counter["remaining"] = maxi(0, int(counter["remaining"]) - 1)
        return
    var wait_completed: bool = await _wait_original_battle_updates(ATTACK_RETURN_WAIT_UPDATES)
    if not wait_completed or not _view_alive(source_view):
        counter["remaining"] = maxi(0, int(counter["remaining"]) - 1)
        return
    var home_anchor := _home_anchor(source_view)
    var direction := _direction_between(
        _view_anchor(source_view),
        home_anchor,
        int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
    )
    await _move_unit_view_to(source_view, home_anchor, direction)
    if _view_alive(source_view):
        _play_unit_stand(source_view, int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    counter["remaining"] = maxi(0, int(counter["remaining"]) - 1)

func _play_combo_member_async(
    source_key,
    member_steps: Array,
    target_keys: Array,
    counter: Dictionary,
    is_terminal_member: bool = true,
    group_reaction_state_by_target: Dictionary = {},
    handoff_counter: Dictionary = {}
) -> void:
    var source_view := _unit_view_by_key(source_key)
    var action_group: Array = []
    var action_group_index := -1
    var member_groups := _combat_step_groups(member_steps)
    for group_index in range(member_groups.size()):
        var step_group = member_groups[group_index]
        if _event_has_effect_kind(step_group, GPB.CombatEffect.DetailCase.DAMAGE):
            action_group = step_group
            action_group_index = group_index
            break
    if action_group.is_empty() and not member_groups.is_empty():
        action_group = member_groups[0]
        action_group_index = 0

    var action_group_consumed := false
    if not source_view.is_empty() and _view_alive(source_view):
        var target_view := _unit_view_by_key(target_keys[0])
        if not target_view.is_empty():
            var source_player := _frame_player_from_view(source_view)
            var direction := _direction_between(
                _view_anchor(source_view),
                _view_anchor(target_view),
                int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
            )
            if not action_group.is_empty():
                var applied_delta_keys: Dictionary = {}
                # 合击每个成员都携带Damage表现结果. 前序成员的displayed_damage为0且没有HP差量,
                # 因而复用完整攻击帧回调, 但不显示伤害数字或修改单位状态.
                var target_contexts := _build_attack_target_contexts(
                    action_group,
                    source_key,
                    target_keys,
                    group_reaction_state_by_target
                )
                if not target_contexts.is_empty():
                    await _play_attack_source(
                        action_group,
                        source_key,
                        source_view,
                        target_contexts,
                        applied_delta_keys,
                        false,
                        false,
                        is_terminal_member,
                        is_terminal_member,
                        {},
                        handoff_counter
                    )
                    action_group_consumed = true
            if not action_group_consumed and source_player != null:
                _play_unit_attack(source_view, direction)
                await _wait_for_player_playback(source_player)

    if not action_group_consumed and not action_group.is_empty():
        var primary_step = _event_primary_step(action_group)
        var derived_group := action_group
        if primary_step != null \
            and primary_step.get_effect_list().is_empty():
            derived_group = []
        if not derived_group.is_empty():
            await _play_event_animation(derived_group)

    for group_index in range(member_groups.size()):
        if group_index == action_group_index:
            continue
        await _play_event_animation(member_groups[group_index])
    _release_combo_handoff(handoff_counter)
    if not source_view.is_empty() and _view_alive(source_view):
        await _return_combo_source_async(source_view, counter)
        return
    counter["remaining"] = maxi(0, int(counter["remaining"]) - 1)

func _release_combo_handoff(handoff_counter: Dictionary) -> void:
    if handoff_counter.is_empty() or bool(handoff_counter.get("released", false)):
        return
    handoff_counter["released"] = true
    handoff_counter["remaining"] = maxi(0, int(handoff_counter.get("remaining", 0)) - 1)

func _wait_for_task_counter(counter: Dictionary) -> void:
    while int(counter.get("remaining", 0)) > 0:
        if not is_inside_tree():
            counter["remaining"] = 0
            return
        await get_tree().process_frame

func _play_event_animation(event) -> void:
    var primary_step = _event_primary_step(event)
    if primary_step == null:
        return
    var applied_delta_keys: Dictionary = {}
    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.UNIT_ENTER) \
        or _event_has_switch_unit_leave(event):
        await _play_pet_switch_event(event)
        return
    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.GUARD):
        _play_defense_event(event, applied_delta_keys)
        return

    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.ESCAPE):
        await _play_escape_event(event, applied_delta_keys)
        return
    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.CAPTURE):
        await _play_capture_event(event, applied_delta_keys)
        return
    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.ABDUCT):
        await _play_abduct_event(event, applied_delta_keys)
        return
    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.VISIBILITY):
        await _play_earth_round_event(event, applied_delta_keys)
        return
    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.EQUIPMENT_CHANGED):
        await _play_equipment_changed_event(event, applied_delta_keys)
        return
    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.ITEM_USED):
        await _play_item_event(event, applied_delta_keys)
        return
    var event_kind := int(primary_step.get_cause())
    if event_kind == GPB.CombatActionCause.CombatActionCause_Status:
        await _play_status_event(event, applied_delta_keys)
        return
    if event_kind not in [
        GPB.CombatActionCause.CombatActionCause_Active,
        GPB.CombatActionCause.CombatActionCause_Counter,
    ]:
        _apply_event_remaining_state_deltas(event, applied_delta_keys)
        return

    if _event_is_cast(event):
        await _play_cast_event(event, applied_delta_keys)
        return

    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.DAMAGE):
        await _play_attack_event(event, applied_delta_keys)
        return

    # 待机等无效果步骤只同步权威状态, 不创建提示或切换单位动作.
    _apply_event_remaining_state_deltas(event, applied_delta_keys)

func _play_equipment_changed_event(event, applied_delta_keys: Dictionary) -> void:
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.EQUIPMENT_CHANGED:
            continue
        var detail = effect.get_equipment_changed()
        if detail == null or int(detail.get_result()) != GPB.CombatEquipmentChangeResult.CombatEquipmentChangeResult_Success:
            _append_action_log("更换装备失败.")
            continue
        var affected_keys: Array = effect.get_affected_unit_key_list()
        if affected_keys.is_empty():
            continue
        var token := _unit_key_token(affected_keys[0])
        var state: Dictionary = unit_state_by_token.get(token, {})
        var unit = null
        if battle_start != null:
            for candidate in battle_start.get_unit_list():
                if candidate != null and _unit_key_token(candidate.get_key()) == token:
                    unit = candidate
                    break
        if unit != null and detail.get_equipment() != null and detail.get_attribute() != null:
            unit.clear_equipment()
            unit.new_equipment().from_bytes(detail.get_equipment().to_bytes())
            unit.set_weapon_type(detail.get_weapon_type())
            unit.clear_attribute()
            unit.new_attribute().from_bytes(detail.get_attribute().to_bytes())
            state["max_hp"] = int(detail.get_attribute().get_hp())
            state["max_mp"] = int(detail.get_attribute().get_max_mp())
            unit_state_by_token[token] = state
            # 战斗表现和攻击分支读取unit_view中的武器类型, 不能只更新协议快照.
            # 原版BN换装状态会先应用新武器形象, 面向原站立方向的反向
            # 完整播放一次Throw, 动作结束后再按原方向恢复Stand.
            var unit_view_value = unit_view_by_token.get(token, null)
            if unit_view_value is Dictionary:
                var unit_view := unit_view_value as Dictionary
                unit_view["weapon_type"] = int(detail.get_weapon_type())
                if not bool(unit_view.get("is_pet", false)) and _view_alive(unit_view):
                    var stand_direction := int(unit_view.get(
                        "direction",
                        unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)
                    ))
                    var throw_direction := ((stand_direction - 1 + 4) % 8) + 1
                    _play_unit_throw(unit_view, throw_direction)
                    await _wait_for_player_playback(_frame_player_from_view(unit_view))
                    if _view_alive(unit_view):
                        _play_unit_stand(unit_view, stand_direction)
            _refresh_unit_status_bar(token)
            _append_action_log("%s更换了装备." % _unit_label_by_key(affected_keys[0]))
        _apply_single_effect_state_deltas(event, effect, [token], applied_delta_keys)
    _apply_event_remaining_state_deltas(event, applied_delta_keys)

func _event_has_switch_unit_leave(event) -> bool:
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.UNIT_LEAVE:
            continue
        var unit_leave = effect.get_unit_leave()
        if unit_leave != null and int(unit_leave.get_reason()) \
            == GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Switch:
            return true
    return false

# 换宠严格按服务端效果列表执行. 提示随对应宠物的移动结束,
# 收回到主人后才移除旧宠, 放出从主人位置走到原站位后才显示状态条.
func _play_pet_switch_event(event) -> void:
    for step in event:
        if step == null:
            continue
        var owner_view := _unit_view_by_key(step.get_actor_unit_key())
        for effect in _step_result_list(step):
            if effect == null:
                continue
            match int(effect.get_detail_case()):
                GPB.CombatEffect.DetailCase.UNIT_LEAVE:
                    var unit_leave = effect.get_unit_leave()
                    if unit_leave == null or int(unit_leave.get_reason()) \
                        != GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Switch:
                        continue
                    var recall_prompt := _spawn_pet_switch_prompt(PET_RECALL_PROMPT_EFFECT_ID, owner_view)
                    for key in effect.get_affected_unit_key_list():
                        var pet_view := _unit_view_by_key(key)
                        if _frame_player_from_view(owner_view) != null and not pet_view.is_empty():
                            _play_sound_stream_at_x(
                                PET_SWITCH_SOUND_ID, OriginalAudioCatalog.sfx_stream(PET_SWITCH_SOUND_ID),
                                "收回宠物", _live_view_anchor(pet_view).x
                            )
                        if _frame_player_from_view(owner_view) != null and not pet_view.is_empty() \
                            and await _wait_original_battle_updates(PET_SWITCH_WAIT_UPDATES):
                            var owner_anchor := _live_view_anchor(owner_view)
                            var direction := _direction_between(
                                _live_view_anchor(pet_view), owner_anchor,
                                int(pet_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
                            )
                            await _move_unit_view_to(
                                pet_view, owner_anchor, direction, false,
                                PET_SWITCH_PIXELS_PER_UPDATE / GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
                            )
                        _remove_combat_unit_from_battle(key, GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Switch)
                    _finish_pet_switch_prompt(recall_prompt)
                GPB.CombatEffect.DetailCase.UNIT_ENTER:
                    var unit_enter = effect.get_unit_enter()
                    if unit_enter == null or unit_enter.get_unit() == null:
                        push_error("换宠 UnitEnter 缺少单位快照: battle=%s." % battle_id)
                        continue
                    var deploy_prompt := _spawn_pet_switch_prompt(PET_DEPLOY_PROMPT_EFFECT_ID, owner_view)
                    var new_view := _enter_switched_pet(unit_enter.get_unit())
                    var new_player := _frame_player_from_view(new_view)
                    if new_player != null:
                        if _frame_player_from_view(owner_view) != null:
                            var start_anchor := _live_view_anchor(owner_view)
                            var home_anchor := _home_anchor(new_view)
                            _set_view_anchor(new_view, start_anchor)
                            new_player.visible = true
                            _play_sound_stream_at_x(
                                PET_SWITCH_SOUND_ID, OriginalAudioCatalog.sfx_stream(PET_SWITCH_SOUND_ID),
                                "放出宠物", start_anchor.x
                            )
                            if await _wait_original_battle_updates(PET_SWITCH_WAIT_UPDATES) \
                                and _frame_player_from_view(owner_view) != null:
                                var direction := _direction_between(
                                    start_anchor, home_anchor,
                                    int(new_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
                                )
                                await _move_unit_view_to(
                                    new_view, home_anchor, direction, false,
                                    PET_SWITCH_PIXELS_PER_UPDATE / GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
                                )
                        else:
                            new_player.visible = true
                        if is_inside_tree() and is_instance_valid(new_player):
                            _play_unit_stand(new_view, int(new_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
                            _create_unit_status_bars([unit_enter.get_unit()])
                    _finish_pet_switch_prompt(deploy_prompt)

func _spawn_pet_switch_prompt(effect_id: int, owner_view: Dictionary) -> CombatEffectPlayer:
    if owner_view.is_empty() or effect_controller == null or not is_instance_valid(effect_controller):
        return null
    var player := _frame_player_from_view(owner_view)
    if player != null:
        return effect_controller.spawn_pet_switch_prompt(
            effect_id,
            _live_view_anchor(owner_view) + Vector2(0.0, -80.0),
            player.z_index
        )
    return null

func _finish_pet_switch_prompt(prompt: CombatEffectPlayer) -> void:
    if prompt != null and is_instance_valid(prompt):
        prompt.hide()
        prompt.queue_free()

func _enter_switched_pet(unit_snapshot) -> Dictionary:
    if unit_snapshot == null or unit_snapshot.get_key() == null:
        return {}
    var token := _unit_key_token(unit_snapshot.get_key())
    var cached_snapshot = null
    if battle_start != null:
        for candidate in battle_start.get_unit_list():
            if candidate != null and candidate.get_key() != null \
                and _unit_key_token(candidate.get_key()) == token:
                cached_snapshot = candidate
                break
    if cached_snapshot == null:
        cached_snapshot = battle_start.add_unit_list()
    if cached_snapshot.from_bytes(unit_snapshot.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
        push_error("换宠 UnitEnter 快照无法复制: battle=%s unit=%s." % [battle_id, token])
        return {}

    var previous_state_value = unit_state_by_token.get(token, null)
    var current_hp := int(cached_snapshot.get_attribute().get_hp()) \
        if cached_snapshot.get_attribute() != null else 0
    if previous_state_value is Dictionary:
        var previous_state := previous_state_value as Dictionary
        previous_state["hp"] = current_hp
        previous_state["alive"] = current_hp > 0
        previous_state["escaped"] = false
        previous_state["left"] = false
        previous_state["hidden"] = false
        unit_state_by_token[token] = previous_state
    else:
        _initialize_unit_state(cached_snapshot)

    _spawn_combat_unit(cached_snapshot)
    _collect_combat_unit(cached_snapshot)
    return unit_view_by_token.get(token, {})

# 地球一周隐藏阶段只应用权威可见性. 释放阶段先在隐藏状态下放到原版场外坐标,
# 再应用现身delta并复用普通攻击链; 普通攻击收尾负责返回home_anchor.
func _play_earth_round_event(event, applied_delta_keys: Dictionary) -> void:
    var visibility_effect = null
    for effect in _step_result_list(event):
        if effect != null and int(effect.get_detail_case()) == GPB.CombatEffect.DetailCase.VISIBILITY:
            visibility_effect = effect
            break
    if visibility_effect == null or visibility_effect.get_visibility() == null:
        _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
        return
    var hidden := bool(visibility_effect.get_visibility().get_hidden())
    if hidden or not _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.DAMAGE):
        _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
        return
    var source_keys := _event_source_key_list(event)
    var source_view := _unit_view_by_key(source_keys[0]) if not source_keys.is_empty() else {}
    if source_view.is_empty():
        _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
        return
    var start_anchor := EARTH_ROUND_INITIATOR_START \
        if int(source_view.get("camp", GPB.CombatCamp.CombatCamp_Initiator)) == GPB.CombatCamp.CombatCamp_Initiator \
        else EARTH_ROUND_DEFENDER_START
    _set_view_anchor(source_view, start_anchor)
    _apply_single_effect_state_deltas(
        event,
        visibility_effect,
        [_unit_key_token(source_keys[0])],
        applied_delta_keys
    )
    await _play_attack_event(event, applied_delta_keys)

# 原版B!先让施法宠接近目标至64像素, 随后施法宠必定沿当前方向离场;
# 成功时目标沿相同方向同行, 失败时目标留在原位. 全程不创建捕获或成败提示.
func _play_abduct_event(event, applied_delta_keys: Dictionary) -> void:
    var abduct_effect = null
    for effect in _step_result_list(event):
        if effect != null and int(effect.get_detail_case()) == GPB.CombatEffect.DetailCase.ABDUCT:
            abduct_effect = effect
            break
    var source_views := _views_for_keys(_event_source_key_list(event))
    var target_views := _views_for_keys(abduct_effect.get_affected_unit_key_list()) if abduct_effect != null else []
    if abduct_effect == null or abduct_effect.get_abduct() == null or source_views.is_empty() or target_views.is_empty():
        _apply_event_remaining_state_deltas(event, applied_delta_keys)
        return
    var source_view := source_views[0] as Dictionary
    var target_view := target_views[0] as Dictionary
    _set_action_focus_source(_event_source_key_list(event)[0], source_view)
    var approached: bool = await _move_abduct_source_to_target(source_view, target_view)
    if approached:
        await _move_abduct_views_outward(
            source_view,
            target_view,
            bool(abduct_effect.get_abduct().get_success())
        )
    _finish_action_focus_for_source(source_view, false)
    _apply_event_remaining_state_deltas(event, applied_delta_keys)

func _move_abduct_source_to_target(source_view: Dictionary, target_view: Dictionary) -> bool:
    var source_player := _frame_player_from_view(source_view)
    var target_player := _frame_player_from_view(target_view)
    if source_player == null or target_player == null or not _view_alive(source_view) or not _view_alive(target_view):
        return false
    var source_anchor := _view_anchor(source_view)
    var target_anchor := _live_view_anchor(target_view)
    var approach_anchor := _melee_approach_target(source_anchor, target_anchor)
    var direction := _direction_between(source_anchor, target_anchor, int(source_view["default_direction"]))
    await _move_unit_view_to(source_view, approach_anchor, direction)
    return is_inside_tree() and _frame_player_from_view(source_view) != null and _view_alive(source_view)

func _move_abduct_views_outward(source_view: Dictionary, target_view: Dictionary, succeeded: bool) -> bool:
    var source_anchor := _view_anchor(source_view)
    var target_anchor := _live_view_anchor(target_view)
    var travel_direction := _abduct_travel_direction(
        source_anchor,
        target_anchor,
        int(source_view.get("camp", GPB.CombatCamp.CombatCamp_Defender))
    )
    var travel_distance := ORIGINAL_BATTLE_VIEWPORT_RECT.size.length() + ABDUCT_OUTSIDE_MARGIN * 2.0
    var moving_views: Array[Dictionary] = [{
        "view": source_view,
        "start_anchor": source_anchor,
        "target_anchor": source_anchor + travel_direction * travel_distance,
    }]
    if succeeded and _frame_player_from_view(target_view) != null and _view_alive(target_view):
        moving_views.append({
            "view": target_view,
            "start_anchor": target_anchor,
            "target_anchor": target_anchor + travel_direction * travel_distance,
        })
    var animation_direction := _direction_between(Vector2.ZERO, travel_direction, int(source_view["default_direction"]))
    for moving_view in moving_views:
        _play_unit_walk(moving_view["view"] as Dictionary, animation_direction)

    var movement_tween := create_tween()
    movement_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    movement_tween.set_parallel(true)
    for moving_view in moving_views:
        movement_tween.tween_method(
            Callable(self, "_render_abduct_movement_position").bind(moving_view["view"] as Dictionary),
            moving_view["start_anchor"] as Vector2,
            moving_view["target_anchor"] as Vector2,
            _unit_movement_duration(
                moving_view["start_anchor"] as Vector2,
                moving_view["target_anchor"] as Vector2,
                COMBAT_MOVEMENT_PIXELS_PER_SECOND
            )
        ).set_trans(Tween.TRANS_LINEAR)
    while movement_tween.is_running():
        if not is_inside_tree():
            movement_tween.kill()
            return false
        await get_tree().process_frame
    for moving_view in moving_views:
        _set_view_anchor(moving_view["view"] as Dictionary, moving_view["target_anchor"] as Vector2)
    return true

func _abduct_travel_direction(source_anchor: Vector2, target_anchor: Vector2, source_camp: int) -> Vector2:
    var travel_direction := (target_anchor - source_anchor).normalized()
    if travel_direction.length_squared() > 0.0001:
        return travel_direction
    return Vector2(-1.0, -1.0).normalized() \
        if source_camp == GPB.CombatCamp.CombatCamp_Initiator \
        else Vector2(1.0, 1.0).normalized()

func _render_abduct_movement_position(anchor: Vector2, unit_view: Dictionary) -> void:
    _set_view_anchor(unit_view, anchor)

# 原版捕获的成败由服务端 Capture 决定. 目标旋转与跟随独立推进, 不产生本地伤害.
func _play_capture_event(event, applied_delta_keys: Dictionary) -> void:
    var capture_effect = null
    for effect in _step_result_list(event):
        if effect != null and int(effect.get_detail_case()) == GPB.CombatEffect.DetailCase.CAPTURE:
            capture_effect = effect
            break
    var sources := _views_for_keys(_event_source_key_list(event))
    if capture_effect == null or capture_effect.get_capture() == null or sources.is_empty():
        _apply_event_remaining_state_deltas(event, applied_delta_keys)
        return
    var targets := _views_for_keys(capture_effect.get_affected_unit_key_list())
    if targets.is_empty():
        _report_capture_failure(capture_effect)
        _apply_event_remaining_state_deltas(event, applied_delta_keys)
        return
    var source := sources[0]
    var target := targets[0]
    var context := {
        "source": source, "target": target,
        "battle_id": battle_id,
        "active": true, "caught": false, "dragging": false,
        "target_returning": false, "target_returned": false,
        "spin_index": CAPTURE_SPIN_DIRECTIONS.find(int(target.get("direction", CAPTURE_SPIN_DIRECTIONS[0]))),
        "remaining": 0,
    }
    var succeeded := int(capture_effect.get_capture().get_result()) == GPB.CombatCaptureResult.CombatCaptureResult_Success
    _set_action_focus_source(_event_source_key_list(event)[0], source)
    await _play_capture_sequence(context, succeeded)
    context["active"] = false
    await _wait_for_task_counter(context)
    if not is_inside_tree() or str(context["battle_id"]) != battle_id:
        return
    _set_capture_success_music(false)
    _finish_action_focus_for_source(source, false)
    if not succeeded:
        _report_capture_failure(capture_effect)
    _apply_event_remaining_state_deltas(event, applied_delta_keys)

func _play_capture_sequence(context: Dictionary, succeeded: bool) -> void:
    var source := context["source"] as Dictionary
    var target := context["target"] as Dictionary
    if not await _move_capture_unit(source, _live_view_anchor(target), CAPTURE_APPROACH_SPEED_CODE, 64.0):
        return
    var player := _frame_player_from_view(source)
    if player == null:
        return
    var attack_direction := _direction_between(_live_view_anchor(source), _live_view_anchor(target), int(source["default_direction"]))
    var frame_callback := Callable(self, "_on_capture_attack_frame").bind(context)
    player.frame_entered.connect(frame_callback)
    _play_unit_attack(source, attack_direction)
    while is_inside_tree() and is_instance_valid(player) and player.playing:
        await get_tree().process_frame
    if is_instance_valid(player) and player.frame_entered.is_connected(frame_callback):
        player.frame_entered.disconnect(frame_callback)
    if not is_inside_tree() or str(context["battle_id"]) != battle_id or not bool(context["caught"]):
        return
    if not await _wait_original_battle_updates(CAPTURE_ATTACK_HOLD_UPDATES):
        return
    if str(context["battle_id"]) != battle_id or _frame_player_from_view(source) == null:
        return

    context["dragging"] = true
    var reached_home: bool = await _move_capture_unit(
        source, source["home_anchor"], CAPTURE_DRAG_SPEED_CODE, 0.0, not succeeded
    )
    context["dragging"] = false
    if not is_inside_tree() or str(context["battle_id"]) != battle_id or _frame_player_from_view(source) == null:
        return
    if succeeded:
        _spawn_capture_prompt(CAPTURE_SUCCESS_PROMPT_EFFECT_ID, source)
        _play_unit_animation(source, int(source["direction"]), GPB.PetAction.PetAction_Stand, GPB.CharacterAction.CharacterAction_Happy, true)
        _set_capture_success_music(true)
        await _wait_original_battle_updates(CAPTURE_SUCCESS_HOLD_UPDATES)
    else:
        # 失败可在带回途中挣脱. 这里的随机只改变失败表现的位置, 不改写服务端结果.
        context["target_returning"] = true
        _spawn_capture_prompt(CAPTURE_FAILURE_PROMPT_EFFECT_ID, source)
        var angry_direction := _direction_between(_live_view_anchor(source), _live_view_anchor(target), int(source["default_direction"]))
        _play_unit_animation(source, angry_direction, GPB.PetAction.PetAction_Stand, GPB.CharacterAction.CharacterAction_Angry, true)
        if not await _wait_original_battle_updates(CAPTURE_FAILURE_HOLD_UPDATES):
            return
        if not reached_home:
            await _move_capture_unit(source, source["home_anchor"], CAPTURE_APPROACH_SPEED_CODE)
        while is_inside_tree() and int(context["remaining"]) > 0 and not bool(context["target_returned"]):
            await get_tree().process_frame
    _play_unit_stand(source, int(source["default_direction"]))

func _on_capture_attack_frame(frame_number: int, _frame_id: int, context: Dictionary) -> void:
    var source := context["source"] as Dictionary
    var player := _frame_player_from_view(source)
    if player == null:
        return
    var action_sound := _attack_action_sound_id(player, frame_number)
    if action_sound > 0:
        _play_attack_action_sound(action_sound, _live_view_anchor(source).x)
    if bool(context["caught"]):
        return
    var impact_frames := _attack_impact_frame_numbers(player)
    var impact_index := impact_frames.find(frame_number)
    if impact_index < 0:
        return
    var target := context["target"] as Dictionary
    var impact_sound := _attack_impact_sound_id(player, impact_index, impact_frames.size())
    if impact_sound > 0:
        _play_attack_impact_sound(impact_sound, _live_view_anchor(target).x)
    context["caught"] = true
    context["remaining"] = 1
    _spawn_capture_prompt(CAPTURE_ATTEMPT_PROMPT_EFFECT_ID, source)
    _play_unit_hurt(target, int(target["direction"]))
    _animate_capture_target(context)

func _spawn_capture_prompt(effect_id: int, source: Dictionary) -> void:
    _ensure_effect_controller()
    var player := _frame_player_from_view(source)
    if effect_controller != null and player != null:
        effect_controller.spawn_capture_prompt(effect_id, _live_view_anchor(source) + Vector2(0.0, -80.0), player.z_index)

func _animate_capture_target(context: Dictionary) -> void:
    var target := context["target"] as Dictionary
    var source := context["source"] as Dictionary
    var elapsed := 0.0
    var returning_started := false
    while bool(context["active"]) and is_inside_tree():
        await get_tree().process_frame
        if not bool(context["active"]) or not is_inside_tree() or _frame_player_from_view(target) == null:
            break
        elapsed += _battle_frame_delta_seconds()
        while elapsed >= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS:
            elapsed -= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
            if bool(context["target_returning"]):
                if not returning_started:
                    var direction := _direction_between(_live_view_anchor(target), target["home_anchor"], int(target["default_direction"]))
                    _play_unit_walk(target, direction)
                    returning_started = true
                var anchor := _capture_movement_anchor(_view_anchor(target), target["home_anchor"], CAPTURE_TARGET_RETURN_SPEED_CODE)
                _set_view_anchor(target, anchor)
                if anchor.is_equal_approx(target["home_anchor"]):
                    context["target_returned"] = true
                    _play_unit_stand(target, int(target["default_direction"]))
                    context["remaining"] = 0
                    return
            else:
                context["spin_index"] = (int(context["spin_index"]) + 1) & 7
                _play_unit_hurt(target, CAPTURE_SPIN_DIRECTIONS[int(context["spin_index"])])
                if bool(context["dragging"]):
                    _set_view_anchor(target, _capture_movement_anchor(_view_anchor(target), _live_view_anchor(source), CAPTURE_DRAG_SPEED_CODE))
    context["remaining"] = 0

func _move_capture_unit(
    unit_view: Dictionary,
    destination: Vector2,
    speed_code: int,
    stop_distance: float = 0.0,
    allow_breakout: bool = false
) -> bool:
    var player := _frame_player_from_view(unit_view)
    if player == null or not _view_alive(unit_view):
        return false
    var direction := _direction_between(_view_anchor(unit_view), destination, int(unit_view["default_direction"]))
    _play_unit_walk(unit_view, direction)
    var elapsed := 0.0
    while _view_anchor(unit_view).distance_to(destination) > stop_distance + 0.01:
        if not is_inside_tree() or not is_instance_valid(player):
            return false
        await get_tree().process_frame
        if not is_inside_tree() or not is_instance_valid(player):
            return false
        elapsed += _battle_frame_delta_seconds()
        while elapsed >= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS:
            elapsed -= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
            if allow_breakout and randi_range(0, 100) == 0:
                return false
            var anchor := _capture_movement_anchor(_view_anchor(unit_view), destination, speed_code, stop_distance)
            _set_view_anchor(unit_view, anchor)
            if anchor.distance_to(destination) <= stop_distance + 0.01:
                break
    return true

func _capture_movement_anchor(from_anchor: Vector2, target_anchor: Vector2, speed_code: int, stop_distance: float = 0.0) -> Vector2:
    var distance := from_anchor.distance_to(target_anchor)
    if distance <= stop_distance:
        return from_anchor
    var step := GCombatFormation.movement_step_towards(from_anchor, target_anchor, speed_code)
    if step.length() >= distance - stop_distance:
        return target_anchor - (target_anchor - from_anchor).normalized() * stop_distance
    return from_anchor + step

func _set_capture_success_music(active: bool) -> void:
    if capture_success_music_active == active:
        return
    capture_success_music_active = active
    if GMainWindow.main_window != null:
        GMainWindow.main_window.set_capture_music_for_slot(character_slot_index, self, active)

func _capture_failure_text(reason: int) -> String:
    match reason:
        GPB.CombatCaptureFailureReason.CombatCaptureFailureReason_InvalidTarget:
            return "目标已失效"
        GPB.CombatCaptureFailureReason.CombatCaptureFailureReason_NotCapturable:
            return "目标不可捕获或超过角色等级5级"
        GPB.CombatCaptureFailureReason.CombatCaptureFailureReason_Capacity:
            return "携带宠物已满"
        GPB.CombatCaptureFailureReason.CombatCaptureFailureReason_Persistence:
            return "宠物档案保存失败"
    return "目标挣脱"

func _report_capture_failure(effect) -> void:
    var detail = effect.get_capture()
    if int(detail.get_result()) != GPB.CombatCaptureResult.CombatCaptureResult_Failed:
        return
    var reason := int(detail.get_failure_reason())
    var message := "捕获失败: %s." % _capture_failure_text(reason)
    _append_action_log(message)
    # 概率失败已有Fail!动画; 条件失败只通知操作者, 不向同队其他角色重复弹出.
    if reason == GPB.CombatCaptureFailureReason.CombatCaptureFailureReason_Probability or player_character_unit == null:
        return
    if _unit_key_token(effect.get_effect_source_unit_key()) == _unit_key_token(player_character_unit.get_key()):
        capture_failure_reported.emit(message)

func _on_pet_walk_frame_entered(frame_number: int, _frame_id: int, player: PetFramePlayer) -> void:
    var sound_index := player.walk_action_sound_frame_numbers.find(frame_number)
    if sound_index >= 0:
        var sound_id := player.walk_action_sound_ids[sound_index]
        _play_sound_stream_at_x(sound_id, OriginalAudioCatalog.sfx_stream(sound_id), "Walk动作", player.position.x)

func _play_defense_event(event, applied_delta_keys: Dictionary) -> void:
    # 独立 Guard 只记录本回合主动防御语义. 原版防守姿态和 8818 提示均由受击结果的 guarded 标记触发.
    _apply_event_remaining_state_deltas(event, applied_delta_keys)

# 普通Escape严格消费服务端成功结果和UnitLeave列表. 主动单位先显示8819并朝本阵营场外
# 原地加速Walk; 成功后UnitLeave列出的角色和战宠共同平移出画面, 但死亡单位保持倒地姿态,
# 只有存活单位播放Walk. 失败则减速Walk、显示8813, 角色播放Sad后转回战场. 敌人属于
# 宠物动画契约, 当前没有Sad动作, 因而失败停顿使用Stand.
func _play_escape_event(event, applied_delta_keys: Dictionary) -> void:
    var escape_effect = _escape_effect(event)
    var source_views := _views_for_keys(_event_source_key_list(event))
    if escape_effect == null or source_views.is_empty():
        _apply_event_remaining_state_deltas(event, applied_delta_keys)
        return

    var source_view := source_views[0] as Dictionary
    var attempt_prompt = _spawn_escape_prompt(ESCAPE_ATTEMPT_PROMPT_EFFECT_ID, source_view)
    var attempt_completed: bool = await _play_escape_walk_speed_ladder(
        source_view,
        ESCAPE_WALK_MAX_FRAME_DELAY_UPDATES,
        ESCAPE_WALK_MIN_FRAME_DELAY_UPDATES
    )
    _remove_escape_prompt(attempt_prompt)
    if not attempt_completed:
        _apply_event_remaining_state_deltas(event, applied_delta_keys)
        return

    if _escape_step_succeeded(escape_effect):
        var leaving_views := _escape_leaving_views(event)
        if not leaving_views.is_empty():
            await _move_escape_views_outward(leaving_views)
    else:
        await _play_escape_failure(source_view)
    _apply_event_remaining_state_deltas(event, applied_delta_keys)

func _escape_effect(event):
    for effect in _step_result_list(event):
        if effect != null and int(effect.get_detail_case()) == GPB.CombatEffect.DetailCase.ESCAPE:
            return effect
    return null

func _escape_leaving_views(event) -> Array[Dictionary]:
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.UNIT_LEAVE:
            continue
        var unit_leave = effect.get_unit_leave()
        if unit_leave == null \
            or int(unit_leave.get_reason()) != GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Escape:
            continue
        return _views_for_keys(_dedupe_unit_key_list(effect.get_affected_unit_key_list()))
    return []

func _spawn_escape_prompt(effect_id: int, unit_view: Dictionary):
    _ensure_effect_controller()
    var unit_player := _frame_player_from_view(unit_view)
    if effect_controller == null or unit_player == null:
        return null
    var prompt := effect_controller.spawn_hold_last(
        effect_id,
        _unit_head_anchor(unit_view, false),
        unit_player.z_index
    )
    if prompt != null:
        prompt.pause()
    return prompt

func _remove_escape_prompt(prompt) -> void:
    if prompt is Node and is_instance_valid(prompt):
        (prompt as Node).queue_free()

func _play_escape_walk_speed_ladder(
    unit_view: Dictionary,
    start_frame_delay_updates: int,
    end_frame_delay_updates: int
) -> bool:
    assert(
        start_frame_delay_updates >= ESCAPE_WALK_MIN_FRAME_DELAY_UPDATES \
            and start_frame_delay_updates <= ESCAPE_WALK_MAX_FRAME_DELAY_UPDATES \
            and end_frame_delay_updates >= ESCAPE_WALK_MIN_FRAME_DELAY_UPDATES \
            and end_frame_delay_updates <= ESCAPE_WALK_MAX_FRAME_DELAY_UPDATES,
        "逃跑Walk帧延迟范围非法: start=%d end=%d." \
            % [start_frame_delay_updates, end_frame_delay_updates]
    )
    var outward_direction := _escape_outward_direction(unit_view)
    _play_unit_walk(unit_view, outward_direction)
    var unit_player := _frame_player_from_view(unit_view)
    if unit_player == null:
        return false

    var configured_speed := unit_player.speed
    var delay_step := 1 if end_frame_delay_updates > start_frame_delay_updates else -1
    var frame_delay_updates := start_frame_delay_updates
    while true:
        unit_player.speed = minf(
            COMBAT_RENDER_FRAMES_PER_SECOND,
            1.0 \
                / (
                    float(frame_delay_updates) \
                    * GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
                )
        )
        var stage_completed: bool = await _wait_escape_render_frames(
            _original_updates_to_render_frames(ESCAPE_WALK_SPEED_STAGE_UPDATES)
        )
        if not stage_completed:
            if is_instance_valid(unit_player):
                unit_player.speed = configured_speed
            return false
        if frame_delay_updates == end_frame_delay_updates:
            break
        frame_delay_updates += delay_step

    if is_instance_valid(unit_player):
        unit_player.speed = configured_speed
    return true

func _play_escape_failure(unit_view: Dictionary) -> bool:
    var slowdown_completed: bool = await _play_escape_walk_speed_ladder(
        unit_view,
        ESCAPE_WALK_MIN_FRAME_DELAY_UPDATES,
        ESCAPE_WALK_MAX_FRAME_DELAY_UPDATES
    )
    if not slowdown_completed:
        return false

    var outward_direction := _escape_outward_direction(unit_view)
    var failure_prompt = _spawn_escape_prompt(ESCAPE_FAILURE_PROMPT_EFFECT_ID, unit_view)
    if bool(unit_view.get("is_pet", false)):
        _play_unit_stand(unit_view, outward_direction)
    else:
        _play_unit_sad(unit_view, outward_direction)
    var hold_completed: bool = await _wait_escape_render_frames(
        _original_updates_to_render_frames(ESCAPE_FAILURE_HOLD_UPDATES)
    )
    _remove_escape_prompt(failure_prompt)
    if not hold_completed:
        return false

    _play_unit_stand(
        unit_view,
        int(unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
    )
    return true

func _wait_escape_render_frames(frame_count: int) -> bool:
    assert(frame_count > 0, "逃跑表现等待帧数必须为正数: %d." % frame_count)
    for _frame_number in range(frame_count):
        if not is_inside_tree():
            return false
        await get_tree().process_frame
    return is_inside_tree()

func _move_escape_views_outward(unit_views: Array[Dictionary]) -> bool:
    var moving_views: Array[Dictionary] = []
    for unit_view in unit_views:
        var unit_player := _frame_player_from_view(unit_view)
        if unit_player == null:
            continue
        var start_anchor := _view_anchor(unit_view)
        var target_anchor := _escape_exit_anchor(unit_view)
        # 原版死亡单位仍随逃跑者平移离场, 但保持死亡姿态, 不会复活或切换为Walk.
        if _view_alive(unit_view):
            _play_unit_walk(unit_view, _escape_outward_direction(unit_view))
        moving_views.append({
            "view": unit_view,
            "start_anchor": start_anchor,
            "target_anchor": target_anchor,
        })
    if moving_views.is_empty():
        return true

    var movement_tween := create_tween()
    movement_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    movement_tween.set_parallel(true)
    for moving_view in moving_views:
        movement_tween.tween_method(
            Callable(self, "_render_escape_movement_position").bind(
                moving_view["view"] as Dictionary
            ),
            moving_view["start_anchor"] as Vector2,
            moving_view["target_anchor"] as Vector2,
            _unit_movement_duration(
                moving_view["start_anchor"] as Vector2,
                moving_view["target_anchor"] as Vector2,
                COMBAT_MOVEMENT_PIXELS_PER_SECOND
            )
        ).set_trans(Tween.TRANS_LINEAR)

    while movement_tween.is_running():
        if not is_inside_tree():
            movement_tween.kill()
            return false
        await get_tree().process_frame
    for moving_view in moving_views:
        _set_view_anchor(
            moving_view["view"] as Dictionary,
            moving_view["target_anchor"] as Vector2
        )
    return true

func _render_escape_movement_position(anchor: Vector2, unit_view: Dictionary) -> void:
    _set_view_anchor(unit_view, anchor)

func _escape_exit_anchor(unit_view: Dictionary) -> Vector2:
    var current_anchor := _view_anchor(unit_view)
    var camp := int(unit_view.get("camp", GPB.CombatCamp.CombatCamp_Defender))
    var exit_x := ORIGINAL_BATTLE_VIEWPORT_RECT.position.x - ESCAPE_OUTSIDE_MARGIN - 1.0
    if camp == GPB.CombatCamp.CombatCamp_Initiator:
        exit_x = ORIGINAL_BATTLE_VIEWPORT_RECT.end.x + ESCAPE_OUTSIDE_MARGIN + 1.0
    var exit_delta := exit_x - current_anchor.x
    return current_anchor + Vector2(exit_delta, exit_delta)

func _escape_outward_direction(unit_view: Dictionary) -> int:
    var camp := int(unit_view.get("camp", GPB.CombatCamp.CombatCamp_Defender))
    if camp == GPB.CombatCamp.CombatCamp_Initiator:
        return GPB.AssetDirection.AssetDirection_DownRight
    if camp == GPB.CombatCamp.CombatCamp_Defender:
        return GPB.AssetDirection.AssetDirection_UpLeft
    assert(false, "逃跑单位阵营无效: %d." % camp)
    return int(unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))

func _play_cast_event(event, applied_delta_keys: Dictionary) -> void:
    var source_views := _living_views_for_keys(_event_source_key_list(event))
    var target_views := _views_for_keys(_event_target_key_list(event))
    if source_views.is_empty() or target_views.is_empty():
        _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
        _apply_element_reverse_visuals(event)
        _show_event_recovery_numbers(event)
        return

    var first_target := target_views[0] as Dictionary
    for source_view in source_views:
        var direction := _direction_between(
            _view_anchor(source_view),
            _view_anchor(first_target),
            int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )
        _play_unit_stand(source_view, direction)

    var skill_id := _event_skill_id(event)
    var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    var cast_effect_id := CombatEffectController.EFFECT_CAST
    var receive_effect_id := CombatEffectController.EFFECT_RECEIVE_CAST
    if skill_entry != null and not skill_entry.status_spirit_kind.is_empty():
        cast_effect_id = skill_entry.cast_effect_id
        receive_effect_id = skill_entry.receive_effect_id
        status_effect_id_override_by_status[skill_entry.status_id] = skill_entry.status_effect_id
    elif skill_entry != null and not skill_entry.healing_spirit_kind.is_empty():
        cast_effect_id = skill_entry.heal_cast_effect_id
    elif skill_entry != null and not skill_entry.status_recovery_kind.is_empty():
        cast_effect_id = skill_entry.recovery_cast_effect_id
    await _play_effect_group_and_wait(cast_effect_id, source_views)
    if skill_entry != null and not skill_entry.healing_spirit_kind.is_empty():
        # 原版治疗在施法特效结束后直接并行播放目标治疗特效, 明确跳过7092.
        await _play_effect_group_and_wait(skill_entry.heal_effect_id, target_views)
        _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
        _show_event_recovery_numbers(event)
        return
    if skill_entry != null and not skill_entry.status_recovery_kind.is_empty():
        # 原版净化在施法特效后直接播放7081, 不插入通用受术特效7092.
        await _play_effect_group_and_wait(skill_entry.cleanse_effect_id, target_views)
        _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
        return
    await _play_effect_group_and_wait(receive_effect_id, target_views)

    var result_effect_id := _cast_result_effect_id(skill_id, event)
    if skill_id in CAST_CLEANSE_SKILL_IDS:
        await _play_effect_group_and_wait(CombatEffectController.EFFECT_CLEANSE, target_views)
    elif result_effect_id > 0:
        await _play_effect_group_and_wait(result_effect_id, target_views)

    # 净化的 Remove 和治疗 HP/MP delta 都在各自结果动画末帧后应用.
    # 状态施加、属性反转以及无专用资源的结果则在 7092 完成后立即进入权威状态.
    _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
    _apply_element_reverse_visuals(event)
    _show_event_recovery_numbers(event)

func _play_item_event(event, applied_delta_keys: Dictionary) -> void:
    var item_id := 0
    for effect in _step_result_list(event):
        if effect != null and int(effect.get_detail_case()) == GPB.CombatEffect.DetailCase.ITEM_USED:
            var detail = effect.get_item_used()
            if detail != null:
                item_id = int(detail.get_item_id())
            break
    var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
    if item_entry == null or not item_entry.is_battle_item():
        _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
        _show_event_recovery_numbers(event)
        return
    var source_views := _living_views_for_keys(_event_source_key_list(event))
    var target_views := _views_for_keys(_event_target_key_list(event))
    if item_entry.battle_user_effect_id > 0 and not source_views.is_empty():
        await _play_effect_group_and_wait(item_entry.battle_user_effect_id, source_views)
    if item_entry.battle_receive_effect_id > 0 and not target_views.is_empty():
        await _play_effect_group_and_wait(item_entry.battle_receive_effect_id, target_views)
    _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
    _show_event_recovery_numbers(event)

func _cast_result_effect_id(skill_id: int, event) -> int:
    if skill_id in CAST_HEAL_LARGE_SKILL_IDS:
        return CombatEffectController.EFFECT_HEAL_LARGE
    if skill_id in CAST_HEAL_MEDIUM_SKILL_IDS:
        return CombatEffectController.EFFECT_HEAL_MEDIUM
    if skill_id == 9000026 and _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.HEAL):
        return CombatEffectController.EFFECT_HEAL_SMALL
    return 0

func _play_status_event(event, applied_delta_keys: Dictionary) -> void:
    var task_counter := {"remaining": 0}
    var handled_target_tokens: Dictionary = {}
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.DAMAGE:
            continue
        for target_key in effect.get_affected_unit_key_list():
            var target_token := _unit_key_token(target_key)
            if handled_target_tokens.has(target_token):
                continue
            handled_target_tokens[target_token] = true
            var target_view := _unit_view_by_key(target_key)
            if target_view.is_empty():
                continue

            _ensure_effect_controller()
            var stone_active := effect_controller != null and effect_controller.has_status(target_token, 4)
            # 应用delta前记录毒状态, 让普通毒伤和剧毒伤害使用黄色火花与Hurt首帧停顿.
            var poison_active := effect_controller != null and (
                effect_controller.has_status(target_token, GPB.CombatStatusType.CombatStatusType_Poison)
                or effect_controller.has_status(target_token, GPB.CombatStatusType.CombatStatusType_DeepPoison)
            )
            var death := _damage_effect_is_death(effect)
            _apply_event_state_deltas_for_tokens(event, [target_token], applied_delta_keys, false)
            _show_damage_from_effect(effect, target_view)

            if stone_active and not death:
                task_counter["remaining"] = int(task_counter["remaining"]) + 1
                _finish_stone_status_damage_async(
                    target_view,
                    _status_damage_shake_direction(effect, target_view),
                    task_counter
                )
                continue
            var hurt_direction := int(target_view.get("direction", target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
            _play_unit_hurt(target_view, hurt_direction)
            task_counter["remaining"] = int(task_counter["remaining"]) + 1
            if not death and poison_active:
                var poison_target_player := _frame_player_from_view(target_view)
                if poison_target_player != null:
                    effect_controller.spawn_status_hit(
                        poison_target_player.position + ORIGINAL_HIT_EFFECT_OFFSET,
                        poison_target_player.z_index
                    )
                _finish_poison_damage_async(target_view, task_counter)
                continue
            _finish_status_damage_async(
                target_view,
                target_token,
                death,
                _event_has_targeted_effect(
                    event,
                    GPB.CombatEffect.DetailCase.KNOCKDOWN,
                    target_token
                ),
                task_counter
            )

    _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
    _apply_element_reverse_visuals(event)
    _show_event_recovery_numbers(event)
    while int(task_counter["remaining"]) > 0:
        if not is_inside_tree():
            return
        await get_tree().process_frame

# 普通毒伤只冻结首帧并等待, 不启动普通受击后退、抖动或完整Hurt帧序列.
func _finish_poison_damage_async(target_view: Dictionary, task_counter: Dictionary) -> void:
    var player := _frame_player_from_view(target_view)
    if player != null:
        player.frame_index = 0
        player.pause()
        player.queue_redraw()
    for _render_frame in range(POISON_HURT_HOLD_RENDER_FRAMES):
        if not is_inside_tree() or not is_instance_valid(player) or player.is_queued_for_deletion():
            break
        await get_tree().process_frame
    if is_inside_tree() and is_instance_valid(player) and not player.is_queued_for_deletion() and _view_alive(target_view):
        _play_unit_stand(target_view, int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    task_counter["remaining"] = maxi(0, int(task_counter["remaining"]) - 1)

func _finish_status_damage_async(
    target_view: Dictionary,
    target_token: String,
    death: bool,
    knockdown: bool,
    task_counter: Dictionary
) -> void:
    var player := _frame_player_from_view(target_view)
    if player != null:
        await _wait_for_player_playback(player)
    if death:
        _play_unit_faint(
            target_view,
            int(target_view.get("direction", target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
        )
        if player != null:
            await _wait_for_player_playback(player)
            _freeze_unit_animation_on_last_frame(target_view)
            target_view["faint_pose_locked"] = true
            if knockdown:
                _ensure_effect_controller()
                if effect_controller != null:
                    _start_death_orbit_with_sound(
                        target_token,
                        player,
                        target_view
                    )
    elif _view_alive(target_view):
        _ensure_effect_controller()
        if effect_controller == null or not effect_controller.has_status(target_token, 4):
            _play_unit_stand(target_view, int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    task_counter["remaining"] = maxi(0, int(task_counter["remaining"]) - 1)

func _finish_stone_status_damage_async(
    target_view: Dictionary,
    shake_direction: Vector2,
    task_counter: Dictionary
) -> void:
    await _shake_unit_async(
        target_view,
        shake_direction,
        STONE_HIT_SHAKE_SECONDS,
        STONE_HIT_SHAKE_OSCILLATIONS,
        STONE_HIT_SHAKE_INITIAL_PIXELS
    )
    task_counter["remaining"] = maxi(0, int(task_counter["remaining"]) - 1)

func _status_damage_shake_direction(effect, target_view: Dictionary) -> Vector2:
    for source_key in _effect_source_key_list(effect):
        var source_view := _unit_view_by_key(source_key)
        if source_view.is_empty():
            continue
        var direction := (_view_anchor(target_view) - _view_anchor(source_view)).normalized()
        if direction.length_squared() > 0.0001:
            return direction
    return Vector2.RIGHT

func _play_effect_group_and_wait(effect_id: int, unit_views: Array) -> void:
    var counter := {"remaining": 0}
    for unit_view_value in unit_views:
        if not (unit_view_value is Dictionary):
            continue
        var player := _spawn_effect_on_unit(effect_id, unit_view_value as Dictionary)
        if player == null:
            continue
        counter["remaining"] = int(counter["remaining"]) + 1
        player.effect_finished.connect(
            Callable(self, "_on_counted_effect_finished").bind(counter),
            CONNECT_ONE_SHOT
        )
    while int(counter["remaining"]) > 0:
        if not is_inside_tree():
            return
        await get_tree().process_frame

func _on_counted_effect_finished(_effect_id: int, counter: Dictionary) -> void:
    counter["remaining"] = maxi(0, int(counter.get("remaining", 0)) - 1)

func _apply_element_reverse_visuals(event) -> void:
    _ensure_effect_controller()
    if effect_controller == null:
        return
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.ELEMENT_REVERSE:
            continue
        var element_reverse = effect.get_element_reverse()
        if element_reverse == null:
            continue
        for target_key in effect.get_affected_unit_key_list():
            var target_token := _unit_key_token(target_key)
            var target_view := _unit_view_by_key(target_key)
            var target_player := _frame_player_from_view(target_view)
            if target_player == null:
                continue
            if bool(element_reverse.get_enabled()):
                effect_controller.start_element_reverse(
                    target_token,
                    target_player,
                    Callable(self, "_element_reverse_anchor").bind(target_view)
                )
            else:
                effect_controller.stop_element_reverse(target_token)

func _show_event_recovery_numbers(event) -> void:
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.HEAL:
            continue
        for unit_delta in effect.get_unit_delta_list():
            if unit_delta == null:
                continue
            var target_token := _unit_key_token(unit_delta.get_unit_key())
            var target_view_value = unit_view_by_token.get(target_token, null)
            if target_view_value is Dictionary:
                _show_recovery_from_effect(effect, target_view_value as Dictionary, target_token)

func _views_for_keys(key_list: Array) -> Array[Dictionary]:
    var views: Array[Dictionary] = []
    for key in key_list:
        var unit_view := _unit_view_by_key(key)
        if not unit_view.is_empty():
            views.append(unit_view)
    return views

func _living_views_for_keys(key_list: Array) -> Array[Dictionary]:
    var views: Array[Dictionary] = []
    for unit_view in _views_for_keys(key_list):
        if _view_alive(unit_view):
            views.append(unit_view)
    return views

func _play_attack_event(event, applied_delta_keys: Dictionary) -> void:
    var source_key_list := _event_source_key_list(event)
    var target_key_list := _event_target_key_list(event)
    if source_key_list.is_empty() or target_key_list.is_empty():
        _apply_event_remaining_state_deltas(event, applied_delta_keys, false)
        return

    for source_key in source_key_list:
        var source_view := _unit_view_by_key(source_key)
        if source_view.is_empty() or not _view_alive(source_view):
            continue
        var target_contexts := _build_attack_target_contexts(event, source_key, target_key_list)
        if target_contexts.is_empty():
            continue
        await _play_attack_source(event, source_key, source_view, target_contexts, applied_delta_keys)
    _apply_event_remaining_state_deltas(event, applied_delta_keys, false)

func _build_attack_target_contexts(
    event,
    source_key,
    target_key_list: Array,
    group_reaction_state_by_target: Dictionary = {}
) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    var source_token := _unit_key_token(source_key)
    for target_key in target_key_list:
        var declared_target_token := _unit_key_token(target_key)
        if declared_target_token == source_token:
            continue
        var actual_target_key = target_key
        var special_reaction := ""
        var approach_target_view := _unit_view_by_key(target_key)
        var result_effect = _find_damage_effect(event, source_token, declared_target_token)
        if result_effect == null:
            var guardian_redirect := _guardian_redirect_data(event, source_token, declared_target_token)
            if not guardian_redirect.is_empty():
                actual_target_key = guardian_redirect["guardian_key"]
                result_effect = guardian_redirect["damage_effect"]
                special_reaction = "guardian"
        var target_token := _unit_key_token(actual_target_key)
        var target_view := _unit_view_by_key(actual_target_key)
        if target_view.is_empty() or approach_target_view.is_empty():
            continue
        if result_effect == null:
            continue
        if special_reaction.is_empty():
            special_reaction = _attack_special_reaction(event, source_token, target_token)
        var is_damage := result_effect != null and int(result_effect.get_detail_case()) == GPB.CombatEffect.DetailCase.DAMAGE
        var damage_detail = result_effect.get_damage() if is_damage else null
        var hit_outcome := int(damage_detail.get_outcome()) \
            if damage_detail != null \
            else GPB.CombatHitOutcome.CombatHitOutcome_Hit
        var critical := damage_detail != null and bool(damage_detail.get_critical())
        var guarded := damage_detail != null and bool(damage_detail.get_guarded())
        var group_reaction_state: Dictionary = group_reaction_state_by_target.get(target_token, {})
        if group_reaction_state.is_empty():
            group_reaction_state = {"guard_prompt_started": false}
            group_reaction_state_by_target[target_token] = group_reaction_state
        result.append({
            "target_key": actual_target_key,
            "target_token": target_token,
            "target_view": target_view,
            "declared_target_key": target_key,
            "declared_target_token": declared_target_token,
            "approach_target_view": approach_target_view,
            "skill_id": _event_skill_id(event),
            "damage_effect": result_effect,
            "special_reaction": special_reaction,
            "critical": critical,
            "miss": hit_outcome == GPB.CombatHitOutcome.CombatHitOutcome_Miss,
            "dodge": hit_outcome == GPB.CombatHitOutcome.CombatHitOutcome_Dodge,
            "guard": guarded,
            "death": _damage_effect_is_death(result_effect),
            "death_presentation": _death_presentation_for_target(event, target_token),
            "group_reaction_state": group_reaction_state,
            "first_reaction_started": false,
            "hurt_started": false,
            "guard_started": false,
            "post_hit_reaction_started": false,
            "post_hit_reaction_done": false,
            "finishing_hitstop": false,
            "dodge_retreat_done": false,
            "dodge_position": Vector2.ZERO,
            "final_result_applied": false,
            "death_resolution_started": false,
            "hitstop_finished": true,
        })
    return result

# complete_target_reactions决定当前动作是否拥有完整的目标受击收尾. 连续攻击的每个
# 服务端逻辑步骤都为true; 合击前序成员只是结果展示, 仍由最后成员完成目标收尾.
# wait_for_target_reactions控制调用方何时等待整组共享任务. 连续攻击换目标时可并行恢复,
# 同目标由段间调度等待上一段收尾, 整组末段再等待全部仍有效的目标恢复完成.
# restore_source_stand_after_attack只用于无需归位的链尾反击者, 使其收招后立即Stand,
# 不被目标的受击和归位任务延迟.
func _play_attack_source(
    event,
    source_key,
    source_view: Dictionary,
    target_contexts: Array[Dictionary],
    applied_delta_keys: Dictionary,
    should_approach: bool = true,
    should_return_home: bool = true,
    complete_target_reactions: bool = true,
    wait_for_target_reactions: bool = true,
    target_reaction_tracker: Dictionary = {},
    final_impact_handoff_counter: Dictionary = {},
    restore_source_stand_after_attack: bool = false
) -> void:
    var source_token := _unit_key_token(source_key)
    var primary_target_view := target_contexts[0].get("approach_target_view", target_contexts[0]["target_view"]) as Dictionary

    _set_action_focus_source(source_key, source_view)
    if should_approach:
        await _move_unit_view_to_attack_range(source_view, primary_target_view)
        if not _view_alive(source_view):
            _release_combo_handoff(final_impact_handoff_counter)
            _finish_action_focus_for_source(source_view, false)
            return

    for target_context in target_contexts:
        if str(target_context.get("special_reaction", "")) == "guardian":
            await _move_guardian_to_intercept(target_context)
            if not is_inside_tree():
                _release_combo_handoff(final_impact_handoff_counter)
                _finish_action_focus_for_source(source_view, false)
                return

    var source_direction := _direction_between(
        _view_anchor(source_view),
        _view_anchor(primary_target_view),
        int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
    )
    var source_player := _frame_player_from_view(source_view)
    if source_player == null:
        _release_combo_handoff(final_impact_handoff_counter)
        _finish_action_focus_for_source(source_view, false)
        return

    var reaction_tracker := target_reaction_tracker
    if reaction_tracker.is_empty():
        reaction_tracker = {"pending": 0}
    var attack_context := {
        "event": event,
        "source_token": source_token,
        "source_view": source_view,
        "source_player": source_player,
        "target_contexts": target_contexts,
        "applied_delta_keys": applied_delta_keys,
        "complete_target_reactions": complete_target_reactions,
        "target_reaction_tracker": reaction_tracker,
        "accept_impacts": true,
        "source_results_applied": false,
        "pending_tasks": 0,
        "pending_hitstops": 0,
        "pending_special_results": 0,
        "final_impact_handoff_counter": final_impact_handoff_counter,
    }
    var frame_callable := Callable(self, "_on_attack_frame_entered").bind(attack_context)
    source_player.frame_entered.connect(frame_callable)
    _play_unit_attack(source_view, source_direction)
    await _wait_for_attack_player_playback(source_player, attack_context)
    # 正常资源会在最后命中帧提前放行. 这里仅处理单位消失或播放被中断等异常收尾,
    # 避免一个缺失的帧回调把整条合击永久阻塞.
    _release_combo_handoff(final_impact_handoff_counter)
    attack_context["accept_impacts"] = false
    if source_player.frame_entered.is_connected(frame_callable):
        source_player.frame_entered.disconnect(frame_callable)
    while int(attack_context.get("pending_special_results", 0)) > 0:
        if not is_inside_tree():
            return
        await get_tree().process_frame

    # 链尾且无需归位的反击者在自身攻击和反伤等来源侧结果结束后立即恢复Stand.
    # 目标的受击、闪避和归位任务尚未在此处等待, 因而双方收尾可以并行进行.
    if restore_source_stand_after_attack:
        _restore_living_unit_to_stand(source_token)

    for target_context in target_contexts:
        if bool(target_context.get("dodge", false)):
            _start_dodge_return_async(attack_context, target_context)
            continue
        if not complete_target_reactions:
            continue
        if bool(target_context.get("death", false)):
            continue
        if not _view_alive(target_context["target_view"] as Dictionary):
            continue
        _start_living_target_finish_async(attack_context, target_context)

    _start_source_return_async(attack_context, source_view, should_return_home)
    while int(attack_context.get("pending_tasks", 0)) > 0 \
        or int(attack_context.get("pending_special_results", 0)) > 0:
        if not is_inside_tree():
            return
        await get_tree().process_frame
    if wait_for_target_reactions:
        await _wait_for_target_reaction_tasks(reaction_tracker)

func _on_attack_frame_entered(frame_number: int, _frame_id: int, attack_context: Dictionary) -> void:
    var source_player = attack_context.get("source_player", null)
    if not (source_player is FramePlayer):
        return
    var action_sound_id := _attack_action_sound_id(source_player as FramePlayer, frame_number)
    if action_sound_id > 0:
        _play_attack_action_sound_for_player(
            source_player as FramePlayer,
            action_sound_id,
            _attack_source_sound_x(attack_context)
        )

    # 动作声音由攻击动画帧触发, 实际播放还遵守原版同音效ID冷却.
    # 命中开关仅控制后续受击、伤害和命中声音,
    # 因此 Miss/Dodge 仍会保留攻击者自己的叫声或挥击声.
    if not bool(attack_context.get("accept_impacts", false)):
        return
    var impact_frame_numbers := _attack_impact_frame_numbers(source_player as FramePlayer)
    if not impact_frame_numbers.has(frame_number):
        return
    var impact_index := impact_frame_numbers.find(frame_number)
    # 反击提示属于出手者, 在首个命中事件帧显示一次; Miss/Dodge同样保留提示.
    if impact_index == 0:
        var primary_step = _event_primary_step(attack_context.get("event", null))
        if primary_step != null \
            and int(primary_step.get_cause()) == GPB.CombatActionCause.CombatActionCause_Counter:
            _ensure_effect_controller()
            if effect_controller != null:
                effect_controller.spawn_counter_prompt(
                    _unit_head_anchor(attack_context["source_view"] as Dictionary, false),
                    (source_player as FramePlayer).z_index
                )
    var final_impact := frame_number == impact_frame_numbers[impact_frame_numbers.size() - 1]
    if final_impact:
        _release_combo_handoff(
            attack_context.get("final_impact_handoff_counter", {}) as Dictionary
        )
    var finishing_impact := final_impact \
        and bool(attack_context.get("complete_target_reactions", true))

    var sound_id := 0
    if _has_audible_attack_impact(attack_context):
        sound_id = _attack_impact_sound_id(source_player as FramePlayer, impact_index, impact_frame_numbers.size())
    var hitstop_target_contexts: Array[Dictionary] = []
    for target_context in attack_context["target_contexts"] as Array[Dictionary]:
        target_context["finishing_hitstop"] = finishing_impact
        var hitstop_frames := _attack_hitstop_frame_count(target_context, final_impact)
        if hitstop_frames > 0:
            target_context["hitstop_frames"] = hitstop_frames
            target_context["hitstop_finished"] = false
            hitstop_target_contexts.append(target_context)
        if sound_id > 0 \
            and not bool(target_context.get("miss", false)) \
            and not bool(target_context.get("dodge", false)):
            _play_attack_impact_sound(sound_id, _attack_target_sound_x(target_context))
        _play_attack_impact_for_target(attack_context, target_context, final_impact)
    _start_attack_hitstop_async(attack_context, hitstop_target_contexts)
    if final_impact:
        attack_context["accept_impacts"] = false
        _apply_attack_source_heals(attack_context)

func _play_attack_impact_for_target(attack_context: Dictionary, target_context: Dictionary, final_impact: bool) -> void:
    var source_view := attack_context["source_view"] as Dictionary
    var target_view := target_context["target_view"] as Dictionary
    var audible_impact := not bool(target_context.get("miss", false)) \
        and not bool(target_context.get("dodge", false))
    var target_sound_x := _live_view_anchor(target_view).x
    var hit_effect_anchor := _live_view_anchor(target_view) + ORIGINAL_HIT_EFFECT_OFFSET
    if not bool(target_context.get("first_reaction_started", false)):
        target_context["first_reaction_started"] = true
        _start_attack_target_reaction(source_view, target_context)

    var special_reaction := str(target_context.get("special_reaction", ""))
    var effect_player: CombatEffectPlayer = null
    if special_reaction == "guard":
        effect_player = _spawn_effect_on_unit(CombatEffectController.EFFECT_GUARD_SPIRIT, target_view)
    elif special_reaction == "light":
        effect_player = _spawn_effect_on_unit(CombatEffectController.EFFECT_LIGHT_SPIRIT, target_view)
    elif special_reaction == "mirror":
        effect_player = _spawn_effect_on_unit(CombatEffectController.EFFECT_MIRROR, target_view)
    # 原版先按Miss/Dodge排除命中回调. guarded可与Miss同时出现, 但不能因此播放8726.
    elif audible_impact and bool(target_context.get("critical", false)):
        _ensure_effect_controller()
        if effect_controller != null:
            var target_player := _frame_player_from_view(target_view)
            if target_player != null:
                effect_controller.spawn_critical_burst(hit_effect_anchor, target_player.z_index)
    elif audible_impact and bool(target_context.get("guard", false)):
        _ensure_effect_controller()
        if effect_controller != null:
            var target_player := _frame_player_from_view(target_view)
            if target_player != null:
                effect_player = effect_controller.spawn_defense_hit(hit_effect_anchor, target_player.z_index)
    elif audible_impact:
        _ensure_effect_controller()
        if effect_controller != null:
            var target_player := _frame_player_from_view(target_view)
            if target_player != null:
                effect_player = effect_controller.spawn_normal_hit(hit_effect_anchor, target_player.z_index)

    if audible_impact:
        _play_original_hit_reaction_sound(target_sound_x)

    if not final_impact or bool(target_context.get("final_result_applied", false)):
        return
    target_context["final_result_applied"] = true

    if special_reaction == "mirror" or special_reaction == "light" or special_reaction == "acupuncture":
        if effect_player != null:
            attack_context["pending_special_results"] = int(attack_context.get("pending_special_results", 0)) + 1
            effect_player.effect_finished.connect(
                Callable(self, "_on_attack_special_effect_finished").bind(attack_context, target_context, special_reaction),
                CONNECT_ONE_SHOT
            )
        else:
            _on_attack_special_effect_finished(0, attack_context, target_context, special_reaction)
        return

    var target_token := str(target_context["target_token"])
    _apply_event_state_deltas_for_tokens(
        attack_context["event"],
        [target_token],
        attack_context["applied_delta_keys"],
        false
    )
    if special_reaction in ["", "guardian"] \
        and not bool(target_context.get("miss", false)) \
        and not bool(target_context.get("dodge", false)):
        _show_damage_from_effect(target_context["damage_effect"], target_view)

    if bool(target_context.get("death", false)):
        if not bool(target_context.get("hurt_started", false)) \
            and not bool(target_context.get("guard_started", false)):
            var target_direction := _direction_between(
                _view_anchor(target_view),
                _view_anchor(source_view),
                int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
            )
            _play_unit_hurt(target_view, target_direction)
            target_context["hurt_started"] = true
        _start_direct_death_resolution(attack_context, target_context, source_view)

func _attack_hitstop_frame_count(target_context: Dictionary, final_impact: bool) -> int:
    if bool(target_context.get("miss", false)) or bool(target_context.get("dodge", false)):
        return 0
    var special_reaction := str(target_context.get("special_reaction", ""))
    if special_reaction == "mirror" or special_reaction == "light" or special_reaction == "acupuncture":
        return 0
    if final_impact \
        and (bool(target_context.get("critical", false)) or bool(target_context.get("death", false))):
        return EXTENDED_HITSTOP_RENDER_FRAMES
    return NORMAL_HITSTOP_RENDER_FRAMES

func _start_attack_hitstop_async(
    attack_context: Dictionary,
    target_contexts: Array[Dictionary]
) -> void:
    if target_contexts.is_empty():
        return
    attack_context["pending_tasks"] = int(attack_context.get("pending_tasks", 0)) + 1
    attack_context["pending_hitstops"] = int(attack_context.get("pending_hitstops", 0)) + 1
    _run_attack_hitstop_async(attack_context, target_contexts)

func _run_attack_hitstop_async(
    attack_context: Dictionary,
    target_contexts: Array[Dictionary]
) -> void:
    var source_player := attack_context.get("source_player", null) as FramePlayer
    if source_player == null:
        for target_context in target_contexts:
            target_context["hitstop_finished"] = true
        _finish_attack_hitstop_task(attack_context)
        return

    var pause_source := bool(attack_context.get("pause_source_during_hitstop", true))
    var resume_source := pause_source and source_player.playing
    if pause_source:
        source_player.pause()
    var hitstop_targets: Array[Dictionary] = []
    var maximum_frames := 0
    for target_context in target_contexts:
        if not _target_reaction_is_current(target_context):
            target_context["hitstop_finished"] = true
            continue
        var target_view := target_context["target_view"] as Dictionary
        var target_player := _frame_player_from_view(target_view)
        var remaining_frames := int(target_context.get("hitstop_frames", 0))
        if target_player == null or remaining_frames <= 0:
            target_context["hitstop_finished"] = true
            continue
        var base_position := _live_view_anchor(target_view)
        var source_anchor := _live_view_anchor(attack_context["source_view"] as Dictionary)
        var shake_step := Vector2.RIGHT
        if not source_anchor.is_equal_approx(base_position):
            shake_step = GCombatFormation.movement_step_towards(
                source_anchor,
                base_position,
                ORIGINAL_HITSTOP_SHAKE_SPEED_CODE
            )
        else:
            shake_step *= float(ORIGINAL_HITSTOP_SHAKE_SPEED_CODE) / 4.0
        hitstop_targets.append({
            "target_context": target_context,
            "target_view": target_view,
            "target_player": target_player,
            "base_position": base_position,
            "shake_step": shake_step,
            "remaining_frames": remaining_frames,
            "original_update_count": ORIGINAL_EXTENDED_HITSTOP_UPDATES \
                if remaining_frames == EXTENDED_HITSTOP_RENDER_FRAMES \
                else ORIGINAL_NORMAL_HITSTOP_UPDATES,
            "resume_player": target_player.playing,
            "finishing_impact": bool(target_context.get("finishing_hitstop", false)),
        })
        maximum_frames = maxi(maximum_frames, remaining_frames)
        target_player.pause()

    while maximum_frames > 0:
        if not is_inside_tree():
            _finish_attack_hitstop_task(attack_context)
            return
        await get_tree().process_frame
        if not is_inside_tree():
            _finish_attack_hitstop_task(attack_context)
            return
        maximum_frames -= 1
        for hitstop_target in hitstop_targets:
            var remaining_frames := int(hitstop_target["remaining_frames"])
            if remaining_frames <= 0:
                continue
            var target_context := hitstop_target["target_context"] as Dictionary
            if not _target_reaction_is_current(target_context):
                target_context["hitstop_finished"] = true
                hitstop_target["remaining_frames"] = 0
                continue
            var target_view := hitstop_target["target_view"] as Dictionary
            var completed_frames := int(target_context["hitstop_frames"]) \
                - remaining_frames + 1
            var completed_original_updates := mini(
                int(hitstop_target["original_update_count"]),
                floori(
                    float(completed_frames * ORIGINAL_UPDATES_PER_RENDER_FRAME_NUMERATOR) \
                        / float(ORIGINAL_UPDATES_PER_RENDER_FRAME_DENOMINATOR)
                )
            )
            var offset := hitstop_target["shake_step"] as Vector2 \
                if completed_original_updates % 2 == 1 else Vector2.ZERO
            _apply_hit_shake_offset(offset, target_view, hitstop_target["base_position"] as Vector2)
            remaining_frames -= 1
            hitstop_target["remaining_frames"] = remaining_frames
            if remaining_frames == 0:
                _apply_hit_shake_offset(Vector2.ZERO, target_view, hitstop_target["base_position"] as Vector2)
                target_context["hitstop_finished"] = true
                var target_player := hitstop_target["target_player"] as FramePlayer
                if bool(hitstop_target["resume_player"]) and is_instance_valid(target_player):
                    target_player.start()
                if bool(hitstop_target["finishing_impact"]) \
                    and _uses_original_post_hit_reaction(target_context):
                    _start_post_hit_reaction_async(
                        attack_context,
                        target_context,
                        hitstop_target["base_position"] as Vector2
                    )

    if pause_source and resume_source and is_instance_valid(source_player):
        source_player.start()
    _finish_attack_hitstop_task(attack_context)

func _uses_original_post_hit_reaction(target_context: Dictionary) -> bool:
    if bool(target_context.get("miss", false)) or bool(target_context.get("dodge", false)):
        return false
    if not str(target_context.get("special_reaction", "")).is_empty():
        return false
    var death_presentation := int(target_context.get("death_presentation", DeathPresentation.NONE))
    return death_presentation != DeathPresentation.DIRECT_KNOCKBACK \
        and death_presentation != DeathPresentation.BOUNCE_KNOCKBACK

func _start_post_hit_reaction_async(
    attack_context: Dictionary,
    target_context: Dictionary,
    base_position: Vector2
) -> void:
    if bool(target_context.get("post_hit_reaction_started", false)):
        return
    target_context["post_hit_reaction_started"] = true
    target_context["post_hit_reaction_done"] = false
    _start_target_reaction_task(attack_context)
    _run_post_hit_reaction_async(attack_context, target_context, base_position)

func _run_post_hit_reaction_async(
    attack_context: Dictionary,
    target_context: Dictionary,
    base_position: Vector2
) -> void:
    var target_view := target_context["target_view"] as Dictionary
    var target_player := _frame_player_from_view(target_view)
    var source_view := attack_context["source_view"] as Dictionary
    if target_player == null or not _target_reaction_is_current(target_context):
        _finish_post_hit_reaction_task(attack_context, target_context)
        return

    var initial_speed_code := ORIGINAL_POST_HIT_CRITICAL_RETREAT_SPEED_CODE \
        if bool(target_context.get("critical", false)) or bool(target_context.get("death", false)) \
        else ORIGINAL_POST_HIT_NORMAL_RETREAT_SPEED_CODE
    var retreat_offset := _original_post_hit_retreat_offset(
        _live_view_anchor(source_view),
        base_position,
        initial_speed_code
    )
    var retreat_position := base_position + retreat_offset
    var retreat_update_count := floori(
        float(initial_speed_code) / float(ORIGINAL_POST_HIT_RETREAT_SPEED_DECREMENT)
    ) + 1
    var retreat_frame_count := _original_updates_to_render_frames(retreat_update_count)
    for frame_number in range(1, retreat_frame_count + 1):
        if not is_inside_tree() \
            or not is_instance_valid(target_player) \
            or not _target_reaction_is_current(target_context):
            _finish_post_hit_reaction_task(attack_context, target_context)
            return
        await get_tree().process_frame
        if not is_inside_tree() \
            or not is_instance_valid(target_player) \
            or not _target_reaction_is_current(target_context):
            _finish_post_hit_reaction_task(attack_context, target_context)
            return
        var linear_progress := float(frame_number) / float(retreat_frame_count)
        var retreat_progress := 1.0 - pow(1.0 - linear_progress, 2.0)
        _set_view_anchor(target_view, base_position + retreat_offset * retreat_progress)
    _set_view_anchor(target_view, retreat_position)

    var hold_frame_count := _original_updates_to_render_frames(ORIGINAL_POST_HIT_HOLD_UPDATES)
    for _frame_number in range(hold_frame_count):
        if not is_inside_tree() \
            or not is_instance_valid(target_player) \
            or not _target_reaction_is_current(target_context):
            _finish_post_hit_reaction_task(attack_context, target_context)
            return
        await get_tree().process_frame
    if not _target_reaction_is_current(target_context):
        _finish_post_hit_reaction_task(attack_context, target_context)
        return

    # 原版死亡分支在后退结束后进入专用归位状态, 直接走向自身原阵位再倒地;
    # 反击链末段的存活目标同样直接归位, 使用既有近战归位移动.
    # 中途仍有后续反击时继续保持本次交战位置.
    var returning_after_death := bool(target_context.get("death", false))
    var returning_after_counter := bool(target_context.get("return_home_after_reaction", false))
    var return_position := _home_anchor(target_view) \
        if returning_after_death or returning_after_counter else base_position
    var return_direction := _direction_between(
        retreat_position,
        return_position,
        int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
    )
    if returning_after_counter and not returning_after_death:
        _set_action_focus_source(target_context["target_key"], target_view)
        await _move_unit_view_to(target_view, return_position, return_direction)
        _finish_post_hit_reaction_task(attack_context, target_context)
        return
    var return_speed_code := ORIGINAL_KNOCKDOWN_RETURN_SPEED_CODE \
        if returning_after_death else ORIGINAL_POST_HIT_RETURN_SPEED_CODE
    _play_unit_walk(target_view, return_direction)
    var return_step_pixels := float(return_speed_code) / 4.0
    var return_distance := retreat_position.distance_to(return_position)
    var return_update_count := maxi(1, ceili(return_distance / return_step_pixels))
    var return_frame_count := _original_updates_to_render_frames(return_update_count)
    for frame_number in range(1, return_frame_count + 1):
        if not is_inside_tree() \
            or not is_instance_valid(target_player) \
            or not _target_reaction_is_current(target_context):
            _finish_post_hit_reaction_task(attack_context, target_context)
            return
        await get_tree().process_frame
        if not is_inside_tree() \
            or not is_instance_valid(target_player) \
            or not _target_reaction_is_current(target_context):
            _finish_post_hit_reaction_task(attack_context, target_context)
            return
        var return_progress := float(frame_number) / float(return_frame_count)
        _set_view_anchor(target_view, retreat_position.lerp(return_position, return_progress))
    _set_view_anchor(target_view, return_position)
    _finish_post_hit_reaction_task(attack_context, target_context)

func _original_post_hit_retreat_offset(
    source_position: Vector2,
    target_position: Vector2,
    initial_speed_code: int
) -> Vector2:
    var direction_index := KNOCKBACK_QUARTER_TURN
    if not source_position.is_equal_approx(target_position):
        direction_index = GCombatFormation.movement_direction_index(source_position, target_position)
    var retreat_offset := Vector2.ZERO
    for speed_code in range(
        initial_speed_code,
        0,
        -ORIGINAL_POST_HIT_RETREAT_SPEED_DECREMENT
    ):
        retreat_offset += GCombatFormation.movement_step(direction_index, speed_code)
    return retreat_offset

func _original_updates_to_render_frames(update_count: int) -> int:
    assert(update_count > 0, "原版战斗更新次数必须为正数: %d." % update_count)
    return maxi(
        1,
        roundi(
            float(update_count) \
                * GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS \
                * COMBAT_RENDER_FRAMES_PER_SECOND
        )
    )

func _finish_post_hit_reaction_task(
    attack_context: Dictionary,
    target_context: Dictionary
) -> void:
    if bool(target_context.get("post_hit_reaction_done", false)):
        return
    target_context["post_hit_reaction_done"] = true
    _finish_target_reaction_task(attack_context)

func _begin_target_reaction(target_context: Dictionary) -> void:
    var target_view := target_context["target_view"] as Dictionary
    var revision := int(target_view.get("attack_reaction_revision", 0)) + 1
    target_view["attack_reaction_revision"] = revision
    target_context["attack_reaction_revision"] = revision

    # 新命中直接接管单位状态. 如果旧命中仍处于4px停顿偏移, 先丢弃旧偏移,
    # 随后的新动作会从当前逻辑脚点重新绘制, 与原版覆盖旧受击状态一致.
    if not (target_view.get("hit_shake_offset", Vector2.ZERO) as Vector2).is_zero_approx():
        target_view["hit_shake_offset"] = Vector2.ZERO
        var target_player := _frame_player_from_view(target_view)
        if target_player != null:
            _render_view_anchor(target_player, _view_anchor(target_view))

func _target_reaction_is_current(target_context: Dictionary) -> bool:
    if not target_context.has("attack_reaction_revision"):
        return true
    var target_view_value = target_context.get("target_view", null)
    if not (target_view_value is Dictionary):
        return false
    var target_view := target_view_value as Dictionary
    return int(target_view.get("attack_reaction_revision", 0)) \
        == int(target_context["attack_reaction_revision"])

func _start_attack_target_reaction(source_view: Dictionary, target_context: Dictionary) -> void:
    _begin_target_reaction(target_context)
    var target_view := target_context["target_view"] as Dictionary
    var target_direction := _direction_between(
        _view_anchor(target_view),
        _view_anchor(source_view),
        int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
    )
    var special_reaction := str(target_context.get("special_reaction", ""))
    if not special_reaction.is_empty() and special_reaction != "guardian":
        _play_unit_stand(target_view, target_direction)
        return
    if int(target_context.get("skill_id", 0)) == SKILL_GUARD_BREAK:
        _ensure_effect_controller()
        # 原版8822使用技能释放者自身的坐标, 成功和失败都显示在攻击方头顶.
        var guard_break_source_player := _frame_player_from_view(source_view)
        if effect_controller != null and guard_break_source_player != null:
            effect_controller.spawn_guard_break_prompt(
                _unit_head_anchor(source_view, false),
                guard_break_source_player.z_index
            )
        if bool(target_context.get("miss", false)) or bool(target_context.get("dodge", false)):
            return
    if bool(target_context.get("dodge", false)):
        _play_unit_stand(target_view, target_direction)
        _start_dodge_retreat_async(source_view, target_context)
        return
    if bool(target_context.get("miss", false)):
        _ensure_effect_controller()
        var miss_target_player := _frame_player_from_view(target_view)
        if effect_controller != null and miss_target_player != null:
            effect_controller.spawn_miss_prompt(
                _unit_head_anchor(target_view, false),
                miss_target_player.z_index
            )
        return
    if bool(target_context.get("guard", false)):
        _play_unit_defense_loop(target_view, target_direction)
        target_context["guard_started"] = true
        var group_reaction_state := target_context.get("group_reaction_state", {}) as Dictionary
        if not bool(group_reaction_state.get("guard_prompt_started", false)):
            group_reaction_state["guard_prompt_started"] = true
            _ensure_effect_controller()
            var target_player := _frame_player_from_view(target_view)
            if effect_controller != null and target_player != null:
                effect_controller.spawn_guard_prompt(
                    _unit_head_anchor(target_view, false),
                    target_player.z_index
                )
        return
    _ensure_effect_controller()
    var target_token := str(target_context["target_token"])
    if effect_controller != null and effect_controller.has_status(target_token, 4):
        return
    _play_unit_hurt(target_view, target_direction)
    target_context["hurt_started"] = true

func _on_attack_special_effect_finished(
    _effect_id: int,
    attack_context: Dictionary,
    target_context: Dictionary,
    special_reaction: String
) -> void:
    var event = attack_context["event"]
    var source_token := str(attack_context["source_token"])
    var target_token := str(target_context["target_token"])
    var source_view := attack_context["source_view"] as Dictionary
    var target_view := target_context["target_view"] as Dictionary

    if special_reaction == "mirror" or special_reaction == "acupuncture":
        var reflected_effect = _find_damage_effect(event, target_token, source_token)
        if reflected_effect != null:
            _apply_single_effect_state_deltas(
                event,
                reflected_effect,
                [source_token],
                attack_context["applied_delta_keys"]
            )
            _show_damage_from_effect(reflected_effect, source_view)
            var hurt_direction := _direction_between(
                _view_anchor(source_view),
                _view_anchor(target_view),
                int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
            )
            _play_unit_hurt(source_view, hurt_direction)
            if _damage_effect_is_death(reflected_effect):
                var reflected_death_context := {
                    "target_token": source_token,
                    "target_view": source_view,
                    "damage_effect": reflected_effect,
                    "death": true,
                    "death_presentation": _death_presentation_for_target(event, source_token),
                    "hurt_started": true,
                    "death_resolution_started": false,
                }
                _start_direct_death_resolution(attack_context, reflected_death_context, target_view)
            else:
                _finish_reflected_hurt_async(attack_context, source_view)
                return
    elif special_reaction == "light":
        var heal_effect = _find_effect_for_target(event, GPB.CombatEffect.DetailCase.HEAL, target_token)
        if heal_effect != null:
            _apply_single_effect_state_deltas(
                event,
                heal_effect,
                [target_token],
                attack_context["applied_delta_keys"]
            )
            _show_recovery_from_effect(heal_effect, target_view, target_token)

    attack_context["pending_special_results"] = maxi(
        0,
        int(attack_context.get("pending_special_results", 0)) - 1
    )

func _finish_reflected_hurt_async(attack_context: Dictionary, source_view: Dictionary) -> void:
    var source_player := _frame_player_from_view(source_view)
    if source_player != null:
        await _wait_for_player_playback(source_player)
    attack_context["pending_special_results"] = maxi(
        0,
        int(attack_context.get("pending_special_results", 0)) - 1
    )

func _apply_attack_source_heals(attack_context: Dictionary) -> void:
    if bool(attack_context.get("source_results_applied", false)):
        return
    attack_context["source_results_applied"] = true
    var event = attack_context["event"]
    var source_token := str(attack_context["source_token"])
    var source_view := attack_context["source_view"] as Dictionary
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.HEAL:
            continue
        if not _effect_targets_token(effect, source_token):
            continue
        _apply_single_effect_state_deltas(event, effect, [source_token], attack_context["applied_delta_keys"])
        _show_recovery_from_effect(effect, source_view, source_token)

func _start_dodge_retreat_async(source_view: Dictionary, target_context: Dictionary) -> void:
    var target_view := target_context["target_view"] as Dictionary
    target_view["action_focus_blocked"] = true
    var target_player := _frame_player_from_view(target_view)
    if target_player == null:
        target_context["dodge_retreat_done"] = true
        return
    var base_position := target_player.position
    var retreat_direction := (_view_anchor(target_view) - _view_anchor(source_view)).normalized()
    if retreat_direction.length_squared() <= 0.0001:
        retreat_direction = Vector2.RIGHT
    var dodge_position := base_position + retreat_direction * DODGE_DISTANCE_PIXELS
    target_context["dodge_position"] = dodge_position
    var tween := create_tween()
    tween.tween_property(target_player, "position", dodge_position, DODGE_MOVE_SECONDS) \
        .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    await tween.finished
    target_context["dodge_retreat_done"] = true

func _start_dodge_return_async(attack_context: Dictionary, target_context: Dictionary) -> void:
    attack_context["pending_tasks"] = int(attack_context.get("pending_tasks", 0)) + 1
    _finish_dodge_return_async(attack_context, target_context)

func _finish_dodge_return_async(attack_context: Dictionary, target_context: Dictionary) -> void:
    while not bool(target_context.get("dodge_retreat_done", false)):
        if not is_inside_tree():
            _finish_attack_task(attack_context)
            return
        await get_tree().process_frame
    var target_view := target_context["target_view"] as Dictionary
    var target_player := _frame_player_from_view(target_view)
    if target_player != null:
        if bool(target_context.get("return_home_after_reaction", false)):
            # 反击链末段的原主动攻击者已经向本方闪避后退.
            # 先提交实际闪避脚点,再从该位置直接归阵,避免先折返攻击停靠点.
            var dodge_position := target_context.get("dodge_position", target_player.position) as Vector2
            _set_view_anchor(target_view, dodge_position)
            var home_anchor := _home_anchor(target_view)
            var return_direction := _direction_between(
                dodge_position,
                home_anchor,
                int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
            )
            _set_action_focus_source(target_context["target_key"], target_view)
            await _move_unit_view_to(target_view, home_anchor, return_direction)
        else:
            var tween := create_tween()
            tween.tween_property(target_player, "position", _view_anchor(target_view), DODGE_MOVE_SECONDS) \
                .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
            await tween.finished
    target_view["action_focus_blocked"] = false
    if target_player != null and _view_alive(target_view):
        _play_unit_stand(target_view, int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    _finish_attack_task(attack_context)

func _start_living_target_finish_async(attack_context: Dictionary, target_context: Dictionary) -> void:
    if bool(target_context.get("living_finish_started", false)):
        return
    target_context["living_finish_started"] = true
    target_context["living_finish_done"] = false
    _start_target_reaction_task(attack_context)
    _finish_living_target_async(attack_context, target_context)

func _finish_living_target_async(attack_context: Dictionary, target_context: Dictionary) -> void:
    var target_view := target_context["target_view"] as Dictionary
    var target_player := _frame_player_from_view(target_view)
    if not _target_reaction_is_current(target_context):
        _finish_living_target_task(attack_context, target_context)
        return
    if str(target_context.get("special_reaction", "")) == "guardian":
        if target_player != null and bool(target_context.get("hurt_started", false)):
            await _wait_for_player_playback(target_player)
        await _move_guardian_out_and_restore(target_context)
    elif bool(target_context.get("post_hit_reaction_started", false)):
        while not bool(target_context.get("post_hit_reaction_done", false)):
            if not is_inside_tree() or not _target_reaction_is_current(target_context):
                _finish_living_target_task(attack_context, target_context)
                return
            await get_tree().process_frame
    elif target_player != null and bool(target_context.get("hurt_started", false)):
        await _wait_for_player_playback(target_player)
    if _target_reaction_is_current(target_context) and _view_alive(target_view):
        _ensure_effect_controller()
        var target_token := str(target_context["target_token"])
        if effect_controller == null or not effect_controller.has_status(target_token, 4):
            _play_unit_stand(target_view, int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    _finish_living_target_task(attack_context, target_context)

func _finish_living_target_task(attack_context: Dictionary, target_context: Dictionary) -> void:
    if bool(target_context.get("living_finish_done", false)):
        return
    target_context["living_finish_done"] = true
    _finish_target_reaction_task(attack_context)

func _start_source_return_async(attack_context: Dictionary, source_view: Dictionary, should_return_home: bool) -> void:
    attack_context["pending_tasks"] = int(attack_context.get("pending_tasks", 0)) + 1
    _finish_source_return_async(attack_context, source_view, should_return_home)

func _finish_source_return_async(attack_context: Dictionary, source_view: Dictionary, should_return_home: bool) -> void:
    if _view_alive(source_view) and should_return_home:
        var wait_completed: bool = await _wait_original_battle_updates(ATTACK_RETURN_WAIT_UPDATES)
        if not wait_completed:
            _finish_attack_task(attack_context)
            if should_return_home:
                _finish_action_focus_for_source(source_view, false)
            return
        if _view_alive(source_view):
            var home_anchor := _home_anchor(source_view)
            var return_direction := _direction_between(
                _view_anchor(source_view),
                home_anchor,
                int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
            )
            await _move_unit_view_to(source_view, home_anchor, return_direction)
    if _view_alive(source_view) and should_return_home:
        _play_unit_stand(source_view, int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    _finish_attack_task(attack_context)
    if should_return_home:
        _finish_action_focus_for_source(source_view, false)

func _start_direct_death_resolution(
    attack_context: Dictionary,
    death_context: Dictionary,
    attacker_view: Dictionary
) -> void:
    if bool(death_context.get("death_resolution_started", false)):
        return
    death_context["death_resolution_started"] = true
    var source_token := str(attack_context.get("source_token", ""))
    var death_target_token := str(death_context.get("target_token", ""))
    var death_blocks_source := not source_token.is_empty() and death_target_token == source_token
    death_context["death_blocks_source"] = death_blocks_source
    if death_blocks_source:
        attack_context["pending_tasks"] = int(attack_context.get("pending_tasks", 0)) + 1
    else:
        _start_target_reaction_task(attack_context)
    _resolve_direct_death_async(attack_context, death_context, attacker_view)

func _resolve_direct_death_async(
    attack_context: Dictionary,
    death_context: Dictionary,
    attacker_view: Dictionary
) -> void:
    var target_view := death_context["target_view"] as Dictionary
    var target_player := _frame_player_from_view(target_view)
    if target_player == null:
        _finish_direct_death_resolution_task(attack_context, death_context)
        return

    while not bool(death_context.get("hitstop_finished", true)):
        if not is_inside_tree():
            _finish_direct_death_resolution_task(attack_context, death_context)
            return
        await get_tree().process_frame
    var shake_direction := (_view_anchor(target_view) - _view_anchor(attacker_view)).normalized()
    if shake_direction.length_squared() <= 0.0001:
        shake_direction = Vector2.RIGHT

    var death_presentation := int(death_context.get("death_presentation", DeathPresentation.NONE))
    if death_presentation == DeathPresentation.DIRECT_KNOCKBACK \
        or death_presentation == DeathPresentation.BOUNCE_KNOCKBACK:
        await _fly_dead_unit_out_async(target_view, shake_direction, death_presentation)
        _finish_direct_death_resolution_task(attack_context, death_context)
        return

    if bool(death_context.get("post_hit_reaction_started", false)):
        while not bool(death_context.get("post_hit_reaction_done", false)):
            if not is_inside_tree():
                _finish_direct_death_resolution_task(attack_context, death_context)
                return
            await get_tree().process_frame
    else:
        target_player.start()
        await _wait_for_player_playback(target_player)
    # 无原版受击后退流程时, 死亡处理仍需保证单位回到原阵位后再倒地.
    var home_anchor := _home_anchor(target_view)
    if _view_anchor(target_view).distance_to(home_anchor) > 1.0:
        var return_direction := _direction_between(
            _view_anchor(target_view),
            home_anchor,
            int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )
        await _move_unit_view_to(target_view, home_anchor, return_direction, true)
    _play_unit_faint(
        target_view,
        int(target_view.get("direction", target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    )
    await _wait_for_player_playback(target_player)
    _freeze_unit_animation_on_last_frame(target_view)
    target_view["faint_pose_locked"] = true
    if death_presentation == DeathPresentation.KNOCKDOWN:
        _ensure_effect_controller()
        if effect_controller != null:
            _start_death_orbit_with_sound(
                str(death_context["target_token"]),
                target_player,
                target_view
            )
    _finish_direct_death_resolution_task(attack_context, death_context)

func _finish_direct_death_resolution_task(
    attack_context: Dictionary,
    death_context: Dictionary
) -> void:
    if bool(death_context.get("death_blocks_source", false)):
        _finish_attack_task(attack_context)
    else:
        _finish_target_reaction_task(attack_context)

func _shake_unit_async(
    unit_view: Dictionary,
    direction: Vector2,
    duration_seconds: float,
    oscillation_count: int,
    initial_pixels: float
) -> void:
    var player := _frame_player_from_view(unit_view)
    if player == null:
        await _wait_seconds(duration_seconds)
        return
    var base_position := player.position
    var previous_offset := Vector2.ZERO
    var half_step_count := oscillation_count * 2
    var half_step_seconds := duration_seconds / float(half_step_count)
    var tween := create_tween()
    for step_index in range(half_step_count):
        var remaining_ratio := 1.0 - float(step_index + 1) / float(half_step_count)
        var sign_value := 1.0 if step_index % 2 == 0 else -1.0
        var target_offset := direction * initial_pixels * remaining_ratio * sign_value
        tween.tween_method(
            Callable(self, "_apply_hit_shake_offset").bind(unit_view, base_position),
            previous_offset,
            target_offset,
            half_step_seconds
        )
        previous_offset = target_offset
    await tween.finished
    _apply_hit_shake_offset(Vector2.ZERO, unit_view, base_position)

func _apply_hit_shake_offset(offset: Vector2, unit_view: Dictionary, base_position: Vector2) -> void:
    unit_view["hit_shake_offset"] = offset
    var player := _frame_player_from_view(unit_view)
    if player != null:
        player.position = base_position + offset

func _fly_dead_unit_out_async(
    unit_view: Dictionary,
    direction: Vector2,
    death_presentation: int
) -> void:
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return
    assert(
        death_presentation == DeathPresentation.DIRECT_KNOCKBACK \
            or death_presentation == DeathPresentation.BOUNCE_KNOCKBACK,
        "击飞流程收到非击飞死亡表现: %d." % death_presentation
    )

    player.pause()
    var should_bounce := death_presentation == DeathPresentation.BOUNCE_KNOCKBACK
    var motion_state := {
        "position": player.position,
        "direction_index": _knockback_direction_index(direction),
        # 旧客户端用同一计数器分流: 直接击飞从3开始, 因而永不进入反弹分支.
        "bounce_count": 0 if should_bounce else KNOCKBACK_BOUNCE_LIMIT,
    }
    if not should_bounce:
        _play_sound_stream(DIRECT_KNOCKBACK_SOUND_ID, DIRECT_KNOCKBACK_SOUND, "直接击飞")

    # 原版与当前客户端都使用640x480战斗逻辑画面. 击飞边界不跟随测试视口或
    # 外部窗口尺寸变化, 保持原版第3次反射后从对侧离开106px再清除显示.
    var viewport_rect := ORIGINAL_BATTLE_VIEWPORT_RECT
    var step_accumulator := 0.0
    while not _knockback_position_is_outside(
        motion_state["position"] as Vector2,
        viewport_rect
    ):
        await get_tree().process_frame
        if not is_inside_tree() or not is_instance_valid(player):
            return

        step_accumulator += _battle_frame_delta_seconds()
        while step_accumulator >= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS:
            var collision_edge := _advance_knockback_motion(motion_state, viewport_rect)
            _set_view_anchor(unit_view, motion_state["position"] as Vector2)
            if collision_edge >= 0:
                _play_sound_stream(BOUNCE_KNOCKBACK_SOUND_ID, BOUNCE_KNOCKBACK_SOUND, "反弹击飞")

            if should_bounce:
                var pose_direction := _next_knockback_pose_direction(
                    int(unit_view.get("direction", GPB.AssetDirection.AssetDirection_Down)),
                    int(motion_state["bounce_count"])
                )
                _set_frozen_knockback_pose_direction(unit_view, pose_direction)

            step_accumulator -= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
            if _knockback_position_is_outside(
                motion_state["position"] as Vector2,
                viewport_rect
            ):
                break

    if is_instance_valid(player):
        player.visible = false
        _finish_action_focus_for_source(unit_view, true)

# 单次固定步进与旧客户端状态机一致: 先移动, 前三次越界时反射方向并增加计数;
# 第三次反射之后仍向场内运动, 再从对侧穿出106px才清除显示.
func _advance_knockback_motion(motion_state: Dictionary, viewport_rect: Rect2) -> int:
    assert(viewport_rect.size.x > 0.0 and viewport_rect.size.y > 0.0, "击飞视口尺寸必须大于0.")
    var direction_index := int(motion_state.get("direction_index", -1))
    var bounce_count := int(motion_state.get("bounce_count", -1))
    assert(direction_index >= 0 and direction_index < KNOCKBACK_DIRECTION_COUNT, "击飞方向下标越界: %d." % direction_index)
    assert(bounce_count >= 0 and bounce_count <= KNOCKBACK_BOUNCE_LIMIT, "击飞反弹次数越界: %d." % bounce_count)

    var position: Vector2 = motion_state.get("position", Vector2.ZERO)
    position += _knockback_motion_vector(direction_index) * KNOCKBACK_STEP_PIXELS
    motion_state["position"] = position
    if bounce_count >= KNOCKBACK_BOUNCE_LIMIT:
        return -1

    var collision_edge := _knockback_collision_edge(position, direction_index, viewport_rect)
    if collision_edge < 0:
        return -1
    motion_state["direction_index"] = _reflected_knockback_direction(direction_index, collision_edge)
    motion_state["bounce_count"] = bounce_count + 1
    return collision_edge

# 方向0从正上方开始并顺时针递增, 8/16/24分别是右/下/左.
func _knockback_direction_index(direction: Vector2) -> int:
    assert(direction.length_squared() > 0.0001, "击飞方向向量不能为空.")
    var degrees_from_up := fposmod(rad_to_deg(direction.angle()) + 90.0, 360.0)
    var rounded_index := int(floor(
        (degrees_from_up + KNOCKBACK_DIRECTION_DEGREES * 0.5) \
            / KNOCKBACK_DIRECTION_DEGREES
    ))
    return posmod(rounded_index, KNOCKBACK_DIRECTION_COUNT)

func _knockback_motion_vector(direction_index: int) -> Vector2:
    assert(direction_index >= 0 and direction_index < KNOCKBACK_DIRECTION_COUNT, "击飞方向下标越界: %d." % direction_index)
    var radians := deg_to_rad(
        float(direction_index) * KNOCKBACK_DIRECTION_DEGREES - 90.0
    )
    return Vector2(cos(radians), sin(radians))

# 边界检测顺序保持原版的上、右、下、左. 对角线同一步同时越过两条边时,
# 只处理优先命中的一条边, 下一次固定步进再处理另一条.
func _knockback_collision_edge(
    position: Vector2,
    direction_index: int,
    viewport_rect: Rect2
) -> int:
    if (direction_index < KNOCKBACK_QUARTER_TURN \
        or direction_index > KNOCKBACK_THREE_QUARTER_TURN) \
        and position.y <= viewport_rect.position.y:
        return 0
    if direction_index > 0 \
        and direction_index < KNOCKBACK_HALF_TURN \
        and position.x >= viewport_rect.end.x:
        return 1
    if direction_index > KNOCKBACK_QUARTER_TURN \
        and direction_index < KNOCKBACK_THREE_QUARTER_TURN \
        and position.y >= viewport_rect.end.y:
        return 2
    if direction_index > KNOCKBACK_HALF_TURN \
        and position.x <= viewport_rect.position.x:
        return 3
    return -1

func _reflected_knockback_direction(direction_index: int, collision_edge: int) -> int:
    assert(direction_index >= 0 and direction_index < KNOCKBACK_DIRECTION_COUNT, "击飞方向下标越界: %d." % direction_index)
    match collision_edge:
        0, 2:
            return posmod(KNOCKBACK_HALF_TURN - direction_index, KNOCKBACK_DIRECTION_COUNT)
        1, 3:
            return posmod(KNOCKBACK_DIRECTION_COUNT - direction_index, KNOCKBACK_DIRECTION_COUNT)
        _:
            assert(false, "击飞碰撞边界无效: %d." % collision_edge)
            return direction_index

func _knockback_position_is_outside(position: Vector2, viewport_rect: Rect2) -> bool:
    return position.x < viewport_rect.position.x - KNOCKBACK_OUTSIDE_MARGIN \
        or position.x > viewport_rect.end.x + KNOCKBACK_OUTSIDE_MARGIN \
        or position.y < viewport_rect.position.y - KNOCKBACK_OUTSIDE_MARGIN \
        or position.y > viewport_rect.end.y + KNOCKBACK_OUTSIDE_MARGIN

# 八方向动画枚举本身按顺时针排列. 第一次飞向边界时顺时针转, 每次反弹后
# 根据反弹次数奇偶切换旋转方向, 与旧客户端的方向帧轮转一致.
func _next_knockback_pose_direction(direction: int, bounce_count: int) -> int:
    assert(
        direction >= GPB.AssetDirection.AssetDirection_Up \
            and direction <= GPB.AssetDirection.AssetDirection_UpLeft,
        "击飞动画方向无效: %d." % direction
    )
    var direction_step := -1 if (bounce_count & 1) == 1 else 1
    return posmod(direction - 1 + direction_step, 8) + 1

# 只替换当前Hurt动作的方向帧表并保留暂停帧位置. 不能调用play_pet/play_character,
# 因为它们会重启动作并发出frame_entered, 可能误触仍在等待中的攻击命中回调.
func _set_frozen_knockback_pose_direction(unit_view: Dictionary, direction: int) -> void:
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return

    var direction_frame_ids: Array[int] = []
    if bool(unit_view.get("is_pet", false)):
        var pet_entry: ConfigPet.Entry = GCfgMgr.pet.get_by_id(int(unit_view.get("unit_id", 0)))
        assert(pet_entry != null, "击飞宠物配置不存在: pet=%d." % int(unit_view.get("unit_id", 0)))
        direction_frame_ids = pet_entry.get_play_info(
            direction,
            GPB.PetAction.PetAction_Hurt
        ).ids
    else:
        var character_entry: ConfigCharacter.Entry = GCfgMgr.character.get_by_id(int(unit_view.get("unit_id", 0)))
        assert(character_entry != null, "击飞角色配置不存在: character=%d." % int(unit_view.get("unit_id", 0)))
        direction_frame_ids = character_entry.get_play_info(
            direction,
            Constants.character_animation_weapon_type(int(unit_view.get("weapon_type", GPB.CharacterWeaponType.CharacterWeaponType_Unarmed))),
            GPB.CharacterAction.CharacterAction_Hurt
        ).ids

    assert(not direction_frame_ids.is_empty(), "击飞方向缺少Hurt动画帧: direction=%d." % direction)
    var preserved_frame_index := mini(player.frame_index, direction_frame_ids.size() - 1)
    player.frame_ids = direction_frame_ids
    player.frame_index = preserved_frame_index
    player.pause()
    player.queue_redraw()
    unit_view["direction"] = direction

func _finish_attack_task(attack_context: Dictionary) -> void:
    attack_context["pending_tasks"] = maxi(0, int(attack_context.get("pending_tasks", 0)) - 1)

# 目标恢复与攻击者动作使用独立计数. 换目标时攻击者可以继续下一段,
# 同目标由段间调度等待恢复; 整组末段再等待共享计数归零, 避免遗留旧目标收尾.
func _start_target_reaction_task(attack_context: Dictionary) -> void:
    var tracker_value = attack_context.get("target_reaction_tracker", null)
    if not (tracker_value is Dictionary):
        tracker_value = {"pending": 0}
        attack_context["target_reaction_tracker"] = tracker_value
    var tracker := tracker_value as Dictionary
    tracker["pending"] = int(tracker.get("pending", 0)) + 1

func _finish_target_reaction_task(attack_context: Dictionary) -> void:
    var tracker_value = attack_context.get("target_reaction_tracker", null)
    if not (tracker_value is Dictionary):
        return
    var tracker := tracker_value as Dictionary
    tracker["pending"] = maxi(0, int(tracker.get("pending", 0)) - 1)

func _target_reaction_tasks_pending(tracker: Dictionary) -> bool:
    return int(tracker.get("pending", 0)) > 0

func _wait_for_target_reaction_tasks(tracker: Dictionary) -> void:
    while _target_reaction_tasks_pending(tracker):
        if not is_inside_tree():
            return
        await get_tree().process_frame

func _finish_attack_hitstop_task(attack_context: Dictionary) -> void:
    attack_context["pending_hitstops"] = maxi(0, int(attack_context.get("pending_hitstops", 0)) - 1)
    _finish_attack_task(attack_context)

func _wait_for_attack_player_playback(player: FramePlayer, attack_context: Dictionary) -> void:
    if player == null or not is_instance_valid(player) or player.loop:
        return
    while is_instance_valid(player):
        if player.playing:
            await player.playback_finished
            return
        if int(attack_context.get("pending_hitstops", 0)) <= 0:
            return
        if not is_inside_tree():
            return
        await get_tree().process_frame

func _wait_for_player_playback(player: FramePlayer) -> void:
    if player == null or not is_instance_valid(player) or not player.playing or player.loop:
        return
    await player.playback_finished

func _attack_action_sound_id(player: FramePlayer, frame_number: int) -> int:
    var sound_frame_numbers: Array[int] = []
    var sound_ids: Array[int] = []
    if player is PetFramePlayer:
        sound_frame_numbers = (player as PetFramePlayer).attack_action_sound_frame_numbers
        sound_ids = (player as PetFramePlayer).attack_action_sound_ids
    elif player is CharacterFramePlayer:
        sound_frame_numbers = (player as CharacterFramePlayer).attack_action_sound_frame_numbers
        sound_ids = (player as CharacterFramePlayer).attack_action_sound_ids
    else:
        return 0
    assert(sound_ids.size() == sound_frame_numbers.size(), "攻击动作音效数量与动作音效帧数量不一致: sounds=%d frames=%d." % [sound_ids.size(), sound_frame_numbers.size()])
    var sound_index := sound_frame_numbers.find(frame_number)
    if sound_index < 0:
        return 0
    return sound_ids[sound_index]

func _throw_action_sound_id(player: CharacterFramePlayer, frame_number: int) -> int:
    assert(
        player.throw_action_sound_ids.size() == player.throw_action_sound_frame_numbers.size(),
        "Throw动作音效数量与动作音效帧数量不一致: sounds=%d frames=%d." \
            % [player.throw_action_sound_ids.size(), player.throw_action_sound_frame_numbers.size()]
    )
    var sound_index := player.throw_action_sound_frame_numbers.find(frame_number)
    if sound_index < 0:
        return 0
    return player.throw_action_sound_ids[sound_index]

func _attack_impact_frame_numbers(player: FramePlayer) -> Array[int]:
    var result: Array[int] = []
    if player is PetFramePlayer:
        result = (player as PetFramePlayer).attack_impact_frame_numbers
    elif player is CharacterFramePlayer:
        result = (player as CharacterFramePlayer).attack_impact_frame_numbers
    if result.is_empty() and not player.frame_ids.is_empty():
        result.append(player.frame_ids.size())
    return result

func _attack_impact_sound_id(player: FramePlayer, impact_index: int, impact_count: int) -> int:
    var sound_ids: Array[int] = []
    if player is PetFramePlayer:
        sound_ids = (player as PetFramePlayer).attack_impact_sound_ids
    elif player is CharacterFramePlayer:
        sound_ids = (player as CharacterFramePlayer).attack_impact_sound_ids
        if sound_ids.is_empty():
            return 0
    else:
        return 0
    assert(sound_ids.size() == impact_count, "攻击表现命中音效数量与命中帧数量不一致: sounds=%d impacts=%d." % [sound_ids.size(), impact_count])
    assert(impact_index >= 0 and impact_index < sound_ids.size(), "攻击表现命中音效下标越界: index=%d count=%d." % [impact_index, sound_ids.size()])
    return sound_ids[impact_index]

func _has_audible_attack_impact(attack_context: Dictionary) -> bool:
    for target_context in attack_context["target_contexts"] as Array[Dictionary]:
        if not bool(target_context.get("miss", false)) and not bool(target_context.get("dodge", false)):
            return true
    return false

func _play_attack_action_sound(sound_id: int, target_x: float) -> void:
    _play_attack_sound_at_x(sound_id, "动作", target_x)

func _play_attack_action_sound_for_player(_player: FramePlayer, sound_id: int, target_x: float) -> void:
    _play_attack_action_sound(sound_id, target_x)

func _play_attack_impact_sound(sound_id: int, target_x: float) -> void:
    _play_attack_sound_at_x(sound_id, "表现命中", target_x)

func _play_original_hit_reaction_sound(target_x: float) -> void:
    _play_sound_stream_at_x(
        ORIGINAL_HIT_REACTION_SOUND_ID,
        ORIGINAL_HIT_REACTION_SOUND,
        "原版受击 soundId=8",
        target_x
    )

func _play_status_sound(sound_id: int, target_x: float) -> void:
    _play_sound_stream_at_x(sound_id, OriginalAudioCatalog.sfx_stream(sound_id), "中毒状态", target_x)

func _play_attack_sound_at_x(
    sound_id: int,
    sound_label: String,
    target_x: float
) -> void:
    if OriginalAudioCatalog.is_silent_sfx_id(sound_id):
        return
    var stream := OriginalAudioCatalog.sfx_stream(sound_id)
    _play_sound_stream_at_x(sound_id, stream, "攻击%s soundId=%d" % [sound_label, sound_id], target_x)

func _try_begin_original_sound_playback(sound_id: int, now_msec: int) -> bool:
    assert(sound_id > 0, "原版音效ID必须为正整数: %d." % sound_id)
    var cooldown_until_msec := int(_original_sound_cooldown_until_msec_by_id.get(sound_id, -1))
    if now_msec < cooldown_until_msec:
        return false
    _original_sound_cooldown_until_msec_by_id[sound_id] = now_msec + ORIGINAL_SOUND_COOLDOWN_MSEC
    return true

# 战斗音效读取所属角色的“声音”设置. 服务端只下发表现类型, 不记录也不控制声音设置.
func _play_sound_stream(sound_id: int, stream: AudioStream, sound_label: String) -> void:
    if not GTrayConfig.get_character_sound_enabled(character_uuid):
        return

    assert(stream != null, "%s音效资源不存在." % sound_label)
    if not _try_begin_original_sound_playback(sound_id, Time.get_ticks_msec()):
        return
    var sound_player := AudioStreamPlayer.new()
    sound_player.stream = stream
    add_child(sound_player)
    sound_player.finished.connect(sound_player.queue_free, CONNECT_ONE_SHOT)
    sound_player.play()

func _play_sound_stream_at_x(sound_id: int, stream: AudioStream, sound_label: String, target_x: float) -> void:
    if not GTrayConfig.get_character_sound_enabled(character_uuid):
        return

    assert(stream != null, "%s音效资源不存在." % sound_label)
    if not _try_begin_original_sound_playback(sound_id, Time.get_ticks_msec()):
        return
    var sound_player := AudioStreamPlayer2D.new()
    sound_player.stream = stream
    sound_player.max_distance = 100000.0
    sound_player.position = Vector2(
        float(_original_sound_pan_index(target_x)) * ORIGINAL_SOUND_PAN_PIXELS_PER_STEP,
        get_viewport_rect().size.y * 0.5
    )
    add_child(sound_player)
    sound_player.finished.connect(sound_player.queue_free, CONNECT_ONE_SHOT)
    sound_player.play()

# 普通倒地音效与死亡星星共用同一个成功节点. 击飞流程不会创建星星, 重复 token 也不会再次播放.
func _start_death_orbit_with_sound(target_token: String, target_player: FramePlayer, target_view: Dictionary) -> void:
    if effect_controller.start_death_orbit(
        target_token,
        target_player,
        Callable(self, "_death_star_anchor").bind(target_view)
    ):
        _play_sound_stream(KNOCKDOWN_STAR_SOUND_ID, KNOCKDOWN_STAR_SOUND, "普通倒地")

func _original_sound_pan_index(target_x: float) -> int:
    return clampi(
        int(target_x / ORIGINAL_SOUND_PAN_PIXELS_PER_STEP),
        0,
        ORIGINAL_SOUND_PAN_MAX
    )

func _attack_target_sound_x(target_context: Dictionary) -> float:
    var target_view = target_context.get("target_view", null)
    if target_view is Dictionary:
        return _live_view_anchor(target_view as Dictionary).x
    return float(target_context.get("target_x", 320.0))

func _attack_source_sound_x(attack_context: Dictionary) -> float:
    var source_view = attack_context.get("source_view", null)
    if source_view is Dictionary:
        return _live_view_anchor(source_view as Dictionary).x
    var source_player = attack_context.get("source_player", null)
    if source_player is FramePlayer:
        return (source_player as FramePlayer).position.x
    return 320.0

func _spawn_effect_on_unit(effect_id: int, unit_view: Dictionary) -> CombatEffectPlayer:
    _ensure_effect_controller()
    if effect_controller == null:
        return null
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return null
    return effect_controller.spawn_one_shot(effect_id, _unit_visual_center(unit_view, true), player.z_index)

func _battle_frame_delta_seconds() -> float:
    var delta_seconds := get_process_delta_time()
    if delta_seconds <= 0.0:
        return GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
    return delta_seconds

func _wait_original_battle_updates(update_count: int) -> bool:
    assert(update_count >= 0, "原版战斗等待更新次数不能为负数: %d." % update_count)
    var remaining_updates := update_count
    var update_seconds_budget := 0.0
    while remaining_updates > 0:
        if not is_inside_tree():
            return false
        await get_tree().process_frame
        if not is_inside_tree():
            return false
        update_seconds_budget += _battle_frame_delta_seconds()
        while update_seconds_budget >= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS \
            and remaining_updates > 0:
            remaining_updates -= 1
            update_seconds_budget -= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
    return true

func _move_unit_view_to(
    unit_view: Dictionary, target_anchor: Vector2, direction: int,
    allow_dead: bool = false, pixels_per_second: float = COMBAT_MOVEMENT_PIXELS_PER_SECOND
) -> void:
    var player := _frame_player_from_view(unit_view)
    if player == null or (not allow_dead and not _view_alive(unit_view)):
        return

    var start_anchor := _view_anchor(unit_view)
    if start_anchor.is_equal_approx(target_anchor):
        _set_view_anchor(unit_view, target_anchor)
        return

    _play_unit_walk(unit_view, direction)
    player.z_index = int(target_anchor.y)
    var tween := create_tween()
    tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    tween.tween_method(
        Callable(self, "_render_movement_position").bind(player),
        start_anchor,
        target_anchor,
        _unit_movement_duration(start_anchor, target_anchor, pixels_per_second)
    ).set_trans(Tween.TRANS_LINEAR)
    await tween.finished
    if not is_inside_tree() or not is_instance_valid(player):
        return
    if not allow_dead and not _view_alive(unit_view):
        return
    _set_view_anchor(unit_view, target_anchor)

func _unit_movement_duration(from_anchor: Vector2, target_anchor: Vector2, pixels_per_second: float) -> float:
    assert(is_finite(pixels_per_second) and pixels_per_second > 0.0, "战斗单位移动速度必须为有限正数: %s." % str(pixels_per_second))
    return from_anchor.distance_to(target_anchor) / pixels_per_second

func _render_movement_position(anchor: Vector2, player: FramePlayer) -> void:
    if not is_instance_valid(player):
        return
    # Tween只负责计算线性进度. 每次物理更新都转换为原版使用的整数绘制坐标,
    # 避免渲染帧波动时直接把浮点位置交给透明窗口合成而产生边缘闪烁.
    player.position = Vector2(floori(anchor.x), floori(anchor.y))

func _melee_approach_target(source_anchor: Vector2, target_anchor: Vector2) -> Vector2:
    var target_offset := target_anchor - source_anchor
    var target_distance := target_offset.length()
    if target_distance <= float(GCombatFormation.MELEE_ATTACK_STOP_DISTANCE):
        return source_anchor
    var approach_target := target_anchor \
        - target_offset / target_distance * float(GCombatFormation.MELEE_ATTACK_STOP_DISTANCE)
    return Vector2(roundf(approach_target.x), roundf(approach_target.y))

func _move_unit_view_to_attack_range(source_view: Dictionary, target_view: Dictionary) -> void:
    var source_player := _frame_player_from_view(source_view)
    if source_player == null or not _view_alive(source_view):
        return

    debug_attack_points.clear()
    _queue_main_window_debug_redraw()
    var source_anchor := _view_anchor(source_view)
    var target_anchor := _live_view_anchor(target_view)
    var approach_target := _melee_approach_target(source_anchor, target_anchor)
    if source_anchor.is_equal_approx(approach_target):
        _set_view_anchor(source_view, source_anchor)
        debug_attack_points = [source_anchor]
        _queue_main_window_debug_redraw()
        return

    var visible_direction := _direction_between(
        source_anchor,
        target_anchor,
        int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
    )
    await _move_unit_view_to(source_view, approach_target, visible_direction)
    if not is_inside_tree() or not is_instance_valid(source_player) or not _view_alive(source_view):
        return
    source_anchor = _view_anchor(source_view)
    debug_attack_points = [source_anchor]
    _queue_main_window_debug_redraw()

func _effect_targets_token(effect, target_token: String) -> bool:
    for target_key in effect.get_affected_unit_key_list():
        if _unit_key_token(target_key) == target_token:
            return true
    for unit_delta in effect.get_unit_delta_list():
        if unit_delta != null and _unit_key_token(unit_delta.get_unit_key()) == target_token:
            return true
    return false

func _show_damage_number(
    unit_view: Dictionary,
    displayed_damage: int,
    critical: bool = false
) -> CombatNumberDisplay:
    var sprite_id := (
        CRITICAL_DAMAGE_NUMBER_SPRITE_ID
        if critical
        else NORMAL_DAMAGE_NUMBER_SPRITE_ID
    )
    return _show_combat_number(unit_view, displayed_damage, sprite_id, "DamageNumber")

func _show_combat_number(
    unit_view: Dictionary,
    displayed_value: int,
    sprite_id: int,
    display_name: String,
    baseline_offset_y: float = 0.0
) -> CombatNumberDisplay:
    # 伤害和恢复统一只显示正数, 合击前序成员及手下留情等零伤害结果不创建飘字.
    if displayed_value <= 0:
        return null
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return null
    var frame_rect := player.get_current_frame_rect()
    if frame_rect.size.x <= 0.0 or frame_rect.size.y <= 0.0:
        return null

    var config_entry := GCfgMgr.common_sprite_config.get_by_id(sprite_id)
    assert(config_entry != null, "战斗数字配置不存在: sprite=%d." % sprite_id)
    if config_entry == null:
        return null

    var display := CombatNumberDisplay.new()
    display.name = display_name
    if not display.configure(config_entry, displayed_value):
        display.free()
        return null
    display.scale = Vector2.ONE * COMBAT_NUMBER_SCALE

    unit_root.add_child(display)
    display.z_index = player.z_index + 1000
    var positions := _combat_number_positions(player, frame_rect, baseline_offset_y)
    var start_position := positions[0] as Vector2
    var peak_position := positions[1] as Vector2
    display.position = start_position
    combat_number_displays.append(display)

    var tween := create_tween().bind_node(display)
    tween.tween_property(display, "position", peak_position, DAMAGE_NUMBER_RISE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(display, "position", start_position, DAMAGE_NUMBER_FALL_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tween.tween_interval(DAMAGE_NUMBER_HOLD_SECONDS)
    tween.tween_callback(_remove_combat_number.bind(display))
    return display

func _combat_number_positions(
    player: FramePlayer,
    frame_rect: Rect2,
    baseline_offset_y: float = 0.0
) -> Array[Vector2]:
    var start_position := player.position + Vector2(
        frame_rect.get_center().x,
        frame_rect.position.y - 4.0 + baseline_offset_y
    )
    return [start_position, start_position - Vector2(0.0, DAMAGE_NUMBER_RISE_PIXELS)]

func _remove_combat_number(display: CombatNumberDisplay) -> void:
    combat_number_displays.erase(display)
    if is_instance_valid(display):
        display.queue_free()

func _play_unit_stand(unit_view: Dictionary, direction: int) -> void:
    if not _view_alive(unit_view):
        return
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Stand,
        GPB.CharacterAction.CharacterAction_Stand,
        true
    )

func _play_unit_walk(unit_view: Dictionary, direction: int) -> void:
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Walk,
        GPB.CharacterAction.CharacterAction_Walk,
        true
    )

func _play_unit_attack(unit_view: Dictionary, direction: int) -> void:
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Attack,
        GPB.CharacterAction.CharacterAction_Attack,
        false
    )

func _play_unit_throw(unit_view: Dictionary, direction: int) -> void:
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Attack,
        GPB.CharacterAction.CharacterAction_Throw,
        false
    )

func _play_unit_wave(unit_view: Dictionary, direction: int) -> void:
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Attack,
        GPB.CharacterAction.CharacterAction_Wave,
        false
    )

func _play_unit_defense(unit_view: Dictionary, direction: int) -> void:
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Defense,
        GPB.CharacterAction.CharacterAction_Defense,
        false
    )

func _play_unit_defense_loop(unit_view: Dictionary, direction: int) -> void:
    _play_unit_defense(unit_view, direction)
    var player := _frame_player_from_view(unit_view)
    if player != null:
        player.enable_loop()

func _play_unit_hurt(unit_view: Dictionary, direction: int) -> void:
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Hurt,
        GPB.CharacterAction.CharacterAction_Hurt,
        false
    )

func _play_unit_sad(unit_view: Dictionary, direction: int) -> void:
    assert(not bool(unit_view.get("is_pet", false)), "宠物动作契约不支持Sad.")
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Stand,
        GPB.CharacterAction.CharacterAction_Sad,
        false
    )

func _play_unit_faint(unit_view: Dictionary, direction: int) -> void:
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Faint,
        GPB.CharacterAction.CharacterAction_Faint,
        false
    )

func _play_unit_animation(unit_view: Dictionary, direction: int, pet_action: int, character_action: int, should_loop: bool) -> void:
    unit_view["is_standing"] = (
        pet_action == GPB.PetAction.PetAction_Stand
        and character_action == GPB.CharacterAction.CharacterAction_Stand
    )
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return

    var anchor := _view_anchor(unit_view)
    if bool(unit_view.get("is_pet", false)):
        (player as PetFramePlayer).play_pet(int(unit_view.get("unit_id", 0)), direction, pet_action, anchor)
    else:
        (player as CharacterFramePlayer).play_character(
            int(unit_view.get("unit_id", 0)),
            int(unit_view.get("weapon_type", GPB.CharacterWeaponType.CharacterWeaponType_Unarmed)),
            direction,
            character_action,
            anchor
        )
    if not should_loop:
        player.disable_loop()
    unit_view["direction"] = direction
    _render_view_anchor(player, anchor)

func _play_faint_if_dead(unit_view: Dictionary) -> void:
    if _view_alive(unit_view):
        return
    if bool(unit_view.get("faint_pose_locked", false)):
        return

    _play_unit_faint(unit_view, int(unit_view.get("direction", unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))))
    await _wait_seconds(_unit_animation_duration(unit_view))
    _freeze_unit_animation_on_last_frame(unit_view)
    unit_view["faint_pose_locked"] = true

func _hold_unit_faint_pose(unit_view: Dictionary) -> void:
    if bool(unit_view.get("faint_pose_locked", false)):
        return

    _play_unit_faint(unit_view, int(unit_view.get("direction", unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))))
    _freeze_unit_animation_on_last_frame(unit_view)
    unit_view["faint_pose_locked"] = true

func _freeze_unit_animation_on_last_frame(unit_view: Dictionary) -> void:
    var player := _frame_player_from_view(unit_view)
    if player == null or player.frame_ids.is_empty():
        return

    player.frame_index = player.frame_ids.size() - 1
    player.pause()
    player.queue_redraw()

func _unit_animation_duration(unit_view: Dictionary) -> float:
    var player := _frame_player_from_view(unit_view)
    if player == null or player.frame_ids.is_empty() or player.speed <= 0.0:
        return MELEE_ACTION_MIN_SECONDS
    return maxf(MELEE_ACTION_MIN_SECONDS, float(player.frame_ids.size()) / player.speed)

func _restore_living_units_to_stand() -> void:
    _clear_action_focus(false)
    _restore_living_units_to_stand_except("")

func _restore_living_units_to_stand_except(excluded_token: String) -> void:
    var excluded := str(excluded_token)
    for token in unit_view_by_token.keys():
        if not excluded.is_empty() and str(token) == excluded:
            continue
        _restore_living_unit_to_stand(token)

func _restore_living_unit_to_stand(token) -> void:
    var unit_view = unit_view_by_token.get(token, null)
    if not (unit_view is Dictionary):
        return
    var view := unit_view as Dictionary
    if not _view_alive(view):
        return
    _ensure_effect_controller()
    if effect_controller != null and effect_controller.has_status(str(token), 4):
        return
    _play_unit_stand(view, int(view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))

# 返回动作组内全部有序CombatEffect. CombatActionStep本身不再伪装成单个效果.
func _step_result_list(step_or_group) -> Array:
    if step_or_group == null:
        return []
    if step_or_group is Array:
        var array_effects: Array = []
        for item in step_or_group:
            if item == null:
                continue
            if item.has_method("get_detail_case"):
                array_effects.append(item)
            elif item.has_method("get_effect_list"):
                array_effects.append_array(item.get_effect_list())
        return array_effects
    if step_or_group.has_method("get_detail_case"):
        return [step_or_group]
    var action_steps := _action_step_list(step_or_group)
    var effects: Array = []
    for action_step in action_steps:
        if action_step != null:
            effects.append_array(action_step.get_effect_list())
    return effects

func _action_step_list(step_or_group) -> Array:
    if step_or_group == null:
        return []
    if step_or_group is Array:
        return step_or_group
    if step_or_group.has_method("get_action_step_list"):
        return step_or_group.get_action_step_list()
    if step_or_group.has_method("get_effect_list"):
        return [step_or_group]
    return []

func _event_primary_step(event):
    var step_list := _action_step_list(event)
    if step_list.is_empty():
        return null
    return step_list[0]

func _event_skill_id(event) -> int:
    var primary_step = _event_primary_step(event)
    if primary_step == null:
        return 0
    return int(primary_step.get_skill_id())

func _effect_source_key_list(effect) -> Array:
    if effect == null or effect.get_effect_source_unit_key() == null:
        return []
    return [effect.get_effect_source_unit_key()]

func _event_has_effect_kind(event, effect_kind: int) -> bool:
    for effect in _step_result_list(event):
        if effect != null and int(effect.get_detail_case()) == effect_kind:
            return true
    return false

func _event_is_cast(event) -> bool:
    var skill_id := _event_skill_id(event)
    if skill_id in CAST_HEAL_LARGE_SKILL_IDS \
        or skill_id in CAST_HEAL_MEDIUM_SKILL_IDS \
        or skill_id in CAST_CLEANSE_SKILL_IDS \
        or skill_id in CAST_ELEMENT_REVERSE_SKILL_IDS \
        or skill_id in CAST_REACTION_SKILL_IDS \
        or skill_id in CAST_VARIABLE_RESULT_SKILL_IDS:
        return true
    if _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.DAMAGE):
        return false
    return _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.HEAL) \
        or _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.STATUS) \
        or _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.ELEMENT_REVERSE) \
        or _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.FIELD_ATTRIBUTE) \
        or _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.REACTION) \
        or _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.ATTRIBUTE_MODIFIER) \
        or _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.DODGE_BOOST) \
        or _event_has_effect_kind(event, GPB.CombatEffect.DetailCase.TRANSFORMATION)

func _event_has_element_reverse(event) -> bool:
    for effect in _step_result_list(event):
        if effect != null and int(effect.get_detail_case()) == GPB.CombatEffect.DetailCase.ELEMENT_REVERSE:
            return true
    return false

func _find_damage_effect(event, source_token: String, target_token: String):
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.DAMAGE:
            continue
        if _effect_sources_token(effect, source_token) and _effect_targets_token(effect, target_token):
            return effect
    return null

func _find_effect_for_target(event, effect_kind: int, target_token: String):
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != effect_kind:
            continue
        if _effect_targets_token(effect, target_token):
            return effect
    return null

func _damage_effect_has_outcome(effect, outcome: int) -> bool:
    if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.DAMAGE:
        return false
    var damage = effect.get_damage()
    return damage != null and int(damage.get_outcome()) == outcome

func _damage_effect_is_death(effect) -> bool:
    if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.DAMAGE:
        return false
    for unit_delta in effect.get_unit_delta_list():
        if unit_delta != null and bool(unit_delta.get_alive_changed()) and not bool(unit_delta.get_alive()):
            return true
    return false

# 服务端在一次死亡中只下发普通倒地或一种击飞. 客户端在这里把协议事实收敛成
# 单一表现枚举, 避免后续流程同时执行Faint、死亡环绕星星和击飞.
func _death_presentation_for_target(event, target_token: String) -> int:
    var knockdown_effect = _find_effect_for_target(
        event,
        GPB.CombatEffect.DetailCase.KNOCKDOWN,
        target_token
    )
    var knockback_effect = _find_effect_for_target(
        event,
        GPB.CombatEffect.DetailCase.KNOCKBACK,
        target_token
    )
    assert(
        knockdown_effect == null or knockback_effect == null,
        "同一死亡目标不能同时包含倒地和击飞表现: target=%s." % target_token
    )

    if knockback_effect != null:
        var knockback_detail = knockback_effect.get_knockback()
        assert(knockback_detail != null, "击飞效果缺少详情: target=%s." % target_token)
        var knockback_type := int(knockback_detail.get_knockback_type())
        match knockback_type:
            GPB.CombatKnockbackType.CombatKnockbackType_AccumulatedOverkill:
                return DeathPresentation.DIRECT_KNOCKBACK
            GPB.CombatKnockbackType.CombatKnockbackType_SingleHitOverkill:
                return DeathPresentation.BOUNCE_KNOCKBACK
            _:
                assert(false, "击飞效果类型无效: target=%s type=%d." % [target_token, knockback_type])
                return DeathPresentation.NONE

    if knockdown_effect != null:
        return DeathPresentation.KNOCKDOWN
    return DeathPresentation.NONE

func _event_has_targeted_effect(event, effect_kind: int, target_token: String) -> bool:
    for effect in _step_result_list(event):
        if effect != null \
            and int(effect.get_detail_case()) == effect_kind \
            and _effect_targets_token(effect, target_token):
            return true
    return false

func _attack_special_reaction(event, source_token: String, target_token: String) -> String:
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.REACTION:
            continue
        var reaction = effect.get_reaction()
        if reaction == null \
            or int(reaction.get_phase()) != GPB.CombatReactionPhase.CombatReactionPhase_Triggered:
            continue
        match int(reaction.get_reaction_type()):
            GPB.CombatReactionType.CombatReactionType_Vanish:
                if _effect_targets_token(effect, target_token):
                    return "guard"
            GPB.CombatReactionType.CombatReactionType_Absorb:
                if _effect_targets_token(effect, target_token):
                    return "light"
            GPB.CombatReactionType.CombatReactionType_Reflect:
                if _effect_sources_token(effect, target_token) \
                    and _effect_targets_token(effect, source_token):
                    return "mirror"
            GPB.CombatReactionType.CombatReactionType_Acupuncture:
                if _effect_sources_token(effect, target_token) \
                    and _effect_targets_token(effect, source_token):
                    return "acupuncture"
    return ""

# 忠犬Reaction以守护宠为效果来源、主人为受影响目标, Damage则以攻击者为来源、
# 守护宠为实际目标. 两项同时存在才视为一次完整代受, 避免客户端推测缺失战报.
func _guardian_redirect_data(event, attack_source_token: String, protected_token: String) -> Dictionary:
    for effect in _step_result_list(event):
        if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.REACTION:
            continue
        var reaction = effect.get_reaction()
        if reaction == null \
            or int(reaction.get_phase()) != GPB.CombatReactionPhase.CombatReactionPhase_Triggered \
            or int(reaction.get_reaction_type()) != GPB.CombatReactionType.CombatReactionType_Guardian \
            or not _effect_targets_token(effect, protected_token):
            continue
        var guardian_keys := _effect_source_key_list(effect)
        if guardian_keys.size() != 1:
            continue
        var guardian_key = guardian_keys[0]
        var guardian_token := _unit_key_token(guardian_key)
        var damage_effect = _find_damage_effect(event, attack_source_token, guardian_token)
        if damage_effect != null:
            return {"guardian_key": guardian_key, "damage_effect": damage_effect}
    return {}

func _move_guardian_to_intercept(target_context: Dictionary) -> void:
    var guardian_view := target_context["target_view"] as Dictionary
    var protected_view := target_context["approach_target_view"] as Dictionary
    if guardian_view.is_empty() or protected_view.is_empty() or not _view_alive(guardian_view):
        return
    guardian_view["action_focus_blocked"] = true
    await _move_capture_unit(
        guardian_view,
        _live_view_anchor(protected_view),
        GUARDIAN_INTERCEPT_SPEED_CODE
    )

func _move_guardian_out_and_restore(target_context: Dictionary) -> void:
    var guardian_view := target_context["target_view"] as Dictionary
    if guardian_view.is_empty() or not _view_alive(guardian_view):
        return
    var current_anchor := _view_anchor(guardian_view)
    var camp := int(guardian_view.get("camp", GPB.CombatCamp.CombatCamp_Defender))
    var exit_x := ORIGINAL_BATTLE_VIEWPORT_RECT.position.x - GUARDIAN_OUTSIDE_MARGIN - 1.0
    if camp == GPB.CombatCamp.CombatCamp_Initiator:
        exit_x = ORIGINAL_BATTLE_VIEWPORT_RECT.end.x + GUARDIAN_OUTSIDE_MARGIN + 1.0
    await _move_capture_unit(
        guardian_view,
        Vector2(exit_x, current_anchor.y),
        GUARDIAN_INTERCEPT_SPEED_CODE
    )
    if not is_inside_tree() or not _view_alive(guardian_view):
        return
    _set_view_anchor(guardian_view, _home_anchor(guardian_view))
    guardian_view["action_focus_blocked"] = false
    _play_unit_stand(
        guardian_view,
        int(guardian_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
    )

func _effect_sources_token(effect, source_token: String) -> bool:
    for source_key in _effect_source_key_list(effect):
        if _unit_key_token(source_key) == source_token:
            return true
    return false

func _event_source_key_list(event) -> Array:
    var key_list: Array = []
    var primary_step = _event_primary_step(event)
    if primary_step != null and primary_step.get_actor_unit_key() != null:
        key_list.append(primary_step.get_actor_unit_key())
    return _dedupe_unit_key_list(key_list)

func _event_target_key_list(event) -> Array:
    var key_list: Array = []
    var source_keys := _event_source_key_list(event)
    var source_token := ""
    if not source_keys.is_empty():
        source_token = _unit_key_token(source_keys[0])
    for step in _action_step_list(event):
        if step == null:
            continue
        if not source_token.is_empty() \
            and _unit_key_token(step.get_actor_unit_key()) != source_token:
            continue
        key_list.append_array(step.get_action_target_unit_key_list())
    if key_list.is_empty():
        for effect in _step_result_list(event):
            if effect == null:
                continue
            for unit_delta in effect.get_unit_delta_list():
                if unit_delta != null:
                    key_list.append(unit_delta.get_unit_key())
    return _dedupe_unit_key_list(key_list)

func _dedupe_unit_key_list(key_list: Array) -> Array:
    var result: Array = []
    var seen_tokens: Dictionary = {}
    for key in key_list:
        var token := _unit_key_token(key)
        if seen_tokens.has(token):
            continue
        seen_tokens[token] = true
        result.append(key)
    return result

func _apply_event_state_deltas_for_tokens(
    event,
    token_list: Array,
    applied_delta_keys: Dictionary,
    show_damage_numbers: bool = true
) -> void:
    var token_lookup: Dictionary = {}
    for token in token_list:
        token_lookup[str(token)] = true

    var effect_index := 0
    for effect in _step_result_list(event):
        if effect == null:
            continue
        effect_index += 1
        for unit_delta in effect.get_unit_delta_list():
            if unit_delta == null:
                continue
            var token := _unit_key_token(unit_delta.get_unit_key())
            if not token_lookup.has(token):
                continue
            var delta_key := _event_delta_key(event, effect, effect_index, token)
            if applied_delta_keys.has(delta_key):
                continue
            applied_delta_keys[delta_key] = true
            if show_damage_numbers:
                _show_effect_damage_number(effect, token)
            _apply_unit_state_delta(unit_delta)

func _apply_event_remaining_state_deltas(
    event,
    applied_delta_keys: Dictionary,
    show_damage_numbers: bool = true
) -> void:
    var effect_index := 0
    for effect in _step_result_list(event):
        if effect == null:
            continue
        effect_index += 1
        for unit_delta in effect.get_unit_delta_list():
            if unit_delta == null:
                continue
            var token := _unit_key_token(unit_delta.get_unit_key())
            var delta_key := _event_delta_key(event, effect, effect_index, token)
            if applied_delta_keys.has(delta_key):
                continue
            applied_delta_keys[delta_key] = true
            if show_damage_numbers:
                _show_effect_damage_number(effect, token)
            _apply_unit_state_delta(unit_delta)

func _apply_single_effect_state_deltas(
    event,
    target_effect,
    token_list: Array,
    applied_delta_keys: Dictionary
) -> void:
    if event == null or target_effect == null:
        return
    var token_lookup: Dictionary = {}
    for token in token_list:
        token_lookup[str(token)] = true

    var effect_index := 0
    for effect in _step_result_list(event):
        if effect == null:
            continue
        effect_index += 1
        if effect != target_effect:
            continue
        for unit_delta in effect.get_unit_delta_list():
            if unit_delta == null:
                continue
            var token := _unit_key_token(unit_delta.get_unit_key())
            if not token_lookup.has(token):
                continue
            var delta_key := _event_delta_key(event, effect, effect_index, token)
            if applied_delta_keys.has(delta_key):
                continue
            applied_delta_keys[delta_key] = true
            _apply_unit_state_delta(unit_delta)
        return

func _show_effect_damage_number(effect, target_token: String) -> void:
    if int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.DAMAGE or not _effect_targets_token(effect, target_token):
        return
    var damage = effect.get_damage()
    var target_view = unit_view_by_token.get(target_token, {})
    if damage == null or not (target_view is Dictionary):
        return
    var displayed_damage := int(damage.get_displayed_damage())
    if displayed_damage > 0:
        _show_damage_number(target_view as Dictionary, displayed_damage, bool(damage.get_critical()))

func _show_damage_from_effect(effect, target_view: Dictionary) -> void:
    if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.DAMAGE:
        return
    var damage = effect.get_damage()
    if damage == null:
        return
    _show_damage_number(target_view, int(damage.get_displayed_damage()), bool(damage.get_critical()))

func _show_recovery_from_effect(effect, target_view: Dictionary, target_token: String) -> void:
    if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.HEAL:
        return
    var displayed_hp := 0
    var displayed_mp := 0
    for unit_delta in effect.get_unit_delta_list():
        if unit_delta == null or _unit_key_token(unit_delta.get_unit_key()) != target_token:
            continue
        for asset_delta in unit_delta.get_asset_delta_list():
            var positive_delta := maxi(0, int(asset_delta.get_delta()))
            match int(asset_delta.get_asset_type()):
                GPB.CombatAssetType.CombatAssetType_HP:
                    displayed_hp += positive_delta
                GPB.CombatAssetType.CombatAssetType_MP:
                    displayed_mp += positive_delta

    var mp_display := _show_combat_number(
        target_view,
        displayed_mp,
        MP_RECOVERY_NUMBER_SPRITE_ID,
        "MpRecoveryNumber"
    )
    var hp_offset_y := 0.0
    if mp_display != null and displayed_hp > 0:
        hp_offset_y = (
            -mp_display.content_size.y * mp_display.scale.y
            - RECOVERY_NUMBER_STACK_GAP_PIXELS
        )
    _show_combat_number(
        target_view,
        displayed_hp,
        HP_RECOVERY_NUMBER_SPRITE_ID,
        "HpRecoveryNumber",
        hp_offset_y
    )

func _event_delta_key(_event, effect, effect_index: int, token: String) -> String:
    return "%d:%d:%s" % [effect.get_instance_id(), effect_index, token]

func _apply_unit_state_delta(unit_delta) -> void:
    if unit_delta == null or unit_delta.get_unit_key() == null:
        return

    var token := _unit_key_token(unit_delta.get_unit_key())
    var state: Dictionary = unit_state_by_token.get(token, {})
    for asset_delta in unit_delta.get_asset_delta_list():
        match int(asset_delta.get_asset_type()):
            GPB.CombatAssetType.CombatAssetType_HP:
                state["hp"] = int(asset_delta.get_after())
            GPB.CombatAssetType.CombatAssetType_MP:
                state["mp"] = int(asset_delta.get_after())
    if bool(unit_delta.get_alive_changed()):
        state["alive"] = bool(unit_delta.get_alive())
        if not bool(state["alive"]):
            _ensure_effect_controller()
            if effect_controller != null:
                # 死亡立即解除头顶毒骷髅, 避免状态特效继续跟随倒地单位并重复播放音效.
                effect_controller.stop_status(token, GPB.CombatStatusType.CombatStatusType_Poison)
                # 服务端死亡结果只下发 alive=false. 石化死亡时在表现层立即解除,
                # 避免冻结帧和石化精灵覆盖后续 Hurt/Faint, 不反推或改写服务端状态.
                effect_controller.stop_status(token, GPB.CombatStatusType.CombatStatusType_Stone)
                # 混乱与毒、石化一致由状态增量驱动表现. 死亡不会额外下发Remove,
                # 因此客户端必须立即清理头顶循环特效, 离场路径则由clear_unit统一处理.
                effect_controller.stop_status(token, GPB.CombatStatusType.CombatStatusType_Confusion)
                # Sleep同样可能因致死伤害直接结束而没有独立Remove, 必须立即清理8610.
                effect_controller.stop_status(token, GPB.CombatStatusType.CombatStatusType_Sleep)
                # 剧毒到期死亡与其他致死结果都必须立即移除持续特效.
                effect_controller.stop_status(token, GPB.CombatStatusType.CombatStatusType_DeepPoison)
    if bool(unit_delta.get_escaped_changed()):
        # escaped只更新服务端权威逃跑状态. 角色和战宠的实际在场资格及视图移除
        # 统一由同一回合的UnitLeave处理, 避免维护两套可见性规则.
        state["escaped"] = bool(unit_delta.get_escaped())
    if bool(unit_delta.get_hidden_changed()):
        state["hidden"] = bool(unit_delta.get_hidden())
    unit_state_by_token[token] = state

    if unit_view_by_token.has(token):
        var unit_view: Dictionary = unit_view_by_token[token]
        if state.has("alive"):
            unit_view["alive"] = bool(state["alive"])
            if bool(state["alive"]):
                unit_view["faint_pose_locked"] = false
            else:
                # 忠犬可能在拦截位置死亡, 死亡状态不能继续阻塞后续行动注视.
                unit_view["action_focus_blocked"] = false
        if state.has("hidden"):
            _set_unit_hidden_visual(unit_view, bool(state["hidden"]))
    for status_delta in unit_delta.get_status_delta_list():
        _apply_status_visual_delta(token, status_delta)
    _refresh_unit_status_bar(token)

func _apply_status_visual_delta(token: String, status_delta) -> void:
    if status_delta == null:
        return
    _ensure_effect_controller()
    if effect_controller == null:
        return
    var status_id := int(status_delta.get_status_type())
    var delta_type := int(status_delta.get_delta_type())
    var supported := CombatEffectController.STATUS_PRESENTATION.has(status_id)

    if delta_type == GPB.CombatStatusDeltaType.CombatStatusDeltaType_Remove:
        effect_controller.stop_status(token, status_id)
        if status_id == 4 and unit_view_by_token.has(token):
            var removed_stone_view := unit_view_by_token[token] as Dictionary
            if _view_alive(removed_stone_view):
                _play_unit_stand(
                    removed_stone_view,
                    int(removed_stone_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
                )
        return

    if delta_type not in [
        GPB.CombatStatusDeltaType.CombatStatusDeltaType_Add,
        GPB.CombatStatusDeltaType.CombatStatusDeltaType_Update,
    ]:
        return
    if not supported:
        if not warned_unsupported_status_ids.has(status_id):
            warned_unsupported_status_ids[status_id] = true
            push_warning("战斗状态缺少客户端特效映射, 已保留服务端状态但不猜测动画: status_id=%d." % status_id)
        return
    if not unit_view_by_token.has(token):
        return

    var unit_view := unit_view_by_token[token] as Dictionary
    var target_player := _frame_player_from_view(unit_view)
    if target_player == null:
        return
    if status_id == 4 and not effect_controller.has_status(token, status_id):
        _play_unit_stand(
            unit_view,
            int(unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))
        )
        target_player.frame_index = 0
        target_player.pause()
        target_player.queue_redraw()
    effect_controller.start_status(
        token,
        status_id,
        target_player,
        Callable(self, "_status_effect_anchor").bind(unit_view, status_id),
        int(status_effect_id_override_by_status.get(status_id, 0))
    )

func _sync_unit_view_alive_from_states() -> void:
    for token in unit_state_by_token.keys():
        if not unit_view_by_token.has(token):
            continue
        var unit_view: Dictionary = unit_view_by_token[token]
        var state: Dictionary = unit_state_by_token[token]
        unit_view["alive"] = bool(state.get("alive", true))
        _set_unit_hidden_visual(unit_view, bool(state.get("hidden", false)))
        if bool(unit_view["alive"]):
            unit_view["faint_pose_locked"] = false
            _ensure_effect_controller()
            if effect_controller == null or not effect_controller.has_status(str(token), 4):
                _play_unit_stand(unit_view, int(unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
        else:
            _hold_unit_faint_pose(unit_view)

func _set_unit_hidden_visual(unit_view: Dictionary, hidden: bool) -> void:
    unit_view["hidden"] = hidden
    var player := _frame_player_from_view(unit_view)
    if player != null:
        player.visible = not hidden
    var status_bar = unit_view.get("status_bar", null)
    if status_bar is CombatStatusBar:
        (status_bar as CombatStatusBar).set_phase_visible(status_bars_phase_visible and not hidden)

func _unit_view_by_key(key) -> Dictionary:
    if key == null:
        return {}
    return unit_view_by_token.get(_unit_key_token(key), {})

func _frame_player_from_view(unit_view: Dictionary) -> FramePlayer:
    var player = unit_view.get("player", null)
    if player is FramePlayer and is_instance_valid(player):
        return player
    return null

func _unit_visual_center(unit_view: Dictionary, include_hit_shake: bool) -> Vector2:
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return _view_anchor(unit_view)
    var player_position := player.position
    if not include_hit_shake:
        player_position -= unit_view.get("hit_shake_offset", Vector2.ZERO) as Vector2
    return player_position + player.get_current_frame_rect().get_center()

func _unit_head_anchor(unit_view: Dictionary, include_hit_shake: bool) -> Vector2:
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return _view_anchor(unit_view)
    var player_position := player.position
    if not include_hit_shake:
        player_position -= unit_view.get("hit_shake_offset", Vector2.ZERO) as Vector2
    var frame_rect := player.get_current_frame_rect()
    return player_position + Vector2(frame_rect.get_center().x, frame_rect.position.y - 8.0)

func _status_effect_anchor(unit_view: Dictionary, status_id: int) -> Vector2:
    if status_id in [
        GPB.CombatStatusType.CombatStatusType_Poison,
        GPB.CombatStatusType.CombatStatusType_DeepPoison,
    ]:
        var poison_player := _frame_player_from_view(unit_view)
        var foot_anchor := poison_player.position if poison_player != null else _view_anchor(unit_view)
        return foot_anchor + ORIGINAL_POISON_HEAD_OFFSET
    if status_id == 2:
        var foot_player := _frame_player_from_view(unit_view)
        return foot_player.position if foot_player != null else _view_anchor(unit_view)
    if status_id == 5:
        return _unit_visual_center(unit_view, true)
    return _unit_head_anchor(unit_view, false)

func _element_reverse_anchor(unit_view: Dictionary) -> Vector2:
    return _unit_head_anchor(unit_view, false)

func _death_star_anchor(unit_view: Dictionary) -> Vector2:
    return _unit_head_anchor(unit_view, false) - Vector2(0.0, 4.0)

func _view_alive(unit_view: Dictionary) -> bool:
    return bool(unit_view.get("alive", true))

func _view_anchor(unit_view: Dictionary) -> Vector2:
    var anchor = unit_view.get("current_anchor", Vector2.ZERO)
    if anchor is Vector2:
        return anchor
    return Vector2.ZERO

func _live_view_anchor(unit_view: Dictionary) -> Vector2:
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return _view_anchor(unit_view)
    return player.position - (unit_view.get("hit_shake_offset", Vector2.ZERO) as Vector2)

func _home_anchor(unit_view: Dictionary) -> Vector2:
    var anchor = unit_view.get("home_anchor", Vector2.ZERO)
    if anchor is Vector2:
        return anchor
    return Vector2.ZERO

func _set_view_anchor(unit_view: Dictionary, anchor: Vector2) -> void:
    unit_view["current_anchor"] = anchor
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return
    _render_view_anchor(player, anchor)

func _render_view_anchor(player: FramePlayer, anchor: Vector2) -> void:
    # 原版只把整数坐标送入绘制, 0-255余数仅参与下一次逻辑位移.
    player.position = Vector2(floori(anchor.x), floori(anchor.y))
    player.z_index = int(anchor.y)

func get_debug_attack_points() -> Array[Vector2]:
    return debug_attack_points.duplicate()

func _queue_main_window_debug_redraw() -> void:
    var main_window := GMainWindow.main_window
    if main_window != null and is_instance_valid(main_window):
        main_window.queue_redraw()

func _direction_between(from_anchor: Vector2, to_anchor: Vector2, fallback_direction: int) -> int:
    var offset := to_anchor - from_anchor
    if offset.length() <= 0.01:
        return fallback_direction

    var degrees := rad_to_deg(offset.angle())
    var sector := int(floor(fposmod(degrees + 22.5, 360.0) / 45.0))
    match sector:
        0:
            return GPB.AssetDirection.AssetDirection_Right
        1:
            return GPB.AssetDirection.AssetDirection_DownRight
        2:
            return GPB.AssetDirection.AssetDirection_Down
        3:
            return GPB.AssetDirection.AssetDirection_DownLeft
        4:
            return GPB.AssetDirection.AssetDirection_Left
        5:
            return GPB.AssetDirection.AssetDirection_UpLeft
        6:
            return GPB.AssetDirection.AssetDirection_Up
        7:
            return GPB.AssetDirection.AssetDirection_UpRight
        _:
            return fallback_direction

func _default_direction_for_camp(camp: int) -> int:
    if camp == GPB.CombatCamp.CombatCamp_Initiator:
        return GPB.AssetDirection.AssetDirection_UpLeft
    if camp == GPB.CombatCamp.CombatCamp_Defender:
        return GPB.AssetDirection.AssetDirection_DownRight
    assert(false, "未知战斗阵营: %d" % camp)
    return GPB.AssetDirection.AssetDirection_Down

func _wait_seconds(seconds: float) -> void:
    if seconds <= 0.0 or not is_inside_tree():
        return
    await get_tree().create_timer(seconds).timeout

func _append_round_result(result) -> void:
    _append_action_log("第 %d 回合结果:" % int(result.get_round()))
    var event_list: Array = result.get_event_list()
    for event_index in range(event_list.size()):
        _append_action_log(_event_text(event_list[event_index], event_index + 1))
    if result.has_settlement():
        _append_settlement_log(result.get_settlement())

func _append_settlement_log(settlement) -> void:
    if settlement == null:
        return
    _append_action_log("战斗结束: %s." % _battle_result_text(int(settlement.get_battle_result())))
    for reward in settlement.get_exp_reward_list():
        if reward != null:
            _append_action_log("%s 获得 %d EXP." % [
                _unit_label_by_key(reward.get_unit_key()),
                int(reward.get_exp_delta()),
            ])
    if settlement.has_duel_point_change():
        var duel_point_change = settlement.get_duel_point_change()
        if duel_point_change != null:
            _append_action_log("%s DP %+d, 当前 %d." % [
                _unit_label_by_key(duel_point_change.get_unit_key()),
                int(duel_point_change.get_delta()),
                int(duel_point_change.get_after()),
            ])
    for reward in settlement.get_item_reward_list():
        if reward == null:
            continue
        var item_id := int(reward.get_item_id())
        var item_entry = GCfgMgr.item_config.get_by_id(item_id)
        var item_name := "道具 %d" % item_id if item_entry == null else str(item_entry.name)
        _append_action_log("%s 获得 %s x%d." % [
            _unit_label_by_key(reward.get_unit_key()),
            item_name,
            int(reward.get_count()),
        ])

func _apply_result_state_deltas(result) -> void:
    for event in result.get_event_list():
        if event == null:
            continue
        for step in event.get_action_step_list():
            if step == null:
                continue
            for effect in _step_result_list(step):
                if effect == null:
                    continue
                for unit_delta in effect.get_unit_delta_list():
                    _apply_unit_state_delta(unit_delta)

func _event_text(event, event_order: int) -> String:
    if event == null:
        return "事件 ?: 空事件."

    var source_text := _unit_key_list_text(event.get_declared_source_unit_key_list(), "未知来源")
    var target_text := _unit_key_list_text(event.get_declared_target_unit_key_list(), "无目标")
    var event_kind := "合击" if event.get_declared_source_unit_key_list().size() > 1 else "动作"
    var lines: Array[String] = [
        "事件 %d[%s]: %s -> %s." % [event_order, event_kind, source_text, target_text],
    ]
    var step_list: Array = event.get_action_step_list()
    if step_list.is_empty():
        lines.append("  无步骤.")
    for step_index in range(step_list.size()):
        lines.append("  %s" % _step_text(step_list[step_index], step_index + 1))
    return "\n".join(lines)

func _step_text(step, step_order: int) -> String:
    if step == null:
        return "步骤 %d: 空步骤." % step_order
    var cause_text := _action_cause_text(int(step.get_cause()))
    var source_keys: Array = []
    if step.get_actor_unit_key() != null:
        source_keys.append(step.get_actor_unit_key())
    var source_text := _unit_key_list_text(source_keys, "未知来源")
    var target_text := _unit_key_list_text(step.get_action_target_unit_key_list(), "无目标")
    var skill_id := int(step.get_skill_id())
    var action_text: String
    if skill_id == 0:
        action_text = "%s 触发步骤 -> %s." % [source_text, target_text]
    elif _event_has_effect_kind(step, GPB.CombatEffect.DetailCase.GUARD):
        action_text = "%s 使用技能 %s." % [source_text, _skill_text(skill_id)]
    else:
        action_text = "%s 使用技能 %s -> %s." % [source_text, _skill_text(skill_id), target_text]
    var prefix := "步骤 %d" % step_order
    if not cause_text.is_empty():
        prefix = "%s[%s]" % [prefix, cause_text]
    var effect_parts: Array[String] = []
    for effect in _step_result_list(step):
        effect_parts.append(_effect_text(effect))
    if effect_parts.is_empty():
        return "%s: %s" % [prefix, action_text]
    return "%s: %s %s" % [prefix, action_text, " ".join(effect_parts)]

func _effect_text(effect) -> String:
    var source_text := _unit_key_list_text(_effect_source_key_list(effect), "未知来源")
    var target_text := _unit_key_list_text(effect.get_affected_unit_key_list(), "无目标")
    var delta_text := _effect_delta_text(effect)
    match int(effect.get_detail_case()):
        GPB.CombatEffect.DetailCase.DAMAGE:
            var damage = effect.get_damage()
            if damage != null:
                match int(damage.get_outcome()):
                    GPB.CombatHitOutcome.CombatHitOutcome_Miss:
                        return "%s 未命中 %s." % [source_text, target_text]
                    GPB.CombatHitOutcome.CombatHitOutcome_Dodge:
                        return "%s 闪避了 %s 的攻击." % [target_text, source_text]
            return "%s 对 %s 造成伤害%s." % [source_text, target_text, delta_text]
        GPB.CombatEffect.DetailCase.HEAL:
            return "%s 恢复生命%s." % [target_text, delta_text]
        GPB.CombatEffect.DetailCase.GUARD:
            return "%s 进入防御%s." % [target_text, delta_text]
        GPB.CombatEffect.DetailCase.STATUS:
            return "%s 状态效果%s." % [target_text, delta_text]
        GPB.CombatEffect.DetailCase.ESCAPE:
            return "%s 逃跑%s%s." % [
                source_text,
                "成功" if _escape_step_succeeded(effect) else "失败",
                delta_text,
            ]
        GPB.CombatEffect.DetailCase.ABDUCT:
            var abduct = effect.get_abduct()
            return "%s 对 %s 使用旅程伙伴%s." % [
                source_text,
                target_text,
                "成功" if abduct != null and bool(abduct.get_success()) else "失败",
            ]
        GPB.CombatEffect.DetailCase.REACTION:
            var reaction = effect.get_reaction()
            if reaction == null:
                return ""
            return "%s %s%s%s." % [
                target_text,
                _reaction_phase_text(int(reaction.get_phase())),
                _reaction_type_text(int(reaction.get_reaction_type())),
                _combat_duration_suffix(reaction.get_duration_after()),
            ]
        GPB.CombatEffect.DetailCase.ELEMENT_REVERSE:
            var element_reverse = effect.get_element_reverse()
            if element_reverse == null:
                return ""
            return "%s 属性反转%s." % [
                target_text,
                "生效" if bool(element_reverse.get_enabled()) else "解除",
            ]
        GPB.CombatEffect.DetailCase.FIELD_ATTRIBUTE:
            var field_attribute = effect.get_field_attribute()
            if field_attribute == null:
                return ""
            if bool(field_attribute.get_cleared()):
                return "场地属性已清除."
            return "场地变为%s属性, 强度 %d%s." % [
                _element_text(int(field_attribute.get_element())),
                int(field_attribute.get_power()),
                _combat_duration_suffix(field_attribute.get_duration_after()),
            ]
        GPB.CombatEffect.DetailCase.ITEM_USED:
            var item_used = effect.get_item_used()
            if item_used == null:
                return ""
            var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(int(item_used.get_item_id()))
            var item_name := item_entry.get_display_name() if item_entry != null else "道具%d" % int(item_used.get_item_id())
            return "%s 使用 %s x%d." % [source_text, item_name, int(item_used.get_count())]
        GPB.CombatEffect.DetailCase.UNIT_LEAVE:
            var unit_leave = effect.get_unit_leave()
            if unit_leave == null:
                return ""
            return "%s 离开战场, 原因: %s%s." % [
                target_text,
                _unit_leave_reason_text(int(unit_leave.get_reason())),
                delta_text,
            ]
        GPB.CombatEffect.DetailCase.ATTRIBUTE_MODIFIER:
            var modifier = effect.get_attribute_modifier()
            if modifier == null:
                return ""
            return "%s %s%s修正 %+d%%%s." % [
                target_text,
                "获得" if bool(modifier.get_enabled()) else "解除",
                _attribute_type_text(int(modifier.get_attribute_type())),
                int(modifier.get_percent_modifier()),
                _combat_duration_suffix(modifier.get_duration_after()),
            ]
        GPB.CombatEffect.DetailCase.DODGE_BOOST:
            var dodge_boost = effect.get_dodge_boost()
            if dodge_boost == null:
                return ""
            return "%s %s闪避提升, 成功阈值 0-%d%s." % [
                target_text,
                "获得" if bool(dodge_boost.get_enabled()) else "解除",
                int(dodge_boost.get_success_threshold_inclusive()),
                _combat_duration_suffix(dodge_boost.get_duration_after()),
            ]
        GPB.CombatEffect.DetailCase.TRANSFORMATION:
            var transformation = effect.get_transformation()
            if transformation == null:
                return ""
            return "%s %s%s变身, 攻%+d%% 防%+d%% 敏%+d%%%s." % [
                target_text,
                "进入" if bool(transformation.get_enabled()) else "解除",
                _transformation_type_text(int(transformation.get_transformation_type())),
                int(transformation.get_attack_percent_modifier()),
                int(transformation.get_defense_percent_modifier()),
                int(transformation.get_agility_percent_modifier()),
                _combat_duration_suffix(transformation.get_duration_after()),
            ]
        _:
            return "结果 %d%s." % [int(effect.get_detail_case()), delta_text]

func _escape_step_succeeded(step) -> bool:
    return step != null \
        and int(step.get_detail_case()) == GPB.CombatEffect.DetailCase.ESCAPE \
        and step.get_escape() != null \
        and bool(step.get_escape().get_success())

func _effect_delta_text(effect) -> String:
    var parts: Array[String] = []
    for unit_delta in effect.get_unit_delta_list():
        parts.append(_unit_state_delta_text(unit_delta))
    if parts.is_empty():
        return ""
    return ": %s" % " ".join(parts)

func _action_cause_text(cause: int) -> String:
    match cause:
        GPB.CombatActionCause.CombatActionCause_Active:
            return "动作"
        GPB.CombatActionCause.CombatActionCause_Counter:
            return "反击"
        GPB.CombatActionCause.CombatActionCause_Status:
            return "状态"
        GPB.CombatActionCause.CombatActionCause_Passive:
            return "被动"
        _:
            return ""

func _combat_duration_suffix(duration) -> String:
    if duration == null:
        return ""
    var remaining := int(duration.get_remaining())
    match int(duration.get_unit()):
        GPB.CombatDurationUnit.CombatDurationUnit_Action:
            return ", 剩余 %d 次行动" % remaining
        GPB.CombatDurationUnit.CombatDurationUnit_Round:
            return ", 剩余 %d 回合" % remaining
        GPB.CombatDurationUnit.CombatDurationUnit_Hit:
            return ", 剩余 %d 次受击" % remaining
        GPB.CombatDurationUnit.CombatDurationUnit_Permanent:
            return ", 永久"
        _:
            return ""

func _attribute_type_text(attribute_type: int) -> String:
    match attribute_type:
        GPB.CombatAttributeType.CombatAttributeType_Attack:
            return "攻击"
        GPB.CombatAttributeType.CombatAttributeType_Defense:
            return "防御"
        GPB.CombatAttributeType.CombatAttributeType_Agility:
            return "敏捷"
        _:
            return "未知属性"

func _reaction_type_text(reaction_type: int) -> String:
    match reaction_type:
        GPB.CombatReactionType.CombatReactionType_Vanish:
            return "伤害无效"
        GPB.CombatReactionType.CombatReactionType_Absorb:
            return "伤害吸收"
        GPB.CombatReactionType.CombatReactionType_Reflect:
            return "伤害反射"
        GPB.CombatReactionType.CombatReactionType_Trap:
            return "陷阱反伤"
        GPB.CombatReactionType.CombatReactionType_Guardian:
            return "忠犬守护"
        GPB.CombatReactionType.CombatReactionType_Acupuncture:
            return "针刺反伤"
        _:
            return "未知反应"

func _reaction_phase_text(phase: int) -> String:
    return "触发" if phase == GPB.CombatReactionPhase.CombatReactionPhase_Triggered else "获得"

func _element_text(element: int) -> String:
    match element:
        GPB.AssetElemental.AssetElemental_Earth:
            return "地"
        GPB.AssetElemental.AssetElemental_Water:
            return "水"
        GPB.AssetElemental.AssetElemental_Fire:
            return "火"
        GPB.AssetElemental.AssetElemental_Wind:
            return "风"
        _:
            return "无"

func _transformation_type_text(transformation_type: int) -> String:
    match transformation_type:
        GPB.CombatTransformationType.CombatTransformationType_Fox:
            return "狐狸"
        GPB.CombatTransformationType.CombatTransformationType_Wolf:
            return "狼"
        _:
            return "未知"

func _unit_leave_reason_text(reason: int) -> String:
    match reason:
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
        GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Abducted:
            return "旅程伙伴离场"
        _:
            return "未知"

func _battle_result_text(result: int) -> String:
    match result:
        GPB.CombatBattleResult.CombatBattleResult_InitiatorWin:
            return "发起方胜利"
        GPB.CombatBattleResult.CombatBattleResult_DefenderWin:
            return "防守方胜利"
        _:
            return "未知结果"

func _unit_state_delta_text(unit_delta) -> String:
    var unit_text := _unit_label_by_key(unit_delta.get_unit_key())
    var parts: Array[String] = []
    for asset_delta in unit_delta.get_asset_delta_list():
        parts.append(_asset_delta_text(asset_delta))
    for status_delta in unit_delta.get_status_delta_list():
        parts.append(_status_delta_text(status_delta))
    if bool(unit_delta.get_alive_changed()):
        parts.append("存活" if bool(unit_delta.get_alive()) else "倒下")
    if bool(unit_delta.get_escaped_changed()):
        parts.append("已离场" if bool(unit_delta.get_escaped()) else "重新入场")
    if parts.is_empty():
        return "%s 状态变化" % unit_text
    return "%s %s" % [unit_text, ", ".join(parts)]

func _asset_delta_text(asset_delta) -> String:
    var asset_type := int(asset_delta.get_asset_type())
    var asset_name: String
    match asset_type:
        GPB.CombatAssetType.CombatAssetType_HP:
            asset_name = "HP"
        GPB.CombatAssetType.CombatAssetType_MP:
            asset_name = "MP"
        _:
            asset_name = "属性%d" % asset_type
    var delta_value := int(asset_delta.get_delta())
    var delta_sign := "+" if delta_value > 0 else ""
    return "%s %s%d, 当前 %d" % [asset_name, delta_sign, delta_value, int(asset_delta.get_after())]

func _status_delta_text(status_delta) -> String:
    var status_id := int(status_delta.get_status_type())
    match int(status_delta.get_delta_type()):
        GPB.CombatStatusDeltaType.CombatStatusDeltaType_Add:
            return "新增状态 %d, 剩余 %d" % [status_id, int(status_delta.get_duration_after().get_remaining())]
        GPB.CombatStatusDeltaType.CombatStatusDeltaType_Remove:
            return "移除状态 %d" % status_id
        GPB.CombatStatusDeltaType.CombatStatusDeltaType_Update:
            return "更新状态 %d, 剩余 %d" % [status_id, int(status_delta.get_duration_after().get_remaining())]
        _:
            return "状态 %d 变化" % status_id

func _unit_key_list_text(key_list: Array, empty_text: String) -> String:
    if key_list.is_empty():
        return empty_text

    var labels: Array[String] = []
    for key in key_list:
        labels.append(_unit_label_by_key(key))
    return " + ".join(labels)

func _unit_label_by_key(key) -> String:
    if key == null:
        return "未知单位"
    var token := _unit_key_token(key)
    for unit in battle_start.get_unit_list():
        if _unit_key_token(unit.get_key()) != token:
            continue
        var protocol_display_name := str(unit.get_display_name()).strip_edges()
        if not protocol_display_name.is_empty():
            return protocol_display_name
        if int(unit.get_pet_id()) != 0:
            var pet_record = _local_pet_record(unit.get_key())
            if pet_record != null:
                var custom_nick := str(pet_record.get_nick())
                if not custom_nick.is_empty():
                    return custom_nick
            var pet_entry: ConfigPet.Entry = GCfgMgr.pet_config.get_by_id(int(unit.get_pet_id()))
            return pet_entry.name if pet_entry != null else "宠物%d" % int(unit.get_pet_id())
        if int(unit.get_character_id()) != 0:
            var character_entry: ConfigCharacter.Entry = GCfgMgr.character_config.get_by_id(int(unit.get_character_id()))
            return character_entry.name if character_entry != null else "角色%d" % int(unit.get_character_id())
    return token

# 玩家宠物昵称保存在账号档案而非战斗快照中. 敌方怪物优先使用
# CombatUnit.display_name; 本账号宠物继续从本地档案解析昵称, 最后回退宠物配置名称.
func _local_pet_record(key):
    if key == null or GRecord.account_record == null:
        return null
    if int(key.get_aid()) != int(GRecord.account_record.get_aid()):
        return null

    for character_record in GRecord.account_record.get_character_record_list():
        if character_record == null or character_record.get_base() == null or int(character_record.get_base().get_uuid()) != int(key.get_character_uuid()):
            continue
        for pet_record in character_record.get_pet_record_list():
            if pet_record != null and int(pet_record.get_uuid()) == int(key.get_pet_uuid()):
                return pet_record
        return null
    return null

func _skill_text(skill_id: int) -> String:
    var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
    return skill_entry.show() if skill_entry != null else str(skill_id)

func _unit_key_token(key) -> String:
    if key == null:
        return "0:0:0"
    return "%d:%d:%d" % [int(key.get_aid()), int(key.get_character_uuid()), int(key.get_pet_uuid())]

func _append_action_log(text: String) -> void:
    action_log_lines.append(text)
    while action_log_lines.size() > 10:
        action_log_lines.pop_front()

func _return_to_game_after_finish() -> void:
    await get_tree().create_timer(FINISH_SETTLE_SECONDS).timeout
    if not is_inside_tree() or battle_settlement == null:
        return
    if GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
        return
    GMainWindow.main_window.return_to_game_scene_for_slot(character_slot_index, character_uuid)

func _return_to_game_after_participant_leave() -> void:
    await get_tree().create_timer(FINISH_SETTLE_SECONDS).timeout
    if not is_inside_tree():
        return
    if GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
        return
    GMainWindow.main_window.return_to_game_scene_for_slot(character_slot_index, character_uuid)
