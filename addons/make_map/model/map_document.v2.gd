@tool
class_name MakeMapDocumentV2
extends RefCounted

const Proto := preload("res://proto/sa.pb.gd")

signal changed
signal dirty_changed(dirty: bool)
signal cell_value_changed(layer: int, coordinate: Vector2i, old_value: int, new_value: int)

enum Layer {
    GROUND,
    BUILDING,
    BEHAVIOR,
    BLOCKED,
}

const TILE_HALF_SIZE := Vector2i(32, 24)
const ENTITY_GROUPS := [&"npcs", &"warps", &"interactives"]

var map_id := 0
var display_name := ""
var width := 0
var height := 0
var default_position := Vector2i.ZERO
var bgm_markers: Array = []
var ground_frame_ids := PackedInt32Array()
var building_frame_ids := PackedInt32Array()
var behavior_layer := PackedInt32Array()
var blocked_bits := PackedByteArray()
var entities: Dictionary = {
    &"npcs": [],
    &"warps": [],
    &"interactives": [],
}
var project_dir := ""
var last_error := ""
var _dirty := false
var _entities_by_cell: Dictionary = {}

func load_workspace_map(workspace: SaMapRuntimeV2, target_map_id: int) -> Error:
    if workspace == null or not workspace.has_map(target_map_id):
        return _fail("v2 地图工作区不存在地图: %d" % target_map_id, ERR_DOES_NOT_EXIST)
    return load_project(workspace.get_map_project_dir(target_map_id))

func load_project(path: String) -> Error:
    var project_path := path.path_join("map.project.yaml")
    var project := _load_yaml(project_path)
    if project.has("__error"):
        return _fail(str(project["__error"]), ERR_PARSE_ERROR)
    if str(project.get("format", "")) != "sa-map-project-v2":
        return _fail("地图工程格式不支持: %s" % project_path, ERR_INVALID_DATA)
    var expected_map_id := int(project.get("map_id", 0))
    var source_name := str(project.get("map_source", "map.source.bin")).get_file()
    var binary := SaMapBinaryV2.read_file(path.path_join(source_name), expected_map_id)
    if binary.has("error"):
        return _fail(str(binary["error"]), ERR_INVALID_DATA)
    map_id = expected_map_id
    display_name = str(project.get("display_name", str(map_id)))
    width = int(binary["width"])
    height = int(binary["height"])
    if int(project.get("width", 0)) != width or int(project.get("height", 0)) != height:
        return _fail("地图工程清单与二进制尺寸不一致: %s" % path, ERR_INVALID_DATA)
    ground_frame_ids = (binary["ground_frame_ids"] as PackedInt32Array).duplicate()
    building_frame_ids = (binary["building_frame_ids"] as PackedInt32Array).duplicate()
    behavior_layer = (binary["behavior_layer"] as PackedInt32Array).duplicate()
    blocked_bits = (binary["blocked_bits"] as PackedByteArray).duplicate()
    var raw_default = project.get("default_position", [width / 2, height / 2])
    if raw_default is not Array or raw_default.size() != 2:
        return _fail("地图工程默认坐标非法: %s" % path, ERR_INVALID_DATA)
    default_position = Vector2i(int(raw_default[0]), int(raw_default[1]))
    if not is_valid_coordinate(default_position):
        return _fail("地图工程默认坐标越界: %s" % path, ERR_INVALID_DATA)
    var bgm_error := _load_bgm_markers(project.get("bgm_markers", []), path)
    if bgm_error != OK:
        return bgm_error
    var entity_name := str(project.get("entities", "map.entity.yaml")).get_file()
    var error := _load_entity_yaml(path.path_join(entity_name))
    if error != OK:
        return error
    project_dir = path
    _rebuild_entity_index()
    mark_clean()
    last_error = ""
    changed.emit()
    return OK

func create_empty(
    new_map_id: int,
    new_display_name: String,
    new_width: int,
    new_height: int,
    default_ground_frame_id: int = 0
) -> Error:
    if new_map_id <= 0 or new_width <= 0 or new_height <= 0 or default_ground_frame_id < 0:
        return _fail("新地图 ID、尺寸或默认 frame_id 非法.", ERR_INVALID_PARAMETER)
    map_id = new_map_id
    display_name = new_display_name
    width = new_width
    height = new_height
    default_position = Vector2i(width / 2, height / 2)
    var cell_count := width * height
    ground_frame_ids.resize(cell_count)
    ground_frame_ids.fill(default_ground_frame_id)
    building_frame_ids.resize(cell_count)
    building_frame_ids.fill(0)
    behavior_layer.resize(cell_count)
    behavior_layer.fill(0)
    blocked_bits.resize((cell_count + 7) >> 3)
    blocked_bits.fill(0)
    entities = {&"npcs": [], &"warps": [], &"interactives": []}
    bgm_markers = []
    project_dir = ""
    _rebuild_entity_index()
    _mark_dirty()
    last_error = ""
    changed.emit()
    return OK

