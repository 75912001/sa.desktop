@tool
class_name MakeMapCanvas
extends Control

signal cell_edit_requested(layer: int, coordinate: Vector2i, value: int)
signal coordinate_selected(coordinate: Vector2i)
signal value_picked(value: int)
signal view_changed(zoom: float)

enum ToolMode {
    SELECT,
    PAINT,
    ERASE,
    EYEDROPPER,
}

const TILE_HALF_SIZE := Vector2(32.0, 24.0)
const MIN_ZOOM := 0.15
const MAX_ZOOM := 4.0

var document: MakeMapDocument
var catalog: MakeMapResourceCatalog
var tool_mode := ToolMode.SELECT
var edit_layer := MakeMapDocument.Layer.GROUND
var brush_value := 0
var selected_coordinate := Vector2i.ZERO
var zoom := 1.0
var pan_offset := Vector2.ZERO
var show_ground := true
var show_objects := true
var show_behavior := false
var show_walkability := false
var show_warps := true
var show_npcs := true
var show_interactives := true
var show_grid := false
var _panning := false
var _last_painted_coordinate := Vector2i(-1, -1)

func _ready() -> void:
    clip_contents = true
    mouse_filter = Control.MOUSE_FILTER_STOP
    focus_mode = Control.FOCUS_ALL
    resized.connect(_on_resized)

func set_document(new_document: MakeMapDocument) -> void:
    if document != null and document.changed.is_connected(queue_redraw):
        document.changed.disconnect(queue_redraw)
    document = new_document
    if document != null:
        document.changed.connect(queue_redraw)
        selected_coordinate = Vector2i(document.width / 2, document.height / 2)
        call_deferred("center_on", selected_coordinate)
    queue_redraw()

func set_catalog(new_catalog: MakeMapResourceCatalog) -> void:
    if catalog != null and catalog.catalog_changed.is_connected(queue_redraw):
        catalog.catalog_changed.disconnect(queue_redraw)
    catalog = new_catalog
    if catalog != null:
        catalog.catalog_changed.connect(queue_redraw)
    queue_redraw()

func center_on(coordinate: Vector2i) -> void:
    if document == null or not document.is_valid_coordinate(coordinate):
        return
    pan_offset = size * 0.5 - document.map_anchor(coordinate) * zoom
    queue_redraw()

func set_layer_visibility(layer_name: StringName, visible: bool) -> void:
    match layer_name:
        &"ground":
            show_ground = visible
        &"objects":
            show_objects = visible
        &"behavior":
            show_behavior = visible
        &"walkability":
            show_walkability = visible
        &"warps":
            show_warps = visible
        &"npcs":
            show_npcs = visible
        &"interactives":
            show_interactives = visible
        &"grid":
            show_grid = visible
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
    if event is InputEventMouseButton:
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
        if event.pressed:
            grab_focus()
            _last_painted_coordinate = Vector2i(-1, -1)
            _apply_pointer(event.position)
        else:
            _last_painted_coordinate = Vector2i(-1, -1)
        accept_event()
        return
    if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
        _pick_value(event.position)
        accept_event()

func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
    if _panning:
        pan_offset += event.relative
        queue_redraw()
        accept_event()
        return
    if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
        _apply_pointer(event.position)
        accept_event()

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
            var erase_value := MakeMapDocument.WALKABILITY_INHERIT if edit_layer == MakeMapDocument.Layer.WALKABILITY else 0
            _request_paint(coordinate, erase_value)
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

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color("1a1d22"))
    if document == null or catalog == null or not document.is_valid():
        return
    var visible_world := Rect2(-pan_offset / zoom, size / zoom).grow(160.0)
    draw_set_transform(pan_offset, 0.0, Vector2(zoom, zoom))
    _draw_map_resources(visible_world)
    _draw_overlays(visible_world)
    _draw_entities(visible_world)
    _draw_selected_coordinate()
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_map_resources(visible_world: Rect2) -> void:
    for depth in range(-(document.width - 1), document.height):
        var minimum_x := maxi(0, -depth)
        var maximum_x := mini(document.width - 1, document.height - 1 - depth)
        for map_x in range(minimum_x, maximum_x + 1):
            var map_y := map_x + depth
            var coordinate := Vector2i(map_x, map_y)
            var cell_index := map_y * document.width + map_x
            var anchor := document.map_anchor(coordinate)
            if show_ground:
                _draw_image_number(document.ground_layer[cell_index], anchor, visible_world)
            if show_objects:
                _draw_image_number(document.object_layer[cell_index], anchor, visible_world)

