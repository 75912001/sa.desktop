class_name OptionsDialogController
extends Node

# 选项窗口当前是一个独立 native Window, 不是主窗口里的面板.
# 这样打开设置时不会影响透明主窗口的显示, 也不会改变 ContentRoot 中的业务页面.
# 它由 TrayController 动态创建并复用, 不挂到 main.window.tscn 的静态场景树里.
# 独立 Window 可以保持普通不透明设置界面, 不继承桌宠主窗口的透明度、缩放和鼠标穿透状态.
# 登录凭据编辑入口在 `选项... -> 登入`, 调试边框入口仍在 `设置... -> 主控`.
const DIALOG_SIZE := Vector2i(360, 220)
const DIALOG_MARGIN := 12
const CONTENT_SPACING := 10
const ROW_SPACING := 6
const UI_FONT_SIZE := 14
const CONTROL_HEIGHT := 24
const LOGIN_LABEL_WIDTH := 64.0
const LOGIN_INPUT_WIDTH := 240.0
const LOGIN_BUTTON_WIDTH := 58.0
const LOGIN_STATUS_WIDTH := 180.0
const PASSWORD_VISIBILITY_BUTTON_WIDTH := 28.0
const PANEL_COLOR := Color(0.86, 0.86, 0.86, 1.0)
const INPUT_COLOR := Color(0.98, 0.98, 0.98, 1.0)
const INPUT_PRESSED_COLOR := Color(0.84, 0.84, 0.84, 1.0)
const LINE_EDIT_SELECTION_COLOR := Color(0.10, 0.38, 0.82, 0.35)
const TAB_SELECTED_COLOR := Color(0.10, 0.38, 0.82, 1.0)
const TAB_SELECTED_TEXT_COLOR := Color(1.0, 1.0, 1.0, 1.0)
const BORDER_COLOR := Color(0.56, 0.56, 0.56, 1.0)
const TEXT_COLOR := Color(0.0, 0.0, 0.0, 1.0)
const AuthClientScript := preload("res://scripts/net/auth.client.gd")

signal account_login_completed(session: Dictionary)

var dialog_window: Window
var server_url_edit: LineEdit
var email_edit: LineEdit
var password_edit: LineEdit
var password_visibility_button: Button
var login_button: Button
var login_status_label: Label
var syncing_login_fields := false
var auth_client

# 初始化时创建窗口和控件.
# 之后重复打开只需要 show, 不需要重新构建控件树.
func initialize() -> void:
    _build_dialog()

# 显示选项窗口.
# 每次显示前重新同步登录配置, 让用户手工改 tray.yaml 或设置窗口触发补段后能立即反映到输入框.
func show_dialog() -> void:
    if dialog_window == null:
        _build_dialog()

    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    _refresh_login_fields()
    var screen := DisplayServer.window_get_current_screen()
    dialog_window.current_screen = screen
    dialog_window.position = _centered_position(DIALOG_SIZE, screen)
    dialog_window.size = DIALOG_SIZE
    dialog_window.min_size = DIALOG_SIZE
    dialog_window.max_size = DIALOG_SIZE
    dialog_window.show()
    dialog_window.grab_focus()

