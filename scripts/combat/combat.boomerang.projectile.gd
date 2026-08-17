class_name CombatBoomerangProjectile
extends Node2D

# 回旋镖到达每个权威目标时暂停飞行. CombatScene完成该目标的命中停顿后调用
# resume_after_target(), 使下一段飞行和当前目标的受击收尾可以并行进行.
signal target_reached(projectile, target_index: int)
# 原版在回程进入攻击者80px范围时开始接取动作和音效, 但投射物继续飞到10px范围才消失.
signal catch_started(projectile)
signal returned(projectile)

const SPRITE_ID := 8590
const SPIN_FRAMES_PER_SECOND := 48.0
const SPIN_FRAME_COUNT := 8
const INITIAL_MOVEMENT_SPEED_CODE := 0x20
const CRUISE_MOVEMENT_SPEED_CODE := 0x28
const INITIAL_MOVEMENT_UPDATE_COUNT := 3
const CONTROL_A_STOP_DISTANCE := 20
const CONTROL_B_STOP_DISTANCE := 40
const TARGET_STOP_DISTANCE := 20
const RETURN_CATCH_DISTANCE := 80
const RETURN_STOP_DISTANCE := 10
const MAXIMUM_FLIGHT_UPDATE_COUNT := 4096
const ORIGINAL_TURN_UPDATE_INTERVAL := 2
const POSITION_COUNT_PER_ROW := 5
const POSITION_COUNT_PER_CAMP := 10

enum FlightPhase {
    CONTROL_A,
    CONTROL_B,
    TARGETS,
    RETURNING,
    FINISHED,
}

var sprite_player: FramePlayer
var movement_direction_index := 0
var movement_speed_code := INITIAL_MOVEMENT_SPEED_CODE
var flight_phase := FlightPhase.CONTROL_A
var flight_update_count := 0
var reached_target_indices: Array[int] = []

var _elapsed_seconds := 0.0
var _source_anchor := Vector2.ZERO
var _source_anchor_provider := Callable()
var _target_anchor_providers: Array[Callable] = []
var _control_a := Vector2.ZERO
var _control_b := Vector2.ZERO
var _next_target_index := 0
var _awaiting_target_resume := false
var _catch_started := false
var _active := false
var _control_a_direction_initialized := false
var _turn_update_counter := 0

static func control_points(
    attacker_camp: int,
    attacker_position: int,
    target_row: int
) -> Array[Vector2]:
    assert(
        attacker_camp == GPB.CombatCamp.CombatCamp_Initiator \
            or attacker_camp == GPB.CombatCamp.CombatCamp_Defender,
        "回旋镖攻击阵营无效: camp=%d." % attacker_camp
    )
    assert(
        attacker_position >= 0 and attacker_position < POSITION_COUNT_PER_CAMP,
        "回旋镖攻击者站位无效: position=%d." % attacker_position
    )
    assert(target_row >= 0 and target_row < 2, "回旋镖目标排无效: row=%d." % target_row)
    if attacker_camp == GPB.CombatCamp.CombatCamp_Initiator:
        if target_row == 0:
            return [Vector2(390.0, 106.0), Vector2(340.0, 50.0)] as Array[Vector2]
        return [Vector2(532.0, 170.0), Vector2(446.0, 100.0)] as Array[Vector2]

    # 原版上方阵营按来源全局站位是否达到15选择另一组控制点. 换算成阵营内
    # 站位后, 即来源在后排5-9时使用后排来源表.
    if attacker_position < POSITION_COUNT_PER_ROW:
        if target_row == 0:
            return [Vector2(260.0, 420.0), Vector2(340.0, 450.0)] as Array[Vector2]
        return [Vector2(100.0, 330.0), Vector2(180.0, 400.0)] as Array[Vector2]
    if target_row == 0:
        return [Vector2(196.0, 420.0), Vector2(340.0, 450.0)] as Array[Vector2]
    return [Vector2(68.0, 362.0), Vector2(180.0, 464.0)] as Array[Vector2]

static func throw_animation_direction(
    source_anchor: Vector2,
    attacker_camp: int,
    attacker_position: int,
    target_row: int
) -> int:
    var points := control_points(attacker_camp, attacker_position, target_row)
    return GCombatFormation.movement_animation_direction(
        _original_direct_direction_index(source_anchor, points[0])
    )

