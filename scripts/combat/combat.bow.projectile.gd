class_name CombatBowProjectile
extends Node2D

# 箭体到达原版倒计时终点时发出. 命中、闪避和死亡表现由CombatScene消费权威步骤.
signal arrived(projectile)

const BODY_SPRITE_ID := 8762
const SHADOW_SPRITE_ID := 8778
const DIRECTION_FRAME_COUNT := 16
const MOVEMENT_SPEED_CODE := 0x20
const INITIAL_SHADOW_STEP_COUNT := 3
const HIT_DISTANCE := 20
const BODY_HEIGHT_OFFSET := Vector2(0.0, -28.0)
const DOWN_DIRECTION_INDEX := 16
const MAXIMUM_FLIGHT_UPDATE_COUNT := 4096

var body_player: FramePlayer
var shadow_player: FramePlayer
var body_frame_id := 0
var shadow_frame_id := 0
var direction_index := 0
var flight_update_count := 0
var ground_positions: Array[Vector2] = []
var body_positions: Array[Vector2] = []

var _elapsed_seconds := 0.0
var _rendered_update_index := -1
var _simulated_update_index := 0
var _runtime_ground_position := Vector2.ZERO
var _runtime_body_position := Vector2.ZERO
var _runtime_vertical_speed_code := 0
var _runtime_vertical_direction := 0
var _target_anchor := Vector2.ZERO
var _target_anchor_provider := Callable()
var _active := false

func launch(
    source_anchor: Vector2,
    target_anchor: Vector2,
    target_anchor_provider: Callable = Callable()
) -> bool:
    assert(not source_anchor.is_equal_approx(target_anchor), "弓箭起点和目标点不能重合.")
    if source_anchor.is_equal_approx(target_anchor):
        return false

    var body_entry = GCfgMgr.common_sprite_config.get_by_id(BODY_SPRITE_ID)
    var shadow_entry = GCfgMgr.common_sprite_config.get_by_id(SHADOW_SPRITE_ID)
    assert(body_entry != null, "弓箭体通用精灵配置不存在: sprite=%d." % BODY_SPRITE_ID)
    assert(shadow_entry != null, "弓箭影通用精灵配置不存在: sprite=%d." % SHADOW_SPRITE_ID)
    if body_entry == null or shadow_entry == null:
        return false
    assert(body_entry.frame_ids.size() == DIRECTION_FRAME_COUNT, "弓箭体必须包含16方向帧: count=%d." % body_entry.frame_ids.size())
    assert(shadow_entry.frame_ids.size() == DIRECTION_FRAME_COUNT, "弓箭影必须包含16方向帧: count=%d." % shadow_entry.frame_ids.size())
    if body_entry.frame_ids.size() != DIRECTION_FRAME_COUNT \
        or shadow_entry.frame_ids.size() != DIRECTION_FRAME_COUNT:
        return false

    _target_anchor = target_anchor
    _target_anchor_provider = target_anchor_provider
    _build_trajectory(source_anchor, target_anchor)
    var direction_frame_index := direction_index >> 1
    body_frame_id = int(body_entry.frame_ids[direction_frame_index])
    shadow_frame_id = int(shadow_entry.frame_ids[direction_frame_index])

    shadow_player = FramePlayer.new()
    shadow_player.name = "Shadow"
    add_child(shadow_player)
    shadow_player.play(
        shadow_entry.get_atlas(),
        shadow_entry.frame_table.frame_by_id,
        [shadow_frame_id],
        0.0,
        false
    )
    shadow_player.pause()
    shadow_player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

    body_player = FramePlayer.new()
    body_player.name = "Body"
    add_child(body_player)
    body_player.play(
        body_entry.get_atlas(),
        body_entry.frame_table.frame_by_id,
        [body_frame_id],
        0.0,
        false
    )
    body_player.pause()
    body_player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

    _elapsed_seconds = 0.0
    _rendered_update_index = -1
    _simulated_update_index = 0
    _runtime_ground_position = ground_positions[0]
    _runtime_body_position = body_positions[0]
    _runtime_vertical_speed_code = flight_update_count >> 1
    _runtime_vertical_direction = 0
    _active = true
    _render_runtime_position(0)
    set_process(true)
    return true

func flight_duration_seconds() -> float:
    return float(flight_update_count) * GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS

