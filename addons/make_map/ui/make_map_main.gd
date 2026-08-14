@tool
class_name MakeMapMain
extends Control

const MARINAS_DAT := "res://assets/map/2000/map.dat"
const MARINAS_NAME := "玛丽娜丝村"
const ENTITY_TYPE_NAMES := {
    "warps": "传送点",
    "npcs": "NPC",
    "interactives": "交互物",
}

var document := MakeMapDocument.new()
var profile := MakeMapResourceProfile.load_or_default()
var catalog := MakeMapResourceCatalog.new()
var importer := MakeMapLegacyImporter.new()
var exporter := MakeMapExporter.new()
var undo_redo := UndoRedo.new()

var canvas: MakeMapCanvas
var document_label: Label
var coordinate_label: Label
var status_label: Label
var zoom_label: Label
var palette_search: LineEdit
var palette_list: ItemList
var preview_texture: TextureRect
var preview_label: Label
var tool_picker: OptionButton
var layer_picker: OptionButton
var brush_spin: SpinBox
var transparent_black_check: CheckButton
var entity_type_picker: OptionButton
var entity_list: ItemList
var entity_name_edit: LineEdit
var entity_x_spin: SpinBox
var entity_y_spin: SpinBox
var entity_extra_edit: CodeEdit
var open_dat_dialog: FileDialog
var open_project_dialog: FileDialog
var save_project_dialog: FileDialog
var export_dialog: FileDialog
var new_map_dialog: ConfirmationDialog
var resource_dialog: ConfirmationDialog
var resource_edits: Dictionary = {}
var autosave_timer: Timer
var _activated := false
var _updating_entity_form := false

func _ready() -> void:
    _build_interface()
    _build_dialogs()
    _connect_document(document)
    canvas.set_catalog(catalog)
    _set_status("点击顶部'地图'主屏后加载玛丽娜丝验证地图.")

func activate_editor() -> void:
    if _activated:
        return
    _activated = true
    var catalog_error := catalog.configure(profile)
    if catalog_error != OK:
        _set_status(catalog.last_error, true)
    _load_marinas_demo()
    canvas.grab_focus()

func shutdown_editor() -> void:
    if autosave_timer != null:
        autosave_timer.stop()
    if undo_redo != null:
        undo_redo.clear_history(false)
        undo_redo.free()
        undo_redo = null

