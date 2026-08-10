class_name PetStatusListItem
extends Button

signal carry_status_pressed(pet_uuid: int)
signal rename_pressed(pet_uuid: int)

const PANEL_COLOR := Color("#3D444B")
const HOVER_COLOR := Color("#4A535C")
const SELECTED_COLOR := Color("#614424")
const BORDER_COLOR := Color("#666F78")
const SELECTED_BORDER_COLOR := Color("#E4A23A")
const REST_STATUS_COLOR := Color("#FFFFFF")
const BATTLE_STATUS_COLOR := Color("#FF4A4A")
const WAIT_STATUS_COLOR := Color("#45A7FF")
const MOUNT_STATUS_COLOR := Color("#FFD84A")
const TEXT_COLOR := Color("#F4F1EA")
const SECONDARY_TEXT_COLOR := Color("#BEC5CB")
const HP_COLOR := Color("#36A9E1")
const DISABLED_COLOR := Color("#30353A")
const DISABLED_TEXT_COLOR := Color("#737B83")

var pet_uuid := 0
var _selected := false
var _carry_status := GPB.PetCarryStatus.PetCarryStatus_Unknow
var _name_color := TEXT_COLOR
var _hp_color := SECONDARY_TEXT_COLOR

@onready var pet_name_label: Label = %PetNameLabel
@onready var rename_button: Button = %RenameButton
@onready var status_button: Button = %StatusButton
@onready var level_label: Label = %LevelLabel
@onready var hp_label: Label = %HpLabel
@onready var element_icon_row: ElementIconRow = %ElementIconRow

func _ready() -> void:
    focus_mode = Control.FOCUS_ALL
    flat = false
    rename_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    rename_button.pressed.connect(_on_rename_button_pressed)
    status_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    status_button.pressed.connect(_on_status_button_pressed)
    _apply_visual_state()

func setup(data: Dictionary, selected: bool, tooltips_enabled: bool = true) -> void:
    pet_uuid = int(data.get("uuid", 0))
    pet_name_label.text = str(data.get("display_name", "无效宠物档案"))
    rename_button.visible = bool(data.get("rename_visible", false))
    status_button.text = str(data.get("status_label", "错误"))
    status_button.visible = bool(data.get("carry_status_visible", true))
    _setup_summary(data)
    tooltip_text = str(data.get("tooltip", data.get("error", ""))) if tooltips_enabled else ""
    rename_button.tooltip_text = "修改宠物昵称." if tooltips_enabled else ""
    _carry_status = int(data.get("carry_status", GPB.PetCarryStatus.PetCarryStatus_Unknow))
    _name_color = data.get("name_color", TEXT_COLOR)
    _hp_color = data.get("hp_color", SECONDARY_TEXT_COLOR)
    disabled = not bool(data.get("valid", false))
    set_selected(selected)

func set_selected(selected: bool) -> void:
    _selected = selected
    button_pressed = selected
    if is_node_ready():
        _apply_visual_state()

func get_status_button_rect() -> Rect2:
    return Rect2(status_button.global_position, status_button.size)

func _apply_visual_state() -> void:
    var normal_color := SELECTED_COLOR if _selected else PANEL_COLOR
    var normal_border := SELECTED_BORDER_COLOR if _selected else BORDER_COLOR
    add_theme_stylebox_override("normal", _style_box(normal_color, normal_border, 2 if _selected else 1))
    add_theme_stylebox_override("hover", _style_box(HOVER_COLOR, SELECTED_BORDER_COLOR, 1))
    add_theme_stylebox_override("pressed", _style_box(SELECTED_COLOR, SELECTED_BORDER_COLOR, 2))
    add_theme_stylebox_override("focus", _style_box(Color.TRANSPARENT, SELECTED_BORDER_COLOR, 1))
    add_theme_stylebox_override("disabled", _style_box(DISABLED_COLOR, BORDER_COLOR, 1))
    add_theme_color_override("font_color", TEXT_COLOR)
    add_theme_color_override("font_hover_color", TEXT_COLOR)
    add_theme_color_override("font_pressed_color", TEXT_COLOR)
    add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
    pet_name_label.add_theme_color_override("font_color", _name_color if not disabled else DISABLED_TEXT_COLOR)
    level_label.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR if not disabled else DISABLED_TEXT_COLOR)
    hp_label.add_theme_color_override("font_color", _hp_color if not disabled else DISABLED_TEXT_COLOR)
    _apply_status_button_theme()

