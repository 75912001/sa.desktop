class_name SaMapLayerV2
extends Node2D

var map_data: SaMapDataV2
var npc_visuals: Array[SaMapNpcVisualV2] = []
var actor_visual: FramePlayer
var team_leader_visual: FramePlayer
var actor_team_leader := false
var visual_entries: Array[Dictionary] = []
var actor_coordinate := Vector2.ZERO
var actor_draw_offset := Vector2.ZERO # 只补偿本人的镜头取整误差, 不改变逻辑坐标或遮挡锚点.
var remote_actor_visuals: Dictionary = {}

func initialize(
    data: SaMapDataV2,
    map_npc_visuals: Array[SaMapNpcVisualV2] = [],
    map_actor_visual: FramePlayer = null,
    map_team_leader_visual: FramePlayer = null
) -> void:
    assert(data != null, "v2 地图绘制层缺少地图数据.")
    # 原版地图逐像素绘制; 图集透明边缘必须使用最近邻采样, 避免移动时出现地板黑缝.
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    map_data = data
    npc_visuals = map_npc_visuals
    actor_visual = map_actor_visual
    team_leader_visual = map_team_leader_visual
    if actor_visual != null and not actor_visual.frame_entered.is_connected(_on_actor_frame_entered):
        actor_visual.frame_entered.connect(_on_actor_frame_entered)
    if team_leader_visual != null and not team_leader_visual.frame_entered.is_connected(_on_actor_frame_entered):
        team_leader_visual.frame_entered.connect(_on_actor_frame_entered)
    queue_redraw()

func set_actor_coordinate(coordinate: Vector2, draw_offset := Vector2.ZERO) -> void:
    assert(map_data != null, "v2 地图绘制层尚未初始化.")
    assert(
        coordinate.x >= 0.0 and coordinate.x <= float(map_data.width - 1)
        and coordinate.y >= 0.0 and coordinate.y <= float(map_data.height - 1),
        "v2 世界绘制人物坐标越界: %s" % str(coordinate)
    )
    actor_coordinate = coordinate
    actor_draw_offset = draw_offset
    queue_redraw()


func set_actor_team_leader(team_leader: bool) -> void:
    actor_team_leader = team_leader
    queue_redraw()

func set_remote_actor_visuals(actors: Dictionary) -> void:
    remote_actor_visuals = actors
    for actor in actors.values():
        var visual = actor.get("visual")
        if visual != null and not visual.frame_entered.is_connected(_on_actor_frame_entered):
            visual.frame_entered.connect(_on_actor_frame_entered)
    queue_redraw()


func count_visible_commands(visible_rect: Rect2) -> int:
    assert(map_data != null, "v2 地图绘制层尚未初始化.")
    var count := 0
    for command in map_data.draw_commands:
        if not bool(command["is_building"]) and (command["rect"] as Rect2).intersects(visible_rect):
            count += 1
    return count + get_ordered_world_entries(visible_rect, false).size()

func get_ordered_world_entries(visible_rect: Rect2, load_textures: bool) -> Array[Dictionary]:
    assert(map_data != null, "v2 地图绘制层尚未初始化.")
    var dynamic_entries: Array[Dictionary] = []
    var actor_entry := _make_actor_entry()
    if not actor_entry.is_empty() and ((actor_entry["command"] as Dictionary)["rect"] as Rect2).intersects(visible_rect):
        dynamic_entries.append(actor_entry)
    for remote_actor in remote_actor_visuals.values():
        var remote_entry := _make_remote_actor_entry(remote_actor)
        if not remote_entry.is_empty() and ((remote_entry["command"] as Dictionary)["rect"] as Rect2).intersects(visible_rect):
            dynamic_entries.append(remote_entry)
    for npc_visual in npc_visuals:
        if not npc_visual.visible:
            continue
        var npc_command := npc_visual.get_draw_command(load_textures)
        if not (npc_command["rect"] as Rect2).intersects(visible_rect):
            continue
        var npc_coordinate := Vector2(npc_visual.coordinate)
        dynamic_entries.append({
            "kind": "npc",
            "map_coordinate": npc_coordinate,
            "screen_anchor": map_data.map_anchor_continuous(npc_coordinate),
            "source_order": npc_visual.source_order,
            "command": npc_command,
        })

    var building_commands: Array[Dictionary] = []
    for command in map_data.draw_commands:
        if not bool(command["is_building"]):
            continue
        if (command["rect"] as Rect2).intersects(visible_rect):
            building_commands.append(command)
    visual_entries = map_data.build_original_world_entries(dynamic_entries, building_commands)
    return visual_entries