func _build_trajectory(source_anchor: Vector2, target_anchor: Vector2) -> void:
    direction_index = GCombatFormation.movement_direction_index(source_anchor, target_anchor)
    var initial_direction := posmod(((direction_index + 2) >> 2) << 2, GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT)
    var ground_position := source_anchor
    for _step_index in range(INITIAL_SHADOW_STEP_COUNT):
        ground_position += GCombatFormation.movement_step(initial_direction, MOVEMENT_SPEED_CODE)

    var simulated_position := ground_position
    flight_update_count = 0
    while GCombatFormation.movement_distance(simulated_position, target_anchor) > HIT_DISTANCE:
        var simulated_direction := GCombatFormation.movement_direction_index(simulated_position, target_anchor)
        simulated_position += GCombatFormation.movement_step(simulated_direction, MOVEMENT_SPEED_CODE)
        flight_update_count += 1
        assert(flight_update_count < MAXIMUM_FLIGHT_UPDATE_COUNT, "弓箭飞行更新次数异常: count=%d." % flight_update_count)
        if flight_update_count >= MAXIMUM_FLIGHT_UPDATE_COUNT:
            break
    flight_update_count = maxi(1, flight_update_count)

    ground_positions = [ground_position]
    body_positions = [ground_position + BODY_HEIGHT_OFFSET]
    var body_position := body_positions[0]
    var vertical_speed_code := flight_update_count >> 1
    var vertical_direction := 0
    for _update_index in range(1, flight_update_count):
        var movement_direction := GCombatFormation.movement_direction_index(ground_position, target_anchor)
        var next_ground_position := ground_position \
            + GCombatFormation.movement_step(movement_direction, MOVEMENT_SPEED_CODE)
        if vertical_direction != 0:
            vertical_speed_code += 1
        elif vertical_speed_code == 0:
            vertical_direction = DOWN_DIRECTION_INDEX
        else:
            vertical_speed_code -= 1
        var vertical_step := Vector2.ZERO
        if vertical_speed_code > 0:
            vertical_step = GCombatFormation.movement_step(vertical_direction, vertical_speed_code)
        body_position += next_ground_position - ground_position + vertical_step
        ground_position = next_ground_position
        ground_positions.append(ground_position)
        body_positions.append(body_position)

func _process(delta: float) -> void:
    if not _active:
        set_process(false)
        return
    _elapsed_seconds += maxf(0.0, delta)
    if _elapsed_seconds >= flight_duration_seconds():
        _active = false
        set_process(false)
        arrived.emit(self)
        queue_free()
        return
    var update_index := mini(
        floori(_elapsed_seconds / GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS),
        flight_update_count - 1
    )
    _advance_runtime_to(update_index)
    _render_runtime_position(update_index)

func _advance_runtime_to(update_index: int) -> void:
    if update_index <= _simulated_update_index:
        return
    if not _target_anchor_provider.is_valid():
        _runtime_ground_position = ground_positions[update_index]
        _runtime_body_position = body_positions[update_index]
        _simulated_update_index = update_index
        return
    while _simulated_update_index < update_index:
        var current_target_anchor := _current_target_anchor()
        var movement_direction := GCombatFormation.movement_direction_index(
            _runtime_ground_position,
            current_target_anchor
        )
        var next_ground_position := _runtime_ground_position \
            + GCombatFormation.movement_step(movement_direction, MOVEMENT_SPEED_CODE)
        if _runtime_vertical_direction != 0:
            _runtime_vertical_speed_code += 1
        elif _runtime_vertical_speed_code == 0:
            _runtime_vertical_direction = DOWN_DIRECTION_INDEX
        else:
            _runtime_vertical_speed_code -= 1
        var vertical_step := Vector2.ZERO
        if _runtime_vertical_speed_code > 0:
            vertical_step = GCombatFormation.movement_step(
                _runtime_vertical_direction,
                _runtime_vertical_speed_code
            )
        _runtime_body_position += next_ground_position - _runtime_ground_position + vertical_step
        _runtime_ground_position = next_ground_position
        _simulated_update_index += 1

func _current_target_anchor() -> Vector2:
    if not _target_anchor_provider.is_valid():
        return _target_anchor
    var provided_anchor = _target_anchor_provider.call()
    if provided_anchor is Vector2:
        return provided_anchor
    assert(false, "弓箭目标锚点读取器必须返回Vector2.")
    return _target_anchor

func _render_runtime_position(update_index: int) -> void:
    assert(update_index >= 0 and update_index < ground_positions.size(), "弓箭轨迹下标越界: index=%d count=%d." % [update_index, ground_positions.size()])
    if update_index == _rendered_update_index:
        return
    _rendered_update_index = update_index
    shadow_player.position = _runtime_ground_position
    shadow_player.z_index = floori(_runtime_ground_position.y)
    body_player.position = _runtime_body_position
    body_player.z_index = shadow_player.z_index + 1
