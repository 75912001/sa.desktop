class_name SaMapMovementControllerV2
extends Node2D

const CURSOR_FRAME_ID := 8828
const ORIGINAL_UPDATE_INTERVAL_MS := 14.0
const ORIGINAL_TILE_UNITS := 64.0
const ORIGINAL_MOVE_UNITS_PER_UPDATE := 4.0
const ORIGINAL_HOLD_DELAY_MS := 1000.0
const ORIGINAL_HOLD_RETARGET_INTERVAL_MS := 250.0
const ORIGINAL_MAX_PATH_STEPS := 100
const NO_DIRECTION := -1
const INVALID_COORDINATE := Vector2i(-1, -1)

const DIRECTION_STEPS: Array[Vector2i] = [
    Vector2i(-1, 1),
    Vector2i(-1, 0),
    Vector2i(-1, -1),
    Vector2i(0, -1),
    Vector2i(1, -1),
    Vector2i(1, 0),
    Vector2i(1, 1),
    Vector2i(0, 1),
]

var map_renderer: SaMapRendererV2
var character_player: CharacterFramePlayer
var input_surface: Control
var character_id := 0
var weapon_type := GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
var reached_coordinate := Vector2i.ZERO
var position_units := Vector2.ZERO
var path_coordinates: Array[Vector2i] = []
var remaining_direction := NO_DIRECTION
var pending_target_coordinate := INVALID_COORDINATE

var cursor_atlas: Texture2D
var cursor_frame: TexturePackerFrame
var hovered_coordinate := Vector2i(-1, -1)
var cursor_visible := false

var left_button_down := false
var continuous_targeting := false
var hold_elapsed_ms := 0.0
var retarget_elapsed_ms := 0.0
var last_pointer_retarget_msec := -1
var movement_elapsed_ms := 0.0
var animation_direction := 0
var animation_action := GPB.CharacterAction.CharacterAction_Stand

func initialize(
    renderer: SaMapRendererV2,
    player: CharacterFramePlayer,
    surface: Control,
    source_character_id: int,
    source_weapon_type: int,
    start_coordinate: Vector2i
) -> void:
    assert(map_renderer == null, "v2 地图移动控制器不能重复初始化.")
    assert(renderer != null and renderer.map_data != null, "v2 地图移动控制器缺少地图渲染器.")
    assert(player != null and surface != null, "v2 地图移动控制器缺少角色或输入区域.")
    assert(renderer.map_data.is_valid_coordinate(start_coordinate), "v2 地图移动起点越界: %s" % str(start_coordinate))
    assert(source_character_id > 0, "v2 地图移动角色 ID 非法: %d" % source_character_id)

    map_renderer = renderer
    character_player = player
    input_surface = surface
    character_id = source_character_id
    weapon_type = source_weapon_type
    reached_coordinate = start_coordinate
    position_units = Vector2(start_coordinate) * ORIGINAL_TILE_UNITS
    z_index = 100
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

    var frame_table = ConfigManager.get_shared().assets.get_common_frame_table(CURSOR_FRAME_ID)
    assert(frame_table != null and frame_table.frame_by_id.has(CURSOR_FRAME_ID), "地图选格光标缺少 frame_id %d." % CURSOR_FRAME_ID)
    cursor_atlas = frame_table.get_atlas()
    cursor_frame = frame_table.frame_by_id[CURSOR_FRAME_ID] as TexturePackerFrame
    assert(cursor_atlas != null and cursor_frame != null, "地图选格光标资源加载失败: frame=%d" % CURSOR_FRAME_ID)

    map_renderer.set_map_position(start_coordinate)
    _play_animation(0, GPB.CharacterAction.CharacterAction_Stand, true)
    set_process(true)

func handle_pointer_input(event: InputEvent) -> bool:
    if not (event is InputEventMouseButton):
        return false
    var mouse_event := event as InputEventMouseButton
    if mouse_event.button_index != MOUSE_BUTTON_LEFT:
        return false

    if mouse_event.pressed:
        _refresh_hover(mouse_event.position)
        if not cursor_visible:
            return false
        left_button_down = true
        continuous_targeting = false
        hold_elapsed_ms = 0.0
        retarget_elapsed_ms = 0.0
        var now_msec := Time.get_ticks_msec()
        if is_pointer_retarget_due(last_pointer_retarget_msec, now_msec):
            last_pointer_retarget_msec = now_msec
            _retarget(hovered_coordinate)
        return true

    if not left_button_down:
        return false
    _finish_pointer_hold()
    return true