func launch(
    source_anchor: Vector2,
    attacker_camp: int,
    attacker_position: int,
    target_row: int,
    target_anchor_providers: Array[Callable],
    source_anchor_provider: Callable = Callable()
) -> bool:
    assert(not target_anchor_providers.is_empty(), "回旋镖至少需要一个权威目标锚点.")
    if target_anchor_providers.is_empty():
        return false
    for target_anchor_provider in target_anchor_providers:
        assert(target_anchor_provider.is_valid(), "回旋镖目标锚点读取器无效.")
        if not target_anchor_provider.is_valid():
            return false

    var sprite_entry = GCfgMgr.common_sprite_config.get_by_id(SPRITE_ID)
    assert(sprite_entry != null, "回旋镖通用精灵配置不存在: sprite=%d." % SPRITE_ID)
    if sprite_entry == null:
        return false
    assert(
        sprite_entry.frame_ids.size() == SPIN_FRAME_COUNT,
        "改良版回旋镖必须包含8方向旋转帧: count=%d." % sprite_entry.frame_ids.size()
    )
    if sprite_entry.frame_ids.size() != SPIN_FRAME_COUNT:
        return false
    for frame_index in range(SPIN_FRAME_COUNT):
        assert(
            int(sprite_entry.frame_ids[frame_index]) == SPRITE_ID + frame_index,
            "回旋镖旋转帧必须按8590-8597顺时针排列: index=%d frame=%d." \
                % [frame_index, int(sprite_entry.frame_ids[frame_index])]
        )
        if int(sprite_entry.frame_ids[frame_index]) != SPRITE_ID + frame_index:
            return false

    _source_anchor = source_anchor
    _source_anchor_provider = source_anchor_provider
    _target_anchor_providers = target_anchor_providers.duplicate()
    var points := control_points(attacker_camp, attacker_position, target_row)
    _control_a = points[0]
    _control_b = points[1]

    sprite_player = FramePlayer.new()
    sprite_player.name = "Sprite"
    add_child(sprite_player)
    sprite_player.play(
        sprite_entry.get_atlas(),
        sprite_entry.frame_table.frame_by_id,
        sprite_entry.frame_ids,
        SPIN_FRAMES_PER_SECOND,
        true
    )
    sprite_player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

    position = source_anchor
    movement_direction_index = _canonical_direction_index(
        throw_animation_direction(
            source_anchor,
            attacker_camp,
            attacker_position,
            target_row
        )
    )
    movement_speed_code = INITIAL_MOVEMENT_SPEED_CODE
    for _update_index in range(INITIAL_MOVEMENT_UPDATE_COUNT):
        position += GCombatFormation.movement_step(
            movement_direction_index,
            movement_speed_code
        )
    movement_speed_code = CRUISE_MOVEMENT_SPEED_CODE
    flight_phase = FlightPhase.CONTROL_A
    flight_update_count = 0
    reached_target_indices.clear()
    _elapsed_seconds = 0.0
    _next_target_index = 0
    _awaiting_target_resume = false
    _catch_started = false
    _active = true
    _control_a_direction_initialized = false
    _turn_update_counter = 0
    _update_render_order()
    set_process(true)
    return true

func resume_after_target() -> void:
    assert(_awaiting_target_resume, "回旋镖只能在目标到达信号后恢复飞行.")
    if not _awaiting_target_resume or not _active:
        return
    _awaiting_target_resume = false
    _next_target_index += 1
    if _next_target_index >= _target_anchor_providers.size():
        flight_phase = FlightPhase.RETURNING
    sprite_player.start()
    set_process(true)

func _process(delta: float) -> void:
    if not _active or _awaiting_target_resume:
        set_process(false)
        return
    _elapsed_seconds += maxf(0.0, delta)
    while _elapsed_seconds >= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS \
        and _active \
        and not _awaiting_target_resume:
        _elapsed_seconds -= GCombatFormation.ORIGINAL_BATTLE_UPDATE_SECONDS
        _advance_original_update()