func _draw() -> void:
    if map_data == null:
        return
    var viewport_rect := get_viewport_rect()
    var local_top_left := to_local(viewport_rect.position)
    var local_bottom_right := to_local(viewport_rect.end)
    var visible_rect := Rect2(local_top_left, local_bottom_right - local_top_left)
    for command in map_data.draw_commands:
        if not bool(command["is_building"]):
            _draw_command_if_visible(command, visible_rect)
    for entry in get_ordered_world_entries(visible_rect, true):
        var command := entry["command"] as Dictionary
        _draw_command_if_visible(command, visible_rect)
        if bool(entry.get("team_leader", false)):
            _draw_team_leader_marker(command, visible_rect)

func _make_actor_entry() -> Dictionary:
    if actor_visual == null:
        return {}
    var frame_data := actor_visual.get_current_frame_draw_data()
    if frame_data.is_empty():
        return {}
    var actor_anchor := map_data.map_anchor_continuous(actor_coordinate)
    var region := frame_data["region"] as Rect2
    var actor_command := {
        "frame_id": int(frame_data["frame_id"]),
        "texture": frame_data["texture"],
        "region": region,
        "rect": Rect2(actor_anchor + actor_draw_offset + (frame_data["top_left_from_anchor"] as Vector2), region.size),
        "is_actor": true,
    }
    return {
        "kind": "actor",
        "map_coordinate": actor_coordinate,
        "screen_anchor": actor_anchor,
        "source_order": -1,
        "command": actor_command,
        "team_leader": actor_team_leader,
    }

func _make_remote_actor_entry(actor: Dictionary) -> Dictionary:
    var visual = actor.get("visual")
    if visual == null:
        return {}
    var frame_data := visual.get_current_frame_draw_data() as Dictionary
    if frame_data.is_empty():
        return {}
    var coordinate: Vector2 = actor.get("coordinate", Vector2.ZERO)
    var anchor := map_data.map_anchor_continuous(coordinate)
    var region := frame_data["region"] as Rect2
    return {
        "kind": "actor",
        "map_coordinate": coordinate,
        "screen_anchor": anchor,
        "source_order": -1,
        "team_leader": bool(actor.get("team_leader", false)),
        "command": {
            "frame_id": int(frame_data["frame_id"]),
            "texture": frame_data["texture"],
            "region": region,
            "rect": Rect2(anchor + (frame_data["top_left_from_anchor"] as Vector2), region.size),
            "is_actor": true,
        },
    }


func _on_actor_frame_entered(_frame_number: int, _frame_id: int) -> void:
    queue_redraw()

func _draw_team_leader_marker(actor_command: Dictionary, visible_rect: Rect2) -> void:
    if team_leader_visual == null:
        return
    var frame_data := team_leader_visual.get_current_frame_draw_data()
    if frame_data.is_empty():
        return
    var actor_rect := actor_command["rect"] as Rect2
    var marker_region := frame_data["region"] as Rect2
    var marker_anchor := Vector2(actor_rect.get_center().x, actor_rect.position.y)
    var marker_rect := Rect2(marker_anchor + (frame_data["top_left_from_anchor"] as Vector2), marker_region.size)
    if marker_rect.intersects(visible_rect):
        draw_texture_rect_region(frame_data["texture"] as Texture2D, marker_rect, marker_region)

func _draw_command_if_visible(command: Dictionary, visible_rect: Rect2) -> void:
    var target_rect := command["rect"] as Rect2
    if not target_rect.intersects(visible_rect):
        return
    var texture := command.get("texture") as Texture2D
    assert(texture != null, "v2 地图绘制命令缺少纹理: frame=%d" % int(command["frame_id"]))
    draw_texture_rect_region(texture, target_rect, command["region"] as Rect2)
