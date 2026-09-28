class_name SaMapNpcVisualV2
extends RefCounted

var map_data: SaMapDataV2
var entity: Dictionary = {}
var coordinate := Vector2i.ZERO
var source_order := 0
var visible := false
var frame_ids := PackedInt32Array()
var duration_ms := 0
var loops := false
var elapsed_ms := 0.0
var frame_index := 0
var resource_atlas: Texture2D
var resource_frames: Dictionary = {}

static func create(data: SaMapDataV2, entity_data: Dictionary, entity_order: int) -> SaMapNpcVisualV2:
    assert(data != null, "v2 NPC 视觉缺少地图数据.")
    assert(entity_order >= 0, "v2 NPC 原始顺序不能为负数.")
    var result := SaMapNpcVisualV2.new()
    result.map_data = data
    result.entity = entity_data
    result.coordinate = Vector2i(int(entity_data.get("x", -1)), int(entity_data.get("y", -1)))
    result.source_order = entity_order
    assert(data.is_valid_coordinate(result.coordinate), "v2 NPC 坐标越界: id=%d" % int(entity_data.get("id", 0)))
    var movement = entity_data.get("movement", {"type": "fixed"})
    assert(movement is Dictionary and str((movement as Dictionary).get("type", "")) == "fixed", "v2 NPC 当前只支持已迁移的 fixed 运动: id=%d" % int(entity_data.get("id", 0)))
    result._load_visual()
    return result

func advance(delta_ms: float) -> bool:
    assert(delta_ms >= 0.0, "v2 NPC 动画推进时间不能为负数.")
    if not visible or frame_ids.size() <= 1 or duration_ms <= 0:
        return false
    var previous_index := frame_index
    elapsed_ms += delta_ms
    if loops:
        elapsed_ms = fmod(elapsed_ms, float(duration_ms))
    else:
        elapsed_ms = minf(elapsed_ms, float(duration_ms))
    var scaled_index := int(floor(elapsed_ms * float(frame_ids.size()) / float(duration_ms)))
    frame_index = mini(scaled_index, frame_ids.size() - 1)
    return frame_index != previous_index

func get_current_frame_id() -> int:
    if not visible:
        return 0
    return frame_ids[frame_index]

func get_cell_order() -> int:
    return map_data.get_cell_order(coordinate)

func get_draw_command(load_texture: bool = true) -> Dictionary:
    assert(visible, "无图 v2 NPC 不能生成绘制命令: id=%d" % int(entity.get("id", 0)))
    var frame_id := get_current_frame_id()
    var region: Rect2
    var draw_position: Vector2
    var texture: Texture2D
    if resource_atlas != null:
        var resource_frame := resource_frames[frame_id] as TexturePackerFrame
        region = resource_frame.region
        draw_position = map_data.map_anchor(coordinate) - resource_frame.anchor_position
        texture = resource_atlas if load_texture else null
    else:
        var frame := map_data.atlas.get_frame(frame_id, load_texture)
        region = frame["region"] as Rect2
        draw_position = map_data.map_anchor(coordinate) + (frame["top_left_from_anchor"] as Vector2)
        texture = frame.get("texture") as Texture2D
    return {
        "frame_id": frame_id,
        "texture": texture,
        "region": region,
        "rect": Rect2(draw_position, region.size),
        "cell_order": get_cell_order(),
        "entity_id": int(entity["id"]),
        "is_npc": true,
    }

func _load_visual() -> void:
    var raw_visual = entity.get("visual")
    assert(raw_visual is Dictionary, "v2 NPC 缺少 visual: id=%d" % int(entity.get("id", 0)))
    var visual := raw_visual as Dictionary
    var visual_type := str(visual.get("type", ""))
    if visual_type == "none":
        return
    if visual_type == "static":
        _append_frame_id(int(visual.get("frame_id", 0)))
        visible = true
        return
    if visual_type == "pet" or visual_type == "character":
        var resource := SaMapNpcResourceV2.resolve(visual)
        assert(not resource.has("error"), "v2 NPC 动画资源无效: id=%d %s" % [int(entity.get("id", 0)), str(resource.get("error", ""))])
        for frame_id in resource["frames"]:
            frame_ids.append(int(frame_id))
        duration_ms = maxi(1, roundi(float(frame_ids.size()) * 1000.0 / float(resource["fps"])))
        loops = true
        resource_atlas = resource["atlas"] as Texture2D
        resource_frames = resource["frame_by_id"] as Dictionary
        visible = true
        return
    assert(visual_type == "animation_set", "v2 NPC 视觉类型不支持: %s" % visual_type)
    var raw_actions = visual.get("actions")
    assert(raw_actions is Array and not raw_actions.is_empty(), "v2 NPC 动画集合为空: id=%d" % int(entity.get("id", 0)))
    var action_index := int(visual.get("default_action_index", -1))
    assert(action_index >= 0 and action_index < raw_actions.size(), "v2 NPC 默认动作索引越界: id=%d" % int(entity.get("id", 0)))
    var raw_action = raw_actions[action_index]
    assert(raw_action is Dictionary, "v2 NPC 默认动作必须是对象: id=%d" % int(entity.get("id", 0)))
    var action := raw_action as Dictionary
    var raw_frames = action.get("frames")
    assert(raw_frames is Array and not raw_frames.is_empty(), "v2 NPC 默认动作帧为空: id=%d" % int(entity.get("id", 0)))
    for raw_frame_id in raw_frames as Array:
        _append_frame_id(int(raw_frame_id))
    duration_ms = int(action.get("duration_ms", 0))
    loops = bool(action.get("loop", false))
    assert(duration_ms > 0, "v2 NPC 动作持续时间非法: id=%d" % int(entity.get("id", 0)))
    visible = true

func _append_frame_id(frame_id: int) -> void:
    assert(frame_id > 0 and map_data.frame_by_id.has(frame_id), "v2 NPC 引用帧不存在: id=%d, frame=%d" % [int(entity.get("id", 0)), frame_id])
    frame_ids.append(frame_id)
