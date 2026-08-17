extends Control

const MapMovementControllerV2Script := preload("res://scripts/map/map.movement.controller.v2.gd")

# GameScene 只展示一个已经由服务器确认上线的角色.
# MainWindow 会按角色槽位缓存多个 GameScene 实例, 因此这里必须使用 initialize() 注入的角色记录,
# 不能再从账号档案里默认选择第一个角色.

var character_root: Node2D
var character_player: CharacterFramePlayer
var character_record = null
var map_renderer: SaMapRendererV2
var map_movement_controller = null
var local_map_coordinate := Vector2i(20, 16)

func initialize(slot_index: int, online_character_record) -> void:
    assert(slot_index >= 0, "角色槽位下标非法: %d" % slot_index)
    assert(online_character_record != null and online_character_record.get_base() != null and int(online_character_record.get_base().get_uuid()) != 0, "GameScene 缺少有效上线角色记录.")

    character_record = online_character_record

# 游戏场景默认加载 v2 出生地图; 用户切换透明背景时只释放地图显示并保留本地地图坐标.
func _ready() -> void:
    # ContentRoot 是 Node2D, Control 锚点无法从父节点继承尺寸, 因此地图输入区域必须显式使用逻辑窗口大小.
    set_anchors_preset(Control.PRESET_TOP_LEFT)
    position = Vector2.ZERO
    size = Vector2(Constants.WINDOW_SIZE)
    assert(character_record != null, "GameScene 必须先 initialize(slot_index, character_record) 再加入场景树.")
    character_root = Node2D.new()
    add_child(character_root)
    if not GRecord.character_effective_attribute_changed.is_connected(_on_character_effective_attribute_changed):
        GRecord.character_effective_attribute_changed.connect(_on_character_effective_attribute_changed)
    if not GTrayConfig.map_display_mode_changed.is_connected(_on_map_display_mode_changed):
        GTrayConfig.map_display_mode_changed.connect(_on_map_display_mode_changed)
    _show_character()
    _apply_map_display_mode(GTrayConfig.get_map_display_mode())
    _center_character_visual()

func _show_character() -> void:
    assert(GRecord.account_record != null, "没有运行期账号档案.")
    assert(character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) != 0, "GameScene 缺少有效角色记录.")
    var base_record = character_record.get_base()

    var character_id := int(base_record.get_asset_id())
    assert(Share.is_character_id(character_id), "角色资源 ID 非法: %d" % character_id)
    var effective_attribute = GRecord.get_character_effective_attribute(int(base_record.get_uuid()))
    var weapon_type := GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
    if effective_attribute != null:
        weapon_type = int(effective_attribute.get_weapon_type())

    character_player = CharacterFramePlayer.new()
    # 游戏页按角色资源原始尺寸 100% 显示, 不额外放大.
    character_player.scale = Vector2.ONE
    character_root.add_child(character_player)
    character_player.play_character(
        character_id,
        weapon_type,
        GPB.AssetDirection.AssetDirection_Down,
        GPB.CharacterAction.CharacterAction_Stand,
        Vector2.ZERO
    )
    _center_character_visual()

func _on_character_effective_attribute_changed(character_uuid: int) -> void:
    if character_player == null or character_record == null or character_record.get_base() == null:
        return
    if int(character_record.get_base().get_uuid()) != character_uuid:
        return
    var effective_attribute = GRecord.get_character_effective_attribute(character_uuid)
    if effective_attribute == null:
        return
    if map_movement_controller != null and is_instance_valid(map_movement_controller):
        map_movement_controller.set_weapon_type(int(effective_attribute.get_weapon_type()))
    else:
        character_player.play_character(
            int(character_record.get_base().get_asset_id()),
            int(effective_attribute.get_weapon_type()),
            GPB.AssetDirection.AssetDirection_Down,
            GPB.CharacterAction.CharacterAction_Stand,
            Vector2.ZERO
        )
    _center_character_visual()

func _center_character_visual() -> void:
    if map_renderer != null and is_instance_valid(map_renderer):
        # 地图模式以角色脚底为地图坐标锚点, 不能继续按透明桌宠模式居中整张可见帧.
        character_root.position = Vector2(Constants.WINDOW_SIZE) * 0.5 - character_player.position
        return
    var frame_rect := character_player.get_current_frame_rect()
    assert(frame_rect.has_area(), "普通场景角色站立首帧缺少有效可见矩形.")
    # 角色资源原点是脚底锚点, 不能直接把锚点放到窗口中心; 这里按首帧可见矩形校正实际画面中心.
    character_root.position = (
        Vector2(Constants.WINDOW_SIZE) * 0.5
        - character_player.position
        - frame_rect.get_center()
    )

func _on_map_display_mode_changed(mode: String) -> void:
    _apply_map_display_mode(mode)
    if character_player != null:
        _center_character_visual()

func _input(event: InputEvent) -> void:
    if map_movement_controller == null or not is_instance_valid(map_movement_controller):
        return
    if map_movement_controller.handle_pointer_input(event):
        get_viewport().set_input_as_handled()

func _apply_map_display_mode(mode: String) -> void:
    assert(GTrayConfig.MAP_DISPLAY_MODES.has(mode), "地图显示模式非法: %s" % mode)
    if mode == GTrayConfig.MAP_DISPLAY_MODE_TRANSPARENT:
        if map_movement_controller != null and is_instance_valid(map_movement_controller):
            local_map_coordinate = map_movement_controller.stop_and_get_reached_coordinate()
            map_movement_controller.queue_free()
        map_movement_controller = null
        if map_renderer != null and is_instance_valid(map_renderer):
            map_renderer.queue_free()
        map_renderer = null
        if character_player != null:
            character_player.visible = true
        return

    assert(mode == GTrayConfig.MAP_DISPLAY_MODE_MARINAS, "尚未实现地图显示模式: %s" % mode)
    if map_renderer != null and is_instance_valid(map_renderer):
        character_player.visible = false
        return
    map_renderer = SaMapRendererV2.new()
    map_renderer.name = "MapRendererV2"
    add_child(map_renderer)
    map_renderer.initialize(
        SaMapRendererV2.DEFAULT_WORKSPACE_ROOT,
        SaMapRendererV2.MARINAS_CHIEF_HOUSE_MAP_ID,
        local_map_coordinate,
        character_player
    )
    # 地图模式由原版世界层绘制同一个动画播放器的当前帧, 原节点继续推进动画但不能重复出图.
    character_player.visible = false
    map_movement_controller = MapMovementControllerV2Script.new()
    map_movement_controller.name = "MapMovementControllerV2"
    add_child(map_movement_controller)
    map_movement_controller.initialize(
        map_renderer,
        character_player,
        self,
        int(character_record.get_base().get_asset_id()),
        _current_weapon_type(),
        local_map_coordinate
    )

func _current_weapon_type() -> int:
    var effective_attribute = GRecord.get_character_effective_attribute(
        int(character_record.get_base().get_uuid())
    )
    if effective_attribute == null:
        return GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
    return int(effective_attribute.get_weapon_type())
