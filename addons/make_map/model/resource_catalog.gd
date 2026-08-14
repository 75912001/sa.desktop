@tool
class_name MakeMapResourceCatalog
extends RefCounted

signal catalog_changed

const ADRN_RECORD_SIZE := 80

var profile: MakeMapResourceProfile
var image_metadata: Dictionary = {}
var walkability_by_image: Dictionary = {}
var resource_path_by_frame: Dictionary = {}
var frame_cache: Dictionary = {}
var missing_frames: Dictionary = {}
var offset_by_frame: Dictionary = {}
var npc_frame_cache: Dictionary = {}
var transparent_black := true
var last_error := ""
var _resource_index_built := false

func configure(new_profile: MakeMapResourceProfile) -> Error:
    profile = new_profile
    image_metadata.clear()
    walkability_by_image.clear()
    resource_path_by_frame.clear()
    frame_cache.clear()
    missing_frames.clear()
    offset_by_frame.clear()
    npc_frame_cache.clear()
    _resource_index_built = false
    var error := _load_adrn(profile.adrn_path)
    if error != OK:
        return error
    error = _load_mapset(profile.mapset_path)
    if error != OK:
        return error
    error = _load_offsets(profile.offset_path)
    if error != OK:
        return error
    last_error = ""
    catalog_changed.emit()
    return OK

func set_transparent_black(enabled: bool) -> void:
    if transparent_black == enabled:
        return
    transparent_black = enabled
    frame_cache.clear()
    npc_frame_cache.clear()
    catalog_changed.emit()

func get_frame(image_number: int) -> Dictionary:
    if not image_metadata.has(image_number):
        return {}
    var metadata := image_metadata[image_number] as Dictionary
    var frame_id := int(metadata["frame_id"])
    if frame_cache.has(frame_id):
        return frame_cache[frame_id] as Dictionary
    var resource_path := _resolve_frame_path(frame_id)
    if resource_path.is_empty():
        missing_frames[frame_id] = true
        return {}

    var image := Image.new()
    var error := image.load(resource_path)
    if error != OK:
        missing_frames[frame_id] = true
        last_error = "无法加载地图素材: frame=%d, path=%s" % [frame_id, resource_path]
        return {}
    if transparent_black:
        _make_black_transparent(image)
    var frame := {
        "frame_id": frame_id,
        "image_number": image_number,
        "texture": ImageTexture.create_from_image(image),
        "offset": Vector2(float(metadata["offset_x"]), float(metadata["offset_y"])),
        "size": Vector2(image.get_width(), image.get_height()),
        "path": resource_path,
    }
    frame_cache[frame_id] = frame
    return frame

func get_frame_id(image_number: int) -> int:
    if not image_metadata.has(image_number):
        return 0
    return int((image_metadata[image_number] as Dictionary)["frame_id"])

func get_original_walkability(ground_image_number: int, object_image_number: int) -> int:
    var ground_walkable := int(walkability_by_image.get(ground_image_number, 0))
    var object_walkable := int(walkability_by_image.get(object_image_number, 0))
    if object_walkable == 2:
        return MakeMapDocument.WALKABILITY_WALKABLE
    if object_walkable == 1 and ground_walkable == 1:
        return MakeMapDocument.WALKABILITY_WALKABLE
    return MakeMapDocument.WALKABILITY_BLOCKED

func prepare_npc_graphics(graphic_names: PackedInt32Array) -> void:
    if profile == null:
        return
    var required := {}
    for graphic_name in graphic_names:
        if graphic_name <= 0 or npc_frame_cache.has(graphic_name):
            continue
        var loose_frame := _load_loose_npc_frame(graphic_name)
        if not loose_frame.is_empty():
            npc_frame_cache[graphic_name] = loose_frame
        else:
            required[graphic_name] = true
    if required.is_empty():
        catalog_changed.emit()
        return

    var sheets := PackedStringArray()
    _collect_files(profile.character_atlas_root, "tpsheet", sheets)
    for sheet_path in sheets:
        if required.is_empty():
            break
        var sheet_file := FileAccess.open(sheet_path, FileAccess.READ)
        if sheet_file == null:
            continue
        var sheet_text := sheet_file.get_as_text()
        sheet_file.close()
        var may_contain_required := false
        for graphic_name in required:
            if sheet_text.contains("\"frameid\": %d" % int(graphic_name)):
                may_contain_required = true
                break
        if not may_contain_required:
            continue
        _load_required_frames_from_sheet(sheet_path, sheet_text, required)
    catalog_changed.emit()

