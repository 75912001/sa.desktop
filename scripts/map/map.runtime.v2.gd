class_name SaMapRuntimeV2
extends RefCounted

const WORKSPACE_FORMAT := "sa-map-workspace-v2"
const ATLAS_FORMAT := "sa-frame-atlas-v2"
const MAP_CATALOG_FORMAT := "sa-map-catalog-v2"
const NEW_MAP_MIN_ID := 100000
const NEW_MAP_MAX_ID := 200000
const PUBLISHED_DIR := "published"

var root_path := ""
var status := ""
var map_count := 0
var frame_count := 0
var atlas_page_count := 0
var map_ids := PackedInt32Array()
var summary: Dictionary = {}
var atlas_manifest: Dictionary = {}
var map_catalog: Array[Dictionary] = []
var map_metadata_by_id: Dictionary = {}
var page_by_frame_id: Dictionary = {}
var published_only := false

static func open(runtime_root: String) -> SaMapRuntimeV2:
    assert(not runtime_root.is_empty(), "v2 地图工作区目录不能为空.")
    var result := SaMapRuntimeV2.new()
    result.root_path = ProjectSettings.globalize_path(runtime_root).trim_suffix("/")
    result._load()
    return result

# 游戏只读取已发布新地图的快照; 编辑器继续通过 open() 读取全部源地图.
static func open_published(runtime_root: String) -> SaMapRuntimeV2:
    var result := SaMapRuntimeV2.new()
    result.root_path = ProjectSettings.globalize_path(runtime_root).trim_suffix("/")
    result.published_only = true
    result._load()
    return result

func is_new_map_id(map_id: int) -> bool:
    return map_id >= NEW_MAP_MIN_ID and map_id <= NEW_MAP_MAX_ID

func is_published(map_id: int) -> bool:
    return is_new_map_id(map_id) and FileAccess.file_exists(
        root_path.path_join(PUBLISHED_DIR).path_join("maps").path_join(str(map_id)).path_join("map.project.yaml")
    )

func has_map(map_id: int) -> bool:
    return map_id > 0 and map_ids.has(map_id)

func load_map(map_id: int, load_textures: bool = true) -> SaMapDataV2:
    assert(has_map(map_id), "v2 地图工作区不存在地图: %d" % map_id)
    var map_root := root_path.path_join(PUBLISHED_DIR) if published_only and is_new_map_id(map_id) else root_path
    # 发布快照仅覆盖地图工程, 图集始终复用工作区根目录.
    var result := SaMapDataV2.load_workspace(map_root, map_id, page_by_frame_id, load_textures, root_path)
    var metadata := map_metadata_by_id[map_id] as Dictionary
    assert(result.width == int(metadata["width"]) and result.height == int(metadata["height"]), "v2 地图总表与地图尺寸不一致: %d" % map_id)
    return result

func get_map_metadata(map_id: int) -> Dictionary:
    assert(has_map(map_id), "v2 地图工作区不存在地图: %d" % map_id)
    return (map_metadata_by_id[map_id] as Dictionary).duplicate()

func get_map_project_dir(map_id: int) -> String:
    assert(has_map(map_id), "v2 地图工作区不存在地图: %d" % map_id)
    if published_only and is_new_map_id(map_id):
        return root_path.path_join(PUBLISHED_DIR).path_join("maps").path_join(str(map_id))
    return root_path.path_join("maps").path_join(str(map_id))

func get_maps_root() -> String:
    return root_path.path_join("maps")