func set_weapon_type(value: int) -> void:
    weapon_type = value
    _play_animation(animation_direction, animation_action, true)

func stop_and_get_reached_coordinate() -> Vector2i:
    path_coordinates.clear()
    remaining_direction = NO_DIRECTION
    pending_target_coordinate = INVALID_COORDINATE
    position_units = Vector2(reached_coordinate) * ORIGINAL_TILE_UNITS
    if map_renderer != null and is_instance_valid(map_renderer):
        map_renderer.set_map_position(reached_coordinate)
    _finish_pointer_hold()
    _play_animation(animation_direction, GPB.CharacterAction.CharacterAction_Stand)
    return reached_coordinate

func get_reached_coordinate() -> Vector2i:
    return reached_coordinate

func is_moving() -> bool:
    return not path_coordinates.is_empty()

func _process(delta: float) -> void:
    if map_renderer == null or not is_instance_valid(map_renderer):
        return

    _refresh_hover(get_viewport().get_mouse_position())
    _advance_pointer_hold(delta * 1000.0)

    movement_elapsed_ms += delta * 1000.0
    while movement_elapsed_ms >= ORIGINAL_UPDATE_INTERVAL_MS:
        movement_elapsed_ms -= ORIGINAL_UPDATE_INTERVAL_MS
        _advance_movement_update()

func _draw() -> void:
    if not cursor_visible or continuous_targeting or cursor_atlas == null or cursor_frame == null:
        return
    var anchor := to_local(map_renderer.get_cell_screen_anchor(hovered_coordinate))
    var target_rect := Rect2(anchor - cursor_frame.anchor_position, cursor_frame.region.size)
    draw_texture_rect_region(cursor_atlas, target_rect, cursor_frame.region)

func _refresh_hover(mouse_position: Vector2) -> void:
    var next_visible := _pointer_can_target(mouse_position)
    var next_coordinate := Vector2i(-1, -1)
    if next_visible:
        next_coordinate = map_renderer.get_map_coordinate_at_screen(mouse_position)
        next_visible = map_renderer.map_data.is_valid_coordinate(next_coordinate)
    if next_visible == cursor_visible and next_coordinate == hovered_coordinate:
        return
    cursor_visible = next_visible
    hovered_coordinate = next_coordinate
    queue_redraw()

func _pointer_can_target(mouse_position: Vector2) -> bool:
    if input_surface == null or not input_surface.is_visible_in_tree():
        return false
    if GTrayConfig.get_effective_window_click_through():
        return false
    if not input_surface.get_global_rect().has_point(mouse_position):
        return false
    var hovered_control := get_viewport().gui_get_hovered_control()
    return hovered_control == null or hovered_control == input_surface

func _advance_pointer_hold(elapsed_ms: float) -> void:
    if not left_button_down:
        return
    if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        _finish_pointer_hold()
        return

    hold_elapsed_ms += elapsed_ms
    if hold_elapsed_ms < ORIGINAL_HOLD_DELAY_MS:
        return
    if not continuous_targeting:
        continuous_targeting = true
        retarget_elapsed_ms = ORIGINAL_HOLD_RETARGET_INTERVAL_MS
        queue_redraw()
    else:
        retarget_elapsed_ms += elapsed_ms

    while retarget_elapsed_ms >= ORIGINAL_HOLD_RETARGET_INTERVAL_MS:
        retarget_elapsed_ms -= ORIGINAL_HOLD_RETARGET_INTERVAL_MS
        if cursor_visible:
            _retarget(hovered_coordinate)

func _finish_pointer_hold() -> void:
    var was_continuous := continuous_targeting
    left_button_down = false
    continuous_targeting = false
    hold_elapsed_ms = 0.0
    retarget_elapsed_ms = 0.0
    if was_continuous:
        queue_redraw()

