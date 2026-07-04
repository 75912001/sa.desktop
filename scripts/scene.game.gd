extends Control

# GameScene 只展示一个已经由服务器确认上线的角色.
# MainWindow 会按角色槽位缓存多个 GameScene 实例, 因此这里必须使用 initialize() 注入的角色记录,
# 不能再从账号档案里默认选择第一个角色.
const CHARACTER_POSITION := Vector2(400, 360)

var status_label: Label
var info_label: Label
var character_root: Node2D
var character_player: CharacterFramePlayer
var character_slot_index := -1
var character_record = null

func initialize(slot_index: int, online_character_record) -> void:
    assert(slot_index >= 0, "角色槽位下标非法: %d" % slot_index)
    assert(online_character_record != null and int(online_character_record.get_uuid()) != 0, "GameScene 缺少有效上线角色记录.")

    character_slot_index = slot_index
    character_record = online_character_record

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_ui()
    assert(character_record != null, "GameScene 必须先 initialize(slot_index, character_record) 再加入场景树.")
    _show_character()
    _set_status("自动遇敌由 online 推送开战.")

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
    assert(character_record != null and int(character_record.get_uuid()) != 0, "GameScene 缺少有效角色记录.")

    var character_id := int(character_record.get_asset_id())
    assert(Share.is_character_id(character_id), "角色资源 ID 非法: %d" % character_id)

    var asset_records: Dictionary = character_record.get_asset_id_record_map()
    var character_entry: ConfigCharacter.Entry = GCfgMgr.character_config.get_by_id(character_id)
    assert(character_entry != null, "角色配置不存在: %d" % character_id)

    info_label.text = "%s  角色:%s  HP:%s 活力:%s 腕力:%s 耐力:%s 敏捷:%s" % [
        str(character_record.get_nick()),
        character_entry.name,
        str(_character_hp(asset_records)),
        _asset_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Vitality),
        _asset_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Strength),
        _asset_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Toughness),
        _asset_record_value(asset_records, GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Dexterity),
    ]
    _set_status("槽位 %d 角色已进入游戏." % (character_slot_index + 1))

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

func _asset_record_value(asset_records: Dictionary, key: int) -> String:
    return str(int(asset_records.get(key, 0)))

func _character_hp(asset_records: Dictionary) -> int:
    var vitality := int(asset_records.get(GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Vitality, 0))
    var strength := int(asset_records.get(GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Strength, 0))
    var toughness := int(asset_records.get(GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Toughness, 0))
    var dexterity := int(asset_records.get(GPB.AssetIDRecord.AssetIDRecord_Character_Attributes_Dexterity, 0))
    return vitality * 4 + strength + toughness + dexterity

func _set_status(text: String) -> void:
    status_label.text = text