func get_npc_frame(graphic_name: int) -> Dictionary:
    return npc_frame_cache.get(graphic_name, {}) as Dictionary

func _load_adrn(path: String) -> Error:
    var input := FileAccess.open(path, FileAccess.READ)
    if input == null:
        return _fail("无法读取 ADRN: %s" % path, FileAccess.get_open_error())
    input.big_endian = false
    if input.get_length() % ADRN_RECORD_SIZE != 0:
        input.close()
        return _fail("ADRN 长度不是 %d 的整数倍: %s" % [ADRN_RECORD_SIZE, path], ERR_FILE_CORRUPT)
    while input.get_position() < input.get_length():
        var record_start := input.get_position()
        var frame_id := int(input.get_32())
        input.seek(record_start + 12)
        var offset_x := input.get_32()
        if offset_x >= 0x80000000:
            offset_x -= 0x100000000
        var offset_y := input.get_32()
        if offset_y >= 0x80000000:
            offset_y -= 0x100000000
        var frame_width := int(input.get_32())
        var frame_height := int(input.get_32())
        input.seek(record_start + 76)
        var image_number := int(input.get_32())
        if image_number > 0:
            image_metadata[image_number] = {
                "frame_id": frame_id,
                "offset_x": offset_x,
                "offset_y": offset_y,
                "width": frame_width,
                "height": frame_height,
            }
        input.seek(record_start + ADRN_RECORD_SIZE)
    input.close()
    return OK

func _load_mapset(path: String) -> Error:
    var input := FileAccess.open(path, FileAccess.READ)
    if input == null:
        return _fail("无法读取 mapset.txt: %s" % path, FileAccess.get_open_error())
    # mapset 的有效字段全是 ASCII 数字, 原服注释则可能使用 GBK. 按单字节读取可避免
    # Godot 把注释误当 UTF-8 解码, 同时不会改变空格分隔的数值语义.
    var raw_text := input.get_buffer(input.get_length()).get_string_from_ascii()
    input.close()
    var line_number := 0
    for raw_line in raw_text.split("\n"):
        line_number += 1
        var line := raw_line.strip_edges()
        if line.is_empty() or line.begins_with("#"):
            continue
        var fields := line.split(" ", false)
        if fields.size() < 4 or not fields[0].is_valid_int() or not fields[3].is_valid_int():
            return _fail("mapset.txt 第 %d 行格式非法: %s" % [line_number, path], ERR_PARSE_ERROR)
        walkability_by_image[int(fields[0])] = int(fields[3])
    return OK

func _load_offsets(path: String) -> Error:
    var input := FileAccess.open(path, FileAccess.READ)
    if input == null:
        return _fail("无法读取 offset.yaml: %s" % path, FileAccess.get_open_error())
    while not input.eof_reached():
        var line := input.get_line().strip_edges()
        var separator := line.find(":")
        if separator <= 0:
            continue
        var frame_id_text := line.left(separator).strip_edges()
        var offset_text := line.substr(separator + 1).strip_edges()
        if not frame_id_text.is_valid_int() or not offset_text.begins_with("[") or not offset_text.ends_with("]"):
            continue
        var fields := offset_text.trim_prefix("[").trim_suffix("]").split(",", false)
        if fields.size() != 2 or not fields[0].strip_edges().is_valid_int() or not fields[1].strip_edges().is_valid_int():
            continue
        offset_by_frame[int(frame_id_text)] = Vector2(
            float(fields[0].strip_edges()),
            float(fields[1].strip_edges())
        )
    input.close()
    return OK

func _resolve_frame_path(frame_id: int) -> String:
    if resource_path_by_frame.has(frame_id):
        return str(resource_path_by_frame[frame_id])
    if profile == null:
        return ""
    for extension in ["png", "bmp", "PNG", "BMP"]:
        var direct_path := profile.ground_resource_root.path_join("%d.%s" % [frame_id, extension])
        if FileAccess.file_exists(direct_path):
            resource_path_by_frame[frame_id] = direct_path
            return direct_path
    if not _resource_index_built:
        _resource_index_built = true
        _index_resource_directory(profile.ground_resource_root)
    return str(resource_path_by_frame.get(frame_id, ""))

