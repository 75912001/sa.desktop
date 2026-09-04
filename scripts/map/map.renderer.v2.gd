class_name SaMapRendererV2
extends Node2D

const DEFAULT_WORKSPACE_ROOT := "res://map"
const MARINAS_CHIEF_HOUSE_MAP_ID := 2006

signal bgm_target_changed(bgm_index: int)

var map_data: SaMapDataV2
var map_position := Vector2i.ZERO
var map_layer: SaMapLayerV2
var actor_visual: FramePlayer
var team_leader_visual: FramePlayer
var current_bgm_index := -1
var npc_visuals: Array[SaMapNpcVisualV2] = []

func initialize(
    workspace_root: String = DEFAULT_WORKSPACE_ROOT,
    target_map_id: int = MARINAS_CHIEF_HOUSE_MAP_ID,
    start_coordinate: Vector2i = Vector2i(-1, -1),
    map_actor_visual: FramePlayer = null,
    map_team_leader_visual: FramePlayer = null
) -> void:
    assert(map_data == null, "v2 地图渲染器不能重复初始化.")
    var workspace := SaMapRuntimeV2.open(workspace_root)
    map_data = workspace.load_map(target_map_id, true)
    actor_visual = map_actor_visual
    team_leader_visual = map_team_leader_visual
    for entity_order in range(map_data.npcs.size()):
        npc_visuals.append(SaMapNpcVisualV2.create(map_data, map_data.npcs[entity_order], entity_order))

    map_layer = SaMapLayerV2.new()
    map_layer.name = "OriginalWorldLayerV2"
    map_layer.z_index = -1
    add_child(map_layer)
    map_layer.initialize(map_data, npc_visuals, actor_visual, team_leader_visual)

    var initial_coordinate := start_coordinate
    if not map_data.is_valid_coordinate(initial_coordinate):
        initial_coordinate = map_data.default_position
    set_map_position(initial_coordinate)

func set_map_position(coordinate: Vector2i) -> void:
    assert(map_data != null, "v2 地图渲染器尚未初始化.")
    assert(map_data.is_valid_coordinate(coordinate), "v2 地图坐标越界: %s" % str(coordinate))
    map_position = coordinate
    set_map_view_position(Vector2(coordinate))

func set_map_view_position(coordinate: Vector2) -> void:
    assert(map_data != null, "v2 地图渲染器尚未初始化.")
    assert(
        coordinate.x >= 0.0 and coordinate.x <= float(map_data.width - 1)
        and coordinate.y >= 0.0 and coordinate.y <= float(map_data.height - 1),
        "v2 地图视点坐标越界: %s" % str(coordinate)
    )
    var continuous_position: Vector2 = (
        Vector2(Constants.WINDOW_SIZE) * 0.5
        - map_data.map_anchor_continuous(coordinate)
    )
    # 原版FUN_004412e0通过__ftol向0截断地图屏幕坐标, 不保留半像素位置.
    position = Vector2(int(continuous_position.x), int(continuous_position.y))
    # 世界层按当前地图坐标重建角色和 NPC 的可见绘制顺序.
    if map_layer != null and is_instance_valid(map_layer):
        map_layer.set_actor_coordinate(coordinate)
    _update_visible_bgm_target()

func _update_visible_bgm_target() -> void:
    var viewport_rect := get_viewport_rect()
    var visible_rect := Rect2(to_local(viewport_rect.position), to_local(viewport_rect.end) - to_local(viewport_rect.position))
    var next_bgm_index := map_data.get_visible_bgm_index(visible_rect)
    # 原版在当前视野没有 BGM 标记时继续播放已有音乐, 不把目标重置为空.
    if next_bgm_index < 0 or next_bgm_index == current_bgm_index:
        return
    current_bgm_index = next_bgm_index
    bgm_target_changed.emit(current_bgm_index)

func get_map_id() -> int:
    assert(map_data != null, "v2 地图渲染器尚未初始化.")
    return map_data.map_id

func get_npc_at_viewport_position(viewport_position: Vector2) -> Dictionary:
    if map_data == null or map_layer == null:
        return {}
    var viewport_rect := get_viewport_rect()
    var visible_rect := Rect2(to_local(viewport_rect.position), to_local(viewport_rect.end) - to_local(viewport_rect.position))
    var local_position := to_local(viewport_position)
    var entries := map_layer.get_ordered_world_entries(visible_rect, false)
    for index in range(entries.size() - 1, -1, -1):
        var entry := entries[index] as Dictionary
        if str(entry.get("kind", "")) != "npc":
            continue
        var command := entry["command"] as Dictionary
        if not (command["rect"] as Rect2).has_point(local_position):
            continue
        var entity_id := int(command.get("entity_id", 0))
        var entity = map_data.entity_by_id.get(entity_id)
        if entity is Dictionary:
            return (entity as Dictionary).duplicate(true)
    return {}


func set_local_team_leader(team_leader: bool) -> void:
    if map_layer != null and is_instance_valid(map_layer):
        map_layer.set_actor_team_leader(team_leader)


func _process(delta: float) -> void:
    if map_data == null:
        return
    var changed := false
    for npc_visual in npc_visuals:
        changed = npc_visual.advance(delta * 1000.0) or changed
    if changed:
        map_layer.queue_redraw()