func _build_interface() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 4)
    add_child(root)

    var file_toolbar := HBoxContainer.new()
    root.add_child(file_toolbar)
    _add_button(file_toolbar, "新建", _show_new_map_dialog, "创建空白地图项目")
    _add_button(file_toolbar, "打开 DAT", _show_open_dat_dialog, "导入原版客户端 map/*.dat")
    _add_button(file_toolbar, "打开项目", _show_open_project_dialog, "打开 make.map 项目目录")
    _add_button(file_toolbar, "保存", _save_project, "保存 DAT、实体和通行覆盖层")
    _add_button(file_toolbar, "另存为", _show_save_project_dialog, "选择新的项目目录")
    _add_button(file_toolbar, "导出", _show_export_dialog, "生成原客户端、Godot 客户端及新旧服务端数据")
    _add_button(file_toolbar, "资源配置", _show_resource_dialog, "配置项目外的原版资源和工作区")
    file_toolbar.add_child(VSeparator.new())
    _add_button(file_toolbar, "撤销", _undo, "撤销上一步编辑")
    _add_button(file_toolbar, "重做", _redo, "重做上一步编辑")
    file_toolbar.add_child(VSeparator.new())
    document_label = Label.new()
    document_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    document_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    file_toolbar.add_child(document_label)

    var edit_toolbar := HBoxContainer.new()
    root.add_child(edit_toolbar)
    edit_toolbar.add_child(_label("工具"))
    tool_picker = OptionButton.new()
    tool_picker.add_item("选择", MakeMapCanvas.ToolMode.SELECT)
    tool_picker.add_item("画笔", MakeMapCanvas.ToolMode.PAINT)
    tool_picker.add_item("擦除", MakeMapCanvas.ToolMode.ERASE)
    tool_picker.add_item("取样", MakeMapCanvas.ToolMode.EYEDROPPER)
    tool_picker.item_selected.connect(_on_tool_selected)
    edit_toolbar.add_child(tool_picker)
    edit_toolbar.add_child(_label("编辑层"))
    layer_picker = OptionButton.new()
    layer_picker.add_item("地面", MakeMapDocument.Layer.GROUND)
    layer_picker.add_item("建筑/物件", MakeMapDocument.Layer.OBJECT)
    layer_picker.add_item("行为", MakeMapDocument.Layer.BEHAVIOR)
    layer_picker.add_item("通行覆盖", MakeMapDocument.Layer.WALKABILITY)
    layer_picker.item_selected.connect(_on_layer_selected)
    edit_toolbar.add_child(layer_picker)
    edit_toolbar.add_child(_label("值/图号"))
    brush_spin = SpinBox.new()
    brush_spin.min_value = 0
    brush_spin.max_value = MakeMapDocument.MAX_UINT16
    brush_spin.step = 1
    brush_spin.custom_minimum_size.x = 105
    brush_spin.value_changed.connect(_on_brush_value_changed)
    edit_toolbar.add_child(brush_spin)
    _add_button(edit_toolbar, "居中", _center_canvas, "将当前选择坐标移到画布中央")
    edit_toolbar.add_child(VSeparator.new())
    transparent_black_check = CheckButton.new()
    transparent_black_check.text = "纯黑透明"
    transparent_black_check.button_pressed = true
    transparent_black_check.tooltip_text = "仅改变 make.map 预览, 不覆盖游戏中的背景透明设置"
    transparent_black_check.toggled.connect(_on_transparent_black_toggled)
    edit_toolbar.add_child(transparent_black_check)
    zoom_label = Label.new()
    edit_toolbar.add_child(zoom_label)

    var workspace := HSplitContainer.new()
    workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(workspace)
    workspace.add_child(_build_palette_panel())
    canvas = MakeMapCanvas.new()
    canvas.custom_minimum_size = Vector2(520, 360)
    canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
    canvas.cell_edit_requested.connect(_on_cell_edit_requested)
    canvas.coordinate_selected.connect(_on_coordinate_selected)
    canvas.value_picked.connect(_on_value_picked)
    canvas.view_changed.connect(_on_view_changed)
    workspace.add_child(canvas)
    workspace.add_child(_build_inspector_panel())

    var status_bar := HBoxContainer.new()
    root.add_child(status_bar)
    coordinate_label = Label.new()
    coordinate_label.custom_minimum_size.x = 200
    status_bar.add_child(coordinate_label)
    status_label = Label.new()
    status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    status_bar.add_child(status_label)
    var hint := Label.new()
    hint.text = "左键操作 | 中键平移 | 滚轮缩放 | 右键取样"
    hint.modulate = Color(1, 1, 1, 0.65)
    status_bar.add_child(hint)

    autosave_timer = Timer.new()
    autosave_timer.wait_time = 30.0
    autosave_timer.autostart = true
    autosave_timer.timeout.connect(_autosave)
    add_child(autosave_timer)
    _on_view_changed(canvas.zoom)

func _build_palette_panel() -> Control:
    var panel := VBoxContainer.new()
    panel.custom_minimum_size.x = 245
    panel.add_child(_section_title("地图素材"))
    palette_search = LineEdit.new()
    palette_search.placeholder_text = "筛选图号或帧号"
    palette_search.text_changed.connect(_refresh_palette)
    panel.add_child(palette_search)
    palette_list = ItemList.new()
    palette_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    palette_list.item_selected.connect(_on_palette_item_selected)
    panel.add_child(palette_list)
    preview_texture = TextureRect.new()
    preview_texture.custom_minimum_size = Vector2(220, 150)
    preview_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    preview_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    panel.add_child(preview_texture)
    preview_label = Label.new()
    preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    panel.add_child(preview_label)
    return panel

