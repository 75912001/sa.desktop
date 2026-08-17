class_name SaFrameAtlasRuntimeV2
extends RefCounted

var runtime_root := ""
var frame_by_id: Dictionary = {}
var texture_by_path: Dictionary = {}

static func load_required(
    runtime_root_path: String,
    raw_page_paths: Array,
    referenced_frame_ids: Dictionary
) -> SaFrameAtlasRuntimeV2:
    assert(not runtime_root_path.is_empty(), "v2 图集运行包目录不能为空.")
    var result := SaFrameAtlasRuntimeV2.new()
    result.runtime_root = runtime_root_path.trim_suffix("/")
    for raw_page_path in raw_page_paths:
        result._load_sheet(str(raw_page_path), referenced_frame_ids)
    for raw_frame_id in referenced_frame_ids:
        var frame_id := int(raw_frame_id)
        assert(result.frame_by_id.has(frame_id), "v2 图集缺少引用帧: %d" % frame_id)
    return result

func get_frame(frame_id: int, load_texture: bool = true) -> Dictionary:
    assert(frame_id > 0 and frame_by_id.has(frame_id), "v2 图集帧不存在: %d" % frame_id)
    var frame := frame_by_id[frame_id] as Dictionary
    if load_texture and frame.get("texture") == null:
        frame["texture"] = _get_texture(str(frame["texture_path"]))
    return frame

func _load_sheet(relative_sheet_path: String, referenced_frame_ids: Dictionary) -> void:
    _validate_relative_sheet_path(relative_sheet_path)
    var sheet_path := runtime_root.path_join(relative_sheet_path)
    var sheet := _load_json_object(sheet_path)
    var raw_textures = sheet.get("textures")
    assert(raw_textures is Array and raw_textures.size() == 1, "v2 图集页必须只包含一张纹理: %s" % sheet_path)
    var texture_data := raw_textures[0] as Dictionary
    assert(texture_data != null, "v2 图集 texture 配置非法: %s" % sheet_path)
    var image_name := str(texture_data.get("image", "")).get_file()
    assert(not image_name.is_empty(), "v2 图集缺少 image: %s" % sheet_path)
    var texture_path := sheet_path.get_base_dir().path_join(image_name)

    var raw_sprites = texture_data.get("sprites")
    assert(raw_sprites is Array, "v2 图集 sprites 配置非法: %s" % sheet_path)
    for raw_sprite in raw_sprites as Array:
        assert(raw_sprite is Dictionary, "v2 图集帧配置必须是对象: %s" % sheet_path)
        var sprite := raw_sprite as Dictionary
        var frame_id := int(sprite.get("frameid", 0))
        if not referenced_frame_ids.has(frame_id):
            continue
        assert(frame_id > 0 and not frame_by_id.has(frame_id), "v2 图集帧 ID 非法或重复: %d" % frame_id)
        var region := _rect_from_texturepacker_data(sprite.get("region"), "region", frame_id)
        var margin := _rect_from_texturepacker_data(sprite.get("margin"), "margin", frame_id)
        var raw_offset = sprite.get("offset")
        assert(raw_offset is Array and raw_offset.size() == 2, "v2 图集 offset 非法: frame=%d" % frame_id)
        var raw_footprint = sprite.get("footprint")
        assert(raw_footprint is Array and raw_footprint.size() == 2, "v2 图集 footprint 非法: frame=%d" % frame_id)
        var footprint := Vector2i(int(raw_footprint[0]), int(raw_footprint[1]))
        var hit_flag := int(sprite.get("hit_flag", -1))
        var priority_type := int(sprite.get("priority_type", -1))
        assert(footprint.x >= 0 and footprint.y >= 0, "v2 图集 footprint 不能为负数: frame=%d" % frame_id)
        assert(hit_flag >= 0 and hit_flag <= 99, "v2 图集 hit_flag 非法: frame=%d" % frame_id)
        assert(priority_type >= 0, "v2 图集 priority_type 非法: frame=%d" % frame_id)
        frame_by_id[frame_id] = {
            "frame_id": frame_id,
            "texture_path": texture_path,
            "texture": null,
            "region": region,
            "footprint": footprint,
            "hit_flag": hit_flag,
            "priority_type": priority_type,
            "top_left_from_anchor": Vector2(
                float(raw_offset[0]) + margin.position.x,
                float(raw_offset[1]) + margin.position.y
            ),
        }

func _get_texture(texture_path: String) -> Texture2D:
    if texture_by_path.has(texture_path):
        return texture_by_path[texture_path] as Texture2D

    var texture: Texture2D = null
    if texture_path.begins_with("res://") and ResourceLoader.exists(texture_path):
        texture = ResourceLoader.load(texture_path, "Texture2D") as Texture2D
    if texture == null:
        var image := Image.new()
        var load_error := image.load(texture_path)
        assert(load_error == OK and not image.is_empty(), "无法读取 v2 图集纹理: %s" % texture_path)
        texture = ImageTexture.create_from_image(image)
    assert(texture != null, "无法创建 v2 图集纹理: %s" % texture_path)
    texture_by_path[texture_path] = texture
    return texture

func _validate_relative_sheet_path(relative_sheet_path: String) -> void:
    assert(not relative_sheet_path.is_empty(), "v2 图集页路径不能为空.")
    assert(not relative_sheet_path.is_absolute_path(), "v2 图集页必须使用运行包相对路径: %s" % relative_sheet_path)
    assert(not relative_sheet_path.split("/").has(".."), "v2 图集页路径不能越出运行包: %s" % relative_sheet_path)
    assert(relative_sheet_path.begins_with("atlas/") and relative_sheet_path.ends_with(".tpsheet"), "v2 图集页路径非法: %s" % relative_sheet_path)

func _load_json_object(path: String) -> Dictionary:
    var file := FileAccess.open(path, FileAccess.READ)
    assert(file != null, "无法读取 v2 JSON: %s" % path)
    var parsed = JSON.parse_string(file.get_as_text())
    file.close()
    assert(parsed is Dictionary, "v2 JSON 根节点必须是对象: %s" % path)
    return parsed as Dictionary

func _rect_from_texturepacker_data(raw_data, field_name: String, frame_id: int) -> Rect2:
    assert(raw_data is Dictionary, "v2 图集 %s 非法: frame=%d" % [field_name, frame_id])
    var data := raw_data as Dictionary
    var width := float(data.get("w", 0))
    var height := float(data.get("h", 0))
    assert(width >= 0.0 and height >= 0.0, "v2 图集 %s 尺寸非法: frame=%d" % [field_name, frame_id])
    return Rect2(
        float(data.get("x", 0)),
        float(data.get("y", 0)),
        width,
        height
    )
