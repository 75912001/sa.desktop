extends Control

# GameScene 消费 GRecord 中已经由登录流程准备好的角色, 并在透明窗口内展示角色站立动画.
# 后续真实游戏主界面可以继续挂在这个场景里, 主场景仍只负责切换内容场景.
const CHARACTER_POSITION := Vector2(400, 360)

var status_label: Label
var info_label: Label
var character_root: Node2D
var character_player: CharacterFramePlayer
var auto_encounter_controller

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_ui()
    _show_character()
    _start_auto_encounter_controller()

# 游戏场景也不绘制全屏背景, 只绘制文本和角色动画.
func _build_ui() -> void:
    var top_margin := MarginContainer.new()
    top_margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    top_margin.offset_bottom = 130
    top_margin.add_theme_constant_override("margin_left", 24)
    top_margin.add_theme_constant_override("margin_top", 18)
    top_margin.add_theme_constant_override("margin_right", 24)
    add_child(top_margin)

    var vbox := VBoxContainer.new()
    vbox.add_theme_constant_override("separation", 8)
    top_margin.add_child(vbox)

    var title := Label.new()
    title.text = "游戏场景"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vbox.add_child(title)

    info_label = Label.new()
    info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    vbox.add_child(info_label)

    status_label = Label.new()
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vbox.add_child(status_label)

    character_root = Node2D.new()
    character_root.position = CHARACTER_POSITION
    add_child(character_root)

func _show_character() -> void:
    assert(GRecord.account_record != null, "没有运行期账号档案.")

    var character_record = _default_character_record()
    assert(character_record != null, "没有角色记录.")

    var character_id := int(character_record.get_asset_id())
    assert(Share.is_character_id(character_id), "角色资源 ID 非法: %d" % character_id)

    var asset_records: Dictionary = character_record.get_asset_id_record_map()
    var character_entry: ConfigCharacter.Entry = GCfgMgr.character_config.get_by_id(character_id)
    assert(character_entry != null, "角色配置不存在: %d" % character_id)

    info_label.text = "%s  角色:%s  HP:%s 活力:%s 腕力:%s 耐力:%s 敏捷:%s" % [
        str(character_record.get_nick()),
        character_entry.name,
        _asset_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_HP),
        _asset_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Vitality),
        _asset_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Strength),
        _asset_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Toughness),
        _asset_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Dexterity),
    ]
    _set_status("角色已进入游戏.")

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

func _default_character_record():
    var character_list: Array = GRecord.account_record.get_character_record_list()
    assert(not character_list.is_empty(), "没有角色记录.")

    for character_record in character_list:
        if character_record != null and int(character_record.get_uuid()) != 0:
            return character_record
    return null

func _asset_record_value(asset_records: Dictionary, key: int) -> String:
    return str(int(asset_records.get(key, 0)))

func _set_status(text: String) -> void:
    status_label.text = text

# 自动遇敌入口临时关闭.
# 战斗权威后续在 server/online 实现后, 再从服务端战斗流程进入 CombatScene.
func _start_auto_encounter_controller() -> void:
    auto_encounter_controller = null
    _set_status("自动遇敌已临时关闭, 等待 online 战斗逻辑接入.")