func _setup_summary(data: Dictionary) -> void:
    var valid := bool(data.get("valid", false))
    level_label.text = "Lv.%d" % int(data.get("level", 0)) if valid else str(data.get("error", "档案错误"))
    hp_label.text = "HP %d" % int(data.get("max_hp", 0))
    hp_label.visible = valid
    element_icon_row.set_elemental(
        int(data.get("earth", 0)),
        int(data.get("water", 0)),
        int(data.get("fire", 0)),
        int(data.get("wind", 0)),
        valid
    )

func _apply_status_button_theme() -> void:
    var status_color := _carry_status_color() if not disabled else DISABLED_TEXT_COLOR
    status_button.disabled = disabled
    status_button.add_theme_stylebox_override("normal", _status_style_box(DISABLED_COLOR, status_color, 1))
    status_button.add_theme_stylebox_override("hover", _status_style_box(HOVER_COLOR, status_color, 1))
    status_button.add_theme_stylebox_override("pressed", _status_style_box(SELECTED_COLOR, status_color, 1))
    status_button.add_theme_stylebox_override("focus", _status_style_box(Color.TRANSPARENT, status_color, 1))
    status_button.add_theme_stylebox_override("disabled", _status_style_box(DISABLED_COLOR, BORDER_COLOR, 1))
    status_button.add_theme_color_override("font_color", status_color)
    status_button.add_theme_color_override("font_hover_color", status_color)
    status_button.add_theme_color_override("font_pressed_color", status_color)
    status_button.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)

func _carry_status_color() -> Color:
    match _carry_status:
        GPB.PetCarryStatus.PetCarryStatus_Rest:
            return REST_STATUS_COLOR
        GPB.PetCarryStatus.PetCarryStatus_Battle:
            return BATTLE_STATUS_COLOR
        GPB.PetCarryStatus.PetCarryStatus_Wait:
            return WAIT_STATUS_COLOR
        GPB.PetCarryStatus.PetCarryStatus_Mount:
            return MOUNT_STATUS_COLOR
        _:
            return DISABLED_TEXT_COLOR

func _on_status_button_pressed() -> void:
    if not disabled and pet_uuid > 0:
        carry_status_pressed.emit(pet_uuid)

func _on_rename_button_pressed() -> void:
    if not disabled and pet_uuid > 0:
        rename_pressed.emit(pet_uuid)

func _status_style_box(fill_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
    var style := _style_box(fill_color, border_color, border_width)
    style.content_margin_left = 5.0
    style.content_margin_top = 2.0
    style.content_margin_right = 5.0
    style.content_margin_bottom = 2.0
    style.corner_radius_top_left = 3
    style.corner_radius_top_right = 3
    style.corner_radius_bottom_right = 3
    style.corner_radius_bottom_left = 3
    return style

func _style_box(fill_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill_color
    style.border_color = border_color
    style.border_width_left = border_width
    style.border_width_top = border_width
    style.border_width_right = border_width
    style.border_width_bottom = border_width
    style.corner_radius_top_left = 4
    style.corner_radius_top_right = 4
    style.corner_radius_bottom_right = 4
    style.corner_radius_bottom_left = 4
    style.content_margin_left = 8.0
    style.content_margin_top = 5.0
    style.content_margin_right = 8.0
    style.content_margin_bottom = 5.0
    return style