func save_map_metadata(map_id: int, display_name: String, width: int, height: int) -> Error:
    if published_only or not is_new_map_id(map_id):
        return ERR_UNAUTHORIZED
    if map_id <= 0 or display_name.strip_edges().is_empty() or width <= 0 or height <= 0:
        return ERR_INVALID_PARAMETER
    var metadata := {
        "map_id": map_id,
        "display_name": display_name.strip_edges(),
        "width": width,
        "height": height,
    }
    var replaced := false
    for index in range(map_catalog.size()):
        if int(map_catalog[index]["map_id"]) == map_id:
            map_catalog[index] = metadata
            replaced = true
            break
    if not replaced:
        map_catalog.append(metadata)
        map_catalog.sort_custom(func(left: Dictionary, right: Dictionary) -> bool: return int(left["map_id"]) < int(right["map_id"]))
        map_ids.append(map_id)
        map_ids.sort()
    map_metadata_by_id[map_id] = metadata
    map_count = map_catalog.size()
    var output := FileAccess.open(root_path.path_join("map.catalog.json"), FileAccess.WRITE)
    if output == null:
        return FileAccess.get_open_error()
    output.store_string(JSON.stringify({"format": MAP_CATALOG_FORMAT, "maps": map_catalog}, "  ") + "\n")
    output.close()
    return OK

func get_map_display_name(map_id: int) -> String:
    return str(get_map_metadata(map_id)["display_name"])

func _load() -> void:
    summary = ConfigManager.load_yaml(root_path.path_join("map.workspace.yaml"))
    assert(str(summary.get("format", "")) == WORKSPACE_FORMAT, "v2 地图工作区格式不支持: %s" % root_path)
    assert(int(summary.get("version", 0)) == 2, "v2 地图工作区版本不支持: %s" % root_path)
    assert(str(summary.get("maps", "")) == "maps", "v2 地图工作区 maps 入口不支持: %s" % root_path)
    assert(str(summary.get("catalog", "")) == "map.catalog.json", "v2 地图工作区 catalog 入口不支持: %s" % root_path)
    assert(str(summary.get("atlas_manifest", "")) == "frame.atlas.json", "v2 地图工作区图集清单入口不支持: %s" % root_path)
    assert(str(summary.get("atlas", "")) == "atlas", "v2 地图工作区 atlas 入口不支持: %s" % root_path)
    status = "development"

    atlas_manifest = _load_json_object(root_path.path_join("frame.atlas.json"))
    assert(str(atlas_manifest.get("format", "")) == ATLAS_FORMAT, "v2 地图图集清单格式不支持: %s" % root_path)
    frame_count = int(atlas_manifest.get("frame_count", 0))
    var raw_sheets = atlas_manifest.get("sheets")
    assert(frame_count > 0 and raw_sheets is Array and not raw_sheets.is_empty(), "v2 地图图集清单字段非法: %s" % root_path)
    atlas_page_count = raw_sheets.size()
    _index_atlas_pages(raw_sheets as Array)

    var catalog_document := _load_json_object(root_path.path_join("map.catalog.json"))
    assert(str(catalog_document.get("format", "")) == MAP_CATALOG_FORMAT, "v2 地图总表格式不支持: %s" % root_path)
    var raw_maps = catalog_document.get("maps")
    assert(raw_maps is Array and not raw_maps.is_empty(), "v2 地图总表不能为空: %s" % root_path)
    var previous_map_id := 0
    for raw_metadata in raw_maps as Array:
        assert(raw_metadata is Dictionary, "v2 地图总表条目必须是对象: %s" % root_path)
        var metadata := raw_metadata as Dictionary
        var catalog_map_id := int(metadata.get("map_id", 0))
        var display_name := str(metadata.get("display_name", "")).strip_edges()
        var width := int(metadata.get("width", 0))
        var height := int(metadata.get("height", 0))
        assert(catalog_map_id > previous_map_id and not display_name.is_empty() and width > 0 and height > 0, "v2 地图总表条目非法或未排序: %s" % root_path)
        var normalized := {
            "map_id": catalog_map_id,
            "display_name": display_name,
            "width": width,
            "height": height,
        }
        if published_only:
            if not is_new_map_id(catalog_map_id) or not is_published(catalog_map_id):
                previous_map_id = catalog_map_id
                continue
            var published_project := ConfigManager.load_yaml(
                root_path.path_join(PUBLISHED_DIR).path_join("maps").path_join(str(catalog_map_id)).path_join("map.project.yaml")
            )
            assert(int(published_project.get("map_id", 0)) == catalog_map_id, "发布地图ID不一致: %d" % catalog_map_id)
            normalized["display_name"] = str(published_project.get("display_name", ""))
            normalized["width"] = int(published_project.get("width", 0))
            normalized["height"] = int(published_project.get("height", 0))
            assert(not str(normalized["display_name"]).is_empty() and int(normalized["width"]) > 0 and int(normalized["height"]) > 0, "发布地图元数据非法: %d" % catalog_map_id)
        map_catalog.append(normalized)
        map_metadata_by_id[catalog_map_id] = normalized
        previous_map_id = catalog_map_id

    var maps_path := root_path.path_join("maps")
    var maps_dir := DirAccess.open(maps_path)
    assert(maps_dir != null, "无法读取 v2 地图目录: %s" % maps_path)
    var discovered_ids: Array[int] = []
    for directory_name in maps_dir.get_directories():
        if directory_name.is_valid_int():
            var discovered_id := int(directory_name)
            if discovered_id > 0:
                discovered_ids.append(discovered_id)
    discovered_ids.sort()
    if published_only:
        for metadata in map_catalog:
            assert(discovered_ids.has(int(metadata["map_id"])), "发布地图缺少源工程: %d" % int(metadata["map_id"]))
            map_ids.append(int(metadata["map_id"]))
    else:
        assert(discovered_ids.size() == map_catalog.size(), "v2 地图摘要与实际地图数量不一致: %s" % root_path)
        for index in range(discovered_ids.size()):
            var discovered_id := discovered_ids[index]
            assert(discovered_id == int(map_catalog[index]["map_id"]), "v2 地图总表与实际地图集合不一致: %s" % root_path)
            map_ids.append(discovered_id)
    map_count = map_catalog.size()

