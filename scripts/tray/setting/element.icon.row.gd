class_name ElementIconRow
extends HBoxContainer

const ICON_SLOT_SIZE := Vector2(16.0, 16.0)
const ICON_GAP := 2
const ELEMENT_GROUP_GAP := 8
const ELEMENT_LABELS := ["地", "水", "火", "风"]
const ELEMENT_COLORS := [
    Color("#63B84A"),
    Color("#36A9E1"),
    Color("#EF4747"),
    Color("#D7D934"),
]
const ELEMENT_FRAME_IDS := [
    [8704, 8703, 8702],
    [8707, 8706, 8705],
    [8710, 8709, 8708],
    [347513, 347512, 347511],
]
const ICON_SIZE_SMALL := 0
const ICON_SIZE_MEDIUM := 1
const ICON_SIZE_LARGE := 2
const ELEMENTAL_TOTAL := 100

@export var show_values := true

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_PASS
    add_theme_constant_override("separation", ELEMENT_GROUP_GAP if show_values else ICON_GAP)

func set_elemental(earth: int, water: int, fire: int, wind: int, valid: bool = true) -> void:
    _clear()
    if not valid:
        visible = false
        push_error("元素图标所属记录非法, 已隐藏元素显示: %s" % str([earth, water, fire, wind]))
        return

    var values := [earth, water, fire, wind]
    var icon_specs := resolve_icon_specs(values)
    if icon_specs.is_empty():
        visible = false
        push_error("元素图标数据非法, 必须是总和为%d的单属性或双属性: %s" % [ELEMENTAL_TOTAL, str(values)])
        return

    visible = true
    var tooltip_parts: Array[String] = []
    for spec in icon_specs:
        var element_index := int(spec["element_index"])
        var value := int(values[element_index])
        tooltip_parts.append("%s %d" % [ELEMENT_LABELS[element_index], value])
        _add_element(element_index, int(spec["frame_id"]), value)
    tooltip_text = " / ".join(tooltip_parts)

static func resolve_icon_specs(values: Array) -> Array[Dictionary]:
    if values.size() != ELEMENT_LABELS.size():
        return []
    var active_indexes: Array[int] = []
    var total := 0
    for index in values.size():
        var value := int(values[index])
        if value < 0 or value > ELEMENTAL_TOTAL:
            return []
        total += value
        if value > 0:
            active_indexes.append(index)
    if total != ELEMENTAL_TOTAL or active_indexes.size() not in [1, 2]:
        return []

    var specs: Array[Dictionary] = []
    if active_indexes.size() == 1:
        specs.append(_icon_spec(active_indexes[0], ICON_SIZE_LARGE))
        return specs

    var first_index := active_indexes[0]
    var second_index := active_indexes[1]
    var first_value := int(values[first_index])
    var second_value := int(values[second_index])
    if first_value == second_value:
        specs.append(_icon_spec(first_index, ICON_SIZE_MEDIUM))
        specs.append(_icon_spec(second_index, ICON_SIZE_MEDIUM))
        return specs

    specs.append(_icon_spec(first_index, ICON_SIZE_MEDIUM if first_value > second_value else ICON_SIZE_SMALL))
    specs.append(_icon_spec(second_index, ICON_SIZE_MEDIUM if second_value > first_value else ICON_SIZE_SMALL))
    return specs

static func _icon_spec(element_index: int, icon_size: int) -> Dictionary:
    return {
        "element_index": element_index,
        "frame_id": int(ELEMENT_FRAME_IDS[element_index][icon_size]),
    }

func _add_element(element_index: int, frame_id: int, value: int) -> void:
    var icon_slot := CenterContainer.new()
    icon_slot.custom_minimum_size = ICON_SLOT_SIZE
    icon_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var icon := TextureRect.new()
    icon.custom_minimum_size = ICON_SLOT_SIZE
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    icon.texture = GCfgMgr.common_sprite_config.get_static_texture_by_id(frame_id)
    assert(icon.texture != null, "元素图标纹理不存在: frame=%d" % frame_id)
    icon_slot.add_child(icon)

    if not show_values:
        add_child(icon_slot)
        return

    var group := HBoxContainer.new()
    group.mouse_filter = Control.MOUSE_FILTER_IGNORE
    group.add_theme_constant_override("separation", ICON_GAP)
    group.add_child(icon_slot)
    var value_label := Label.new()
    value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    value_label.add_theme_font_size_override("font_size", 12)
    value_label.add_theme_color_override("font_color", ELEMENT_COLORS[element_index])
    value_label.text = str(value)
    group.add_child(value_label)
    add_child(group)

func _clear() -> void:
    tooltip_text = ""
    for child in get_children():
        remove_child(child)
        child.queue_free()
