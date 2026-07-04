class_name SettingDialogController
extends Node

# 设置窗口是托盘 `设置...` 打开的独立 native Window.
# 当前第一版按参考图复刻一个复古辅助面板: 调试, 缩放, 透明, `隐藏石器` 和 `鼠标穿透`
# 登录凭据和手动登入按钮在 `选项... -> 登入`, 启动自动登入只读取同一份 setting.login 状态.
# 会控制主窗口或完整联网登录流程, 其他控件只保存本地 UI 状态到 tray.yaml, 不启动本地业务模拟或外部自动化.
# 继续使用独立 Window, 是为了让该普通不透明工具面板不受桌宠主窗口透明度, 缩放和鼠标穿透影响.
const DIALOG_SIZE := Vector2i(452, 720)
const BATTLE_SETTING_DIALOG_SIZE := Vector2i(960, 360)
const CREATE_CHARACTER_DIALOG_SIZE := Vector2i(400, 330)
const DIALOG_MARGIN := 2
const LEFT_COLUMN_WIDTH := 220
const RIGHT_COLUMN_WIDTH := 216
const COLUMN_SPACING := 4
const GROUP_SPACING := 2
const ROW_SPACING := 2
const UI_FONT_SIZE := 14
const COMPACT_FONT_SIZE := 12
const CONTROL_HEIGHT := 18
const BLANK_ROW_HEIGHT := 12
const SETTING_SLIDER_WIDTH := 118.0
const WINDOW_SLIDER_LABEL_WIDTH := 34.0
const WINDOW_SLIDER_VALUE_WIDTH := 42.0
const WINDOW_SLIDER_WIDTH := SETTING_SLIDER_WIDTH
const SETTING_WINDOW_BASE_TITLE := "设置"
const CHARACTER_SLOT_TAB_HEIGHT := 168.0
const CHARACTER_SLOT_COUNT := 5
const CHARACTER_SLOT_PREVIEW_HEIGHT := 76.0
const CHARACTER_SLOT_PREVIEW_ANCHOR_Y := 58.0
const CHARACTER_SLOT_PREVIEW_SCALE := Vector2(0.8, 0.8)
const CHARACTER_NICK_MAX_LENGTH := 12
const CREATE_CHARACTER_OPTION_WIDTH := 268.0
const CREATE_CHARACTER_NICK_WIDTH := 268.0
const CREATE_CHARACTER_ELEMENTAL_TOTAL := 10
const CREATE_CHARACTER_ELEMENTAL_SLIDER_WIDTH := SETTING_SLIDER_WIDTH
const CREATE_CHARACTER_ELEMENTAL_VALUE_WIDTH := 24.0
const CREATE_CHARACTER_ATTRIBUTE_TOTAL := 20
const CREATE_CHARACTER_ATTRIBUTE_SLIDER_WIDTH := SETTING_SLIDER_WIDTH
const CREATE_CHARACTER_ATTRIBUTE_VALUE_WIDTH := 24.0
const BATTLE_PERCENT_SLIDER_WIDTH := 62.0
const BATTLE_PERCENT_VALUE_WIDTH := 34.0
const PANEL_COLOR := Color(0.86, 0.86, 0.86, 1.0)
const GROUP_COLOR := Color(0.91, 0.91, 0.91, 1.0)
const INPUT_COLOR := Color(0.98, 0.98, 0.98, 1.0)
const INPUT_PRESSED_COLOR := Color(0.84, 0.84, 0.84, 1.0)
const TAB_SELECTED_COLOR := Color(0.10, 0.38, 0.82, 1.0)
const TAB_SELECTED_TEXT_COLOR := Color(1.0, 1.0, 1.0, 1.0)
const BORDER_COLOR := Color(0.56, 0.56, 0.56, 1.0)
const TEXT_COLOR := Color(0.0, 0.0, 0.0, 1.0)
const LINE_EDIT_SELECTION_COLOR := Color(0.10, 0.38, 0.82, 0.35)
const ERROR_TEXT_COLOR := Color(0.72, 0.0, 0.0, 1.0)

const MODE_TABS := ["主控", "战况", "脚本"]
const SWITCH_PET_OPTIONS := ["1:无"]
const BATTLE_SETTING_TABS := ["人物设置", "其他设置", "捕捉宠物设置", "一般设置", "说话设置"]
const BATTLE_ACTION_OPTIONS := ["攻击", "防御", "使用精灵", "使用魔法", "逃跑"]
const BATTLE_SPIRIT_OPTIONS := ["帽子精灵", "衣服精灵", "水之滋润"]
const BATTLE_MAGIC_SPIRIT_OPTIONS := ["帽子精灵", "衣服精灵", "武器精灵", "左饰精灵", "右饰精灵"]
const BATTLE_LIMIT_OPTIONS := ["不限制"]
const BATTLE_PET_SKILL_EMPTY_OPTIONS := ["1. 无"]
const AuthClientScript := preload("res://scripts/net/auth.client.gd")
const CharacterFramePlayerScript := preload("res://scripts/animation/character.player.gd")

# `自动登入` 完成 HTTP login, gateway verify 和 AccountRecord 流程后, 通知上层接管 gateway 并等待角色上线创建场景.
signal account_login_completed(session: Dictionary)
# `调试` 勾选状态直接写入 window.debug_border, 上层只负责让主窗口重绘.
signal debug_border_changed(enabled: bool)
signal auto_encounter_changed(enabled: bool)
signal auto_combat_changed(enabled: bool)

var dialog_window: Window
var battle_setting_window: Window
var create_character_window: Window
var state: Dictionary = {}
var window_controller: WindowController
var native_window_helper := WindowsClickThroughHelper.new()
var auth_client
var create_character_slot_index := -1
var selected_character_slot_index := 0
var create_character_option: OptionButton
var create_character_nick_edit: LineEdit
var create_character_elemental_sliders: Dictionary = {}
var create_character_elemental_value_labels: Dictionary = {}
var create_character_elemental_values: Dictionary = {}
var create_character_elemental_adjusting := false
var create_character_remaining_label: Label
var create_character_attribute_sliders: Dictionary = {}
var create_character_attribute_value_labels: Dictionary = {}
var create_character_attribute_values: Dictionary = {}
var create_character_attribute_adjusting := false
var create_character_attribute_remaining_label: Label
var create_character_confirm_button: Button
var create_character_status_label: Label

# 初始化时创建窗口和控件树.
# 之后重复打开只同步配置状态并 show, 不在托盘点击路径里重新构建整棵 UI.
func initialize(controller: WindowController) -> void:
    window_controller = controller
    _build_dialog()
    _ensure_auth_client()
    if not GTray.character_create_completed.is_connected(_on_character_create_completed):
        GTray.character_create_completed.connect(_on_character_create_completed)
    if not GTray.character_create_failed.is_connected(_on_character_create_failed):
        GTray.character_create_failed.connect(_on_character_create_failed)
    if not GTray.character_online_completed.is_connected(_on_character_online_completed):
        GTray.character_online_completed.connect(_on_character_online_completed)
    if not GTray.character_online_failed.is_connected(_on_character_online_failed):
        GTray.character_online_failed.connect(_on_character_online_failed)
    if not GTray.character_offline_completed.is_connected(_on_character_offline_completed):
        GTray.character_offline_completed.connect(_on_character_offline_completed)
    if not GTray.character_offline_failed.is_connected(_on_character_offline_failed):
        GTray.character_offline_failed.connect(_on_character_offline_failed)

# 显示复古设置辅助面板.
# 每次显示前都重新读取 tray.yaml, 让用户手工改配置或旧配置补段后能立即反映到 UI.
func show_dialog() -> void:
    if dialog_window == null:
        _build_dialog()

    _reload_dialog_content()
    var screen := DisplayServer.window_get_current_screen()
    dialog_window.current_screen = screen
    dialog_window.position = _centered_position(DIALOG_SIZE, screen)
    dialog_window.size = DIALOG_SIZE
    dialog_window.min_size = DIALOG_SIZE
    dialog_window.max_size = DIALOG_SIZE
    dialog_window.mode = Window.MODE_WINDOWED
    dialog_window.show()
    set_process(true)
    _schedule_native_window_constraints()
    dialog_window.grab_focus()

# 创建 native 窗口外壳.
# Window.force_native=true 让它成为真实系统窗口, 不继承桌宠主窗口的点击穿透和透明外壳行为.
func _build_dialog() -> void:
    if dialog_window != null:
        return

    state = GTrayConfig.get_setting_state()

    dialog_window = Window.new()
    dialog_window.name = "SettingDialogWindow"
    dialog_window.title = SETTING_WINDOW_BASE_TITLE
    dialog_window.visible = false
    dialog_window.force_native = true
    dialog_window.transparent = false
    dialog_window.transparent_bg = false
    dialog_window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
    dialog_window.size = DIALOG_SIZE
    dialog_window.min_size = DIALOG_SIZE
    dialog_window.max_size = DIALOG_SIZE
    dialog_window.unresizable = true
    dialog_window.close_requested.connect(_hide_dialog)
    add_child(dialog_window)

    _rebuild_content()

func _process(_delta: float) -> void:
    _enforce_fixed_window_size()

func _enforce_fixed_window_size() -> void:
    if dialog_window == null or not dialog_window.visible:
        return

    dialog_window.min_size = DIALOG_SIZE
    dialog_window.max_size = DIALOG_SIZE
    if dialog_window.mode == Window.MODE_MINIMIZED:
        return

    var is_maximized_mode := dialog_window.mode == Window.MODE_MAXIMIZED
    var is_fullscreen_mode := dialog_window.mode == Window.MODE_FULLSCREEN or dialog_window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
    if is_maximized_mode or is_fullscreen_mode:
        dialog_window.mode = Window.MODE_WINDOWED

    if dialog_window.size != DIALOG_SIZE:
        dialog_window.size = DIALOG_SIZE

func _apply_native_window_flags() -> void:
    if dialog_window == null:
        return

    DisplayServer.window_set_flag(
        DisplayServer.WINDOW_FLAG_RESIZE_DISABLED,
        true,
        dialog_window.get_window_id()
    )

# Window 节点加入树后不会立刻拥有 Windows HWND.
# 标题栏样式必须等 show() 之后再延后一帧应用, 否则 DisplayServer 会找不到 p_window.
func _schedule_native_window_constraints() -> void:
    call_deferred("_apply_native_window_constraints_after_show")

func _apply_native_window_constraints_after_show() -> void:
    await get_tree().process_frame
    if dialog_window == null or not dialog_window.visible:
        return

    _apply_native_window_flags()
    _disable_native_maximize()
    _enforce_fixed_window_size()

func _disable_native_maximize() -> void:
    if dialog_window == null or OS.get_name() != "Windows":
        return

    native_window_helper.set_maximize_enabled(dialog_window.get_window_id(), false)

# 重新读取配置并重建内容树.
# 当前控件数量较多, 但窗口尺寸很小; 重新构建比维护一大批控件引用更直接, 也能避免旧 signal 状态残留.
func _reload_dialog_content() -> void:
    state = GTrayConfig.get_setting_state()
    _clear_window_content()
    _rebuild_content()