func _advance_original_update() -> void:
    flight_update_count += 1
    assert(
        flight_update_count < MAXIMUM_FLIGHT_UPDATE_COUNT,
        "回旋镖飞行更新次数异常: count=%d." % flight_update_count
    )
    if flight_update_count >= MAXIMUM_FLIGHT_UPDATE_COUNT:
        _finish_return()
        return

    match flight_phase:
        FlightPhase.CONTROL_A:
            if not _control_a_direction_initialized:
                movement_direction_index = _original_direct_direction_index(position, _control_a)
                _control_a_direction_initialized = true
            else:
                _turn_towards_on_original_cadence(_control_a)
            _move_current_direction()
            if _flight_distance(position, _control_a) < CONTROL_A_STOP_DISTANCE:
                flight_phase = FlightPhase.CONTROL_B
        FlightPhase.CONTROL_B:
            movement_speed_code = maxi(
                INITIAL_MOVEMENT_SPEED_CODE,
                movement_speed_code - 1
            )
            _curve_and_move_towards(_control_b)
            if _flight_distance(position, _control_b) < CONTROL_B_STOP_DISTANCE:
                flight_phase = FlightPhase.TARGETS
        FlightPhase.TARGETS:
            movement_speed_code = mini(
                CRUISE_MOVEMENT_SPEED_CODE,
                movement_speed_code + 1
            )
            var target_anchor := _current_target_anchor()
            _curve_and_move_towards(target_anchor)
            if _flight_distance(position, target_anchor) < TARGET_STOP_DISTANCE:
                _pause_at_target()
        FlightPhase.RETURNING:
            movement_speed_code = mini(
                CRUISE_MOVEMENT_SPEED_CODE,
                movement_speed_code + 1
            )
            var source_anchor := _current_source_anchor()
            _curve_and_move_towards(source_anchor)
            var source_distance := _flight_distance(position, source_anchor)
            if not _catch_started and source_distance < RETURN_CATCH_DISTANCE:
                _catch_started = true
                catch_started.emit(self)
            if source_distance < RETURN_STOP_DISTANCE:
                _finish_return()
        FlightPhase.FINISHED:
            return
    _update_render_order()

func _move_current_direction() -> void:
    position += GCombatFormation.movement_step(
        movement_direction_index,
        movement_speed_code
    )

func _curve_and_move_towards(target_anchor: Vector2) -> void:
    _turn_towards_on_original_cadence(target_anchor)
    _move_current_direction()

func _turn_towards_on_original_cadence(target_anchor: Vector2) -> void:
    if _turn_update_counter == 0 and not position.is_equal_approx(target_anchor):
        var desired_direction := _original_turn_direction_index(position, target_anchor)
        movement_direction_index = _turn_one_sector_towards(
            movement_direction_index,
            desired_direction
        )
    _turn_update_counter += 1
    if _turn_update_counter >= ORIGINAL_TURN_UPDATE_INTERVAL:
        _turn_update_counter = 0

static func _original_direct_direction_index(
    from_anchor: Vector2,
    target_anchor: Vector2
) -> int:
    var delta_x := floori(target_anchor.x) - floori(from_anchor.x)
    var delta_y := floori(target_anchor.y) - floori(from_anchor.y)
    assert(delta_x != 0 or delta_y != 0, "回旋镖32方向计算不能使用重合锚点.")
    var direction_scale := maxi(absi(delta_x) >> 6, absi(delta_y) >> 6) + 1
    var normalized_x := floori(float(absi(delta_x)) / float(direction_scale))
    var normalized_y := floori(float(absi(delta_y)) / float(direction_scale))
    return _original_table_direction_index(
        delta_x,
        delta_y,
        normalized_x,
        normalized_y
    )

static func _original_turn_direction_index(
    from_anchor: Vector2,
    target_anchor: Vector2
) -> int:
    var delta_x := floori(target_anchor.x) - floori(from_anchor.x)
    var delta_y := floori(target_anchor.y) - floori(from_anchor.y)
    assert(delta_x != 0 or delta_y != 0, "回旋镖转向计算不能使用重合锚点.")
    var normalization_shift := maxi(absi(delta_x) >> 6, absi(delta_y) >> 6) & 0x1f
    return _original_table_direction_index(
        delta_x,
        delta_y,
        absi(delta_x) >> normalization_shift,
        absi(delta_y) >> normalization_shift
    )

