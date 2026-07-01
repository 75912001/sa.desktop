class_name CombatScene
extends Node2D

const FINISH_RETURN_SECONDS := 2.0
const MELEE_WALK_SPEED := 260.0
const MELEE_HIT_DELAY_SECONDS := 0.35
const MELEE_ACTION_MIN_SECONDS := 0.25
const COUNTDOWN_ATLAS_PATH := "res://assets/combat/time.png"
const COUNTDOWN_SHEET_PATH := "res://assets/combat/time.tpsheet"
const COUNTDOWN_DIGIT_SPACING := 2.0
const COUNTDOWN_CANVAS_LAYER := 20
const COUNTDOWN_FRAME_ID_BY_DIGIT := {
    "1": 8794,
    "2": 8795,
    "3": 8796,
    "4": 8797,
    "5": 8798,
    "6": 8799,
    "7": 8800,
    "8": 8801,
    "9": 8802,
    "0": 8803,
}

@onready var unit_root: Node2D = $UnitRoot

var battle_start = null
var battle_id := 0
var current_round := 0
var round_deadline_timestamp_ms := 0
var server_time_offset_ms := 0
var battle_finished := false

var player_character_unit = null
var player_pet_unit = null
var enemy_units: Array = []
var combat_units := []
var unit_view_by_token: Dictionary = {}
var unit_state_by_token: Dictionary = {}
var action_option_by_token: Dictionary = {}
var required_unit_tokens: Dictionary = {}
var ready_unit_tokens: Dictionary = {}
var character_submitted := false
var pet_submitted := false
var result_animation_playing := false
var pending_prepare = null
var pending_ready = null
var action_log_lines: Array[String] = []
var countdown_atlas: Texture2D
var countdown_frame_by_id: Dictionary[int, TexturePackerFrame] = {}
var countdown_canvas_layer: CanvasLayer
var countdown_digit_root: Node2D
var countdown_digit_sprites: Array[Sprite2D] = []
var rendered_countdown_seconds := -1

var round_label: Label
var countdown_label: Label
var unit_state_label: Label
var status_label: Label
var action_log_label: Label
var character_attack_button: Button
var character_defense_button: Button
var pet_skill_box: HBoxContainer

func start_combat(start_snapshot) -> void:
    assert(start_snapshot != null, "开战快照不能为空.")
    _clear_units()
    _ensure_ui()

    battle_start = start_snapshot
    battle_id = int(battle_start.get_battle_id())
    current_round = 0
    round_deadline_timestamp_ms = 0
    server_time_offset_ms = 0
    battle_finished = false
    player_character_unit = null
    player_pet_unit = null
    enemy_units.clear()
    unit_view_by_token.clear()
    unit_state_by_token.clear()
    action_option_by_token.clear()
    required_unit_tokens.clear()
    ready_unit_tokens.clear()
    character_submitted = false
    pet_submitted = false
    result_animation_playing = false
    pending_prepare = null
    pending_ready = null
    rendered_countdown_seconds = -1
    _clear_countdown_digits()

    var unit_list: Array = battle_start.get_unit_list()
    assert(not unit_list.is_empty(), "开战快照没有可见单位: battle_id=%s" % str(battle_id))
    for unit_snapshot in unit_list:
        assert(unit_snapshot != null, "开战快照包含空单位.")
        _collect_combat_unit(unit_snapshot)
        _spawn_combat_unit(unit_snapshot)

    assert(player_character_unit != null, "开战快照缺少玩家角色单位.")
    assert(player_pet_unit != null, "开战快照缺少玩家战斗宠单位.")
    assert(not enemy_units.is_empty(), "开战快照缺少敌方单位.")
    _rebuild_pet_skill_buttons()
    _append_action_log("战斗开始, 等待回合准备.")
    _set_status("等待服务端回合准备.")
    _set_action_controls_enabled(false)
    _update_unit_state_label()
    set_process(true)
    queue_redraw()

func apply_round_prepare(prepare) -> void:
    if prepare == null or int(prepare.get_battle_id()) != battle_id:
        return

    if result_animation_playing:
        pending_prepare = prepare
        return

    _apply_round_prepare_now(prepare, true)

func _apply_round_prepare_now(prepare, allow_auto_submit: bool) -> void:
    current_round = int(prepare.get_round())
    server_time_offset_ms = int(prepare.get_server_timestamp_ms()) - _local_timestamp_ms()
    round_deadline_timestamp_ms = int(prepare.get_round_deadline_timestamp_ms())
    battle_finished = false
    _load_unit_states(prepare.get_unit_state_list())
    _load_action_options(prepare.get_action_option_list())
    _load_ready_state(prepare.get_required_unit_key_list(), prepare.get_ready_unit_key_list())
    _sync_unit_view_alive_from_states()
    _update_round_ui()
    _update_unit_state_label()
    if allow_auto_submit:
        _try_submit_auto_battle_actions()
    set_process(true)

func apply_round_ready(ready) -> void:
    if ready == null or int(ready.get_battle_id()) != battle_id:
        return

    if result_animation_playing:
        pending_ready = ready
        return

    if int(ready.get_round()) != current_round:
        return

    _apply_round_ready_now(ready)

func _apply_round_ready_now(ready) -> void:
    _load_ready_state(ready.get_required_unit_key_list(), ready.get_ready_unit_key_list())
    _update_ready_status()
    _set_action_controls_enabled(true)

func on_combat_round_action_accepted(_battle_id: int, round_number: int, unit_key) -> void:
    if _battle_id != battle_id or round_number != current_round:
        return

    _append_action_log("已提交: %s." % _unit_label_by_key(unit_key))

func apply_round_result(result) -> void:
    if result == null or int(result.get_battle_id()) != battle_id:
        return

    if result_animation_playing:
        return

    _play_round_result_async(result)

func _play_round_result_async(result) -> void:
    result_animation_playing = true
    round_deadline_timestamp_ms = 0
    _set_action_controls_enabled(false)
    _hide_countdown_digits()
    _set_status("播放第 %d 回合动画." % int(result.get_round()))
    _append_round_result(result)

    var event_list: Array = result.get_event_list()
    if event_list.is_empty():
        _apply_result_state_deltas(result)
        _sync_unit_view_alive_from_states()
    else:
        await _play_result_events(result)

    _update_unit_state_label()
    result_animation_playing = false
    if bool(result.get_battle_finished()):
        battle_finished = true
        _set_status(_settlement_text(result.get_settlement()))
        _set_action_controls_enabled(false)
        _hide_countdown_digits()
        set_process(false)
        _return_to_game_after_finish()
        return

    _set_status("等待下一回合准备.")
    _set_action_controls_enabled(false)
    _flush_pending_round_messages()