func set_display_name(value: String) -> Error:
    var normalized := value.strip_edges()
    if not is_valid() or normalized.is_empty():
        return _fail("地图名称不能为空.", ERR_INVALID_PARAMETER)
    if display_name == normalized:
        return OK
    display_name = normalized
    _mark_dirty()
    changed.emit()
    return OK

func is_valid() -> bool:
    var cell_count := width * height
    return map_id > 0 and width > 0 and height > 0 \
        and ground_frame_ids.size() == cell_count \
        and building_frame_ids.size() == cell_count \
        and behavior_layer.size() == cell_count \
        and blocked_bits.size() == ((cell_count + 7) >> 3)

func is_valid_coordinate(coordinate: Vector2i) -> bool:
    return coordinate.x >= 0 and coordinate.x < width and coordinate.y >= 0 and coordinate.y < height

# 裁剪只改变当前地图的坐标原点. 构造快照时先检查所有必须保留的内容,
# 确认合法后才交给编辑器撤销栈应用, 避免部分裁剪留下越界实体.
func geometry_snapshot() -> Dictionary:
    return {
        "width": width, "height": height, "default_position": default_position,
        "ground": ground_frame_ids.duplicate(), "building": building_frame_ids.duplicate(),
        "behavior": behavior_layer.duplicate(), "blocked": blocked_bits.duplicate(),
        "entities": entities.duplicate(true), "bgm_markers": bgm_markers.duplicate(true),
    }

func suggested_crop_rect() -> Rect2i:
    assert(is_valid(), "无效地图不能计算裁剪建议范围.")
    var minimum := default_position
    var maximum := default_position
    for y in range(height):
        for x in range(width):
            var index := y * width + x
            if ground_frame_ids[index] != 0 or building_frame_ids[index] != 0:
                minimum = minimum.min(Vector2i(x, y))
                maximum = maximum.max(Vector2i(x, y))
    for group in ENTITY_GROUPS:
        for raw_entity in get_entities(group):
            var entity := raw_entity as Dictionary
            var position := Vector2i(int(entity["x"]), int(entity["y"]))
            minimum = minimum.min(position)
            maximum = maximum.max(position)
            if group == &"warps":
                for raw_destination in entity.get("destinations", []) as Array:
                    var target := (raw_destination as Dictionary).get("target", {}) as Dictionary
                    if int(target.get("map_id", 0)) == map_id:
                        position = Vector2i(int(target.get("x", -1)), int(target.get("y", -1)))
                        minimum = minimum.min(position)
                        maximum = maximum.max(position)
    for marker in bgm_markers:
        var position := Vector2i(int(marker[1]), int(marker[2]))
        minimum = minimum.min(position)
        maximum = maximum.max(position)
    minimum = (minimum - Vector2i.ONE).max(Vector2i.ZERO)
    maximum = (maximum + Vector2i.ONE).min(Vector2i(width - 1, height - 1))
    return Rect2i(minimum, maximum - minimum + Vector2i.ONE)