func _build_inspector_panel() -> Control:
    var panel := VBoxContainer.new()
    panel.custom_minimum_size.x = 315
    panel.add_child(_section_title("显示层"))
    var visibility_grid := GridContainer.new()
    visibility_grid.columns = 2
    panel.add_child(visibility_grid)
    _add_layer_toggle(visibility_grid, "地面", &"ground", true)
    _add_layer_toggle(visibility_grid, "建筑/物件", &"objects", true)
    _add_layer_toggle(visibility_grid, "行为", &"behavior", false)
    _add_layer_toggle(visibility_grid, "通行", &"walkability", false)
    _add_layer_toggle(visibility_grid, "传送", &"warps", true)
    _add_layer_toggle(visibility_grid, "NPC", &"npcs", true)
    _add_layer_toggle(visibility_grid, "交互物", &"interactives", true)
    _add_layer_toggle(visibility_grid, "网格", &"grid", false)

    panel.add_child(HSeparator.new())
    panel.add_child(_section_title("实体"))
    entity_type_picker = OptionButton.new()
    entity_type_picker.add_item("传送点")
    entity_type_picker.set_item_metadata(0, "warps")
    entity_type_picker.add_item("NPC")
    entity_type_picker.set_item_metadata(1, "npcs")
    entity_type_picker.add_item("交互物")
    entity_type_picker.set_item_metadata(2, "interactives")
    entity_type_picker.item_selected.connect(_on_entity_type_selected)
    panel.add_child(entity_type_picker)
    entity_list = ItemList.new()
    entity_list.custom_minimum_size.y = 125
    entity_list.item_selected.connect(_on_entity_selected)
    panel.add_child(entity_list)
    var entity_buttons := HBoxContainer.new()
    panel.add_child(entity_buttons)
    _add_button(entity_buttons, "增加", _add_entity, "在当前选择坐标增加实体")
    _add_button(entity_buttons, "应用修改", _update_entity, "保存当前实体表单")
    _add_button(entity_buttons, "删除", _delete_entity, "删除当前实体")

    var form := GridContainer.new()
    form.columns = 2
    panel.add_child(form)
    form.add_child(_label("名称"))
    entity_name_edit = LineEdit.new()
    form.add_child(entity_name_edit)
    form.add_child(_label("X"))
    entity_x_spin = SpinBox.new()
    entity_x_spin.max_value = 65535
    form.add_child(entity_x_spin)
    form.add_child(_label("Y"))
    entity_y_spin = SpinBox.new()
    entity_y_spin.max_value = 65535
    form.add_child(entity_y_spin)
    panel.add_child(_label("附加属性(JSON 对象)"))
    entity_extra_edit = CodeEdit.new()
    entity_extra_edit.custom_minimum_size.y = 170
    entity_extra_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_child(entity_extra_edit)
    return panel

func _build_dialogs() -> void:
    open_dat_dialog = _make_file_dialog("打开原版客户端 DAT", FileDialog.FILE_MODE_OPEN_FILE)
    open_dat_dialog.filters = PackedStringArray(["*.dat ; 石器客户端地图"])
    open_dat_dialog.file_selected.connect(_open_client_dat)
    open_project_dialog = _make_file_dialog("打开 make.map 项目目录", FileDialog.FILE_MODE_OPEN_DIR)
    open_project_dialog.dir_selected.connect(_open_project)
    save_project_dialog = _make_file_dialog("选择地图项目目录", FileDialog.FILE_MODE_OPEN_DIR)
    save_project_dialog.dir_selected.connect(_save_project_as)
    export_dialog = _make_file_dialog("选择导出父目录", FileDialog.FILE_MODE_OPEN_DIR)
    export_dialog.dir_selected.connect(_export_to_parent)
    _build_new_map_dialog()
    _build_resource_dialog()

func _build_new_map_dialog() -> void:
    new_map_dialog = ConfirmationDialog.new()
    new_map_dialog.title = "新建地图"
    new_map_dialog.min_size = Vector2i(460, 280)
    var form := GridContainer.new()
    form.columns = 2
    new_map_dialog.add_child(form)
    var defaults := [
        ["地图 ID", "map_id", 3000, 1, 65535],
        ["宽度", "width", 64, 1, 4096],
        ["高度", "height", 64, 1, 4096],
        ["默认地面图号", "ground", 100, 0, 65535],
    ]
    for definition in defaults:
        form.add_child(_label(definition[0]))
        var spin := SpinBox.new()
        spin.name = definition[1]
        spin.value = definition[2]
        spin.min_value = definition[3]
        spin.max_value = definition[4]
        form.add_child(spin)
    form.add_child(_label("地图名称"))
    var name_edit := LineEdit.new()
    name_edit.name = "display_name"
    name_edit.text = "新地图"
    form.add_child(name_edit)
    new_map_dialog.confirmed.connect(_create_new_map)
    add_child(new_map_dialog)

