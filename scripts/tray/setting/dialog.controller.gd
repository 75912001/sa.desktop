class_name SettingDialogController
extends Node

# 设置窗口是托盘 `设置...` 打开的独立 native Window.
# 全局页管理全局设置, 角色页按角色槽位管理操作、战斗策略和资产, 情报页只读浏览共享配置.
# 登录凭据和手动登入按钮位于全局页的登入分组, 启动自动登入读取同一份 setting.login 状态.
# 会控制主窗口或完整联网登录流程; 资产页的角色、宠物、道具、任务和邮箱请求统一交给 GTray, 其他控件只保存本地 UI 状态到 tray.yaml, 不启动本地业务模拟或外部自动化.
# 继续使用独立 Window, 是为了让该普通不透明工具面板不受桌宠主窗口透明度, 缩放和鼠标穿透影响.
const DIALOG_SIZE := Vector2i(760, 720)
const BATTLE_SETTING_DIALOG_SIZE := Vector2i(960, 360)
const CREATE_CHARACTER_DIALOG_SIZE := Vector2i(400, 330)
const ASSET_PANEL_SIZE := Vector2(720.0, 440.0)
const ASSET_PET_TAB_INDEX := 0
const ASSET_PET_WAREHOUSE_TAB_INDEX := 1
const ASSET_ITEM_TAB_INDEX := 2
const ASSET_TASK_TAB_INDEX := 3
const ASSET_MAP_TAB_INDEX := 4
const ASSET_TEAM_TAB_INDEX := 5
const ASSET_COMBAT_LOG_TAB_INDEX := 6
const ASSET_CHAT_TAB_INDEX := 7
const ASSET_CATALOG_TAB_INDEX := 8
const ASSET_MAIL_TAB_INDEX := 9
const MAX_ASSET_CHAT_MESSAGE_COUNT := 200
const DIALOG_MARGIN := 2
const COLUMN_SPACING := 4
const GROUP_SPACING := 2
const ROW_SPACING := 2
const UI_FONT_SIZE := 14
const COMPACT_FONT_SIZE := 12
const MODE_HEADER_FONT_SIZE := 16
const CONTROL_HEIGHT := 18
const BLANK_ROW_HEIGHT := 12
const INFORMATION_TREE_WIDTH := 238.0
const SETTING_SLIDER_WIDTH := 118.0
const WINDOW_SLIDER_LABEL_WIDTH := 34.0
const WINDOW_SLIDER_VALUE_WIDTH := 42.0
const GLOBAL_CONTROL_WIDTH := 300.0
const WINDOW_SLIDER_WIDTH := GLOBAL_CONTROL_WIDTH
const LOGIN_LABEL_WIDTH := 48.0
const LOGIN_INPUT_WIDTH := GLOBAL_CONTROL_WIDTH
const LOGIN_BUTTON_WIDTH := 58.0
const LOGIN_STATUS_WIDTH := 180.0
const PASSWORD_VISIBILITY_BUTTON_WIDTH := 28.0
const SETTING_WINDOW_BASE_TITLE := "设置"
const CHARACTER_SLOT_TAB_HEIGHT := 526.0
const CHARACTER_SLOT_COUNT := 5
const CHARACTER_ONLINE_SPRITE_ID := 9203
const CHARACTER_OFFLINE_SPRITE_ID := 9204
const CHARACTER_ASSET_ICON_SIZE := Vector2(20.0, 20.0)
const CHARACTER_ASSET_VALUE_WIDTH := 80.0
const CHARACTER_NICK_MAX_LENGTH := 12
const CREATE_CHARACTER_OPTION_WIDTH := 268.0
const CREATE_CHARACTER_NICK_WIDTH := 268.0
const CREATE_CHARACTER_ELEMENTAL_TOTAL := 100
const CREATE_CHARACTER_ELEMENTAL_SLIDER_WIDTH := SETTING_SLIDER_WIDTH
const CREATE_CHARACTER_ELEMENTAL_VALUE_WIDTH := 32.0
const CREATE_CHARACTER_ATTRIBUTE_TOTAL := 20
const CREATE_CHARACTER_ATTRIBUTE_SLIDER_WIDTH := SETTING_SLIDER_WIDTH
const CREATE_CHARACTER_ATTRIBUTE_VALUE_WIDTH := 24.0
const BATTLE_PERCENT_SLIDER_WIDTH := 62.0
const BATTLE_PERCENT_VALUE_WIDTH := 34.0
const PANEL_COLOR := Color("#282D32")
const GROUP_COLOR := Color("#343A40")
const INPUT_COLOR := Color("#3D444B")
const INPUT_HOVER_COLOR := Color("#4A535C")
const INPUT_PRESSED_COLOR := Color("#614424")
const DISABLED_COLOR := Color("#30353A")
const TAB_SELECTED_COLOR := Color("#614424")
const TAB_SELECTED_TEXT_COLOR := Color("#F4F1EA")
const BORDER_COLOR := Color("#666F78")
const ACCENT_COLOR := Color("#E4A23A")
const TEXT_COLOR := Color("#F4F1EA")
const DISABLED_TEXT_COLOR := Color("#737B83")
const LINE_EDIT_SELECTION_COLOR := Color(0.89, 0.64, 0.23, 0.35)
const ERROR_TEXT_COLOR := Color("#EF5A5A")
const RARITY_COMMON_COLOR := Color("#F2F2F2")
const RARITY_RARE_COLOR := Color("#45A7FF")
const RARITY_EPIC_COLOR := Color("#B56CFF")
const RARITY_LEGENDARY_COLOR := Color("#FF9F43")
const RARITY_MYTHIC_COLOR := Color("#FF4A6E")
const RARITY_LEGEND_WIDTH := 308.0
const RARITY_LEGEND_RIGHT_MARGIN := 8.0
const RARITY_SWATCH_SIZE := Vector2(14.0, 14.0)

const MODE_TABS := ["全局", "角色", "情报", "脚本"]
const BATTLE_SETTING_TABS := ["人物设置", "其他设置", "捕捉宠物设置", "一般设置", "说话设置"]
const BATTLE_ACTION_OPTIONS := ["攻击", "防御", "使用精灵", "使用魔法", "逃跑", "捕获"]
const BATTLE_SPIRIT_OPTIONS := ["帽子精灵", "衣服精灵", "水之滋润"]
const BATTLE_MAGIC_SPIRIT_OPTIONS := ["帽子精灵", "衣服精灵", "武器精灵", "左饰精灵", "右饰精灵"]
const BATTLE_LIMIT_OPTIONS := ["不限制"]
const BATTLE_PET_SKILL_EMPTY_OPTIONS := ["1. 无"]
const AuthClientScript := preload("res://scripts/net/auth.client.gd")
const AssetPanelScene := preload("res://scenes/asset.panel.tscn")
const ShopWindowScript := preload("res://scripts/tray/setting/shop.window.gd")
const InformationTreeCollapsedIcon := preload("res://assets/ui/information.tree.collapsed.svg")
const InformationTreeExpandedIcon := preload("res://assets/ui/information.tree.expanded.svg")

# 手动或自动登入完成 HTTP login、gateway verify 和 AccountRecord 流程后, 通知上层接管 gateway 并等待角色上线创建场景.
signal account_login_completed(session: Dictionary)
# `调试` 勾选状态直接写入 window.debug_border, 上层只负责让主窗口重绘.
signal debug_border_changed(enabled: bool)
signal auto_encounter_changed(character_uuid: int, enabled: bool)
signal auto_combat_changed(character_uuid: int, enabled: bool)

var dialog_window: Window
var battle_setting_window: Window
var shop_window: ShopWindowScript
var create_character_window: Window
var state: Dictionary = {}
var window_controller: WindowController
var native_window_helper := WindowsClickThroughHelper.new()
var auth_client
var login_server_url_edit: LineEdit
var login_email_edit: LineEdit
var login_password_edit: LineEdit
var login_password_visibility_button: Button
var login_button: Button
var login_status_label: Label
var create_character_slot_index := -1
var selected_mode_tab_index := 0
var selected_character_slot_index := 0
var battle_setting_character_uuid := 0
var pending_character_setting_by_uuid: Dictionary = {}
var selected_carried_asset_key_by_character: Dictionary = {}
var selected_warehouse_pet_uuid_by_character: Dictionary = {}
var selected_asset_tab_index_by_character: Dictionary = {}
var asset_chat_message_list_by_character: Dictionary = {}
var character_slot_body_by_index: Dictionary = {}
var asset_panel_by_character_uuid: Dictionary = {}
var character_asset_balance_by_uuid: Dictionary = {}
var task_error_message_by_character_uuid: Dictionary = {}
var asset_record_refresh_scheduled := false
var asset_record_refresh_character_uuid_set: Dictionary = {}
var information_tree: Tree
var information_content_text: TextEdit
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
    if not GTray.character_runtime_changed.is_connected(_on_character_runtime_changed):
        GTray.character_runtime_changed.connect(_on_character_runtime_changed)
    if not GTray.character_map_changed.is_connected(_on_character_map_changed):
        GTray.character_map_changed.connect(_on_character_map_changed)
    if not GTray.character_setting_set_completed.is_connected(_on_character_setting_set_completed):
        GTray.character_setting_set_completed.connect(_on_character_setting_set_completed)
    if not GTray.character_setting_set_failed.is_connected(_on_character_setting_set_failed):
        GTray.character_setting_set_failed.connect(_on_character_setting_set_failed)
    if not GTray.character_setting_session_reset.is_connected(_on_character_setting_session_reset):
        GTray.character_setting_session_reset.connect(_on_character_setting_session_reset)
    if not GTray.character_team_changed.is_connected(_on_character_team_changed):
        GTray.character_team_changed.connect(_on_character_team_changed)
    if not GTray.character_attribute_add_completed.is_connected(_on_character_attribute_add_completed):
        GTray.character_attribute_add_completed.connect(_on_character_attribute_add_completed)
    if not GTray.character_attribute_add_failed.is_connected(_on_character_attribute_add_failed):
        GTray.character_attribute_add_failed.connect(_on_character_attribute_add_failed)
    if not GTray.character_attribute_add_session_reset.is_connected(_on_character_attribute_add_session_reset):
        GTray.character_attribute_add_session_reset.connect(_on_character_attribute_add_session_reset)
    if not GTray.character_attribute_reset_completed.is_connected(_on_character_attribute_reset_completed):
        GTray.character_attribute_reset_completed.connect(_on_character_attribute_reset_completed)
    if not GTray.character_attribute_reset_failed.is_connected(_on_character_attribute_reset_failed):
        GTray.character_attribute_reset_failed.connect(_on_character_attribute_reset_failed)
    if not GTray.character_attribute_reset_session_reset.is_connected(_on_character_attribute_reset_session_reset):
        GTray.character_attribute_reset_session_reset.connect(_on_character_attribute_reset_session_reset)
    if not GTray.gm_command_message_received.is_connected(_on_gm_command_message_received):
        GTray.gm_command_message_received.connect(_on_gm_command_message_received)
    if not GTray.combat_developer_log_changed.is_connected(_on_combat_developer_log_changed):
        GTray.combat_developer_log_changed.connect(_on_combat_developer_log_changed)
    if not GTray.character_mailbox_changed.is_connected(_on_character_mailbox_changed):
        GTray.character_mailbox_changed.connect(_on_character_mailbox_changed)
    if not GTray.character_mailbox_session_reset.is_connected(_on_character_mailbox_session_reset):
        GTray.character_mailbox_session_reset.connect(_on_character_mailbox_session_reset)
    if not GTray.character_task_changed.is_connected(_on_character_task_changed):
        GTray.character_task_changed.connect(_on_character_task_changed)
    if not GTray.character_task_operation_state_changed.is_connected(_on_character_task_operation_state_changed):
        GTray.character_task_operation_state_changed.connect(_on_character_task_operation_state_changed)
    if not GTray.character_task_operation_completed.is_connected(_on_character_task_operation_completed):
        GTray.character_task_operation_completed.connect(_on_character_task_operation_completed)
    if not GTray.character_task_operation_failed.is_connected(_on_character_task_operation_failed):
        GTray.character_task_operation_failed.connect(_on_character_task_operation_failed)
    if not GTray.item_processing_completed.is_connected(_on_item_processing_completed):
        GTray.item_processing_completed.connect(_on_item_processing_completed)
    if not GTray.item_processing_failed.is_connected(_on_item_processing_failed):
        GTray.item_processing_failed.connect(_on_item_processing_failed)
    if not GRecord.pet_carry_status_changed.is_connected(_on_asset_pet_carry_status_changed):
        GRecord.pet_carry_status_changed.connect(_on_asset_pet_carry_status_changed)
    if not GRecord.pet_warehouse_changed.is_connected(_on_asset_pet_warehouse_changed):
        GRecord.pet_warehouse_changed.connect(_on_asset_pet_warehouse_changed)
    if not GRecord.character_changed.is_connected(_on_asset_character_changed):
        GRecord.character_changed.connect(_on_asset_character_changed)
    if not GRecord.character_effective_attribute_changed.is_connected(_on_asset_character_effective_attribute_changed):
        GRecord.character_effective_attribute_changed.connect(_on_asset_character_effective_attribute_changed)
    if not GRecord.pet_changed.is_connected(_on_asset_record_changed):
        GRecord.pet_changed.connect(_on_asset_record_changed)
    if not GRecord.item_changed.is_connected(_on_asset_record_changed):
        GRecord.item_changed.connect(_on_asset_record_changed)

