class_name SaMapRendererV2
extends Node2D

const DEFAULT_WORKSPACE_ROOT := "res://map"
const MARINAS_CHIEF_HOUSE_MAP_ID := 2006

var map_data: SaMapDataV2
var map_position := Vector2i.ZERO
var map_layer: SaMapLayerV2
var actor_visual: FramePlayer
var npc_visuals: Array[SaMapNpcVisualV2] = []

func initialize(
    workspace_root: String = DEFAULT_WORKSPACE_ROOT,
    target_map_id: int = MARINAS_CHIEF_HOUSE_MAP_ID,
    start_coordinate: Vector2i = Vector2i(-1, -1),
    map_actor_visual: FramePlayer = null
) -> void:
    assert(map_data == null, "v2 地图渲染器不能重复初始化.")
    var workspace := SaMapRuntimeV2.open(workspace_root)
    map_data = workspace.load_map(target_map_id, true)
    actor_visual = map_actor_visual
    for entity_order in range(map_data.npcs.size()):
        npc_visuals.append(SaMapNpcVisualV2.create(map_data, map_data.npcs[entity_order], entity_order))

    map_layer = SaMapLayerV2.new()
    map_layer.name = "OriginalWorldLayerV2"
    map_layer.z_index = -1
    add_child(map_layer)
    map_layer.initialize(map_data, npc_visuals, actor_visual)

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
    position = Vector2(Constants.WINDOW_SIZE) * 0.5 - map_data.map_anchor_continuous(coordinate)
    # 原版世界层每次使用人物连续地图坐标重建可见绘制顺序, 半格移动也必须立即重新提交.
    if map_layer != null and is_instance_valid(map_layer):
        map_layer.set_actor_coordinate(coordinate)

func get_cell_screen_anchor(coordinate: Vector2i) -> Vector2:
    assert(map_data != null, "v2 地图渲染器尚未初始化.")
    assert(map_data.is_valid_coordinate(coordinate), "v2 地图坐标越界: %s" % str(coordinate))
    return to_global(map_data.map_anchor(coordinate))

func get_map_coordinate_at_screen(screen_position: Vector2) -> Vector2i:
    assert(map_data != null, "v2 地图渲染器尚未初始化.")
    return map_data.coordinate_from_anchor(to_local(screen_position))

func get_map_id() -> int:
    assert(map_data != null, "v2 地图渲染器尚未初始化.")
    return map_data.map_id

func is_current_cell_walkable() -> bool:
    assert(map_data != null, "v2 地图渲染器尚未初始化.")
    return map_data.is_walkable(map_position)

func _process(delta: float) -> void:
    if map_data == null:
        return
    var changed := false
    for npc_visual in npc_visuals:
        changed = npc_visual.advance(delta * 1000.0) or changed
    if changed:
        map_layer.queue_redraw()