# 启动时如果本地配置已启用自动登入, 复用设置窗口里的登录完成信号链路完成联网登录.
# 这里重新读取配置, 避免 initialize() 后外部补齐或迁移 tray.yaml 导致状态过期.
func run_auto_login_if_enabled() -> void:
    state = GTrayConfig.get_setting_state()
    if _section_bool("login", "auto_login"):
        _start_configured_login()

func release_gateway_client():
    if auth_client == null or not is_instance_valid(auth_client):
        return null

    return auth_client.release_gateway_client()

func refresh_dialog_content_if_visible() -> void:
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()

func _ensure_auth_client() -> void:
    if auth_client != null and is_instance_valid(auth_client):
        return

    auth_client = AuthClientScript.new()
    auth_client.name = "AuthClient"
    add_child(auth_client)
    auth_client.auth_succeeded.connect(_on_auth_succeeded)
    auth_client.auth_failed.connect(_on_auth_failed)

func _clear_window_content() -> void:
    if dialog_window == null:
        return

    for child in dialog_window.get_children():
        dialog_window.remove_child(child)
        child.free()

func _rebuild_content() -> void:
    var root_panel := PanelContainer.new()
    _apply_panel_style(root_panel, PANEL_COLOR)
    root_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dialog_window.add_child(root_panel)

    var root_margin := MarginContainer.new()
    root_margin.add_theme_constant_override("margin_left", DIALOG_MARGIN)
    root_margin.add_theme_constant_override("margin_top", DIALOG_MARGIN)
    root_margin.add_theme_constant_override("margin_right", DIALOG_MARGIN)
    root_margin.add_theme_constant_override("margin_bottom", DIALOG_MARGIN)
    root_panel.add_child(root_margin)

    root_margin.add_child(_build_mode_tabs())

func _build_mode_tabs() -> TabContainer:
    var tabs := TabContainer.new()
    tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _apply_tab_theme(tabs)

    var current_mode := _normalized_mode()
    var main_page := _build_main_tab_page()
    main_page.name = "主控"
    tabs.add_child(main_page)
    for tab_name in ["战况", "脚本"]:
        var blank_page := Control.new()
        blank_page.name = tab_name
        blank_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        blank_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
        tabs.add_child(blank_page)

    var tab_index := MODE_TABS.find(current_mode)
    if tab_index >= 0:
        tabs.current_tab = tab_index
    tabs.tab_changed.connect(_on_tab_changed)
    _update_setting_window_title_for_mode(tabs.current_tab)
    return tabs

func _build_main_tab_page() -> Control:
    var body := HBoxContainer.new()
    body.add_theme_constant_override("separation", COLUMN_SPACING)
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL

    body.add_child(_build_left_column())
    body.add_child(_build_right_column())
    return body

func _normalized_mode() -> String:
    var current_mode := str(state.get("mode", "主控"))
    if current_mode.is_empty() or not MODE_TABS.has(current_mode):
        current_mode = "主控"
        state["mode"] = current_mode
        _save_state()
    return current_mode

func _build_left_column() -> Control:
    var column := VBoxContainer.new()
    column.custom_minimum_size = Vector2(LEFT_COLUMN_WIDTH, 0.0)
    column.add_theme_constant_override("separation", GROUP_SPACING)
    column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    column.size_flags_vertical = Control.SIZE_EXPAND_FILL

    column.add_child(_build_login_group())
    column.add_child(_blank_area(132.0))
    column.add_child(_blank_area(146.0))
    column.add_child(_build_guess_group())
    return column

func _build_right_column() -> Control:
    var column := VBoxContainer.new()
    column.custom_minimum_size = Vector2(RIGHT_COLUMN_WIDTH, 0.0)
    column.add_theme_constant_override("separation", GROUP_SPACING)
    column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    column.size_flags_vertical = Control.SIZE_EXPAND_FILL

    column.add_child(_blank_row())
    column.add_child(_build_general_group())
    column.add_child(_build_combat_group())
    column.add_child(_build_status_group())
    column.add_child(_build_bottom_group())
    column.add_child(_build_link_grid())
    return column

func _build_login_group() -> Control:
    var box := _create_group("全局", [_account_id_header_label()])
    box.add_child(_row([
        _debug_border_check(),
        _check("屏蔽声音", "login", "mute_sound"),
    ]))
    box.add_child(_row([
        _check("隐藏石器", "login", "hide_stoneage"),
        _check("鼠标穿透", "login", "click_through"),
    ]))
    box.add_child(_scale_slider_row())
    box.add_child(_opacity_slider_row())
    box.add_child(_build_character_slot_tabs())

    box.add_child(_blank_row())
    return _group_panel(box)

func _build_character_slot_tabs() -> Control:
    var root := VBoxContainer.new()
    root.add_theme_constant_override("separation", ROW_SPACING)
    root.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", ROW_SPACING)
    header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var title := _label("角色")
    title.custom_minimum_size = Vector2(0.0, CONTROL_HEIGHT - 4.0)
    header.add_child(title)
    var title_line := HSeparator.new()
    title_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title_line)
    root.add_child(header)

    var tabs := TabContainer.new()
    tabs.custom_minimum_size = Vector2(0.0, CHARACTER_SLOT_TAB_HEIGHT)
    tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tabs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    _apply_tab_theme(tabs)
    for slot_index in range(CHARACTER_SLOT_COUNT):
        var page := _build_character_slot_panel(slot_index)
        page.name = str(slot_index + 1)
        tabs.add_child(page)
    selected_character_slot_index = clampi(selected_character_slot_index, 0, CHARACTER_SLOT_COUNT - 1)
    tabs.current_tab = selected_character_slot_index
    tabs.tab_changed.connect(_on_character_slot_tab_changed)
    root.add_child(tabs)
    GTray.activate_character_slot(selected_character_slot_index)
    return root

func _build_character_slot_panel(slot_index: int) -> Control:
    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 4)
    margin.add_theme_constant_override("margin_top", 4)
    margin.add_theme_constant_override("margin_right", 4)
    margin.add_theme_constant_override("margin_bottom", 4)
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    margin.size_flags_vertical = Control.SIZE_EXPAND_FILL

    var body := VBoxContainer.new()
    body.add_theme_constant_override("separation", 0)
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    margin.add_child(body)

    if GRecord.account_record == null:
        _add_character_slot_labels(body, ["未登录", "完成登入后显示角色信息."])
        return margin

    var character_record = _character_record_at_slot(slot_index)
    if character_record == null:
        _add_character_slot_labels(body, ["空角色", "槽位 %d 暂无角色." % (slot_index + 1)])
        var create_button := _link_button("创建", _on_create_character_pressed.bind(slot_index))
        create_button.custom_minimum_size = Vector2(58.0, CONTROL_HEIGHT)
        body.add_child(create_button)
        return margin

    var preview := _build_character_slot_preview(character_record)
    if preview != null:
        body.add_child(preview)
    _add_character_slot_labels(body, _character_slot_lines(character_record))
    _add_character_online_button(body, character_record)

    return margin

func _build_character_slot_preview(character_record) -> Control:
    var character_id := int(character_record.get_asset_id())
    if not Share.is_character_id(character_id) or not GCfgMgr.character_config.get_ids().has(character_id):
        return null

    var character_entry: ConfigCharacter.Entry = GCfgMgr.character_config.get_by_id(character_id)
    if character_entry == null:
        return null

    var preview_area := Control.new()
    preview_area.custom_minimum_size = Vector2(0.0, CHARACTER_SLOT_PREVIEW_HEIGHT)
    preview_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    preview_area.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    preview_area.clip_contents = true

    # 角色播放器继承 Node2D, 预览区本身仍交给 Control 布局.
    # root 的位置就是动画锚点, resize 时按实际宽度重新居中, 避免固定窗口主题变化后角色偏左.
    var root := Node2D.new()
    preview_area.add_child(root)
    preview_area.resized.connect(_sync_character_slot_preview_position.bind(preview_area, root))
    call_deferred("_sync_character_slot_preview_position", preview_area, root)

    var player: CharacterFramePlayer = CharacterFramePlayerScript.new()
    player.scale = CHARACTER_SLOT_PREVIEW_SCALE
    player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    root.add_child(player)
    player.play_character(
        character_id,
        GPB.CharacterWeaponType.CharacterWeaponType_Unarmed,
        GPB.AssetDirection.AssetDirection_Down,
        GPB.CharacterAction.CharacterAction_Stand,
        Vector2.ZERO
    )
    return preview_area

func _sync_character_slot_preview_position(preview_area: Control, root: Node2D) -> void:
    if preview_area == null or root == null or not is_instance_valid(preview_area) or not is_instance_valid(root):
        return

    root.position = Vector2(preview_area.size.x * 0.5, CHARACTER_SLOT_PREVIEW_ANCHOR_Y)

func _add_character_slot_labels(body: VBoxContainer, lines: Array[String]) -> void:
    for line_text in lines:
        var label := _label(line_text, COMPACT_FONT_SIZE)
        label.clip_text = true
        label.custom_minimum_size = Vector2(0.0, CONTROL_HEIGHT)
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        body.add_child(label)

func _character_record_at_slot(slot_index: int):
    var character_list: Array = GRecord.account_record.get_character_record_list()
    if slot_index < 0 or slot_index >= character_list.size():
        return null

    var character_record = character_list[slot_index]
    if character_record == null or int(character_record.get_uuid()) == 0:
        return null

    return character_record

func _character_slot_lines(character_record) -> Array[String]:
    var character_uuid := int(character_record.get_uuid())
    var online_text := "在线" if GTray.is_character_online(character_uuid) else "离线"
    return [
        "uuid: %d" % character_uuid,
        "昵称: %s" % str(character_record.get_nick()),
        "等级: %d  状态: %s" % [_character_record_level(character_record), online_text],
    ]

func _add_character_online_button(body: VBoxContainer, character_record) -> void:
    var character_uuid := int(character_record.get_uuid())
    var online := GTray.is_character_online(character_uuid)
    var callback := _on_character_offline_pressed.bind(character_uuid) if online else _on_character_online_pressed.bind(character_uuid)
    var button := _link_button("下线" if online else "上线", callback)
    button.custom_minimum_size = Vector2(58.0, CONTROL_HEIGHT)
    body.add_child(button)

func _character_record_level(character_record) -> int:
    var asset_records: Dictionary = character_record.get_asset_id_record_map()
    var exp := int(asset_records.get(GPB.AssetIDRecord.AssetIDRecord_Exp, 0))
    return GCfgMgr.experience.get_level(exp)

func _update_setting_window_title_for_mode(tab_index: int) -> void:
    if dialog_window == null:
        return

    if tab_index < 0 or tab_index >= MODE_TABS.size() or MODE_TABS[tab_index] != "主控":
        dialog_window.title = SETTING_WINDOW_BASE_TITLE
        return

    _update_setting_window_title_for_character_slot(selected_character_slot_index)

func _update_setting_window_title_for_character_slot(slot_index: int) -> void:
    if dialog_window == null:
        return

    dialog_window.title = _setting_window_character_title(slot_index)