func try_submit_auto_battle_actions_now() -> void:
    if battle_finished or current_round <= 0:
        return

    if result_animation_playing:
        return

    _try_submit_auto_battle_actions()

func _process(_delta: float) -> void:
    _update_countdown_label()

func clear_combat() -> void:
    _clear_units()
    _clear_countdown_digits()
    set_process(false)
    queue_redraw()

func _spawn_combat_unit(unit_snapshot) -> void:
    var position_index := int(unit_snapshot.get_position())
    assert(position_index >= 0 and position_index < GPB.CombatCampPosition.CombatCampPosition_Count, "战斗单位站位越界: %d" % position_index)
    var key = unit_snapshot.get_key()
    assert(key != null, "战斗单位缺少 key.")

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
    var unit: FramePlayer = PetFramePlayer.new() if Share.is_pet_id(unit_id) else CharacterFramePlayer.new()
    unit.name = "camp_%d_%d_%d" % [camp, unit_id, position_index]
    unit_root.add_child(unit)

    if unit is PetFramePlayer:
        (unit as PetFramePlayer).play_pet(unit_id, direction, GPB.PetAction.PetAction_Stand, target_anchor_position)
    else:
        (unit as CharacterFramePlayer).play_character(
            unit_id,
            GPB.CharacterWeaponType.CharacterWeaponType_Unarmed,
            direction,
            GPB.CharacterAction.CharacterAction_Stand,
            target_anchor_position
        )

    unit.z_index = GCombatFormation.z_index_for(camp, position_index)
    combat_units.append(unit)
    unit_view_by_token[_unit_key_token(key)] = {
        "player": unit,
        "unit_id": unit_id,
        "is_pet": Share.is_pet_id(unit_id),
        "camp": camp,
        "position_index": position_index,
        "home_anchor": target_anchor_position,
        "current_anchor": target_anchor_position,
        "default_direction": direction,
        "direction": direction,
        "alive": true,
        "faint_pose_locked": false,
    }

func _clear_units() -> void:
    for unit in combat_units:
        if is_instance_valid(unit):
            unit.queue_free()
    combat_units.clear()
    unit_view_by_token.clear()

func _clear_countdown_digits() -> void:
    for digit_sprite in countdown_digit_sprites:
        if is_instance_valid(digit_sprite):
            if digit_sprite.get_parent() == countdown_digit_root:
                countdown_digit_root.remove_child(digit_sprite)
            digit_sprite.queue_free()
    countdown_digit_sprites.clear()
    rendered_countdown_seconds = -1
    if countdown_digit_root != null and is_instance_valid(countdown_digit_root):
        countdown_digit_root.visible = false

func _collect_combat_unit(unit_snapshot) -> void:
    var key = unit_snapshot.get_key()
    if key == null:
        return

    var camp := int(unit_snapshot.get_camp())
    if camp == GPB.CombatCamp.CombatCamp_Defender:
        enemy_units.append(unit_snapshot)
        return

    if camp != GPB.CombatCamp.CombatCamp_Initiator or int(key.get_account_uid()) != int(GRecord.account_record.get_uid()):
        return

    if int(key.get_pet_uuid()) == 0:
        player_character_unit = unit_snapshot
    else:
        player_pet_unit = unit_snapshot

func _ensure_ui() -> void:
    if round_label != null and is_instance_valid(round_label):
        return

    var panel := PanelContainer.new()
    panel.position = Vector2(16, 16)
    panel.custom_minimum_size = Vector2(430, 260)
    add_child(panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 10)
    margin.add_theme_constant_override("margin_top", 8)
    margin.add_theme_constant_override("margin_right", 10)
    margin.add_theme_constant_override("margin_bottom", 8)
    panel.add_child(margin)

    var root := VBoxContainer.new()
    root.add_theme_constant_override("separation", 6)
    margin.add_child(root)

    round_label = Label.new()
    root.add_child(round_label)

    countdown_label = Label.new()
    root.add_child(countdown_label)

    countdown_canvas_layer = CanvasLayer.new()
    countdown_canvas_layer.name = "CountdownCanvasLayer"
    countdown_canvas_layer.layer = COUNTDOWN_CANVAS_LAYER
    add_child(countdown_canvas_layer)

    countdown_digit_root = Node2D.new()
    countdown_digit_root.name = "CountdownDigits"
    countdown_digit_root.position = Vector2(float(Constants.WINDOW_SIZE.x) * 0.5, float(Constants.WINDOW_SIZE.y) * 0.5)
    countdown_digit_root.visible = false
    countdown_canvas_layer.add_child(countdown_digit_root)

    unit_state_label = Label.new()
    unit_state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    root.add_child(unit_state_label)

    var character_row := HBoxContainer.new()
    character_row.add_theme_constant_override("separation", 6)
    root.add_child(character_row)

    character_attack_button = Button.new()
    character_attack_button.text = "攻击"
    character_attack_button.pressed.connect(_on_character_attack_pressed)
    character_row.add_child(character_attack_button)

    character_defense_button = Button.new()
    character_defense_button.text = "防御"
    character_defense_button.pressed.connect(_on_character_defense_pressed)
    character_row.add_child(character_defense_button)

    pet_skill_box = HBoxContainer.new()
    pet_skill_box.add_theme_constant_override("separation", 6)
    root.add_child(pet_skill_box)

    status_label = Label.new()
    root.add_child(status_label)

    action_log_label = Label.new()
    action_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    root.add_child(action_log_label)

func _rebuild_pet_skill_buttons() -> void:
    for child in pet_skill_box.get_children():
        pet_skill_box.remove_child(child)
        child.queue_free()

    var pet_entry: ConfigPet.Entry = GCfgMgr.pet_config.get_by_id(int(player_pet_unit.get_pet_id()))
    assert(pet_entry != null, "战斗宠配置不存在: %d" % int(player_pet_unit.get_pet_id()))
    for skill_id in pet_entry.skill_slots:
        if int(skill_id) == 0:
            continue

        var button := Button.new()
        var skill_entry: ConfigPetSkill.Entry = GCfgMgr.petskill.get_by_id(int(skill_id))
        button.text = skill_entry.show() if skill_entry != null else str(skill_id)
        button.set_meta("skill_id", int(skill_id))
        button.pressed.connect(_on_pet_skill_pressed.bind(int(skill_id)))
        pet_skill_box.add_child(button)