func build_cropped_geometry(rect: Rect2i) -> Dictionary:
    if not is_valid() or rect.size.x <= 0 or rect.size.y <= 0 or rect.position.x < 0 or rect.position.y < 0 or rect.end.x > width or rect.end.y > height:
        return {"error": "裁剪范围必须位于当前地图内且宽高大于 0."}
    if rect.position == Vector2i.ZERO and rect.size == Vector2i(width, height):
        return {"error": "裁剪范围与当前地图相同."}
    if not rect.has_point(default_position):
        return {"error": "裁剪范围不能排除默认出生格 %s." % str(default_position)}
    for group in ENTITY_GROUPS:
        for raw_entity in get_entities(group):
            var entity := raw_entity as Dictionary
            if not rect.has_point(Vector2i(int(entity["x"]), int(entity["y"]))):
                return {"error": "裁剪范围不能排除%s #%d." % [str(group), int(entity["id"])]}
    for marker in bgm_markers:
        if not rect.has_point(Vector2i(int(marker[1]), int(marker[2]))):
            return {"error": "裁剪范围不能排除 BGM 标记 %s." % str(marker)}
    for y in range(height):
        for x in range(width):
            if rect.has_point(Vector2i(x, y)):
                continue
            var index := y * width + x
            if ground_frame_ids[index] != 0 or building_frame_ids[index] != 0:
                return {"error": "裁剪范围不能排除有地面或建筑的格子 (%d,%d)." % [x, y]}

    var count := rect.size.x * rect.size.y
    var next_ground := PackedInt32Array()
    var next_building := PackedInt32Array()
    var next_behavior := PackedInt32Array()
    var next_blocked := PackedByteArray()
    next_ground.resize(count)
    next_building.resize(count)
    next_behavior.resize(count)
    next_blocked.resize((count + 7) >> 3)
    next_blocked.fill(0)
    for y in range(rect.size.y):
        for x in range(rect.size.x):
            var old_index := (rect.position.y + y) * width + rect.position.x + x
            var new_index := y * rect.size.x + x
            next_ground[new_index] = ground_frame_ids[old_index]
            next_building[new_index] = building_frame_ids[old_index]
            next_behavior[new_index] = behavior_layer[old_index]
            if (blocked_bits[old_index >> 3] & (1 << (old_index & 7))) != 0:
                next_blocked[new_index >> 3] |= 1 << (new_index & 7)
    var next_entities := entities.duplicate(true)
    for group in ENTITY_GROUPS:
        for raw_entity in next_entities[group] as Array:
            var entity := raw_entity as Dictionary
            entity["x"] = int(entity["x"]) - rect.position.x
            entity["y"] = int(entity["y"]) - rect.position.y
            if group == &"warps":
                for raw_destination in entity.get("destinations", []) as Array:
                    var target := (raw_destination as Dictionary).get("target", {}) as Dictionary
                    if int(target.get("map_id", 0)) == map_id:
                        var destination := Vector2i(int(target.get("x", -1)), int(target.get("y", -1)))
                        if not rect.has_point(destination):
                            return {"error": "同地图传送落点 %s 在裁剪范围外." % str(destination)}
                        target["x"] = destination.x - rect.position.x
                        target["y"] = destination.y - rect.position.y
    var next_markers := bgm_markers.duplicate(true)
    for marker in next_markers:
        marker[1] = int(marker[1]) - rect.position.x
        marker[2] = int(marker[2]) - rect.position.y
    return {
        "width": rect.size.x, "height": rect.size.y,
        "default_position": default_position - rect.position,
        "ground": next_ground, "building": next_building, "behavior": next_behavior,
        "blocked": next_blocked, "entities": next_entities, "bgm_markers": next_markers,
    }

func apply_geometry(snapshot: Dictionary) -> void:
    width = int(snapshot["width"])
    height = int(snapshot["height"])
    default_position = snapshot["default_position"] as Vector2i
    ground_frame_ids = (snapshot["ground"] as PackedInt32Array).duplicate()
    building_frame_ids = (snapshot["building"] as PackedInt32Array).duplicate()
    behavior_layer = (snapshot["behavior"] as PackedInt32Array).duplicate()
    blocked_bits = (snapshot["blocked"] as PackedByteArray).duplicate()
    entities = (snapshot["entities"] as Dictionary).duplicate(true)
    bgm_markers = (snapshot["bgm_markers"] as Array).duplicate(true)
    _rebuild_entity_index()
    _mark_dirty()
    changed.emit()

func map_anchor(coordinate: Vector2i) -> Vector2:
    assert(is_valid_coordinate(coordinate), "v2 编辑器地图坐标越界: %s" % str(coordinate))
    return Vector2(
        float(coordinate.x + coordinate.y) * float(TILE_HALF_SIZE.x),
        float(coordinate.y - coordinate.x) * float(TILE_HALF_SIZE.y)
    )

func get_cell_value(layer: int, coordinate: Vector2i) -> int:
    assert(is_valid_coordinate(coordinate), "v2 编辑器地图坐标越界: %s" % str(coordinate))
    var cell_index := coordinate.y * width + coordinate.x
    match layer:
        Layer.GROUND:
            return ground_frame_ids[cell_index]
        Layer.BUILDING:
            return building_frame_ids[cell_index]
        Layer.BEHAVIOR:
            return behavior_layer[cell_index]
        Layer.BLOCKED:
            return 1 if (blocked_bits[cell_index >> 3] & (1 << (cell_index & 7))) != 0 else 0
    assert(false, "v2 编辑器地图层非法: %d" % layer)
    return 0

