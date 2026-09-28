@tool
class_name MakeMapCanvasV2
extends Control

signal cell_edit_requested(layer: int, coordinate: Vector2i, value: int)
signal coordinate_selected(coordinate: Vector2i)
signal value_picked(value: int)
signal view_changed(zoom: float)
signal view_transform_changed
signal encounter_region_drawn(rect: Rect2i)

enum ToolMode {
    SELECT,
    PAINT,
    ERASE,
    EYEDROPPER,
}

const TILE_HALF_SIZE := Vector2(32.0, 24.0)
const MIN_ZOOM := 0.15
const MAX_ZOOM := 4.0
const MISSING_RESOURCE_BOUNDS := Rect2(Vector2(-8.0, -8.0), Vector2(16.0, 16.0))
const GROUND_HIGHLIGHT_FILL := Color(0.1, 0.85, 1.0, 0.24)
const GROUND_HIGHLIGHT_OUTLINE := Color("33d6ff")
const BUILDING_HIGHLIGHT_FILL := Color(1.0, 0.58, 0.18, 0.22)
const BUILDING_HIGHLIGHT_OUTLINE := Color("ff9f43")
const BUILDING_ANCHOR_COLOR := Color("c73dff")
const BUILDING_ANCHOR_OUTLINE_COLOR := Color("351044")

var document: MakeMapDocumentV2
var catalog: MakeMapFrameCatalogV2
var tool_mode := ToolMode.SELECT
var edit_layer := MakeMapDocumentV2.Layer.GROUND
var brush_value := 0
var selected_coordinate := Vector2i.ZERO
var zoom := 1.0
var pan_offset := Vector2.ZERO
var show_ground := true
var show_buildings := true
var show_behavior := false
var show_blocked := false
var show_warps := true
var show_npcs := true
var show_interactives := true
var show_grid := false
var show_building_anchors := false
var crop_preview := Rect2i()
var encounter_regions: Array[Dictionary] = []
var selected_encounter_region_index := -1
var drawing_encounter_region := false
var encounter_region_drag_start := Vector2i(-1, -1)
var encounter_region_preview := Rect2i()
var frame_highlight_layer := -1
var frame_highlight_id := 0
var _panning := false
var _last_painted_coordinate := Vector2i(-1, -1)
var _catalog_frame_count := -1
var _frame_bounds_from_anchor := MISSING_RESOURCE_BOUNDS

func _ready() -> void:
    clip_contents = true
    mouse_filter = Control.MOUSE_FILTER_STOP
    focus_mode = Control.FOCUS_ALL
    resized.connect(_on_resized)

func set_document(new_document: MakeMapDocumentV2) -> void:
    drawing_encounter_region = false
    encounter_region_drag_start = Vector2i(-1, -1)
    encounter_region_preview = Rect2i()
    if document != null and document.changed.is_connected(queue_redraw):
        document.changed.disconnect(queue_redraw)
    document = new_document
    if document != null:
        document.changed.connect(queue_redraw)
        selected_coordinate = document.default_position
        call_deferred("center_on", selected_coordinate)
    queue_redraw()

func set_crop_preview(rect: Rect2i) -> void:
    crop_preview = rect
    queue_redraw()

func set_encounter_regions(regions: Array, selected_index: int) -> void:
    encounter_regions.clear()
    for region in regions:
        encounter_regions.append((region as Dictionary).duplicate(true))
    selected_encounter_region_index = selected_index
    queue_redraw()

func begin_encounter_region_draw() -> void:
    drawing_encounter_region = true
    encounter_region_drag_start = Vector2i(-1, -1)
    encounter_region_preview = Rect2i()
    grab_focus()
    queue_redraw()

func set_catalog(new_catalog: MakeMapFrameCatalogV2) -> void:
    var replaces_catalog := catalog != new_catalog
    if catalog != null and catalog.catalog_changed.is_connected(_on_catalog_changed):
        catalog.catalog_changed.disconnect(_on_catalog_changed)
    catalog = new_catalog
    if catalog != null:
        catalog.catalog_changed.connect(_on_catalog_changed)
    if replaces_catalog or catalog == null or _catalog_frame_count != catalog.frame_by_id.size():
        _rebuild_frame_bounds()
    queue_redraw()


