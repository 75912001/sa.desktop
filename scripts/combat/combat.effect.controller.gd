class_name CombatEffectController
extends Node2D

# 战斗特效控制器管理纯表现节点的创建、跟随和销毁.
# 它不保存 HP、状态回合或技能判定, 服务端 delta 仍是业务状态的唯一来源.

# 测试、调试层可订阅实际创建的特效实例, 业务编排不依赖该信号反推状态.
signal effect_spawned(effect_id: int, player: CombatEffectPlayer)
# 特效只发布原版帧音效请求, 音量开关、声像和同ID冷却仍由战斗场景统一处理.
signal sound_requested(sound_id: int, target_x: float)

const EFFECT_CRITICAL := 8723
const EFFECT_DEFENSE_HIT := 8726
const EFFECT_NORMAL_HIT := 8729
const EFFECT_STATUS_HIT := 8732
const EFFECT_COUNTER_PROMPT := 8815
const EFFECT_PET_RECALL_PROMPT := 8809
const EFFECT_PET_DEPLOY_PROMPT := 8810
const EFFECT_GUARD_PROMPT := 8818
const EFFECT_MISS_PROMPT := 8812
const EFFECT_GUARD_BREAK_PROMPT := 8822
const EFFECT_DEATH_STAR := 8570
const EFFECT_STONE := 8626
const EFFECT_PARALYSIS := 8622
const EFFECT_DRUNK := 8615
const EFFECT_SLEEP := 8610
const EFFECT_CONFUSION := 8608
const EFFECT_POISON := 8605
const EFFECT_DEEP_POISON := 101417
# 原版446的16项每项15次14ms更新, 总计3360ms; YAML按60Hz量化为202项.
const POISON_RENDER_FRAMES_PER_SECOND := 60.0
const POISON_SOUND_ID := 1
# 原版101417为5项1200ms循环, YAML按60Hz累计边界量化为72项.
const DEEP_POISON_RENDER_FRAMES_PER_SECOND := 60.0
const EFFECT_ELEMENT_REVERSE := 8632
const EFFECT_CAST := 7004
const EFFECT_HEAL_SMALL := 7033
const EFFECT_HEAL_MEDIUM := 7053
const EFFECT_HEAL_LARGE := 7067
const EFFECT_CLEANSE := 7081
const EFFECT_RECEIVE_CAST := 7092
const EFFECT_ATTRIBUTE_REVERSE := 7106
const EFFECT_REVIVE_SMALL := 7120
const EFFECT_REVIVE_MEDIUM := 7141
const EFFECT_REVIVE_LARGE := 7162
const EFFECT_MAGIC_DEFENSE := 7183
const EFFECT_ITEM_USE := 7232
const EFFECT_MIRROR := 7026
const EFFECT_GUARD_SPIRIT := 7029
const EFFECT_LIGHT_SPIRIT := 7047

# 原版固定战斗提示状态机依次执行12次递减、12次递增和60次寿命倒计时.
const ORIGINAL_FIXED_PROMPT_UPDATES := 84
const ORIGINAL_MISS_PROMPT_MOVE_UPDATES := 12
const ORIGINAL_MISS_PROMPT_HOLD_UPDATES := 60
const ORIGINAL_MISS_PROMPT_INITIAL_SPEED_CODE := 24
const ORIGINAL_MISS_PROMPT_SPEED_STEP := 2
const ORIGINAL_MISS_PROMPT_UP_DIRECTION := 0
const ORIGINAL_MISS_PROMPT_DOWN_DIRECTION := 16
const ORIGINAL_CRITICAL_HIT_UPDATES := 32
const ORIGINAL_CRITICAL_MOVEMENT_UPDATES := ORIGINAL_CRITICAL_HIT_UPDATES - 1
const ORIGINAL_CRITICAL_DIRECTIONS: Array[int] = [30, 24, 18, 12, 6]
const ORIGINAL_CRITICAL_MIN_SPEED_CODE := 4
const ORIGINAL_CRITICAL_MAX_SPEED_CODE := 7
const DEATH_STAR_COUNT := 3
const DEATH_ORBIT_RADIUS := Vector2(18.0, 6.0)
const DEATH_ORBIT_SECONDS := 1.2
const HEAD_EFFECT_GAP := 4.0