func set_cell_value(layer: int, coordinate: Vector2i, value: int) -> Error:
    if not is_valid_coordinate(coordinate):
        return _fail("地图坐标越界: %s" % str(coordinate), ERR_INVALID_PARAMETER)
    var old_value := get_cell_value(layer, coordinate)
    var cell_index := coordinate.y * width + coordinate.x
    match layer:
        Layer.GROUND:
            if value < 0:
                return _fail("地面 frame_id 不能为负数.", ERR_INVALID_PARAMETER)
            ground_frame_ids[cell_index] = value
        Layer.BUILDING:
            if value < 0:
                return _fail("建筑 frame_id 不能为负数.", ERR_INVALID_PARAMETER)
            building_frame_ids[cell_index] = value
        Layer.BEHAVIOR:
            if value < 0 or value > 0xFFFF:
                return _fail("behavior 必须在 uint16 范围内.", ERR_INVALID_PARAMETER)
            behavior_layer[cell_index] = value
        Layer.BLOCKED:
            if value != 0 and value != 1:
                return _fail("阻挡层只允许 0 或 1.", ERR_INVALID_PARAMETER)
            var byte_index := cell_index >> 3
            var mask := 1 << (cell_index & 7)
            if value == 1:
                blocked_bits[byte_index] |= mask
            else:
                blocked_bits[byte_index] &= 0xFF ^ mask
        _:
            return _fail("地图层非法: %d" % layer, ERR_INVALID_PARAMETER)
    _mark_dirty()
    last_error = ""
    cell_value_changed.emit(layer, coordinate, old_value, value)
    changed.emit()
    return OK

func get_entities(group: StringName) -> Array:
    assert(ENTITY_GROUPS.has(group), "v2 实体分组非法: %s" % group)
    return entities[group] as Array

func get_entities_at(group: StringName, coordinate: Vector2i) -> Array:
    assert(ENTITY_GROUPS.has(group), "v2 实体分组非法: %s" % group)
    return _entities_by_cell.get(group, {}).get(coordinate, []) as Array

func next_entity_id() -> int:
    var maximum_id := 0
    for group in ENTITY_GROUPS:
        for entity in get_entities(group):
            maximum_id = maxi(maximum_id, int((entity as Dictionary).get("id", 0)))
    return maximum_id + 1

func add_entity(group: StringName, entity: Dictionary) -> Error:
    var normalized := _normalize_integral_numbers(entity) as Dictionary
    var error := _validate_entity(group, normalized, 0)
    if error != OK:
        return error
    get_entities(group).append(normalized)
    _rebuild_entity_index()
    _mark_dirty()
    changed.emit()
    return OK

func update_entity(group: StringName, index: int, entity: Dictionary) -> Error:
    if not ENTITY_GROUPS.has(group) or index < 0 or index >= get_entities(group).size():
        return _fail("要修改的实体不存在.", ERR_INVALID_PARAMETER)
    var original_id := int((get_entities(group)[index] as Dictionary).get("id", 0))
    var normalized := _normalize_integral_numbers(entity) as Dictionary
    var error := _validate_entity(group, normalized, original_id)
    if error != OK:
        return error
    get_entities(group)[index] = normalized
    _rebuild_entity_index()
    _mark_dirty()
    changed.emit()
    return OK

func delete_entity(group: StringName, index: int) -> Error:
    if not ENTITY_GROUPS.has(group) or index < 0 or index >= get_entities(group).size():
        return _fail("要删除的实体不存在.", ERR_INVALID_PARAMETER)
    get_entities(group).remove_at(index)
    _rebuild_entity_index()
    _mark_dirty()
    changed.emit()
    return OK

func replace_entities(snapshot: Dictionary, mark_as_dirty: bool = true) -> Error:
    var seen_ids: Dictionary = {}
    var replacement: Dictionary = {&"npcs": [], &"warps": [], &"interactives": []}
    for group in ENTITY_GROUPS:
        var raw_items = snapshot.get(group, snapshot.get(str(group), []))
        if raw_items is not Array:
            return _fail("实体快照分组不是数组: %s" % group, ERR_INVALID_DATA)
        for raw_entity in raw_items as Array:
            if raw_entity is not Dictionary:
                return _fail("实体快照条目必须是对象: %s" % group, ERR_INVALID_DATA)
            var entity := _normalize_integral_numbers(raw_entity) as Dictionary
            var entity_id := int(entity.get("id", 0))
            var coordinate := Vector2i(int(entity.get("x", -1)), int(entity.get("y", -1)))
            if entity_id <= 0 or seen_ids.has(entity_id) or not is_valid_coordinate(coordinate):
                return _fail("实体快照包含重复 ID 或非法坐标: id=%d" % entity_id, ERR_INVALID_DATA)
            if group == &"npcs":
                var function_error := _validate_npc_function_options(entity)
                if function_error != OK:
                    return function_error
            seen_ids[entity_id] = true
            (replacement[group] as Array).append(entity)
    entities = replacement
    _rebuild_entity_index()
    if mark_as_dirty:
        _mark_dirty()
    changed.emit()
    return OK

