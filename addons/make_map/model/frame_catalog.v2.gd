@tool
class_name MakeMapFrameCatalogV2
extends RefCounted

signal catalog_changed

var runtime_root := ""
var frame_by_id: Dictionary = {}
var page_by_frame_id: Dictionary = {}
var page_descriptor_by_path: Dictionary = {}
var texture_by_path: Dictionary = {}
var frame_ids := PackedInt32Array()
var frame_bounds_from_anchor := Rect2()
var transparent_black := true
var last_error := ""
var _minimum_frame_position := Vector2(INF, INF)
var _maximum_frame_end := Vector2(-INF, -INF)

func configure(workspace: SaMapRuntimeV2) -> Error:
    if workspace == null:
        return _fail("v2 frame 目录缺少地图工作区.", ERR_INVALID_PARAMETER)
    runtime_root = workspace.root_path
    frame_by_id.clear()
    page_by_frame_id.clear()
    page_descriptor_by_path.clear()
    texture_by_path.clear()
    frame_ids.clear()
    frame_bounds_from_anchor = Rect2()
    _minimum_frame_position = Vector2(INF, INF)
    _maximum_frame_end = Vector2(-INF, -INF)
    var raw_sheets = workspace.atlas_manifest.get("sheets")
    if raw_sheets is not Array:
        return _fail("v2 图集清单缺少 sheets.", ERR_INVALID_DATA)
    for raw_descriptor in raw_sheets as Array:
        if raw_descriptor is not Dictionary:
            return _fail("v2 图集页描述必须是对象.", ERR_INVALID_DATA)
        var descriptor := raw_descriptor as Dictionary
        var page_path := str(descriptor.get("sheet", ""))
        if page_path.is_empty() or page_descriptor_by_path.has(page_path):
            return _fail("v2 图集页路径为空或重复: %s" % page_path, ERR_INVALID_DATA)
        page_descriptor_by_path[page_path] = descriptor.duplicate(true)
        var error := _index_sheet(page_path, str(descriptor.get("type", "")))
        if error != OK:
            return error
    if frame_by_id.size() != workspace.frame_count:
        return _fail("v2 图集索引帧数不一致: expected=%d, actual=%d" % [workspace.frame_count, frame_by_id.size()], ERR_INVALID_DATA)
    var sorted_ids := frame_by_id.keys()
    sorted_ids.sort()
    for raw_frame_id in sorted_ids:
        frame_ids.append(int(raw_frame_id))
    if not frame_by_id.is_empty():
        frame_bounds_from_anchor = Rect2(
            _minimum_frame_position,
            _maximum_frame_end - _minimum_frame_position
        )
    last_error = ""
    catalog_changed.emit()
    return OK

func has_frame(frame_id: int) -> bool:
    return frame_by_id.has(frame_id)

func get_page_path(frame_id: int) -> String:
    return str(page_by_frame_id.get(frame_id, ""))

func get_frame(frame_id: int, load_texture: bool = true) -> Dictionary:
    if not frame_by_id.has(frame_id):
        return {}
    var frame := frame_by_id[frame_id] as Dictionary
    if load_texture and frame.get("texture") == null:
        var texture := _get_texture(str(frame["texture_path"]))
        if texture == null:
            return {}
        frame["texture"] = texture
    return frame

func get_frame_type(frame_id: int) -> String:
    return str((frame_by_id.get(frame_id, {}) as Dictionary).get("type", ""))

func set_transparent_black(enabled: bool) -> void:
    if transparent_black == enabled:
        return
    transparent_black = enabled
    texture_by_path.clear()
    for raw_frame in frame_by_id.values():
        (raw_frame as Dictionary)["texture"] = null
    catalog_changed.emit()

func search_frame_ids(query: String, preferred_ids: PackedInt32Array, limit: int = 500) -> PackedInt32Array:
    var result := PackedInt32Array()
    var normalized := query.strip_edges()
    var source := preferred_ids if normalized.is_empty() else frame_ids
    for frame_id in source:
        if normalized.is_empty() or str(frame_id).contains(normalized):
            result.append(frame_id)
            if result.size() >= limit:
                break
    return result

func get_page_descriptors(page_paths: Array[String]) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for page_path in page_paths:
        if page_descriptor_by_path.has(page_path):
            result.append((page_descriptor_by_path[page_path] as Dictionary).duplicate(true))
    return result

