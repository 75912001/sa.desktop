extends Control

const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")
const MOVE_BASE_TIME_PER_TILE := 200.0
const MOVE_SPEED := 1.0 # 首版与服务端固定倍率一致, 不使用角色战斗速度.
const MOVE_SEARCH_SIZE := 30
const FIELD_BUTTON_BACKGROUND_FRAME_ID := 338382
const FIELD_BUTTON_HOVER_COLOR := Color(0.25, 1.0, 0.2, 1.0)
const FIELD_BUTTON_HOVER_MIN_ALPHA := 0.42
const FIELD_BUTTON_HOVER_SECONDS := 0.65
const FIELD_BUTTON_SOUND_ID := 217
const TEAM_LEADER_SPRITE_ID := 8580
const FIELD_MENU_POSITION := Vector2(20, 18)
const FIELD_MENU_SIZE := Vector2(192, 240)
const FIELD_MENU_CLOSE_FRAME_ID := 347544
const NPC_CHALLENGE_DIALOG_POSITION := Vector2(96, 120)
const NPC_CHALLENGE_DIALOG_SIZE := Vector2(448, 240)
const NPC_SHOP_DIALOG_SIZE := Vector2(256, 144)
const NPC_SHOP_DIALOG_POSITION := Vector2(192, 168)
const NPC_SHOP_PAGE_POSITION := Vector2(104, 30)
const NPC_SHOP_PAGE_SIZE := Vector2(432, 420)
const NPC_SHOP_QUANTITY_POSITION := Vector2(100, 160)
const NPC_SHOP_QUANTITY_SIZE := Vector2(440, 160)
const NPC_SHOP_MAX_QUANTITY := 30
const NPC_SHOP_FRAME_ROWS := [
    [9152, 9153, 9153, 9154],
    [9155, 0, 0, 9157],
    [9158, 9159, 9159, 9160],
]
const FIELD_MENU_ROWS := [
    ["组　队:", "NO"],
    ["决　斗:", "NO"],
    ["交换名片:", "NO"],
    ["频　道:", "开　关"],
    ["交　易:", "NO"],
]
const FIELD_BUTTON_FRAMES := [
    ["MenuButton", 9219, 9220, "游戏设定"],
    ["CardExchangeButton", 9221, 9222, "交换名片"],
    ["JoinTeamButton", 9223, 9224, "加入队伍"],
]

# GameScene 只展示一个已经由服务器确认上线的角色.
# MainWindow 会按角色槽位缓存多个 GameScene 实例, 因此这里必须使用 initialize() 注入的角色记录,
# 不能再从账号档案里默认选择第一个角色.

var character_root: Node2D
var character_player: CharacterFramePlayer
var team_leader_player: FramePlayer
var character_record = null
var character_slot_index := -1
var map_renderer: SaMapRendererV2
var local_map_id := SaMapRendererV2.MARINAS_CHIEF_HOUSE_MAP_ID
var local_map_coordinate := Vector2i(-1, -1)
var move_path: Array[Vector2i] = []
var move_directions: Array[int] = []
var move_step_index := 0
var move_route_elapsed_ms := 0.0
var move_step_due_ms: Array[int] = []
var move_visual_origin := Vector2.ZERO
var move_visual_start_ms := 0.0
var pending_stop_direction := -1
var active_move_target := Vector2i(-1, -1)
var queued_move_target := Vector2i(-1, -1)
var confirmed_move_coordinate := Vector2i(-1, -1)
var character_direction := GPB.AssetDirection.AssetDirection_Down
var character_action := GPB.CharacterAction.CharacterAction_Stand
var map_hover_active := false
var remote_actors: Dictionary = {}
var joined_team_leader_identity := ""
var field_button_bar: Control
var map_location_label: Label
var field_button_hint: Label
var hovered_field_button: TextureButton
var field_button_hover_tween: Tween
var field_button_sound_player: AudioStreamPlayer
var field_menu: Control
var hovered_field_menu_option: Control
var field_menu_hover_tween: Tween
var field_setting_pending_key := ""
var npc_shop_dialog: Control
var npc_shop_line: Label
var npc_shop_page: Control
var npc_shop_page_background: TextureRect
var npc_shop_page_title: Label
var npc_shop_promotion: Label
var npc_shop_reputation: Label
var npc_shop_gold: Label
var npc_shop_silver: Label
var npc_shop_money: Label
var npc_shop_item_name: Label
var npc_shop_item_price: Label
var npc_shop_item_icon: TextureRect
var npc_shop_item_description: Label
var npc_shop_quantity_dialog: Control
var npc_shop_quantity_prompt: Label
var npc_shop_quantity_item_name: Label
var npc_shop_quantity_count: Label
var npc_shop_quantity_cost: Label
var npc_shop_quantity_reputation: Label
var npc_shop_quantity_money: Label
var npc_shop_quantity_down_button: TextureButton
var npc_shop_quantity_up_button: TextureButton
var npc_shop_quantity_ok_button: TextureButton
var npc_shop_quantity := 1
var npc_shop_purchase_pending := false
var npc_shop_hover_tween: Tween
var npc_shop_option_hover_tween: Tween
var hovered_npc_shop_option: Control
var npc_shop_selection: Dictionary = {}
var npc_challenge_dialog: Control
var npc_challenge_line: Label
var npc_challenge_previous_button: Button
var npc_challenge_next_button: Button
var npc_challenge_confirm_button: Button
var npc_challenge_cancel_button: Button
var hovered_npc_challenge_button: Button
var npc_challenge_hover_tween: Tween
var npc_challenge_lines: Array[String] = []
var npc_challenge_page := 0
var npc_challenge_request: Dictionary = {}

func initialize(slot_index: int, online_character_record) -> void:
    assert(slot_index >= 0, "角色槽位下标非法: %d" % slot_index)
    assert(online_character_record != null and online_character_record.get_base() != null and int(online_character_record.get_base().get_uuid()) != 0, "GameScene 缺少有效上线角色记录.")

    character_slot_index = slot_index
    character_record = online_character_record

# 游戏主场景使用本地默认地图; 可进入地图 ID 由 Tray 会话运行态维护, 不从角色档案恢复.
func _ready() -> void:
    # ContentRoot 是 Node2D, Control 锚点无法从父节点继承尺寸, 因此地图输入区域必须显式使用逻辑窗口大小.
    set_anchors_preset(Control.PRESET_TOP_LEFT)
    position = Vector2.ZERO
    size = Vector2(Constants.WINDOW_SIZE)
    mouse_entered.connect(_on_map_mouse_entered)
    mouse_exited.connect(_on_map_mouse_exited)
    assert(character_record != null, "GameScene 必须先 initialize(slot_index, character_record) 再加入场景树.")
    character_root = Node2D.new()
    add_child(character_root)
    if not GRecord.character_effective_attribute_changed.is_connected(_on_character_effective_attribute_changed):
        GRecord.character_effective_attribute_changed.connect(_on_character_effective_attribute_changed)
    if not GTrayConfig.display_mode_changed.is_connected(_on_display_mode_changed):
        GTrayConfig.display_mode_changed.connect(_on_display_mode_changed)
    GTray.character_map_changed.connect(_on_character_map_changed)
    GTray.character_setting_set_completed.connect(_on_field_setting_completed)
    GTray.character_setting_set_failed.connect(_on_field_setting_failed)
    GTray.character_setting_session_reset.connect(_on_field_setting_session_reset)
    GTray.shop_purchase_completed.connect(_on_npc_shop_purchase_completed)
    GTray.shop_purchase_failed.connect(_on_npc_shop_purchase_failed)
    GTray.shop_purchase_session_reset.connect(_on_npc_shop_purchase_session_reset)
    _show_character()
    var leader_sprite := GCfgMgr.common_sprite_config.get_by_id(TEAM_LEADER_SPRITE_ID)
    assert(leader_sprite != null, "地图队长标记配置不存在: %d." % TEAM_LEADER_SPRITE_ID)
    team_leader_player = FramePlayer.new()
    team_leader_player.name = "TeamLeaderPlayer"
    team_leader_player.visible = false # 动画照常推进, 画面由地图世界层按人物顺序绘制.
    character_root.add_child(team_leader_player)
    team_leader_player.play(leader_sprite.get_atlas(), leader_sprite.frame_table.frame_by_id,
        leader_sprite.frame_ids, Constants.ANIMATION_DEFAULT_SPEED, true)
    _create_field_button_bar()
    _create_map_location_label()
    _create_field_button_hint()
    _create_field_menu()
    _create_npc_challenge_dialog()
    _create_npc_shop_dialog()
    field_button_sound_player = AudioStreamPlayer.new()
    field_button_sound_player.name = "FieldButtonSoundPlayer"
    field_button_sound_player.stream = OriginalAudioCatalog.sfx_stream(FIELD_BUTTON_SOUND_ID)
    assert(field_button_sound_player.stream != null, "地图按钮原版点击音效不存在: %d." % FIELD_BUTTON_SOUND_ID)
    add_child(field_button_sound_player)
    _apply_display_mode(GTrayConfig.get_display_mode())
    _center_character_visual()
    var gateway = GTray.gateway_client
    if gateway != null:
        gateway.map_movement_snapshot_received.connect(_on_map_movement_snapshot_received)
        gateway.move_path_accepted.connect(_on_move_path_accepted)
        gateway.move_path_rejected.connect(_on_move_path_rejected)
        gateway.move_sync_received.connect(_on_move_sync_received)
        gateway.entity_stop_received.connect(_on_entity_stop_received)
        gateway.entity_move_received.connect(_on_entity_move_received)
    var map_state := GTray.get_character_map_state(get_character_uuid())
    var confirmed_map_id := int(map_state.get("map_id", 0))
    if confirmed_map_id > 0 and confirmed_map_id != local_map_id:
        _switch_map(confirmed_map_id)
    elif confirmed_map_id == 0:
        GTray.request_character_map_enter(get_character_uuid(), local_map_id)
    _sync_remote_actors()

