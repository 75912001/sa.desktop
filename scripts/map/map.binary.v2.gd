class_name SaMapBinaryV2
extends RefCounted

const MAGIC := "SAM2"
const VERSION := 2
const HEADER_SIZE := 28

# 固定布局: 28 字节头、uint32 地面、uint32 建筑、uint16 behavior、LSB-first 阻挡位图.
static func read_file(path: String, expected_map_id: int = 0) -> Dictionary:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return _read_error("无法读取 v2 地图数据: %s" % path)
    file.big_endian = false
    if file.get_length() < HEADER_SIZE:
        file.close()
        return _read_error("v2 地图文件短于头部: %s" % path)

    var magic := file.get_buffer(4).get_string_from_ascii()
    var version := int(file.get_16())
    var header_size := int(file.get_16())
    var map_id := int(file.get_32())
    var width := int(file.get_32())
    var height := int(file.get_32())
    var cell_count := int(file.get_32())
    var blocked_size := int(file.get_32())
    if magic != MAGIC:
        file.close()
        return _read_error("v2 地图 magic 错误: %s" % path)
    if version != VERSION or header_size != HEADER_SIZE:
        file.close()
        return _read_error("v2 地图版本或头长度不支持: %s" % path)
    if expected_map_id > 0 and map_id != expected_map_id:
        file.close()
        return _read_error("v2 地图 ID 不一致: expected=%d, actual=%d" % [expected_map_id, map_id])
    if map_id <= 0 or width <= 0 or height <= 0 or cell_count != width * height:
        file.close()
        return _read_error("v2 地图 ID 或尺寸非法: %s" % path)
    var expected_blocked_size := (cell_count + 7) >> 3
    if blocked_size != expected_blocked_size:
        file.close()
        return _read_error("v2 地图阻挡位长度字段错误: %s" % path)
    var expected_size := HEADER_SIZE + cell_count * 10 + blocked_size
    if file.get_length() != expected_size:
        file.close()
        return _read_error("v2 地图文件长度错误: %s" % path)

    var ground_frame_ids := PackedInt32Array()
    var building_frame_ids := PackedInt32Array()
    var behavior_layer := PackedInt32Array()
    ground_frame_ids.resize(cell_count)
    building_frame_ids.resize(cell_count)
    behavior_layer.resize(cell_count)
    for cell_index in range(cell_count):
        ground_frame_ids[cell_index] = int(file.get_32())
    for cell_index in range(cell_count):
        building_frame_ids[cell_index] = int(file.get_32())
    for cell_index in range(cell_count):
        behavior_layer[cell_index] = int(file.get_16())
    var blocked_bits := file.get_buffer(blocked_size)
    file.close()
    if blocked_bits.size() != blocked_size:
        return _read_error("v2 地图阻挡位读取不完整: %s" % path)
    var unused_error := _validate_unused_blocked_bits(blocked_bits, cell_count)
    if not unused_error.is_empty():
        return _read_error("%s: %s" % [unused_error, path])
    return {
        "map_id": map_id,
        "width": width,
        "height": height,
        "ground_frame_ids": ground_frame_ids,
        "building_frame_ids": building_frame_ids,
        "behavior_layer": behavior_layer,
        "blocked_bits": blocked_bits,
    }

static func write_file(
    path: String,
    map_id: int,
    width: int,
    height: int,
    ground_frame_ids: PackedInt32Array,
    building_frame_ids: PackedInt32Array,
    behavior_layer: PackedInt32Array,
    blocked_bits: PackedByteArray
) -> Error:
    if map_id <= 0 or width <= 0 or height <= 0:
        return ERR_INVALID_PARAMETER
    var cell_count := width * height
    if ground_frame_ids.size() != cell_count or building_frame_ids.size() != cell_count or behavior_layer.size() != cell_count:
        return ERR_INVALID_DATA
    if blocked_bits.size() != ((cell_count + 7) >> 3):
        return ERR_INVALID_DATA
    if not _validate_unused_blocked_bits(blocked_bits, cell_count).is_empty():
        return ERR_INVALID_DATA
    for frame_id in ground_frame_ids:
        if frame_id < 0:
            return ERR_INVALID_DATA
    for frame_id in building_frame_ids:
        if frame_id < 0:
            return ERR_INVALID_DATA
    for behavior in behavior_layer:
        if behavior < 0 or behavior > 0xFFFF:
            return ERR_INVALID_DATA

    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        return FileAccess.get_open_error()
    file.big_endian = false
    file.store_buffer(MAGIC.to_ascii_buffer())
    file.store_16(VERSION)
    file.store_16(HEADER_SIZE)
    file.store_32(map_id)
    file.store_32(width)
    file.store_32(height)
    file.store_32(cell_count)
    file.store_32(blocked_bits.size())
    for frame_id in ground_frame_ids:
        file.store_32(frame_id)
    for frame_id in building_frame_ids:
        file.store_32(frame_id)
    for behavior in behavior_layer:
        file.store_16(behavior)
    file.store_buffer(blocked_bits)
    file.close()
    return OK

static func _validate_unused_blocked_bits(blocked_bits: PackedByteArray, cell_count: int) -> String:
    var used_bits := cell_count & 7
    if used_bits == 0 or blocked_bits.is_empty():
        return ""
    var unused_mask := 0xFF ^ ((1 << used_bits) - 1)
    return "v2 地图阻挡位末字节未使用位必须为 0" if (blocked_bits[-1] & unused_mask) != 0 else ""

static func _read_error(message: String) -> Dictionary:
    return {"error": message}