func get_referenced_frame_ids() -> PackedInt32Array:
    var counts := _collect_frame_counts()
    var ids := counts.keys()
    ids.sort()
    var result := PackedInt32Array()
    for raw_frame_id in ids:
        result.append(int(raw_frame_id))
    return result

func build_frame_reference_data(catalog: MakeMapFrameCatalogV2) -> Dictionary:
    var counts := _collect_frame_counts()
    var ids := counts.keys()
    ids.sort()
    var references: Array[Dictionary] = []
    var pages: Dictionary = {}
    for raw_frame_id in ids:
        var frame_id := int(raw_frame_id)
        if catalog == null or not catalog.has_frame(frame_id):
            return {"error": "地图引用未登记 frame_id: %d" % frame_id}
        references.append({"frame_id": frame_id, "count": int(counts[frame_id])})
        pages[catalog.get_page_path(frame_id)] = true
    var required_pages := pages.keys()
    required_pages.sort()
    return {"references": references, "required_atlas_pages": required_pages}

func save_project() -> Error:
    if project_dir.is_empty():
        return _fail("当前地图还没有工程目录, 请先另存.", ERR_UNCONFIGURED)
    return save_project_as(project_dir)

func save_project_as(path: String) -> Error:
    if not is_valid():
        return _fail("地图数据结构非法, 不能保存.", ERR_INVALID_DATA)
    var absolute_path := ProjectSettings.globalize_path(path)
    var make_error := DirAccess.make_dir_recursive_absolute(absolute_path)
    if make_error != OK and make_error != ERR_ALREADY_EXISTS:
        return _fail("无法创建地图工程目录: %s" % path, make_error)
    var source_error := SaMapBinaryV2.write_file(
        path.path_join("map.source.bin"),
        map_id,
        width,
        height,
        ground_frame_ids,
        building_frame_ids,
        behavior_layer,
        blocked_bits
    )
    if source_error != OK:
        return _fail("无法写入 map.source.bin: %s" % path, source_error)
    var entity_error := _write_text(path.path_join("map.entity.yaml"), _entity_yaml_text())
    if entity_error != OK:
        return entity_error
    var project_lines := [
        "format: sa-map-project-v2",
        "map_id: %d" % map_id,
        "display_name: %s" % JSON.stringify(display_name),
        "width: %d" % width,
        "height: %d" % height,
        "map_source: map.source.bin",
        "entities: map.entity.yaml",
        "default_position: [%d, %d]" % [default_position.x, default_position.y],
    ]
    project_lines.append_array(_bgm_markers_yaml_lines())
    project_lines.append("")
    var project_text := "\n".join(project_lines)
    var project_error := _write_text(path.path_join("map.project.yaml"), project_text)
    if project_error != OK:
        return project_error
    project_dir = path
    mark_clean()
    last_error = ""
    return OK

func write_runtime_map_files(path: String, catalog: MakeMapFrameCatalogV2) -> Error:
    var reference_data := build_frame_reference_data(catalog)
    if reference_data.has("error"):
        return _fail(str(reference_data["error"]), ERR_INVALID_DATA)
    var make_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
    if make_error != OK and make_error != ERR_ALREADY_EXISTS:
        return _fail("无法创建运行地图目录: %s" % path, make_error)
    var binary_error := SaMapBinaryV2.write_file(
        path.path_join("map.bin"),
        map_id,
        width,
        height,
        ground_frame_ids,
        building_frame_ids,
        behavior_layer,
        blocked_bits
    )
    if binary_error != OK:
        return _fail("无法写入运行地图 map.bin.", binary_error)
    var entity_error := _write_text(path.path_join("map.entity.yaml"), _entity_yaml_text())
    if entity_error != OK:
        return entity_error
    var lines := ["format: sa-map-frame-reference-v2", "map_id: %d" % map_id, "references:"]
    for reference in reference_data["references"] as Array:
        lines.append("  - %s" % JSON.stringify(reference))
    if (reference_data["references"] as Array).is_empty():
        lines[-1] = "references: []"
    lines.append("required_atlas_pages:")
    for page_path in reference_data["required_atlas_pages"] as Array:
        lines.append("  - %s" % JSON.stringify(page_path))
    if (reference_data["required_atlas_pages"] as Array).is_empty():
        lines[-1] = "required_atlas_pages: []"
    lines.append("")
    return _write_text(path.path_join("map.frame.id.yaml"), "\n".join(lines))

