class_name SaMapDataV2
extends RefCounted

const TILE_HALF_SIZE := Vector2i(32, 24)
const BGM_INDEX_BY_MARKER_CODE := {
    40: 4, 41: 3, 42: 7, 43: 8, 44: 9, 45: 10, 46: 11, 47: 15,
    48: 16, 49: 21, 50: 17, 51: 18, 52: 19, 53: 20, 54: 22, 55: 23,
}

var workspace_root := ""
var map_id := 0
var width := 0
var height := 0
var default_position := Vector2i.ZERO
var bgm_markers: Array[Dictionary] = []
var ground_frame_ids := PackedInt32Array()
var building_frame_ids := PackedInt32Array()
var behavior_layer := PackedInt32Array()
var blocked_bits := PackedByteArray()
var reference_count_by_frame_id: Dictionary = {}
var required_atlas_pages: Array[String] = []
var atlas: SaFrameAtlasRuntimeV2
var frame_by_id: Dictionary = {}
var npcs: Array[Dictionary] = []
var warps: Array[Dictionary] = []
var interactives: Array[Dictionary] = []
var entity_by_id: Dictionary = {}
var warps_by_cell: Dictionary = {}
var connected_map_ids := PackedInt32Array()
var draw_commands: Array[Dictionary] = []
var cell_order_by_index := PackedInt32Array()

static func load_workspace(
    workspace_root_path: String,
    target_map_id: int,
    page_by_frame_id: Dictionary,
    load_textures: bool = true,
    atlas_root_path: String = ""
) -> SaMapDataV2:
    assert(not workspace_root_path.is_empty(), "v2 地图工作区目录不能为空.")
    assert(target_map_id > 0, "v2 地图 ID 必须是正整数.")
    var result := SaMapDataV2.new()
    result.workspace_root = workspace_root_path.trim_suffix("/")
    result.map_id = target_map_id
    var map_dir := result.workspace_root.path_join("maps").path_join(str(target_map_id))
    result._load_binary(map_dir.path_join("map.source.bin"))
    result._load_project_metadata(map_dir.path_join("map.project.yaml"))
    result._load_entities(map_dir.path_join("map.entity.yaml"))
    result._build_frame_references(page_by_frame_id)
    result.atlas = SaFrameAtlasRuntimeV2.load_required(
        result.workspace_root if atlas_root_path.is_empty() else atlas_root_path,
        result.required_atlas_pages,
        result.reference_count_by_frame_id
    )
    result.frame_by_id = result.atlas.frame_by_id
    result._validate_layer_frame_references()
    result._build_draw_commands(load_textures)
    return result

func _load_project_metadata(path: String) -> void:
    var project := ConfigManager.load_yaml(path)
    assert(str(project.get("format", "")) == "sa-map-project-v2", "v2 地图工程格式不支持: %s" % path)
    assert(int(project.get("map_id", 0)) == map_id, "v2 地图工程 ID 不一致: %s" % path)
    assert(int(project.get("width", 0)) == width and int(project.get("height", 0)) == height, "v2 地图工程尺寸不一致: %s" % path)
    var raw_default = project.get("default_position", [width / 2, height / 2])
    assert(raw_default is Array and raw_default.size() == 2, "v2 地图工程默认坐标非法: %s" % path)
    default_position = Vector2i(int(raw_default[0]), int(raw_default[1]))
    assert(is_valid_coordinate(default_position), "v2 地图工程默认坐标越界: %s" % path)
    _load_bgm_markers(project.get("bgm_markers", []), path)