enum AnchorMode {
    HEAD,
    CENTER,
    FOOT,
    FIXED_HEAD,
}

# 支持的服务端状态 ID 只映射到已经确认过的表现资源.
# 未列出的状态仍由 CombatScene 应用业务 delta, 这里只拒绝猜测错误动画.
const STATUS_PRESENTATION := {
    1: {"effect_id": EFFECT_POISON, "anchor_mode": AnchorMode.FIXED_HEAD, "head_order": -1, "hold_last": false},
    2: {"effect_id": EFFECT_PARALYSIS, "anchor_mode": AnchorMode.FOOT, "head_order": -1, "hold_last": false},
    3: {"effect_id": EFFECT_SLEEP, "anchor_mode": AnchorMode.HEAD, "head_order": 1, "hold_last": false},
    4: {"effect_id": EFFECT_STONE, "anchor_mode": AnchorMode.HEAD, "head_order": 0, "hold_last": true},
    5: {"effect_id": EFFECT_DRUNK, "anchor_mode": AnchorMode.CENTER, "head_order": -1, "hold_last": false},
    6: {"effect_id": EFFECT_CONFUSION, "anchor_mode": AnchorMode.HEAD, "head_order": 2, "hold_last": false},
    8: {"effect_id": EFFECT_DEEP_POISON, "anchor_mode": AnchorMode.FIXED_HEAD, "head_order": -1, "hold_last": false},
}

var _persistent_by_key: Dictionary = {}
var _death_orbit_by_token: Dictionary = {}
var _hit_effects: Array[Dictionary] = []
var _fixed_prompts: Array[Dictionary] = []
var _miss_prompts: Array[Dictionary] = []
var _critical_bursts: Array[Dictionary] = []