func is_dirty() -> bool:
    return _dirty

func mark_clean() -> void:
    if _dirty:
        _dirty = false
        dirty_changed.emit(false)

func _load_bgm_markers(raw_markers, path: String) -> Error:
    if raw_markers is not Array:
        return _fail("地图工程 BGM 标记必须是数组: %s" % path, ERR_INVALID_DATA)
    var next_markers: Array = []
    var seen: Dictionary = {}
    for raw_marker in raw_markers as Array:
        if raw_marker is not Array or raw_marker.size() != 4:
            return _fail("地图工程 BGM 标记格式非法: %s" % path, ERR_INVALID_DATA)
        var layer := str(raw_marker[0])
        var coordinate := Vector2i(int(raw_marker[1]), int(raw_marker[2]))
        var code := int(raw_marker[3])
        var key := "%s:%d:%d" % [layer, coordinate.x, coordinate.y]
        if (layer != "ground" and layer != "building") or not is_valid_coordinate(coordinate) or code < 40 or code > 55 or seen.has(key):
            return _fail("地图工程 BGM 标记值非法或重复: %s" % str(raw_marker), ERR_INVALID_DATA)
        seen[key] = true
        next_markers.append([layer, coordinate.x, coordinate.y, code])
    bgm_markers = next_markers
    return OK

func _bgm_markers_yaml_lines() -> Array[String]:
    if bgm_markers.is_empty():
        return ["bgm_markers: []"]
    var lines: Array[String] = ["bgm_markers:"]
    for marker in bgm_markers:
        lines.append("  - [%s, %d, %d, %d]" % [str(marker[0]), int(marker[1]), int(marker[2]), int(marker[3])])
    return lines

func _load_entity_yaml(path: String) -> Error:
    var config := _load_yaml(path)
    if config.has("__error"):
        return _fail(str(config["__error"]), ERR_PARSE_ERROR)
    if str(config.get("format", "")) != "sa-map-entity-v2" or int(config.get("map_id", 0)) != map_id:
        return _fail("地图实体格式或 map_id 错误: %s" % path, ERR_INVALID_DATA)
    entities = {&"npcs": [], &"warps": [], &"interactives": []}
    for group in ENTITY_GROUPS:
        var raw_items = config.get(str(group), [])
        if raw_items is not Array:
            return _fail("地图实体分组不是数组: %s" % group, ERR_INVALID_DATA)
        for raw_entity in raw_items as Array:
            if raw_entity is not Dictionary:
                return _fail("地图实体必须是对象: %s" % group, ERR_INVALID_DATA)
            var entity := _normalize_integral_numbers(raw_entity) as Dictionary
            var error := _validate_entity(group, entity, 0)
            if error != OK:
                return error
            get_entities(group).append(entity)
    return OK