# 显示深石墨设置与角色资产管理面板.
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
    dialog_window.title = _setting_window_title(selected_character_slot_index)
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
    _update_setting_window_title()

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

# 重新读取配置并重建设置内容树.
# 资产选择状态单独按角色保存, 因此重建角色页不会丢失各角色当前选中的资产和内部页签.
func _reload_dialog_content() -> void:
    state = GTrayConfig.get_setting_state()
    _clear_window_content()
    _rebuild_content()
    _update_setting_window_title()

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

    character_slot_body_by_index.clear()
    asset_panel_by_character_uuid.clear()
    character_asset_balance_by_uuid.clear()
    asset_record_refresh_character_uuid_set.clear()
    asset_record_refresh_scheduled = false
    information_tree = null
    information_content_text = null
    login_server_url_edit = null
    login_email_edit = null
    login_password_edit = null
    login_password_visibility_button = null
    login_button = null
    login_status_label = null
    for child in dialog_window.get_children():
        dialog_window.remove_child(child)
        child.queue_free()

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
    tabs.add_theme_font_size_override("font_size", MODE_HEADER_FONT_SIZE)

    var global_page := _build_global_tab_page()
    global_page.name = "全局"
    tabs.add_child(global_page)
    var character_page := _build_character_tab_page()
    character_page.name = "角色"
    tabs.add_child(character_page)
    var information_page := _build_information_tab_page()
    information_page.name = "情报"
    tabs.add_child(information_page)
    for tab_name in ["脚本"]:
        var blank_page := Control.new()
        blank_page.name = tab_name
        blank_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        blank_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
        tabs.add_child(blank_page)
    tabs.get_tab_bar().add_child(_build_rarity_legend())

    # 顶层页签只保存在控制器内存中. 程序首次打开默认全局, 同一进程内重建时恢复上次页签.
    tabs.current_tab = clampi(selected_mode_tab_index, 0, MODE_TABS.size() - 1)
    tabs.tab_changed.connect(_on_mode_tab_changed)
    return tabs

func _on_mode_tab_changed(tab_index: int) -> void:
    selected_mode_tab_index = clampi(tab_index, 0, MODE_TABS.size() - 1)

# 稀有度图例直接锚定在原生标签栏右侧, 不加入 TabContainer 页面布局, 避免挤动左侧页签和设置页内容.
func _build_rarity_legend() -> HBoxContainer:
    var legend := HBoxContainer.new()
    legend.name = "RarityLegend"
    legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
    legend.alignment = BoxContainer.ALIGNMENT_END
    legend.add_theme_constant_override("separation", 10)
    legend.anchor_left = 1.0
    legend.anchor_top = 0.5
    legend.anchor_right = 1.0
    legend.anchor_bottom = 0.5
    legend.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    legend.offset_left = -RARITY_LEGEND_WIDTH - RARITY_LEGEND_RIGHT_MARGIN
    legend.offset_top = -CONTROL_HEIGHT / 2.0
    legend.offset_right = -RARITY_LEGEND_RIGHT_MARGIN
    legend.offset_bottom = CONTROL_HEIGHT / 2.0
    legend.add_child(_build_rarity_legend_item("Common", "普通", RARITY_COMMON_COLOR))
    legend.add_child(_build_rarity_legend_item("Rare", "稀有", RARITY_RARE_COLOR))
    legend.add_child(_build_rarity_legend_item("Epic", "史诗", RARITY_EPIC_COLOR))
    legend.add_child(_build_rarity_legend_item("Legendary", "传说", RARITY_LEGENDARY_COLOR))
    legend.add_child(_build_rarity_legend_item("Mythic", "神话", RARITY_MYTHIC_COLOR))
    return legend

# 每个品质项使用同色的真实方块和文字, 让颜色含义无需悬停即可辨认.
func _build_rarity_legend_item(key: String, text: String, color: Color) -> HBoxContainer:
    var item := HBoxContainer.new()
    item.name = "Rarity%sItem" % key
    item.mouse_filter = Control.MOUSE_FILTER_IGNORE
    item.add_theme_constant_override("separation", 3)

    var swatch := ColorRect.new()
    swatch.name = "Rarity%sSwatch" % key
    swatch.custom_minimum_size = RARITY_SWATCH_SIZE
    swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
    swatch.color = color
    item.add_child(swatch)

    var description := Label.new()
    description.name = "Rarity%sLabel" % key
    description.mouse_filter = Control.MOUSE_FILTER_IGNORE
    description.text = text
    description.add_theme_font_size_override("font_size", MODE_HEADER_FONT_SIZE)
    description.add_theme_color_override("font_color", color)
    item.add_child(description)
    return item

func _build_global_tab_page() -> Control:
    var body := VBoxContainer.new()
    body.name = "GlobalSettingsLayout"
    body.add_theme_constant_override("separation", COLUMN_SPACING)
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_child(_build_login_group())
    body.add_child(_build_global_group())
    return body

func _build_character_tab_page() -> Control:
    var body := VBoxContainer.new()
    body.name = "CharacterSettingsLayout"
    body.add_theme_constant_override("separation", COLUMN_SPACING)
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_child(_build_character_group())
    return body

# 情报页复刻 STW 的左树右正文布局. 配置在初始化阶段已经组装完成, 此处只创建只读控件和节点映射.
func _build_information_tab_page() -> Control:
    var split := HSplitContainer.new()
    split.name = "InformationLayout"
    split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    split.split_offset = int(INFORMATION_TREE_WIDTH)

    information_tree = Tree.new()
    information_tree.name = "InformationTree"
    information_tree.custom_minimum_size = Vector2(INFORMATION_TREE_WIDTH, 0.0)
    information_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    information_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    information_tree.hide_root = true
    information_tree.select_mode = Tree.SELECT_SINGLE
    information_tree.add_theme_icon_override("arrow", InformationTreeExpandedIcon)
    information_tree.add_theme_icon_override("arrow_collapsed", InformationTreeCollapsedIcon)
    information_tree.add_theme_icon_override("arrow_collapsed_mirrored", InformationTreeCollapsedIcon)
    information_tree.add_theme_stylebox_override("panel", _flat_box(GROUP_COLOR, BORDER_COLOR, 2.0, 2.0))
    information_tree.add_theme_stylebox_override("focus", _flat_box(GROUP_COLOR, ACCENT_COLOR, 2.0, 2.0))
    information_tree.add_theme_stylebox_override("selected", _flat_box(INPUT_PRESSED_COLOR, ACCENT_COLOR, 2.0, 1.0))
    information_tree.add_theme_stylebox_override("selected_focus", _flat_box(INPUT_PRESSED_COLOR, ACCENT_COLOR, 2.0, 1.0))
    _apply_text_theme(information_tree)
    information_tree.item_selected.connect(_on_information_tree_item_selected)
    split.add_child(information_tree)

    information_content_text = TextEdit.new()
    information_content_text.name = "InformationContent"
    information_content_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    information_content_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
    information_content_text.editable = false
    information_content_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    information_content_text.add_theme_font_size_override("font_size", UI_FONT_SIZE)
    information_content_text.add_theme_color_override("font_readonly_color", TEXT_COLOR)
    information_content_text.add_theme_color_override("selection_color", LINE_EDIT_SELECTION_COLOR)
    information_content_text.add_theme_stylebox_override("normal", _flat_box(INPUT_COLOR, BORDER_COLOR, 4.0, 3.0))
    information_content_text.add_theme_stylebox_override("focus", _flat_box(INPUT_COLOR, ACCENT_COLOR, 4.0, 3.0))
    information_content_text.add_theme_stylebox_override("read_only", _flat_box(INPUT_COLOR, BORDER_COLOR, 4.0, 3.0))
    split.add_child(information_content_text)

    var tree_root := information_tree.create_item()
    var first_item: TreeItem
    for topic in GCfgMgr.information_config.get_root().children:
        var topic_item := _add_information_topic(tree_root, topic)
        if first_item == null:
            first_item = topic_item
    assert(first_item != null, "情报配置没有可显示的根节点.")
    first_item.select(0)
    information_content_text.text = str(first_item.get_metadata(0))
    return split