func _load_bgm_markers(raw_markers, path: String) -> void:
    assert(raw_markers is Array, "v2 地图 BGM 标记必须是数组: %s" % path)
    var seen: Dictionary = {}
    for raw_marker in raw_markers as Array:
        assert(raw_marker is Array and raw_marker.size() == 4, "v2 地图 BGM 标记格式非法: %s" % path)
        var layer := str(raw_marker[0])
        var coordinate := Vector2i(int(raw_marker[1]), int(raw_marker[2]))
        var code := int(raw_marker[3])
        assert(layer == "ground" or layer == "building", "v2 地图 BGM 标记层非法: %s" % layer)
        assert(is_valid_coordinate(coordinate), "v2 地图 BGM 标记坐标越界: %s" % str(coordinate))
        assert(BGM_INDEX_BY_MARKER_CODE.has(code), "v2 地图 BGM 标记代码非法: %d" % code)
        var key := "%s:%d:%d" % [layer, coordinate.x, coordinate.y]
        assert(not seen.has(key), "v2 地图 BGM 标记重复: %s" % key)
        seen[key] = true
        bgm_markers.append({
            "layer": layer,
            "coordinate": coordinate,
            "code": code,
            "bgm_index": int(BGM_INDEX_BY_MARKER_CODE[code]),
        })

func get_visible_bgm_index(visible_rect: Rect2) -> int:
    var result := -1
    for marker in bgm_markers:
        var anchor := map_anchor(marker["coordinate"] as Vector2i)
        var tile_rect := Rect2(anchor - Vector2(TILE_HALF_SIZE), Vector2(TILE_HALF_SIZE * 2))
        if tile_rect.intersects(visible_rect):
            result = int(marker["bgm_index"])
    return result

func map_anchor(coordinate: Vector2i) -> Vector2:
    assert(is_valid_coordinate(coordinate), "v2 地图坐标越界: %s" % str(coordinate))
    return map_anchor_continuous(Vector2(coordinate))

func map_anchor_continuous(coordinate: Vector2) -> Vector2:
    return Vector2(
        float(coordinate.x + coordinate.y) * float(TILE_HALF_SIZE.x),
        float(coordinate.y - coordinate.x) * float(TILE_HALF_SIZE.y)
    )

func coordinate_from_anchor(anchor: Vector2) -> Vector2i:
    var map_x := anchor.x / 64.0 - anchor.y / 48.0
    var map_y := anchor.x / 64.0 + anchor.y / 48.0
    return Vector2i(roundi(map_x), roundi(map_y))

func get_cell_order(coordinate: Vector2i) -> int:
    assert(is_valid_coordinate(coordinate), "v2 地图坐标越界: %s" % str(coordinate))
    return cell_order_by_index[coordinate.y * width + coordinate.x]

func is_blocked(coordinate: Vector2i) -> bool:
    assert(is_valid_coordinate(coordinate), "v2 地图坐标越界: %s" % str(coordinate))
    var cell_index := coordinate.y * width + coordinate.x
    return (blocked_bits[cell_index >> 3] & (1 << (cell_index & 7))) != 0

func is_walkable(coordinate: Vector2i) -> bool:
    return not is_blocked(coordinate)

func get_behavior(coordinate: Vector2i) -> int:
    assert(is_valid_coordinate(coordinate), "v2 地图坐标越界: %s" % str(coordinate))
    return behavior_layer[coordinate.y * width + coordinate.x]

func get_warps_at(coordinate: Vector2i) -> Array:
    assert(is_valid_coordinate(coordinate), "v2 地图坐标越界: %s" % str(coordinate))
    return warps_by_cell.get(coordinate, []) as Array

func is_valid_coordinate(coordinate: Vector2i) -> bool:
    return coordinate.x >= 0 and coordinate.x < width and coordinate.y >= 0 and coordinate.y < height

func _load_binary(path: String) -> void:
    var binary := SaMapBinaryV2.read_file(path, map_id)
    assert(not binary.has("error"), str(binary.get("error", "")))
    width = int(binary["width"])
    height = int(binary["height"])
    ground_frame_ids = binary["ground_frame_ids"] as PackedInt32Array
    building_frame_ids = binary["building_frame_ids"] as PackedInt32Array
    behavior_layer = binary["behavior_layer"] as PackedInt32Array
    blocked_bits = binary["blocked_bits"] as PackedByteArray

func _load_entities(path: String) -> void:
    var config := ConfigManager.load_yaml(path)
    assert(str(config.get("format", "")) == "sa-map-entity-v2", "v2 地图实体格式不支持: %s" % path)
    assert(int(config.get("map_id", 0)) == map_id, "v2 地图实体 ID 不一致: %s" % path)
    _append_entity_array(config.get("npcs", []), npcs, "npc", path)
    _append_entity_array(config.get("warps", []), warps, "warp", path)
    _append_entity_array(config.get("interactives", []), interactives, "interactive", path)
    _build_warp_relationships(path)