func _show_character() -> void:
    assert(GRecord.account_record != null, "没有运行期账号档案.")
    assert(character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) != 0, "GameScene 缺少有效角色记录.")
    var base_record = character_record.get_base()

    var character_id := int(base_record.get_asset_id())
    assert(Share.is_character_id(character_id), "角色资源 ID 非法: %d" % character_id)
    var effective_attribute = GRecord.get_character_effective_attribute(int(base_record.get_uuid()))
    var weapon_type: int = GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
    if effective_attribute != null:
        weapon_type = int(effective_attribute.get_weapon_type())

    character_player = CharacterFramePlayer.new()
    # 游戏页按角色资源原始尺寸 100% 显示, 不额外放大.
    character_player.scale = Vector2.ONE
    character_root.add_child(character_player)
    character_player.play_character(
        character_id,
        weapon_type,
        character_direction,
        character_action,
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
    character_player.play_character(
        int(character_record.get_base().get_asset_id()),
        int(effective_attribute.get_weapon_type()),
        character_direction,
        character_action,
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

func _on_display_mode_changed(mode: String) -> void:
    _apply_display_mode(mode)
    if character_player != null:
        _center_character_visual()

func _create_field_button_bar() -> void:
    field_button_bar = Control.new()
    field_button_bar.name = "FieldButtonBar"
    field_button_bar.position = Vector2.ZERO
    field_button_bar.z_index = 100
    field_button_bar.mouse_filter = Control.MOUSE_FILTER_PASS
    add_child(field_button_bar)

    var background := TextureRect.new()
    background.name = "Background"
    background.texture = _field_button_texture(FIELD_BUTTON_BACKGROUND_FRAME_ID)
    background.size = background.texture.get_size()
    background.mouse_filter = Control.MOUSE_FILTER_PASS
    field_button_bar.size = background.size
    field_button_bar.add_child(background)

    # 原版按钮每格宽31px, 第一格距底板左上角4px; 底板剩余区域留给后续按钮.
    for button_index in range(FIELD_BUTTON_FRAMES.size()):
        var frame_ids: Array = FIELD_BUTTON_FRAMES[button_index]
        var button := TextureButton.new()
        button.name = str(frame_ids[0])
        button.texture_normal = _field_button_texture(int(frame_ids[1]))
        button.texture_pressed = _field_button_texture(int(frame_ids[2]))
        button.position = Vector2(4 + button_index * 31, 4)
        button.size = button.texture_normal.get_size()
        button.mouse_filter = Control.MOUSE_FILTER_STOP
        field_button_bar.add_child(button)
        _add_field_hover_frame(button)
        button.mouse_entered.connect(_on_field_button_mouse_entered.bind(button, str(frame_ids[3])))
        button.mouse_exited.connect(_on_field_button_mouse_exited.bind(button))
        button.pressed.connect(_on_field_button_pressed.bind(button_index))

func _create_map_location_label() -> void:
    # 左上角按钮栏占据顶部54px, 地图信息放在其下方并以整个游戏画面水平居中.
    map_location_label = Label.new()
    map_location_label.name = "MapLocationLabel"
    map_location_label.position = Vector2(0, 56)
    map_location_label.size = Vector2(Constants.WINDOW_SIZE.x, 24)
    map_location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_location_label.z_index = 103
    map_location_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    map_location_label.add_theme_color_override("font_color", Color.WHITE)
    map_location_label.add_theme_color_override("font_outline_color", Color.BLACK)
    map_location_label.add_theme_constant_override("outline_size", 2)
    map_location_label.add_theme_font_size_override("font_size", 16)
    map_location_label.visible = false
    add_child(map_location_label)

func _refresh_map_location_label() -> void:
    if map_renderer == null or local_map_coordinate.x < 0 or local_map_coordinate.y < 0:
        map_location_label.visible = false
        return
    map_location_label.text = "%s [x:%d y:%d]" % [
        map_renderer.map_display_name, local_map_coordinate.x, local_map_coordinate.y
    ]
    map_location_label.visible = true

func _create_field_menu() -> void:
    field_menu = Control.new()
    field_menu.name = "FieldMenu"
    field_menu.position = FIELD_MENU_POSITION
    field_menu.size = FIELD_MENU_SIZE
    field_menu.z_index = 102
    field_menu.mouse_filter = Control.MOUSE_FILTER_STOP
    field_menu.visible = false
    add_child(field_menu)

    # 上下中间帧各裁去2px: 顶部向下对齐, 底部向上对齐, 其余帧按64x48网格拼接.
    for row in range(5):
        for column in range(3):
            var frame_id := 9152 + column if row == 0 else (9158 + column if row == 4 else 9155 + column)
            var piece := TextureRect.new()
            piece.name = "Frame%d_%d" % [row, column]
            piece.texture = _field_button_texture(frame_id)
            piece.position = Vector2(column * 64, row * 48 + (2 if row == 0 and column == 1 else 0))
            piece.size = piece.texture.get_size()
            piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
            field_menu.add_child(piece)

    for row in range(FIELD_MENU_ROWS.size()):
        var values: Array = FIELD_MENU_ROWS[row]
        var option := Control.new()
        option.name = "Row%dOption" % row
        option.position = Vector2(17, 20 + row * 30)
        option.size = Vector2(158, 24)
        option.mouse_filter = Control.MOUSE_FILTER_STOP
        field_menu.add_child(option)
        for column in range(2):
            var label := Label.new()
            label.name = "Row%dText%d" % [row, column]
            label.text = str(values[column])
            label.position = Vector2(1 if column == 0 else 95, 0)
            label.size = Vector2(92 if column == 0 else 63, 24)
            label.mouse_filter = Control.MOUSE_FILTER_IGNORE
            label.add_theme_color_override("font_color", Color.WHITE)
            label.add_theme_color_override("font_outline_color", Color.BLACK)
            label.add_theme_constant_override("outline_size", 1)
            label.add_theme_font_size_override("font_size", 16)
            option.add_child(label)
        _add_field_hover_frame(option)

    var close_button := TextureButton.new()
    close_button.name = "CloseButton"
    close_button.texture_normal = _field_button_texture(FIELD_MENU_CLOSE_FRAME_ID)
    close_button.position = Vector2(56, 205)
    close_button.size = close_button.texture_normal.get_size()
    close_button.mouse_filter = Control.MOUSE_FILTER_STOP
    close_button.focus_mode = Control.FOCUS_NONE
    close_button.pressed.connect(_on_field_menu_close_pressed)
    field_menu.add_child(close_button)
    _add_field_hover_frame(close_button)

func _add_field_hover_frame(target: Control) -> void:
    var hover_frame := Panel.new()
    hover_frame.name = "HoverFrame"
    hover_frame.size = target.size
    hover_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var hover_style := StyleBoxFlat.new()
    hover_style.bg_color = Color.TRANSPARENT
    hover_style.border_color = FIELD_BUTTON_HOVER_COLOR
    hover_style.set_border_width_all(2)
    hover_style.set_corner_radius_all(2)
    hover_frame.add_theme_stylebox_override("panel", hover_style)
    hover_frame.visible = false
    target.add_child(hover_frame)

func _start_field_hover(hover_frame: Panel) -> Tween:
    hover_frame.modulate.a = FIELD_BUTTON_HOVER_MIN_ALPHA
    hover_frame.visible = true
    var tween := create_tween().set_loops()
    tween.tween_property(hover_frame, "modulate:a", 1.0, FIELD_BUTTON_HOVER_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    tween.tween_property(hover_frame, "modulate:a", FIELD_BUTTON_HOVER_MIN_ALPHA, FIELD_BUTTON_HOVER_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    return tween

func _create_field_button_hint() -> void:
    field_button_hint = Label.new()
    field_button_hint.name = "FieldButtonHint"
    field_button_hint.position = Vector2(4, Constants.WINDOW_SIZE.y - 26)
    field_button_hint.size = Vector2(300, 24)
    field_button_hint.z_index = 101
    field_button_hint.mouse_filter = Control.MOUSE_FILTER_PASS
    field_button_hint.add_theme_color_override("font_color", Color.WHITE)
    field_button_hint.add_theme_color_override("font_outline_color", Color.BLACK)
    field_button_hint.add_theme_constant_override("outline_size", 2)
    field_button_hint.add_theme_font_size_override("font_size", 16)
    field_button_hint.visible = false
    add_child(field_button_hint)

func _on_field_button_mouse_entered(button: TextureButton, hint: String) -> void:
    _clear_field_button_hover()
    hovered_field_button = button
    var hover_frame := button.get_node("HoverFrame") as Panel
    field_button_hover_tween = _start_field_hover(hover_frame)
    field_button_hint.text = hint
    field_button_hint.visible = true

func _on_field_button_mouse_exited(button: TextureButton) -> void:
    if hovered_field_button == button:
        _clear_field_button_hover()

func _on_field_button_pressed(button_index: int) -> void:
    if GTrayConfig.get_character_sound_enabled(get_character_uuid()):
        field_button_sound_player.play()
    if button_index == 0:
        _open_field_menu()
    elif button_index == 2:
        var character_uuid := get_character_uuid()
        if GTray.is_character_team_ordinary_member(character_uuid):
            GTray.request_character_team_leave(character_uuid)
        else:
            _join_facing_team_leader()

# NPC 对话按钮沿用原版通用选择音效, 遵守角色声音开关.
func _play_npc_button_sound() -> void:
    if GTrayConfig.get_character_sound_enabled(get_character_uuid()):
        field_button_sound_player.play()

# 地图队伍的首位固定为队长. 只向正前方相邻格的队长提交请求,
# 是否允许加入及双方状态仍由服务端作最终判定.
func _join_facing_team_leader() -> void:
    var character_uuid := get_character_uuid()
    var state := GTray.get_character_map_state(character_uuid)
    if int(state.get("map_id", 0)) == local_map_id and local_map_coordinate.x >= 0 and local_map_coordinate.y >= 0:
        for team in state.get("team_list", []) as Array:
            var members: Array = team if team is Array else team.get_character_list()
            if members.is_empty():
                continue
            var leader = members[0]
            var key = leader.get_character()
            if key == null or int(key.get_aid()) <= 0 or int(key.get_character_uuid()) <= 0:
                continue
            var target: Vector2i
            var actor = remote_actors.get(_remote_identity(key))
            if actor is Dictionary:
                if not (actor["path"] as Array).is_empty():
                    continue
                var coordinate := actor["coordinate"] as Vector2
                target = Vector2i(roundi(coordinate.x), roundi(coordinate.y))
            else:
                var movement = leader.get_movement()
                if movement == null or movement.get_position() == null:
                    continue
                var position = movement.get_position()
                target = Vector2i(int(position.get_x()), int(position.get_y()))
            var offset := target - local_map_coordinate
            if offset == Vector2i.ZERO or absi(offset.x) > 1 or absi(offset.y) > 1 or _direction_for_step(local_map_coordinate, target) != character_direction:
                continue
            GTray.request_character_team_join(character_uuid, int(key.get_aid()), int(key.get_character_uuid()))
            return
    field_button_hint.text = "前方没有可加入的队长."
    field_button_hint.visible = true

func _open_field_menu() -> void:
    _clear_field_button_hover()
    _refresh_field_menu_settings()
    field_button_bar.visible = false
    field_menu.visible = true

func _close_field_menu() -> void:
    _clear_field_menu_hover()
    field_button_hint.visible = false
    field_menu.visible = false
    field_button_bar.visible = GTrayConfig.get_display_mode() == GTrayConfig.DISPLAY_MODE_NORMAL

func _update_field_menu_hover(mouse_position: Vector2) -> void:
    var option: Control = field_menu.get_node("CloseButton") as Control
    if not option.get_global_rect().has_point(mouse_position):
        option = null
        for row in range(FIELD_MENU_ROWS.size()):
            var candidate := field_menu.get_node("Row%dOption" % row) as Control
            if candidate.get_global_rect().has_point(mouse_position):
                option = candidate
                break
    if hovered_field_menu_option == option:
        if option == null:
            return
        var hover_frame := option.get_node("HoverFrame") as Panel
        if hover_frame.visible and field_menu_hover_tween != null and field_menu_hover_tween.is_running():
            return
    _clear_field_menu_hover()
    if option != null:
        hovered_field_menu_option = option
        field_menu_hover_tween = _start_field_hover(option.get_node("HoverFrame") as Panel)

func _clear_field_menu_hover() -> void:
    if field_menu_hover_tween != null and field_menu_hover_tween.is_valid():
        field_menu_hover_tween.kill()
    field_menu_hover_tween = null
    if hovered_field_menu_option != null and is_instance_valid(hovered_field_menu_option):
        (hovered_field_menu_option.get_node("HoverFrame") as Panel).visible = false
    hovered_field_menu_option = null

func _on_field_menu_close_pressed() -> void:
    if GTrayConfig.get_character_sound_enabled(get_character_uuid()):
        field_button_sound_player.play()
    _close_field_menu()

func _refresh_field_menu_settings() -> void:
    var setting := GTray.get_character_setting(get_character_uuid())
    (field_menu.get_node("Row0Option/Row0Text1") as Label).text = "YES" if bool(setting.get("team_enabled", false)) else "NO"
    (field_menu.get_node("Row1Option/Row1Text1") as Label).text = "YES" if bool(setting.get("duel_enabled", false)) else "NO"

func _on_field_setting_completed(character_uuid: int) -> void:
    if character_uuid != get_character_uuid():
        return
    field_setting_pending_key = ""
    _refresh_field_menu_settings()
    if field_menu.visible and hovered_field_menu_option != null:
        _update_field_menu_hover(hovered_field_menu_option.get_global_rect().get_center())

func _on_field_setting_failed(character_uuid: int, message: String) -> void:
    if character_uuid != get_character_uuid() or field_setting_pending_key.is_empty():
        return
    var setting_name := "组队" if field_setting_pending_key == "team_enabled" else "决斗"
    field_setting_pending_key = ""
    _refresh_field_menu_settings()
    push_warning("%s设置失败: %s" % [setting_name, message])
    field_button_hint.text = "%s设置失败: %s" % [setting_name, message]
    field_button_hint.visible = field_menu.visible

func _on_field_setting_session_reset() -> void:
    field_setting_pending_key = ""
    _refresh_field_menu_settings()

func _on_field_menu_row_pressed(row: int) -> void:
    if row < 0 or row > 1 or not field_setting_pending_key.is_empty():
        return
    field_button_hint.visible = false
    if GTrayConfig.get_character_sound_enabled(get_character_uuid()):
        field_button_sound_player.play()
    var key := "team_enabled" if row == 0 else "duel_enabled"
    field_setting_pending_key = key
    var enabled := bool(GTray.get_character_setting(get_character_uuid()).get(key, false))
    if row == 0:
        GTray.set_character_team_enabled(get_character_uuid(), not enabled)
    else:
        GTray.set_character_duel_enabled(get_character_uuid(), not enabled)

func _input(event: InputEvent) -> void:
    if (npc_shop_dialog != null and npc_shop_dialog.visible) or (npc_shop_page != null and npc_shop_page.visible) or (npc_shop_quantity_dialog != null and npc_shop_quantity_dialog.visible):
        if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
            _close_npc_shop_dialog()
            get_viewport().set_input_as_handled()
            return
        if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
            var click_position := (event as InputEventMouseButton).position
            if (
                not Rect2(npc_shop_dialog.position, npc_shop_dialog.size).has_point(click_position)
                and (npc_shop_page == null or not Rect2(npc_shop_page.position, npc_shop_page.size).has_point(click_position))
                and (npc_shop_quantity_dialog == null or not Rect2(npc_shop_quantity_dialog.position, npc_shop_quantity_dialog.size).has_point(click_position))
                and map_renderer != null
                and map_renderer.map_data.is_valid_coordinate(map_renderer.get_coordinate_at_viewport_position(click_position))
                and map_renderer.get_npc_at_viewport_position(click_position).is_empty()
                and (field_button_bar == null or not Rect2(field_button_bar.position, field_button_bar.size).has_point(click_position))
            ):
                _close_npc_shop_dialog()
                get_viewport().set_input_as_handled()
                return
            if Rect2(npc_shop_dialog.position, npc_shop_dialog.size).has_point(click_position) or (npc_shop_page != null and Rect2(npc_shop_page.position, npc_shop_page.size).has_point(click_position)) or (npc_shop_quantity_dialog != null and Rect2(npc_shop_quantity_dialog.position, npc_shop_quantity_dialog.size).has_point(click_position)):
                return
    if npc_challenge_dialog != null and npc_challenge_dialog.visible:
        if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
            _close_npc_challenge_dialog()
            get_viewport().set_input_as_handled()
            return
        if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
            var click_position := (event as InputEventMouseButton).position
            if (
                not Rect2(npc_challenge_dialog.position, npc_challenge_dialog.size).has_point(click_position)
                and map_renderer != null
                and map_renderer.map_data.is_valid_coordinate(map_renderer.get_coordinate_at_viewport_position(click_position))
                and map_renderer.get_npc_at_viewport_position(click_position).is_empty()
                and (field_button_bar == null or not Rect2(field_button_bar.position, field_button_bar.size).has_point(click_position))
            ):
                _close_npc_challenge_dialog()
                get_viewport().set_input_as_handled()
                return
    if field_menu == null or not field_menu.is_visible_in_tree():
        return
    if event is InputEventMouseMotion:
        _update_field_menu_hover((event as InputEventMouseMotion).position)
    elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        _close_field_menu()
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.pressed:
        var mouse_event := event as InputEventMouseButton
        if not Rect2(field_menu.position, field_menu.size).has_point(mouse_event.position):
            _close_field_menu()
            get_viewport().set_input_as_handled()
        elif mouse_event.button_index == MOUSE_BUTTON_LEFT:
            for row in range(FIELD_MENU_ROWS.size()):
                if (field_menu.get_node("Row%dOption" % row) as Control).get_global_rect().has_point(mouse_event.position):
                    _on_field_menu_row_pressed(row)
                    get_viewport().set_input_as_handled()
                    break

func _clear_field_button_hover() -> void:
    if field_button_hover_tween != null and field_button_hover_tween.is_valid():
        field_button_hover_tween.kill()
    field_button_hover_tween = null
    if hovered_field_button != null and is_instance_valid(hovered_field_button):
        (hovered_field_button.get_node("HoverFrame") as Panel).visible = false
    hovered_field_button = null
    if field_button_hint != null:
        field_button_hint.visible = false

func _notification(what: int) -> void:
    if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
        _clear_field_button_hover()
        _close_npc_challenge_dialog()
        _close_npc_shop_dialog()
        if field_menu != null:
            _close_field_menu()

func _field_button_texture(frame_id: int) -> AtlasTexture:
    var frame_table := GCfgMgr.config_manager.assets.get_common_frame_table(frame_id)
    assert(frame_table != null, "地图按钮图集缺少帧: %d." % frame_id)
    var frame := frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame
    assert(frame != null, "地图按钮帧不存在: %d." % frame_id)
    var texture := AtlasTexture.new()
    texture.atlas = frame_table.get_atlas()
    texture.region = frame.region
    return texture

func _create_npc_challenge_dialog() -> void:
    npc_challenge_dialog = Control.new()
    npc_challenge_dialog.name = "NpcChallengeDialog"
    npc_challenge_dialog.position = NPC_CHALLENGE_DIALOG_POSITION
    npc_challenge_dialog.size = NPC_CHALLENGE_DIALOG_SIZE
    npc_challenge_dialog.z_index = 200
    npc_challenge_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
    npc_challenge_dialog.visible = false
    add_child(npc_challenge_dialog)
    # 八块原版边框按 64x48 网格重复拼接, 中间保持透出地图的深色底.
    var shade := ColorRect.new()
    shade.name = "Shade"
    shade.position = Vector2(8, 8)
    shade.size = NPC_CHALLENGE_DIALOG_SIZE - Vector2(16, 16)
    shade.color = Color(0.03, 0.04, 0.04, 0.55)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    npc_challenge_dialog.add_child(shade)
    for row in range(5):
        for column in range(7):
            if row > 0 and row < 4 and column > 0 and column < 6:
                continue
            var frame_id: int
            if row == 0:
                frame_id = 9152 if column == 0 else (9154 if column == 6 else 9153)
            elif row == 4:
                frame_id = 9158 if column == 0 else (9160 if column == 6 else 9159)
            else:
                frame_id = 9155 if column == 0 else 9157
            var piece := TextureRect.new()
            piece.name = "Frame%d_%d" % [row, column]
            piece.texture = _field_button_texture(frame_id)
            piece.position = Vector2(column * 64, row * 48 + (2 if row == 0 and column > 0 and column < 6 else 0))
            piece.size = piece.texture.get_size()
            piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
            npc_challenge_dialog.add_child(piece)
    npc_challenge_line = Label.new()
    npc_challenge_line.name = "ChallengeLine"
    npc_challenge_line.position = Vector2(42, 26)
    npc_challenge_line.size = Vector2(364, 142)
    npc_challenge_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    npc_challenge_line.add_theme_color_override("font_color", Color.WHITE)
    npc_challenge_line.add_theme_color_override("font_outline_color", Color.BLACK)
    npc_challenge_line.add_theme_constant_override("outline_size", 2)
    npc_challenge_line.add_theme_font_size_override("font_size", 16)
    npc_challenge_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    npc_challenge_dialog.add_child(npc_challenge_line)
    # 点击区比文字略宽, 悬浮边框仅包围当前操作项, 不遮挡透明底框.
    npc_challenge_previous_button = _npc_challenge_button("PreviousPage", "上一页", Vector2(32, 188), _previous_npc_challenge_page)
    npc_challenge_next_button = _npc_challenge_button("NextPage", "下一页", Vector2(120, 188), _next_npc_challenge_page)
    npc_challenge_confirm_button = _npc_challenge_button("Confirm", "确定", Vector2(120, 188), _confirm_npc_challenge)
    npc_challenge_cancel_button = _npc_challenge_button("Cancel", "取消", Vector2(264, 188), _close_npc_challenge_dialog)

func _npc_challenge_button(button_name: String, button_text: String, button_position: Vector2, callback: Callable) -> Button:
    var button := Button.new()
    button.name = button_name
    button.text = button_text
    button.flat = true
    button.position = button_position
    button.size = Vector2(76, 30)
    button.add_theme_color_override("font_color", Color(1.0, 0.9, 0.05))
    button.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.05))
    button.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.05))
    button.add_theme_color_override("font_outline_color", Color.BLACK)
    button.add_theme_constant_override("outline_size", 1)
    button.add_theme_font_size_override("font_size", 16)
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.pressed.connect(_play_npc_button_sound)
    button.pressed.connect(callback)
    npc_challenge_dialog.add_child(button)
    _add_field_hover_frame(button)
    button.mouse_entered.connect(_on_npc_challenge_button_mouse_entered.bind(button))
    button.mouse_exited.connect(_on_npc_challenge_button_mouse_exited.bind(button))
    return button