func _retarget(target_coordinate: Vector2i) -> void:
    assert(map_renderer.map_data.is_valid_coordinate(target_coordinate), "v2 地图移动目标越界: %s" % str(target_coordinate))
    if not path_coordinates.is_empty():
        # 原版走完当前格后才换路, 连续拖动期间只保留最后一个目标.
        pending_target_coordinate = target_coordinate
        return
    _apply_retarget(target_coordinate)

func _apply_retarget(target_coordinate: Vector2i) -> void:
    var result := build_original_path(map_renderer.map_data, reached_coordinate, target_coordinate)
    path_coordinates = result["steps"] as Array[Vector2i]
    remaining_direction = int(result["remaining_direction"])
    if path_coordinates.is_empty():
        var stand_direction := remaining_direction if remaining_direction != NO_DIRECTION else animation_direction
        _play_animation(stand_direction, GPB.CharacterAction.CharacterAction_Stand)
        return
    _play_animation(
        direction_from_delta(path_coordinates[0] - reached_coordinate),
        GPB.CharacterAction.CharacterAction_Walk
    )

func _advance_movement_update() -> void:
    if path_coordinates.is_empty():
        return
    var target_coordinate := path_coordinates[0]
    var target_units := Vector2(target_coordinate) * ORIGINAL_TILE_UNITS
    position_units = advance_original_units(position_units, target_units)
    map_renderer.set_map_view_position(position_units / ORIGINAL_TILE_UNITS)
    if not position_units.is_equal_approx(target_units):
        return

    reached_coordinate = target_coordinate
    map_renderer.map_position = reached_coordinate
    path_coordinates.pop_front()
    if pending_target_coordinate != INVALID_COORDINATE:
        var next_target := pending_target_coordinate
        pending_target_coordinate = INVALID_COORDINATE
        _apply_retarget(next_target)
        return
    if path_coordinates.is_empty():
        var stand_direction := remaining_direction if remaining_direction != NO_DIRECTION else animation_direction
        _play_animation(stand_direction, GPB.CharacterAction.CharacterAction_Stand)
        return
    _play_animation(
        direction_from_delta(path_coordinates[0] - reached_coordinate),
        GPB.CharacterAction.CharacterAction_Walk
    )

func _play_animation(direction: int, action: int, force: bool = false) -> void:
    if direction == NO_DIRECTION:
        return
    assert(direction >= 0 and direction < Constants.DIRECTION_VALUES.size(), "地图角色方向非法: %d" % direction)
    if not force and direction == animation_direction and action == animation_action:
        return
    animation_direction = direction
    animation_action = action
    character_player.play_character(
        character_id,
        weapon_type,
        Constants.DIRECTION_VALUES[direction],
        action,
        Vector2.ZERO
    )

static func advance_original_units(current_units: Vector2, target_units: Vector2) -> Vector2:
    var delta := target_units - current_units
    if delta.length_squared() <= ORIGINAL_MOVE_UNITS_PER_UPDATE * ORIGINAL_MOVE_UNITS_PER_UPDATE:
        return target_units
    return current_units + delta.normalized() * ORIGINAL_MOVE_UNITS_PER_UPDATE

static func is_pointer_retarget_due(last_retarget_msec: int, now_msec: int) -> bool:
    return (
        last_retarget_msec < 0
        or now_msec - last_retarget_msec >= int(ORIGINAL_HOLD_RETARGET_INTERVAL_MS)
    )

static func direction_from_delta(delta: Vector2i) -> int:
    if delta == Vector2i.ZERO:
        return NO_DIRECTION
    var octant := roundi(atan2(float(delta.y), float(delta.x)) / (PI / 4.0))
    return posmod(octant + 5, DIRECTION_STEPS.size())