# TreeItem metadata 保存对应正文, 选择变化时不再回查或解析 YAML.
func _add_information_topic(parent_item: TreeItem, topic) -> TreeItem:
    var item := information_tree.create_item(parent_item)
    item.set_text(0, str(topic.name))
    item.set_metadata(0, str(topic.content))
    for child in topic.children:
        _add_information_topic(item, child)
    if not topic.children.is_empty():
        item.set_collapsed(true)
    return item

func _on_information_tree_item_selected() -> void:
    if information_tree == null or information_content_text == null:
        return
    var selected_item := information_tree.get_selected()
    if selected_item != null:
        information_content_text.text = str(selected_item.get_metadata(0))

func _build_login_group() -> Control:
    var box := _create_group("登入")
    login_server_url_edit = _login_line_edit("server_url")
    login_email_edit = _login_line_edit("email")
    login_password_edit = _login_line_edit("password", true)
    box.add_child(_login_row("地址:", login_server_url_edit))
    box.add_child(_login_row("邮箱:", login_email_edit))
    box.add_child(_login_password_row())
    box.add_child(_login_action_row())
    var panel := _group_panel(box)
    panel.name = "LoginGroup"
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    return panel

func _build_global_group() -> Control:
    var box := _create_group("")
    box.add_child(_row([
        _debug_border_check(),
    ]))
    box.add_child(_display_mode_row())
    box.add_child(_scale_slider_row())
    box.add_child(_opacity_slider_row())
    var panel := _group_panel(box)
    panel.name = "GlobalGroup"
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    return panel

func _login_line_edit(key: String, secret: bool = false) -> LineEdit:
    var edit := LineEdit.new()
    edit.name = "Login%sEdit" % key.to_pascal_case()
    edit.text = _section_string("login", key)
    edit.secret = secret
    edit.caret_blink = true
    edit.custom_minimum_size = Vector2(LOGIN_INPUT_WIDTH, CONTROL_HEIGHT)
    edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    edit.mouse_default_cursor_shape = Control.CURSOR_IBEAM
    edit.add_theme_font_size_override("font_size", UI_FONT_SIZE)
    edit.add_theme_color_override("font_color", TEXT_COLOR)
    edit.add_theme_color_override("font_uneditable_color", TEXT_COLOR)
    edit.add_theme_color_override("font_placeholder_color", TEXT_COLOR)
    edit.add_theme_color_override("font_outline_color", TEXT_COLOR)
    edit.add_theme_color_override("caret_color", TEXT_COLOR)
    edit.add_theme_color_override("selection_color", LINE_EDIT_SELECTION_COLOR)
    edit.add_theme_constant_override("caret_width", 2)
    _apply_line_edit_theme(edit)
    edit.text_changed.connect(_on_line_text_changed.bind("login", key))
    return edit

func _login_row(label_text: String, edit: LineEdit) -> Control:
    return _row([
        _fixed_label(label_text, LOGIN_LABEL_WIDTH),
        edit,
    ])

func _login_password_row() -> Control:
    login_password_edit.custom_minimum_size = Vector2(
        LOGIN_INPUT_WIDTH - PASSWORD_VISIBILITY_BUTTON_WIDTH - ROW_SPACING,
        CONTROL_HEIGHT
    )
    login_password_visibility_button = Button.new()
    login_password_visibility_button.name = "LoginPasswordVisibilityButton"
    login_password_visibility_button.text = "👁"
    login_password_visibility_button.toggle_mode = true
    login_password_visibility_button.focus_mode = Control.FOCUS_NONE
    login_password_visibility_button.custom_minimum_size = Vector2(PASSWORD_VISIBILITY_BUTTON_WIDTH, CONTROL_HEIGHT)
    login_password_visibility_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_text_theme(login_password_visibility_button)
    _apply_button_box_theme(login_password_visibility_button)
    login_password_visibility_button.pressed.connect(_on_login_password_visibility_pressed)
    _refresh_login_password_visibility_button()
    return _row([
        _fixed_label("密码:", LOGIN_LABEL_WIDTH),
        login_password_edit,
        login_password_visibility_button,
    ])

func _login_action_row() -> Control:
    var spacer := Control.new()
    spacer.custom_minimum_size = Vector2(LOGIN_LABEL_WIDTH, CONTROL_HEIGHT)
    spacer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

    login_button = Button.new()
    login_button.name = "LoginButton"
    login_button.text = "登入"
    login_button.focus_mode = Control.FOCUS_NONE
    login_button.custom_minimum_size = Vector2(LOGIN_BUTTON_WIDTH, CONTROL_HEIGHT)
    login_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_text_theme(login_button)
    _apply_button_box_theme(login_button)
    login_button.pressed.connect(_on_login_button_pressed)

    login_status_label = _label("")
    login_status_label.name = "LoginStatusLabel"
    login_status_label.custom_minimum_size = Vector2(LOGIN_STATUS_WIDTH, CONTROL_HEIGHT)
    login_status_label.clip_text = true
    login_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return _row([spacer, login_button, login_status_label])

func _build_character_group() -> Control:
    selected_character_slot_index = clampi(selected_character_slot_index, 0, CHARACTER_SLOT_COUNT - 1)
    var box := _create_group("")
    box.add_child(_build_character_slot_tabs())
    var panel := _group_panel(box)
    panel.name = "CharacterGroup"
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    return panel

func _build_character_slot_tabs() -> Control:
    selected_character_slot_index = clampi(selected_character_slot_index, 0, CHARACTER_SLOT_COUNT - 1)
    character_slot_body_by_index.clear()
    asset_panel_by_character_uuid.clear()
    character_asset_balance_by_uuid.clear()

    var tabs := TabContainer.new()
    tabs.name = "CharacterSlotTabs"
    tabs.custom_minimum_size = Vector2(0.0, CHARACTER_SLOT_TAB_HEIGHT)
    tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _apply_tab_theme(tabs)
    tabs.add_theme_font_size_override("font_size", MODE_HEADER_FONT_SIZE)
    for slot_index in range(CHARACTER_SLOT_COUNT):
        var page := _build_character_slot_panel(slot_index)
        page.name = str(slot_index + 1)
        tabs.add_child(page)
    tabs.current_tab = selected_character_slot_index
    tabs.tab_changed.connect(_on_character_slot_tab_changed)
    GTray.activate_character_slot(selected_character_slot_index)
    call_deferred("_ensure_character_slot_content", selected_character_slot_index)
    return tabs

func _build_character_slot_panel(slot_index: int) -> Control:
    var margin := MarginContainer.new()
    margin.name = "CharacterSlotPage%d" % (slot_index + 1)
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
    character_slot_body_by_index[slot_index] = body
    return margin

func _ensure_character_slot_content(slot_index: int) -> void:
    var body = character_slot_body_by_index.get(slot_index)
    if not (body is VBoxContainer) or not is_instance_valid(body):
        return
    if bool((body as VBoxContainer).get_meta("content_built", false)):
        return

    (body as VBoxContainer).set_meta("content_built", true)

    if GRecord.account_record == null:
        _add_character_slot_labels(body as VBoxContainer, ["未登录", "完成登入后显示角色信息."])
        return

    var character_record = _character_record_at_slot(slot_index)
    if character_record == null:
        _add_character_slot_labels(body as VBoxContainer, ["空角色", "槽位 %d 暂无角色." % (slot_index + 1)])
        var create_button := _link_button("创建", _on_create_character_pressed.bind(slot_index))
        create_button.custom_minimum_size = Vector2(58.0, CONTROL_HEIGHT)
        (body as VBoxContainer).add_child(create_button)
        return

    _add_character_slot_controls(body as VBoxContainer, character_record)
    _add_embedded_asset_panel(body as VBoxContainer, character_record)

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
    if character_record == null or character_record.get_base() == null or int(character_record.get_base().get_uuid()) == 0:
        return null

    return character_record

func _update_setting_window_title() -> void:
    if dialog_window == null or not is_instance_valid(dialog_window):
        return
    dialog_window.title = _setting_window_title(selected_character_slot_index)

func _setting_window_title(slot_index: int) -> String:
    var aid_text := "-"
    var character_uuid_text := "-"
    var character_nick := "-"
    var character_level_text := "-"
    if GRecord.account_record != null:
        aid_text = str(int(GRecord.account_record.get_aid()))
        var character_record = _character_record_at_slot(slot_index)
        if character_record != null:
            character_uuid_text = str(int(character_record.get_base().get_uuid()))
            character_nick = str(character_record.get_base().get_nick())
            character_level_text = str(_character_record_level(character_record))
    return "%s [aid:%s][uuid:%s][昵称:%s][lv:%s]" % [
        SETTING_WINDOW_BASE_TITLE,
        aid_text,
        character_uuid_text,
        character_nick,
        character_level_text,
    ]