static func _original_table_direction_index(
    delta_x: int,
    delta_y: int,
    normalized_x: int,
    normalized_y: int
) -> int:
    var first_quadrant_direction := 16
    if normalized_x != 0 or normalized_y != 0:
        var clockwise_radians := fposmod(
            atan2(float(normalized_x), float(-normalized_y)),
            TAU
        )
        first_quadrant_direction = posmod(
            floori(
                (
                    clockwise_radians
                    + GCombatFormation.ORIGINAL_MOVEMENT_SECTOR_RADIANS * 0.5
                )
                / GCombatFormation.ORIGINAL_MOVEMENT_SECTOR_RADIANS
            ),
            GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT
        )
    if delta_x < 0 and delta_y >= 0:
        return posmod(32 - first_quadrant_direction, 32)
    if delta_x >= 0 and delta_y < 0:
        return posmod(16 - first_quadrant_direction, 32)
    if delta_x < 0 and delta_y < 0:
        return posmod(first_quadrant_direction - 16, 32)
    return first_quadrant_direction

static func _canonical_direction_index(animation_direction: int) -> int:
    match animation_direction:
        GPB.AssetDirection.AssetDirection_Up:
            return 0
        GPB.AssetDirection.AssetDirection_UpRight:
            return 4
        GPB.AssetDirection.AssetDirection_Right:
            return 8
        GPB.AssetDirection.AssetDirection_DownRight:
            return 12
        GPB.AssetDirection.AssetDirection_Down:
            return 16
        GPB.AssetDirection.AssetDirection_DownLeft:
            return 20
        GPB.AssetDirection.AssetDirection_Left:
            return 24
        GPB.AssetDirection.AssetDirection_UpLeft:
            return 28
    assert(false, "回旋镖Throw方向无法映射到原版32方向: direction=%d." % animation_direction)
    return 0

static func _flight_distance(from_anchor: Vector2, target_anchor: Vector2) -> int:
    var delta_x := floori(target_anchor.x) - floori(from_anchor.x)
    var delta_y := floori(target_anchor.y) - floori(from_anchor.y)
    return floori(sqrt(float(delta_x * delta_x + delta_y * delta_y)))

static func _turn_one_sector_towards(current_direction: int, desired_direction: int) -> int:
    assert(
        current_direction >= 0 \
            and current_direction < GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT,
        "回旋镖当前方向越界: direction=%d." % current_direction
    )
    assert(
        desired_direction >= 0 \
            and desired_direction < GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT,
        "回旋镖目标方向越界: direction=%d." % desired_direction
    )
    var direction_delta := desired_direction - current_direction
    if direction_delta > GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT / 2:
        direction_delta -= GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT
    elif direction_delta < -GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT / 2:
        direction_delta += GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT
    if direction_delta > 0:
        return posmod(
            current_direction + 1,
            GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT
        )
    if direction_delta < 0:
        return posmod(
            current_direction - 1,
            GCombatFormation.ORIGINAL_MOVEMENT_DIRECTION_COUNT
        )
    return current_direction

func _pause_at_target() -> void:
    assert(
        _next_target_index >= 0 and _next_target_index < _target_anchor_providers.size(),
        "回旋镖命中目标游标越界: index=%d count=%d." \
            % [_next_target_index, _target_anchor_providers.size()]
    )
    _awaiting_target_resume = true
    reached_target_indices.append(_next_target_index)
    sprite_player.pause()
    set_process(false)
    target_reached.emit(self, _next_target_index)

func _finish_return() -> void:
    if not _active:
        return
    _active = false
    flight_phase = FlightPhase.FINISHED
    sprite_player.pause()
    set_process(false)
    returned.emit(self)
    queue_free()

func _current_target_anchor() -> Vector2:
    assert(
        _next_target_index >= 0 and _next_target_index < _target_anchor_providers.size(),
        "回旋镖目标锚点游标越界: index=%d count=%d." \
            % [_next_target_index, _target_anchor_providers.size()]
    )
    var provided_anchor = _target_anchor_providers[_next_target_index].call()
    if provided_anchor is Vector2:
        return provided_anchor
    assert(false, "回旋镖目标锚点读取器必须返回Vector2.")
    return position

func _current_source_anchor() -> Vector2:
    if not _source_anchor_provider.is_valid():
        return _source_anchor
    var provided_anchor = _source_anchor_provider.call()
    if provided_anchor is Vector2:
        return provided_anchor
    assert(false, "回旋镖来源锚点读取器必须返回Vector2.")
    return _source_anchor

func _update_render_order() -> void:
    z_index = floori(position.y) + 1
