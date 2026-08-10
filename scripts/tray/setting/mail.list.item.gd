class_name MailListItem
extends Button

const PANEL_COLOR := Color("#3D444B")
const HOVER_COLOR := Color("#4A535C")
const SELECTED_COLOR := Color("#614424")
const BORDER_COLOR := Color("#666F78")
const SELECTED_BORDER_COLOR := Color("#E4A23A")
const TEXT_COLOR := Color("#F4F1EA")
const SECONDARY_TEXT_COLOR := Color("#BEC5CB")
const UNREAD_COLOR := Color("#FF4A4A")

var mail_uuid := 0
var _selected := false

@onready var unread_dot: Label = %UnreadDot
@onready var title_label: Label = %MailTitle
@onready var time_label: Label = %MailTime

func _ready() -> void:
    focus_mode = Control.FOCUS_ALL
    _apply_visual_state()

func setup(mail_record, formatted_time: String, selected: bool) -> void:
    mail_uuid = int(mail_record.get_uuid())
    unread_dot.visible = not bool(mail_record.get_is_read())
    title_label.text = str(mail_record.get_title())
    time_label.text = formatted_time
    set_selected(selected)

func set_selected(selected: bool) -> void:
    _selected = selected
    button_pressed = selected
    if is_node_ready():
        _apply_visual_state()

func _apply_visual_state() -> void:
    var normal_color := SELECTED_COLOR if _selected else PANEL_COLOR
    var normal_border := SELECTED_BORDER_COLOR if _selected else BORDER_COLOR
    add_theme_stylebox_override("normal", _style_box(normal_color, normal_border, 2 if _selected else 1))
    add_theme_stylebox_override("hover", _style_box(HOVER_COLOR, SELECTED_BORDER_COLOR, 1))
    add_theme_stylebox_override("pressed", _style_box(SELECTED_COLOR, SELECTED_BORDER_COLOR, 2))
    add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, SELECTED_BORDER_COLOR, 1))
    unread_dot.add_theme_color_override("font_color", UNREAD_COLOR)
    title_label.add_theme_color_override("font_color", TEXT_COLOR)
    time_label.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR)

func _style_box(fill_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill_color
    style.border_color = border_color
    style.set_border_width_all(border_width)
    style.set_corner_radius_all(4)
    style.content_margin_left = 6.0
    style.content_margin_top = 3.0
    style.content_margin_right = 6.0
    style.content_margin_bottom = 3.0
    return style