func center_on(coordinate: Vector2i) -> void:
    if document == null or not document.is_valid_coordinate(coordinate):
        return
    pan_offset = size * 0.5 - document.map_anchor(coordinate) * zoom
    queue_redraw()
    view_transform_changed.emit()

func set_layer_visibility(layer_name: StringName, visible: bool) -> void:
    match layer_name:
        &"ground":
            show_ground = visible
        &"buildings":
            show_buildings = visible
        &"behavior":
            show_behavior = visible
        &"blocked":
            show_blocked = visible
        &"warps":
            show_warps = visible
        &"npcs":
            show_npcs = visible
        &"interactives":
            show_interactives = visible
        &"grid":
            show_grid = visible
        &"building_anchors":
            show_building_anchors = visible
    queue_redraw()


func set_frame_highlight(layer: int, frame_id: int) -> Error:
    if (layer != MakeMapDocumentV2.Layer.GROUND and layer != MakeMapDocumentV2.Layer.BUILDING) or frame_id <= 0:
        return ERR_INVALID_PARAMETER
    frame_highlight_layer = layer
    frame_highlight_id = frame_id
    queue_redraw()
    return OK

func clear_frame_highlight() -> void:
    if frame_highlight_id <= 0:
        return
    frame_highlight_layer = -1
    frame_highlight_id = 0
    queue_redraw()

func world_to_screen(world_position: Vector2) -> Vector2:
    return pan_offset + world_position * zoom

func screen_to_coordinate(screen_position: Vector2) -> Vector2i:
    if document == null:
        return Vector2i(-1, -1)
    var world := (screen_position - pan_offset) / zoom
    var coordinate_sum := world.x / TILE_HALF_SIZE.x
    var coordinate_difference := world.y / TILE_HALF_SIZE.y
    var map_x := roundi((coordinate_sum - coordinate_difference) * 0.5)
    var map_y := roundi((coordinate_sum + coordinate_difference) * 0.5)
    var coordinate := Vector2i(map_x, map_y)
    return coordinate if document.is_valid_coordinate(coordinate) else Vector2i(-1, -1)

func _gui_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and drawing_encounter_region:
        drawing_encounter_region = false
        encounter_region_preview = Rect2i()
        encounter_region_drag_start = Vector2i(-1, -1)
        queue_redraw()
        accept_event()
    elif event is InputEventMouseButton:
        _handle_mouse_button(event as InputEventMouseButton)
    elif event is InputEventMouseMotion:
        _handle_mouse_motion(event as InputEventMouseMotion)

func _handle_mouse_button(event: InputEventMouseButton) -> void:
    if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
        _zoom_at(event.position, zoom * 1.15)
        accept_event()
        return
    if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
        _zoom_at(event.position, zoom / 1.15)
        accept_event()
        return
    if event.button_index == MOUSE_BUTTON_MIDDLE:
        _panning = event.pressed
        mouse_default_cursor_shape = Control.CURSOR_DRAG if _panning else Control.CURSOR_ARROW
        accept_event()
        return
    if event.button_index == MOUSE_BUTTON_LEFT:
        if drawing_encounter_region:
            var coordinate := screen_to_coordinate(event.position)
            if event.pressed:
                encounter_region_drag_start = coordinate
                encounter_region_preview = Rect2i(coordinate, Vector2i.ONE) if coordinate.x >= 0 else Rect2i()
            elif encounter_region_drag_start.x >= 0:
                if coordinate.x >= 0:
                    encounter_region_preview = _encounter_rect_between(encounter_region_drag_start, coordinate)
                    encounter_region_drawn.emit(encounter_region_preview)
                    drawing_encounter_region = false
                encounter_region_drag_start = Vector2i(-1, -1)
                encounter_region_preview = Rect2i()
            queue_redraw()
            accept_event()
            return
        if event.pressed:
            grab_focus()
            _last_painted_coordinate = Vector2i(-1, -1)
            _apply_pointer(event.position)
        else:
            _last_painted_coordinate = Vector2i(-1, -1)
        accept_event()
        return
    if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
        if drawing_encounter_region:
            drawing_encounter_region = false
            encounter_region_preview = Rect2i()
            queue_redraw()
            accept_event()
            return
        _pick_value(event.position)
        accept_event()

