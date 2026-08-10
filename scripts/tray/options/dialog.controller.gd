class_name OptionsDialogController
extends Node

# 选项窗口当前是一个独立 native Window, 不是主窗口里的面板.
# 这样打开设置时不会影响透明主窗口的显示, 也不会改变 ContentRoot 中的业务页面.
# 它由 TrayController 动态创建并复用, 不挂到 main.window.tscn 的静态场景树里.
# 独立 Window 可以保持普通不透明设置界面, 不继承桌宠主窗口的透明度、缩放和鼠标穿透状态.
# 登录凭据和调试边框入口都位于 `设置... -> 全局`, 选项窗口只保留关于页.
const DIALOG_SIZE := Vector2i(360, 220)
const DIALOG_MARGIN := 12
const CONTENT_SPACING := 10
const UI_FONT_SIZE := 14
const PANEL_COLOR := Color(0.86, 0.86, 0.86, 1.0)
const TAB_SELECTED_COLOR := Color(0.10, 0.38, 0.82, 1.0)
const TAB_SELECTED_TEXT_COLOR := Color(1.0, 1.0, 1.0, 1.0)
const BORDER_COLOR := Color(0.56, 0.56, 0.56, 1.0)
const TEXT_COLOR := Color(0.0, 0.0, 0.0, 1.0)
var dialog_window: Window

# 初始化时创建窗口和控件.
# 之后重复打开只需要 show, 不需要重新构建控件树.
func initialize() -> void:
	_build_dialog()

# 显示只包含项目信息的选项窗口.
func show_dialog() -> void:
	if dialog_window == null:
		_build_dialog()

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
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
# 选项窗口当前只包含项目信息页, 用代码构建可以避免为 MVP 维护额外场景文件.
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

# 构建只包含关于页的选项标签页.
func _build_tabs() -> TabContainer:
	var tabs := TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_tab_theme(tabs)

	var about_page := _build_about_content()
	about_page.name = "关于"
	tabs.add_child(about_page)
	return tabs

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