# 用代码创建带标签页的选项窗口内容.
# 这里不依赖 .tscn, 是为了让托盘控制器能按需创建一个轻量选项窗口.
# 选项窗口当前包含登录凭据页和项目信息页, 用代码构建可以避免为 MVP 维护额外场景文件.
func _build_dialog() -> void:
    if dialog_window != null:
        return

    dialog_window = Window.new()
    dialog_window.name = "OptionsDialogWindow"
    dialog_window.title = "选项"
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

    var root_panel := PanelContainer.new()
    _apply_panel_style(root_panel, PANEL_COLOR)
    root_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dialog_window.add_child(root_panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", DIALOG_MARGIN)
    margin.add_theme_constant_override("margin_top", DIALOG_MARGIN)
    margin.add_theme_constant_override("margin_right", DIALOG_MARGIN)
    margin.add_theme_constant_override("margin_bottom", DIALOG_MARGIN)
    root_panel.add_child(margin)

    margin.add_child(_build_tabs())

# 构建选项标签页.
# `登入` 必须是第一个子页, 这样打开选项窗口时默认显示地址、邮箱和密码输入入口.
func _build_tabs() -> TabContainer:
    var tabs := TabContainer.new()
    tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _apply_tab_theme(tabs)

    var login_page := _build_login_content()
    login_page.name = "登入"
    tabs.add_child(login_page)

    var about_page := _build_about_content()
    about_page.name = "关于"
    tabs.add_child(about_page)
    return tabs

# 构建登录凭据编辑页.
# 字段仍写入 setting.login, 让选项页手动登入和设置窗口启动自动登入继续复用同一份持久化配置.
func _build_login_content() -> Control:
    var vbox := VBoxContainer.new()
    vbox.add_theme_constant_override("separation", ROW_SPACING)
    vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL

    server_url_edit = _login_line_edit("server_url")
    email_edit = _login_line_edit("email")
    password_edit = _login_line_edit("password", true)

    vbox.add_child(_login_row("地址:", server_url_edit))
    vbox.add_child(_login_row("邮箱:", email_edit))
    vbox.add_child(_login_password_row("密码:", password_edit))
    vbox.add_child(_login_action_row())
    return vbox

func _login_row(label_text: String, edit: LineEdit) -> Control:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", ROW_SPACING)
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    var label := Label.new()
    label.text = label_text
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.custom_minimum_size = Vector2(LOGIN_LABEL_WIDTH, CONTROL_HEIGHT)
    _apply_text_theme(label)
    row.add_child(label)

    row.add_child(edit)
    return row

func _login_password_row(label_text: String, edit: LineEdit) -> Control:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", ROW_SPACING)
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    var label := Label.new()
    label.text = label_text
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.custom_minimum_size = Vector2(LOGIN_LABEL_WIDTH, CONTROL_HEIGHT)
    _apply_text_theme(label)
    row.add_child(label)

    edit.custom_minimum_size = Vector2(
        LOGIN_INPUT_WIDTH - PASSWORD_VISIBILITY_BUTTON_WIDTH - ROW_SPACING,
        CONTROL_HEIGHT
    )
    row.add_child(edit)

    password_visibility_button = Button.new()
    password_visibility_button.text = "👁"
    password_visibility_button.toggle_mode = true
    password_visibility_button.focus_mode = Control.FOCUS_NONE
    password_visibility_button.custom_minimum_size = Vector2(PASSWORD_VISIBILITY_BUTTON_WIDTH, CONTROL_HEIGHT)
    password_visibility_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_text_theme(password_visibility_button)
    _apply_button_box_theme(password_visibility_button)
    password_visibility_button.pressed.connect(_on_password_visibility_pressed)
    row.add_child(password_visibility_button)
    _refresh_password_visibility_button()
    return row

func _login_line_edit(key: String, secret: bool = false) -> LineEdit:
    var edit := LineEdit.new()
    edit.name = "%s_edit" % key
    edit.secret = secret
    edit.caret_blink = true
    edit.caret_force_displayed = false
    edit.custom_minimum_size = Vector2(LOGIN_INPUT_WIDTH, CONTROL_HEIGHT)
    edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
    edit.text_changed.connect(_on_login_text_changed.bind(key))
    edit.focus_entered.connect(_on_login_edit_focus_entered.bind(edit))
    edit.focus_exited.connect(_on_login_edit_focus_exited.bind(edit))
    return edit

func _login_action_row() -> Control:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", ROW_SPACING)
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    var spacer := Control.new()
    spacer.custom_minimum_size = Vector2(LOGIN_LABEL_WIDTH, CONTROL_HEIGHT)
    spacer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    row.add_child(spacer)

    login_button = Button.new()
    login_button.text = "登入"
    login_button.focus_mode = Control.FOCUS_NONE
    login_button.custom_minimum_size = Vector2(LOGIN_BUTTON_WIDTH, CONTROL_HEIGHT)
    login_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _apply_text_theme(login_button)
    _apply_button_box_theme(login_button)
    login_button.pressed.connect(_on_login_button_pressed)
    row.add_child(login_button)

    login_status_label = Label.new()
    login_status_label.custom_minimum_size = Vector2(LOGIN_STATUS_WIDTH, CONTROL_HEIGHT)
    login_status_label.clip_text = true
    login_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    login_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _apply_text_theme(login_status_label)
    row.add_child(login_status_label)
    return row

func _refresh_login_fields() -> void:
    if server_url_edit == null or email_edit == null or password_edit == null:
        return

    var login := _login_state()
    syncing_login_fields = true
    server_url_edit.text = str(login["server_url"])
    email_edit.text = str(login["email"])
    password_edit.text = str(login["password"])
    syncing_login_fields = false
    _set_password_visible(false)

func _login_state() -> Dictionary:
    var setting := GTrayConfig.get_setting_state()
    assert(setting.get("login") is Dictionary, "选项窗口状态缺少 login 分组.")
    return setting["login"] as Dictionary

func _on_login_text_changed(text: String, key: String) -> void:
    if syncing_login_fields:
        return

    var setting := GTrayConfig.get_setting_state()
    assert(setting.get("login") is Dictionary, "选项窗口状态缺少 login 分组.")
    var login := setting["login"] as Dictionary
    login[key] = text
    setting["login"] = login
    assert(GTrayConfig.set_setting_state(setting), "保存选项窗口登录配置失败, 请检查 tray.yaml.")

func _on_login_edit_focus_entered(edit: LineEdit) -> void:
    for login_edit in [server_url_edit, email_edit, password_edit]:
        if login_edit != null and is_instance_valid(login_edit):
            login_edit.caret_force_displayed = login_edit == edit

func _on_login_edit_focus_exited(edit: LineEdit) -> void:
    if edit != null and is_instance_valid(edit):
        edit.caret_force_displayed = false

func _ensure_auth_client() -> void:
    if auth_client != null and is_instance_valid(auth_client):
        return

    auth_client = AuthClientScript.new()
    auth_client.name = "AuthClient"
    add_child(auth_client)
    auth_client.auth_succeeded.connect(_on_auth_succeeded)
    auth_client.auth_failed.connect(_on_auth_failed)

func release_gateway_client():
    if auth_client == null or not is_instance_valid(auth_client):
        return null

    return auth_client.release_gateway_client()

func _on_login_button_pressed() -> void:
    _start_configured_login()

func _on_password_visibility_pressed() -> void:
    if password_edit == null or not is_instance_valid(password_edit):
        return

    _set_password_visible(password_edit.secret)

func _set_password_visible(visible: bool) -> void:
    if password_edit == null or not is_instance_valid(password_edit):
        return

    password_edit.secret = not visible
    _refresh_password_visibility_button()

func _refresh_password_visibility_button() -> void:
    if password_visibility_button == null or not is_instance_valid(password_visibility_button):
        return

    var password_visible := password_edit != null and is_instance_valid(password_edit) and not password_edit.secret
    password_visibility_button.set_pressed_no_signal(password_visible)
    password_visibility_button.tooltip_text = "隐藏密码" if password_visible else "显示密码"

func _start_configured_login() -> void:
    var login := _login_state()
    var server_url := str(login["server_url"])
    var email := str(login["email"])
    var password := str(login["password"])

    _ensure_auth_client()
    _set_login_pending(true)
    _set_login_status("登陆中...", false)
    auth_client.login_with_email(server_url, email, password)

func _on_auth_succeeded(session: Dictionary) -> void:
    _set_login_pending(false)
    GRecord.create_record_with_login_session(session)
    _set_login_status("登陆成功", false)
    account_login_completed.emit(session)

func _on_auth_failed(message: String) -> void:
    _set_login_pending(false)
    _set_login_status(message, true)
    push_warning(message)

func _set_login_pending(pending: bool) -> void:
    if login_button != null and is_instance_valid(login_button):
        login_button.disabled = pending
    if server_url_edit != null and is_instance_valid(server_url_edit):
        server_url_edit.editable = not pending
    if email_edit != null and is_instance_valid(email_edit):
        email_edit.editable = not pending
    if password_edit != null and is_instance_valid(password_edit):
        password_edit.editable = not pending

func _set_login_status(message: String, is_error: bool) -> void:
    if login_status_label == null or not is_instance_valid(login_status_label):
        return

    login_status_label.text = message
    if is_error:
        login_status_label.add_theme_color_override("font_color", Color(0.72, 0.0, 0.0, 1.0))
        return

    login_status_label.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 1.0))