static func build_original_path(
    map_data: SaMapDataV2,
    start_coordinate: Vector2i,
    target_coordinate: Vector2i
) -> Dictionary:
    assert(map_data != null, "原版地图寻路缺少地图数据.")
    assert(map_data.is_valid_coordinate(start_coordinate), "原版地图寻路起点越界: %s" % str(start_coordinate))
    assert(map_data.is_valid_coordinate(target_coordinate), "原版地图寻路目标越界: %s" % str(target_coordinate))
    var steps: Array[Vector2i] = []
    if start_coordinate == target_coordinate:
        return _path_result(steps, NO_DIRECTION, true)

    var current := start_coordinate
    var initial_direction := direction_from_delta(target_coordinate - start_coordinate)
    while current != target_coordinate:
        if steps.size() >= ORIGINAL_MAX_PATH_STEPS:
            steps.clear()
            return _path_result(steps, NO_DIRECTION, false)

        var target_direction := direction_from_delta(target_coordinate - current)
        var selected_direction := NO_DIRECTION
        if _is_same_direction_sector(target_direction, initial_direction):
            for direction_offset in [0, 1, -1]:
                var candidate_direction := posmod(target_direction + direction_offset, DIRECTION_STEPS.size())
                if not _is_same_direction_sector(candidate_direction, initial_direction):
                    continue
                var candidate_coordinate := current + DIRECTION_STEPS[candidate_direction]
                if not _is_original_blocked(map_data, candidate_coordinate):
                    selected_direction = candidate_direction
                    break
                if candidate_coordinate == target_coordinate and candidate_direction % 2 == 1:
                    break

        if selected_direction == NO_DIRECTION:
            break

        var selected_step := DIRECTION_STEPS[selected_direction]
        if selected_direction % 2 == 0:
            var clockwise_direction := posmod(selected_direction + 1, DIRECTION_STEPS.size())
            var counterclockwise_direction := posmod(selected_direction - 1, DIRECTION_STEPS.size())
            var clockwise_blocked := _is_original_blocked(map_data, current + DIRECTION_STEPS[clockwise_direction])
            var counterclockwise_blocked := _is_original_blocked(map_data, current + DIRECTION_STEPS[counterclockwise_direction])
            if clockwise_blocked and counterclockwise_blocked:
                break
            if clockwise_blocked != counterclockwise_blocked:
                var first_direction := counterclockwise_direction if clockwise_blocked else clockwise_direction
                var first_step := DIRECTION_STEPS[first_direction]
                current += first_step
                steps.append(current)
                selected_step -= first_step

        current += selected_step
        steps.append(current)

    if current != target_coordinate:
        current = _append_axis_fallback(map_data, current, target_coordinate, true, steps)
        current = _append_axis_fallback(map_data, current, target_coordinate, false, steps)

    var reached_target := current == target_coordinate
    var final_direction := NO_DIRECTION
    if not reached_target:
        final_direction = direction_from_delta(target_coordinate - current)
    return _path_result(steps, final_direction, reached_target)

static func _append_axis_fallback(
    map_data: SaMapDataV2,
    current_coordinate: Vector2i,
    target_coordinate: Vector2i,
    use_x_axis: bool,
    steps: Array[Vector2i]
) -> Vector2i:
    var current := current_coordinate
    var axis_delta := target_coordinate.x - current.x if use_x_axis else target_coordinate.y - current.y
    var axis_step := signi(axis_delta)
    while axis_step != 0:
        var next := current + (Vector2i(axis_step, 0) if use_x_axis else Vector2i(0, axis_step))
        if _is_original_blocked(map_data, next):
            break
        current = next
        steps.append(current)
        axis_delta = target_coordinate.x - current.x if use_x_axis else target_coordinate.y - current.y
        axis_step = signi(axis_delta)
    return current

static func _is_original_blocked(map_data: SaMapDataV2, coordinate: Vector2i) -> bool:
    return not map_data.is_valid_coordinate(coordinate) or map_data.is_blocked(coordinate)

static func _is_same_direction_sector(direction: int, initial_direction: int) -> bool:
    return (
        direction == initial_direction
        or direction == posmod(initial_direction + 1, DIRECTION_STEPS.size())
        or direction == posmod(initial_direction - 1, DIRECTION_STEPS.size())
    )

static func _path_result(
    steps: Array[Vector2i],
    final_direction: int,
    reached_target: bool
) -> Dictionary:
    return {
        "steps": steps,
        "remaining_direction": final_direction,
        "reached_target": reached_target,
    }
