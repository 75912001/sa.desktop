@tool
class_name MakeMapDocument
extends RefCounted

signal changed
signal dirty_changed(dirty: bool)

enum Layer {
    GROUND,
    OBJECT,
    BEHAVIOR,
    WALKABILITY,
}

const FORMAT := "sa-map-project-v1"
const MAP_HEADER_SIZE := 8
const MAP_LAYER_COUNT := 3
const MAX_UINT16 := 0xffff
const WALKABILITY_BLOCKED := 0
const WALKABILITY_WALKABLE := 1
const WALKABILITY_INHERIT := 0xff
const ENTITY_TYPES := [&"warps", &"npcs", &"interactives"]

var map_id := 0
var display_name := ""
var width := 0
var height := 0
var ground_layer := PackedInt32Array()
var object_layer := PackedInt32Array()
var behavior_layer := PackedInt32Array()
var walkability_overrides := PackedByteArray()
var entities: Dictionary = {
    "warps": [],
    "npcs": [],
    "interactives": [],
}
var source_client_map_path := ""
var source_server_map_path := ""
var project_dir := ""
var legacy_name_bytes := PackedByteArray()
var last_error := ""
var _dirty := false
var _next_entity_id := 1

func create_empty(new_map_id: int, new_name: String, new_width: int, new_height: int, ground_image_number := 0) -> Error:
    if new_map_id <= 0 or new_map_id > MAX_UINT16:
        return _fail("地图 ID 必须在 1..65535 之间.", ERR_INVALID_PARAMETER)
    if new_width <= 0 or new_height <= 0:
        return _fail("地图尺寸必须大于 0.", ERR_INVALID_PARAMETER)
    if ground_image_number < 0 or ground_image_number > MAX_UINT16:
        return _fail("默认地面图号必须在 0..65535 之间.", ERR_INVALID_PARAMETER)

    map_id = new_map_id
    display_name = new_name.strip_edges()
    width = new_width
    height = new_height
    var cell_count := width * height
    ground_layer.resize(cell_count)
    ground_layer.fill(ground_image_number)
    object_layer.resize(cell_count)
    object_layer.fill(0)
    behavior_layer.resize(cell_count)
    behavior_layer.fill(0)
    walkability_overrides.resize(cell_count)
    walkability_overrides.fill(WALKABILITY_INHERIT)
    entities = {"warps": [], "npcs": [], "interactives": []}
    source_client_map_path = ""
    source_server_map_path = ""
    project_dir = ""
    legacy_name_bytes.clear()
    _next_entity_id = 1
    _set_dirty(true)
    changed.emit()
    last_error = ""
    return OK

func load_client_dat(path: String, new_map_id := 0, new_name := "") -> Error:
    var map_file := FileAccess.open(path, FileAccess.READ)
    if map_file == null:
        return _fail("无法读取客户端地图: %s" % path, FileAccess.get_open_error())
    map_file.big_endian = false
    if map_file.get_length() < MAP_HEADER_SIZE:
        map_file.close()
        return _fail("客户端地图文件过短: %s" % path, ERR_FILE_CORRUPT)

    var loaded_width := int(map_file.get_32())
    var loaded_height := int(map_file.get_32())
    if loaded_width <= 0 or loaded_height <= 0:
        map_file.close()
        return _fail("客户端地图尺寸非法: %dx%d" % [loaded_width, loaded_height], ERR_FILE_CORRUPT)
    var cell_count := loaded_width * loaded_height
    var expected_size := MAP_HEADER_SIZE + cell_count * MAP_LAYER_COUNT * 2
    if map_file.get_length() != expected_size:
        var actual_size := map_file.get_length()
        map_file.close()
        return _fail("客户端地图长度错误, 预期 %d, 实际 %d: %s" % [expected_size, actual_size, path], ERR_FILE_CORRUPT)

    var loaded_ground := PackedInt32Array()
    var loaded_objects := PackedInt32Array()
    var loaded_behaviors := PackedInt32Array()
    loaded_ground.resize(cell_count)
    loaded_objects.resize(cell_count)
    loaded_behaviors.resize(cell_count)
    for cell_index in range(cell_count):
        loaded_ground[cell_index] = int(map_file.get_16())
    for cell_index in range(cell_count):
        loaded_objects[cell_index] = int(map_file.get_16())
    for cell_index in range(cell_count):
        loaded_behaviors[cell_index] = int(map_file.get_16())
    map_file.close()

    width = loaded_width
    height = loaded_height
    ground_layer = loaded_ground
    object_layer = loaded_objects
    behavior_layer = loaded_behaviors
    walkability_overrides.resize(cell_count)
    walkability_overrides.fill(WALKABILITY_INHERIT)
    entities = {"warps": [], "npcs": [], "interactives": []}
    source_client_map_path = path
    project_dir = ""
    legacy_name_bytes.clear()
    map_id = new_map_id if new_map_id > 0 else _map_id_from_path(path)
    display_name = new_name if not new_name.is_empty() else str(map_id)
    _next_entity_id = 1
    _set_dirty(false)
    changed.emit()
    last_error = ""
    return OK