func _apply_tab_theme(tabs: TabContainer) -> void:
    tabs.tab_alignment = TabBar.ALIGNMENT_LEFT
    tabs.add_theme_constant_override("side_margin", 0)
    tabs.add_theme_font_size_override("font_size", UI_FONT_SIZE)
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

# 构建关于内容.
# 项目名从 ProjectSettings 读取, 这样跟 project.godot 中的应用名保持一致.
func _build_about_content() -> Control:
    var vbox := VBoxContainer.new()
    vbox.add_theme_constant_override("separation", CONTENT_SPACING)
    vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL

    var title_label := Label.new()
    title_label.text = str(ProjectSettings.get_setting("application/config/name", "sa.desktop"))
    title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vbox.add_child(title_label)

    var description_label := Label.new()
    description_label.text = "Godot 桌面宠物客户端"
    description_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    vbox.add_child(description_label)

    return vbox

# close_requested 信号会调用这里, 只隐藏窗口, 不销毁节点.
func _hide_dialog() -> void:
    if dialog_window != null:
        dialog_window.hide()

# 根据屏幕可用区域计算选项窗口居中位置.
func _centered_position(size: Vector2i, screen: int) -> Vector2i:
    var screen_position := DisplayServer.screen_get_position(screen)
    var screen_size := DisplayServer.screen_get_size(screen)
    return screen_position + Vector2i(
        int((screen_size.x - size.x) * 0.5),
        int((screen_size.y - size.y) * 0.5)
    )