func _build_resource_dialog() -> void:
    resource_dialog = ConfirmationDialog.new()
    resource_dialog.title = "make.map 外部资源配置"
    resource_dialog.min_size = Vector2i(900, 620)
    var scroll := ScrollContainer.new()
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resource_dialog.add_child(scroll)
    var form := GridContainer.new()
    form.columns = 2
    form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(form)
    var definitions := [
        ["地面/建筑素材", "ground_resource_root"],
        ["NPC 素材", "npc_resource_root"],
        ["ADRN", "adrn_path"],
        ["offset.yaml", "offset_path"],
        ["mapset.txt", "mapset_path"],
        ["mapwarp.txt", "mapwarp_path"],
        ["旧服务端地图根目录", "legacy_map_root"],
        ["旧服务端 NPC 根目录", "legacy_npc_root"],
        ["角色 sprite 配置", "character_sprite_path"],
        ["角色图集目录", "character_atlas_root"],
        ["地图工作区", "workspace_root"],
    ]
    for definition in definitions:
        form.add_child(_label(definition[0]))
        var edit := LineEdit.new()
        edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        resource_edits[definition[1]] = edit
        form.add_child(edit)
    resource_dialog.confirmed.connect(_save_resource_profile)
    add_child(resource_dialog)

func _load_marinas_demo() -> void:
    if not FileAccess.file_exists(MARINAS_DAT):
        _set_status("未找到玛丽娜丝地图包, 请点击'打开 DAT'.", true)
        return
    var error := document.load_client_dat(MARINAS_DAT, 2000, MARINAS_NAME)
    if error != OK:
        _set_status(document.last_error, true)
        return
    _import_legacy_data(false)
    document.mark_clean()
    _after_document_loaded("已加载玛丽娜丝村验证地图")

func _open_client_dat(path: String) -> void:
    var inferred_id := int(path.get_file().get_basename()) if path.get_file().get_basename().is_valid_int() else 1
    var error := document.load_client_dat(path, inferred_id, str(inferred_id))
    if error != OK:
        _set_status(document.last_error, true)
        return
    _import_legacy_data(false)
    document.mark_clean()
    _after_document_loaded("已导入客户端 DAT")

func _open_project(path: String) -> void:
    var error := document.load_project(path)
    if error != OK:
        _set_status(document.last_error, true)
        return
    _after_document_loaded("已打开地图项目")

func _after_document_loaded(message: String) -> void:
    undo_redo.clear_history()
    _prepare_npc_graphics()
    canvas.set_document(document)
    _refresh_palette("")
    _refresh_entity_list()
    _on_coordinate_selected(canvas.selected_coordinate)
    _refresh_document_label()
    _set_status("%s: %d %s, %dx%d" % [message, document.map_id, document.display_name, document.width, document.height])

func _import_legacy_data(mark_dirty: bool) -> void:
    var npc_path := profile.legacy_npc_root.path_join("genout/%dnpc_m.create" % document.map_id)
    if not FileAccess.file_exists(npc_path):
        npc_path = ""
    var legacy_map_path := _find_file_named(profile.legacy_map_root, str(document.map_id))
    var mapwarp_path := profile.mapwarp_path if FileAccess.file_exists(profile.mapwarp_path) else ""
    var imported := importer.import_bundle(document.map_id, document.width, document.height, mapwarp_path, npc_path, legacy_map_path)
    if imported.is_empty():
        _set_status(importer.last_error, true)
        return
    document.replace_entities(imported.get("entities", {}), mark_dirty)
    document.legacy_name_bytes = _array_to_bytes(imported.get("legacy_name_bytes", []))
    document.source_server_map_path = str(imported.get("source_server_map_path", ""))
    var legacy_display_name := str(imported.get("legacy_display_name", ""))
    if document.display_name == str(document.map_id) and not legacy_display_name.is_empty():
        document.display_name = legacy_display_name

func _save_project() -> void:
    var target := document.project_dir
    if target.is_empty():
        target = profile.workspace_root.path_join("projects/%d" % document.map_id)
    var error := document.save_project(target)
    if error != OK:
        _set_status(document.last_error, true)
        return
    _refresh_document_label()
    _set_status("地图项目已保存: %s" % target)

func _save_project_as(path: String) -> void:
    var target := path
    if path.get_file() != str(document.map_id):
        target = path.path_join(str(document.map_id))
    var error := document.save_project(target)
    if error != OK:
        _set_status(document.last_error, true)
        return
    _refresh_document_label()
    _set_status("地图项目已另存为: %s" % target)