func _add_character_slot_controls(body: VBoxContainer, character_record) -> HBoxContainer:
    var character_uuid := int(character_record.get_base().get_uuid())
    var online := GTray.is_character_online(character_uuid)
    var ordinary_team_member := GTray.is_character_team_ordinary_member(character_uuid)
    var encounter_check := _runtime_check(
        "自动遇敌",
        GTray.is_auto_encounter_enabled(character_uuid) if online and not ordinary_team_member else false,
        not online or GTray.is_auto_encounter_pending(character_uuid) or ordinary_team_member,
        _on_character_auto_encounter_toggled.bind(character_uuid)
    )
    encounter_check.name = "CharacterAutoEncounterCheck"
    if ordinary_team_member:
        encounter_check.tooltip_text = "普通队员不能开启自动遇敌."

    var combat_check := _runtime_check(
        "自动战斗",
        GTray.is_auto_combat_enabled(character_uuid) if online else false,
        not online,
        _on_character_auto_combat_toggled.bind(character_uuid)
    )
    var setting := _character_server_setting(character_record)
    var pending := pending_character_setting_by_uuid.has(character_uuid)
    var duel_check := _character_server_setting_check("决斗", "duel_enabled", character_uuid, bool(setting["duel_enabled"]), pending)
    var show_exp_check := _check("显示经验", "combat", "show_exp", 94.0)
    var sound_check := _character_sound_check(character_uuid)

    sound_check.name = "CharacterSoundCheck"
    for check in [duel_check, show_exp_check, sound_check, encounter_check, combat_check]:
        check.add_theme_font_size_override("font_size", MODE_HEADER_FONT_SIZE)
    var callback := _on_character_offline_pressed.bind(character_uuid) if online else _on_character_online_pressed.bind(character_uuid)
    var online_sprite_id := CHARACTER_ONLINE_SPRITE_ID if online else CHARACTER_OFFLINE_SPRITE_ID
    var online_texture := GCfgMgr.common_sprite_config.get_static_texture_by_id(online_sprite_id)
    assert(online_texture != null, "角色在线状态按钮纹理不存在: sprite=%d" % online_sprite_id)
    var online_button := Button.new()
    online_button.name = "CharacterOnlineButton"
    online_button.icon = online_texture
    online_button.tooltip_text = "点击下线" if online else "点击上线"
    online_button.flat = true
    online_button.focus_mode = Control.FOCUS_NONE
    online_button.custom_minimum_size = online_texture.get_size()
    online_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    online_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    online_button.disabled = GTray.is_character_transition_pending(character_uuid)
    online_button.pressed.connect(callback)
    var primary_row := _row([
        online_button,
        duel_check,
        show_exp_check,
        sound_check,
    ])
    primary_row.name = "CharacterPrimaryControls"
    var quick_encounter_check := _character_quick_encounter_check(character_uuid)
    quick_encounter_check.add_theme_font_size_override("font_size", MODE_HEADER_FONT_SIZE)
    var battle_setting_button := _link_button("战斗设置", _on_battle_setting_button_pressed.bind(character_uuid))
    battle_setting_button.name = "CharacterBattleSettingButton"
    battle_setting_button.custom_minimum_size = Vector2(0.0, CONTROL_HEIGHT)
    battle_setting_button.add_theme_font_size_override("font_size", MODE_HEADER_FONT_SIZE)
    _apply_button_box_theme(battle_setting_button, 6.0, 3.0)
    var shop_button := _link_button("商店", _on_shop_button_pressed.bind(character_uuid))
    shop_button.name = "CharacterShopButton"
    shop_button.custom_minimum_size = Vector2(0.0, CONTROL_HEIGHT)
    shop_button.add_theme_font_size_override("font_size", MODE_HEADER_FONT_SIZE)
    _apply_button_box_theme(shop_button, 6.0, 3.0)
    var asset_balance := _character_asset_balance(character_record)
    character_asset_balance_by_uuid[character_uuid] = asset_balance
    var secondary_row := _row([
        encounter_check,
        combat_check,
        quick_encounter_check,
        battle_setting_button,
        shop_button,
    ])
    secondary_row.name = "CharacterSecondaryControls"
    var control_rows := VBoxContainer.new()
    control_rows.name = "CharacterControlRows"
    control_rows.add_theme_constant_override("separation", ROW_SPACING)
    control_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    control_rows.add_child(primary_row)
    control_rows.add_child(secondary_row)
    var controls := HBoxContainer.new()
    controls.name = "CharacterControls"
    controls.layout_direction = Control.LAYOUT_DIRECTION_LTR
    controls.add_theme_constant_override("separation", ROW_SPACING)
    controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    controls.add_child(control_rows)
    controls.add_child(asset_balance)
    body.add_child(controls)
    return controls

func _character_asset_balance(character_record) -> VBoxContainer:
    var balance := VBoxContainer.new()
    balance.name = "CharacterAssetBalance"
    balance.add_theme_constant_override("separation", ROW_SPACING)
    balance.size_flags_horizontal = Control.SIZE_SHRINK_END
    for asset in _character_asset_display_list():
        balance.add_child(_character_asset_item(character_record, asset))
    return balance

func _character_asset_item(character_record, asset: Dictionary) -> HBoxContainer:
    var asset_id := int(asset["id"])
    var asset_name := str(asset["name"])
    var node_name := str(asset["node_name"])
    var entry = GCfgMgr.item_config.get_by_id(asset_id)
    assert(entry != null, "角色资产配置不存在: id=%d." % asset_id)
    var texture = entry.get_texture()
    assert(texture != null, "角色资产图片不存在: id=%d." % asset_id)

    var item := HBoxContainer.new()
    item.name = "CharacterAsset%s" % node_name
    item.add_theme_constant_override("separation", 3)
    item.size_flags_horizontal = Control.SIZE_SHRINK_END
    var icon := TextureRect.new()
    icon.name = "CharacterAsset%sIcon" % node_name
    icon.custom_minimum_size = CHARACTER_ASSET_ICON_SIZE
    icon.texture = texture
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    item.add_child(icon)
    var value := _label("", MODE_HEADER_FONT_SIZE)
    value.name = "CharacterAsset%sValue" % node_name
    value.custom_minimum_size = Vector2(CHARACTER_ASSET_VALUE_WIDTH, 0.0)
    value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    value.mouse_filter = Control.MOUSE_FILTER_IGNORE
    item.add_child(value)
    _set_character_asset_item_count(item, asset_name, GRecord.get_character_item_count(character_record, asset_id))
    return item

func _refresh_character_asset_balance(character_uuid: int) -> void:
    var balance = character_asset_balance_by_uuid.get(character_uuid)
    if not (balance is VBoxContainer) or not is_instance_valid(balance):
        return
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return
    for asset in _character_asset_display_list():
        var item := (balance as VBoxContainer).find_child("CharacterAsset%s" % str(asset["node_name"]), false, false) as HBoxContainer
        assert(item != null, "角色资产显示项不存在: id=%d." % int(asset["id"]))
        _set_character_asset_item_count(item, str(asset["name"]), GRecord.get_character_item_count(character_record, int(asset["id"])))

func _set_character_asset_item_count(item: HBoxContainer, asset_name: String, count: int) -> void:
    assert(count >= 0, "角色资产数量不能为负数: %s=%d." % [asset_name, count])
    var value := item.get_child(1) as Label
    assert(value != null, "角色资产显示项缺少数量文本: %s." % asset_name)
    value.text = _format_character_asset_count(count)
    item.tooltip_text = "%s: %s" % [asset_name, _format_integer_with_group_separator(count)]

static func _format_character_asset_count(count: int) -> String:
    assert(count >= 0, "角色资产数量不能为负数: %d." % count)
    if count < 1000:
        return str(count)
    var divisor := 1000
    var suffix := "k"
    if count >= 100000000:
        divisor = 100000000
        suffix = "亿"
    elif count >= 10000:
        divisor = 10000
        suffix = "w"
    var whole := int(count / divisor)
    var decimal := int((count % divisor) * 10 / divisor)
    if decimal == 0:
        return "%d%s" % [whole, suffix]
    return "%d.%d%s" % [whole, decimal, suffix]

static func _format_integer_with_group_separator(value: int) -> String:
    assert(value >= 0, "格式化数值不能为负数: %d." % value)
    var digits := str(value)
    var first_group_length := digits.length() % 3
    if first_group_length == 0:
        first_group_length = 3
    var formatted := digits.substr(0, first_group_length)
    var offset := first_group_length
    while offset < digits.length():
        formatted += "," + digits.substr(offset, 3)
        offset += 3
    return formatted

static func _character_asset_display_list() -> Array[Dictionary]:
    return [
        {"id": int(GPB.AssetID.AssetID_Currency_Stone), "name": "石币", "node_name": "Stone"},
        {"id": int(GPB.AssetID.AssetID_Currency_Silver), "name": "银币", "node_name": "Silver"},
        {"id": int(GPB.AssetID.AssetID_Currency_Gold), "name": "金币", "node_name": "Gold"},
    ]

func _character_record_level(character_record) -> int:
    var character_exp := int(character_record.get_base().get_exp())
    return GCfgMgr.experience.get_level(character_exp)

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

func _on_battle_setting_button_pressed(character_uuid: int) -> void:
    _show_battle_setting_dialog(character_uuid)