func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
    if _panning:
        pan_offset += event.relative
        queue_redraw()
        view_transform_changed.emit()
        accept_event()
        return
    if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
        if drawing_encounter_region and encounter_region_drag_start.x >= 0:
            var coordinate := screen_to_coordinate(event.position)
            if coordinate.x >= 0:
                encounter_region_preview = _encounter_rect_between(encounter_region_drag_start, coordinate)
                queue_redraw()
            accept_event()
            return
        _apply_pointer(event.position)
        accept_event()

func _encounter_rect_between(first: Vector2i, last: Vector2i) -> Rect2i:
    var start := Vector2i(mini(first.x, last.x), mini(first.y, last.y))
    var end := Vector2i(maxi(first.x, last.x), maxi(first.y, last.y)) + Vector2i.ONE
    return Rect2i(start, end - start)

func _apply_pointer(screen_position: Vector2) -> void:
    var coordinate := screen_to_coordinate(screen_position)
    if coordinate.x < 0:
        return
    selected_coordinate = coordinate
    coordinate_selected.emit(coordinate)
    match tool_mode:
        ToolMode.SELECT:
            queue_redraw()
        ToolMode.PAINT:
            _request_paint(coordinate, brush_value)
        ToolMode.ERASE:
            _request_paint(coordinate, 0)
        ToolMode.EYEDROPPER:
            _pick_coordinate_value(coordinate)

func _request_paint(coordinate: Vector2i, value: int) -> void:
    if coordinate == _last_painted_coordinate:
        return
    _last_painted_coordinate = coordinate
    cell_edit_requested.emit(edit_layer, coordinate, value)

func _pick_value(screen_position: Vector2) -> void:
    var coordinate := screen_to_coordinate(screen_position)
    if coordinate.x >= 0:
        selected_coordinate = coordinate
        coordinate_selected.emit(coordinate)
        _pick_coordinate_value(coordinate)

func _pick_coordinate_value(coordinate: Vector2i) -> void:
    if document == null:
        return
    var value := document.get_cell_value(edit_layer, coordinate)
    brush_value = value
    value_picked.emit(value)
    queue_redraw()

func _zoom_at(screen_position: Vector2, requested_zoom: float) -> void:
    var old_zoom := zoom
    zoom = clampf(requested_zoom, MIN_ZOOM, MAX_ZOOM)
    if is_equal_approx(old_zoom, zoom):
        return
    var world_under_cursor := (screen_position - pan_offset) / old_zoom
    pan_offset = screen_position - world_under_cursor * zoom
    view_changed.emit(zoom)
    queue_redraw()
    view_transform_changed.emit()

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color("1a1d22"))
    if document == null or catalog == null or not document.is_valid():
        return
    var visible_world := Rect2(-pan_offset / zoom, size / zoom).grow(480.0)
    var visible_frame_coordinates := _get_visible_coordinate_bounds(visible_world, true)
    draw_set_transform(pan_offset, 0.0, Vector2(zoom, zoom))
    _draw_ground(visible_world, visible_frame_coordinates)
    _draw_depth_visuals(visible_world, visible_frame_coordinates)
    _draw_overlays(visible_world)
    _draw_frame_highlight(visible_world)
    _draw_entity_markers(visible_world)
    _draw_building_anchors(visible_world)
    _draw_selected_coordinate()
    _draw_encounter_regions()
    _draw_crop_preview()
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_crop_preview() -> void:
    if crop_preview.size.x <= 0 or crop_preview.size.y <= 0 or document == null or not document.is_valid():
        return
    var first := crop_preview.position
    var last := crop_preview.end - Vector2i.ONE
    if not document.is_valid_coordinate(first) or not document.is_valid_coordinate(last):
        return
    draw_polyline(_crop_preview_outline_points(crop_preview), Color("ffd34e"), 2.0 / zoom)

func _draw_encounter_regions() -> void:
    for index in range(encounter_regions.size()):
        var region := encounter_regions[index]
        var rect := Rect2i(int(region["x"]), int(region["y"]), int(region["width"]), int(region["height"]))
        var outline := _crop_preview_outline_points(rect)
        var color := Color("35d978") if not bool(region["enabled"]) else Color("ff9f43")
        draw_colored_polygon(outline.slice(0, 4), Color(color, 0.16))
        draw_polyline(outline, Color("ffffff") if index == selected_encounter_region_index else color, 2.0 / zoom)
    if encounter_region_preview.has_area():
        var preview_outline := _crop_preview_outline_points(encounter_region_preview)
        draw_polyline(preview_outline, Color("ffe34e"), 2.0 / zoom)