func _setting_window_character_title(slot_index: int) -> String:
    var character_record = null
    if GRecord.account_record != null:
        character_record = _character_record_at_slot(slot_index)
    if character_record == null:
        return "%s-未创建角色" % SETTING_WINDOW_BASE_TITLE

    return "%s-uuid:%d-%s-lv:%d" % [
        SETTING_WINDOW_BASE_TITLE,
        int(character_record.get_uuid()),
        str(character_record.get_nick()),
        _character_record_level(character_record),
    ]

func _build_guess_group() -> Control:
    var box := _create_group("")
    box.add_child(_blank_row())
    box.add_child(_blank_row())
    box.add_child(_blank_row())
    return _group_panel(box)

func _build_general_group() -> Control:
    var box := _create_group("一般设定")
    box.add_child(_row([
        _blank_control(100.0),
        _blank_control(100.0),
    ]))

    box.add_child(_blank_row())
    box.add_child(_blank_row())

    box.add_child(_row([
        _blank_control(100.0),
        _blank_control(100.0),
    ]))
    box.add_child(_row([
        _blank_control(100.0),
        _blank_control(100.0),
    ]))
    return _group_panel(box)

func _build_combat_group() -> Control:
    var box := _create_group("战斗设定")
    box.add_child(_row([
        _check("自动战斗", "combat", "auto_combat", 94.0),
        _check("快速战斗", "combat", "quick_combat", 94.0),
    ]))
    box.add_child(_row([
        _check("自动遇敌", "combat", "auto_encounter", 94.0),
        _blank_control(100.0),
    ]))
    box.add_child(_row([
        _blank_control(100.0),
        _check("详细资料", "combat", "detail_info", 94.0),
    ]))
    box.add_child(_row([
        _check("自动捉宠", "combat", "auto_capture", 94.0),
        _check("落马逃跑", "combat", "escape_on_encounter", 94.0),
    ]))
    box.add_child(_row([
        _check("自动逃跑", "combat", "auto_escape", 94.0),
        _check("锁定宠物", "combat", "lock_pet", 94.0),
    ]))
    box.add_child(_row([
        _check("指定攻击", "combat", "specified_attack", 94.0),
        _check("指定逃跑", "combat", "specified_escape", 94.0),
    ]))
    box.add_child(_labeled_option_row("换战宠", SWITCH_PET_OPTIONS, "combat", "switch_pet", 110.0))
    box.add_child(_row([
        _check("原地锁定", "combat", "ground_lock", 94.0),
        _check("显示经验", "combat", "show_exp", 94.0),
    ]))
    return _group_panel(box)

func _build_status_group() -> Control:
    var box := _create_group("状态")
    box.add_child(_blank_row())
    box.add_child(_labeled_line_edit_row("当前坐标:", "status", "current_coord", 126.0))
    box.add_child(_blank_row())
    box.add_child(_labeled_line_edit_row("身上现金:", "status", "cash", 126.0))
    box.add_child(_labeled_line_edit_row("游戏时间:", "status", "game_time", 126.0))
    return _group_panel(box)

func _build_bottom_group() -> Control:
    var box := _create_group("")
    box.add_child(_row([
        _check("组队", "bottom", "team", 50.0),
        _check("决斗", "bottom", "duel", 50.0),
        _blank_control(34.0),
        _blank_control(34.0),
    ]))
    box.add_child(_row([
        _check("交易", "bottom", "trade", 50.0),
        _check("名片", "bottom", "card", 50.0),
        _blank_control(76.0),
    ]))
    return _group_panel(box)

func _build_link_grid() -> Control:
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 30)
    grid.add_theme_constant_override("v_separation", 2)
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for text in ["资料显示", "战斗设置", "情报显示", "脚本制作", "地图显示", "行者在线"]:
        if text == "战斗设置":
            grid.add_child(_link_button(text, _on_battle_setting_button_pressed))
        else:
            grid.add_child(_label(text))
    return grid

func _link_button(label_text: String, pressed_callback: Callable) -> Button:
    var button := Button.new()
    button.text = label_text
    button.focus_mode = Control.FOCUS_NONE
    button.custom_minimum_size = Vector2(74.0, CONTROL_HEIGHT)
    button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_text_theme(button)
    _apply_button_box_theme(button)
    button.pressed.connect(pressed_callback)
    return button

func _on_battle_setting_button_pressed() -> void:
    _show_battle_setting_dialog()

func _on_create_character_pressed(slot_index: int) -> void:
    _show_create_character_dialog(slot_index)

func _show_create_character_dialog(slot_index: int) -> void:
    create_character_slot_index = slot_index
    if create_character_window == null:
        _build_create_character_dialog()

    _clear_create_character_content()
    _rebuild_create_character_content()

    var screen := DisplayServer.window_get_current_screen()
    create_character_window.current_screen = screen
    create_character_window.position = _mouse_positioned_position(CREATE_CHARACTER_DIALOG_SIZE, screen)
    create_character_window.size = CREATE_CHARACTER_DIALOG_SIZE
    create_character_window.min_size = CREATE_CHARACTER_DIALOG_SIZE
    create_character_window.max_size = CREATE_CHARACTER_DIALOG_SIZE
    create_character_window.mode = Window.MODE_WINDOWED
    create_character_window.show()
    create_character_window.grab_focus()
    if create_character_nick_edit != null and is_instance_valid(create_character_nick_edit):
        create_character_nick_edit.grab_focus()

func _build_create_character_dialog() -> void:
    if create_character_window != null:
        return

    create_character_window = Window.new()
    create_character_window.name = "CreateCharacterDialogWindow"
    create_character_window.title = "创建角色"
    create_character_window.visible = false
    create_character_window.force_native = true
    create_character_window.transparent = false
    create_character_window.transparent_bg = false
    create_character_window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
    create_character_window.size = CREATE_CHARACTER_DIALOG_SIZE
    create_character_window.min_size = CREATE_CHARACTER_DIALOG_SIZE
    create_character_window.max_size = CREATE_CHARACTER_DIALOG_SIZE
    create_character_window.unresizable = true
    create_character_window.close_requested.connect(_hide_create_character_dialog)
    add_child(create_character_window)

func _hide_create_character_dialog() -> void:
    if create_character_window != null:
        create_character_window.hide()

func _clear_create_character_content() -> void:
    if create_character_window == null:
        return

    for child in create_character_window.get_children():
        create_character_window.remove_child(child)
        child.free()

func _rebuild_create_character_content() -> void:
    create_character_option = null
    create_character_nick_edit = null
    create_character_elemental_sliders = {}
    create_character_elemental_value_labels = {}
    create_character_elemental_values = _default_create_character_elemental()
    create_character_elemental_adjusting = false
    create_character_remaining_label = null
    create_character_attribute_sliders = {}
    create_character_attribute_value_labels = {}
    create_character_attribute_values = _default_create_character_attribute()
    create_character_attribute_adjusting = false
    create_character_attribute_remaining_label = null
    create_character_confirm_button = null
    create_character_status_label = null

    var root_panel := PanelContainer.new()
    _apply_panel_style(root_panel, PANEL_COLOR)
    root_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    create_character_window.add_child(root_panel)

    var root_margin := MarginContainer.new()
    root_margin.add_theme_constant_override("margin_left", 8)
    root_margin.add_theme_constant_override("margin_top", 8)
    root_margin.add_theme_constant_override("margin_right", 8)
    root_margin.add_theme_constant_override("margin_bottom", 8)
    root_panel.add_child(root_margin)

    var body := VBoxContainer.new()
    body.add_theme_constant_override("separation", ROW_SPACING)
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    root_margin.add_child(body)

    create_character_option = _create_character_option()
    body.add_child(_row([
        _fixed_label("角色:", 74.0),
        create_character_option,
    ]))

    create_character_nick_edit = LineEdit.new()
    create_character_nick_edit.caret_blink = true
    create_character_nick_edit.caret_force_displayed = false
    create_character_nick_edit.custom_minimum_size = Vector2(CREATE_CHARACTER_NICK_WIDTH, CONTROL_HEIGHT)
    create_character_nick_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    create_character_nick_edit.mouse_default_cursor_shape = Control.CURSOR_IBEAM
    create_character_nick_edit.add_theme_font_size_override("font_size", UI_FONT_SIZE)
    create_character_nick_edit.add_theme_color_override("font_color", TEXT_COLOR)
    create_character_nick_edit.add_theme_color_override("font_uneditable_color", TEXT_COLOR)
    create_character_nick_edit.add_theme_color_override("font_placeholder_color", TEXT_COLOR)
    create_character_nick_edit.add_theme_color_override("font_outline_color", TEXT_COLOR)
    create_character_nick_edit.add_theme_color_override("caret_color", TEXT_COLOR)
    create_character_nick_edit.add_theme_color_override("selection_color", LINE_EDIT_SELECTION_COLOR)
    create_character_nick_edit.add_theme_constant_override("caret_width", 2)
    _apply_line_edit_theme(create_character_nick_edit)
    create_character_nick_edit.text_changed.connect(_on_create_character_nick_changed)
    create_character_nick_edit.focus_entered.connect(_on_create_character_nick_focus_entered)
    create_character_nick_edit.focus_exited.connect(_on_create_character_nick_focus_exited)
    body.add_child(_row([
        _fixed_label("昵称:", 74.0),
        create_character_nick_edit,
    ]))
    body.add_child(_create_character_elemental_slider_row("属性:", "earth", "地"))
    body.add_child(_create_character_elemental_slider_row("", "water", "水"))
    body.add_child(_create_character_elemental_slider_row("", "fire", "火"))
    body.add_child(_create_character_elemental_slider_row("", "wind", "风"))

    create_character_remaining_label = _label("", COMPACT_FONT_SIZE)
    create_character_remaining_label.clip_text = true
    create_character_remaining_label.custom_minimum_size = Vector2(0.0, CONTROL_HEIGHT)
    create_character_remaining_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_child(_row([
        _fixed_label("", 74.0),
        create_character_remaining_label,
    ]))
    body.add_child(_create_character_attribute_slider_row("状态:", "vitality", "体力"))
    body.add_child(_create_character_attribute_slider_row("", "strength", "腕力"))
    body.add_child(_create_character_attribute_slider_row("", "toughness", "耐力"))
    body.add_child(_create_character_attribute_slider_row("", "dexterity", "速度"))

    create_character_attribute_remaining_label = _label("", COMPACT_FONT_SIZE)
    create_character_attribute_remaining_label.clip_text = true
    create_character_attribute_remaining_label.custom_minimum_size = Vector2(0.0, CONTROL_HEIGHT)
    create_character_attribute_remaining_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_child(_row([
        _fixed_label("", 74.0),
        create_character_attribute_remaining_label,
    ]))

    var action_row := HBoxContainer.new()
    action_row.add_theme_constant_override("separation", ROW_SPACING)
    action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    create_character_confirm_button = _link_button("确定", _on_create_character_confirm_pressed)
    create_character_confirm_button.custom_minimum_size = Vector2(58.0, CONTROL_HEIGHT)
    action_row.add_child(create_character_confirm_button)
    var cancel_button := _link_button("取消", _hide_create_character_dialog)
    cancel_button.custom_minimum_size = Vector2(58.0, CONTROL_HEIGHT)
    action_row.add_child(cancel_button)
    body.add_child(action_row)

    create_character_status_label = _label("", COMPACT_FONT_SIZE)
    create_character_status_label.clip_text = true
    create_character_status_label.custom_minimum_size = Vector2(0.0, CONTROL_HEIGHT)
    create_character_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_child(create_character_status_label)

    _update_create_character_confirm_state()