func _export_to_parent(parent: String) -> void:
    if not document.is_valid():
        _set_status("没有可导出的地图.", true)
        return
    var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-")
    var target := parent.path_join("%d.%s" % [document.map_id, stamp])
    _set_status("正在生成客户端和服务端地图数据, 请等待...")
    await get_tree().process_frame
    var error := exporter.export_all(document, catalog, target, true)
    if error != OK:
        _set_status(exporter.last_error, true)
        return
    var suffix := ""
    if not exporter.warnings.is_empty():
        suffix = " | 警告: " + " ".join(exporter.warnings)
    _set_status("导出完成: %s%s" % [target, suffix])

func _create_new_map() -> void:
    var form := new_map_dialog.get_child(0) as GridContainer
    var error := document.create_empty(
        int((form.get_node("map_id") as SpinBox).value),
        (form.get_node("display_name") as LineEdit).text,
        int((form.get_node("width") as SpinBox).value),
        int((form.get_node("height") as SpinBox).value),
        int((form.get_node("ground") as SpinBox).value)
    )
    if error != OK:
        _set_status(document.last_error, true)
        return
    _after_document_loaded("已创建空白地图")

func _show_new_map_dialog() -> void:
    new_map_dialog.popup_centered()

func _show_open_dat_dialog() -> void:
    open_dat_dialog.popup_centered_ratio(0.8)

func _show_open_project_dialog() -> void:
    open_project_dialog.popup_centered_ratio(0.8)

func _show_save_project_dialog() -> void:
    save_project_dialog.current_dir = profile.workspace_root
    save_project_dialog.popup_centered_ratio(0.8)

func _show_export_dialog() -> void:
    export_dialog.current_dir = profile.workspace_root.path_join("exports")
    export_dialog.popup_centered_ratio(0.8)

func _show_resource_dialog() -> void:
    var values := profile.to_dictionary()
    for key in resource_edits:
        (resource_edits[key] as LineEdit).text = str(values.get(key, ""))
    resource_dialog.popup_centered()

func _save_resource_profile() -> void:
    var values := {}
    for key in resource_edits:
        values[key] = (resource_edits[key] as LineEdit).text.strip_edges()
    profile.apply_dictionary(values)
    var error := profile.save()
    if error != OK:
        _set_status("无法保存资源配置: error=%d" % error, true)
        return
    error = catalog.configure(profile)
    if error != OK:
        _set_status(catalog.last_error, true)
        return
    var validation_errors := profile.validate()
    canvas.queue_redraw()
    _refresh_palette(palette_search.text)
    if validation_errors.is_empty():
        _set_status("外部资源配置已保存并重新加载.")
    else:
        _set_status("核心资源已加载, 但仍有配置缺项: " + " | ".join(validation_errors), true)

func _on_cell_edit_requested(layer: int, coordinate: Vector2i, value: int) -> void:
    var old_value := document.get_cell_value(layer, coordinate)
    if old_value == value:
        return
    undo_redo.create_action("编辑地图格 %d,%d" % [coordinate.x, coordinate.y])
    undo_redo.add_do_method(document.set_cell_value.bind(layer, coordinate, value))
    undo_redo.add_undo_method(document.set_cell_value.bind(layer, coordinate, old_value))
    undo_redo.commit_action()
    _on_coordinate_selected(coordinate)

func _on_coordinate_selected(coordinate: Vector2i) -> void:
    coordinate_label.text = "坐标: %d,%d" % [coordinate.x, coordinate.y]
    if not _updating_entity_form:
        entity_x_spin.value = coordinate.x
        entity_y_spin.value = coordinate.y

func _on_value_picked(value: int) -> void:
    brush_spin.value = value
    _set_status("已从地图取样: %d" % value)

func _on_tool_selected(index: int) -> void:
    canvas.tool_mode = tool_picker.get_item_id(index)

func _on_layer_selected(index: int) -> void:
    canvas.edit_layer = layer_picker.get_item_id(index)
    var value := document.get_cell_value(canvas.edit_layer, canvas.selected_coordinate)
    if value >= 0:
        brush_spin.value = value
    if canvas.edit_layer == MakeMapDocument.Layer.WALKABILITY:
        brush_spin.tooltip_text = "0=阻挡, 1=可行走, 255=继承 mapset"
    else:
        brush_spin.tooltip_text = "地面/物件为原版图号, 行为为 uint16"