func load_project(path: String) -> Error:
    var normalized_dir := path.trim_suffix("/").trim_suffix("\\")
    var metadata_path := normalized_dir.path_join("project.json")
    var metadata = _read_json_object(metadata_path)
    if metadata == null:
        return ERR_PARSE_ERROR
    if str(metadata.get("format", "")) != FORMAT:
        return _fail("地图项目格式不支持: %s" % metadata_path, ERR_FILE_UNRECOGNIZED)

    var loaded_map_id := int(metadata.get("map_id", 0))
    var loaded_name := str(metadata.get("display_name", ""))
    var error := load_client_dat(normalized_dir.path_join("map.dat"), loaded_map_id, loaded_name)
    if error != OK:
        return error
    project_dir = normalized_dir
    source_client_map_path = str(metadata.get("source_client_map_path", source_client_map_path))
    source_server_map_path = str(metadata.get("source_server_map_path", ""))
    legacy_name_bytes = _array_to_bytes(metadata.get("legacy_name_bytes", []))

    var collision_path := normalized_dir.path_join("walkability_overrides.bin")
    if FileAccess.file_exists(collision_path):
        var collision_file := FileAccess.open(collision_path, FileAccess.READ)
        if collision_file == null:
            return _fail("无法读取通行覆盖层: %s" % collision_path, FileAccess.get_open_error())
        if collision_file.get_length() != width * height:
            collision_file.close()
            return _fail("通行覆盖层长度与地图尺寸不一致: %s" % collision_path, ERR_FILE_CORRUPT)
        walkability_overrides = collision_file.get_buffer(width * height)
        collision_file.close()

    var entities_path := normalized_dir.path_join("entities.json")
    if FileAccess.file_exists(entities_path):
        var parsed_entities = _read_json_object(entities_path)
        if parsed_entities == null:
            return ERR_PARSE_ERROR
        error = replace_entities(parsed_entities, false)
        if error != OK:
            return error
    _set_dirty(false)
    changed.emit()
    last_error = ""
    return OK

func save_project(path := "", make_current := true) -> Error:
    var target_dir := path if not path.is_empty() else project_dir
    if target_dir.is_empty():
        return _fail("尚未指定地图项目目录.", ERR_INVALID_PARAMETER)
    target_dir = target_dir.trim_suffix("/").trim_suffix("\\")
    var absolute_dir := ProjectSettings.globalize_path(target_dir)
    var error := DirAccess.make_dir_recursive_absolute(absolute_dir)
    if error != OK:
        return _fail("无法创建地图项目目录: %s" % target_dir, error)

    error = write_client_dat(target_dir.path_join("map.dat"))
    if error != OK:
        return error
    var collision_file := FileAccess.open(target_dir.path_join("walkability_overrides.bin"), FileAccess.WRITE)
    if collision_file == null:
        return _fail("无法写入通行覆盖层: %s" % target_dir, FileAccess.get_open_error())
    collision_file.store_buffer(walkability_overrides)
    collision_file.close()

    error = _write_json(target_dir.path_join("entities.json"), entities)
    if error != OK:
        return error
    var metadata := {
        "format": FORMAT,
        "map_id": map_id,
        "display_name": display_name,
        "width": width,
        "height": height,
        "source_client_map_path": source_client_map_path,
        "source_server_map_path": source_server_map_path,
        "legacy_name_bytes": _bytes_to_array(legacy_name_bytes),
    }
    error = _write_json(target_dir.path_join("project.json"), metadata)
    if error != OK:
        return error

    if make_current:
        project_dir = target_dir
        _set_dirty(false)
    last_error = ""
    return OK