func _on_npc_challenge_button_mouse_entered(button: Button) -> void:
    _clear_npc_challenge_hover()
    hovered_npc_challenge_button = button
    npc_challenge_hover_tween = _start_field_hover(button.get_node("HoverFrame") as Panel)

func _on_npc_challenge_button_mouse_exited(button: Button) -> void:
    if hovered_npc_challenge_button == button:
        _clear_npc_challenge_hover()

func _clear_npc_challenge_hover() -> void:
    if npc_challenge_hover_tween != null and npc_challenge_hover_tween.is_valid():
        npc_challenge_hover_tween.kill()
    npc_challenge_hover_tween = null
    if hovered_npc_challenge_button != null and is_instance_valid(hovered_npc_challenge_button):
        (hovered_npc_challenge_button.get_node("HoverFrame") as Panel).visible = false
    hovered_npc_challenge_button = null

func _show_npc_challenge_dialog(lines: Array[String], character_uuid: int, npc_entity_id: int, option_id: int, battle_bgm_index: int) -> void:
    if npc_challenge_dialog == null:
        _create_npc_challenge_dialog()
    npc_challenge_lines = lines.duplicate()
    npc_challenge_page = 0
    npc_challenge_request = {"character_uuid": character_uuid, "npc_entity_id": npc_entity_id, "option_id": option_id, "battle_bgm_index": battle_bgm_index}
    _refresh_npc_challenge_dialog()
    npc_challenge_dialog.show()

func _refresh_npc_challenge_dialog() -> void:
    _clear_npc_challenge_hover()
    npc_challenge_line.text = npc_challenge_lines[npc_challenge_page]
    npc_challenge_previous_button.visible = npc_challenge_page > 0
    npc_challenge_next_button.visible = npc_challenge_page < npc_challenge_lines.size() - 1
    npc_challenge_confirm_button.visible = npc_challenge_page == npc_challenge_lines.size() - 1
    npc_challenge_cancel_button.visible = true

func _previous_npc_challenge_page() -> void:
    if npc_challenge_dialog == null or not npc_challenge_dialog.visible or npc_challenge_page <= 0:
        return
    npc_challenge_page -= 1
    _refresh_npc_challenge_dialog()

func _next_npc_challenge_page() -> void:
    if npc_challenge_dialog == null or not npc_challenge_dialog.visible or npc_challenge_page >= npc_challenge_lines.size() - 1:
        return
    npc_challenge_page += 1
    _refresh_npc_challenge_dialog()

func _confirm_npc_challenge() -> void:
    if npc_challenge_dialog == null or not npc_challenge_dialog.visible or npc_challenge_page != npc_challenge_lines.size() - 1 or npc_challenge_request.is_empty():
        return
    var request := npc_challenge_request.duplicate()
    _close_npc_challenge_dialog()
    _submit_npc_battle_challenge(int(request["character_uuid"]), int(request["npc_entity_id"]), int(request["option_id"]), int(request["battle_bgm_index"]))

func _submit_npc_battle_challenge(character_uuid: int, npc_entity_id: int, option_id: int, battle_bgm_index: int) -> void:
    GTray.request_npc_battle_challenge(character_uuid, npc_entity_id, option_id, battle_bgm_index)

func _close_npc_challenge_dialog() -> void:
    _clear_npc_challenge_hover()
    if npc_challenge_dialog != null:
        npc_challenge_dialog.hide()
    npc_challenge_lines.clear()
    npc_challenge_page = 0
    npc_challenge_request.clear()