func _on_shop_button_pressed(character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        push_warning("商店找不到角色 UUID: %d." % character_uuid)
        return
    if shop_window == null:
        shop_window = ShopWindowScript.new()
        add_child(shop_window)
    shop_window.show_for_character(character_record)

func _on_create_character_pressed(slot_index: int) -> void:
    _show_create_character_dialog(slot_index)

# 每个已访问角色槽位只创建一个资产面板. 面板读取 GRecord 权威快照, 状态、道具和 GM 命令请求仍统一交给 GTray.
func _add_embedded_asset_panel(body: VBoxContainer, character_record) -> void:
    var character_uuid := int(character_record.get_base().get_uuid())
    if character_uuid <= 0:
        return

    var panel := AssetPanelScene.instantiate() as AssetPanel
    panel.name = "EmbeddedAssetPanel"
    panel.custom_minimum_size = ASSET_PANEL_SIZE
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.character_selected.connect(_on_asset_character_selected.bind(character_uuid))
    panel.pet_selected.connect(_on_asset_pet_selected.bind(character_uuid))
    panel.warehouse_pet_selected.connect(_on_asset_pet_warehouse_selected.bind(character_uuid))
    panel.tab_selected.connect(_on_asset_tab_selected.bind(character_uuid))
    panel.chat_message_send_requested.connect(_on_asset_chat_message_send_requested.bind(character_uuid))
    panel.carry_status_selected.connect(_on_asset_pet_carry_status_selected.bind(character_uuid))
    panel.warehouse_deposit_requested.connect(_on_asset_pet_warehouse_deposit_requested.bind(character_uuid))
    panel.warehouse_withdraw_requested.connect(_on_asset_pet_warehouse_withdraw_requested.bind(character_uuid))
    panel.pet_nick_set_requested.connect(_on_asset_pet_nick_set_requested.bind(character_uuid))
    panel.pet_skill_set_requested.connect(_on_asset_pet_skill_set_requested.bind(character_uuid))
    panel.item_processing_requested.connect(_on_asset_item_processing_requested.bind(character_uuid))
    panel.pet_exp_item_selected.connect(_on_asset_pet_exp_item_selected.bind(character_uuid))
    panel.character_exp_item_selected.connect(_on_asset_character_exp_item_selected.bind(character_uuid))
    panel.character_reward_item_selected.connect(_on_asset_character_reward_item_selected.bind(character_uuid))
    panel.pet_loyalty_item_selected.connect(_on_asset_pet_loyalty_item_selected.bind(character_uuid))
    panel.character_attribute_add_requested.connect(_on_asset_character_attribute_add_requested.bind(character_uuid))
    panel.character_attribute_reset_requested.connect(_on_asset_character_attribute_reset_requested.bind(character_uuid))
    panel.character_equipment_replace_requested.connect(_on_asset_character_equipment_replace_requested.bind(character_uuid))
    panel.task_accept_requested.connect(_on_asset_task_accept_requested.bind(character_uuid))
    panel.task_submit_requested.connect(_on_asset_task_submit_requested.bind(character_uuid))
    panel.task_reward_claim_requested.connect(_on_asset_task_reward_claim_requested.bind(character_uuid))
    panel.task_challenge_requested.connect(_on_asset_task_challenge_requested.bind(character_uuid))
    panel.map_enter_requested.connect(_on_asset_map_enter_requested.bind(character_uuid))
    panel.task_map_enter_requested.connect(_on_task_map_enter_requested.bind(character_uuid))
    panel.mail_selected.connect(_on_asset_mail_selected.bind(character_uuid))
    panel.mail_read_requested.connect(_on_asset_mail_read_requested.bind(character_uuid))
    panel.mail_delete_requested.connect(_on_asset_mail_delete_requested.bind(character_uuid))
    panel.mail_page_changed.connect(_on_asset_mail_page_changed.bind(character_uuid))
    panel.ready.connect(_on_embedded_asset_panel_ready.bind(panel, character_uuid), CONNECT_ONE_SHOT)
    panel.team_enabled_toggled.connect(_on_asset_team_enabled_toggled.bind(character_uuid))
    panel.team_join_requested.connect(_on_asset_team_join_requested.bind(character_uuid))
    panel.team_leave_requested.connect(_on_asset_team_leave_requested.bind(character_uuid))
    panel.team_disband_requested.connect(_on_asset_team_disband_requested.bind(character_uuid))
    panel.team_kick_requested.connect(_on_asset_team_kick_requested.bind(character_uuid))
    asset_panel_by_character_uuid[character_uuid] = panel
    body.add_child(panel)

func _on_embedded_asset_panel_ready(panel: AssetPanel, character_uuid: int) -> void:
    if asset_panel_by_character_uuid.get(character_uuid) != panel:
        return
    _show_embedded_asset_panel(panel, character_uuid)

func _show_embedded_asset_panel(panel: AssetPanel, character_uuid: int) -> void:
    if panel == null or not is_instance_valid(panel):
        return
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return

    var preferred_carried_asset_key := int(
        selected_carried_asset_key_by_character.get(character_uuid, AssetPanel.CHARACTER_SELECTION_KEY)
    )
    var preferred_warehouse_pet_uuid := int(selected_warehouse_pet_uuid_by_character.get(character_uuid, 0))
    var preferred_tab_index := int(selected_asset_tab_index_by_character.get(character_uuid, ASSET_PET_TAB_INDEX))
    panel.set_mailbox_state(GTray.is_character_online(character_uuid), GTray.get_character_mailbox_state(character_uuid))
    var account_aid := 0 if GRecord.account_record == null else int(GRecord.account_record.get_aid())
    panel.set_team_state(account_aid, character_uuid, _character_team_panel_state(character_uuid))
    panel.set_map_state(GTray.get_character_map_state(character_uuid))
    panel.set_task_operation_state(
        GTray.get_character_task_operation_state(character_uuid),
        str(task_error_message_by_character_uuid.get(character_uuid, "")),
    )
    var selected_asset_key := panel.show_character(
        character_record,
        preferred_carried_asset_key,
        _pet_warehouse_record_map(),
        preferred_warehouse_pet_uuid,
        preferred_tab_index,
        GTray.can_add_character_attribute(character_uuid),
        GTray.is_character_attribute_add_pending(character_uuid),
        GTray.can_reset_character_attribute(character_uuid),
        GTray.is_character_attribute_reset_pending(character_uuid),
        GRecord.get_character_effective_attribute(character_uuid),
    )
    panel.set_item_synthesis_state(
        GTray.is_character_online(character_uuid),
        GTray.is_character_in_combat(character_uuid),
        GTray.is_item_synthesis_pending(character_uuid),
    )
    panel.set_chat_messages(asset_chat_message_list_by_character.get(character_uuid, []))
    panel.set_combat_log(GTray.get_combat_developer_log(character_uuid))
    selected_asset_tab_index_by_character[character_uuid] = panel.get_current_tab_index()
    if panel.get_current_tab_index() == ASSET_PET_WAREHOUSE_TAB_INDEX:
        if selected_asset_key != 0:
            selected_warehouse_pet_uuid_by_character[character_uuid] = selected_asset_key
    elif panel.get_current_tab_index() == ASSET_PET_TAB_INDEX and selected_asset_key != 0:
        selected_carried_asset_key_by_character[character_uuid] = selected_asset_key

func _pet_warehouse_record_map() -> Dictionary:
    if GRecord.account_record == null:
        return {}
    return GRecord.account_record.get_pet_warehouse_record_map()

func _character_record_by_uuid(character_uuid: int):
    if GRecord.account_record == null or character_uuid <= 0:
        return null
    for character_record in GRecord.account_record.get_character_record_list():
        if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) == character_uuid:
            return character_record
    return null

func _on_asset_character_selected(character_uuid: int) -> void:
    selected_carried_asset_key_by_character[character_uuid] = AssetPanel.CHARACTER_SELECTION_KEY

func _on_asset_pet_selected(pet_uuid: int, character_uuid: int) -> void:
    selected_carried_asset_key_by_character[character_uuid] = pet_uuid

func _on_asset_pet_warehouse_selected(pet_uuid: int, character_uuid: int) -> void:
    selected_warehouse_pet_uuid_by_character[character_uuid] = pet_uuid

func _on_asset_tab_selected(tab_index: int, character_uuid: int) -> void:
    if tab_index in [ASSET_PET_TAB_INDEX, ASSET_PET_WAREHOUSE_TAB_INDEX, ASSET_ITEM_TAB_INDEX, ASSET_TASK_TAB_INDEX, ASSET_MAP_TAB_INDEX, ASSET_TEAM_TAB_INDEX, ASSET_COMBAT_LOG_TAB_INDEX, ASSET_CHAT_TAB_INDEX, ASSET_CATALOG_TAB_INDEX, ASSET_MAIL_TAB_INDEX]:
        selected_asset_tab_index_by_character[character_uuid] = tab_index
    if tab_index == ASSET_MAIL_TAB_INDEX:
        GTray.load_character_mailbox(character_uuid)
        return
    if tab_index not in [ASSET_PET_TAB_INDEX, ASSET_PET_WAREHOUSE_TAB_INDEX]:
        return
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if not (panel is AssetPanel) or not is_instance_valid(panel):
        return
    var selected_asset_key := (panel as AssetPanel).get_selected_asset_key_for_tab(tab_index)
    if tab_index == ASSET_PET_WAREHOUSE_TAB_INDEX:
        selected_warehouse_pet_uuid_by_character[character_uuid] = selected_asset_key
    elif selected_asset_key != 0:
        selected_carried_asset_key_by_character[character_uuid] = selected_asset_key

func _on_asset_map_enter_requested(map_id: int, character_uuid: int) -> void:
    GTray.request_character_map_enter(character_uuid, map_id)

func _on_task_map_enter_requested(map_id: int, task_id: int, step_id: int, character_uuid: int) -> void:
    GTray.request_character_map_enter(character_uuid, map_id, task_id, step_id)

func _on_asset_task_accept_requested(task_id: int, character_uuid: int) -> void:
    task_error_message_by_character_uuid.erase(character_uuid)
    GTray.accept_character_task(character_uuid, task_id)
    _refresh_asset_task_state(character_uuid)

func _on_asset_task_submit_requested(task_id: int, step_id: int, character_uuid: int) -> void:
    task_error_message_by_character_uuid.erase(character_uuid)
    GTray.submit_character_task_step(character_uuid, task_id, step_id)
    _refresh_asset_task_state(character_uuid)

func _on_asset_task_reward_claim_requested(task_id: int, step_id: int, character_uuid: int) -> void:
    task_error_message_by_character_uuid.erase(character_uuid)
    GTray.claim_character_task_step_reward(character_uuid, task_id, step_id)
    _refresh_asset_task_state(character_uuid)

func _on_asset_task_challenge_requested(task_id: int, step_id: int, character_uuid: int) -> void:
    task_error_message_by_character_uuid.erase(character_uuid)
    GTray.challenge_character_task_step(character_uuid, task_id, step_id)
    _refresh_asset_task_state(character_uuid)

func _on_character_task_changed(character_uuid: int, _task_id_list: Array) -> void:
    task_error_message_by_character_uuid.erase(character_uuid)
    _schedule_asset_record_refresh(character_uuid)

func _on_character_task_operation_state_changed(character_uuid: int) -> void:
    _refresh_asset_task_state(character_uuid)

func _on_character_task_operation_completed(character_uuid: int, _operation: String, _task_id: int, _step_id: int) -> void:
    task_error_message_by_character_uuid.erase(character_uuid)
    _refresh_asset_task_state(character_uuid)

func _on_character_task_operation_failed(character_uuid: int, _operation: String, _task_id: int, _step_id: int, message: String) -> void:
    task_error_message_by_character_uuid[character_uuid] = message
    _refresh_asset_task_state(character_uuid)

func _refresh_asset_task_state(character_uuid: int) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if panel is AssetPanel and is_instance_valid(panel):
        (panel as AssetPanel).set_task_operation_state(
            GTray.get_character_task_operation_state(character_uuid),
            str(task_error_message_by_character_uuid.get(character_uuid, "")),
        )

func _character_team_panel_state(character_uuid: int) -> Dictionary:
    var state := GTray.get_character_team_state(character_uuid)
    var map_state := GTray.get_character_map_state(character_uuid)
    state["pending"] = bool(state.get("pending", false)) or pending_character_setting_by_uuid.has(character_uuid)
    state["own_team_character_list"] = (map_state.get("own_team_character_list", []) as Array).duplicate()
    return state

func _refresh_asset_team_state(character_uuid: int) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if not (panel is AssetPanel) or not is_instance_valid(panel):
        return
    var account_aid := 0 if GRecord.account_record == null else int(GRecord.account_record.get_aid())
    (panel as AssetPanel).set_team_state(account_aid, character_uuid, _character_team_panel_state(character_uuid))

func _refresh_asset_map_state(character_uuid: int) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if not (panel is AssetPanel) or not is_instance_valid(panel):
        return
    (panel as AssetPanel).set_map_state(GTray.get_character_map_state(character_uuid))
    _refresh_asset_team_state(character_uuid)

func _on_asset_team_enabled_toggled(enabled: bool, character_uuid: int) -> void:
    if pending_character_setting_by_uuid.has(character_uuid):
        _refresh_asset_team_state(character_uuid)
        return
    pending_character_setting_by_uuid[character_uuid] = true
    _refresh_asset_team_state(character_uuid)
    GTray.set_character_team_enabled(character_uuid, enabled)

func _on_asset_team_join_requested(target_aid: int, target_character_uuid: int, character_uuid: int) -> void:
    GTray.request_character_team_join(character_uuid, target_aid, target_character_uuid)
    _refresh_asset_team_state(character_uuid)

func _on_asset_team_leave_requested(character_uuid: int) -> void:
    GTray.request_character_team_leave(character_uuid)
    _refresh_asset_team_state(character_uuid)