func spawn_one_shot(effect_id: int, anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    var player := CombatEffectPlayer.new()
    add_child(player)
    player.z_index = target_z_index + 1
    if not player.play_effect(effect_id, anchor, CombatEffectPlayer.PlaybackMode.ONE_SHOT):
        player.queue_free()
        return null
    effect_spawned.emit(effect_id, player)
    return player

func spawn_hold_last(effect_id: int, anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    var player := CombatEffectPlayer.new()
    add_child(player)
    player.z_index = target_z_index + 1
    if not player.play_effect(effect_id, anchor, CombatEffectPlayer.PlaybackMode.HOLD_LAST):
        player.queue_free()
        return null
    effect_spawned.emit(effect_id, player)
    return player

# 8815 Counter! 复用固定提示, 静止显示84次原版14ms逻辑更新后销毁.
func spawn_counter_prompt(anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    return _spawn_fixed_prompt(EFFECT_COUNTER_PROMPT, anchor, target_z_index)

func spawn_guard_prompt(anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    return _spawn_fixed_prompt(EFFECT_GUARD_PROMPT, anchor, target_z_index)

func spawn_guard_break_prompt(anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    return _spawn_fixed_prompt(EFFECT_GUARD_BREAK_PROMPT, anchor, target_z_index)

func spawn_capture_prompt(effect_id: int, anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    assert(effect_id in [8820, 8814, 8813], "捕获提示ID非法: %d" % effect_id)
    return _spawn_fixed_prompt(effect_id, anchor, target_z_index)

func spawn_pet_switch_prompt(effect_id: int, anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    assert(effect_id in [EFFECT_PET_RECALL_PROMPT, EFFECT_PET_DEPLOY_PROMPT], "换宠提示ID非法: %d" % effect_id)
    # 换宠提示由战斗场景在宠物移动到目标后移除, 不参与其他固定提示的倒计时.
    return _spawn_fixed_prompt(effect_id, anchor, target_z_index, false)

func _spawn_fixed_prompt(effect_id: int, anchor: Vector2, target_z_index: int, timed: bool = true) -> CombatEffectPlayer:
    var player := CombatEffectPlayer.new()
    add_child(player)
    player.z_index = target_z_index + 1
    if not player.play_effect(effect_id, anchor, CombatEffectPlayer.PlaybackMode.HOLD_LAST):
        player.queue_free()
        return null
    # 8818和8822都是单帧提示, 生命周期由原版逻辑更新次数控制, 不参与通用8 FPS推进.
    player.pause()
    if timed:
        _fixed_prompts.append({
            "player": player,
            "remaining_updates": ORIGINAL_FIXED_PROMPT_UPDATES,
            "elapsed_seconds": 0.0,
        })
    effect_spawned.emit(effect_id, player)
    return player

func spawn_miss_prompt(anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    var player := CombatEffectPlayer.new()
    add_child(player)
    player.z_index = target_z_index + 1
    if not player.play_effect(EFFECT_MISS_PROMPT, anchor, CombatEffectPlayer.PlaybackMode.HOLD_LAST):
        player.queue_free()
        return null
    # 原版 Miss 提示先减速上升, 再加速回落, 最后在起点停留到第84次逻辑更新.
    player.pause()
    _miss_prompts.append({
        "player": player,
        "phase": 0,
        "phase_updates": 0,
        "speed_code": ORIGINAL_MISS_PROMPT_INITIAL_SPEED_CODE,
        "remaining_hold_updates": ORIGINAL_MISS_PROMPT_HOLD_UPDATES,
        "elapsed_seconds": 0.0,
    })
    effect_spawned.emit(EFFECT_MISS_PROMPT, player)
    return player

func spawn_normal_hit(anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    return _spawn_hit_effect(EFFECT_NORMAL_HIT, anchor, target_z_index)

func spawn_defense_hit(anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    return _spawn_hit_effect(EFFECT_DEFENSE_HIT, anchor, target_z_index)

func spawn_status_hit(anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    return _spawn_hit_effect(EFFECT_STATUS_HIT, anchor, target_z_index)

func _spawn_hit_effect(effect_id: int, anchor: Vector2, target_z_index: int) -> CombatEffectPlayer:
    var player := CombatEffectPlayer.new()
    add_child(player)
    player.z_index = target_z_index + 1
    if not player.play_effect(effect_id, anchor, CombatEffectPlayer.PlaybackMode.HOLD_LAST):
        player.queue_free()
        return null
    player.pause()
    _hit_effects.append({
        "player": player,
    })
    effect_spawned.emit(effect_id, player)
    return player

func start_status(token: String, status_id: int, target_player: FramePlayer, anchor_callable: Callable, effect_id_override := 0) -> bool:
    var presentation = STATUS_PRESENTATION.get(status_id, null)
    if not (presentation is Dictionary):
        return false
    return _start_persistent(
        _status_key(token, status_id),
        token,
        effect_id_override if effect_id_override > 0 else int((presentation as Dictionary)["effect_id"]),
        target_player,
        anchor_callable,
        int((presentation as Dictionary)["anchor_mode"]),
        int((presentation as Dictionary)["head_order"]),
        bool((presentation as Dictionary)["hold_last"])
    )

func update_status(token: String, status_id: int) -> bool:
    return _persistent_by_key.has(_status_key(token, status_id))

func stop_status(token: String, status_id: int) -> void:
    _stop_persistent(_status_key(token, status_id))

func has_status(token: String, status_id: int) -> bool:
    return _persistent_by_key.has(_status_key(token, status_id))

func start_element_reverse(token: String, target_player: FramePlayer, anchor_callable: Callable) -> bool:
    return _start_persistent(
        _element_reverse_key(token),
        token,
        EFFECT_ELEMENT_REVERSE,
        target_player,
        anchor_callable,
        AnchorMode.HEAD,
        4,
        false
    )

func stop_element_reverse(token: String) -> void:
    _stop_persistent(_element_reverse_key(token))

func has_element_reverse(token: String) -> bool:
    return _persistent_by_key.has(_element_reverse_key(token))

func spawn_critical_burst(anchor: Vector2, target_z_index: int) -> void:
    var config_entry := ConfigManager.get_shared().common_sprite.get_by_id(EFFECT_CRITICAL)
    assert(config_entry != null, "暴击星星特效配置不存在: effect=%d" % EFFECT_CRITICAL)
    if config_entry == null:
        return
    assert(config_entry.frame_ids.size() > 1, "暴击星星60Hz时间线至少需要2帧.")
    if config_entry.frame_ids.size() <= 1:
        return

    var root := Node2D.new()
    root.name = "CriticalBurst"
    add_child(root)
    var stars: Array[Dictionary] = []
    for direction_index in ORIGINAL_CRITICAL_DIRECTIONS:
        var player := CombatEffectPlayer.new()
        root.add_child(player)
        player.z_index = target_z_index + 1
        if not player.play_effect(
            EFFECT_CRITICAL,
            anchor,
            CombatEffectPlayer.PlaybackMode.HOLD_LAST
        ):
            player.queue_free()
            continue
        player.pause()
        stars.append({
            "player": player,
            "direction_index": direction_index,
            "speed_code": randi_range(
                ORIGINAL_CRITICAL_MIN_SPEED_CODE,
                ORIGINAL_CRITICAL_MAX_SPEED_CODE
            ),
        })
        effect_spawned.emit(EFFECT_CRITICAL, player)
    if stars.is_empty():
        root.queue_free()
        return
    var burst := {
        "root": root,
        "stars": stars,
        "frame_index": 0,
        # 原版第32次更新先销毁再移动, 因此只有31次有效位移.
        # 27帧60Hz时间线只有26次帧推进, 按31/26缩放每次位移可保持原版最终扩散距离.
        "movement_scale": float(ORIGINAL_CRITICAL_MOVEMENT_UPDATES) \
            / float(config_entry.frame_ids.size() - 1),
    }
    _critical_bursts.append(burst)

func start_death_orbit(token: String, target_player: FramePlayer, anchor_callable: Callable) -> bool:
    if _death_orbit_by_token.has(token) or target_player == null:
        return false

    var players: Array[CombatEffectPlayer] = []
    var config_entry := ConfigManager.get_shared().common_sprite.get_by_id(EFFECT_DEATH_STAR)
    assert(config_entry != null, "死亡星星特效配置不存在: effect=%d" % EFFECT_DEATH_STAR)
    if config_entry == null:
        return false
    for star_index in range(DEATH_STAR_COUNT):
        var player := CombatEffectPlayer.new()
        add_child(player)
        player.z_index = target_player.z_index + 1
        if not player.play_effect(EFFECT_DEATH_STAR, Vector2.ZERO, CombatEffectPlayer.PlaybackMode.LOOP):
            player.queue_free()
            continue
        player.frame_index = int(floor(float(config_entry.frame_ids.size()) * float(star_index) / float(DEATH_STAR_COUNT)))
        player.queue_redraw()
        effect_spawned.emit(EFFECT_DEATH_STAR, player)
        players.append(player)
    if players.is_empty():
        return false
    _death_orbit_by_token[token] = {
        "players": players,
        "target_player": target_player,
        "anchor_callable": anchor_callable,
        "angle": 0.0,
    }
    return true

func clear_all() -> void:
    _persistent_by_key.clear()
    _death_orbit_by_token.clear()
    _hit_effects.clear()
    _fixed_prompts.clear()
    _miss_prompts.clear()
    _critical_bursts.clear()
    for child in get_children():
        child.queue_free()

func clear_unit(token: String) -> void:
    if token.is_empty():
        return
    var persistent_keys: Array[String] = []
    for key_value in _persistent_by_key.keys():
        var binding_value = _persistent_by_key[key_value]
        if binding_value is Dictionary and str((binding_value as Dictionary).get("token", "")) == token:
            persistent_keys.append(str(key_value))
    for key in persistent_keys:
        _stop_persistent(key)

    var orbit_value = _death_orbit_by_token.get(token, null)
    if orbit_value is Dictionary:
        var players_value = (orbit_value as Dictionary).get("players", [])
        if players_value is Array:
            for player in players_value as Array:
                if player is CombatEffectPlayer and is_instance_valid(player):
                    (player as CombatEffectPlayer).queue_free()
    _death_orbit_by_token.erase(token)

func _process(delta: float) -> void:
    _update_persistent_positions()
    _update_death_orbits(delta)
    _update_hit_effects()
    _update_fixed_prompts(delta)
    _update_miss_prompts(delta)
    _update_critical_bursts()

func _start_persistent(
    key: String,
    token: String,
    effect_id: int,
    target_player: FramePlayer,
    anchor_callable: Callable,
    anchor_mode: int,
    head_order: int,
    hold_last: bool
) -> bool:
    if _persistent_by_key.has(key):
        return true
    if target_player == null or not anchor_callable.is_valid():
        return false

    var player := CombatEffectPlayer.new()
    add_child(player)
    player.z_index = target_player.z_index + 1
    var playback_mode := CombatEffectPlayer.PlaybackMode.HOLD_LAST if hold_last else CombatEffectPlayer.PlaybackMode.LOOP
    if not player.play_effect(effect_id, Vector2.ZERO, playback_mode):
        player.queue_free()
        return false
    if effect_id == EFFECT_POISON:
        # 复用FramePlayer的60Hz序列播放, 不另建原版14ms定时器.
        player.speed = POISON_RENDER_FRAMES_PER_SECOND
        player.frame_entered.connect(_on_poison_frame_entered.bind(player))
    elif effect_id == EFFECT_DEEP_POISON:
        player.speed = DEEP_POISON_RENDER_FRAMES_PER_SECOND
    effect_spawned.emit(effect_id, player)

    _persistent_by_key[key] = {
        "token": token,
        "effect_id": effect_id,
        "player": player,
        "target_player": target_player,
        "anchor_callable": anchor_callable,
        "anchor_mode": anchor_mode,
        "head_order": head_order,
        "head_offset": 0.0,
        "visual_bounds": _effect_visual_bounds(effect_id),
    }
    if anchor_mode == AnchorMode.HEAD:
        _repack_head_effects(token)
    _update_persistent_positions()
    if effect_id == EFFECT_POISON:
        # play()的首帧信号发生在连接之前; 锚点就绪后补发这一次, 后续循环由帧信号触发.
        _on_poison_frame_entered(1, player.frame_ids[0], player)
    return true

func _on_poison_frame_entered(frame_number: int, _frame_id: int, player: CombatEffectPlayer) -> void:
    if frame_number == 1:
        sound_requested.emit(POISON_SOUND_ID, player.position.x)

func _stop_persistent(key: String) -> void:
    var binding_value = _persistent_by_key.get(key, null)
    if not (binding_value is Dictionary):
        return
    var binding := binding_value as Dictionary
    var token := str(binding.get("token", ""))
    var player = binding.get("player", null)
    _persistent_by_key.erase(key)
    if player is CombatEffectPlayer and is_instance_valid(player):
        (player as CombatEffectPlayer).queue_free()
    _repack_head_effects(token)

func _update_persistent_positions() -> void:
    for key in _persistent_by_key.keys():
        var binding_value = _persistent_by_key[key]
        if not (binding_value is Dictionary):
            continue
        var binding := binding_value as Dictionary
        var player = binding.get("player", null)
        var target_player = binding.get("target_player", null)
        var anchor_callable = binding.get("anchor_callable", Callable())
        if not (player is CombatEffectPlayer) or not is_instance_valid(player):
            continue
        if not (target_player is FramePlayer) or not is_instance_valid(target_player):
            continue
        if not (anchor_callable is Callable) or not (anchor_callable as Callable).is_valid():
            continue

        var anchor = (anchor_callable as Callable).call()
        if not (anchor is Vector2):
            continue
        var effect_player := player as CombatEffectPlayer
        if int(binding.get("anchor_mode", AnchorMode.FOOT)) == AnchorMode.HEAD:
            var bounds = binding.get("visual_bounds", Rect2())
            var visual_bounds := bounds as Rect2 if bounds is Rect2 else Rect2()
            effect_player.position = Vector2(
                (anchor as Vector2).x - visual_bounds.get_center().x,
                (anchor as Vector2).y - float(binding.get("head_offset", 0.0)) - visual_bounds.end.y
            )
        else:
            effect_player.position = anchor as Vector2
        effect_player.z_index = (target_player as FramePlayer).z_index + 1

func _repack_head_effects(token: String) -> void:
    var bindings: Array[Dictionary] = []
    for binding_value in _persistent_by_key.values():
        if not (binding_value is Dictionary):
            continue
        var binding := binding_value as Dictionary
        if str(binding.get("token", "")) != token or int(binding.get("anchor_mode", AnchorMode.FOOT)) != AnchorMode.HEAD:
            continue
        bindings.append(binding)
    bindings.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
        return int(left.get("head_order", 0)) < int(right.get("head_order", 0))
    )

    var offset := 0.0
    for binding in bindings:
        binding["head_offset"] = offset
        var bounds = binding.get("visual_bounds", Rect2())
        var visual_bounds := bounds as Rect2 if bounds is Rect2 else Rect2()
        offset += visual_bounds.size.y + HEAD_EFFECT_GAP

func _effect_visual_bounds(effect_id: int) -> Rect2:
    var config := ConfigManager.get_shared().common_sprite
    var entry := config.get_by_id(effect_id)
    assert(entry != null, "战斗特效配置不存在: effect=%d" % effect_id)
    if entry == null:
        return Rect2()

    var has_bounds := false
    var bounds := Rect2()
    for frame_id in entry.frame_ids:
        var frame := entry.frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame
        if frame == null:
            continue
        var frame_rect := Rect2(-frame.anchor_position, frame.region.size)
        if not has_bounds:
            bounds = frame_rect
            has_bounds = true
        else:
            bounds = bounds.merge(frame_rect)
    return bounds

func _update_fixed_prompts(delta: float) -> void:
    for prompt_index in range(_fixed_prompts.size() - 1, -1, -1):
        var prompt := _fixed_prompts[prompt_index]
        var player = prompt.get("player", null)
        if not (player is CombatEffectPlayer) or not is_instance_valid(player):
            _fixed_prompts.remove_at(prompt_index)
            continue

        prompt["elapsed_seconds"] = float(prompt.get("elapsed_seconds", 0.0)) + delta
        while float(prompt["elapsed_seconds"]) >= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS:
            prompt["elapsed_seconds"] = float(prompt["elapsed_seconds"]) - GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
            var remaining_updates := int(prompt.get("remaining_updates", 0)) - 1
            prompt["remaining_updates"] = remaining_updates
            if remaining_updates <= 0:
                (player as CombatEffectPlayer).queue_free()
                _fixed_prompts.remove_at(prompt_index)
                break

func _update_miss_prompts(delta: float) -> void:
    for prompt_index in range(_miss_prompts.size() - 1, -1, -1):
        var prompt := _miss_prompts[prompt_index]
        var player = prompt.get("player", null)
        if not (player is CombatEffectPlayer) or not is_instance_valid(player):
            _miss_prompts.remove_at(prompt_index)
            continue

        prompt["elapsed_seconds"] = float(prompt.get("elapsed_seconds", 0.0)) + delta
        while float(prompt["elapsed_seconds"]) >= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS:
            prompt["elapsed_seconds"] = float(prompt["elapsed_seconds"]) - GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
            var phase := int(prompt.get("phase", 0))
            var speed_code := int(prompt.get("speed_code", 0))
            if speed_code > 0:
                var direction_index := ORIGINAL_MISS_PROMPT_UP_DIRECTION \
                    if phase == 0 else ORIGINAL_MISS_PROMPT_DOWN_DIRECTION
                (player as CombatEffectPlayer).position += GCombatFormation.movement_step(
                    direction_index,
                    speed_code
                )

            if phase == 0:
                prompt["speed_code"] = speed_code - ORIGINAL_MISS_PROMPT_SPEED_STEP
                prompt["phase_updates"] = int(prompt.get("phase_updates", 0)) + 1
                if int(prompt["phase_updates"]) >= ORIGINAL_MISS_PROMPT_MOVE_UPDATES:
                    prompt["phase"] = 1
                    prompt["phase_updates"] = 0
            elif phase == 1:
                prompt["speed_code"] = speed_code + ORIGINAL_MISS_PROMPT_SPEED_STEP
                prompt["phase_updates"] = int(prompt.get("phase_updates", 0)) + 1
                if int(prompt["phase_updates"]) >= ORIGINAL_MISS_PROMPT_MOVE_UPDATES:
                    prompt["phase"] = 2
                    prompt["phase_updates"] = 0
            else:
                prompt["speed_code"] = 0
                var remaining_updates := int(prompt.get("remaining_hold_updates", 0)) - 1
                prompt["remaining_hold_updates"] = remaining_updates
                if remaining_updates <= 0:
                    (player as CombatEffectPlayer).queue_free()
                    _miss_prompts.remove_at(prompt_index)
                    break

func _update_hit_effects() -> void:
    for hit_index in range(_hit_effects.size() - 1, -1, -1):
        var hit := _hit_effects[hit_index]
        var player = hit.get("player", null)
        if not (player is CombatEffectPlayer) or not is_instance_valid(player):
            _hit_effects.remove_at(hit_index)
            continue

        # value是完整的60Hz时间线. 每个渲染帧只前进一项, 数组长度同时决定生命周期.
        var effect_player := player as CombatEffectPlayer
        var next_frame_index := effect_player.frame_index + 1
        if next_frame_index >= effect_player.frame_ids.size():
            effect_player.queue_free()
            _hit_effects.remove_at(hit_index)
            continue
        effect_player.frame_index = next_frame_index
        effect_player.queue_redraw()

func _update_critical_bursts() -> void:
    for burst_index in range(_critical_bursts.size() - 1, -1, -1):
        var burst := _critical_bursts[burst_index]
        var root = burst.get("root", null)
        if not (root is Node2D) or not is_instance_valid(root):
            _critical_bursts.remove_at(burst_index)
            continue

        var stars := burst.get("stars", []) as Array[Dictionary]
        var frame_index := int(burst.get("frame_index", 0)) + 1
        var first_player := stars[0].get("player", null) as CombatEffectPlayer
        if first_player == null or not is_instance_valid(first_player) \
            or frame_index >= first_player.frame_ids.size():
            (root as Node2D).queue_free()
            _critical_bursts.remove_at(burst_index)
            continue

        burst["frame_index"] = frame_index
        var movement_scale := float(burst.get("movement_scale", 1.0))
        for star in stars:
            var star_player := star.get("player", null) as CombatEffectPlayer
            if star_player == null or not is_instance_valid(star_player):
                continue
            star_player.frame_index = frame_index
            star_player.queue_redraw()
            star_player.position += GCombatFormation.movement_step(
                int(star.get("direction_index", 0)),
                int(star.get("speed_code", ORIGINAL_CRITICAL_MIN_SPEED_CODE))
            ) * movement_scale

func _update_death_orbits(delta: float) -> void:
    var stale_tokens: Array[String] = []
    for token_value in _death_orbit_by_token.keys():
        var token := str(token_value)
        var orbit_value = _death_orbit_by_token[token]
        if not (orbit_value is Dictionary):
            stale_tokens.append(token)
            continue
        var orbit := orbit_value as Dictionary
        var target_player = orbit.get("target_player", null)
        var anchor_callable = orbit.get("anchor_callable", Callable())
        if not (target_player is FramePlayer) or not is_instance_valid(target_player) \
            or not (anchor_callable is Callable) or not (anchor_callable as Callable).is_valid():
            stale_tokens.append(token)
            continue
        var anchor = (anchor_callable as Callable).call()
        if not (anchor is Vector2):
            continue

        var angle := float(orbit.get("angle", 0.0)) + TAU * delta / DEATH_ORBIT_SECONDS
        orbit["angle"] = fposmod(angle, TAU)
        var players_value = orbit.get("players", [])
        if not (players_value is Array):
            continue
        var players := players_value as Array
        for star_index in range(players.size()):
            var player = players[star_index]
            if not (player is CombatEffectPlayer) or not is_instance_valid(player):
                continue
            var star_angle := angle + TAU * float(star_index) / float(DEATH_STAR_COUNT)
            (player as CombatEffectPlayer).position = anchor as Vector2 + Vector2(
                cos(star_angle) * DEATH_ORBIT_RADIUS.x,
                sin(star_angle) * DEATH_ORBIT_RADIUS.y
            )
            (player as CombatEffectPlayer).z_index = (target_player as FramePlayer).z_index + 1

    for token in stale_tokens:
        _death_orbit_by_token.erase(token)

func _status_key(token: String, status_id: int) -> String:
    return "%s:status:%d" % [token, status_id]

func _element_reverse_key(token: String) -> String:
    return "%s:element-reverse" % token