func _create_npc_shop_dialog() -> void:
    npc_shop_dialog = Control.new()
    npc_shop_dialog.name = "NpcShopDialog"
    npc_shop_dialog.position = NPC_SHOP_DIALOG_POSITION
    npc_shop_dialog.size = NPC_SHOP_DIALOG_SIZE
    npc_shop_dialog.z_index = 200
    npc_shop_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
    npc_shop_dialog.visible = false
    add_child(npc_shop_dialog)

    # 原版八块边框围住透明中心, 中间仍可看见地图. 横向各重复一块上下边框以组成 256x144 窗口.
    var shade := ColorRect.new()
    shade.name = "Shade"
    shade.position = Vector2(8, 8)
    shade.size = NPC_SHOP_DIALOG_SIZE - Vector2(16, 16)
    shade.color = Color(0.03, 0.04, 0.04, 0.55)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    npc_shop_dialog.add_child(shade)
    for row in range(3):
        for column in range(4):
            if row == 1 and column > 0 and column < 3:
                continue
            var frame_id := int(NPC_SHOP_FRAME_ROWS[row][column])
            var piece := TextureRect.new()
            piece.name = "Frame%d_%d" % [row, column]
            piece.texture = _field_button_texture(frame_id)
            piece.position = Vector2(column * 64, row * 48 + (2 if row == 0 and column > 0 and column < 3 else 0))
            piece.size = piece.texture.get_size()
            piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
            npc_shop_dialog.add_child(piece)

    npc_shop_line = Label.new()
    npc_shop_line.name = "Greeting"
    npc_shop_line.position = Vector2(16, 10)
    npc_shop_line.size = Vector2(224, 46)
    npc_shop_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    npc_shop_line.add_theme_color_override("font_color", Color.WHITE)
    npc_shop_line.add_theme_color_override("font_outline_color", Color.BLACK)
    npc_shop_line.add_theme_constant_override("outline_size", 1)
    npc_shop_line.add_theme_font_size_override("font_size", 14)
    npc_shop_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    npc_shop_dialog.add_child(npc_shop_line)

    var buy_button := TextureButton.new()
    buy_button.name = "BuyButton"
    buy_button.texture_normal = _field_button_texture(347573)
    buy_button.position = Vector2(88, 66)
    buy_button.size = buy_button.texture_normal.get_size()
    buy_button.mouse_filter = Control.MOUSE_FILTER_STOP
    buy_button.pressed.connect(_play_npc_button_sound)
    buy_button.pressed.connect(_on_npc_shop_buy_pressed)
    npc_shop_dialog.add_child(buy_button)
    _add_field_hover_frame(buy_button)
    buy_button.mouse_entered.connect(_on_npc_shop_option_entered.bind(buy_button))
    buy_button.mouse_exited.connect(_clear_npc_shop_option_hover)

    var sell_button := TextureRect.new()
    sell_button.name = "SellButton"
    sell_button.texture = _field_button_texture(347572)
    sell_button.position = Vector2(88, 90)
    sell_button.size = sell_button.texture.get_size()
    sell_button.mouse_filter = Control.MOUSE_FILTER_STOP
    npc_shop_dialog.add_child(sell_button)
    _add_field_hover_frame(sell_button)
    sell_button.mouse_entered.connect(_on_npc_shop_option_entered.bind(sell_button))
    sell_button.mouse_exited.connect(_clear_npc_shop_option_hover)

    var exit_button := TextureButton.new()
    exit_button.name = "ExitButton"
    exit_button.texture_normal = _field_button_texture(347571)
    exit_button.position = Vector2(88, 114)
    exit_button.size = exit_button.texture_normal.get_size()
    exit_button.mouse_filter = Control.MOUSE_FILTER_STOP
    exit_button.pressed.connect(_play_npc_button_sound)
    exit_button.pressed.connect(_close_npc_shop_dialog)
    npc_shop_dialog.add_child(exit_button)
    _add_field_hover_frame(exit_button)
    exit_button.mouse_entered.connect(_on_npc_shop_option_entered.bind(exit_button))
    exit_button.mouse_exited.connect(_clear_npc_shop_option_hover)

func _on_npc_shop_option_entered(option: Control) -> void:
    _clear_npc_shop_option_hover()
    hovered_npc_shop_option = option
    npc_shop_option_hover_tween = _start_field_hover(option.get_node("HoverFrame") as Panel)

func _clear_npc_shop_option_hover() -> void:
    if npc_shop_option_hover_tween != null:
        npc_shop_option_hover_tween.kill()
        npc_shop_option_hover_tween = null
    if hovered_npc_shop_option != null:
        (hovered_npc_shop_option.get_node("HoverFrame") as Panel).hide()
        hovered_npc_shop_option = null

func _npc_shop_page_label(parent: Control, name: String, position: Vector2, size: Vector2, centered := false) -> Label:
    var label := Label.new()
    label.name = name
    label.position = position
    label.size = size
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
    label.add_theme_color_override("font_color", Color.WHITE)
    label.add_theme_color_override("font_outline_color", Color.BLACK)
    label.add_theme_constant_override("outline_size", 1)
    label.add_theme_font_size_override("font_size", 14)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(label)
    return label

func _npc_shop_currency_icon(name: String, item_id: int, position: Vector2) -> void:
    var icon := TextureRect.new()
    icon.name = name
    icon.position = position
    icon.size = Vector2(20, 15)
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.texture = GCfgMgr.item_config.get_by_id(item_id).get_texture()
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    npc_shop_page.add_child(icon)

func _create_npc_shop_page() -> void:
    npc_shop_page = Control.new()
    npc_shop_page.name = "NpcShopPage"
    npc_shop_page.position = NPC_SHOP_PAGE_POSITION
    npc_shop_page.size = NPC_SHOP_PAGE_SIZE
    npc_shop_page.z_index = 200
    npc_shop_page.mouse_filter = Control.MOUSE_FILTER_STOP
    npc_shop_page.visible = false
    add_child(npc_shop_page)

    npc_shop_page_background = TextureRect.new()
    npc_shop_page_background.name = "Background"
    npc_shop_page_background.texture = _field_button_texture(9247)
    npc_shop_page_background.size = NPC_SHOP_PAGE_SIZE
    npc_shop_page_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    npc_shop_page.add_child(npc_shop_page_background)
    npc_shop_page_title = _npc_shop_page_label(npc_shop_page, "Title", Vector2(16, 10), Vector2(400, 22), true)
    npc_shop_promotion = _npc_shop_page_label(npc_shop_page, "Promotion", Vector2(16, 40), Vector2(235, 40))
    npc_shop_promotion.add_theme_font_size_override("font_size", 12)
    npc_shop_reputation = _npc_shop_page_label(npc_shop_page, "Reputation", Vector2(244, 32), Vector2(170, 18))
    npc_shop_reputation.add_theme_font_size_override("font_size", 12)
    _npc_shop_currency_icon("GoldIcon", 3490002, Vector2(246, 51))
    _npc_shop_currency_icon("SilverIcon", 3490001, Vector2(246, 66))
    _npc_shop_currency_icon("StoneIcon", 3490000, Vector2(246, 81))
    npc_shop_gold = _npc_shop_page_label(npc_shop_page, "GoldBalance", Vector2(268, 49), Vector2(146, 18))
    npc_shop_silver = _npc_shop_page_label(npc_shop_page, "SilverBalance", Vector2(268, 64), Vector2(146, 18))
    npc_shop_money = _npc_shop_page_label(npc_shop_page, "StoneBalance", Vector2(268, 79), Vector2(146, 18))
    for balance in [npc_shop_gold, npc_shop_silver, npc_shop_money]:
        balance.add_theme_font_size_override("font_size", 12)

    var previous_button := TextureButton.new()
    previous_button.name = "PreviousPage"
    previous_button.texture_normal = _field_button_texture(9270)
    previous_button.texture_pressed = _field_button_texture(9271)
    previous_button.position = Vector2(16, 86)
    previous_button.size = previous_button.texture_normal.get_size()
    previous_button.pressed.connect(_play_npc_button_sound)
    previous_button.pressed.connect(_refresh_npc_shop_page)
    npc_shop_page.add_child(previous_button)
    _add_field_hover_frame(previous_button)
    previous_button.mouse_entered.connect(_on_npc_shop_option_entered.bind(previous_button))
    previous_button.mouse_exited.connect(_clear_npc_shop_option_hover)
    _npc_shop_page_label(npc_shop_page, "PageNumber", Vector2(60, 84), Vector2(110, 22), true).text = "1/1 页"
    var next_button := TextureButton.new()
    next_button.name = "NextPage"
    next_button.texture_normal = _field_button_texture(9272)
    next_button.texture_pressed = _field_button_texture(9273)
    next_button.position = Vector2(184, 86)
    next_button.size = next_button.texture_normal.get_size()
    next_button.pressed.connect(_play_npc_button_sound)
    next_button.pressed.connect(_refresh_npc_shop_page)
    npc_shop_page.add_child(next_button)
    _add_field_hover_frame(next_button)
    next_button.mouse_entered.connect(_on_npc_shop_option_entered.bind(next_button))
    next_button.mouse_exited.connect(_clear_npc_shop_option_hover)

    var item_row := Control.new()
    item_row.name = "ItemRow"
    item_row.position = Vector2(32, 110)
    item_row.size = Vector2(370, 20)
    item_row.mouse_filter = Control.MOUSE_FILTER_STOP
    item_row.mouse_entered.connect(_on_npc_shop_item_entered)
    item_row.mouse_exited.connect(_clear_npc_shop_hover)
    item_row.gui_input.connect(_on_npc_shop_item_gui_input)
    npc_shop_page.add_child(item_row)
    _add_field_hover_frame(item_row)
    npc_shop_item_name = _npc_shop_page_label(item_row, "Name", Vector2(2, 0), Vector2(280, 20))
    npc_shop_item_price = _npc_shop_page_label(item_row, "Price", Vector2(288, 0), Vector2(78, 20))
    npc_shop_item_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

    npc_shop_item_icon = TextureRect.new()
    npc_shop_item_icon.name = "ItemIcon"
    npc_shop_item_icon.position = Vector2(48, 316)
    npc_shop_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    npc_shop_item_icon.visible = false
    npc_shop_page.add_child(npc_shop_item_icon)
    npc_shop_item_description = _npc_shop_page_label(npc_shop_page, "Description", Vector2(118, 298), Vector2(290, 44))
    npc_shop_item_description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    npc_shop_item_description.visible = false
    var back_button := TextureButton.new()
    back_button.name = "BackButton"
    back_button.texture_normal = _field_button_texture(347545)
    back_button.position = Vector2(176, 388)
    back_button.pressed.connect(_play_npc_button_sound)
    back_button.pressed.connect(_on_npc_shop_back_pressed)
    npc_shop_page.add_child(back_button)

func _refresh_npc_shop_page() -> void:
    if npc_shop_selection.is_empty():
        return
    var item_id := int(npc_shop_selection["item_id"])
    var item: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
    var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(item_id)
    npc_shop_page_title.text = str(npc_shop_selection["npc_name"])
    npc_shop_promotion.text = str(npc_shop_selection.get("promotion", ""))
    npc_shop_item_name.text = item.get_display_name()
    npc_shop_item_icon.texture = item.get_texture()
    npc_shop_item_description.text = item.effect_string
    npc_shop_item_price.text = "%dS" % store_entry.costs[0].count
    var current_character = _npc_shop_current_character_record()
    if current_character != null:
        var reputation := int(current_character.get_base().get_reputation())
        npc_shop_reputation.text = "声望       %dF" % (reputation / 100) if reputation % 100 == 0 else "声望       %.2fF" % (float(reputation) / 100.0)
        npc_shop_gold.text = "%d" % GRecord.get_character_item_count(current_character, 3490002)
        npc_shop_silver.text = "%d" % GRecord.get_character_item_count(current_character, 3490001)
        npc_shop_money.text = "%d" % GRecord.get_character_item_count(current_character, 3490000)