func _index_atlas_pages(raw_sheets: Array) -> void:
    var indexed_frames := 0
    for raw_descriptor in raw_sheets:
        assert(raw_descriptor is Dictionary, "v2 图集页描述必须是对象: %s" % root_path)
        var descriptor := raw_descriptor as Dictionary
        var relative_sheet_path := str(descriptor.get("sheet", ""))
        assert(not relative_sheet_path.is_empty() and not relative_sheet_path.is_absolute_path() and not relative_sheet_path.split("/").has(".."), "v2 图集页路径非法: %s" % relative_sheet_path)
        var sheet := _load_json_object(root_path.path_join(relative_sheet_path))
        var raw_textures = sheet.get("textures")
        assert(raw_textures is Array and raw_textures.size() == 1 and raw_textures[0] is Dictionary, "v2 图集页纹理结构非法: %s" % relative_sheet_path)
        var raw_sprites = (raw_textures[0] as Dictionary).get("sprites")
        assert(raw_sprites is Array, "v2 图集页 sprites 非法: %s" % relative_sheet_path)
        assert(raw_sprites.size() == int(descriptor.get("frame_count", -1)), "v2 图集页帧数量不一致: %s" % relative_sheet_path)
        for raw_sprite in raw_sprites as Array:
            assert(raw_sprite is Dictionary, "v2 图集帧必须是对象: %s" % relative_sheet_path)
            var frame_id := int((raw_sprite as Dictionary).get("frameid", 0))
            assert(frame_id > 0 and not page_by_frame_id.has(frame_id), "v2 图集 frame_id 非法或重复: %d" % frame_id)
            page_by_frame_id[frame_id] = relative_sheet_path
            indexed_frames += 1
    assert(indexed_frames == frame_count, "v2 图集实际帧数量不一致: expected=%d, actual=%d" % [frame_count, indexed_frames])

func _load_json_object(path: String) -> Dictionary:
    var file := FileAccess.open(path, FileAccess.READ)
    assert(file != null, "无法读取 v2 JSON: %s" % path)
    var parsed = JSON.parse_string(file.get_as_text())
    file.close()
    assert(parsed is Dictionary, "v2 JSON 根节点必须是对象: %s" % path)
    return parsed as Dictionary