func _crop_preview_outline_points(rect: Rect2i) -> PackedVector2Array:
    var first := rect.position
    var last := rect.end - Vector2i.ONE
    # 四角取保留区域外侧格子的边界, 两组边分别平行于地图X轴和Y轴.
    return PackedVector2Array([
        document.map_anchor(Vector2i(first.x, first.y)) + Vector2(-TILE_HALF_SIZE.x, 0),
        document.map_anchor(Vector2i(last.x, first.y)) + Vector2(0, -TILE_HALF_SIZE.y),
        document.map_anchor(Vector2i(last.x, last.y)) + Vector2(TILE_HALF_SIZE.x, 0),
        document.map_anchor(Vector2i(first.x, last.y)) + Vector2(0, TILE_HALF_SIZE.y),
        document.map_anchor(Vector2i(first.x, first.y)) + Vector2(-TILE_HALF_SIZE.x, 0),
    ])

# 原版先绘制地面, 再绘制地图物件, 最后按逆序绘制同优先级的动态实体.
func _draw_ground(visible_world: Rect2, coordinate_bounds: Rect2i) -> void:
    if not show_ground or not coordinate_bounds.has_area():
        return
    var minimum_depth := coordinate_bounds.position.y - (coordinate_bounds.end.x - 1)
    var maximum_depth := coordinate_bounds.end.y - 1 - coordinate_bounds.position.x
    for depth in range(minimum_depth, maximum_depth + 1):
        var minimum_x := maxi(coordinate_bounds.position.x, coordinate_bounds.position.y - depth)
        var maximum_x := mini(coordinate_bounds.end.x - 1, coordinate_bounds.end.y - 1 - depth)
        for map_x in range(minimum_x, maximum_x + 1):
            var map_y := map_x + depth
            var cell_index := map_y * document.width + map_x
            _draw_frame(document.ground_frame_ids[cell_index], document.map_anchor(Vector2i(map_x, map_y)), visible_world)

func _draw_depth_visuals(visible_world: Rect2, coordinate_bounds: Rect2i) -> void:
    if show_buildings and coordinate_bounds.has_area():
        var minimum_depth := coordinate_bounds.position.y - (coordinate_bounds.end.x - 1)
        var maximum_depth := coordinate_bounds.end.y - 1 - coordinate_bounds.position.x
        for depth in range(minimum_depth, maximum_depth + 1):
            var minimum_x := maxi(coordinate_bounds.position.x, coordinate_bounds.position.y - depth)
            var maximum_x := mini(coordinate_bounds.end.x - 1, coordinate_bounds.end.y - 1 - depth)
            for map_x in range(minimum_x, maximum_x + 1):
                var map_y := map_x + depth
                var coordinate := Vector2i(map_x, map_y)
                _draw_frame(
                    document.building_frame_ids[map_y * document.width + map_x],
                    document.map_anchor(coordinate),
                    visible_world
                )
    if show_interactives:
        _draw_visible_entity_group(&"interactives", visible_world)
    if show_npcs:
        _draw_visible_entity_group(&"npcs", visible_world)

func _draw_visible_entity_group(group: StringName, visible_world: Rect2) -> void:
    var entities := document.get_entities(group)
    for entity_index in range(entities.size() - 1, -1, -1):
        var entity := entities[entity_index] as Dictionary
        var raw_visual = entity.get("visual", {})
        if group == &"npcs" and raw_visual is Dictionary and str((raw_visual as Dictionary).get("type", "")) in ["pet", "character"]:
            var npc_coordinate := Vector2i(int(entity.get("x", -1)), int(entity.get("y", -1)))
            if document.is_valid_coordinate(npc_coordinate):
                _draw_resource_npc(raw_visual as Dictionary, document.map_anchor(npc_coordinate), visible_world, 0.45 if not bool(entity.get("published", true)) else 1.0)
            continue
        var frame_id := _entity_preview_frame_id(entity)
        if frame_id > 0:
            var coordinate := Vector2i(int(entity.get("x", -1)), int(entity.get("y", -1)))
            if document.is_valid_coordinate(coordinate):
                _draw_frame(frame_id, document.map_anchor(coordinate), visible_world, 0.45 if group == &"npcs" and not bool(entity.get("published", true)) else 1.0)