func _load_unit_states(unit_state_list: Array) -> void:
    unit_state_by_token.clear()
    for unit_state in unit_state_list:
        if unit_state == null or unit_state.get_unit_key() == null:
            continue
        unit_state_by_token[_unit_key_token(unit_state.get_unit_key())] = {
            "hp": int(unit_state.get_hp()),
            "max_hp": int(unit_state.get_max_hp()),
            "alive": bool(unit_state.get_alive()),
        }

func _load_action_options(option_list: Array) -> void:
    action_option_by_token.clear()
    for option in option_list:
        if option == null or option.get_unit_key() == null:
            continue
        action_option_by_token[_action_option_token(option.get_unit_key(), int(option.get_action_type()), int(option.get_action_id()))] = option

func _load_ready_state(required_key_list: Array, ready_key_list: Array) -> void:
    required_unit_tokens.clear()
    ready_unit_tokens.clear()
    for key in required_key_list:
        required_unit_tokens[_unit_key_token(key)] = true
    for key in ready_key_list:
        ready_unit_tokens[_unit_key_token(key)] = true

    character_submitted = ready_unit_tokens.has(_unit_key_token(player_character_unit.get_key()))
    pet_submitted = ready_unit_tokens.has(_unit_key_token(player_pet_unit.get_key()))

func _update_round_ui() -> void:
    round_label.text = "第 %d 回合" % current_round
    _update_countdown_label()
    _update_ready_status()
    _set_action_controls_enabled(true)

func _update_ready_status() -> void:
    if battle_finished:
        return
    _set_status("已提交 %d/%d." % [ready_unit_tokens.size(), required_unit_tokens.size()])

func _update_countdown_label() -> void:
    if countdown_label == null or not is_instance_valid(countdown_label):
        return
    if battle_finished or result_animation_playing or current_round <= 0 or round_deadline_timestamp_ms <= 0:
        countdown_label.text = ""
        _hide_countdown_digits()
        return

    var now_ms := _server_now_ms()
    var remaining_seconds := maxi(0, int(ceil(float(round_deadline_timestamp_ms - now_ms) / 1000.0)))
    countdown_label.text = ""
    _show_countdown_digits(remaining_seconds)

func _show_countdown_digits(remaining_seconds: int) -> void:
    if countdown_digit_root == null or not is_instance_valid(countdown_digit_root):
        return
    if rendered_countdown_seconds == remaining_seconds and countdown_digit_root.visible:
        return

    _ensure_countdown_digit_assets()
    _clear_countdown_digits()
    rendered_countdown_seconds = remaining_seconds
    countdown_digit_root.visible = true

    var digit_text := str(remaining_seconds)
    var frame_list: Array[TexturePackerFrame] = []
    var total_width := 0.0
    var max_height := 0.0
    for index in range(digit_text.length()):
        var digit := digit_text.substr(index, 1)
        assert(COUNTDOWN_FRAME_ID_BY_DIGIT.has(digit), "倒计时数字没有对应帧: %s" % digit)
        var frame_id := int(COUNTDOWN_FRAME_ID_BY_DIGIT[digit])
        var frame := countdown_frame_by_id.get(frame_id, null) as TexturePackerFrame
        assert(frame != null, "倒计时图集缺少帧: %d" % frame_id)
        frame_list.append(frame)
        total_width += frame.region.size.x
        max_height = maxf(max_height, frame.region.size.y)
        if index < digit_text.length() - 1:
            total_width += COUNTDOWN_DIGIT_SPACING

    var cursor_x := -total_width * 0.5
    var top_y := -max_height * 0.5
    for index in range(digit_text.length()):
        var digit := digit_text.substr(index, 1)
        var frame := frame_list[index]
        var digit_sprite := Sprite2D.new()
        digit_sprite.name = "countdown_%s_%d" % [digit, index]
        digit_sprite.texture = countdown_atlas
        digit_sprite.region_enabled = true
        digit_sprite.region_rect = frame.region
        digit_sprite.centered = false
        digit_sprite.position = Vector2(cursor_x, top_y + (max_height - frame.region.size.y) * 0.5)
        countdown_digit_root.add_child(digit_sprite)
        countdown_digit_sprites.append(digit_sprite)
        cursor_x += frame.region.size.x + COUNTDOWN_DIGIT_SPACING

func _hide_countdown_digits() -> void:
    rendered_countdown_seconds = -1
    if countdown_digit_root != null and is_instance_valid(countdown_digit_root):
        countdown_digit_root.visible = false

func _ensure_countdown_digit_assets() -> void:
    if countdown_atlas != null and not countdown_frame_by_id.is_empty():
        return

    countdown_atlas = load(COUNTDOWN_ATLAS_PATH) as Texture2D
    assert(countdown_atlas != null, "倒计时图集不存在或无法加载: %s" % COUNTDOWN_ATLAS_PATH)

    var sheet_file := FileAccess.open(COUNTDOWN_SHEET_PATH, FileAccess.READ)
    assert(sheet_file != null, "倒计时图集配置不存在或无法读取: %s" % COUNTDOWN_SHEET_PATH)
    if sheet_file == null:
        return

    var parsed_sheet = JSON.parse_string(sheet_file.get_as_text())
    sheet_file.close()
    assert(parsed_sheet is Dictionary, "倒计时图集配置不是有效 JSON: %s" % COUNTDOWN_SHEET_PATH)
    if not (parsed_sheet is Dictionary):
        return

    countdown_frame_by_id.clear()
    var sheet_data := parsed_sheet as Dictionary
    for texture_data in sheet_data.get("textures", []):
        if not (texture_data is Dictionary):
            continue
        for raw_frame in (texture_data as Dictionary).get("sprites", []):
            if not (raw_frame is Dictionary):
                continue
            var raw_frame_data := raw_frame as Dictionary
            if not raw_frame_data.has("frameid"):
                continue

            var frame_id := int(raw_frame_data["frameid"])
            var region_data = raw_frame_data.get("region", {})
            var margin_data = raw_frame_data.get("margin", {})
            assert(region_data is Dictionary, "倒计时图集帧 region 非法: frame=%d" % frame_id)
            assert(margin_data is Dictionary, "倒计时图集帧 margin 非法: frame=%d" % frame_id)
            if not (region_data is Dictionary) or not (margin_data is Dictionary):
                continue

            var offset := Vector2i.ZERO
            if raw_frame_data.has("offset"):
                var offset_data = raw_frame_data.get("offset")
                assert(offset_data is Array and offset_data.size() == 2, "倒计时图集 offset 格式非法: frame=%d" % frame_id)
                if offset_data is Array and offset_data.size() == 2:
                    offset = Vector2i(int(offset_data[0]), int(offset_data[1]))

            var margin_rect := _texturepacker_rect_from_data(margin_data as Dictionary)
            var frame := TexturePackerFrame.new()
            frame.region = _texturepacker_rect_from_data(region_data as Dictionary)
            var frame_top_left_from_anchor := Vector2(offset.x, offset.y) + margin_rect.position
            frame.anchor_position = -frame_top_left_from_anchor
            countdown_frame_by_id[frame_id] = frame

    for digit in COUNTDOWN_FRAME_ID_BY_DIGIT.keys():
        var frame_id := int(COUNTDOWN_FRAME_ID_BY_DIGIT[digit])
        assert(countdown_frame_by_id.has(frame_id), "倒计时图集缺少数字 %s 对应帧: %d" % [digit, frame_id])

