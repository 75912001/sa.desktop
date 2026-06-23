class_name OptionsDialogController
extends Node

# 选项窗口当前是一个独立 native Window, 不是主窗口里的面板.
# 这样打开设置时不会影响透明主窗口的显示, 也不会改变 ContentRoot 中的业务页面.
# 它由 TrayController 动态创建并复用, 不挂到 main.window.tscn 的静态场景树里.
# 独立 Window 可以保持普通不透明设置界面, 不继承桌宠主窗口的透明度、缩放和鼠标穿透状态.
# 登录和调试边框入口已经迁移到 `设置... -> 主控`, 选项窗口只保留项目信息.
const DIALOG_SIZE := Vector2i(320, 160)
const DIALOG_MARGIN := 16
const CONTENT_SPACING := 10

var dialog_window: Window

# 初始化时创建窗口和控件.
# 之后重复打开只需要 show, 不需要重新构建控件树.
func initialize() -> void:
    _build_dialog()

# 显示选项窗口.
# 每次显示时只重新定位窗口, 内容本身不依赖运行期状态.
func show_dialog() -> void:
    if dialog_window == null:
        _build_dialog()

    var screen := DisplayServer.window_get_current_screen()
    dialog_window.current_screen = screen
    dialog_window.position = _centered_position(DIALOG_SIZE, screen)
    dialog_window.size = DIALOG_SIZE
    dialog_window.min_size = DIALOG_SIZE
    dialog_window.show()
    dialog_window.grab_focus()

# 用代码创建选项窗口内容.
# 这里不依赖 .tscn, 是为了让托盘控制器能按需创建一个轻量选项窗口.
# 选项窗口内容当前只展示项目信息, 用代码构建可以避免为 MVP 维护额外场景文件.
func _build_dialog() -> void:
    if dialog_window != null:
        return

    dialog_window = Window.new()
    dialog_window.name = "OptionsDialogWindow"
    dialog_window.title = "选项"
    dialog_window.visible = false
    dialog_window.force_native = true
    dialog_window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
    dialog_window.size = DIALOG_SIZE
    dialog_window.min_size = DIALOG_SIZE
    dialog_window.always_on_top = true
    dialog_window.unresizable = true
    dialog_window.close_requested.connect(_hide_dialog)
    add_child(dialog_window)

    var root_panel := PanelContainer.new()
    root_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dialog_window.add_child(root_panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", DIALOG_MARGIN)
    margin.add_theme_constant_override("margin_top", DIALOG_MARGIN)
    margin.add_theme_constant_override("margin_right", DIALOG_MARGIN)
    margin.add_theme_constant_override("margin_bottom", DIALOG_MARGIN)
    root_panel.add_child(margin)

    margin.add_child(_build_about_content())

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