func write_client_dat(path: String) -> Error:
    if not is_valid():
        return _fail("地图文档尚未初始化.", ERR_INVALID_DATA)
    var map_file := FileAccess.open(path, FileAccess.WRITE)
    if map_file == null:
        return _fail("无法写入客户端地图: %s" % path, FileAccess.get_open_error())
    map_file.big_endian = false
    map_file.store_32(width)
    map_file.store_32(height)
    for value in ground_layer:
        map_file.store_16(value)
    for value in object_layer:
        map_file.store_16(value)
    for value in behavior_layer:
        map_file.store_16(value)
    map_file.close()
    last_error = ""
    return OK

func get_cell_value(layer: Layer, coordinate: Vector2i) -> int:
    if not is_valid_coordinate(coordinate):
        return -1
    var cell_index := coordinate.y * width + coordinate.x
    match layer:
        Layer.GROUND:
            return ground_layer[cell_index]
        Layer.OBJECT:
            return object_layer[cell_index]
        Layer.BEHAVIOR:
            return behavior_layer[cell_index]
        Layer.WALKABILITY:
            return walkability_overrides[cell_index]
    return -1

func set_cell_value(layer: Layer, coordinate: Vector2i, value: int) -> void:
    if not is_valid_coordinate(coordinate):
        return
    if layer == Layer.WALKABILITY:
        if value not in [WALKABILITY_BLOCKED, WALKABILITY_WALKABLE, WALKABILITY_INHERIT]:
            return
    elif value < 0 or value > MAX_UINT16:
        return
    var cell_index := coordinate.y * width + coordinate.x
    match layer:
        Layer.GROUND:
            if ground_layer[cell_index] == value:
                return
            ground_layer[cell_index] = value
        Layer.OBJECT:
            if object_layer[cell_index] == value:
                return
            object_layer[cell_index] = value
        Layer.BEHAVIOR:
            if behavior_layer[cell_index] == value:
                return
            behavior_layer[cell_index] = value
        Layer.WALKABILITY:
            if walkability_overrides[cell_index] == value:
                return
            walkability_overrides[cell_index] = value
    _set_dirty(true)
    changed.emit()

func add_entity(entity_type: StringName, data: Dictionary) -> int:
    if entity_type not in ENTITY_TYPES:
        _fail("不支持的实体类型: %s" % entity_type, ERR_INVALID_PARAMETER)
        return 0
    var entity := data.duplicate(true)
    var coordinate := Vector2i(int(entity.get("x", -1)), int(entity.get("y", -1)))
    if not is_valid_coordinate(coordinate):
        _fail("实体坐标越界: %s" % coordinate, ERR_INVALID_PARAMETER)
        return 0
    var entity_id := int(entity.get("id", 0))
    if entity_id <= 0 or _has_entity_id(entity_id):
        entity_id = _next_entity_id
    _next_entity_id = maxi(_next_entity_id, entity_id + 1)
    entity["id"] = entity_id
    (entities[String(entity_type)] as Array).append(entity)
    _set_dirty(true)
    changed.emit()
    last_error = ""
    return entity_id

func update_entity(entity_type: StringName, entity_id: int, data: Dictionary) -> Error:
    var entity_array := get_entities(entity_type)
    for entity_index in range(entity_array.size()):
        var entity = entity_array[entity_index]
        if entity is Dictionary and int(entity.get("id", 0)) == entity_id:
            var replacement := data.duplicate(true)
            replacement["id"] = entity_id
            var coordinate := Vector2i(int(replacement.get("x", -1)), int(replacement.get("y", -1)))
            if not is_valid_coordinate(coordinate):
                return _fail("实体坐标越界: %s" % coordinate, ERR_INVALID_PARAMETER)
            entity_array[entity_index] = replacement
            _set_dirty(true)
            changed.emit()
            last_error = ""
            return OK
    return _fail("找不到实体: type=%s, id=%d" % [entity_type, entity_id], ERR_DOES_NOT_EXIST)

func remove_entity(entity_type: StringName, entity_id: int) -> Dictionary:
    var entity_array := get_entities(entity_type)
    for entity_index in range(entity_array.size()):
        var entity = entity_array[entity_index]
        if entity is Dictionary and int(entity.get("id", 0)) == entity_id:
            var removed := (entity as Dictionary).duplicate(true)
            entity_array.remove_at(entity_index)
            _set_dirty(true)
            changed.emit()
            last_error = ""
            return removed
    _fail("找不到实体: type=%s, id=%d" % [entity_type, entity_id], ERR_DOES_NOT_EXIST)
    return {}