func _texturepacker_rect_from_data(data: Dictionary) -> Rect2:
    return Rect2(
        float(data.get("x", 0)),
        float(data.get("y", 0)),
        float(data.get("w", 0)),
        float(data.get("h", 0))
    )

func _update_unit_state_label() -> void:
    if unit_state_label == null or not is_instance_valid(unit_state_label):
        return
    if battle_start == null:
        unit_state_label.text = ""
        return

    var parts: Array[String] = []
    for unit in battle_start.get_unit_list():
        var token := _unit_key_token(unit.get_key())
        var state: Dictionary = unit_state_by_token.get(token, {})
        if state.is_empty():
            continue
        var alive_text := "" if bool(state.get("alive", true)) else " 倒下"
        parts.append("%s %d/%d%s" % [
            _unit_label_by_key(unit.get_key()),
            int(state.get("hp", 0)),
            int(state.get("max_hp", 0)),
            alive_text,
        ])
    unit_state_label.text = " | ".join(parts)

func _set_status(text: String) -> void:
    if status_label != null and is_instance_valid(status_label):
        status_label.text = text

func _set_action_controls_enabled(enabled: bool) -> void:
    if character_attack_button == null:
        return

    var controls_enabled := enabled and not result_animation_playing
    character_attack_button.disabled = not controls_enabled or character_submitted or not _has_action_option(
        player_character_unit.get_key(),
        GPB.CombatActionType.CombatActionType_Attack,
        GPB.CharacterAction.CharacterAction_Attack
    )
    character_defense_button.disabled = not controls_enabled or character_submitted or not _has_action_option(
        player_character_unit.get_key(),
        GPB.CombatActionType.CombatActionType_Defense,
        GPB.CharacterAction.CharacterAction_Defense
    )
    for child in pet_skill_box.get_children():
        if child is BaseButton:
            var skill_id := int(child.get_meta("skill_id", 0))
            (child as BaseButton).disabled = not controls_enabled or pet_submitted or not _has_action_option(
                player_pet_unit.get_key(),
                GPB.CombatActionType.CombatActionType_Skill,
                skill_id
            )

func _on_character_attack_pressed() -> void:
    _submit_character_action(GPB.CombatActionType.CombatActionType_Attack, GPB.CharacterAction.CharacterAction_Attack)

func _on_character_defense_pressed() -> void:
    _submit_character_action(GPB.CombatActionType.CombatActionType_Defense, GPB.CharacterAction.CharacterAction_Defense)

func _on_pet_skill_pressed(skill_id: int) -> void:
    _submit_pet_skill_action(skill_id)

func _try_submit_auto_battle_actions() -> void:
    var character_settings := _auto_battle_character_settings()
    if character_settings.is_empty():
        return

    if not character_submitted:
        _try_submit_auto_character_action(character_settings)

    if not pet_submitted:
        _try_submit_auto_pet_action(character_settings)

func _auto_battle_character_settings() -> Dictionary:
    var setting := GTrayConfig.get_setting_state()
    var combat_data = setting.get("combat", {})
    if not (combat_data is Dictionary):
        return {}

    var combat := combat_data as Dictionary
    if not bool(combat.get("auto_combat", false)):
        return {}

    var character_data = combat.get("character", {})
    if not (character_data is Dictionary):
        return {}
    return character_data as Dictionary

func _try_submit_auto_character_action(character_settings: Dictionary) -> void:
    var action_text := _auto_character_action_text(character_settings)
    var option = _auto_character_action_option(action_text)
    if option == null:
        _append_action_log("自动战斗: 角色动作 `%s` 当前不可提交." % action_text)
        return

    if _submit_character_option(option):
        _append_action_log("自动战斗: 已按人物设置提交角色 `%s`." % action_text)

func _try_submit_auto_pet_action(character_settings: Dictionary) -> void:
    var skill_text := _auto_pet_skill_text(character_settings)
    var skill_id := _pet_skill_id_from_setting_text(skill_text)
    if not Share.is_pet_skill_id(skill_id):
        skill_id = _first_battle_pet_skill_id()
    if not Share.is_pet_skill_id(skill_id):
        _append_action_log("自动战斗: 没有可用宠物技能, 未提交.")
        return

    if not _submit_pet_skill_action(skill_id):
        _append_action_log("自动战斗: 宠物技能 `%s` 当前不可提交." % _skill_text(skill_id))
        return

    _append_action_log("自动战斗: 已按人物设置提交宠物 `%s`." % _skill_text(skill_id))

func _auto_character_action_text(character_settings: Dictionary) -> String:
    if current_round == 1 and bool(character_settings.get("first_action_enabled", false)):
        return str(character_settings.get("first_action_type", "攻击"))
    return str(character_settings.get("normal_action_type", "攻击"))

func _auto_pet_skill_text(character_settings: Dictionary) -> String:
    if current_round == 1 and bool(character_settings.get("pet_first_action_enabled", false)):
        return str(character_settings.get("pet_first_skill", "1. 无"))
    return str(character_settings.get("pet_normal_skill", "1. 无"))

func _auto_character_action_option(action_text: String):
    match action_text:
        "攻击":
            return _action_option(
                player_character_unit.get_key(),
                GPB.CombatActionType.CombatActionType_Attack,
                GPB.CharacterAction.CharacterAction_Attack
            )
        "防御":
            return _action_option(
                player_character_unit.get_key(),
                GPB.CombatActionType.CombatActionType_Defense,
                GPB.CharacterAction.CharacterAction_Defense
            )
        "逃跑":
            return _first_action_option_by_type(player_character_unit.get_key(), GPB.CombatActionType.CombatActionType_Escape)
        "使用魔法":
            return null
        "使用精灵":
            return null
        _:
            return null