func _index_resource_directory(path: String) -> void:
    var directory := DirAccess.open(path)
    if directory == null:
        return
    directory.list_dir_begin()
    var entry := directory.get_next()
    while not entry.is_empty():
        if entry != "." and entry != "..":
            var entry_path := path.path_join(entry)
            if directory.current_is_dir():
                _index_resource_directory(entry_path)
            else:
                var extension := entry.get_extension().to_lower()
                var stem := entry.get_basename()
                if extension in ["bmp", "png"] and stem.is_valid_int():
                    var frame_id := int(stem)
                    if not resource_path_by_frame.has(frame_id) or extension == "png":
                        resource_path_by_frame[frame_id] = entry_path
        entry = directory.get_next()
    directory.list_dir_end()

func _make_black_transparent(image: Image) -> void:
    image.convert(Image.FORMAT_RGBA8)
    var data := image.get_data()
    for byte_index in range(0, data.size(), 4):
        if data[byte_index] == 0 and data[byte_index + 1] == 0 and data[byte_index + 2] == 0:
            data[byte_index + 3] = 0
    image.set_data(image.get_width(), image.get_height(), image.has_mipmaps(), Image.FORMAT_RGBA8, data)

func _load_loose_npc_frame(graphic_name: int) -> Dictionary:
    for extension in ["png", "bmp", "PNG", "BMP"]:
        var path := profile.npc_resource_root.path_join("%d.%s" % [graphic_name, extension])
        if not FileAccess.file_exists(path):
            continue
        var image := Image.new()
        if image.load(path) != OK:
            continue
        if transparent_black:
            _make_black_transparent(image)
        var size := Vector2(image.get_width(), image.get_height())
        return {
            "texture": ImageTexture.create_from_image(image),
            "region": Rect2(Vector2.ZERO, size),
            "top_left_from_anchor": offset_by_frame.get(graphic_name, Vector2(-size.x * 0.5, -size.y)),
            "source": path,
        }
    return {}

func _collect_files(path: String, extension: String, output: PackedStringArray) -> void:
    var directory := DirAccess.open(path)
    if directory == null:
        return
    directory.list_dir_begin()
    var entry := directory.get_next()
    while not entry.is_empty():
        if entry != "." and entry != "..":
            var entry_path := path.path_join(entry)
            if directory.current_is_dir():
                _collect_files(entry_path, extension, output)
            elif entry.get_extension().to_lower() == extension:
                output.append(entry_path)
        entry = directory.get_next()
    directory.list_dir_end()

func _load_required_frames_from_sheet(sheet_path: String, sheet_text: String, required: Dictionary) -> void:
    var parsed = JSON.parse_string(sheet_text)
    if parsed is not Dictionary:
        return
    var textures = parsed.get("textures", [])
    if textures is not Array or textures.is_empty() or textures[0] is not Dictionary:
        return
    var texture_data := textures[0] as Dictionary
    var image_name := str(texture_data.get("image", ""))
    var texture := load(sheet_path.get_base_dir().path_join(image_name)) as Texture2D
    if texture == null:
        return
    var sprites = texture_data.get("sprites", [])
    if sprites is not Array:
        return
    for raw_sprite in sprites as Array:
        if raw_sprite is not Dictionary:
            continue
        var sprite := raw_sprite as Dictionary
        var frame_id := int(sprite.get("frameid", 0))
        if not required.has(frame_id):
            continue
        var region_data = sprite.get("region", {})
        var margin_data = sprite.get("margin", {})
        var offset_data = sprite.get("offset", [])
        if region_data is not Dictionary or margin_data is not Dictionary or offset_data is not Array or offset_data.size() != 2:
            continue
        var region := Rect2(
            float(region_data.get("x", 0)),
            float(region_data.get("y", 0)),
            float(region_data.get("w", 0)),
            float(region_data.get("h", 0))
        )
        npc_frame_cache[frame_id] = {
            "texture": texture,
            "region": region,
            "top_left_from_anchor": Vector2(
                float(offset_data[0]) + float(margin_data.get("x", 0)),
                float(offset_data[1]) + float(margin_data.get("y", 0))
            ),
            "source": sheet_path,
        }
        required.erase(frame_id)

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