func _on_brush_value_changed(value: float) -> void:
    canvas.brush_value = int(value)

func _on_transparent_black_toggled(enabled: bool) -> void:
    catalog.set_transparent_black(enabled)
    _prepare_npc_graphics()
    _refresh_preview(int(brush_spin.value))
    _set_status("make.map 纯黑透明预览: %s" % ("开启" if enabled else "关闭"))

func _on_view_changed(value: float) -> void:
    zoom_label.text = "缩放 %d%%" % roundi(value * 100.0)

func _center_canvas() -> void:
    canvas.center_on(canvas.selected_coordinate)

func _refresh_palette(filter_text := "") -> void:
    if palette_list == null:
        return
    palette_list.clear()
    var normalized_filter := filter_text.strip_edges()
    var image_numbers: Array[int] = []
    if document.is_valid():
        for value in document.unique_image_numbers():
            image_numbers.append(value)
    if normalized_filter.is_valid_int():
        var exact := int(normalized_filter)
        if catalog.image_metadata.has(exact) and exact not in image_numbers:
            image_numbers.append(exact)
            image_numbers.sort()
    var shown := 0
    for image_number in image_numbers:
        var frame_id := catalog.get_frame_id(image_number)
        var text := "图号 %d | 帧 %d" % [image_number, frame_id]
        if not normalized_filter.is_empty() and normalized_filter not in text:
            continue
        var item_index := palette_list.add_item(text)
        palette_list.set_item_metadata(item_index, image_number)
        shown += 1
        if shown >= 2500:
            break

func _on_palette_item_selected(index: int) -> void:
    var image_number := int(palette_list.get_item_metadata(index))
    brush_spin.value = image_number
    canvas.brush_value = image_number
    _refresh_preview(image_number)

func _refresh_preview(image_number: int) -> void:
    var frame := catalog.get_frame(image_number)
    if frame.is_empty():
        preview_texture.texture = null
        preview_label.text = "图号 %d 没有可用素材." % image_number
        return
    preview_texture.texture = frame["texture"] as Texture2D
    preview_label.text = "图号 %d\n帧 %d\n偏移 %s\n%s" % [
        image_number,
        int(frame["frame_id"]),
        str(frame["offset"]),
        str(frame["path"]),
    ]

func _on_entity_type_selected(_index: int) -> void:
    _refresh_entity_list()

func _refresh_entity_list(select_entity_id := 0) -> void:
    if entity_list == null:
        return
    entity_list.clear()
    var entity_type := _current_entity_type()
    var selected_index := -1
    for raw_entity in document.get_entities(entity_type):
        if raw_entity is not Dictionary:
            continue
        var entity := raw_entity as Dictionary
        var entity_id := int(entity.get("id", 0))
        var item_index := entity_list.add_item("#%d %s (%d,%d)" % [
            entity_id,
            str(entity.get("name", ENTITY_TYPE_NAMES[String(entity_type)])),
            int(entity.get("x", 0)),
            int(entity.get("y", 0)),
        ])
        entity_list.set_item_metadata(item_index, entity_id)
        if entity_id == select_entity_id:
            selected_index = item_index
    if selected_index >= 0:
        entity_list.select(selected_index)
        _on_entity_selected(selected_index)
    elif entity_list.item_count > 0:
        entity_list.select(0)
        _on_entity_selected(0)
    else:
        _clear_entity_form()

func _on_entity_selected(index: int) -> void:
    var entity_id := int(entity_list.get_item_metadata(index))
    var entity := _find_entity(_current_entity_type(), entity_id)
    if entity.is_empty():
        return
    _updating_entity_form = true
    entity_name_edit.text = str(entity.get("name", ""))
    entity_x_spin.value = int(entity.get("x", 0))
    entity_y_spin.value = int(entity.get("y", 0))
    var extras := entity.duplicate(true)
    extras.erase("id")
    extras.erase("name")
    extras.erase("x")
    extras.erase("y")
    entity_extra_edit.text = JSON.stringify(extras, "  ", false)
    _updating_entity_form = false
    var coordinate := Vector2i(int(entity.get("x", 0)), int(entity.get("y", 0)))
    canvas.selected_coordinate = coordinate
    canvas.queue_redraw()
    coordinate_label.text = "坐标: %d,%d" % [coordinate.x, coordinate.y]