func _pet_skill_id_from_setting_text(skill_text: String) -> int:
    var dot_index := skill_text.find(".")
    if dot_index < 0:
        return 0
    return int(skill_text.substr(0, dot_index).strip_edges())

func _first_battle_pet_skill_id() -> int:
    if player_pet_unit == null:
        return 0

    var pet_entry: ConfigPet.Entry = GCfgMgr.pet_config.get_by_id(int(player_pet_unit.get_pet_id()))
    if pet_entry == null:
        return 0

    for skill_id in pet_entry.skill_slots:
        var parsed_skill_id := int(skill_id)
        if parsed_skill_id != 0:
            return parsed_skill_id
    return 0

func _submit_pet_skill_action(skill_id: int) -> bool:
    if pet_submitted:
        return false

    var option = _action_option(player_pet_unit.get_key(), GPB.CombatActionType.CombatActionType_Skill, skill_id)
    if option == null:
        return false

    pet_submitted = true
    _set_action_controls_enabled(true)
    GTray.send_combat_round_action(
        battle_id,
        current_round,
        player_pet_unit.get_key(),
        GPB.CombatActionType.CombatActionType_Skill,
        skill_id,
        _target_for_option(option, player_pet_unit.get_key())
    )
    _set_status("战宠动作已提交, 等待服务端确认.")
    return true

func _submit_character_action(action_type: int, action_id: int) -> bool:
    if character_submitted:
        return false

    var option = _action_option(player_character_unit.get_key(), action_type, action_id)
    if option == null:
        return false

    return _submit_character_option(option)

func _submit_character_option(option) -> bool:
    if character_submitted or option == null:
        return false

    character_submitted = true
    _set_action_controls_enabled(true)
    GTray.send_combat_round_action(
        battle_id,
        current_round,
        player_character_unit.get_key(),
        int(option.get_action_type()),
        int(option.get_action_id()),
        _target_for_option(option, player_character_unit.get_key())
    )
    _set_status("角色动作已提交, 等待服务端确认.")
    return true

func _action_option(unit_key, action_type: int, action_id: int):
    return action_option_by_token.get(_action_option_token(unit_key, action_type, action_id))

func _first_action_option_by_type(unit_key, action_type: int):
    var token := _unit_key_token(unit_key)
    for option in action_option_by_token.values():
        if option == null or option.get_unit_key() == null:
            continue
        if _unit_key_token(option.get_unit_key()) == token and int(option.get_action_type()) == action_type:
            return option
    return null

func _has_action_option(unit_key, action_type: int, action_id: int) -> bool:
    return action_option_by_token.has(_action_option_token(unit_key, action_type, action_id))

func _action_option_token(unit_key, action_type: int, action_id: int) -> String:
    return "%s:%d:%d" % [_unit_key_token(unit_key), action_type, action_id]

func _target_for_option(option, fallback_key):
    var targets: Array = option.get_target_key_list()
    if not targets.is_empty():
        return targets[0]
    return fallback_key

func _play_result_events(result) -> void:
    var guard_tokens := _guard_tokens_for_result(result)
    var event_list: Array = result.get_event_list()
    event_list.sort_custom(Callable(self, "_sort_combat_events_by_id"))
    for event in event_list:
        if event == null:
            continue
        await _play_event_animation(event, guard_tokens)
    _restore_living_units_to_stand()

func _sort_combat_events_by_id(left, right) -> bool:
    return int(left.get_event_id()) < int(right.get_event_id())

func _play_event_animation(event, guard_tokens: Dictionary) -> void:
    var applied_delta_keys: Dictionary = {}
    var action_type := int(event.get_action_type())
    if action_type == GPB.CombatActionType.CombatActionType_Defense:
        await _play_defense_event(event, applied_delta_keys)
        return

    if _is_wait_event(event) or (action_type != GPB.CombatActionType.CombatActionType_Attack and action_type != GPB.CombatActionType.CombatActionType_Skill):
        _apply_event_remaining_state_deltas(event, applied_delta_keys)
        _update_unit_state_label()
        return

    var source_key_list := _event_source_key_list(event)
    var target_key_list := _event_target_key_list(event)
    if source_key_list.is_empty() or target_key_list.is_empty():
        _apply_event_remaining_state_deltas(event, applied_delta_keys)
        _update_unit_state_label()
        return

    for source_key in source_key_list:
        var source_view := _unit_view_by_key(source_key)
        if source_view.is_empty() or not _view_alive(source_view):
            continue
        for target_key in target_key_list:
            var target_view := _unit_view_by_key(target_key)
            if target_view.is_empty() or not _view_alive(target_view):
                _apply_event_state_deltas_for_tokens(event, [_unit_key_token(source_key), _unit_key_token(target_key)], applied_delta_keys)
                continue
            await _play_melee_pair(event, source_key, target_key, source_view, target_view, guard_tokens, applied_delta_keys)

    _apply_event_remaining_state_deltas(event, applied_delta_keys)
    _update_unit_state_label()

func _play_defense_event(event, applied_delta_keys: Dictionary) -> void:
    var max_seconds := 0.0
    for source_key in _event_source_key_list(event):
        var source_view := _unit_view_by_key(source_key)
        if source_view.is_empty() or not _view_alive(source_view):
            continue
        _play_unit_defense(source_view, int(source_view.get("direction", source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down))))
        max_seconds = maxf(max_seconds, _unit_animation_duration(source_view))

    _apply_event_remaining_state_deltas(event, applied_delta_keys)
    _update_unit_state_label()
    await _wait_seconds(max_seconds)
    _restore_living_units_to_stand()