func _append_entity_array(raw_entities, target: Array[Dictionary], entity_type: String, path: String) -> void:
    assert(raw_entities is Array, "v2 地图实体数组非法: type=%s, path=%s" % [entity_type, path])
    for raw_entity in raw_entities as Array:
        assert(raw_entity is Dictionary, "v2 地图实体必须是对象: type=%s, path=%s" % [entity_type, path])
        var entity := (raw_entity as Dictionary).duplicate(true)
        var entity_id := int(entity.get("id", 0))
        var coordinate := Vector2i(int(entity.get("x", -1)), int(entity.get("y", -1)))
        assert(entity_id > 0 and not entity_by_id.has(entity_id), "v2 地图实体 ID 非法或重复: %d" % entity_id)
        assert(is_valid_coordinate(coordinate), "v2 地图实体坐标越界: id=%d, coordinate=%s" % [entity_id, str(coordinate)])
        entity["entity_type"] = entity_type
        target.append(entity)
        entity_by_id[entity_id] = entity

func _build_warp_relationships(path: String) -> void:
    var connected_ids: Dictionary = {}
    for warp in warps:
        var coordinate := Vector2i(int(warp["x"]), int(warp["y"]))
        if not warps_by_cell.has(coordinate):
            warps_by_cell[coordinate] = []
        var cell_warps := warps_by_cell[coordinate] as Array
        cell_warps.append(warp)
        var raw_destinations = warp.get("destinations")
        assert(raw_destinations is Array and not raw_destinations.is_empty(), "v2 传送点缺少目标: id=%d, path=%s" % [int(warp["id"]), path])
        for raw_destination in raw_destinations as Array:
            assert(raw_destination is Dictionary, "v2 传送目标必须是对象: path=%s" % path)
            var destination := raw_destination as Dictionary
            var raw_target = destination.get("target")
            assert(raw_target is Dictionary, "v2 传送目标配置非法: path=%s" % path)
            var target := raw_target as Dictionary
            var target_map_id := int(target.get("map_id", 0))
            assert(target_map_id > 0 and int(target.get("x", -1)) >= 0 and int(target.get("y", -1)) >= 0, "v2 传送目标值非法: path=%s" % path)
            connected_ids[target_map_id] = true
    var sorted_ids := connected_ids.keys()
    sorted_ids.sort()
    for raw_map_id in sorted_ids:
        connected_map_ids.append(int(raw_map_id))

func _build_frame_references(page_by_frame_id: Dictionary) -> void:
    for frame_id in ground_frame_ids:
        _count_frame_reference(frame_id)
    for frame_id in building_frame_ids:
        _count_frame_reference(frame_id)
    for entities in [npcs, warps, interactives]:
        for entity in entities:
            var visual = (entity as Dictionary).get("visual")
            if visual is Dictionary:
                _count_visual_frame_references(visual as Dictionary)
    var pages: Dictionary = {}
    for raw_frame_id in reference_count_by_frame_id:
        var frame_id := int(raw_frame_id)
        assert(page_by_frame_id.has(frame_id), "v2 地图引用未登记 frame_id: %d" % frame_id)
        pages[str(page_by_frame_id[frame_id])] = true
    var sorted_pages := pages.keys()
    sorted_pages.sort()
    for page in sorted_pages:
        required_atlas_pages.append(str(page))

func _count_visual_frame_references(visual: Dictionary) -> void:
    var visual_type := str(visual.get("type", ""))
    if visual_type == "static":
        _count_frame_reference(int(visual.get("frame_id", 0)))
    elif visual_type == "animation_set":
        var raw_actions = visual.get("actions", [])
        assert(raw_actions is Array, "v2 动画集合 actions 非法: map=%d" % map_id)
        for raw_action in raw_actions as Array:
            assert(raw_action is Dictionary, "v2 动画动作必须是对象: map=%d" % map_id)
            var raw_frames = (raw_action as Dictionary).get("frames", [])
            assert(raw_frames is Array, "v2 动画动作 frames 非法: map=%d" % map_id)
            for raw_frame_id in raw_frames as Array:
                _count_frame_reference(int(raw_frame_id))

