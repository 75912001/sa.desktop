@tool
class_name MakeTaskReferencePicker
extends Button

signal value_changed(value: int)

var value := 0
var entries: Array[Dictionary] = []
var search_edit: LineEdit
var result_list: ItemList
var dialog: ConfirmationDialog
var _caption := ""

func _ready() -> void:
    alignment = HORIZONTAL_ALIGNMENT_LEFT
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    clip_text = true
    custom_minimum_size.y = 34
    pressed.connect(_open)
    dialog = ConfirmationDialog.new()
    dialog.ok_button_text = "选择"
    dialog.cancel_button_text = "取消"
    dialog.confirmed.connect(_accept)
    var theme_owner: Control = self
    while theme_owner != null and theme_owner.theme == null:
        theme_owner = theme_owner.get_parent_control()
    if theme_owner != null:
        dialog.theme = theme_owner.theme
    add_child(dialog)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 10)
    dialog.add_child(content)
    search_edit = LineEdit.new()
    search_edit.placeholder_text = "输入名称或 ID 搜索"
    search_edit.clear_button_enabled = true
    search_edit.text_changed.connect(func(_text: String) -> void: _rebuild_results())
    content.add_child(search_edit)
    result_list = ItemList.new()
    result_list.custom_minimum_size = Vector2(480, 310)
    result_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    result_list.item_selected.connect(func(_index: int) -> void: dialog.get_ok_button().disabled = false)
    result_list.item_activated.connect(func(_index: int) -> void:
        _accept()
        dialog.hide()
    )
    content.add_child(result_list)

func configure(caption: String, options: Array[Dictionary], selected_value: int) -> void:
    _caption = caption
    entries = options
    set_value(selected_value)

# 未找到引用时保留原 ID 并明确标红, 不把它静默换成列表第一项.
func set_value(selected_value: int) -> void:
    value = selected_value
    text = "请选择%s..." % _caption if value == 0 else "引用不存在 · %d" % value
    _set_text_color(Color("4B3828") if value == 0 else Color("B85F43"))
    for entry in entries:
        if int(entry["id"]) == value:
            text = str(entry["name"]) + ("   ·   %d" % value if value > 0 else "")
            _set_text_color(Color("4B3828"))
            break
    tooltip_text = text + "\n点击按名称或 ID 搜索"

func _set_text_color(color: Color) -> void:
    for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        add_theme_color_override(color_name, color)

func _open() -> void:
    dialog.title = "选择" + _caption
    search_edit.text = ""
    _rebuild_results()
    dialog.popup_centered(Vector2i(540, 430))
    search_edit.grab_focus()

func _rebuild_results() -> void:
    result_list.clear()
    var query := search_edit.text.strip_edges().to_lower()
    for entry in entries:
        var label := str(entry["name"]) + ("   ·   %d" % int(entry["id"]) if int(entry["id"]) > 0 else "")
        if not query.is_empty() and not label.to_lower().contains(query):
            continue
        var index := result_list.add_item(label)
        result_list.set_item_metadata(index, int(entry["id"]))
        if int(entry["id"]) == value:
            result_list.select(index)
    dialog.get_ok_button().disabled = result_list.get_selected_items().is_empty()

func _accept() -> void:
    var selected := result_list.get_selected_items()
    if selected.is_empty():
        return
    set_value(int(result_list.get_item_metadata(selected[0])))
    value_changed.emit(value)