func _play_melee_pair(event, source_key, target_key, source_view: Dictionary, target_view: Dictionary, guard_tokens: Dictionary, applied_delta_keys: Dictionary) -> void:
    var source_token := _unit_key_token(source_key)
    var target_token := _unit_key_token(target_key)
    if source_token == target_token:
        _apply_event_state_deltas_for_tokens(event, [source_token], applied_delta_keys)
        return

    var source_anchor := _view_anchor(source_view)
    var target_anchor := _view_anchor(target_view)
    var approach_anchor := _nearest_attack_anchor(source_anchor, target_view)
    var approach_direction := _direction_between(source_anchor, target_anchor, int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    await _move_unit_view_to(source_view, approach_anchor, approach_direction)
    if not _view_alive(source_view):
        return

    _face_living_units_towards(_view_anchor(source_view), source_token)

    var source_direction := _direction_between(_view_anchor(source_view), _view_anchor(target_view), int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    var target_direction := _direction_between(_view_anchor(target_view), _view_anchor(source_view), int(target_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
    _play_unit_attack(source_view, source_direction)
    if guard_tokens.has(target_token):
        _play_unit_defense(target_view, target_direction)
    else:
        _play_unit_hurt(target_view, target_direction)

    var action_seconds := maxf(_unit_animation_duration(source_view), _unit_animation_duration(target_view))
    var hit_delay_seconds := minf(MELEE_HIT_DELAY_SECONDS, action_seconds)
    await _wait_seconds(hit_delay_seconds)
    _apply_event_state_deltas_for_tokens(event, [source_token, target_token], applied_delta_keys)
    _update_unit_state_label()
    await _wait_seconds(maxf(0.0, action_seconds - hit_delay_seconds))

    await _play_faint_if_dead(source_view)
    await _play_faint_if_dead(target_view)
    _restore_living_units_to_stand_except(source_token)
    if _view_alive(source_view):
        var home_anchor := _home_anchor(source_view)
        var return_direction := _direction_between(_view_anchor(source_view), home_anchor, int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
        await _move_unit_view_to(source_view, home_anchor, return_direction)
        _play_unit_stand(source_view, int(source_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))

func _move_unit_view_to(unit_view: Dictionary, target_anchor: Vector2, direction: int) -> void:
    var player := _frame_player_from_view(unit_view)
    if player == null or not _view_alive(unit_view):
        return

    var start_anchor := _view_anchor(unit_view)
    var distance := start_anchor.distance_to(target_anchor)
    if distance <= 1.0:
        _set_view_anchor(unit_view, target_anchor)
        return

    _play_unit_walk(unit_view, direction)
    var duration_seconds := maxf(0.05, distance / MELEE_WALK_SPEED)
    var tween := create_tween()
    tween.tween_property(player, "position", target_anchor, duration_seconds)
    await tween.finished
    if not is_instance_valid(player):
        return
    _set_view_anchor(unit_view, target_anchor)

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

func _play_unit_defense(unit_view: Dictionary, direction: int) -> void:
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Defense,
        GPB.CharacterAction.CharacterAction_Defense,
        false
    )

func _play_unit_hurt(unit_view: Dictionary, direction: int) -> void:
    _play_unit_animation(
        unit_view,
        direction,
        GPB.PetAction.PetAction_Hurt,
        GPB.CharacterAction.CharacterAction_Hurt,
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
    var player := _frame_player_from_view(unit_view)
    if player == null:
        return

    var anchor := _view_anchor(unit_view)
    if bool(unit_view.get("is_pet", false)):
        (player as PetFramePlayer).play_pet(int(unit_view.get("unit_id", 0)), direction, pet_action, anchor)
    else:
        (player as CharacterFramePlayer).play_character(
            int(unit_view.get("unit_id", 0)),
            GPB.CharacterWeaponType.CharacterWeaponType_Unarmed,
            direction,
            character_action,
            anchor
        )
    if not should_loop:
        player.disable_loop()
    unit_view["direction"] = direction
    player.z_index = int(anchor.y)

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
    _restore_living_units_to_stand_except("")

func _restore_living_units_to_stand_except(excluded_token: String) -> void:
    var excluded := str(excluded_token)
    for token in unit_view_by_token.keys():
        if not excluded.is_empty() and str(token) == excluded:
            continue
        var unit_view = unit_view_by_token[token]
        if not (unit_view is Dictionary):
            continue
        var view := unit_view as Dictionary
        if _view_alive(view):
            _play_unit_stand(view, int(view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))

func _face_living_units_towards(target_anchor: Vector2, excluded_token: String) -> void:
    for token in unit_view_by_token.keys():
        if str(token) == excluded_token:
            continue
        var unit_view = unit_view_by_token[token]
        if not (unit_view is Dictionary):
            continue
        var view := unit_view as Dictionary
        if not _view_alive(view):
            continue
        var direction := _direction_between(_view_anchor(view), target_anchor, int(view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
        _play_unit_stand(view, direction)

func _flush_pending_round_messages() -> void:
    if pending_prepare != null:
        var prepare = pending_prepare
        pending_prepare = null
        _apply_round_prepare_now(prepare, true)

    if pending_ready != null:
        var ready = pending_ready
        pending_ready = null
        if int(ready.get_battle_id()) == battle_id and int(ready.get_round()) == current_round:
            _apply_round_ready_now(ready)

func _guard_tokens_for_result(result) -> Dictionary:
    var guard_tokens: Dictionary = {}
    for intent in result.get_intent_list():
        if intent != null and int(intent.get_action_type()) == GPB.CombatActionType.CombatActionType_Defense:
            guard_tokens[_unit_key_token(intent.get_unit_key())] = true
    for event in result.get_event_list():
        if event == null:
            continue
        if int(event.get_action_type()) == GPB.CombatActionType.CombatActionType_Defense:
            for key in _event_source_key_list(event):
                guard_tokens[_unit_key_token(key)] = true
        for effect in event.get_effect_list():
            if effect == null or int(effect.get_effect_kind()) != GPB.CombatEffectKind.CombatEffectKind_Guard:
                continue
            for key in effect.get_source_unit_key_list():
                guard_tokens[_unit_key_token(key)] = true
            for key in effect.get_target_unit_key_list():
                guard_tokens[_unit_key_token(key)] = true
            for unit_delta in effect.get_unit_delta_list():
                if unit_delta == null:
                    continue
                guard_tokens[_unit_key_token(unit_delta.get_unit_key())] = true
    return guard_tokens

func _event_source_key_list(event) -> Array:
    var key_list: Array = event.get_source_unit_key_list()
    if key_list.is_empty():
        for effect in event.get_effect_list():
            if effect == null:
                continue
            for key in effect.get_source_unit_key_list():
                key_list.append(key)
    return _dedupe_unit_key_list(key_list)

func _event_target_key_list(event) -> Array:
    var key_list: Array = event.get_target_unit_key_list()
    if key_list.is_empty():
        for effect in event.get_effect_list():
            if effect == null:
                continue
            for key in effect.get_target_unit_key_list():
                key_list.append(key)
            for unit_delta in effect.get_unit_delta_list():
                if unit_delta == null:
                    continue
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

func _is_wait_event(event) -> bool:
    var action_type := int(event.get_action_type())
    return action_type == GPB.CombatActionType.CombatActionType_Wait or (action_type == GPB.CombatActionType.CombatActionType_Skill and int(event.get_action_id()) == 9000001)

func _apply_event_state_deltas_for_tokens(event, token_list: Array, applied_delta_keys: Dictionary) -> void:
    var token_lookup: Dictionary = {}
    for token in token_list:
        token_lookup[str(token)] = true

    var effect_index := 0
    for effect in event.get_effect_list():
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
            _apply_unit_state_delta(unit_delta)

func _apply_event_remaining_state_deltas(event, applied_delta_keys: Dictionary) -> void:
    var effect_index := 0
    for effect in event.get_effect_list():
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
            _apply_unit_state_delta(unit_delta)

func _event_delta_key(event, effect, effect_index: int, token: String) -> String:
    return "%d:%d:%d:%s" % [int(event.get_event_id()), int(effect.get_effect_id()), effect_index, token]

func _apply_unit_state_delta(unit_delta) -> void:
    if unit_delta == null or unit_delta.get_unit_key() == null:
        return

    var token := _unit_key_token(unit_delta.get_unit_key())
    var state: Dictionary = unit_state_by_token.get(token, {})
    for asset_delta in unit_delta.get_asset_delta_list():
        if int(asset_delta.get_asset_type()) == GPB.CombatAssetType.CombatAssetType_HP:
            state["hp"] = int(asset_delta.get_after())
    if bool(unit_delta.get_alive_changed()):
        state["alive"] = bool(unit_delta.get_alive())
    unit_state_by_token[token] = state

    if unit_view_by_token.has(token):
        var unit_view: Dictionary = unit_view_by_token[token]
        if state.has("alive"):
            unit_view["alive"] = bool(state["alive"])
            if bool(state["alive"]):
                unit_view["faint_pose_locked"] = false

func _sync_unit_view_alive_from_states() -> void:
    for token in unit_state_by_token.keys():
        if not unit_view_by_token.has(token):
            continue
        var unit_view: Dictionary = unit_view_by_token[token]
        var state: Dictionary = unit_state_by_token[token]
        unit_view["alive"] = bool(state.get("alive", true))
        if bool(unit_view["alive"]):
            unit_view["faint_pose_locked"] = false
            _play_unit_stand(unit_view, int(unit_view.get("default_direction", GPB.AssetDirection.AssetDirection_Down)))
        else:
            _hold_unit_faint_pose(unit_view)

func _unit_view_by_key(key) -> Dictionary:
    if key == null:
        return {}
    return unit_view_by_token.get(_unit_key_token(key), {})

func _frame_player_from_view(unit_view: Dictionary) -> FramePlayer:
    var player = unit_view.get("player", null)
    if player is FramePlayer and is_instance_valid(player):
        return player
    return null

func _view_alive(unit_view: Dictionary) -> bool:
    return bool(unit_view.get("alive", true))

func _view_anchor(unit_view: Dictionary) -> Vector2:
    var anchor = unit_view.get("current_anchor", Vector2.ZERO)
    if anchor is Vector2:
        return anchor
    return Vector2.ZERO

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
    player.position = anchor
    player.z_index = int(anchor.y)

func _nearest_attack_anchor(source_anchor: Vector2, target_view: Dictionary) -> Vector2:
    var camp := int(target_view.get("camp", GPB.CombatCamp.CombatCamp_Defender))
    var position_index := int(target_view.get("position_index", 0))
    var attack_points: Array[Vector2] = GCombatFormation.attack_points_for(camp, position_index)
    assert(not attack_points.is_empty(), "战斗站位攻击点不能为空: camp=%d position=%d" % [camp, position_index])

    var nearest_anchor := attack_points[0]
    var nearest_distance := source_anchor.distance_squared_to(nearest_anchor)
    for index in range(1, attack_points.size()):
        var candidate := attack_points[index]
        var candidate_distance := source_anchor.distance_squared_to(candidate)
        if candidate_distance < nearest_distance:
            nearest_anchor = candidate
            nearest_distance = candidate_distance
    return nearest_anchor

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
    if not event_list.is_empty():
        for event in event_list:
            _append_action_log(_event_text(event))
        return

    for intent in result.get_intent_list():
        _append_action_log(_action_text(intent))

func _apply_result_state_deltas(result) -> void:
    for event in result.get_event_list():
        if event == null:
            continue
        for effect in event.get_effect_list():
            if effect == null:
                continue
            for unit_delta in effect.get_unit_delta_list():
                _apply_unit_state_delta(unit_delta)

func _event_text(event) -> String:
    if event == null:
        return "事件 ?: 空事件."

    var kind_text := _event_kind_text(int(event.get_event_kind()))
    var prefix := "事件 %d" % int(event.get_event_id())
    if not kind_text.is_empty():
        prefix = "%s[%s]" % [prefix, kind_text]
    var parent_event_id := int(event.get_parent_event_id())
    if parent_event_id != 0:
        prefix = "%s <- %d" % [prefix, parent_event_id]

    var text := "%s: %s" % [prefix, _event_action_text(event)]
    var effect_list: Array = event.get_effect_list()
    if effect_list.is_empty():
        return text

    var parts: Array[String] = []
    for effect in effect_list:
        parts.append(_effect_text(effect))
    return "%s; %s" % [text, " ".join(parts)]

func _event_action_text(event) -> String:
    var source_text := _unit_key_list_text(event.get_source_unit_key_list(), "未知来源")
    var target_text := _unit_key_list_text(event.get_target_unit_key_list(), "无目标")
    match int(event.get_action_type()):
        GPB.CombatActionType.CombatActionType_Attack:
            return "%s 攻击 %s." % [source_text, target_text]
        GPB.CombatActionType.CombatActionType_Defense:
            return "%s 防御." % source_text
        GPB.CombatActionType.CombatActionType_Skill:
            return "%s 使用技能 %s -> %s." % [source_text, _skill_text(int(event.get_action_id())), target_text]
        _:
            return "%s 执行动作 %d -> %s." % [source_text, int(event.get_action_id()), target_text]

func _effect_text(effect) -> String:
    var source_text := _unit_key_list_text(effect.get_source_unit_key_list(), "未知来源")
    var target_text := _unit_key_list_text(effect.get_target_unit_key_list(), "无目标")
    var delta_text := _effect_delta_text(effect)
    match int(effect.get_effect_kind()):
        GPB.CombatEffectKind.CombatEffectKind_Damage:
            return "%s 对 %s 造成伤害%s." % [source_text, target_text, delta_text]
        GPB.CombatEffectKind.CombatEffectKind_Guard:
            return "%s 进入防御%s." % [target_text, delta_text]
        GPB.CombatEffectKind.CombatEffectKind_UnitAlive:
            return "%s 状态变化%s." % [target_text, delta_text]
        GPB.CombatEffectKind.CombatEffectKind_Miss:
            return "%s 未命中 %s." % [source_text, target_text]
        GPB.CombatEffectKind.CombatEffectKind_Status:
            return "%s 状态效果%s." % [target_text, delta_text]
        GPB.CombatEffectKind.CombatEffectKind_Text:
            return effect.get_text()
        _:
            return "效果 %d%s." % [int(effect.get_effect_id()), delta_text]

func _effect_delta_text(effect) -> String:
    var parts: Array[String] = []
    for unit_delta in effect.get_unit_delta_list():
        parts.append(_unit_state_delta_text(unit_delta))
    if parts.is_empty():
        return ""
    return ": %s" % " ".join(parts)

func _event_kind_text(event_kind: int) -> String:
    match event_kind:
        GPB.CombatEventKind.CombatEventKind_Action:
            return "动作"
        GPB.CombatEventKind.CombatEventKind_Counter:
            return "反击"
        GPB.CombatEventKind.CombatEventKind_Combo:
            return "合击"
        GPB.CombatEventKind.CombatEventKind_Status:
            return "状态"
        _:
            return ""

func _action_text(action) -> String:
    if action == null:
        return "空动作."

    var unit_text := _unit_label_by_key(action.get_unit_key())
    var target_text := _unit_label_by_key(action.get_target_key())
    match int(action.get_action_type()):
        GPB.CombatActionType.CombatActionType_Attack:
            return "%s 攻击 %s." % [unit_text, target_text]
        GPB.CombatActionType.CombatActionType_Defense:
            return "%s 防御." % unit_text
        GPB.CombatActionType.CombatActionType_Skill:
            return "%s 使用技能 %s -> %s." % [unit_text, _skill_text(int(action.get_action_id())), target_text]
        _:
            return "%s 执行动作 %d -> %s." % [unit_text, int(action.get_action_id()), target_text]

func _unit_state_delta_text(unit_delta) -> String:
    var unit_text := _unit_label_by_key(unit_delta.get_unit_key())
    var parts: Array[String] = []
    for asset_delta in unit_delta.get_asset_delta_list():
        parts.append(_asset_delta_text(asset_delta))
    for status_delta in unit_delta.get_status_delta_list():
        parts.append(_status_delta_text(status_delta))
    if bool(unit_delta.get_alive_changed()):
        parts.append("存活" if bool(unit_delta.get_alive()) else "倒下")
    if parts.is_empty():
        return "%s 状态变化" % unit_text
    return "%s %s" % [unit_text, ", ".join(parts)]

func _asset_delta_text(asset_delta) -> String:
    var asset_type := int(asset_delta.get_asset_type())
    var asset_name := "HP" if asset_type == GPB.CombatAssetType.CombatAssetType_HP else "属性%d" % asset_type
    var delta_value := int(asset_delta.get_delta())
    var delta_sign := "+" if delta_value > 0 else ""
    return "%s %s%d, 当前 %d" % [asset_name, delta_sign, delta_value, int(asset_delta.get_after())]

func _status_delta_text(status_delta) -> String:
    var status_id := int(status_delta.get_status_id())
    match int(status_delta.get_delta_type()):
        GPB.CombatStatusDeltaType.CombatStatusDeltaType_Add:
            return "新增状态 %d, 层数 %d" % [status_id, int(status_delta.get_stack_after())]
        GPB.CombatStatusDeltaType.CombatStatusDeltaType_Remove:
            return "移除状态 %d" % status_id
        GPB.CombatStatusDeltaType.CombatStatusDeltaType_Update:
            return "更新状态 %d, 层数 %d" % [status_id, int(status_delta.get_stack_after())]
        _:
            return "状态 %d 变化" % status_id

func _settlement_text(settlement) -> String:
    if settlement == null:
        return "战斗结束."
    match int(settlement.get_end_reason()):
        GPB.CombatBattleEndReason.CombatBattleEndReason_InitiatorWin:
            return "战斗胜利, 2 秒后返回."
        GPB.CombatBattleEndReason.CombatBattleEndReason_DefenderWin:
            return "战斗失败, 2 秒后返回."
        GPB.CombatBattleEndReason.CombatBattleEndReason_Draw:
            return "战斗平局, 2 秒后返回."
        _:
            return "战斗结束, 2 秒后返回."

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
        if int(unit.get_pet_id()) != 0:
            var pet_entry: ConfigPet.Entry = GCfgMgr.pet_config.get_by_id(int(unit.get_pet_id()))
            return pet_entry.name if pet_entry != null else "宠物%d" % int(unit.get_pet_id())
        if int(unit.get_character_id()) != 0:
            var character_entry: ConfigCharacter.Entry = GCfgMgr.character_config.get_by_id(int(unit.get_character_id()))
            return character_entry.name if character_entry != null else "角色%d" % int(unit.get_character_id())
    return token

func _skill_text(skill_id: int) -> String:
    var skill_entry: ConfigPetSkill.Entry = GCfgMgr.petskill.get_by_id(skill_id)
    return skill_entry.show() if skill_entry != null else str(skill_id)

func _unit_key_token(key) -> String:
    if key == null:
        return "0:0:0"
    return "%d:%d:%d" % [int(key.get_account_uid()), int(key.get_character_uuid()), int(key.get_pet_uuid())]

func _append_action_log(text: String) -> void:
    action_log_lines.append(text)
    while action_log_lines.size() > 10:
        action_log_lines.pop_front()
    if action_log_label != null and is_instance_valid(action_log_label):
        action_log_label.text = "\n".join(action_log_lines)

func _server_now_ms() -> int:
    return _local_timestamp_ms() + server_time_offset_ms

func _local_timestamp_ms() -> int:
    return int(Time.get_unix_time_from_system() * 1000.0)

func _return_to_game_after_finish() -> void:
    await get_tree().create_timer(FINISH_RETURN_SECONDS).timeout
    if not is_inside_tree() or not battle_finished:
        return
    if GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
        return
    GMainWindow.main_window.switch_scene(Constants.GAME_SCENE)