func _on_asset_team_disband_requested(character_uuid: int) -> void:
    GTray.request_character_team_disband(character_uuid)
    _refresh_asset_team_state(character_uuid)

func _on_asset_team_kick_requested(target_aid: int, target_character_uuid: int, character_uuid: int) -> void:
    GTray.request_character_team_kick(character_uuid, target_aid, target_character_uuid)
    _refresh_asset_team_state(character_uuid)

func _on_character_team_changed(character_uuid: int) -> void:
    if character_uuid > 0:
        _refresh_character_runtime_content(character_uuid)
        return
    for raw_character_uuid in asset_panel_by_character_uuid.keys():
        _refresh_character_runtime_content(int(raw_character_uuid))

func _on_asset_mail_selected(mail_uuid: int, character_uuid: int) -> void:
    GTray.set_character_mailbox_selection(character_uuid, mail_uuid)

func _on_asset_mail_read_requested(mail_uuid: int, character_uuid: int) -> void:
    GTray.mark_character_mail_read(character_uuid, mail_uuid)

func _on_asset_mail_delete_requested(mail_uuid: int, character_uuid: int) -> void:
    GTray.delete_character_mail(character_uuid, mail_uuid)

func _on_asset_mail_page_changed(page_index: int, character_uuid: int) -> void:
    GTray.set_character_mailbox_page(character_uuid, page_index)

func _on_character_mailbox_changed(character_uuid: int) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if panel is AssetPanel and is_instance_valid(panel):
        (panel as AssetPanel).set_mailbox_state(GTray.is_character_online(character_uuid), GTray.get_character_mailbox_state(character_uuid))

func _on_character_mailbox_session_reset() -> void:
    for raw_character_uuid in asset_panel_by_character_uuid.keys():
        var character_uuid := int(raw_character_uuid)
        var panel = asset_panel_by_character_uuid.get(character_uuid)
        if panel is AssetPanel and is_instance_valid(panel):
            (panel as AssetPanel).set_mailbox_state(false, {})

func _on_asset_chat_message_send_requested(message: String, character_uuid: int) -> void:
    var normalized_message := message.strip_edges()
    if normalized_message.is_empty() or _character_record_by_uuid(character_uuid) == null:
        return
    _append_asset_chat_message(character_uuid, "我: %s" % normalized_message)
    GTray.send_gm_command_text(character_uuid, normalized_message)

func _on_gm_command_message_received(character_uuid: int, message: String) -> void:
    if _character_record_by_uuid(character_uuid) == null:
        return
    _append_asset_chat_message(character_uuid, "系统: %s" % message)

func _on_combat_developer_log_changed(character_uuid: int, text: String) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if panel is AssetPanel and is_instance_valid(panel):
        (panel as AssetPanel).set_combat_log(text)

func _append_asset_chat_message(character_uuid: int, raw_message: String) -> void:
    var message := raw_message.strip_edges()
    if character_uuid <= 0 or message.is_empty():
        return
    var messages: Array = asset_chat_message_list_by_character.get(character_uuid, [])
    messages = messages.duplicate()
    messages.append(message)
    if messages.size() > MAX_ASSET_CHAT_MESSAGE_COUNT:
        messages = messages.slice(messages.size() - MAX_ASSET_CHAT_MESSAGE_COUNT)
    asset_chat_message_list_by_character[character_uuid] = messages

    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if panel is AssetPanel and is_instance_valid(panel):
        (panel as AssetPanel).append_chat_message(message)