func _create_character_option() -> OptionButton:
    var option := OptionButton.new()
    option.custom_minimum_size = Vector2(CREATE_CHARACTER_OPTION_WIDTH, CONTROL_HEIGHT)
    option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _apply_text_theme(option)
    _apply_button_box_theme(option)

    for character_id in GCfgMgr.character_config.get_ids():
        var entry: ConfigCharacter.Entry = GCfgMgr.character_config.get_by_id(int(character_id))
        if entry == null or not entry.is_role:
            continue
        option.add_item("%s / %s / %d" % [entry.name, entry.color, int(character_id)])
        option.set_item_metadata(option.get_item_count() - 1, int(character_id))

    return option

func _on_create_character_nick_changed(_text: String) -> void:
    _update_create_character_confirm_state()

func _create_character_elemental_slider_row(row_label: String, key: String, elemental_label: String) -> Control:
    var slider := HSlider.new()
    slider.min_value = 0.0
    slider.max_value = float(CREATE_CHARACTER_ELEMENTAL_TOTAL)
    slider.step = 1.0
    slider.value = float(_create_character_elemental_value(key, 0))
    slider.custom_minimum_size = Vector2(CREATE_CHARACTER_ELEMENTAL_SLIDER_WIDTH, CONTROL_HEIGHT)
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.value_changed.connect(_on_create_character_elemental_changed.bind(key))
    create_character_elemental_sliders[key] = slider

    var value_label := _fixed_label(str(_create_character_elemental_value(key, 0)), CREATE_CHARACTER_ELEMENTAL_VALUE_WIDTH)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    create_character_elemental_value_labels[key] = value_label

    return _row([
        _fixed_label(row_label, 74.0),
        _fixed_label(elemental_label, 16.0),
        slider,
        value_label,
    ])

func _on_create_character_elemental_changed(value: float, key: String) -> void:
    if create_character_elemental_adjusting:
        return

    _apply_create_character_elemental_change(key, int(round(value)))
    _update_create_character_confirm_state()

func _create_character_attribute_slider_row(row_label: String, key: String, attribute_label: String) -> Control:
    var slider := HSlider.new()
    slider.min_value = 0.0
    slider.max_value = float(CREATE_CHARACTER_ATTRIBUTE_TOTAL)
    slider.step = 1.0
    slider.value = float(_create_character_attribute_value(key, 0))
    slider.custom_minimum_size = Vector2(CREATE_CHARACTER_ATTRIBUTE_SLIDER_WIDTH, CONTROL_HEIGHT)
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.value_changed.connect(_on_create_character_attribute_changed.bind(key))
    create_character_attribute_sliders[key] = slider

    var value_label := _fixed_label(str(_create_character_attribute_value(key, 0)), CREATE_CHARACTER_ATTRIBUTE_VALUE_WIDTH)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    create_character_attribute_value_labels[key] = value_label

    return _row([
        _fixed_label(row_label, 74.0),
        _fixed_label(attribute_label, 28.0),
        slider,
        value_label,
    ])

func _on_create_character_attribute_changed(value: float, key: String) -> void:
    if create_character_attribute_adjusting:
        return

    _apply_create_character_attribute_change(key, int(round(value)))
    _update_create_character_confirm_state()

func _on_create_character_nick_focus_entered() -> void:
    if create_character_nick_edit != null and is_instance_valid(create_character_nick_edit):
        create_character_nick_edit.caret_force_displayed = true

func _on_create_character_nick_focus_exited() -> void:
    if create_character_nick_edit != null and is_instance_valid(create_character_nick_edit):
        create_character_nick_edit.caret_force_displayed = false

func _update_create_character_confirm_state() -> void:
    if create_character_confirm_button == null:
        return

    var nick := _create_character_nick()
    var nick_valid := nick.length() > 0 and nick.length() <= CHARACTER_NICK_MAX_LENGTH
    var character_valid := _selected_create_character_id() > 0
    var elemental_error := _create_character_elemental_validation_error()
    var elemental_valid := elemental_error.is_empty()
    var attribute_error := _create_character_attribute_validation_error()
    var attribute_valid := attribute_error.is_empty()
    _update_create_character_remaining_label()
    _update_create_character_attribute_remaining_label()
    create_character_confirm_button.disabled = not (nick_valid and character_valid and elemental_valid and attribute_valid)
    if not character_valid:
        _set_create_character_status("没有可创建角色.", true)
    elif not nick_valid and create_character_nick_edit != null and not create_character_nick_edit.text.is_empty():
        _set_create_character_status("昵称需 1-12 字符.", true)
    elif not elemental_valid:
        _set_create_character_status(elemental_error, true)
    elif not attribute_valid:
        _set_create_character_status(attribute_error, true)
    else:
        _set_create_character_status("", false)

func _create_character_nick() -> String:
    if create_character_nick_edit == null:
        return ""
    return create_character_nick_edit.text.strip_edges()

func _create_character_elemental() -> Dictionary:
    return {
        "earth": _create_character_elemental_value("earth", 0),
        "water": _create_character_elemental_value("water", 0),
        "fire": _create_character_elemental_value("fire", 0),
        "wind": _create_character_elemental_value("wind", 0),
    }

func _create_character_elemental_value(key: String, default_value: int) -> int:
    if create_character_elemental_values.has(key):
        return int(create_character_elemental_values[key])

    var slider = create_character_elemental_sliders.get(key)
    if slider != null and is_instance_valid(slider):
        return int(round(float(slider.value)))

    return default_value

func _default_create_character_elemental() -> Dictionary:
    return {
        "earth": 0,
        "water": 0,
        "fire": 0,
        "wind": 0,
    }

func _apply_create_character_elemental_change(key: String, requested_value: int) -> void:
    if not Constants.ELEMENT_KEYS.has(key):
        return

    var previous_values := _create_character_elemental()
    var next_values := previous_values.duplicate(true)
    var next_value := clampi(requested_value, 0, CREATE_CHARACTER_ELEMENTAL_TOTAL)

    for other_key in Constants.ELEMENT_KEYS:
        var other := str(other_key)
        if other == key:
            continue
        if int(next_values.get(other, 0)) > 0 and not _are_create_character_elemental_keys_adjacent(key, other):
            next_values[other] = 0

    next_values[key] = next_value

    var overflow := _create_character_elemental_total(next_values) - CREATE_CHARACTER_ELEMENTAL_TOTAL
    if overflow > 0:
        for other_key in Constants.ELEMENT_KEYS:
            var other := str(other_key)
            if other == key or not _are_create_character_elemental_keys_adjacent(key, other):
                continue

            var available := int(next_values.get(other, 0))
            if available <= 0:
                continue

            var reduced := mini(available, overflow)
            next_values[other] = available - reduced
            overflow -= reduced
            if overflow <= 0:
                break

    if overflow > 0:
        next_values[key] = max(0, int(next_values.get(key, 0)) - overflow)

    create_character_elemental_values = next_values
    _sync_create_character_elemental_controls()

func _sync_create_character_elemental_controls() -> void:
    create_character_elemental_adjusting = true
    for raw_key in Constants.ELEMENT_KEYS:
        var key := str(raw_key)
        var value := _create_character_elemental_value(key, 0)

        var slider = create_character_elemental_sliders.get(key)
        if slider != null and is_instance_valid(slider):
            slider.value = float(value)

        var value_label = create_character_elemental_value_labels.get(key)
        if value_label != null and is_instance_valid(value_label):
            value_label.text = str(value)

    create_character_elemental_adjusting = false
    _update_create_character_remaining_label()

func _create_character_elemental_validation_error() -> String:
    var elemental := _create_character_elemental()
    for raw_key in Constants.ELEMENT_KEYS:
        var key := str(raw_key)
        var value := int(elemental.get(key, 0))
        if value < 0 or value > CREATE_CHARACTER_ELEMENTAL_TOTAL:
            return "属性%s必须在 0-10." % _create_character_elemental_label(key)

    var total := _create_character_elemental_total(elemental)
    if total != CREATE_CHARACTER_ELEMENTAL_TOTAL:
        var remaining := CREATE_CHARACTER_ELEMENTAL_TOTAL - total
        if remaining > 0:
            return "剩余点数需分配完: %d." % remaining
        return "地水火风总和不能超过 10."

    if not _is_create_character_elemental_adjacent(elemental):
        return "只能选择单元素或两个相邻元素."

    return ""

func _is_create_character_elemental_valid() -> bool:
    return _create_character_elemental_validation_error().is_empty()

func _create_character_elemental_total(elemental: Dictionary) -> int:
    var total := 0
    for raw_key in Constants.ELEMENT_KEYS:
        total += int(elemental.get(str(raw_key), 0))
    return total

func _is_create_character_elemental_adjacent(elemental: Dictionary) -> bool:
    var active_indexes: Array[int] = []
    for index in range(Constants.ELEMENT_KEYS.size()):
        var key := str(Constants.ELEMENT_KEYS[index])
        if int(elemental.get(key, 0)) > 0:
            active_indexes.append(index)

    if active_indexes.size() == 1:
        return true
    if active_indexes.size() != 2:
        return false

    var distance: int = absi(active_indexes[0] - active_indexes[1])
    return distance == 1 or distance == Constants.ELEMENT_KEYS.size() - 1

func _are_create_character_elemental_keys_adjacent(first_key: String, second_key: String) -> bool:
    var first_index := Constants.ELEMENT_KEYS.find(first_key)
    var second_index := Constants.ELEMENT_KEYS.find(second_key)
    if first_index < 0 or second_index < 0 or first_index == second_index:
        return false

    var distance: int = absi(first_index - second_index)
    return distance == 1 or distance == Constants.ELEMENT_KEYS.size() - 1

func _create_character_elemental_label(key: String) -> String:
    return str(Constants.ELEMENT_LABEL_BY_ENUM.get(int(Constants.ELEMENT_ENUM_BY_KEY.get(key, GPB.AssetElemental.AssetElemental_Unknow)), key))

func _update_create_character_remaining_label() -> void:
    if create_character_remaining_label == null or not is_instance_valid(create_character_remaining_label):
        return

    var remaining := CREATE_CHARACTER_ELEMENTAL_TOTAL - _create_character_elemental_total(_create_character_elemental())
    create_character_remaining_label.text = "元素剩余点数: %d" % max(0, remaining)
    create_character_remaining_label.add_theme_color_override("font_color", ERROR_TEXT_COLOR if remaining != 0 else TEXT_COLOR)