func _draw_image_number(image_number: int, anchor: Vector2, visible_world: Rect2) -> void:
    if image_number < 100 or not catalog.image_metadata.has(image_number):
        return
    var metadata := catalog.image_metadata[image_number] as Dictionary
    var target_rect := Rect2(
        anchor + Vector2(float(metadata["offset_x"]), float(metadata["offset_y"])),
        Vector2(float(metadata["width"]), float(metadata["height"]))
    )
    if not target_rect.intersects(visible_world):
        return
    var frame := catalog.get_frame(image_number)
    if frame.is_empty():
        _draw_missing_resource(anchor)
        return
    draw_texture(frame["texture"] as Texture2D, anchor + (frame["offset"] as Vector2))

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
    if not show_grid and not show_behavior and not show_walkability:
        return
    for map_y in range(document.height):
        for map_x in range(document.width):
            var coordinate := Vector2i(map_x, map_y)
            var anchor := document.map_anchor(coordinate)
            if not visible_world.has_point(anchor):
                continue
            var diamond := _diamond(anchor)
            var cell_index := map_y * document.width + map_x
            if show_walkability:
                var state := int(document.walkability_overrides[cell_index])
                if state == MakeMapDocument.WALKABILITY_INHERIT:
                    state = catalog.get_original_walkability(document.ground_layer[cell_index], document.object_layer[cell_index])
                var color := Color(0.15, 0.85, 0.3, 0.17) if state == MakeMapDocument.WALKABILITY_WALKABLE else Color(0.95, 0.15, 0.12, 0.28)
                draw_colored_polygon(diamond, color)
            if show_behavior:
                var behavior := int(document.behavior_layer[cell_index]) & 0x0fff
                if behavior != 0:
                    draw_colored_polygon(diamond, _behavior_color(behavior))
            if show_grid:
                var closed_diamond := diamond.duplicate()
                closed_diamond.append(diamond[0])
                draw_polyline(closed_diamond, Color(1, 1, 1, 0.16), 1.0 / zoom)

func _draw_entities(visible_world: Rect2) -> void:
    if show_warps:
        _draw_entity_type(&"warps", Color("3da5ff"), visible_world, 10.0)
    if show_npcs:
        _draw_entity_type(&"npcs", Color("ffd34e"), visible_world, 8.0)
    if show_interactives:
        _draw_entity_type(&"interactives", Color("d77dff"), visible_world, 7.0)

func _draw_entity_type(entity_type: StringName, color: Color, visible_world: Rect2, radius: float) -> void:
    for raw_entity in document.get_entities(entity_type):
        if raw_entity is not Dictionary:
            continue
        var entity := raw_entity as Dictionary
        var coordinate := Vector2i(int(entity.get("x", -1)), int(entity.get("y", -1)))
        if not document.is_valid_coordinate(coordinate):
            continue
        var anchor := document.map_anchor(coordinate)
        if visible_world.has_point(anchor):
            if entity_type == &"npcs":
                _draw_npc_graphic(entity, anchor)
            draw_circle(anchor, radius / zoom, color)
            draw_circle(anchor, maxi(2.0, radius * 0.35) / zoom, Color("20242b"))

func _draw_npc_graphic(entity: Dictionary, anchor: Vector2) -> void:
    var frame := catalog.get_npc_frame(int(entity.get("graphic_name", 0)))
    if frame.is_empty():
        return
    var region := frame["region"] as Rect2
    var target := Rect2(anchor + (frame["top_left_from_anchor"] as Vector2), region.size)
    draw_texture_rect_region(frame["texture"] as Texture2D, target, region)

func _draw_selected_coordinate() -> void:
    if not document.is_valid_coordinate(selected_coordinate):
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
    match behavior:
        1:
            return Color(0.95, 0.12, 0.12, 0.42)
        2, 3:
            return Color(0.1, 0.55, 1.0, 0.42)
        5, 6, 7:
            return Color(1.0, 0.5, 0.08, 0.48)
        _:
            return Color(0.8, 0.25, 0.9, 0.35)

func _on_resized() -> void:
    queue_redraw()