func _validate_entity(group: StringName, entity: Dictionary, allowed_existing_id: int) -> Error:
    if not ENTITY_GROUPS.has(group):
        return _fail("实体分组非法: %s" % group, ERR_INVALID_PARAMETER)
    var entity_id := int(entity.get("id", 0))
    var coordinate := Vector2i(int(entity.get("x", -1)), int(entity.get("y", -1)))
    if entity_id <= 0 or not is_valid_coordinate(coordinate):
        return _fail("实体 ID 或坐标非法: id=%d, coordinate=%s" % [entity_id, str(coordinate)], ERR_INVALID_DATA)
    if group == &"npcs":
        if entity.has("published") and typeof(entity["published"]) != TYPE_BOOL:
            return _fail("NPC published 必须是布尔值: npc=%d" % entity_id, ERR_INVALID_DATA)
        var visual = entity.get("visual", {})
        if visual is Dictionary:
            var npc_visual := visual as Dictionary
            var visual_type := str(npc_visual.get("type", ""))
            if visual_type == "pet" or visual_type == "character":
                var allowed_keys := ["type", "action", "direction", "petId"] if visual_type == "pet" else ["type", "action", "direction", "characterId", "weapon"]
                for key in npc_visual:
                    if not allowed_keys.has(str(key)):
                        return _fail("新版 NPC 动态形象包含旧版或未知字段: npc=%d field=%s" % [entity_id, str(key)], ERR_INVALID_DATA)
                var resource_id := npc_visual.get("petId", 0) if visual_type == "pet" else npc_visual.get("characterId", 0)
                var action := str(npc_visual.get("action", ""))
                var direction := str(npc_visual.get("direction", ""))
                if not resource_id is int or int(resource_id) <= 0 or not Constants.DIRECTION_BY_KEY.has(direction):
                    return _fail("NPC 动态形象资源或朝向非法: npc=%d" % entity_id, ERR_INVALID_DATA)
                if visual_type == "pet" and (not Constants.PET_ACTION_BY_KEY.has(action) or npc_visual.has("weapon")):
                    return _fail("宠物 NPC 动作或武器字段非法: npc=%d" % entity_id, ERR_INVALID_DATA)
                if visual_type == "character" and (not Constants.CHARACTER_ACTION_BY_KEY.has(action) or not Constants.WEAPON_TYPE_BY_KEY.has(str(npc_visual.get("weapon", "")))):
                    return _fail("角色 NPC 动作或武器非法: npc=%d" % entity_id, ERR_INVALID_DATA)
        var function_error := _validate_npc_function_options(entity)
        if function_error != OK:
            return function_error
    for candidate_group in ENTITY_GROUPS:
        for raw_candidate in get_entities(candidate_group):
            var candidate_id := int((raw_candidate as Dictionary).get("id", 0))
            if candidate_id == entity_id and candidate_id != allowed_existing_id:
                return _fail("地图内实体 ID 重复: %d" % entity_id, ERR_ALREADY_EXISTS)
    return OK

# functionOptions 是客户端展示与服务端执行共同使用的 NPC 选项声明. 这里只校验所有
# 功能都必须遵守的稳定标识和基础结构; config 的业务字段由对应功能处理器继续校验.
# LegacyUnverified只用于暂存原版证据, 必须保持禁用, 转换为明确功能契约后才能启用.
func _validate_npc_function_options(entity: Dictionary) -> Error:
    var npc_id := int(entity.get("id", 0))
    var raw_options = entity.get("functionOptions", [])
    if raw_options is not Array:
        return _fail("NPC功能选项必须是数组: npc=%d" % npc_id, ERR_INVALID_DATA)
    var seen_option_ids: Dictionary = {}
    for option_index in range((raw_options as Array).size()):
        var raw_option = (raw_options as Array)[option_index]
        if raw_option is not Dictionary:
            return _fail("NPC功能选项必须是对象: npc=%d index=%d" % [npc_id, option_index], ERR_INVALID_DATA)
        var option := raw_option as Dictionary
        if typeof(option.get("optionId")) != TYPE_INT:
            return _fail("NPC功能选项optionId必须是整数: npc=%d index=%d" % [npc_id, option_index], ERR_INVALID_DATA)
        var option_id := int(option["optionId"])
        if option_id <= 0 or seen_option_ids.has(option_id):
            return _fail("NPC功能选项optionId非法或重复: npc=%d option=%d" % [npc_id, option_id], ERR_INVALID_DATA)
        seen_option_ids[option_id] = true
        if typeof(option.get("functionId")) != TYPE_INT:
            return _fail("NPC功能选项functionId必须是整数: npc=%d option=%d" % [npc_id, option_id], ERR_INVALID_DATA)
        var function_id := int(option["functionId"])
        if function_id <= int(Proto.NpcFunctionID.NpcFunctionID_Unspecified) or function_id >= int(Proto.NpcFunctionID.NpcFunctionID_Max):
            return _fail("NPC功能选项functionId不受支持: npc=%d option=%d function=%d" % [npc_id, option_id, function_id], ERR_INVALID_DATA)
        if typeof(option.get("enabled")) != TYPE_BOOL:
            return _fail("NPC功能选项enabled必须是布尔值: npc=%d option=%d" % [npc_id, option_id], ERR_INVALID_DATA)
        var enabled := bool(option["enabled"])
        if function_id == int(Proto.NpcFunctionID.NpcFunctionID_LegacyUnverified) and enabled:
            return _fail("未验证的原版NPC功能不允许启用: npc=%d option=%d" % [npc_id, option_id], ERR_INVALID_DATA)
        if typeof(option.get("name")) != TYPE_STRING or str(option["name"]).strip_edges().is_empty():
            return _fail("NPC功能选项名称不能为空: npc=%d option=%d" % [npc_id, option_id], ERR_INVALID_DATA)
        if option.get("config") is not Dictionary:
            return _fail("NPC功能选项config必须是对象: npc=%d option=%d" % [npc_id, option_id], ERR_INVALID_DATA)
    return OK