func _create_character_attribute() -> Dictionary:
    return {
        "vitality": _create_character_attribute_value("vitality", 0),
        "strength": _create_character_attribute_value("strength", 0),
        "toughness": _create_character_attribute_value("toughness", 0),
        "dexterity": _create_character_attribute_value("dexterity", 0),
    }

func _create_character_attribute_value(key: String, default_value: int) -> int:
    if create_character_attribute_values.has(key):
        return int(create_character_attribute_values[key])

    var slider = create_character_attribute_sliders.get(key)
    if slider != null and is_instance_valid(slider):
        return int(round(float(slider.value)))

    return default_value

func _default_create_character_attribute() -> Dictionary:
    return {
        "vitality": 0,
        "strength": 0,
        "toughness": 0,
        "dexterity": 0,
    }

func _apply_create_character_attribute_change(key: String, requested_value: int) -> void:
    if not Constants.CHARACTER_ATTRIBUTE_KEYS.has(key):
        return

    var next_values := _create_character_attribute()
    next_values[key] = clampi(requested_value, 0, CREATE_CHARACTER_ATTRIBUTE_TOTAL)

    var overflow := _create_character_attribute_total(next_values) - CREATE_CHARACTER_ATTRIBUTE_TOTAL
    if overflow > 0:
        next_values[key] = max(0, int(next_values.get(key, 0)) - overflow)

    create_character_attribute_values = next_values
    _sync_create_character_attribute_controls()

func _sync_create_character_attribute_controls() -> void:
    create_character_attribute_adjusting = true
    for raw_key in Constants.CHARACTER_ATTRIBUTE_KEYS:
        var key := str(raw_key)
        var value := _create_character_attribute_value(key, 0)

        var slider = create_character_attribute_sliders.get(key)
        if slider != null and is_instance_valid(slider):
            slider.value = float(value)

        var value_label = create_character_attribute_value_labels.get(key)
        if value_label != null and is_instance_valid(value_label):
            value_label.text = str(value)

    create_character_attribute_adjusting = false
    _update_create_character_attribute_remaining_label()

func _create_character_attribute_validation_error() -> String:
    var attribute := _create_character_attribute()
    for raw_key in Constants.CHARACTER_ATTRIBUTE_KEYS:
        var key := str(raw_key)
        var value := int(attribute.get(key, 0))
        if value < 0 or value > CREATE_CHARACTER_ATTRIBUTE_TOTAL:
            return "状态%s必须在 0-20." % _create_character_attribute_label(key)

    var total := _create_character_attribute_total(attribute)
    if total != CREATE_CHARACTER_ATTRIBUTE_TOTAL:
        var remaining := CREATE_CHARACTER_ATTRIBUTE_TOTAL - total
        if remaining > 0:
            return "基本状态剩余点数需分配完: %d." % remaining
        return "体力腕力耐力速度总和不能超过 20."

    return ""

func _is_create_character_attribute_valid() -> bool:
    return _create_character_attribute_validation_error().is_empty()

func _create_character_attribute_total(attribute: Dictionary) -> int:
    var total := 0
    for raw_key in Constants.CHARACTER_ATTRIBUTE_KEYS:
        total += int(attribute.get(str(raw_key), 0))
    return total

func _create_character_attribute_label(key: String) -> String:
    return str(Constants.CHARACTER_ATTRIBUTE_LABEL_BY_KEY.get(key, key))

func _update_create_character_attribute_remaining_label() -> void:
    if create_character_attribute_remaining_label == null or not is_instance_valid(create_character_attribute_remaining_label):
        return

    var remaining := CREATE_CHARACTER_ATTRIBUTE_TOTAL - _create_character_attribute_total(_create_character_attribute())
    create_character_attribute_remaining_label.text = "状态剩余点数: %d" % max(0, remaining)
    create_character_attribute_remaining_label.add_theme_color_override("font_color", ERROR_TEXT_COLOR if remaining != 0 else TEXT_COLOR)

func _selected_create_character_id() -> int:
    if create_character_option == null or create_character_option.get_item_count() <= 0:
        return 0
    var selected_index := create_character_option.selected
    if selected_index < 0 or selected_index >= create_character_option.get_item_count():
        return 0

    var character_id := int(create_character_option.get_item_metadata(selected_index))
    if not Share.is_character_id(character_id) or not GCfgMgr.character_config.get_ids().has(character_id):
        return 0
    return character_id

func _on_create_character_confirm_pressed() -> void:
    var character_id := _selected_create_character_id()
    var character_nick := _create_character_nick()
    var character_elemental := _create_character_elemental()
    var character_attribute := _create_character_attribute()
    if character_id <= 0 or character_nick.is_empty() or character_nick.length() > CHARACTER_NICK_MAX_LENGTH or not _is_create_character_elemental_valid() or not _is_create_character_attribute_valid():
        _update_create_character_confirm_state()
        return

    _set_create_character_pending(true)
    _set_create_character_status("创建中...", false)
    GTray.create_character(create_character_slot_index, character_id, character_nick, character_elemental, character_attribute)

func _on_character_create_completed(_account_record) -> void:
    _set_create_character_pending(false)
    _hide_create_character_dialog()
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()

func _on_character_create_failed(message: String) -> void:
    _set_create_character_pending(false)
    _set_create_character_status(message, true)

func _on_character_online_pressed(character_uuid: int) -> void:
    GTray.set_character_online(character_uuid)

func _on_character_offline_pressed(character_uuid: int) -> void:
    GTray.set_character_offline(character_uuid)

func _on_character_online_completed(_character_uuid: int) -> void:
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()

func _on_character_online_failed(_character_uuid: int, message: String) -> void:
    push_warning(message)
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()

func _on_character_offline_completed(_character_uuid: int) -> void:
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()

func _on_character_offline_failed(_character_uuid: int, message: String) -> void:
    push_warning(message)
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()

func _set_create_character_pending(pending: bool) -> void:
    if create_character_confirm_button != null and is_instance_valid(create_character_confirm_button):
        create_character_confirm_button.disabled = pending
    if create_character_option != null and is_instance_valid(create_character_option):
        create_character_option.disabled = pending
    if create_character_nick_edit != null and is_instance_valid(create_character_nick_edit):
        create_character_nick_edit.editable = not pending
    for slider in create_character_elemental_sliders.values():
        if slider != null and is_instance_valid(slider):
            slider.editable = not pending
            slider.mouse_filter = Control.MOUSE_FILTER_IGNORE if pending else Control.MOUSE_FILTER_STOP
    for slider in create_character_attribute_sliders.values():
        if slider != null and is_instance_valid(slider):
            slider.editable = not pending
            slider.mouse_filter = Control.MOUSE_FILTER_IGNORE if pending else Control.MOUSE_FILTER_STOP

    if not pending:
        _update_create_character_confirm_state()

func _set_create_character_status(message: String, is_error: bool) -> void:
    if create_character_status_label == null or not is_instance_valid(create_character_status_label):
        return

    create_character_status_label.text = message
    create_character_status_label.add_theme_color_override("font_color", ERROR_TEXT_COLOR if is_error else TEXT_COLOR)

func _show_battle_setting_dialog() -> void:
    if battle_setting_window == null:
        _build_battle_setting_dialog()

    state = GTrayConfig.get_setting_state()
    _clear_battle_setting_content()
    _rebuild_battle_setting_content()

    var screen := DisplayServer.window_get_current_screen()
    battle_setting_window.current_screen = screen
    battle_setting_window.position = _centered_position(BATTLE_SETTING_DIALOG_SIZE, screen)
    battle_setting_window.size = BATTLE_SETTING_DIALOG_SIZE
    battle_setting_window.min_size = BATTLE_SETTING_DIALOG_SIZE
    battle_setting_window.max_size = BATTLE_SETTING_DIALOG_SIZE
    battle_setting_window.mode = Window.MODE_WINDOWED
    battle_setting_window.show()
    battle_setting_window.grab_focus()

func _build_battle_setting_dialog() -> void:
    if battle_setting_window != null:
        return

    battle_setting_window = Window.new()
    battle_setting_window.name = "BattleSettingDialogWindow"
    battle_setting_window.title = "战斗设置"
    battle_setting_window.visible = false
    battle_setting_window.force_native = true
    battle_setting_window.transparent = false
    battle_setting_window.transparent_bg = false
    battle_setting_window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
    battle_setting_window.size = BATTLE_SETTING_DIALOG_SIZE
    battle_setting_window.min_size = BATTLE_SETTING_DIALOG_SIZE
    battle_setting_window.max_size = BATTLE_SETTING_DIALOG_SIZE
    battle_setting_window.unresizable = true
    battle_setting_window.close_requested.connect(_hide_battle_setting_dialog)
    add_child(battle_setting_window)

func _hide_battle_setting_dialog() -> void:
    if battle_setting_window != null:
        battle_setting_window.hide()

func _clear_battle_setting_content() -> void:
    if battle_setting_window == null:
        return

    for child in battle_setting_window.get_children():
        battle_setting_window.remove_child(child)
        child.free()

func _rebuild_battle_setting_content() -> void:
    var root_panel := PanelContainer.new()
    _apply_panel_style(root_panel, PANEL_COLOR)
    root_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    battle_setting_window.add_child(root_panel)

    var root_margin := MarginContainer.new()
    root_margin.add_theme_constant_override("margin_left", DIALOG_MARGIN)
    root_margin.add_theme_constant_override("margin_top", DIALOG_MARGIN)
    root_margin.add_theme_constant_override("margin_right", DIALOG_MARGIN)
    root_margin.add_theme_constant_override("margin_bottom", DIALOG_MARGIN)
    root_panel.add_child(root_margin)

    root_margin.add_child(_build_battle_setting_tabs())

func _build_battle_setting_tabs() -> TabContainer:
    var tabs := TabContainer.new()
    tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _apply_tab_theme(tabs)

    for tab_name in BATTLE_SETTING_TABS:
        var page: Control
        if tab_name == "人物设置":
            page = _build_battle_character_setting_page()
        else:
            page = Control.new()
            page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            page.size_flags_vertical = Control.SIZE_EXPAND_FILL
        page.name = tab_name
        tabs.add_child(page)

    return tabs

func _build_battle_character_setting_page() -> Control:
    var page := VBoxContainer.new()
    page.add_theme_constant_override("separation", GROUP_SPACING)
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.size_flags_vertical = Control.SIZE_EXPAND_FILL

    page.add_child(_build_character_action_group())
    page.add_child(_build_pet_action_group())

    var bottom_row := HBoxContainer.new()
    bottom_row.add_theme_constant_override("separation", GROUP_SPACING)
    bottom_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bottom_row.size_flags_vertical = Control.SIZE_EXPAND_FILL

    var hp_group := _build_character_hp_group()
    hp_group.custom_minimum_size = Vector2(508.0, 0.0)
    hp_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bottom_row.add_child(hp_group)

    var revive_group := _build_character_revive_group()
    revive_group.custom_minimum_size = Vector2(224.0, 0.0)
    revive_group.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    bottom_row.add_child(revive_group)

    page.add_child(bottom_row)
    return page