func _index_sheet(relative_sheet_path: String, resource_type: String) -> Error:
    if relative_sheet_path.is_absolute_path() or relative_sheet_path.split("/").has(".."):
        return _fail("v2 图集页必须使用运行包内相对路径: %s" % relative_sheet_path, ERR_INVALID_DATA)
    var sheet_path := runtime_root.path_join(relative_sheet_path)
    var input := FileAccess.open(sheet_path, FileAccess.READ)
    if input == null:
        return _fail("无法读取 v2 图集页: %s" % sheet_path, FileAccess.get_open_error())
    var parsed = JSON.parse_string(input.get_as_text())
    input.close()
    if parsed is not Dictionary:
        return _fail("v2 图集页不是 JSON 对象: %s" % sheet_path, ERR_PARSE_ERROR)
    var raw_textures = (parsed as Dictionary).get("textures")
    if raw_textures is not Array or raw_textures.size() != 1 or raw_textures[0] is not Dictionary:
        return _fail("v2 图集页必须只包含一张纹理: %s" % sheet_path, ERR_INVALID_DATA)
    var texture_data := raw_textures[0] as Dictionary
    var image_name := str(texture_data.get("image", "")).get_file()
    if image_name.is_empty():
        return _fail("v2 图集页缺少 image: %s" % sheet_path, ERR_INVALID_DATA)
    var texture_path := sheet_path.get_base_dir().path_join(image_name)
    var raw_sprites = texture_data.get("sprites")
    if raw_sprites is not Array:
        return _fail("v2 图集页 sprites 非法: %s" % sheet_path, ERR_INVALID_DATA)
    for raw_sprite in raw_sprites as Array:
        if raw_sprite is not Dictionary:
            return _fail("v2 图集帧必须是对象: %s" % sheet_path, ERR_INVALID_DATA)
        var sprite := raw_sprite as Dictionary
        var frame_id := int(sprite.get("frameid", 0))
        if frame_id <= 0 or frame_by_id.has(frame_id):
            return _fail("v2 图集 frame_id 非法或重复: %d" % frame_id, ERR_INVALID_DATA)
        var region_data = sprite.get("region")
        var margin_data = sprite.get("margin")
        var offset_data = sprite.get("offset")
        var footprint_data = sprite.get("footprint")
        if region_data is not Dictionary or margin_data is not Dictionary or offset_data is not Array or offset_data.size() != 2 or footprint_data is not Array or footprint_data.size() != 2:
            return _fail("v2 图集帧字段不完整: frame=%d" % frame_id, ERR_INVALID_DATA)
        var region := Rect2(
            float(region_data.get("x", 0)),
            float(region_data.get("y", 0)),
            float(region_data.get("w", 0)),
            float(region_data.get("h", 0))
        )
        if not region.has_area():
            return _fail("v2 图集帧矩形非法: frame=%d" % frame_id, ERR_INVALID_DATA)
        var footprint := Vector2i(int(footprint_data[0]), int(footprint_data[1]))
        var hit_flag := int(sprite.get("hit_flag", -1))
        var priority_type := int(sprite.get("priority_type", -1))
        if footprint.x < 0 or footprint.y < 0 or hit_flag < 0 or hit_flag > 99 or priority_type < 0:
            return _fail("v2 图集帧排序字段非法: frame=%d" % frame_id, ERR_INVALID_DATA)
        var top_left_from_anchor := Vector2(
            float(offset_data[0]) + float(margin_data.get("x", 0)),
            float(offset_data[1]) + float(margin_data.get("y", 0))
        )
        var frame_end := top_left_from_anchor + region.size
        _minimum_frame_position.x = minf(_minimum_frame_position.x, top_left_from_anchor.x)
        _minimum_frame_position.y = minf(_minimum_frame_position.y, top_left_from_anchor.y)
        _maximum_frame_end.x = maxf(_maximum_frame_end.x, frame_end.x)
        _maximum_frame_end.y = maxf(_maximum_frame_end.y, frame_end.y)
        frame_by_id[frame_id] = {
            "frame_id": frame_id,
            "type": resource_type,
            "texture_path": texture_path,
            "texture": null,
            "region": region,
            "footprint": footprint,
            "hit_flag": hit_flag,
            "priority_type": priority_type,
            "top_left_from_anchor": top_left_from_anchor,
        }
        page_by_frame_id[frame_id] = relative_sheet_path
    return OK

func _get_texture(path: String) -> Texture2D:
    if texture_by_path.has(path):
        return texture_by_path[path] as Texture2D
    var image := Image.new()
    var error := image.load(path)
    if error != OK:
        _fail("无法读取 v2 图集纹理: %s" % path, error)
        return null
    if not transparent_black:
        _restore_black_background(image)
    var texture := ImageTexture.create_from_image(image)
    texture_by_path[path] = texture
    return texture

# 最终图集中的透明像素来自原版纯黑背景. 关闭预览选项时只恢复内存纹理, 不改 PNG.
func _restore_black_background(image: Image) -> void:
    image.convert(Image.FORMAT_RGBA8)
    var data := image.get_data()
    for byte_index in range(0, data.size(), 4):
        if data[byte_index + 3] == 0:
            data[byte_index] = 0
            data[byte_index + 1] = 0
            data[byte_index + 2] = 0
            data[byte_index + 3] = 255
    image.set_data(image.get_width(), image.get_height(), image.has_mipmaps(), Image.FORMAT_RGBA8, data)

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