func _count_frame_reference(frame_id: int) -> void:
    if frame_id > 0:
        reference_count_by_frame_id[frame_id] = int(reference_count_by_frame_id.get(frame_id, 0)) + 1

func _validate_layer_frame_references() -> void:
    for frame_id in ground_frame_ids:
        assert(frame_id == 0 or reference_count_by_frame_id.has(frame_id), "v2 地面帧未登记引用: %d" % frame_id)
    for frame_id in building_frame_ids:
        assert(frame_id == 0 or reference_count_by_frame_id.has(frame_id), "v2 建筑帧未登记引用: %d" % frame_id)

func _build_draw_commands(load_textures: bool) -> void:
    draw_commands.clear()
    cell_order_by_index.resize(width * height)
    cell_order_by_index.fill(-1)
    var cell_order := 0
    for depth in range(-(width - 1), height):
        var minimum_x := maxi(0, -depth)
        var maximum_x := mini(width - 1, height - 1 - depth)
        for map_x in range(minimum_x, maximum_x + 1):
            var map_y := map_x + depth
            var cell_index := map_y * width + map_x
            cell_order_by_index[cell_index] = cell_order
            var coordinate := Vector2i(map_x, map_y)
            var anchor := map_anchor(coordinate)
            _append_draw_command(ground_frame_ids[cell_index], coordinate, anchor, cell_order, false, load_textures)
            _append_draw_command(building_frame_ids[cell_index], coordinate, anchor, cell_order, true, load_textures)
            cell_order += 1
    bgm_markers.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
        var left_coordinate := left["coordinate"] as Vector2i
        var right_coordinate := right["coordinate"] as Vector2i
        var left_order := get_cell_order(left_coordinate) * 2 + (1 if str(left["layer"]) == "building" else 0)
        var right_order := get_cell_order(right_coordinate) * 2 + (1 if str(right["layer"]) == "building" else 0)
        return left_order < right_order
    )

func _append_draw_command(
    frame_id: int,
    coordinate: Vector2i,
    anchor: Vector2,
    cell_order: int,
    is_building: bool,
    load_textures: bool
) -> void:
    if frame_id == 0:
        return
    var frame := atlas.get_frame(frame_id, load_textures)
    var region := frame["region"] as Rect2
    var draw_position: Vector2 = anchor + (frame["top_left_from_anchor"] as Vector2)
    draw_commands.append({
        "frame_id": frame_id,
        "texture": frame.get("texture"),
        "region": region,
        "rect": Rect2(draw_position, region.size),
        "map_coordinate": coordinate,
        "cell_order": cell_order,
        "is_building": is_building,
        "footprint": frame["footprint"],
        "hit_flag": int(frame["hit_flag"]),
        "priority_type": int(frame["priority_type"]),
    })