func _build_character_action_group() -> Control:
    var box := _create_group("人物动作")
    box.add_child(_character_action_row(
        true,
        "first_action_enabled",
        "first_action_type",
        "first_spirit_target",
        "first_enemy_count_limit",
        "first_enemy_level_limit"
    ))
    box.add_child(_character_action_row(
        false,
        "",
        "normal_action_type",
        "normal_spirit_target",
        "normal_enemy_count_limit",
        "normal_enemy_level_limit"
    ))
    return _group_panel(box)

func _character_action_row(
    has_check: bool,
    enabled_key: String,
    action_key: String,
    spirit_key: String,
    enemy_count_key: String,
    enemy_level_key: String
) -> Control:
    var first_control: Control
    if has_check:
        first_control = _battle_character_check("首次动作", enabled_key, 100.0)
    else:
        first_control = _fixed_label("一般动作", 100.0)

    var target_option := _battle_character_action_target_option(action_key, spirit_key, 120.0)
    var action_option := _battle_character_action_option(action_key, spirit_key, target_option, 78.0)
    return _row([
        first_control,
        action_option,
        target_option,
        _battle_text_button("对象", 48.0),
        _fixed_label("敌人数量", 68.0),
        _battle_character_option(enemy_count_key, BATTLE_LIMIT_OPTIONS, 94.0),
        _fixed_label("等级", 38.0),
        _battle_character_option(enemy_level_key, BATTLE_LIMIT_OPTIONS, 100.0),
    ])

func _build_pet_action_group() -> Control:
    var box := _create_group("宠物动作设定")
    box.add_child(_row([
        _battle_character_check("首次动作", "pet_first_action_enabled", 98.0),
        _battle_character_pet_skill_option("pet_first_skill", 168.0),
        _fixed_label("敌人数量", 68.0),
        _battle_character_option("pet_first_enemy_count_limit", BATTLE_LIMIT_OPTIONS, 112.0),
        _fixed_label("一般动作", 72.0),
        _battle_character_pet_skill_option("pet_normal_skill", 168.0),
        _fixed_label("敌人数量", 68.0),
        _battle_character_option("pet_normal_enemy_count_limit", BATTLE_LIMIT_OPTIONS, 112.0),
    ]))
    return _group_panel(box)

func _build_character_hp_group() -> Control:
    var box := _create_group("贫血设置")
    box.add_child(_row([
        _battle_character_check("贫血精灵", "low_hp_spirit_enabled", 104.0),
        _battle_character_option("low_hp_spirit_skill", BATTLE_SPIRIT_OPTIONS, 106.0),
        _battle_text_button("对象", 46.0),
        _battle_percent_control("low_hp_spirit_character_percent"),
        _fixed_label("宠物", 34.0),
        _battle_percent_control("low_hp_spirit_pet_percent"),
    ]))
    box.add_child(_row([
        _battle_character_check("使用肉和物品补血", "use_meat_item_heal_enabled", 150.0),
        _battle_text_button("对象", 46.0),
        _battle_percent_control("use_meat_item_character_percent"),
        _fixed_label("宠物", 34.0),
        _battle_percent_control("use_meat_item_pet_percent"),
    ]))
    box.add_child(_row([
        _battle_character_check("宠物技", "pet_skill_heal_enabled", 84.0),
        _battle_character_option("pet_skill_heal_skill", BATTLE_SPIRIT_OPTIONS, 126.0),
        _battle_text_button("对象", 46.0),
        _battle_percent_control("pet_skill_heal_character_percent"),
        _fixed_label("宠物", 34.0),
        _battle_percent_control("pet_skill_heal_pet_percent"),
    ]))
    box.add_child(_row([
        _battle_character_check("骑宠", "ride_pet_enabled", 62.0),
        _battle_character_check("战宠升级经验少于", "battle_pet_exp_threshold_enabled", 150.0),
        _battle_character_spin("battle_pet_exp_threshold", 0.0, 999999.0, 100.0, 84.0, true),
        _fixed_label("自动加满血", 104.0),
    ]))
    return _group_panel(box)

func _build_character_revive_group() -> Control:
    var box := _create_group("自动复活设定")
    box.add_child(_row([
        _battle_character_check("自动精灵复活", "auto_spirit_revive_enabled", 148.0),
        _battle_text_button("对象", 48.0),
    ]))
    box.add_child(_row([
        _battle_character_check("自动物品复活", "auto_item_revive_enabled", 148.0),
        _battle_text_button("对象", 48.0),
    ]))
    box.add_child(_blank_row())
    box.add_child(_row([
        _battle_character_check("智能补气", "smart_mp_heal_enabled", 96.0),
        _battle_character_spin("smart_mp_heal_amount", 0.0, 999.0, 1.0, 58.0, true),
    ]))
    box.add_child(_row([
        _battle_character_check("气低于 30 时, 使用酱血成性", "low_mp_item_enabled", 204.0),
    ]))
    return _group_panel(box)

func _battle_character_check(label_text: String, key: String, width: float) -> CheckBox:
    var check := CheckBox.new()
    check.text = label_text
    check.focus_mode = Control.FOCUS_NONE
    check.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    check.set_pressed_no_signal(_battle_character_bool(key))
    _apply_text_theme(check)
    _apply_check_box_theme(check)
    check.toggled.connect(_on_battle_character_bool_toggled.bind(key))
    return check

func _battle_character_option(key: String, options: Array, width: float) -> OptionButton:
    var option := OptionButton.new()
    option.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_text_theme(option)
    _apply_button_box_theme(option)
    for item_text in options:
        option.add_item(item_text)
    _select_option(option, _normalized_battle_character_option_value(key, options))
    option.item_selected.connect(_on_battle_character_option_selected.bind(option, key))
    return option

func _battle_character_action_option(
    action_key: String,
    target_key: String,
    target_option: OptionButton,
    width: float
) -> OptionButton:
    var option := OptionButton.new()
    option.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_text_theme(option)
    _apply_button_box_theme(option)
    for item_text in BATTLE_ACTION_OPTIONS:
        option.add_item(item_text)
    _select_option(option, _normalized_battle_character_option_value(action_key, BATTLE_ACTION_OPTIONS))
    option.item_selected.connect(_on_battle_character_action_selected.bind(option, action_key, target_key, target_option))
    return option

func _battle_character_action_target_option(action_key: String, target_key: String, width: float) -> OptionButton:
    return _battle_character_option(target_key, _character_action_target_options(_battle_character_string(action_key)), width)

func _character_action_target_options(action_text: String) -> Array:
    if action_text == "使用魔法":
        return BATTLE_MAGIC_SPIRIT_OPTIONS.duplicate()
    return BATTLE_SPIRIT_OPTIONS.duplicate()

func _refresh_character_action_target_option(option: OptionButton, target_key: String, action_text: String) -> void:
    var options := _character_action_target_options(action_text)
    var selected_text := _normalized_battle_character_option_value(target_key, options)

    option.clear()
    for item_text in options:
        option.add_item(item_text)
    _select_option(option, selected_text)

func _normalized_battle_character_option_value(key: String, options: Array) -> String:
    assert(not options.is_empty(), "设置窗口下拉框选项不能为空: %s" % key)
    var selected_text := _battle_character_string(key)
    if options.has(selected_text):
        return selected_text

    selected_text = str(options[0])
    _set_battle_character_value(key, selected_text)
    return selected_text

func _battle_character_pet_skill_option(key: String, width: float) -> OptionButton:
    var options := _current_battle_pet_skill_options()
    var selected_text := _battle_character_string(key)
    if not options.has(selected_text):
        selected_text = str(options[0])
        _set_battle_character_value(key, selected_text)

    return _battle_character_option(key, options, width)

func _current_battle_pet_skill_options() -> Array:
    var pet_entry := _current_battle_pet_entry()
    if pet_entry == null:
        return BATTLE_PET_SKILL_EMPTY_OPTIONS.duplicate()

    var options: Array = []
    for skill_id in pet_entry.skill_slots:
        var parsed_skill_id := int(skill_id)
        if parsed_skill_id == 0:
            continue

        var skill_entry: ConfigPetSkill.Entry = GCfgMgr.petskill.get_by_id(parsed_skill_id)
        var skill_name := skill_entry.show() if skill_entry != null else str(parsed_skill_id)
        options.append("%d. %s" % [parsed_skill_id, skill_name])

    if options.is_empty():
        return BATTLE_PET_SKILL_EMPTY_OPTIONS.duplicate()
    return options

func _current_battle_pet_entry() -> ConfigPet.Entry:
    var pet_record = _current_battle_pet_record()
    if pet_record == null:
        return null

    var asset_records: Dictionary = pet_record.get_asset_record_base_map()
    var pet_id := int(asset_records.get(GPB.AssetIDRecord.AssetIDRecord_AssetID, 0))
    if not Share.is_pet_id(pet_id):
        return null

    return GCfgMgr.pet_config.get_by_id(pet_id)

func _current_battle_pet_record():
    if GRecord.account_record == null:
        return null

    var character_list: Array = GRecord.account_record.get_character_record_list()
    for character_record in character_list:
        if character_record == null or int(character_record.get_uuid()) == 0:
            continue

        var pet_list: Array = character_record.get_pet_record_list()
        for pet_record in pet_list:
            if pet_record != null and int(pet_record.get_carry_status()) == GPB.PetCarryStatus.PetCarryStatus_Battle:
                return pet_record

    return null

func _battle_text_button(label_text: String, width: float) -> Button:
    var button := Button.new()
    button.text = label_text
    button.focus_mode = Control.FOCUS_NONE
    button.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_text_theme(button)
    _apply_button_box_theme(button)
    return button

func _battle_percent_control(key: String) -> Control:
    var value := clampf(_battle_character_number(key), 0.0, 100.0)
    var value_label := _fixed_label("%d%%" % int(round(value)), BATTLE_PERCENT_VALUE_WIDTH)

    var slider := HSlider.new()
    slider.min_value = 0.0
    slider.max_value = 100.0
    slider.step = 1.0
    slider.value = value
    slider.custom_minimum_size = Vector2(BATTLE_PERCENT_SLIDER_WIDTH, CONTROL_HEIGHT)
    slider.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    slider.value_changed.connect(_on_battle_character_percent_changed.bind(key, value_label))

    return _row([
        slider,
        value_label,
    ])

func _battle_character_spin(
    key: String,
    min_value: float,
    max_value: float,
    step: float,
    width: float,
    store_as_int: bool
) -> SpinBox:
    var spin := SpinBox.new()
    spin.min_value = min_value
    spin.max_value = max_value
    spin.step = step
    spin.value = _battle_character_number(key)
    spin.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    spin.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    spin.allow_greater = false
    spin.allow_lesser = false
    spin.update_on_text_changed = true
    spin.add_theme_font_size_override("font_size", UI_FONT_SIZE)
    _apply_line_edit_theme(spin.get_line_edit())
    spin.value_changed.connect(_on_battle_character_number_changed.bind(key, store_as_int))
    return spin

func _fixed_label(label_text: String, width: float, font_size: int = UI_FONT_SIZE) -> Label:
    var label := _label(label_text, font_size)
    label.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    return label