func _add_entity() -> void:
    var entity_type := _current_entity_type()
    var entity := _entity_from_form()
    if entity.is_empty():
        return
    entity["id"] = _next_available_entity_id()
    if entity_name_edit.text.strip_edges().is_empty():
        entity["name"] = ENTITY_TYPE_NAMES[String(entity_type)]
    var after := document.entities.duplicate(true)
    (after[String(entity_type)] as Array).append(entity)
    _commit_entity_snapshot(after, "增加%s" % ENTITY_TYPE_NAMES[String(entity_type)], int(entity["id"]))

func _update_entity() -> void:
    var selected := entity_list.get_selected_items()
    if selected.is_empty():
        _set_status("请先选择要修改的实体.", true)
        return
    var entity_type := _current_entity_type()
    var entity_id := int(entity_list.get_item_metadata(selected[0]))
    var replacement := _entity_from_form()
    if replacement.is_empty():
        return
    replacement["id"] = entity_id
    var after := document.entities.duplicate(true)
    var entity_array := after[String(entity_type)] as Array
    for entity_index in range(entity_array.size()):
        if int((entity_array[entity_index] as Dictionary).get("id", 0)) == entity_id:
            entity_array[entity_index] = replacement
            _commit_entity_snapshot(after, "修改%s" % ENTITY_TYPE_NAMES[String(entity_type)], entity_id)
            return

func _delete_entity() -> void:
    var selected := entity_list.get_selected_items()
    if selected.is_empty():
        _set_status("请先选择要删除的实体.", true)
        return
    var entity_type := _current_entity_type()
    var entity_id := int(entity_list.get_item_metadata(selected[0]))
    var after := document.entities.duplicate(true)
    var entity_array := after[String(entity_type)] as Array
    for entity_index in range(entity_array.size()):
        if int((entity_array[entity_index] as Dictionary).get("id", 0)) == entity_id:
            entity_array.remove_at(entity_index)
            _commit_entity_snapshot(after, "删除%s" % ENTITY_TYPE_NAMES[String(entity_type)])
            return

func _entity_from_form() -> Dictionary:
    var coordinate := Vector2i(int(entity_x_spin.value), int(entity_y_spin.value))
    if not document.is_valid_coordinate(coordinate):
        _set_status("实体坐标越界: %s" % coordinate, true)
        return {}
    var extras = JSON.parse_string(entity_extra_edit.text) if not entity_extra_edit.text.strip_edges().is_empty() else {}
    if extras is not Dictionary:
        _set_status("附加属性必须是有效 JSON 对象.", true)
        return {}
    var entity := (extras as Dictionary).duplicate(true)
    entity["name"] = entity_name_edit.text.strip_edges()
    entity["x"] = coordinate.x
    entity["y"] = coordinate.y
    return entity

func _commit_entity_snapshot(after: Dictionary, action_name: String, select_entity_id := 0) -> void:
    var before := document.entities.duplicate(true)
    undo_redo.create_action(action_name)
    undo_redo.add_do_method(document.replace_entities.bind(after, true))
    undo_redo.add_undo_method(document.replace_entities.bind(before, true))
    undo_redo.commit_action()
    _refresh_entity_list(select_entity_id)

func _current_entity_type() -> StringName:
    return StringName(str(entity_type_picker.get_item_metadata(entity_type_picker.selected)))

func _find_entity(entity_type: StringName, entity_id: int) -> Dictionary:
    for raw_entity in document.get_entities(entity_type):
        if raw_entity is Dictionary and int(raw_entity.get("id", 0)) == entity_id:
            return (raw_entity as Dictionary).duplicate(true)
    return {}

func _next_available_entity_id() -> int:
    var maximum_id := 0
    for entity_type in MakeMapDocument.ENTITY_TYPES:
        for raw_entity in document.get_entities(entity_type):
            if raw_entity is Dictionary:
                maximum_id = maxi(maximum_id, int(raw_entity.get("id", 0)))
    return maximum_id + 1

func _clear_entity_form() -> void:
    entity_name_edit.text = ""
    entity_x_spin.value = canvas.selected_coordinate.x if canvas != null else 0
    entity_y_spin.value = canvas.selected_coordinate.y if canvas != null else 0
    entity_extra_edit.text = JSON.stringify(_default_entity_extras(_current_entity_type()), "  ", false)