func _on_asset_pet_carry_status_selected(pet_uuid: int, carry_status: int, character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return
    if carry_status not in [
        GPB.PetCarryStatus.PetCarryStatus_Rest,
        GPB.PetCarryStatus.PetCarryStatus_Battle,
        GPB.PetCarryStatus.PetCarryStatus_Wait,
    ]:
        return

    GTray.set_pet_carry_status(character_uuid, pet_uuid, carry_status)

func _on_asset_pet_warehouse_deposit_requested(pet_uuid: int, character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return
    for pet_record in character_record.get_pet_record_list():
        if pet_record != null and int(pet_record.get_uuid()) == pet_uuid:
            GTray.deposit_pet_to_warehouse(character_uuid, pet_uuid)
            return

func _on_asset_pet_warehouse_withdraw_requested(pet_uuid: int, character_uuid: int) -> void:
    if _character_record_by_uuid(character_uuid) == null or not _pet_warehouse_record_map().has(pet_uuid):
        return
    GTray.withdraw_pet_from_warehouse(character_uuid, pet_uuid)

func _on_asset_pet_nick_set_requested(pet_uuid: int, nick: String, character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    nick = nick.strip_edges()
    if character_record == null or nick.length() > int(GPB.Constants.Constants_Character_Name_Max_Length):
        return
    for pet_record in character_record.get_pet_record_list():
        if pet_record != null and int(pet_record.get_uuid()) == pet_uuid:
            GTray.set_pet_nick(character_uuid, pet_uuid, nick)
            return

func _on_asset_pet_skill_set_requested(pet_uuid: int, slot_index: int, skill_id: int, character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return
    if slot_index < 0 or slot_index >= int(GPB.PetSkillLimit.PetSkillLimit_MaxSlotCount):
        return
    if skill_id != 0:
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
        var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(skill_id)
        if skill_entry == null or store_entry == null or store_entry.type != ConfigStore.STORE_TYPE_PET_SKILL or not store_entry.is_purchasable():
            return
    for pet_record in character_record.get_pet_record_list():
        if pet_record != null and int(pet_record.get_uuid()) == pet_uuid:
            GTray.set_pet_skill(character_uuid, pet_uuid, slot_index, skill_id)
            return

func _on_asset_item_processing_requested(mode: int, pet_uuid: int, equipment_uuid: int, material_list: Array, character_uuid: int) -> void:
    GTray.process_item(mode, character_uuid, pet_uuid, equipment_uuid, material_list)
    _refresh_item_synthesis_state(character_uuid)

func _on_item_processing_completed(mode: int, character_uuid: int, pet_uuid: int, response) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if panel is AssetPanel and is_instance_valid(panel):
        # 服务端保证先发送完整背包通知再回复加工结果. 此处在结果动画离场前再读取一次
        # GRecord 权威记录, 避免同帧延迟刷新让加工页继续显示提交前的素材数量.
        (panel as AssetPanel).refresh_item_synthesis_character_record(_character_record_by_uuid(character_uuid))
        (panel as AssetPanel).complete_item_processing(mode, response)
        (panel as AssetPanel).set_item_synthesis_state(
            GTray.is_character_online(character_uuid),
            GTray.is_character_in_combat(character_uuid),
            false,
        )

func _on_item_processing_failed(mode: int, character_uuid: int, pet_uuid: int, message: String) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if panel is AssetPanel and is_instance_valid(panel):
        (panel as AssetPanel).fail_item_processing(mode, message)
        (panel as AssetPanel).set_item_synthesis_state(
            GTray.is_character_online(character_uuid),
            GTray.is_character_in_combat(character_uuid),
            false,
        )

func _refresh_item_synthesis_state(character_uuid: int) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if panel is AssetPanel and is_instance_valid(panel):
        (panel as AssetPanel).set_item_synthesis_state(
            GTray.is_character_online(character_uuid),
            GTray.is_character_in_combat(character_uuid),
            GTray.is_item_synthesis_pending(character_uuid),
        )

func _on_asset_pet_exp_item_selected(pet_uuid: int, item_id: int, character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return
    var item_entry = GCfgMgr.item_config.get_by_id(item_id)
    if item_entry == null or not item_entry.is_pet_exp_item():
        return
    if character_record.get_item_bag() == null or int(character_record.get_item_bag().get_item_count_map().get(item_id, 0)) <= 0:
        return

    for pet_record in character_record.get_pet_record_list():
        if pet_record == null or int(pet_record.get_uuid()) != pet_uuid:
            continue
        if GCfgMgr.experience.is_max_level(int(pet_record.get_exp())):
            return
        GTray.use_item(character_uuid, item_id, pet_uuid)
        return

func _on_asset_character_exp_item_selected(item_id: int, character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return
    var item_entry = GCfgMgr.item_config.get_by_id(item_id)
    if item_entry == null or not item_entry.is_character_exp_item():
        return
    if character_record.get_item_bag() == null or int(character_record.get_item_bag().get_item_count_map().get(item_id, 0)) <= 0:
        return
    if GCfgMgr.experience.is_max_level(int(character_record.get_base().get_exp())):
        return
    GTray.use_item(character_uuid, item_id, 0)

func _on_asset_character_reward_item_selected(item_id: int, character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return
    var item_entry = GCfgMgr.item_config.get_by_id(item_id)
    if item_entry == null or not item_entry.is_reward_item():
        return
    if character_record.get_item_bag() == null or int(character_record.get_item_bag().get_item_count_map().get(item_id, 0)) <= 0:
        return
    if GTray.gateway_client != null and GTray.gateway_client.is_item_use_pending(character_uuid):
        return
    GTray.use_item(character_uuid, item_id, 0)

func _on_asset_pet_loyalty_item_selected(pet_uuid: int, item_id: int, character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return
    var item_entry = GCfgMgr.item_config.get_by_id(item_id)
    if item_entry == null or not item_entry.is_pet_loyalty_item():
        return
    if character_record.get_item_bag() == null or int(character_record.get_item_bag().get_item_count_map().get(item_id, 0)) <= 0:
        return

    for pet_record in character_record.get_pet_record_list():
        if pet_record != null and int(pet_record.get_uuid()) == pet_uuid and int(pet_record.get_loyalty()) < AssetPanel.PET_MAX_LOYALTY:
            GTray.use_item(character_uuid, item_id, pet_uuid)
            return

func _on_asset_pet_carry_status_changed(character_uuid: int, _change_list: Array) -> void:
    _schedule_asset_record_refresh(character_uuid)

func _on_asset_pet_warehouse_changed(character_uuid: int, pet_uuid: int, deposited: bool) -> void:
    if deposited:
        if int(selected_carried_asset_key_by_character.get(character_uuid, 0)) == pet_uuid:
            selected_carried_asset_key_by_character[character_uuid] = AssetPanel.CHARACTER_SELECTION_KEY
        selected_warehouse_pet_uuid_by_character[character_uuid] = pet_uuid
    else:
        selected_warehouse_pet_uuid_by_character[character_uuid] = -1

    for raw_character_uuid in asset_panel_by_character_uuid.keys():
        var panel_character_uuid := int(raw_character_uuid)
        if panel_character_uuid != character_uuid and int(selected_warehouse_pet_uuid_by_character.get(panel_character_uuid, 0)) == pet_uuid:
            selected_warehouse_pet_uuid_by_character[panel_character_uuid] = 0
        _schedule_asset_record_refresh(panel_character_uuid)

# 同一权威快照可能同时发布角色、宠物和道具变化, 延迟一轮并按角色合并刷新已创建的面板.
func _on_asset_character_changed(character_uuid: int) -> void:
    if dialog_window != null and dialog_window.visible:
        var selected_character = _character_record_at_slot(selected_character_slot_index)
        if selected_character != null and int(selected_character.get_base().get_uuid()) == character_uuid:
            _update_setting_window_title()
    _schedule_asset_record_refresh(character_uuid)

func _on_asset_character_effective_attribute_changed(character_uuid: int) -> void:
    _schedule_asset_record_refresh(character_uuid)

func _on_asset_character_attribute_add_requested(attribute_type: int, character_uuid: int) -> void:
    GTray.add_character_attribute(character_uuid, attribute_type)
    _refresh_character_attribute_add_state(character_uuid)

func _on_character_attribute_add_completed(character_uuid: int, _attribute_type: int) -> void:
    _refresh_character_attribute_add_state(character_uuid)

func _on_character_attribute_add_failed(character_uuid: int, _message: String) -> void:
    _refresh_character_attribute_add_state(character_uuid)

func _on_character_attribute_add_session_reset() -> void:
    for raw_character_uuid in asset_panel_by_character_uuid.keys():
        _refresh_character_attribute_add_state(int(raw_character_uuid))

func _refresh_character_attribute_add_state(character_uuid: int) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if panel is AssetPanel and is_instance_valid(panel):
        (panel as AssetPanel).set_character_attribute_add_state(
            GTray.can_add_character_attribute(character_uuid),
            GTray.is_character_attribute_add_pending(character_uuid),
        )

func _on_asset_character_attribute_reset_requested(character_attribute: Dictionary, _available_point: int, character_uuid: int) -> void:
    GTray.reset_character_attribute(character_uuid, character_attribute)
    _refresh_character_attribute_reset_state(character_uuid)

func _on_asset_character_equipment_replace_requested(equipment_type: int, equipment_uuid: int, character_uuid: int) -> void:
    GTray.replace_character_equipment(character_uuid, equipment_type, equipment_uuid)

func _on_character_attribute_reset_completed(character_uuid: int) -> void:
    _refresh_character_attribute_reset_state(character_uuid)

func _on_character_attribute_reset_failed(character_uuid: int, _message: String) -> void:
    _refresh_character_attribute_reset_state(character_uuid)

func _on_character_attribute_reset_session_reset() -> void:
    for raw_character_uuid in asset_panel_by_character_uuid.keys():
        _refresh_character_attribute_reset_state(int(raw_character_uuid))

func _refresh_character_attribute_reset_state(character_uuid: int) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if panel is AssetPanel and is_instance_valid(panel):
        (panel as AssetPanel).set_character_attribute_reset_state(
            GTray.can_reset_character_attribute(character_uuid),
            GTray.is_character_attribute_reset_pending(character_uuid),
        )

func _on_asset_record_changed(character_uuid: int, _changed_id_list: Array) -> void:
    _schedule_asset_record_refresh(character_uuid)

func _schedule_asset_record_refresh(character_uuid: int) -> void:
    _refresh_character_asset_balance(character_uuid)
    if dialog_window == null or not dialog_window.visible:
        return
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if not (panel is AssetPanel) or not is_instance_valid(panel):
        return
    asset_record_refresh_character_uuid_set[character_uuid] = true
    if asset_record_refresh_scheduled:
        return
    asset_record_refresh_scheduled = true
    call_deferred("_refresh_asset_after_record_change")

func _refresh_asset_after_record_change() -> void:
    asset_record_refresh_scheduled = false
    var character_uuid_list := asset_record_refresh_character_uuid_set.keys()
    asset_record_refresh_character_uuid_set.clear()
    if dialog_window == null or not dialog_window.visible:
        return
    for raw_character_uuid in character_uuid_list:
        var character_uuid := int(raw_character_uuid)
        var panel = asset_panel_by_character_uuid.get(character_uuid)
        if panel is AssetPanel and is_instance_valid(panel):
            if (panel as AssetPanel).is_item_synthesis_active():
                (panel as AssetPanel).refresh_item_synthesis_character_record(_character_record_by_uuid(character_uuid))
            else:
                _show_embedded_asset_panel(panel as AssetPanel, character_uuid)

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
        child.queue_free()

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
            return "属性%s必须在 0-%d." % [_create_character_elemental_label(key), CREATE_CHARACTER_ELEMENTAL_TOTAL]

    var total := _create_character_elemental_total(elemental)
    if total != CREATE_CHARACTER_ELEMENTAL_TOTAL:
        var remaining := CREATE_CHARACTER_ELEMENTAL_TOTAL - total
        if remaining > 0:
            return "剩余点数需分配完: %d." % remaining
        return "地水火风总和不能超过 %d." % CREATE_CHARACTER_ELEMENTAL_TOTAL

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
    return str(Constants.ELEMENT_LABEL_BY_ENUM.get(int(Constants.ELEMENT_ENUM_BY_KEY.get(key, GPB.AssetElemental.AssetElemental_Unspecified)), key))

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

func _on_character_runtime_changed(character_uuid: int) -> void:
    if dialog_window != null and dialog_window.visible:
        _refresh_character_runtime_content(character_uuid)
        _refresh_asset_map_state(character_uuid)

func _on_character_map_changed(character_uuid: int) -> void:
    if character_uuid > 0:
        _refresh_asset_map_state(character_uuid)
        return
    for raw_character_uuid in asset_panel_by_character_uuid.keys():
        _refresh_asset_map_state(int(raw_character_uuid))

# 战斗开始、战斗结束、运行期开关和队伍关系变化会刷新角色操作区、队伍页及属性按钮可用性.
# 保留已创建的资产面板, 只更新运行态控件, 避免打断道具数量、图鉴选择等正在进行的操作.
func _refresh_character_runtime_content(character_uuid: int) -> void:
    var panel = asset_panel_by_character_uuid.get(character_uuid)
    if not (panel is AssetPanel) or not is_instance_valid(panel):
        return
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        return
    var body := (panel as AssetPanel).get_parent() as VBoxContainer
    if body == null:
        return
    var previous_controls := body.find_child("CharacterControls", false, false) as HBoxContainer
    if previous_controls == null:
        return
    var controls_index := previous_controls.get_index()
    body.remove_child(previous_controls)
    previous_controls.queue_free()
    var current_controls := _add_character_slot_controls(body, character_record)
    body.move_child(current_controls, controls_index)
    (panel as AssetPanel).set_character_attribute_add_state(
        GTray.can_add_character_attribute(character_uuid),
        GTray.is_character_attribute_add_pending(character_uuid),
    )
    (panel as AssetPanel).set_character_attribute_reset_state(
        GTray.can_reset_character_attribute(character_uuid),
        GTray.is_character_attribute_reset_pending(character_uuid),
    )
    _refresh_item_synthesis_state(character_uuid)
    _refresh_asset_team_state(character_uuid)
    _refresh_asset_task_state(character_uuid)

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

func _show_battle_setting_dialog(character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null:
        push_warning("角色战斗设置找不到角色 UUID: %d." % character_uuid)
        return
    battle_setting_character_uuid = character_uuid
    if battle_setting_window == null:
        _build_battle_setting_dialog()

    _clear_battle_setting_content()
    _rebuild_battle_setting_content()
    battle_setting_window.title = "角色战斗设置-%s" % str(character_record.get_base().get_nick())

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
        child.queue_free()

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
    var pet_record = _current_battle_pet_record()
    if pet_record == null:
        return BATTLE_PET_SKILL_EMPTY_OPTIONS.duplicate()

    var options: Array = []
    for skill_id in pet_record.get_skill_id_list():
        var parsed_skill_id := int(skill_id)
        if parsed_skill_id == 0:
            continue

        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(parsed_skill_id)
        var skill_name := skill_entry.show() if skill_entry != null else str(parsed_skill_id)
        options.append("%d. %s" % [parsed_skill_id, skill_name])

    if options.is_empty():
        return BATTLE_PET_SKILL_EMPTY_OPTIONS.duplicate()
    return options

func _current_battle_pet_record():
    if GRecord.account_record == null or battle_setting_character_uuid <= 0:
        return null

    var character_list: Array = GRecord.account_record.get_character_record_list()
    for character_record in character_list:
        if character_record == null or character_record.get_base() == null or int(character_record.get_base().get_uuid()) != battle_setting_character_uuid:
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

# 创建与资产区域一致的深石墨分组面板.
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
    option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_text_theme(option)
    _apply_button_box_theme(option)
    for item_text in options:
        option.add_item(item_text)
    _select_option(option, _section_string(section, key))
    option.item_selected.connect(_on_option_selected.bind(option, section, key))
    return _row([label, option])

func _display_mode_row() -> Control:
    var row := _labeled_option_row(
        "显示",
        GTrayConfig.DISPLAY_MODES,
        "window",
        "display_mode",
        GLOBAL_CONTROL_WIDTH
    )
    row.name = "DisplayModeRow"
    var option := row.get_child(1) as OptionButton
    option.name = "DisplayModeOption"
    return row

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
    slider.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_slider_theme(slider)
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
    slider.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_slider_theme(slider)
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

func _character_quick_encounter_check(character_uuid: int) -> CheckBox:
    var check := CheckBox.new()
    check.text = "快速战斗"
    check.focus_mode = Control.FOCUS_NONE
    check.custom_minimum_size = Vector2(94.0, CONTROL_HEIGHT)
    check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    check.set_pressed_no_signal(GTrayConfig.get_character_quick_encounter(character_uuid))
    _apply_text_theme(check)
    _apply_check_box_theme(check)
    check.toggled.connect(_on_character_quick_encounter_toggled.bind(check, character_uuid))
    return check

func _character_sound_check(character_uuid: int) -> CheckBox:
    var check := CheckBox.new()
    check.text = "声音"
    check.focus_mode = Control.FOCUS_NONE
    check.custom_minimum_size = Vector2(94.0, CONTROL_HEIGHT)
    check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    check.set_pressed_no_signal(GTrayConfig.get_character_sound_enabled(character_uuid))
    _apply_text_theme(check)
    _apply_check_box_theme(check)
    check.toggled.connect(_on_character_sound_toggled.bind(check, character_uuid))
    return check

func _character_server_setting_check(label_text: String, key: String, character_uuid: int, enabled: bool, pending: bool) -> CheckBox:
    var check := CheckBox.new()
    check.text = label_text
    check.focus_mode = Control.FOCUS_NONE
    check.custom_minimum_size = Vector2(58.0, CONTROL_HEIGHT)
    check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    check.set_pressed_no_signal(enabled)
    check.disabled = pending
    _apply_text_theme(check)
    _apply_check_box_theme(check)
    check.toggled.connect(_on_character_server_setting_toggled.bind(check, key, character_uuid))
    return check

func _character_server_setting(character_record) -> Dictionary:
    if character_record == null or character_record.get_base() == null:
        return {"team_enabled": false, "duel_enabled": false}
    return GTray.get_character_setting(int(character_record.get_base().get_uuid()))

func _runtime_check(label_text: String, enabled: bool, disabled: bool, callback: Callable) -> CheckBox:
    var check := CheckBox.new()
    check.text = label_text
    check.focus_mode = Control.FOCUS_NONE
    check.custom_minimum_size = Vector2(94.0, CONTROL_HEIGHT)
    check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    check.set_pressed_no_signal(enabled)
    check.disabled = disabled
    _apply_text_theme(check)
    _apply_check_box_theme(check)
    check.toggled.connect(callback)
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
    edit.add_theme_stylebox_override("focus", _flat_box(INPUT_COLOR, ACCENT_COLOR, 2.0, 1.0))
    edit.add_theme_stylebox_override("read_only", _flat_box(DISABLED_COLOR, BORDER_COLOR, 2.0, 1.0))

func _apply_button_box_theme(button: BaseButton, horizontal_margin: float = 2.0, vertical_margin: float = 1.0) -> void:
    button.add_theme_stylebox_override("normal", _flat_box(INPUT_COLOR, BORDER_COLOR, horizontal_margin, vertical_margin))
    button.add_theme_stylebox_override("hover", _flat_box(INPUT_HOVER_COLOR, ACCENT_COLOR, horizontal_margin, vertical_margin))
    button.add_theme_stylebox_override("pressed", _flat_box(INPUT_PRESSED_COLOR, ACCENT_COLOR, horizontal_margin, vertical_margin))
    button.add_theme_stylebox_override("focus", _flat_box(INPUT_COLOR, ACCENT_COLOR, horizontal_margin, vertical_margin))
    button.add_theme_stylebox_override("disabled", _flat_box(DISABLED_COLOR, BORDER_COLOR, horizontal_margin, vertical_margin))

func _apply_check_box_theme(button: BaseButton) -> void:
    var transparent_style := _transparent_box()
    button.add_theme_stylebox_override("normal", transparent_style)
    button.add_theme_stylebox_override("hover", transparent_style)
    button.add_theme_stylebox_override("pressed", transparent_style)
    button.add_theme_stylebox_override("focus", transparent_style)
    button.add_theme_stylebox_override("disabled", transparent_style)

func _apply_slider_theme(slider: Slider) -> void:
    slider.add_theme_stylebox_override("slider", _flat_box(DISABLED_COLOR, BORDER_COLOR))
    slider.add_theme_stylebox_override("grabber_area", _flat_box(ACCENT_COLOR, ACCENT_COLOR))
    slider.add_theme_stylebox_override("grabber_area_highlight", _flat_box(ACCENT_COLOR, TEXT_COLOR))

func _apply_tab_theme(tabs: TabContainer) -> void:
    # 设置页签和角色标签统一使用深色面板, 选中项以棕金色边框强调, 与内嵌资产标签保持同一层级关系.
    _apply_text_theme(tabs)
    tabs.tab_alignment = TabBar.ALIGNMENT_LEFT
    tabs.add_theme_constant_override("side_margin", 0)
    tabs.add_theme_color_override("font_selected_color", TAB_SELECTED_TEXT_COLOR)
    tabs.add_theme_color_override("font_unselected_color", TEXT_COLOR)
    tabs.add_theme_color_override("font_hovered_color", TEXT_COLOR)
    tabs.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
    tabs.add_theme_color_override("font_outline_color", TEXT_COLOR)
    tabs.add_theme_stylebox_override("tab_selected", _flat_box(TAB_SELECTED_COLOR, ACCENT_COLOR, 6.0, 3.0))
    tabs.add_theme_stylebox_override("tab_unselected", _flat_box(INPUT_COLOR, BORDER_COLOR, 6.0, 3.0))
    tabs.add_theme_stylebox_override("tab_hovered", _flat_box(INPUT_HOVER_COLOR, ACCENT_COLOR, 6.0, 3.0))
    tabs.add_theme_stylebox_override("tab_disabled", _flat_box(DISABLED_COLOR, BORDER_COLOR, 6.0, 3.0))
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
    style.set_corner_radius_all(3)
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
    control.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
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

func _on_character_slot_tab_changed(tab_index: int) -> void:
    if tab_index < 0 or tab_index >= CHARACTER_SLOT_COUNT:
        return

    selected_character_slot_index = tab_index
    GTray.activate_character_slot(tab_index)
    _ensure_character_slot_content(tab_index)
    _update_setting_window_title()

func _on_check_toggled(pressed: bool, section: String, key: String) -> void:
    var section_data := _section(section)
    section_data[key] = pressed
    state[section] = section_data
    if not _save_state():
        return

func _on_character_quick_encounter_toggled(pressed: bool, check: CheckBox, character_uuid: int) -> void:
    if GTrayConfig.set_character_quick_encounter(character_uuid, pressed):
        return
    if check != null:
        check.set_pressed_no_signal(GTrayConfig.get_character_quick_encounter(character_uuid))

func _on_character_sound_toggled(pressed: bool, check: CheckBox, character_uuid: int) -> void:
    if GTrayConfig.set_character_sound_enabled(character_uuid, pressed):
        return
    if check != null:
        check.set_pressed_no_signal(GTrayConfig.get_character_sound_enabled(character_uuid))

func _on_character_server_setting_toggled(pressed: bool, check: CheckBox, key: String, character_uuid: int) -> void:
    var character_record = _character_record_by_uuid(character_uuid)
    if character_record == null or pending_character_setting_by_uuid.has(character_uuid):
        return
    var current := _character_server_setting(character_record)
    check.set_pressed_no_signal(bool(current[key]))
    pending_character_setting_by_uuid[character_uuid] = true
    call_deferred("_reload_dialog_content")
    if key == "team_enabled":
        GTray.set_character_team_enabled(character_uuid, pressed)
    elif key == "duel_enabled":
        GTray.set_character_duel_enabled(character_uuid, pressed)

func _on_character_setting_set_completed(character_uuid: int) -> void:
    pending_character_setting_by_uuid.erase(character_uuid)
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()

func _on_character_setting_set_failed(character_uuid: int, message: String) -> void:
    pending_character_setting_by_uuid.erase(character_uuid)
    push_warning(message)
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()

func _on_character_setting_session_reset() -> void:
    pending_character_setting_by_uuid.clear()
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()

func _on_character_auto_encounter_toggled(pressed: bool, character_uuid: int) -> void:
    print("[DEBUG-auto-encounter] ui toggled character_uuid=%d enabled=%s" % [character_uuid, str(pressed)])
    auto_encounter_changed.emit(character_uuid, pressed)

func _on_character_auto_combat_toggled(pressed: bool, character_uuid: int) -> void:
    auto_combat_changed.emit(character_uuid, pressed)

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

    GMainWindow.main_window.apply_character_window_scale(value)
    if GTrayConfig.is_hidden_display_mode():
        return

    window_controller.set_scale(value)
    assert(GTrayConfig.set_window_position(DisplayServer.window_get_position()), "保存窗口缩放后位置失败, 请检查 tray.yaml.")

# 透明度只影响 ContentRoot 内容, 不改变主窗口透明外壳和调试红边.
# 配置写回成功后再操作真实窗口内容, 避免界面已变化但 tray.yaml 没有记录成功.
func _apply_opacity(value: float) -> void:
    assert(window_controller != null and is_instance_valid(window_controller), "设置窗口缺少有效 WindowController, 无法控制主窗口透明度.")

    GMainWindow.main_window.apply_character_window_opacity(value)
    if GTrayConfig.is_hidden_display_mode():
        return

    window_controller.set_opacity(value)

# 从 setting.login 读取当前登录配置并发起完整联网登录.
# 登录凭据由全局页输入框即时写回 tray.yaml, 这里重新读取以使用刚保存的值.
func _start_configured_login() -> void:
    state = GTrayConfig.get_setting_state()
    var login := _section("login")
    var server_url := str(login["server_url"])
    var email := str(login["email"])
    var password := str(login["password"])

    _ensure_auth_client()
    _set_login_pending(true)
    _set_login_status("登入中...", false)
    auth_client.login_with_email(server_url, email, password)

func _on_auth_succeeded(session: Dictionary) -> void:
    _set_login_pending(false)
    asset_chat_message_list_by_character.clear()
    task_error_message_by_character_uuid.clear()
    GRecord.create_record_with_login_session(session)
    if dialog_window != null and dialog_window.visible:
        _reload_dialog_content()
        _set_login_status("登入成功", false)
    account_login_completed.emit(session)

func _on_auth_failed(message: String) -> void:
    _set_login_pending(false)
    _set_login_status(message, true)
    push_warning(message)

func _on_login_button_pressed() -> void:
    _start_configured_login()

func _on_login_password_visibility_pressed() -> void:
    if login_password_edit == null or not is_instance_valid(login_password_edit):
        return
    login_password_edit.secret = not login_password_edit.secret
    _refresh_login_password_visibility_button()

func _refresh_login_password_visibility_button() -> void:
    if login_password_visibility_button == null or not is_instance_valid(login_password_visibility_button):
        return
    var password_visible := login_password_edit != null and is_instance_valid(login_password_edit) and not login_password_edit.secret
    login_password_visibility_button.set_pressed_no_signal(password_visible)
    login_password_visibility_button.tooltip_text = "隐藏密码" if password_visible else "显示密码"

func _set_login_pending(pending: bool) -> void:
    if login_button != null and is_instance_valid(login_button):
        login_button.disabled = pending
    for edit in [login_server_url_edit, login_email_edit, login_password_edit]:
        if edit != null and is_instance_valid(edit):
            edit.editable = not pending

func _set_login_status(message: String, is_error: bool) -> void:
    if login_status_label == null or not is_instance_valid(login_status_label):
        return
    login_status_label.text = message
    login_status_label.add_theme_color_override("font_color", ERROR_TEXT_COLOR if is_error else TEXT_COLOR)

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
    assert(battle_setting_character_uuid > 0, "角色战斗设置缺少角色 UUID.")
    return GTrayConfig.get_character_battle_setting(battle_setting_character_uuid)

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
    assert(battle_setting_character_uuid > 0, "角色战斗设置缺少角色 UUID.")
    assert(GTrayConfig.set_character_battle_setting_value(battle_setting_character_uuid, key, value), "保存角色战斗设置失败, 请检查 tray.yaml.")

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