func _account_id_header_label() -> Label:
    var id_text := _account_id_header_text()
    var label := _label(id_text, COMPACT_FONT_SIZE)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    label.clip_text = true
    label.tooltip_text = id_text
    label.custom_minimum_size = Vector2(144.0, CONTROL_HEIGHT - 4.0)
    label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    return label

func _account_id_header_text() -> String:
    if GRecord.account_record == null:
        return "aid:-"
    return "aid:%d" % int(GRecord.account_record.get_aid())

# 创建复古分组面板.
# 标题放在面板内部的紧凑 header 行, 让分组仍由 Godot Container 正常计算尺寸, 避免手工覆盖标题导致控件重叠.
func _create_group(title: String, header_controls: Array = []) -> VBoxContainer:
    var panel := PanelContainer.new()
    _apply_panel_style(panel, GROUP_COLOR)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 4)
    margin.add_theme_constant_override("margin_top", 1)
    margin.add_theme_constant_override("margin_right", 4)
    margin.add_theme_constant_override("margin_bottom", 2)
    panel.add_child(margin)

    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 0)
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    margin.add_child(box)

    if not title.is_empty() or not header_controls.is_empty():
        var header := HBoxContainer.new()
        header.add_theme_constant_override("separation", ROW_SPACING)
        header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        if not title.is_empty():
            var title_label := _label(title)
            title_label.custom_minimum_size = Vector2(0.0, CONTROL_HEIGHT - 4.0)
            header.add_child(title_label)
        for control in header_controls:
            header.add_child(control)
        var title_line := HSeparator.new()
        title_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        header.add_child(title_line)
        box.add_child(header)

    return box

# _create_group() 返回内部 VBoxContainer 供调用方继续添加控件.
# 真正应该加入列布局的是最外层 PanelContainer, 否则面板背景和边框会留在原父节点上, 内容会显示为空.
func _group_panel(box: VBoxContainer) -> Control:
    var margin := box.get_parent()
    assert(margin != null, "设置窗口分组缺少 MarginContainer.")
    var panel := margin.get_parent()
    assert(panel is Control, "设置窗口分组缺少外层面板.")
    return panel as Control

func _row(children: Array) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", ROW_SPACING)
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for child in children:
        row.add_child(child)
    return row

func _labeled_option_row(label_text: String, options: Array, section: String, key: String, width: float) -> Control:
    var label := _label(label_text)
    label.custom_minimum_size = Vector2(48.0, CONTROL_HEIGHT)

    var option := OptionButton.new()
    option.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _apply_text_theme(option)
    _apply_button_box_theme(option)
    for item_text in options:
        option.add_item(item_text)
    _select_option(option, _section_string(section, key))
    option.item_selected.connect(_on_option_selected.bind(option, section, key))
    return _row([label, option])

func _labeled_line_edit_row(label_text: String, section: String, key: String, width: float, secret: bool = false) -> Control:
    var label := _label(label_text)
    label.custom_minimum_size = Vector2(72.0, CONTROL_HEIGHT)

    var edit := LineEdit.new()
    edit.text = _section_string(section, key)
    edit.secret = secret
    edit.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    edit.add_theme_font_size_override("font_size", UI_FONT_SIZE)
    edit.add_theme_color_override("font_color", TEXT_COLOR)
    edit.add_theme_color_override("font_uneditable_color", TEXT_COLOR)
    edit.add_theme_color_override("font_placeholder_color", TEXT_COLOR)
    edit.add_theme_color_override("font_outline_color", TEXT_COLOR)
    _apply_line_edit_theme(edit)
    edit.text_changed.connect(_on_line_text_changed.bind(section, key))
    return _row([label, edit])

func _scale_slider_row() -> Control:
    var current_scale := _section_float("window", "scale")

    var title := _label("缩放")
    title.custom_minimum_size = Vector2(WINDOW_SLIDER_LABEL_WIDTH, CONTROL_HEIGHT)

    var value_label := _label(_label_for_percent(current_scale))
    value_label.custom_minimum_size = Vector2(WINDOW_SLIDER_VALUE_WIDTH, CONTROL_HEIGHT)

    var slider := HSlider.new()
    slider.min_value = Constants.WINDOW_MIN_SCALE * 100.0
    slider.max_value = Constants.WINDOW_MAX_SCALE * 100.0
    slider.step = 1.0
    slider.value = round(current_scale * 100.0)
    slider.custom_minimum_size = Vector2(WINDOW_SLIDER_WIDTH, CONTROL_HEIGHT)
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.value_changed.connect(_on_scale_slider_value_changed.bind(value_label))
    return _row([title, value_label, slider])

func _opacity_slider_row() -> Control:
    var current_opacity := _section_float("window", "opacity")

    var title := _label("透明")
    title.custom_minimum_size = Vector2(WINDOW_SLIDER_LABEL_WIDTH, CONTROL_HEIGHT)

    var value_label := _label(_label_for_percent(current_opacity))
    value_label.custom_minimum_size = Vector2(WINDOW_SLIDER_VALUE_WIDTH, CONTROL_HEIGHT)

    var slider := HSlider.new()
    slider.min_value = Constants.WINDOW_MIN_OPACITY * 100.0
    slider.max_value = Constants.WINDOW_MAX_OPACITY * 100.0
    slider.step = 1.0
    slider.value = round(current_opacity * 100.0)
    slider.custom_minimum_size = Vector2(WINDOW_SLIDER_WIDTH, CONTROL_HEIGHT)
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.value_changed.connect(_on_opacity_slider_value_changed.bind(value_label))
    return _row([title, value_label, slider])

# 设置窗口中的 `调试` 复选框仍然读写 window.debug_border.
# 这样 UI 入口迁移到设置页, 但持久化字段不拆成两份, 避免启动恢复和主窗口绘制读取不同状态.
func _debug_border_check() -> CheckBox:
    var check := CheckBox.new()
    check.text = "调试"
    check.focus_mode = Control.FOCUS_NONE
    check.custom_minimum_size = Vector2(100.0, CONTROL_HEIGHT)
    check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    check.set_pressed_no_signal(GTrayConfig.get_window_debug_border_enabled())
    _apply_text_theme(check)
    _apply_check_box_theme(check)
    check.toggled.connect(_on_debug_border_toggled.bind(check))
    return check

func _check(label_text: String, section: String, key: String, width: float = 100.0) -> CheckBox:
    var check := CheckBox.new()
    check.text = label_text
    check.focus_mode = Control.FOCUS_NONE
    check.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    check.set_pressed_no_signal(_section_bool(section, key))
    _apply_text_theme(check)
    _apply_check_box_theme(check)
    check.toggled.connect(_on_check_toggled.bind(section, key))
    return check

func _blank_control(width: float) -> Control:
    var blank := Control.new()
    blank.custom_minimum_size = Vector2(width, CONTROL_HEIGHT)
    blank.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    return blank

func _blank_row() -> Control:
    var blank := Control.new()
    blank.custom_minimum_size = Vector2(0.0, BLANK_ROW_HEIGHT)
    blank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return blank

func _blank_area(height: float) -> Control:
    var blank := Control.new()
    blank.custom_minimum_size = Vector2(0.0, height)
    blank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return blank

func _label(label_text: String, font_size: int = UI_FONT_SIZE) -> Label:
    var label := Label.new()
    label.text = label_text
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", TEXT_COLOR)
    label.add_theme_color_override("font_outline_color", TEXT_COLOR)
    return label

func _apply_panel_style(panel: PanelContainer, color: Color) -> void:
    panel.add_theme_stylebox_override("panel", _flat_box(color, BORDER_COLOR))

func _apply_line_edit_theme(edit: LineEdit) -> void:
    edit.add_theme_stylebox_override("normal", _flat_box(INPUT_COLOR, BORDER_COLOR, 2.0, 1.0))
    edit.add_theme_stylebox_override("focus", _flat_box(INPUT_COLOR, BORDER_COLOR, 2.0, 1.0))
    edit.add_theme_stylebox_override("read_only", _flat_box(INPUT_COLOR, BORDER_COLOR, 2.0, 1.0))

func _apply_button_box_theme(button: BaseButton) -> void:
    button.add_theme_stylebox_override("normal", _flat_box(INPUT_COLOR, BORDER_COLOR, 2.0, 1.0))
    button.add_theme_stylebox_override("hover", _flat_box(INPUT_COLOR, BORDER_COLOR, 2.0, 1.0))
    button.add_theme_stylebox_override("pressed", _flat_box(INPUT_PRESSED_COLOR, BORDER_COLOR, 2.0, 1.0))
    button.add_theme_stylebox_override("focus", _flat_box(INPUT_COLOR, BORDER_COLOR, 2.0, 1.0))
    button.add_theme_stylebox_override("disabled", _flat_box(INPUT_COLOR, BORDER_COLOR, 2.0, 1.0))

func _apply_check_box_theme(button: BaseButton) -> void:
    var transparent_style := _transparent_box()
    button.add_theme_stylebox_override("normal", transparent_style)
    button.add_theme_stylebox_override("hover", transparent_style)
    button.add_theme_stylebox_override("pressed", transparent_style)
    button.add_theme_stylebox_override("focus", transparent_style)
    button.add_theme_stylebox_override("disabled", transparent_style)

func _apply_tab_theme(tabs: TabContainer) -> void:
    # TabContainer 默认主题会带 Godot 灰色标签底; 这里保留选中蓝底白字, 其余标签状态透明.
    _apply_text_theme(tabs)
    tabs.tab_alignment = TabBar.ALIGNMENT_LEFT
    tabs.add_theme_constant_override("side_margin", 0)
    tabs.add_theme_color_override("font_selected_color", TAB_SELECTED_TEXT_COLOR)
    tabs.add_theme_color_override("font_unselected_color", TEXT_COLOR)
    tabs.add_theme_color_override("font_hovered_color", TEXT_COLOR)
    tabs.add_theme_color_override("font_disabled_color", TEXT_COLOR)
    tabs.add_theme_color_override("font_outline_color", TEXT_COLOR)
    tabs.add_theme_stylebox_override("tab_selected", _flat_box(TAB_SELECTED_COLOR, BORDER_COLOR, 6.0, 2.0))
    tabs.add_theme_stylebox_override("tab_unselected", _transparent_box(6.0, 2.0))
    tabs.add_theme_stylebox_override("tab_hovered", _transparent_box(6.0, 2.0))
    tabs.add_theme_stylebox_override("tab_disabled", _transparent_box(6.0, 2.0))
    tabs.add_theme_stylebox_override("tab_focus", _transparent_box())
    tabs.add_theme_stylebox_override("panel", _transparent_box())

func _flat_box(color: Color, border_color: Color, horizontal_margin: float = 0.0, vertical_margin: float = 0.0) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = border_color
    style.set_border_width_all(1)
    style.content_margin_left = horizontal_margin
    style.content_margin_top = vertical_margin
    style.content_margin_right = horizontal_margin
    style.content_margin_bottom = vertical_margin
    return style