# 购买成功会用账号副本替换当前档案, 界面刷新时必须重新取得角色记录.
func _npc_shop_current_character_record():
    if GRecord.account_record == null:
        return null
    var character_uuid := get_character_uuid()
    for candidate in GRecord.account_record.get_character_record_list():
        if candidate != null and candidate.get_base() != null and int(candidate.get_base().get_uuid()) == character_uuid:
            return candidate
    return null

func _on_npc_shop_item_entered() -> void:
    _clear_npc_shop_hover()
    _set_npc_shop_item_details_visible(true)
    npc_shop_hover_tween = _start_field_hover(npc_shop_page.get_node("ItemRow/HoverFrame") as Panel)

func _set_npc_shop_item_details_visible(visible: bool) -> void:
    npc_shop_page_background.texture = _field_button_texture(9246 if visible else 9247)
    npc_shop_item_icon.visible = visible
    npc_shop_item_description.visible = visible

func _clear_npc_shop_hover() -> void:
    if npc_shop_hover_tween != null:
        npc_shop_hover_tween.kill()
        npc_shop_hover_tween = null
    if npc_shop_page != null:
        (npc_shop_page.get_node("ItemRow/HoverFrame") as Panel).hide()
        _set_npc_shop_item_details_visible(false)

func _create_npc_shop_quantity_dialog() -> void:
    npc_shop_quantity_dialog = Control.new()
    npc_shop_quantity_dialog.name = "NpcShopQuantityDialog"
    npc_shop_quantity_dialog.position = NPC_SHOP_QUANTITY_POSITION
    npc_shop_quantity_dialog.size = NPC_SHOP_QUANTITY_SIZE
    npc_shop_quantity_dialog.z_index = 200
    npc_shop_quantity_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
    npc_shop_quantity_dialog.visible = false
    add_child(npc_shop_quantity_dialog)

    var background := TextureRect.new()
    background.name = "Background"
    background.texture = _field_button_texture(9248)
    background.size = NPC_SHOP_QUANTITY_SIZE
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    npc_shop_quantity_dialog.add_child(background)
    npc_shop_quantity_prompt = _npc_shop_page_label(npc_shop_quantity_dialog, "Prompt", Vector2(20, 15), Vector2(400, 24), true)
    npc_shop_quantity_item_name = _npc_shop_page_label(npc_shop_quantity_dialog, "ItemName", Vector2(16, 48), Vector2(310, 22))
    npc_shop_quantity_count = _npc_shop_page_label(npc_shop_quantity_dialog, "QuantityCount", Vector2(300, 49), Vector2(44, 20))
    npc_shop_quantity_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    npc_shop_quantity_cost = _npc_shop_page_label(npc_shop_quantity_dialog, "Cost", Vector2(50, 80), Vector2(220, 20))
    npc_shop_quantity_reputation = _npc_shop_page_label(npc_shop_quantity_dialog, "Reputation", Vector2(244, 96), Vector2(175, 20))
    npc_shop_quantity_money = _npc_shop_page_label(npc_shop_quantity_dialog, "Money", Vector2(244, 116), Vector2(175, 20))

    npc_shop_quantity_down_button = TextureButton.new()
    npc_shop_quantity_down_button.name = "QuantityDown"
    npc_shop_quantity_down_button.texture_normal = _field_button_texture(9280)
    npc_shop_quantity_down_button.texture_pressed = _field_button_texture(9281)
    npc_shop_quantity_down_button.position = Vector2(348, 52)
    npc_shop_quantity_down_button.size = npc_shop_quantity_down_button.texture_normal.get_size()
    npc_shop_quantity_down_button.pressed.connect(_play_npc_button_sound)
    npc_shop_quantity_down_button.pressed.connect(_change_npc_shop_quantity.bind(-1))
    npc_shop_quantity_dialog.add_child(npc_shop_quantity_down_button)
    _add_field_hover_frame(npc_shop_quantity_down_button)
    npc_shop_quantity_down_button.mouse_entered.connect(_on_npc_shop_option_entered.bind(npc_shop_quantity_down_button))
    npc_shop_quantity_down_button.mouse_exited.connect(_clear_npc_shop_option_hover)
    npc_shop_quantity_up_button = TextureButton.new()
    npc_shop_quantity_up_button.name = "QuantityUp"
    npc_shop_quantity_up_button.texture_normal = _field_button_texture(9278)
    npc_shop_quantity_up_button.texture_pressed = _field_button_texture(9279)
    npc_shop_quantity_up_button.position = Vector2(388, 52)
    npc_shop_quantity_up_button.size = npc_shop_quantity_up_button.texture_normal.get_size()
    npc_shop_quantity_up_button.pressed.connect(_play_npc_button_sound)
    npc_shop_quantity_up_button.pressed.connect(_change_npc_shop_quantity.bind(1))
    npc_shop_quantity_dialog.add_child(npc_shop_quantity_up_button)
    _add_field_hover_frame(npc_shop_quantity_up_button)
    npc_shop_quantity_up_button.mouse_entered.connect(_on_npc_shop_option_entered.bind(npc_shop_quantity_up_button))
    npc_shop_quantity_up_button.mouse_exited.connect(_clear_npc_shop_option_hover)

    npc_shop_quantity_ok_button = TextureButton.new()
    npc_shop_quantity_ok_button.name = "OkButton"
    npc_shop_quantity_ok_button.texture_normal = _field_button_texture(242300)
    npc_shop_quantity_ok_button.texture_pressed = _field_button_texture(242301)
    npc_shop_quantity_ok_button.position = Vector2(26, 130)
    npc_shop_quantity_ok_button.size = npc_shop_quantity_ok_button.texture_normal.get_size()
    npc_shop_quantity_ok_button.pressed.connect(_play_npc_button_sound)
    npc_shop_quantity_ok_button.pressed.connect(_on_npc_shop_quantity_ok_pressed)
    npc_shop_quantity_dialog.add_child(npc_shop_quantity_ok_button)
    _add_field_hover_frame(npc_shop_quantity_ok_button)
    npc_shop_quantity_ok_button.mouse_entered.connect(_on_npc_shop_option_entered.bind(npc_shop_quantity_ok_button))
    npc_shop_quantity_ok_button.mouse_exited.connect(_clear_npc_shop_option_hover)
    var cancel_button := TextureButton.new()
    cancel_button.name = "CancelButton"
    cancel_button.texture_normal = _field_button_texture(232711)
    cancel_button.texture_pressed = _field_button_texture(232712)
    cancel_button.position = Vector2(126, 130)
    cancel_button.size = cancel_button.texture_normal.get_size()
    cancel_button.pressed.connect(_play_npc_button_sound)
    cancel_button.pressed.connect(_on_npc_shop_quantity_cancel_pressed)
    npc_shop_quantity_dialog.add_child(cancel_button)
    _add_field_hover_frame(cancel_button)
    cancel_button.mouse_entered.connect(_on_npc_shop_option_entered.bind(cancel_button))
    cancel_button.mouse_exited.connect(_clear_npc_shop_option_hover)