# Godot的JSON解析器将全部数字读取为float. 实体进入文档时统一恢复无小数部分的整数,
# 避免保存产生3.0一类无意义差异, 同时保留动画时长等真正带小数的值.
static func _normalize_integral_numbers(value: Variant) -> Variant:
    if value is Dictionary:
        var normalized_dictionary: Dictionary = {}
        for key in value as Dictionary:
            normalized_dictionary[key] = _normalize_integral_numbers((value as Dictionary)[key])
        return normalized_dictionary
    if value is Array:
        var normalized_array: Array = []
        for item in value as Array:
            normalized_array.append(_normalize_integral_numbers(item))
        return normalized_array
    if typeof(value) == TYPE_FLOAT:
        var number := float(value)
        if number == floor(number):
            return int(number)
    return value

func _collect_frame_counts() -> Dictionary:
    var counts: Dictionary = {}
    for frame_id in ground_frame_ids:
        _count_frame(counts, frame_id)
    for frame_id in building_frame_ids:
        _count_frame(counts, frame_id)
    for group in ENTITY_GROUPS:
        for raw_entity in get_entities(group):
            var entity := raw_entity as Dictionary
            var visual = entity.get("visual")
            if visual is Dictionary:
                _count_visual_frames(counts, visual as Dictionary)
    return counts

func _count_visual_frames(counts: Dictionary, visual: Dictionary) -> void:
    var visual_type := str(visual.get("type", ""))
    if visual_type == "none" or visual_type.is_empty():
        return
    if visual_type == "static":
        _count_frame(counts, int(visual.get("frame_id", 0)))
        return
    if visual_type == "animation_set":
        var raw_actions = visual.get("actions", [])
        if raw_actions is Array:
            for raw_action in raw_actions as Array:
                if raw_action is Dictionary:
                    var raw_frames = (raw_action as Dictionary).get("frames", [])
                    if raw_frames is Array:
                        for raw_frame_id in raw_frames as Array:
                            _count_frame(counts, int(raw_frame_id))

func _count_frame(counts: Dictionary, frame_id: int) -> void:
    if frame_id > 0:
        counts[frame_id] = int(counts.get(frame_id, 0)) + 1

func _entity_yaml_text(published_only: bool = false) -> String:
    var lines := ["format: sa-map-entity-v2", "map_id: %d" % map_id]
    for group in ENTITY_GROUPS:
        var items := get_entities(group)
        var output: Array[Dictionary] = []
        for raw_entity in items:
            var entity := raw_entity as Dictionary
            if published_only and group == &"npcs" and not bool(entity.get("published", true)):
                continue
            var persisted := entity.duplicate(true)
            persisted.erase("entity_type")
            output.append(persisted)
        if output.is_empty():
            lines.append("%s: []" % group)
            continue
        lines.append("%s:" % group)
        for persisted in output:
            lines.append("  - %s" % JSON.stringify(persisted))
    lines.append("")
    return "\n".join(lines)

func _rebuild_entity_index() -> void:
    _entities_by_cell.clear()
    for group in ENTITY_GROUPS:
        var group_index: Dictionary = {}
        for entity in get_entities(group):
            var coordinate := Vector2i(int((entity as Dictionary)["x"]), int((entity as Dictionary)["y"]))
            if not group_index.has(coordinate):
                group_index[coordinate] = []
            (group_index[coordinate] as Array).append(entity)
        _entities_by_cell[group] = group_index

func _mark_dirty() -> void:
    if not _dirty:
        _dirty = true
        dirty_changed.emit(true)

func _load_yaml(path: String) -> Dictionary:
    var input := FileAccess.open(path, FileAccess.READ)
    if input == null:
        return {"__error": "无法读取 YAML: %s" % path}
    var result = YAML.parse(input.get_as_text())
    input.close()
    if result.has_error():
        return {"__error": "YAML 解析失败: %s, %s" % [path, result.get_error()]}
    var data = result.get_data()
    if data is Array and not data.is_empty():
        data = data[0]
    return data as Dictionary if data is Dictionary else {"__error": "YAML 根节点必须是对象: %s" % path}

func _write_text(path: String, content: String) -> Error:
    var output := FileAccess.open(path, FileAccess.WRITE)
    if output == null:
        return _fail("无法写入文件: %s" % path, FileAccess.get_open_error())
    output.store_string(content)
    output.close()
    return OK

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