func _transparent_box(horizontal_margin: float = 0.0, vertical_margin: float = 0.0) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
    style.border_color = Color(0.0, 0.0, 0.0, 0.0)
    style.set_border_width_all(0)
    style.content_margin_left = horizontal_margin
    style.content_margin_top = vertical_margin
    style.content_margin_right = horizontal_margin
    style.content_margin_bottom = vertical_margin
    return style

func _apply_text_theme(control: Control) -> void:
    control.add_theme_font_size_override("font_size", UI_FONT_SIZE)
    control.add_theme_color_override("font_color", TEXT_COLOR)
    control.add_theme_color_override("font_hover_color", TEXT_COLOR)
    control.add_theme_color_override("font_pressed_color", TEXT_COLOR)
    control.add_theme_color_override("font_focus_color", TEXT_COLOR)
    control.add_theme_color_override("font_hover_pressed_color", TEXT_COLOR)
    control.add_theme_color_override("font_disabled_color", TEXT_COLOR)
    control.add_theme_color_override("font_selected_color", TEXT_COLOR)
    control.add_theme_color_override("font_outline_color", TEXT_COLOR)
    control.add_theme_color_override("font_uneditable_color", TEXT_COLOR)
    control.add_theme_color_override("font_placeholder_color", TEXT_COLOR)

func _select_option(option: OptionButton, selected_text: String) -> void:
    for index in range(option.get_item_count()):
        if option.get_item_text(index) == selected_text:
            option.select(index)
            return

    if option.get_item_count() > 0:
        option.select(0)

func _on_tab_changed(tab_index: int) -> void:
    if tab_index < 0 or tab_index >= MODE_TABS.size():
        return

    state["mode"] = MODE_TABS[tab_index]
    _save_state()
    _update_setting_window_title_for_mode(tab_index)

func _on_character_slot_tab_changed(tab_index: int) -> void:
    if tab_index < 0 or tab_index >= CHARACTER_SLOT_COUNT:
        return

    selected_character_slot_index = tab_index
    GTray.activate_character_slot(tab_index)
    if str(state.get("mode", "主控")) == "主控":
        _update_setting_window_title_for_character_slot(tab_index)

func _on_check_toggled(pressed: bool, section: String, key: String) -> void:
    var section_data := _section(section)
    section_data[key] = pressed
    state[section] = section_data
    if not _save_state():
        return

    if section == "login" and key == "hide_stoneage":
        _apply_hide_stoneage(pressed)
    elif section == "login" and key == "click_through":
        _apply_click_through(pressed)
    elif section == "combat" and key == "auto_encounter":
        auto_encounter_changed.emit(pressed)
    elif section == "combat" and key == "auto_combat":
        auto_combat_changed.emit(pressed)

func _on_debug_border_toggled(pressed: bool, check: CheckBox) -> void:
    if GTrayConfig.set_window_debug_border_enabled(pressed):
        debug_border_changed.emit(pressed)
        return

    if check != null:
        check.set_pressed_no_signal(GTrayConfig.get_window_debug_border_enabled())

func _on_option_selected(index: int, option: OptionButton, section: String, key: String) -> void:
    var section_data := _section(section)
    section_data[key] = option.get_item_text(index)
    state[section] = section_data
    _save_state()

func _on_battle_character_bool_toggled(pressed: bool, key: String) -> void:
    _set_battle_character_value(key, pressed)

func _on_battle_character_option_selected(_index: int, option: OptionButton, key: String) -> void:
    _set_battle_character_value(key, option.get_item_text(_index))

func _on_battle_character_action_selected(
    _index: int,
    option: OptionButton,
    action_key: String,
    target_key: String,
    target_option: OptionButton
) -> void:
    var action_text := option.get_item_text(_index)
    _set_battle_character_value(action_key, action_text)
    _refresh_character_action_target_option(target_option, target_key, action_text)

func _on_battle_character_number_changed(value: float, key: String, store_as_int: bool) -> void:
    if store_as_int:
        _set_battle_character_value(key, int(round(value)))
    else:
        _set_battle_character_value(key, value)

func _on_battle_character_percent_changed(value: float, key: String, value_label: Label) -> void:
    var percent := int(round(clampf(value, 0.0, 100.0)))
    if value_label != null:
        value_label.text = "%d%%" % percent
    _set_battle_character_value(key, percent)

func _on_line_text_changed(text: String, section: String, key: String) -> void:
    var section_data := _section(section)
    section_data[key] = text
    state[section] = section_data
    _save_state()

func _on_scale_slider_value_changed(percent: float, label: Label) -> void:
    var value := clampf(percent / 100.0, Constants.WINDOW_MIN_SCALE, Constants.WINDOW_MAX_SCALE)
    if label != null:
        label.text = _label_for_percent(value)

    var window_state := _section("window")
    window_state["scale"] = value
    state["window"] = window_state
    if not _save_state():
        return

    _apply_scale(value)

func _on_opacity_slider_value_changed(percent: float, label: Label) -> void:
    var value := clampf(percent / 100.0, Constants.WINDOW_MIN_OPACITY, Constants.WINDOW_MAX_OPACITY)
    if label != null:
        label.text = _label_for_percent(value)

    var window_state := _section("window")
    window_state["opacity"] = value
    state["window"] = window_state
    if not _save_state():
        return

    _apply_opacity(value)

func _save_state() -> bool:
    assert(GTrayConfig.set_setting_state(state), "保存设置窗口配置失败, 请检查 tray.yaml.")
    return true

# 缩放会改变真实 OS 窗口尺寸.
# 配置写回成功后再操作真实窗口, 避免窗口已经缩放但 tray.yaml 没有记录成功.
func _apply_scale(value: float) -> void:
    assert(window_controller != null and is_instance_valid(window_controller), "设置窗口缺少有效 WindowController, 无法控制主窗口缩放.")

    if _section_bool("login", "hide_stoneage"):
        return

    window_controller.set_scale(value)
    assert(GTrayConfig.set_window_position(DisplayServer.window_get_position()), "保存窗口缩放后位置失败, 请检查 tray.yaml.")

# 透明度只影响 ContentRoot 内容, 不改变主窗口透明外壳和调试红边.
# 配置写回成功后再操作真实窗口内容, 避免界面已变化但 tray.yaml 没有记录成功.
func _apply_opacity(value: float) -> void:
    assert(window_controller != null and is_instance_valid(window_controller), "设置窗口缺少有效 WindowController, 无法控制主窗口透明度.")

    if _section_bool("login", "hide_stoneage"):
        return

    window_controller.set_opacity(value)

# `隐藏石器` 会产生主窗口显隐副作用.
# 配置写回成功后再操作真实窗口, 避免窗口状态已经变化但 tray.yaml 没有记录成功.
# 未登录时主透明业务窗口必须继续隐藏, 取消勾选只保存用户期望, 不提前显示空窗口.
func _apply_hide_stoneage(should_hide: bool) -> void:
    assert(window_controller != null and is_instance_valid(window_controller), "设置窗口缺少有效 WindowController, 无法控制主窗口显隐.")

    if should_hide:
        window_controller.hide_window()
        return

    if GRecord.account_record == null:
        window_controller.hide_window()
        return

    window_controller.show_window()
    window_controller.set_scale(GTrayConfig.get_window_scale())
    window_controller.set_opacity(GTrayConfig.get_window_opacity())
    window_controller.set_click_through(GTrayConfig.get_window_click_through())

# `鼠标穿透` 写入 setting.login.click_through 后直接应用到真实窗口.
# 即使主窗口已经隐藏, 也按用户配置更新原生穿透状态, 不再保留运行时覆盖状态.
func _apply_click_through(enabled: bool) -> void:
    assert(window_controller != null and is_instance_valid(window_controller), "设置窗口缺少有效 WindowController, 无法控制鼠标穿透.")

    window_controller.set_click_through(enabled)

# 从 setting.login 读取当前登录配置并发起完整联网登录.
# 登录凭据由选项窗口即时写回 tray.yaml, 这里重新取 state 是为了让设置窗口打开期间的凭据修改立即生效.
func _start_configured_login() -> void:
    state = GTrayConfig.get_setting_state()
    var login := _section("login")
    var server_url := str(login["server_url"])
    var email := str(login["email"])
    var password := str(login["password"])

    _ensure_auth_client()
    auth_client.login_with_email(server_url, email, password)

func _on_auth_succeeded(session: Dictionary) -> void:
    GRecord.create_record_with_login_session(session)
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()
    account_login_completed.emit(session)

func _on_auth_failed(message: String) -> void:
    push_warning(message)

func _section(section: String) -> Dictionary:
    assert(state.get(section) is Dictionary, "设置窗口状态缺少分组: %s" % section)
    return state[section] as Dictionary

func _section_string(section: String, key: String) -> String:
    var section_data := _section(section)
    return str(section_data[key])

func _section_bool(section: String, key: String) -> bool:
    var section_data := _section(section)
    return bool(section_data[key])

func _section_float(section: String, key: String) -> float:
    var section_data := _section(section)
    return float(section_data[key])

func _battle_character_state() -> Dictionary:
    var combat := _section("combat")
    assert(combat.get("character") is Dictionary, "设置窗口状态缺少战斗人物设置.")
    return combat["character"] as Dictionary

func _battle_character_bool(key: String) -> bool:
    var character := _battle_character_state()
    return bool(character[key])

func _battle_character_string(key: String) -> String:
    var character := _battle_character_state()
    return str(character[key])

func _battle_character_number(key: String) -> float:
    var character := _battle_character_state()
    return float(character[key])

func _set_battle_character_value(key: String, value) -> void:
    var combat := _section("combat")
    var character := _battle_character_state()
    character[key] = value
    combat["character"] = character
    state["combat"] = combat
    _save_state()

# 把 0.1-1.0 的数值转成百分比文案, 设置窗口的缩放和透明滑条保持同一显示方式.
func _label_for_percent(value: float) -> String:
    return "%d%%" % int(round(value * 100.0))

# close_requested 信号会调用这里, 只隐藏窗口, 不销毁节点.
func _hide_dialog() -> void:
    if dialog_window != null:
        dialog_window.hide()
    set_process(false)

# 根据屏幕可用区域计算设置窗口居中位置.
func _centered_position(size: Vector2i, screen: int) -> Vector2i:
    var screen_position := DisplayServer.screen_get_position(screen)
    var screen_size := DisplayServer.screen_get_size(screen)
    return screen_position + Vector2i(
        int((screen_size.x - size.x) * 0.5),
        int((screen_size.y - size.y) * 0.5)
    )

# 创建角色弹窗由鼠标点击触发, 优先贴近当前鼠标位置, 再限制到屏幕可用区域内.
func _mouse_positioned_position(size: Vector2i, screen: int) -> Vector2i:
    var mouse_position := DisplayServer.mouse_get_position()
    var usable_rect := DisplayServer.screen_get_usable_rect(screen)
    var max_x := maxi(usable_rect.position.x, usable_rect.position.x + usable_rect.size.x - size.x)
    var max_y := maxi(usable_rect.position.y, usable_rect.position.y + usable_rect.size.y - size.y)
    return Vector2i(
        clampi(mouse_position.x, usable_rect.position.x, max_x),
        clampi(mouse_position.y, usable_rect.position.y, max_y)
    )