func _on_npc_shop_item_gui_input(event: InputEvent) -> void:
    if not (event is InputEventMouseButton) or not (event as InputEventMouseButton).pressed or (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT or npc_shop_page == null or not npc_shop_page.visible:
        return
    if npc_shop_quantity_dialog == null:
        _create_npc_shop_quantity_dialog()
    _play_npc_button_sound()
    npc_shop_quantity = 1
    _refresh_npc_shop_quantity_dialog()
    _clear_npc_shop_hover()
    _clear_npc_shop_option_hover()
    npc_shop_page.hide()
    npc_shop_quantity_dialog.show()

func _refresh_npc_shop_quantity_dialog() -> void:
    if npc_shop_selection.is_empty():
        return
    var item_id := int(npc_shop_selection["item_id"])
    var item: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
    var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(item_id)
    var unit_price := store_entry.costs[0].count
    npc_shop_quantity_prompt.text = "购买处理中..." if npc_shop_purchase_pending else "你要买多少呢?"
    npc_shop_quantity_item_name.text = item.get_display_name()
    npc_shop_quantity_count.text = "%d个" % npc_shop_quantity
    npc_shop_quantity_cost.text = "%dS x %d = %dS" % [unit_price, npc_shop_quantity, unit_price * npc_shop_quantity]
    var current_character = _npc_shop_current_character_record()
    if current_character != null:
        var reputation := int(current_character.get_base().get_reputation())
        npc_shop_quantity_reputation.text = "声望       %dF" % (reputation / 100) if reputation % 100 == 0 else "声望       %.2fF" % (float(reputation) / 100.0)
        npc_shop_quantity_money.text = "金钱       %dS" % GRecord.get_character_item_count(current_character, 3490000)
    npc_shop_quantity_down_button.disabled = npc_shop_purchase_pending
    npc_shop_quantity_up_button.disabled = npc_shop_purchase_pending
    npc_shop_quantity_ok_button.disabled = npc_shop_purchase_pending
    (npc_shop_quantity_dialog.get_node("CancelButton") as TextureButton).disabled = npc_shop_purchase_pending

func _change_npc_shop_quantity(delta: int) -> void:
    if npc_shop_quantity_dialog == null or not npc_shop_quantity_dialog.visible or npc_shop_purchase_pending:
        return
    npc_shop_quantity = clampi(npc_shop_quantity + delta, 1, NPC_SHOP_MAX_QUANTITY)
    _refresh_npc_shop_quantity_dialog()

func _on_npc_shop_quantity_ok_pressed() -> void:
    if npc_shop_quantity_dialog == null or not npc_shop_quantity_dialog.visible or npc_shop_purchase_pending or npc_shop_selection.is_empty():
        return
    var character_uuid := get_character_uuid()
    if character_uuid <= 0:
        return
    _clear_npc_shop_option_hover()
    npc_shop_purchase_pending = true
    _refresh_npc_shop_quantity_dialog()
    _submit_npc_shop_purchase(character_uuid, int(npc_shop_selection["item_id"]), npc_shop_quantity)

func _submit_npc_shop_purchase(character_uuid: int, item_id: int, quantity: int) -> void:
    GTray.purchase_shop_item(character_uuid, item_id, quantity)

func _on_npc_shop_purchase_completed(character_uuid: int, item_id: int, _item_count: int, _quantity: int, _cost_text: String, _equipment_name_text: String) -> void:
    if not npc_shop_purchase_pending or character_uuid != get_character_uuid() or item_id != int(npc_shop_selection.get("item_id", 0)):
        return
    npc_shop_purchase_pending = false
    _clear_npc_shop_option_hover()
    npc_shop_quantity_dialog.hide()
    _refresh_npc_shop_page()
    npc_shop_page.show()

func _on_npc_shop_purchase_failed(character_uuid: int, message: String) -> void:
    if not npc_shop_purchase_pending or (character_uuid > 0 and character_uuid != get_character_uuid()):
        return
    npc_shop_purchase_pending = false
    if npc_shop_quantity_dialog != null and npc_shop_quantity_dialog.visible:
        _refresh_npc_shop_quantity_dialog()
        npc_shop_quantity_prompt.text = message

func _on_npc_shop_purchase_session_reset() -> void:
    _close_npc_shop_dialog()

func _on_npc_shop_quantity_cancel_pressed() -> void:
    if npc_shop_purchase_pending:
        return
    _clear_npc_shop_option_hover()
    npc_shop_quantity_dialog.hide()
    _refresh_npc_shop_page()
    npc_shop_page.show()

func _on_npc_shop_buy_pressed() -> void:
    if npc_shop_selection.is_empty():
        return
    if npc_shop_page == null:
        _create_npc_shop_page()
    _refresh_npc_shop_page()
    _clear_npc_shop_option_hover()
    npc_shop_dialog.hide()
    npc_shop_page.show()

func _on_npc_shop_back_pressed() -> void:
    _clear_npc_shop_hover()
    _clear_npc_shop_option_hover()
    npc_shop_page.hide()
    npc_shop_dialog.show()

func _close_npc_shop_dialog() -> void:
    _clear_npc_shop_hover()
    _clear_npc_shop_option_hover()
    if npc_shop_dialog != null:
        npc_shop_dialog.hide()
    if npc_shop_page != null:
        npc_shop_page.hide()
    if npc_shop_quantity_dialog != null:
        npc_shop_quantity_dialog.hide()
    npc_shop_purchase_pending = false
    npc_shop_quantity = 1
    npc_shop_selection.clear()

func _apply_display_mode(mode: String) -> void:
    assert(GTrayConfig.DISPLAY_MODES.has(mode), "显示模式非法: %s" % mode)
    if mode != GTrayConfig.DISPLAY_MODE_NORMAL:
        _close_field_menu()
        _close_npc_challenge_dialog()
        _close_npc_shop_dialog()
        field_button_bar.visible = false
        _clear_field_button_hover()
        if map_renderer != null and is_instance_valid(map_renderer):
            _stop_at(local_map_coordinate, character_direction)
            map_renderer.queue_free()
        map_renderer = null
        map_location_label.visible = false
        if character_player != null:
            character_player.visible = true
        return

    assert(mode == GTrayConfig.DISPLAY_MODE_NORMAL, "尚未实现显示模式: %s" % mode)
    field_button_bar.visible = not field_menu.visible
    if map_renderer != null and is_instance_valid(map_renderer):
        character_player.visible = false
        _refresh_map_location_label()
        return
    map_renderer = SaMapRendererV2.new()
    map_renderer.name = "MapRendererV2"
    map_renderer.bgm_target_changed.connect(_on_map_bgm_target_changed)
    add_child(map_renderer)
    map_renderer.initialize(
        SaMapRendererV2.DEFAULT_WORKSPACE_ROOT,
        local_map_id,
        local_map_coordinate,
        character_player,
        team_leader_player
    )
    if map_hover_active:
        map_renderer.set_hover_viewport_position(get_local_mouse_position())
    local_map_coordinate = map_renderer.map_position
    _refresh_map_location_label()
    if confirmed_move_coordinate.x < 0:
        confirmed_move_coordinate = local_map_coordinate
    _sync_remote_actors()
    # 地图模式由原版世界层绘制同一个动画播放器的当前帧, 原节点继续推进动画但不能重复出图.
    character_player.visible = false

func _on_map_bgm_target_changed(bgm_index: int) -> void:
    var main_window := GMainWindow.main_window
    if main_window != null and is_instance_valid(main_window):
        main_window.update_map_music_for_slot(character_slot_index, bgm_index)

func _gui_input(event: InputEvent) -> void:
    if map_renderer == null:
        return
    if event is InputEventMouseMotion:
        map_renderer.set_hover_viewport_position((event as InputEventMouseMotion).position)
        return
    if not (event is InputEventMouseButton):
        return
    var mouse_event := event as InputEventMouseButton
    if (npc_challenge_dialog != null and npc_challenge_dialog.visible) or (npc_shop_dialog != null and npc_shop_dialog.visible) or (npc_shop_page != null and npc_shop_page.visible) or (npc_shop_quantity_dialog != null and npc_shop_quantity_dialog.visible):
        get_viewport().set_input_as_handled()
        return
    if mouse_event.button_index == MOUSE_BUTTON_RIGHT and mouse_event.pressed:
        _face_map_position(mouse_event.position)
        get_viewport().set_input_as_handled()
        return
    if mouse_event.button_index != MOUSE_BUTTON_LEFT or not mouse_event.pressed:
        return
    map_renderer.set_hover_viewport_position(mouse_event.position)
    var npc := map_renderer.get_npc_at_viewport_position(mouse_event.position)
    if npc.is_empty():
        _click_map_cell(mouse_event.position)
        get_viewport().set_input_as_handled()
        return
    # NPC 点击属于地图交互, 即使没有可用挑战选项也不能落到窗口拖拽逻辑.
    get_viewport().set_input_as_handled()
    var shop_option := _enabled_item_shop_option(npc)
    if not shop_option.is_empty():
        _show_npc_shop(npc, shop_option)
        return
    var challenge_option := _enabled_battle_challenge_option(npc)
    if challenge_option.is_empty():
        return
    var config := challenge_option["config"] as Dictionary
    var presentation = config.get("presentation")
    var enemy_group_id := int(config.get("enemyGroupId", 0))
    var battle_bgm_index := -1
    if presentation is Dictionary:
        battle_bgm_index = int((presentation as Dictionary).get("battleBgmIndex", -1))
    if enemy_group_id <= 0 or not OriginalAudioCatalog.has_bgm_index(battle_bgm_index):
        push_warning("NPC 挑战配置缺少有效敌人组或战斗 BGM: npc=%d option=%d." % [int(npc.get("id", 0)), int(challenge_option.get("optionId", 0))])
        return
    var raw_lines = (presentation as Dictionary).get("lines") if presentation is Dictionary else null
    if raw_lines == null:
        _submit_npc_battle_challenge(get_character_uuid(), int(npc["id"]), int(challenge_option["optionId"]), battle_bgm_index)
        return
    if not raw_lines is Array or (raw_lines as Array).is_empty():
        push_warning("NPC 挑战台词配置无效: npc=%d option=%d." % [int(npc["id"]), int(challenge_option["optionId"])])
        return
    var lines: Array[String] = []
    for raw_line in raw_lines:
        if not raw_line is String or (raw_line as String).strip_edges().is_empty():
            push_warning("NPC 挑战台词包含空句: npc=%d option=%d." % [int(npc["id"]), int(challenge_option["optionId"])])
            return
        lines.append(raw_line)
    _show_npc_challenge_dialog(lines, get_character_uuid(), int(npc["id"]), int(challenge_option["optionId"]), battle_bgm_index)

func _enabled_item_shop_option(npc: Dictionary) -> Dictionary:
    var options = npc.get("functionOptions", [])
    if not options is Array:
        return {}
    for raw_option in options:
        if raw_option is Dictionary and bool(raw_option.get("enabled", false)) and int(raw_option.get("functionId", 0)) == int(GPB.NpcFunctionID.NpcFunctionID_ItemShop):
            return raw_option
    return {}

func _show_npc_shop(npc: Dictionary, option: Dictionary) -> void:
    var config = option.get("config", {})
    var item_id := int(config.get("itemId", 0)) if config is Dictionary else 0
    var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(item_id)
    if item_id <= 0 or store_entry == null or not store_entry.is_purchasable():
        push_warning("NPC 商店商品配置无效: %d" % int(npc.get("id", 0)))
        return
    var item = GCfgMgr.item_config.get_by_id(item_id)
    if item == null:
        push_warning("NPC 商店道具未发布: %d" % item_id)
        return
    var presentation := (config as Dictionary).get("presentation", {}) as Dictionary
    npc_shop_selection = {"item_id": item_id, "npc_name": str(npc.get("name", "商人")), "promotion": str(presentation.get("promotion", ""))}
    if npc_shop_dialog == null:
        _create_npc_shop_dialog()
    npc_shop_line.text = "%s,\n欢迎光临!" % str(npc.get("name", "商人"))
    npc_shop_dialog.show()

func _on_map_mouse_entered() -> void:
    map_hover_active = true
    if map_renderer != null:
        map_renderer.set_hover_viewport_position(get_local_mouse_position())

func _on_map_mouse_exited() -> void:
    map_hover_active = false
    if map_renderer != null:
        map_renderer.clear_hover()

func _enabled_battle_challenge_option(npc: Dictionary) -> Dictionary:
    var options = npc.get("functionOptions", [])
    if options is not Array:
        return {}
    var selected: Dictionary = {}
    for raw_option in options as Array:
        if raw_option is not Dictionary:
            continue
        var option := raw_option as Dictionary
        if (
            bool(option.get("enabled", false))
            and int(option.get("functionId", 0)) == int(GPB.NpcFunctionID.NpcFunctionID_BattleChallenge)
            and option.get("config") is Dictionary
            and (selected.is_empty() or int(option.get("optionId", 0)) < int(selected.get("optionId", 0)))
        ):
            selected = option
    return selected

func get_character_uuid() -> int:
    if character_record == null or character_record.get_base() == null:
        return 0
    return int(character_record.get_base().get_uuid())

func get_current_map_coordinate() -> Vector2i:
    return local_map_coordinate

func get_current_map_id() -> int:
    return local_map_id

# 玩家路径最长 30 步. 对角相邻格只检查目标格碰撞, 与服务端保持相同规则.
func _click_map_cell(viewport_position: Vector2) -> void:
    if GTray.is_character_team_ordinary_member(get_character_uuid()):
        return
    var gateway = GTray.gateway_client
    if gateway == null or not gateway.is_authenticated():
        return
    if int(GTray.get_character_map_state(get_character_uuid()).get("map_id", 0)) != local_map_id:
        return
    var data := map_renderer.map_data
    var target := map_renderer.get_coordinate_at_viewport_position(viewport_position)
    if not data.is_valid_coordinate(target) or (data.is_blocked(target) and data.get_warps_at(target).is_empty()):
        return
    if move_step_index < move_path.size() and target == active_move_target:
        return
    _request_move_to(target)

# 右键只在角色静止时提交当前格的新朝向, 不改写正在执行的权威移动路径.
func _face_map_position(viewport_position: Vector2) -> void:
    var gateway = GTray.gateway_client
    if gateway == null or not gateway.is_authenticated() or gateway.is_move_path_pending(get_character_uuid()):
        return
    if int(GTray.get_character_map_state(get_character_uuid()).get("map_id", 0)) != local_map_id:
        return
    if move_step_index < move_path.size():
        return
    var screen_delta := viewport_position - (character_root.position + character_player.position)
    if screen_delta.length_squared() < 1.0:
        return
    var direction := _direction_for_screen_delta(screen_delta)
    if direction == character_direction:
        return
    _set_character_motion(direction, false)
    var point = GPB.MapPathPoint.new()
    point.set_x(local_map_coordinate.x)
    point.set_y(local_map_coordinate.y)
    point.set_direction(direction)
    gateway.send_move_path(get_character_uuid(), [point])

func _request_move_to(target: Vector2i) -> void:
    if GTray.is_character_team_ordinary_member(get_character_uuid()):
        queued_move_target = Vector2i(-1, -1)
        return
    var gateway = GTray.gateway_client
    var data := map_renderer.map_data
    if not data.is_valid_coordinate(target) or (data.is_blocked(target) and data.get_warps_at(target).is_empty()):
        return
    # 改点保留正在播放的格间段, A* 从该段终点寻路, 当前步已用时间继续累计.
    var origin := local_map_coordinate
    var anchor := origin
    var elapsed := 0.0
    var continuing := move_step_index > 0 and move_step_index < move_path.size()
    if continuing:
        origin = move_path[move_step_index - 1]
        anchor = move_path[move_step_index]
        var step_start := move_step_due_ms[move_step_index - 1] - _move_step_duration(origin, anchor)
        elapsed = maxf(0.0, move_route_elapsed_ms - float(step_start))
    elif target == origin:
        return
    var found_path := _find_move_path(data, anchor, target)
    if found_path.is_empty():
        return
    if continuing:
        found_path.push_front(origin)
    if found_path.size() < 2:
        return
    if found_path.size() > 31:
        found_path.resize(31)
    var protocol_path: Array = []
    var directions: Array[int] = []
    var direction := character_direction
    for index in range(found_path.size()):
        if index > 0:
            direction = _direction_for_step(found_path[index - 1], found_path[index])
        var point = GPB.MapPathPoint.new()
        point.set_x(found_path[index].x)
        point.set_y(found_path[index].y)
        point.set_direction(direction)
        protocol_path.append(point)
        directions.append(direction)
    active_move_target = target
    _start_move_path(found_path, directions, [], elapsed, true)
    # 同一角色只保持一个在途请求; 新点击仍立即预测, 回复后只提交最新目标.
    if gateway.is_move_path_pending(get_character_uuid()):
        queued_move_target = target
        return
    queued_move_target = Vector2i(-1, -1)
    gateway.send_move_path(get_character_uuid(), protocol_path)

func _get_move_search_region(data: SaMapDataV2, anchor: Vector2i) -> Rect2i:
    var size := Vector2i(mini(MOVE_SEARCH_SIZE, data.width), mini(MOVE_SEARCH_SIZE, data.height))
    # 窗口沿地图边界平移, 保证角色附近仍可使用完整的 30 格宽度.
    var origin := Vector2i(
        clampi(anchor.x - size.x / 2, 0, data.width - size.x),
        clampi(anchor.y - size.y / 2, 0, data.height - size.y)
    )
    return Rect2i(origin, size)

func _find_move_path(data: SaMapDataV2, anchor: Vector2i, target: Vector2i) -> Array[Vector2i]:
    var search_region := _get_move_search_region(data, anchor)
    if not search_region.has_point(target):
        return []
    var finder := AStarGrid2D.new()
    finder.region = search_region
    finder.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
    finder.update()
    for y in range(search_region.position.y, search_region.end.y):
        for x in range(search_region.position.x, search_region.end.x):
            var cell := Vector2i(x, y)
            if data.is_blocked(cell) and data.get_warps_at(cell).is_empty() and cell != anchor:
                finder.set_point_solid(cell)
    return finder.get_id_path(anchor, target)

# 请求回复后提交最后一次点击, 不再等待下一次逐格同步.
func _send_queued_move_if_ready() -> void:
    if queued_move_target.x < 0 or map_renderer == null:
        return
    if GTray.gateway_client.is_move_path_pending(get_character_uuid()):
        return
    var target := queued_move_target
    queued_move_target = Vector2i(-1, -1)
    _request_move_to(target)

func _move_step_duration(from: Vector2i, to: Vector2i) -> int:
    var multiplier := 1.414 if from.x != to.x and from.y != to.y else 1.0
    return roundi(MOVE_BASE_TIME_PER_TILE * multiplier / MOVE_SPEED)

func _direction_for_step(from: Vector2i, to: Vector2i) -> int:
    var delta := to - from
    # 等距投影的画面位移为 ((dx + dy) * 32, (dy - dx) * 24), 朝向按画面方向选择.
    if delta.x > 0:
        if delta.y < 0:
            return GPB.AssetDirection.AssetDirection_Up
        return GPB.AssetDirection.AssetDirection_Right if delta.y > 0 else GPB.AssetDirection.AssetDirection_UpRight
    if delta.x < 0:
        if delta.y > 0:
            return GPB.AssetDirection.AssetDirection_Down
        return GPB.AssetDirection.AssetDirection_Left if delta.y < 0 else GPB.AssetDirection.AssetDirection_DownLeft
    return GPB.AssetDirection.AssetDirection_DownRight if delta.y > 0 else GPB.AssetDirection.AssetDirection_UpLeft

func _direction_for_visual_segment(from: Vector2, to: Vector2, fallback: int) -> int:
    var screen_delta := map_renderer.map_data.map_anchor_continuous(to) - map_renderer.map_data.map_anchor_continuous(from)
    if screen_delta.length_squared() < 0.0001:
        return fallback
    return _direction_for_screen_delta(screen_delta)

func _direction_for_screen_delta(screen_delta: Vector2) -> int:
    var screen_directions := [
        GPB.AssetDirection.AssetDirection_Right, GPB.AssetDirection.AssetDirection_DownRight,
        GPB.AssetDirection.AssetDirection_Down, GPB.AssetDirection.AssetDirection_DownLeft,
        GPB.AssetDirection.AssetDirection_Left, GPB.AssetDirection.AssetDirection_UpLeft,
        GPB.AssetDirection.AssetDirection_Up, GPB.AssetDirection.AssetDirection_UpRight,
    ]
    return screen_directions[posmod(roundi(screen_delta.angle() / (PI / 4.0)), 8)]

func _set_character_motion(direction: int, walking: bool) -> void:
    if direction < GPB.AssetDirection.AssetDirection_Up or direction > GPB.AssetDirection.AssetDirection_UpLeft:
        direction = character_direction
    var action := GPB.CharacterAction.CharacterAction_Walk if walking else GPB.CharacterAction.CharacterAction_Stand
    if direction == character_direction and action == character_action:
        return
    character_direction = direction
    character_action = action
    var effective_attribute = GRecord.get_character_effective_attribute(get_character_uuid())
    var weapon_type := GPB.CharacterWeaponType.CharacterWeaponType_Unarmed
    if effective_attribute != null:
        weapon_type = int(effective_attribute.get_weapon_type())
    character_player.play_character(int(character_record.get_base().get_asset_id()), weapon_type,
        character_direction, character_action, Vector2.ZERO)

func _start_move_path(path: Array[Vector2i], directions: Array[int] = [], due_ms: Array = [], elapsed_ms := 0.0, preserve_view := false) -> void:
    move_visual_origin = map_renderer.map_layer.actor_coordinate if preserve_view and map_renderer != null else Vector2(path[0])
    move_visual_start_ms = elapsed_ms if preserve_view else 0.0
    move_path = path
    move_directions = [directions[0] if directions.size() == path.size() else character_direction]
    for index in range(1, path.size()):
        move_directions.append(_direction_for_step(path[index - 1], path[index]))
    if preserve_view and path.size() > 1 and move_visual_origin != Vector2(path[0]):
        move_directions[1] = _direction_for_visual_segment(move_visual_origin, Vector2(path[1]), move_directions[1])
    move_step_index = 1
    move_route_elapsed_ms = elapsed_ms
    pending_stop_direction = -1
    move_step_due_ms.clear()
    if due_ms.size() == path.size() - 1:
        for due in due_ms:
            move_step_due_ms.append(int(due))
    else:
        var total := 0
        for index in range(1, path.size()):
            total += _move_step_duration(path[index - 1], path[index])
            move_step_due_ms.append(total)
    if path.size() > 1:
        var first_duration := float(_move_step_duration(path[0], path[1]))
        _set_character_motion(move_directions[1], elapsed_ms >= float(move_step_due_ms[0]) - first_duration)
    else:
        _set_character_motion(character_direction, false)

func _process(delta: float) -> void:
    _advance_remote_actors(delta)
    if map_renderer == null or move_step_index >= move_path.size():
        return
    move_route_elapsed_ms += delta * 1000.0
    while move_step_index < move_path.size():
        var from := move_path[move_step_index - 1]
        var to := move_path[move_step_index]
        var duration := float(_move_step_duration(from, to))
        var due := float(move_step_due_ms[move_step_index - 1])
        if move_route_elapsed_ms < due:
            var visual_start := maxf(due - duration, move_visual_start_ms) if move_step_index == 1 else due - duration
            var progress := clampf((move_route_elapsed_ms - visual_start) / maxf(1.0, due - visual_start), 0.0, 1.0)
            var visual_from := move_visual_origin if move_step_index == 1 else Vector2(from)
            map_renderer.set_map_view_position(visual_from.lerp(Vector2(to), progress))
            # 进度为0也可能是上一格刚结束、新一步刚开始, 此时仍应保持Walk.
            # 只有服务端安排的延迟起步尚未到时才站立, 避免每个格点重启动画.
            _set_character_motion(move_directions[move_step_index], move_route_elapsed_ms >= due - duration)
            return
        # 本地格只记录画面已到达的节点, confirmed_move_coordinate 独立保存权威确认.
        local_map_coordinate = to
        _refresh_map_location_label()
        move_step_index += 1
    map_renderer.set_map_position(local_map_coordinate)
    _set_character_motion(pending_stop_direction if pending_stop_direction >= 0 else character_direction, false)
    pending_stop_direction = -1
    active_move_target = Vector2i(-1, -1)

func _on_map_movement_snapshot_received(character_uuid: int, map_id: int, movement) -> void:
    if character_uuid != get_character_uuid() or movement == null or movement.get_position() == null:
        return
    _switch_map(map_id)
    _apply_movement_snapshot(movement)

func _on_move_path_accepted(character_uuid: int, movement) -> void:
    if character_uuid == get_character_uuid() and not GTray.gateway_client.is_move_path_pending(character_uuid):
        _apply_movement_snapshot(movement, true)
        _send_queued_move_if_ready()

func _apply_movement_snapshot(movement, preserve_prediction := false) -> void:
    if movement == null or movement.get_position() == null or map_renderer == null:
        return
    var position = movement.get_position()
    var authoritative := Vector2i(int(position.get_x()), int(position.get_y()))
    confirmed_move_coordinate = authoritative
    var remaining: Array[Vector2i] = []
    var directions: Array[int] = []
    for point in movement.get_remaining_path():
        remaining.append(Vector2i(int(point.get_x()), int(point.get_y())))
        directions.append(int(point.get_direction()))
    if remaining.size() <= 1:
        var waiting_target := queued_move_target
        _stop_at(authoritative, int(position.get_direction()))
        queued_move_target = waiting_target
        return
    # 快照时间相对发送时刻. 以当前画面作为首段起点, 在剩余时间内衔接,
    # 不能把已走过的首段进度再次乘到当前画面上, 也不能忽略服务端截断和计时.
    var visual_cell := local_map_coordinate
    if move_step_index > 0 and move_step_index < move_path.size():
        visual_cell = move_path[move_step_index - 1]
    var current_index := remaining.find(visual_cell)
    if (
        preserve_prediction and move_step_index > 0 and move_step_index < move_path.size()
        and current_index >= 0 and current_index < remaining.size() - 1
        and move_path[move_step_index] == remaining[current_index + 1]
    ):
        # 成功回执认可当前格间段时保留预测时钟. 上行延迟本就使预测领先服务端,
        # 不能把已经走了一半的距离拉长到服务端的剩余时间, 否则会突然减速.
        # 仅替换尚未开始的路线, 碰撞/传送截断仍生效; 拒绝和切图不走此分支.
        move_path = move_path.slice(0, move_step_index + 1)
        move_path.append_array(remaining.slice(current_index + 2))
        move_directions.resize(move_step_index + 1)
        move_step_due_ms.resize(move_step_index)
        var due := move_step_due_ms[-1]
        for index in range(move_step_index + 1, move_path.size()):
            move_directions.append(_direction_for_step(move_path[index - 1], move_path[index]))
            due += _move_step_duration(move_path[index - 1], move_path[index])
            move_step_due_ms.append(due)
        return
    if current_index >= 0 and current_index < remaining.size() - 1:
        remaining = remaining.slice(current_index)
        directions = directions.slice(current_index)
        _start_move_path(remaining, directions, movement.get_step_due_ms().slice(current_index), GTray.gateway_client.get_estimated_one_way_ms(), true)
        return
    if current_index == remaining.size() - 1 and local_map_coordinate == remaining[-1]:
        # 预测已走到服务端认可的终点, 等待最终确认, 不倒走一次剩余路线.
        move_path.clear()
        move_step_index = 0
        _set_character_motion(int(directions[-1]), false)
        return
    local_map_coordinate = authoritative
    _refresh_map_location_label()
    _start_move_path(remaining, directions, movement.get_step_due_ms(), GTray.gateway_client.get_estimated_one_way_ms(), true)

func _on_move_path_rejected(character_uuid: int, movement = null) -> void:
    if character_uuid != get_character_uuid():
        return
    # 拒绝响应携带完整权威路线, 直接撤销预测, 不等待下一格或偷偷重试旧目标.
    active_move_target = Vector2i(-1, -1)
    queued_move_target = Vector2i(-1, -1)
    if movement != null and movement.get_position() != null:
        _apply_movement_snapshot(movement)
    else:
        _stop_at(confirmed_move_coordinate, character_direction)

func _on_move_sync_received(character_uuid: int, event) -> void:
    if character_uuid != get_character_uuid() or event.get_position() == null:
        return
    var point = event.get_position()
    var authoritative := Vector2i(int(point.get_x()), int(point.get_y()))
    confirmed_move_coordinate = authoritative
    if authoritative == local_map_coordinate:
        return
    if move_path.has(authoritative):
        return
    if GTray.gateway_client.is_move_path_pending(character_uuid):
        return
    _stop_at(authoritative, int(point.get_direction()))

func _on_entity_stop_received(character_uuid: int, event) -> void:
    if character_uuid != get_character_uuid() or event.get_entity() == null or event.get_position() == null:
        return
    var identity := _remote_identity(event.get_entity())
    if int(event.get_entity().get_character_uuid()) == character_uuid and int(event.get_entity().get_aid()) == int(GRecord.account_record.get_aid()):
        var point = event.get_position()
        var stop_coordinate := Vector2i(int(point.get_x()), int(point.get_y()))
        if GTray.gateway_client.is_move_path_pending(character_uuid) and int(event.get_reason()) in [GPB.EntityStopReason.EntityStopReason_Replaced, GPB.EntityStopReason.EntityStopReason_Completed]:
            return
        if int(event.get_reason()) == GPB.EntityStopReason.EntityStopReason_Completed and move_step_index < move_path.size() and move_path[-1] == stop_coordinate:
            confirmed_move_coordinate = stop_coordinate
            pending_stop_direction = int(point.get_direction())
            return
        _stop_at(stop_coordinate, int(point.get_direction()))
    elif remote_actors.has(identity):
        var actor := remote_actors[identity] as Dictionary
        var point = event.get_position()
        if int(event.get_reason()) == GPB.EntityStopReason.EntityStopReason_Completed and (actor["directions"] as Array).size() > 1:
            var stop_coordinate := Vector2i(int(point.get_x()), int(point.get_y()))
            if not (actor["path"] as Array).is_empty() and (actor["path"] as Array)[-1] == stop_coordinate:
                actor["stop_direction"] = int(point.get_direction())
                return
            if (actor["path"] as Array).is_empty() and actor["coordinate"] == Vector2(stop_coordinate):
                _set_remote_motion(actor, int(point.get_direction()), false)
                return
        actor["coordinate"] = Vector2(int(point.get_x()), int(point.get_y()))
        actor["path"] = []
        actor["step_index"] = 0
        actor["elapsed_ms"] = 0.0
        _set_remote_motion(actor, int(point.get_direction()), false)
        _publish_remote_actors()

func _stop_at(coordinate: Vector2i, direction: int) -> void:
    move_path.clear()
    move_directions.clear()
    move_step_due_ms.clear()
    move_step_index = 0
    move_route_elapsed_ms = 0.0
    pending_stop_direction = -1
    active_move_target = Vector2i(-1, -1)
    queued_move_target = Vector2i(-1, -1)
    confirmed_move_coordinate = coordinate
    local_map_coordinate = coordinate
    _refresh_map_location_label()
    if map_renderer != null and map_renderer.map_data.is_valid_coordinate(coordinate):
        map_renderer.set_map_position(coordinate)
    _set_character_motion(direction, false)

func _switch_map(map_id: int) -> void:
    if map_id <= 0 or map_id == local_map_id:
        return
    _close_npc_challenge_dialog()
    _close_npc_shop_dialog()
    local_map_id = map_id
    local_map_coordinate = Vector2i(-1, -1)
    move_path.clear()
    move_directions.clear()
    move_step_due_ms.clear()
    move_step_index = 0
    move_route_elapsed_ms = 0.0
    pending_stop_direction = -1
    active_move_target = Vector2i(-1, -1)
    queued_move_target = Vector2i(-1, -1)
    confirmed_move_coordinate = Vector2i(-1, -1)
    _set_character_motion(character_direction, false)
    for actor in remote_actors.values():
        actor["visual"].queue_free()
    remote_actors.clear()
    if map_renderer != null:
        map_renderer.queue_free()
        map_renderer = null
        _apply_display_mode(GTrayConfig.get_display_mode())
    _sync_remote_actors()

func _remote_identity(key) -> String:
    return "%d:%d" % [int(key.get_aid()), int(key.get_character_uuid())]

func _on_character_map_changed(character_uuid: int) -> void:
    if character_uuid == get_character_uuid():
        _sync_remote_actors()
        _face_new_team_leader()

func _face_new_team_leader() -> void:
    var own_team := GTray.get_character_map_state(get_character_uuid()).get("own_team_character_list", []) as Array
    if own_team.size() < 2:
        joined_team_leader_identity = ""
        return
    var leader = own_team[0]
    var key = leader.get_character()
    if key == null:
        return
    var identity := _remote_identity(key)
    if int(key.get_character_uuid()) == get_character_uuid() and int(key.get_aid()) == int(GRecord.account_record.get_aid()):
        joined_team_leader_identity = identity
        return
    if identity == joined_team_leader_identity or leader.get_movement() == null or leader.get_movement().get_position() == null:
        return
    joined_team_leader_identity = identity
    var leader_position = leader.get_movement().get_position()
    var target := Vector2i(int(leader_position.get_x()), int(leader_position.get_y()))
    if target != local_map_coordinate:
        _set_character_motion(_direction_for_step(local_map_coordinate, target), false)

func _sync_remote_actors() -> void:
    if map_renderer == null:
        return
    var state := GTray.get_character_map_state(get_character_uuid())
    if int(state.get("map_id", 0)) != local_map_id:
        map_renderer.set_local_team_leader(false)
        for actor in remote_actors.values():
            actor["team_leader"] = false
        _publish_remote_actors()
        return
    var visible: Dictionary = {}
    var team_list: Array = []
    team_list.append_array(state.get("team_list", []) as Array)
    var own_team := state.get("own_team_character_list", []) as Array
    var local_leader := false
    if own_team.size() > 1:
        var leader_key = own_team[0].get_character()
        local_leader = leader_key != null and int(leader_key.get_aid()) == int(GRecord.account_record.get_aid()) \
            and int(leader_key.get_character_uuid()) == get_character_uuid()
    map_renderer.set_local_team_leader(local_leader)
    if not own_team.is_empty():
        team_list.append(own_team)
    for team in team_list:
        var members: Array = team if team is Array else team.get_character_list()
        for member_index in range(members.size()):
            var info = members[member_index]
            var key = info.get_character()
            if key == null or int(key.get_character_uuid()) == get_character_uuid() and int(key.get_aid()) == int(GRecord.account_record.get_aid()):
                continue
            var identity := _remote_identity(key)
            visible[identity] = true
            var is_leader := members.size() > 1 and member_index == 0
            if remote_actors.has(identity):
                remote_actors[identity]["team_leader"] = is_leader
                continue
            var movement = info.get_movement()
            if movement == null or movement.get_position() == null:
                continue
            var actor := {"visual": CharacterFramePlayer.new(), "coordinate": Vector2(int(movement.get_position().get_x()), int(movement.get_position().get_y())),
                "path": [], "due_ms": [], "directions": [], "elapsed_ms": 0.0, "direction": int(movement.get_position().get_direction()), "walking": false,
                "asset_id": int(info.get_character_id()), "team_leader": is_leader}
            character_root.add_child(actor["visual"])
            actor["visual"].visible = false
            remote_actors[identity] = actor
            _set_remote_motion(actor, int(actor["direction"]), false)
            _set_remote_path(actor, movement.get_remaining_path(), movement.get_step_due_ms(), int(movement.get_next_step_remaining_ms()), false)
    for identity in remote_actors.keys():
        if not visible.has(identity):
            remote_actors[identity]["visual"].queue_free()
            remote_actors.erase(identity)
    _publish_remote_actors()

func _publish_remote_actors() -> void:
    if map_renderer != null and map_renderer.map_layer != null:
        map_renderer.map_layer.set_remote_actor_visuals(remote_actors)

func _set_remote_motion(actor: Dictionary, direction: int, walking: bool) -> void:
    if not Share.is_character_id(int(actor["asset_id"])):
        return
    if direction < GPB.AssetDirection.AssetDirection_Up or direction > GPB.AssetDirection.AssetDirection_UpLeft:
        direction = int(actor["direction"])
        if direction < GPB.AssetDirection.AssetDirection_Up or direction > GPB.AssetDirection.AssetDirection_UpLeft:
            direction = GPB.AssetDirection.AssetDirection_Down
    if int(actor["direction"]) == direction and bool(actor["walking"]) == walking and actor["visual"].get_current_frame_rect().has_area():
        return
    actor["direction"] = direction
    actor["walking"] = walking
    actor["visual"].play_character(int(actor["asset_id"]), GPB.CharacterWeaponType.CharacterWeaponType_Unarmed,
        direction, GPB.CharacterAction.CharacterAction_Walk if walking else GPB.CharacterAction.CharacterAction_Stand, Vector2.ZERO)

func _set_remote_path(actor: Dictionary, protocol_path: Array, step_due_ms: Array, first_step_remaining_ms := 0, preserve_view := true) -> void:
    var path: Array[Vector2i] = []
    var directions: Array[int] = []
    for point in protocol_path:
        path.append(Vector2i(int(point.get_x()), int(point.get_y())))
        directions.append(_direction_for_step(path[-2], path[-1]) if path.size() > 1 else int(point.get_direction()))
    actor["visual_origin"] = actor["coordinate"]
    if path.size() > 1 and actor["visual_origin"] != Vector2(path[0]):
        directions[1] = _direction_for_visual_segment(actor["visual_origin"], Vector2(path[1]), directions[1])
    actor["path"] = path
    actor["directions"] = directions
    actor["due_ms"] = step_due_ms.duplicate()
    var elapsed := 0.0
    if path.size() > 1 and step_due_ms.size() == path.size() - 1:
        elapsed = float(maxi(0, int(step_due_ms[0]) - first_step_remaining_ms))
        if GTray.gateway_client != null:
            elapsed += GTray.gateway_client.get_estimated_one_way_ms()
    actor["elapsed_ms"] = elapsed
    # 新观察者从快照推导格间位置; 已有观察者则从上一帧位置平滑接续.
    actor["visual_start_ms"] = elapsed if preserve_view else -INF
    if not preserve_view and path.size() > 1:
        actor["visual_origin"] = Vector2(path[0])
    actor["stop_direction"] = -1

func _on_entity_move_received(character_uuid: int, event) -> void:
    if character_uuid != get_character_uuid() or event.get_entity() == null:
        return
    var identity := _remote_identity(event.get_entity())
    if identity == _remote_identity_from_own_character():
        _set_own_follow_path(event)
        return
    if remote_actors.has(identity):
        _set_remote_path(remote_actors[identity], event.get_path(), event.get_step_due_ms(), int(event.get_first_step_remaining_ms()))
        _publish_remote_actors()

func _remote_identity_from_own_character() -> String:
    return "%d:%d" % [int(GRecord.account_record.get_aid()), get_character_uuid()]

func _set_own_follow_path(event) -> void:
    var path: Array[Vector2i] = []
    var directions: Array[int] = []
    for point in event.get_path():
        path.append(Vector2i(int(point.get_x()), int(point.get_y())))
        directions.append(int(point.get_direction()))
    if path.size() < 2 or event.get_step_due_ms().size() != path.size() - 1:
        return
    var elapsed := maxi(0, int(event.get_step_due_ms()[0]) - int(event.get_first_step_remaining_ms())) + GTray.gateway_client.get_estimated_one_way_ms()
    _start_move_path(path, directions, event.get_step_due_ms(), float(elapsed), true)

func _advance_remote_actors(delta: float) -> void:
    if map_renderer == null:
        return
    var changed := false
    for actor in remote_actors.values():
        var path: Array = actor["path"]
        var due_ms: Array = actor["due_ms"]
        if path.size() < 2 or due_ms.size() != path.size() - 1:
            continue
        var elapsed := float(actor["elapsed_ms"]) + delta * 1000.0
        actor["elapsed_ms"] = elapsed
        var position := actor["visual_origin"] as Vector2
        var walking := false
        var direction := int(actor["direction"])
        for index in range(1, path.size()):
            var from: Vector2i = path[index - 1]
            var to: Vector2i = path[index]
            var duration := float(_move_step_duration(from, to))
            var due := float(due_ms[index - 1])
            if elapsed < due - duration:
                break
            direction = int((actor["directions"] as Array)[index])
            if elapsed < due:
                var visual_from := (actor["visual_origin"] as Vector2) if index == 1 else Vector2(from)
                var visual_start := maxf(due - duration, float(actor.get("visual_start_ms", 0.0))) if index == 1 else due - duration
                position = visual_from.lerp(Vector2(to), clampf((elapsed - visual_start) / maxf(1.0, due - visual_start), 0.0, 1.0))
                walking = true
                break
            position = Vector2(to)
        actor["coordinate"] = position
        _set_remote_motion(actor, direction, walking)
        if elapsed >= float(due_ms[-1]):
            actor["path"] = []
            actor["due_ms"] = []
            if int(actor.get("stop_direction", -1)) >= 0:
                _set_remote_motion(actor, int(actor["stop_direction"]), false)
        changed = true
    if changed:
        map_renderer.map_layer.queue_redraw()
