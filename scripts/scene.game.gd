extends Control

# GameScene 只展示一个已经由服务器确认上线的角色.
# MainWindow 会按角色槽位缓存多个 GameScene 实例, 因此这里必须使用 initialize() 注入的角色记录,
# 不能再从账号档案里默认选择第一个角色.

var character_root: Node2D
var character_player: CharacterFramePlayer
var character_record = null

func initialize(slot_index: int, online_character_record) -> void:
    assert(slot_index >= 0, "角色槽位下标非法: %d" % slot_index)
    assert(online_character_record != null and online_character_record.get_base() != null and int(online_character_record.get_base().get_uuid()) != 0, "GameScene 缺少有效上线角色记录.")

    character_record = online_character_record

# 游戏场景不绘制全屏背景或信息文字, 只显示角色动画.
func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    assert(character_record != null, "GameScene 必须先 initialize(slot_index, character_record) 再加入场景树.")
    character_root = Node2D.new()
    add_child(character_root)
    _show_character()

func _show_character() -> void:
    assert(GRecord.account_record != null, "没有运行期账号档案.")
    assert(character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) != 0, "GameScene 缺少有效角色记录.")
    var base_record = character_record.get_base()

    var character_id := int(base_record.get_asset_id())
    assert(Share.is_character_id(character_id), "角色资源 ID 非法: %d" % character_id)

    character_player = CharacterFramePlayer.new()
    # 游戏页按角色资源原始尺寸 100% 显示, 不额外放大.
    character_player.scale = Vector2.ONE
    character_root.add_child(character_player)
    character_player.play_character(
        character_id,
        GPB.CharacterWeaponType.CharacterWeaponType_Unarmed,
        GPB.AssetDirection.AssetDirection_Down,
        GPB.CharacterAction.CharacterAction_Stand,
        Vector2.ZERO
    )
    _center_character_visual()

func _center_character_visual() -> void:
    var frame_rect := character_player.get_current_frame_rect()
    assert(frame_rect.has_area(), "普通场景角色站立首帧缺少有效可见矩形.")
    # 角色资源原点是脚底锚点, 不能直接把锚点放到窗口中心; 这里按首帧可见矩形校正实际画面中心.
    character_root.position = (
        Vector2(Constants.WINDOW_SIZE) * 0.5
        - character_player.position
        - frame_rect.get_center()
    )