func _draw_resource_npc(visual: Dictionary, anchor: Vector2, visible_world: Rect2, alpha: float) -> void:
    var resolved := SaMapNpcResourceV2.resolve(visual)
    if resolved.has("error"):
        _draw_missing_resource(anchor)
        return
    var ids := resolved["frames"] as Array
    var frame := (resolved["frame_by_id"] as Dictionary)[int(ids[0])] as TexturePackerFrame
    var region := frame.region
    var target_rect := Rect2(anchor - frame.anchor_position, region.size)
    if target_rect.intersects(visible_world):
        draw_texture_rect_region(resolved["atlas"] as Texture2D, target_rect, region, Color(1, 1, 1, alpha))

func _entity_preview_frame_id(entity: Dictionary) -> int:
    var raw_visual = entity.get("visual")
    if raw_visual is not Dictionary:
        return 0
    var visual := raw_visual as Dictionary
    var visual_type := str(visual.get("type", ""))
    if visual_type == "static":
        return int(visual.get("frame_id", 0))
    if visual_type != "animation_set":
        return 0
    var raw_actions = visual.get("actions")
    var action_index := int(visual.get("default_action_index", -1))
    if raw_actions is not Array or action_index < 0 or action_index >= raw_actions.size() or raw_actions[action_index] is not Dictionary:
        return 0
    var raw_frames = (raw_actions[action_index] as Dictionary).get("frames")
    return int(raw_frames[0]) if raw_frames is Array and not raw_frames.is_empty() else 0

func _draw_frame(frame_id: int, anchor: Vector2, visible_world: Rect2, alpha: float = 1.0) -> void:
    if frame_id <= 0:
        return
    var metadata := catalog.get_frame(frame_id, false)
    if metadata.is_empty():
        _draw_missing_resource(anchor)
        return
    var region := metadata["region"] as Rect2
    var target_rect := Rect2(anchor + (metadata["top_left_from_anchor"] as Vector2), region.size)
    if not target_rect.intersects(visible_world):
        return
    var frame := catalog.get_frame(frame_id, true)
    if frame.is_empty():
        _draw_missing_resource(anchor)
        return
    draw_texture_rect_region(frame["texture"] as Texture2D, target_rect, region, Color(1, 1, 1, alpha))

func _draw_missing_resource(anchor: Vector2) -> void:
    var points := PackedVector2Array([
        anchor + Vector2(0, -8),
        anchor + Vector2(8, 0),
        anchor + Vector2(0, 8),
        anchor + Vector2(-8, 0),
        anchor + Vector2(0, -8),
    ])
    draw_polyline(points, Color("ff4f64"), 2.0 / zoom)

func _draw_overlays(visible_world: Rect2) -> void:
    if not show_grid and not show_behavior and not show_blocked:
        return
    var coordinate_bounds := _get_visible_coordinate_bounds(visible_world, false)
    for map_y in range(coordinate_bounds.position.y, coordinate_bounds.end.y):
        for map_x in range(coordinate_bounds.position.x, coordinate_bounds.end.x):
            var coordinate := Vector2i(map_x, map_y)
            var anchor := document.map_anchor(coordinate)
            if not visible_world.has_point(anchor):
                continue
            var diamond := _diamond(anchor)
            var cell_index := map_y * document.width + map_x
            if show_blocked:
                var blocked := (document.blocked_bits[cell_index >> 3] & (1 << (cell_index & 7))) != 0
                draw_colored_polygon(diamond, Color(0.95, 0.15, 0.12, 0.28) if blocked else Color(0.15, 0.85, 0.3, 0.17))
            if show_behavior:
                var behavior := int(document.behavior_layer[cell_index])
                if behavior != 0:
                    draw_colored_polygon(diamond, _behavior_color(behavior))
            if show_grid:
                var closed_diamond := diamond.duplicate()
                closed_diamond.append(diamond[0])
                draw_polyline(closed_diamond, Color(1, 1, 1, 0.16), 1.0 / zoom)