func replace_entities(data: Dictionary, mark_dirty := true) -> Error:
    var replacement := {}
    var next_id := 1
    for entity_type in ENTITY_TYPES:
        var key := String(entity_type)
        var raw_entities = data.get(key, [])
        if raw_entities is not Array:
            return _fail("实体列表必须是数组: %s" % key, ERR_INVALID_DATA)
        var copied_entities: Array = []
        for raw_entity in raw_entities as Array:
            if raw_entity is not Dictionary:
                return _fail("实体内容必须是对象: %s" % key, ERR_INVALID_DATA)
            var entity := (raw_entity as Dictionary).duplicate(true)
            var coordinate := Vector2i(int(entity.get("x", -1)), int(entity.get("y", -1)))
            if not is_valid_coordinate(coordinate):
                return _fail("实体坐标越界: type=%s, coordinate=%s" % [key, coordinate], ERR_INVALID_DATA)
            var entity_id := int(entity.get("id", 0))
            if entity_id <= 0:
                entity_id = next_id
                entity["id"] = entity_id
            next_id = maxi(next_id, entity_id + 1)
            copied_entities.append(entity)
        replacement[key] = copied_entities
    entities = replacement
    _next_entity_id = next_id
    if mark_dirty:
        _set_dirty(true)
    changed.emit()
    last_error = ""
    return OK

func get_entities(entity_type: StringName) -> Array:
    var key := String(entity_type)
    if not entities.has(key) or entities[key] is not Array:
        return []
    return entities[key] as Array

func unique_image_numbers() -> PackedInt32Array:
    var unique := {}
    for value in ground_layer:
        if value >= 100:
            unique[value] = true
    for value in object_layer:
        if value >= 100:
            unique[value] = true
    var result := PackedInt32Array()
    var values: Array = unique.keys()
    values.sort()
    for value in values:
        result.append(int(value))
    return result

func map_anchor(coordinate: Vector2i) -> Vector2:
    return Vector2(float(coordinate.x + coordinate.y) * 32.0, float(coordinate.y - coordinate.x) * 24.0)

func is_valid_coordinate(coordinate: Vector2i) -> bool:
    return coordinate.x >= 0 and coordinate.x < width and coordinate.y >= 0 and coordinate.y < height

func is_valid() -> bool:
    var cell_count := width * height
    return map_id > 0 and width > 0 and height > 0 \
        and ground_layer.size() == cell_count \
        and object_layer.size() == cell_count \
        and behavior_layer.size() == cell_count \
        and walkability_overrides.size() == cell_count

func is_dirty() -> bool:
    return _dirty

func mark_clean() -> void:
    _set_dirty(false)

func _set_dirty(value: bool) -> void:
    if _dirty == value:
        return
    _dirty = value
    dirty_changed.emit(_dirty)

func _map_id_from_path(path: String) -> int:
    var stem := path.get_file().get_basename()
    return int(stem) if stem.is_valid_int() else 1

func _has_entity_id(entity_id: int) -> bool:
    for entity_type in ENTITY_TYPES:
        for entity in get_entities(entity_type):
            if entity is Dictionary and int(entity.get("id", 0)) == entity_id:
                return true
    return false

func _read_json_object(path: String):
    var input := FileAccess.open(path, FileAccess.READ)
    if input == null:
        _fail("无法读取 JSON 文件: %s" % path, FileAccess.get_open_error())
        return null
    var json := JSON.new()
    var error := json.parse(input.get_as_text())
    input.close()
    if error != OK or json.data is not Dictionary:
        _fail("JSON 文件不是有效对象: %s, line=%d, error=%s" % [path, json.get_error_line(), json.get_error_message()], ERR_PARSE_ERROR)
        return null
    return json.data as Dictionary

func _write_json(path: String, data: Dictionary) -> Error:
    var output := FileAccess.open(path, FileAccess.WRITE)
    if output == null:
        return _fail("无法写入 JSON 文件: %s" % path, FileAccess.get_open_error())
    output.store_string(JSON.stringify(data, "  ", false) + "\n")
    output.close()
    return OK

func _bytes_to_array(bytes: PackedByteArray) -> Array[int]:
    var result: Array[int] = []
    for value in bytes:
        result.append(value)
    return result

func _array_to_bytes(raw_value) -> PackedByteArray:
    var result := PackedByteArray()
    if raw_value is not Array:
        return result
    for value in raw_value as Array:
        result.append(clampi(int(value), 0, 255))
    return result

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