func build_original_world_entries(
    dynamic_entries: Array[Dictionary],
    building_commands: Array[Dictionary]
) -> Array[Dictionary]:
    var linked_entries: Array[Dictionary] = []
    for raw_entry in dynamic_entries:
        var entry := raw_entry.duplicate(true)
        var raw_coordinate = entry.get("map_coordinate")
        assert(raw_coordinate is Vector2 or raw_coordinate is Vector2i, "动态视觉缺少地图坐标: %s" % str(entry))
        var coordinate := Vector2(raw_coordinate)
        assert(_is_valid_continuous_coordinate(coordinate), "动态视觉地图坐标越界: %s" % str(coordinate))
        entry["map_coordinate"] = coordinate
        entry["screen_anchor"] = map_anchor_continuous(coordinate)
        entry["source_order"] = int(entry.get("source_order", 0))
        _insert_dynamic_entry(linked_entries, entry)

    # 当前draw_commands已经是原版全局渲染队列完成同层反转后的静态顺序.
    # 先逆序还原FUN_00440e90的地图扫描提交顺序, 再建立原版中间链表.
    for command_index in range(building_commands.size() - 1, -1, -1):
        var command := building_commands[command_index]
        assert(bool(command.get("is_building", false)), "原版世界队列只能插入建筑绘制命令.")
        var building_coordinate := Vector2(command["map_coordinate"] as Vector2i)
        var building_entry := {
            "kind": "building",
            "map_coordinate": building_coordinate,
            "screen_anchor": map_anchor_continuous(building_coordinate),
            "source_order": int(command["cell_order"]),
            "command": command,
        }
        var insert_index := linked_entries.size()
        for entry_index in range(linked_entries.size()):
            var existing_entry := linked_entries[entry_index]
            # 原版FUN_004445e0只对type=0动态实体调用FUN_00444810,
            # type=1/2建筑保持地图扫描提交顺序, 不能参与建筑对建筑比较.
            if str(existing_entry["kind"]) == "building":
                continue
            if _building_inserts_before_entry(command, existing_entry):
                insert_index = entry_index
                break
        linked_entries.insert(insert_index, building_entry)

    # FUN_00444980按中间链表提交同为layer=10的记录, FUN_0047d8c0随后按提交序号
    # 降序排列, FUN_0047dc60才执行像素绘制, 因而最终绘制顺序是中间链表的逆序.
    linked_entries.reverse()
    return linked_entries

func building_draws_after_actor(command: Dictionary, actor_coordinate: Vector2) -> bool:
    assert(_is_valid_continuous_coordinate(actor_coordinate), "人物遮挡坐标越界: %s" % str(actor_coordinate))
    var actor_entry := {
        "kind": "actor",
        "map_coordinate": actor_coordinate,
        "source_order": 0,
        "command": {},
    }
    var ordered_entries := build_original_world_entries([actor_entry], [command])
    return str(ordered_entries[0]["kind"]) == "actor"

func _insert_dynamic_entry(ordered_entries: Array[Dictionary], entry: Dictionary) -> void:
    var insert_index := ordered_entries.size()
    var entry_anchor := entry["screen_anchor"] as Vector2
    for existing_index in range(ordered_entries.size()):
        var existing := ordered_entries[existing_index]
        var existing_anchor := existing["screen_anchor"] as Vector2
        # 原版FUN_00444720在已有项Y小于新项Y时把新项插到前面.
        if entry_anchor.y > existing_anchor.y:
            insert_index = existing_index
            break
    ordered_entries.insert(insert_index, entry)

func _building_inserts_before_entry(command: Dictionary, existing_entry: Dictionary) -> bool:
    # 对应原客户端FUN_00444810: 特殊优先级先判断, 普通建筑再按逻辑坐标、
    # 屏幕左右关系和对应方向占地边长计算建筑背面的排序线.
    var priority_type := int(command["priority_type"])
    if priority_type == 3:
        return false

    var building_coordinate := Vector2(command["map_coordinate"] as Vector2i)
    var existing_coordinate := existing_entry["map_coordinate"] as Vector2
    if priority_type == 1:
        return not (
            existing_coordinate.x <= building_coordinate.x
            or building_coordinate.y <= existing_coordinate.y
        )

    if not (
        existing_coordinate.x <= building_coordinate.x
        or building_coordinate.y <= existing_coordinate.y
    ):
        return true

    var footprint := command["footprint"] as Vector2i
    var building_screen_anchor := map_anchor_continuous(building_coordinate)
    var existing_screen_anchor := existing_entry["screen_anchor"] as Vector2
    var footprint_extent := 1
    if building_screen_anchor.x < existing_screen_anchor.x:
        footprint_extent = footprint.x
    elif existing_screen_anchor.x < building_screen_anchor.x:
        footprint_extent = footprint.y
    else:
        return building_screen_anchor.y > existing_screen_anchor.y

    var back_sort_y := (
        building_screen_anchor.y
        - float(footprint_extent - 1) * float(TILE_HALF_SIZE.y)
    )
    return back_sort_y > existing_screen_anchor.y

func _is_valid_continuous_coordinate(coordinate: Vector2) -> bool:
    return (
        coordinate.x >= 0.0 and coordinate.x <= float(width - 1)
        and coordinate.y >= 0.0 and coordinate.y <= float(height - 1)
    )