func _draw_frame_highlight(visible_world: Rect2) -> void:
    var coordinates := _get_visible_frame_highlight_coordinates(visible_world)
    if coordinates.is_empty():
        return
    var fill_color := GROUND_HIGHLIGHT_FILL if frame_highlight_layer == MakeMapDocumentV2.Layer.GROUND else BUILDING_HIGHLIGHT_FILL
    var outline_color := GROUND_HIGHLIGHT_OUTLINE if frame_highlight_layer == MakeMapDocumentV2.Layer.GROUND else BUILDING_HIGHLIGHT_OUTLINE
    for coordinate in coordinates:
        var diamond := _diamond(document.map_anchor(coordinate))
        draw_colored_polygon(diamond, fill_color)
        diamond.append(diamond[0])
        draw_polyline(diamond, outline_color, 3.0 / zoom, true)

# 资源高亮只检查当前可见格, 不在选择 frame_id 时扫描整张大地图.
func _get_visible_frame_highlight_coordinates(visible_world: Rect2) -> Array[Vector2i]:
    var result: Array[Vector2i] = []
    if document == null or not document.is_valid() or frame_highlight_id <= 0 or not visible_world.has_area():
        return result
    var frame_ids: PackedInt32Array
    match frame_highlight_layer:
        MakeMapDocumentV2.Layer.GROUND:
            frame_ids = document.ground_frame_ids
        MakeMapDocumentV2.Layer.BUILDING:
            frame_ids = document.building_frame_ids
        _:
            return result
    var coordinate_bounds := _get_visible_coordinate_bounds(visible_world, false)
    var anchor_bounds := visible_world.grow(maxf(TILE_HALF_SIZE.x, TILE_HALF_SIZE.y))
    for map_y in range(coordinate_bounds.position.y, coordinate_bounds.end.y):
        for map_x in range(coordinate_bounds.position.x, coordinate_bounds.end.x):
            var coordinate := Vector2i(map_x, map_y)
            if frame_ids[map_y * document.width + map_x] == frame_highlight_id and anchor_bounds.has_point(document.map_anchor(coordinate)):
                result.append(coordinate)
    return result

func _draw_entity_markers(visible_world: Rect2) -> void:
    if show_warps:
        _draw_entity_group_markers(&"warps", Color("3da5ff"), visible_world, 10.0)
    if show_npcs:
        _draw_entity_group_markers(&"npcs", Color("ffd34e"), visible_world, 8.0)
    if show_interactives:
        _draw_entity_group_markers(&"interactives", Color("d77dff"), visible_world, 7.0)

func _draw_entity_group_markers(group: StringName, color: Color, visible_world: Rect2, radius: float) -> void:
    for raw_entity in document.get_entities(group):
        var entity := raw_entity as Dictionary
        var marker_color := Color(color, 0.45) if group == &"npcs" and not bool(entity.get("published", true)) else color
        var coordinate := Vector2i(int(entity.get("x", -1)), int(entity.get("y", -1)))
        if not document.is_valid_coordinate(coordinate):
            continue
        var anchor := document.map_anchor(coordinate)
        if visible_world.has_point(anchor):
            draw_circle(anchor, radius / zoom, marker_color)
            draw_circle(anchor, maxi(2.0, radius * 0.35) / zoom, Color(Color("20242b"), marker_color.a))

func _draw_building_anchors(visible_world: Rect2) -> void:
    if not show_building_anchors:
        return
    for coordinate in _get_visible_building_anchor_coordinates(visible_world):
        var anchor := document.map_anchor(coordinate)
        draw_circle(anchor, 6.0 / zoom, BUILDING_ANCHOR_OUTLINE_COLOR)
        draw_circle(anchor, 4.0 / zoom, BUILDING_ANCHOR_COLOR)

# 锚点层只扫描当前视口内的建筑格, 避免在大地图缩放或平移时遍历整张地图.
func _get_visible_building_anchor_coordinates(visible_world: Rect2) -> Array[Vector2i]:
    var result: Array[Vector2i] = []
    if document == null or not document.is_valid() or not visible_world.has_area():
        return result
    var coordinate_bounds := _get_visible_coordinate_bounds(visible_world, false)
    for map_y in range(coordinate_bounds.position.y, coordinate_bounds.end.y):
        for map_x in range(coordinate_bounds.position.x, coordinate_bounds.end.x):
            var coordinate := Vector2i(map_x, map_y)
            if document.building_frame_ids[map_y * document.width + map_x] > 0 and visible_world.has_point(document.map_anchor(coordinate)):
                result.append(coordinate)
    return result