func _default_entity_extras(entity_type: StringName) -> Dictionary:
    match entity_type:
        &"warps":
            return {"command": "NONE", "condition": "NULL", "target_map_id": 0, "target_x": 0, "target_y": 0, "extra": "NULL"}
        &"npcs":
            return {"graphic_name": 0, "direction": 0, "enemy": ""}
        &"interactives":
            return {"kind": "script", "handler": "", "arguments": {}}
    return {}

func _undo() -> void:
    if undo_redo.has_undo():
        undo_redo.undo()
        _refresh_entity_list()
        _set_status("已撤销.")

func _redo() -> void:
    if undo_redo.has_redo():
        undo_redo.redo()
        _refresh_entity_list()
        _set_status("已重做.")

func _autosave() -> void:
    if not document.is_valid() or not document.is_dirty() or profile.workspace_root.is_empty():
        return
    var target := profile.workspace_root.path_join("autosave/%d" % document.map_id)
    var error := document.save_project(target, false)
    if error != OK:
        _set_status("自动保存失败: %s" % document.last_error, true)

func _prepare_npc_graphics() -> void:
    var graphic_names := PackedInt32Array()
    var unique := {}
    for raw_npc in document.get_entities(&"npcs"):
        if raw_npc is not Dictionary:
            continue
        var graphic_name := int(raw_npc.get("graphic_name", 0))
        if graphic_name > 0 and not unique.has(graphic_name):
            unique[graphic_name] = true
            graphic_names.append(graphic_name)
    catalog.prepare_npc_graphics(graphic_names)

func _on_document_changed() -> void:
    _refresh_document_label()
    canvas.queue_redraw()

func _on_document_dirty_changed(_dirty: bool) -> void:
    _refresh_document_label()

func _connect_document(new_document: MakeMapDocument) -> void:
    document = new_document
    if not document.changed.is_connected(_on_document_changed):
        document.changed.connect(_on_document_changed)
    if not document.dirty_changed.is_connected(_on_document_dirty_changed):
        document.dirty_changed.connect(_on_document_dirty_changed)

func _refresh_document_label() -> void:
    if not document.is_valid():
        document_label.text = "未加载地图"
        return
    var dirty_marker := " *" if document.is_dirty() else ""
    document_label.text = "%d %s | %dx%d%s" % [document.map_id, document.display_name, document.width, document.height, dirty_marker]

func _set_status(message: String, is_error := false) -> void:
    status_label.text = message
    status_label.modulate = Color("ff6b78") if is_error else Color("a8e6b0")

func _find_file_named(root_path: String, file_name: String) -> String:
    var directory := DirAccess.open(root_path)
    if directory == null:
        return ""
    directory.list_dir_begin()
    var entry := directory.get_next()
    while not entry.is_empty():
        if entry != "." and entry != "..":
            var path := root_path.path_join(entry)
            if directory.current_is_dir():
                var nested := _find_file_named(path, file_name)
                if not nested.is_empty():
                    directory.list_dir_end()
                    return nested
            elif entry == file_name:
                directory.list_dir_end()
                return path
        entry = directory.get_next()
    directory.list_dir_end()
    return ""

func _array_to_bytes(raw_value) -> PackedByteArray:
    var result := PackedByteArray()
    if raw_value is Array:
        for value in raw_value as Array:
            result.append(clampi(int(value), 0, 255))
    return result

func _make_file_dialog(title_text: String, mode: FileDialog.FileMode) -> FileDialog:
    var dialog := FileDialog.new()
    dialog.title = title_text
    dialog.access = FileDialog.ACCESS_FILESYSTEM
    dialog.file_mode = mode
    dialog.use_native_dialog = true
    add_child(dialog)
    return dialog

func _add_button(parent: Control, text_value: String, callback: Callable, tooltip := "") -> Button:
    var button := Button.new()
    button.text = text_value
    button.tooltip_text = tooltip
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _add_layer_toggle(parent: Control, text_value: String, layer_name: StringName, enabled: bool) -> void:
    var toggle := CheckButton.new()
    toggle.text = text_value
    toggle.button_pressed = enabled
    toggle.toggled.connect(func(value: bool) -> void: canvas.set_layer_visibility(layer_name, value))
    parent.add_child(toggle)

func _label(text_value: String) -> Label:
    var result := Label.new()
    result.text = text_value
    return result

func _section_title(text_value: String) -> Label:
    var result := _label(text_value)
    result.add_theme_font_size_override("font_size", 16)
    return result