func _draw_selected_coordinate() -> void:
    if document == null or not document.is_valid_coordinate(selected_coordinate):
        return
    var diamond := _diamond(document.map_anchor(selected_coordinate))
    diamond.append(diamond[0])
    draw_polyline(diamond, Color.WHITE, 2.0 / zoom)

func _diamond(anchor: Vector2) -> PackedVector2Array:
    return PackedVector2Array([
        anchor + Vector2(0, -TILE_HALF_SIZE.y),
        anchor + Vector2(TILE_HALF_SIZE.x, 0),
        anchor + Vector2(0, TILE_HALF_SIZE.y),
        anchor + Vector2(-TILE_HALF_SIZE.x, 0),
    ])

func _behavior_color(behavior: int) -> Color:
    var low_value := behavior & 0x0FFF
    match low_value:
        1:
            return Color(0.95, 0.12, 0.12, 0.42)
        2, 3:
            return Color(0.1, 0.55, 1.0, 0.42)
        5, 6, 7:
            return Color(1.0, 0.5, 0.08, 0.48)
        _:
            return Color(0.8, 0.25, 0.9, 0.35)

# 等距变换是线性的. 先把世界矩形四角反算到地图坐标, 再取其轴对齐包围盒,
# 可以只访问视口附近格子, 同时让后续逐帧矩形相交检查继续负责最终可见性判定.
func _get_visible_coordinate_bounds(visible_world: Rect2, include_frame_extents: bool) -> Rect2i:
    if document == null or not document.is_valid() or not visible_world.has_area():
        return Rect2i()
    var anchor_world := visible_world
    if include_frame_extents:
        var minimum_anchor := visible_world.position - _frame_bounds_from_anchor.end
        var maximum_anchor := visible_world.end - _frame_bounds_from_anchor.position
        anchor_world = Rect2(minimum_anchor, maximum_anchor - minimum_anchor)
    var world_corners := PackedVector2Array([
        anchor_world.position,
        Vector2(anchor_world.end.x, anchor_world.position.y),
        anchor_world.end,
        Vector2(anchor_world.position.x, anchor_world.end.y),
    ])
    var minimum_map := Vector2(INF, INF)
    var maximum_map := Vector2(-INF, -INF)
    for world_position in world_corners:
        var map_position := _world_to_map_position(world_position)
        minimum_map.x = minf(minimum_map.x, map_position.x)
        minimum_map.y = minf(minimum_map.y, map_position.y)
        maximum_map.x = maxf(maximum_map.x, map_position.x)
        maximum_map.y = maxf(maximum_map.y, map_position.y)
    var minimum_x := maxi(0, floori(minimum_map.x))
    var minimum_y := maxi(0, floori(minimum_map.y))
    var maximum_x := mini(document.width - 1, ceili(maximum_map.x))
    var maximum_y := mini(document.height - 1, ceili(maximum_map.y))
    if maximum_x < minimum_x or maximum_y < minimum_y:
        return Rect2i()
    return Rect2i(
        Vector2i(minimum_x, minimum_y),
        Vector2i(maximum_x - minimum_x + 1, maximum_y - minimum_y + 1)
    )

func _world_to_map_position(world_position: Vector2) -> Vector2:
    var coordinate_sum := world_position.x / TILE_HALF_SIZE.x
    var coordinate_difference := world_position.y / TILE_HALF_SIZE.y
    return Vector2(
        (coordinate_sum - coordinate_difference) * 0.5,
        (coordinate_sum + coordinate_difference) * 0.5
    )

# 候选锚点范围使用整个 frame 目录的最大相对矩形. 即使用户把任意已登记 frame
# 画到当前地图, 大尺寸或负 offset 素材也不会因为坐标裁剪而在视口边缘突然消失.
func _rebuild_frame_bounds() -> void:
    _frame_bounds_from_anchor = MISSING_RESOURCE_BOUNDS
    _catalog_frame_count = 0 if catalog == null else catalog.frame_by_id.size()
    if catalog == null or not catalog.frame_bounds_from_anchor.has_area():
        return
    _frame_bounds_from_anchor = _frame_bounds_from_anchor.merge(catalog.frame_bounds_from_anchor)

func _on_catalog_changed() -> void:
    _rebuild_frame_bounds()
    queue_redraw()

func _on_resized() -> void:
    queue_redraw()
