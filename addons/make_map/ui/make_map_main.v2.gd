@tool
class_name MakeMapMainV2
extends Control

const SETTINGS_PATH := "user://make_map_v2.settings.json"
const DEFAULT_MAP_ID := 2000
const ENTITY_NAMES := {
    &"npcs": "NPC",
    &"warps": "传送点",
    &"interactives": "交互物",
}
const TREE_KIND_MAP := "map"
const TREE_KIND_GROUP := "group"
const TREE_KIND_FRAME := "frame"
const TREE_KIND_GLOBAL_FRAME := "global_frame"

var runtime: SaMapRuntimeV2
var catalog := MakeMapFrameCatalogV2.new()
var document := MakeMapDocumentV2.new()
var undo_redo := UndoRedo.new()
var canvas: MakeMapCanvasV2
var runtime_label: Label
var document_label: Label
var coordinate_label: Label
var status_label: Label
var zoom_label: Label
var map_id_spin: SpinBox
var tool_picker: OptionButton
var layer_picker: OptionButton
var brush_spin: SpinBox
var transparent_black_check: CheckButton
var palette_search: LineEdit
var map_tree: Tree
var preview_texture: TextureRect
var preview_label: Label
var entity_type_picker: OptionButton
var entity_list: ItemList
var entity_json_edit: CodeEdit
var runtime_dialog: FileDialog
var open_project_dialog: FileDialog
var save_project_dialog: FileDialog
var export_map_dialog: FileDialog
var new_map_dialog: ConfirmationDialog
var new_map_fields: Dictionary = {}
var autosave_timer: Timer
var _activated := false
var _current_map_item_collapsed := true
var _map_tree_items_by_id: Dictionary = {}
var _frame_tree_items_by_layer: Dictionary = {
    MakeMapDocumentV2.Layer.GROUND: {},
    MakeMapDocumentV2.Layer.BUILDING: {},
}
var _layer_frame_counts: Dictionary = {
    MakeMapDocumentV2.Layer.GROUND: {},
    MakeMapDocumentV2.Layer.BUILDING: {},
}

func _ready() -> void:
    _build_interface()
    _build_dialogs()
    _connect_document(document)
    canvas.set_catalog(catalog)
    canvas.set_document(document)
    _set_status("请选择 v2 地图运行包, 或通过 SA_MAP_RUNTIME_ROOT 启动编辑器.")

func activate_editor() -> void:
    if _activated:
        return
    _activated = true
    var environment_root := OS.get_environment("SA_MAP_RUNTIME_ROOT").strip_edges()
    if not environment_root.is_empty():
        _configure_runtime(environment_root, false)
        return
    var saved_root := _load_saved_runtime_root()
    if not saved_root.is_empty():
        _configure_runtime(saved_root, false)

func shutdown_editor() -> void:
    if autosave_timer != null:
        autosave_timer.stop()
    if undo_redo != null:
        undo_redo.clear_history(false)
        undo_redo.free()
        undo_redo = null

func _unhandled_key_input(event: InputEvent) -> void:
    if event is not InputEventKey:
        return
    var key_event := event as InputEventKey
    if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE and canvas != null and canvas.frame_highlight_id > 0:
        _clear_frame_highlight()
        map_tree.deselect_all()
        get_viewport().set_input_as_handled()

func _build_interface() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 4)
    add_child(root)

    var file_toolbar := HBoxContainer.new()
    root.add_child(file_toolbar)
    _add_button(file_toolbar, "选择运行包", _show_runtime_dialog, "选择包含 runtime.summary.json 的 v2 完整资源包")
    runtime_label = Label.new()
    runtime_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    runtime_label.custom_minimum_size.x = 180
    runtime_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    file_toolbar.add_child(runtime_label)
    file_toolbar.add_child(_label("地图 ID"))
    map_id_spin = SpinBox.new()
    map_id_spin.min_value = 1
    map_id_spin.max_value = 2147483647
    map_id_spin.value = DEFAULT_MAP_ID
    map_id_spin.custom_minimum_size.x = 110
    file_toolbar.add_child(map_id_spin)
    _add_button(file_toolbar, "打开地图", _open_selected_runtime_map, "从完整 v2 运行包打开指定 map_id")
    _add_button(file_toolbar, "新建", _show_new_map_dialog, "创建 frame_id v2 空地图")
    _add_button(file_toolbar, "打开工程", _show_open_project_dialog, "打开 map.project.yaml 所在目录")
    _add_button(file_toolbar, "保存", _save_project, "保存 map.source.bin、map.entity.yaml 和 map.project.yaml")
    _add_button(file_toolbar, "另存为", _show_save_project_dialog, "将当前地图保存为 v2 源工程")
    _add_button(file_toolbar, "生成单图", _show_export_map_dialog, "生成 map.bin、map.entity.yaml 和 map.frame.id.yaml")
    document_label = Label.new()
    document_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    document_label.custom_minimum_size.x = 170
    file_toolbar.add_child(document_label)

    var edit_toolbar := HBoxContainer.new()
    root.add_child(edit_toolbar)
    _add_button(edit_toolbar, "撤销", _undo, "撤销上一步编辑")
    _add_button(edit_toolbar, "重做", _redo, "重做上一步编辑")
    edit_toolbar.add_child(VSeparator.new())
    edit_toolbar.add_child(_label("工具"))
    tool_picker = OptionButton.new()
    tool_picker.add_item("选择", MakeMapCanvasV2.ToolMode.SELECT)
    tool_picker.add_item("画笔", MakeMapCanvasV2.ToolMode.PAINT)
    tool_picker.add_item("擦除", MakeMapCanvasV2.ToolMode.ERASE)
    tool_picker.add_item("取样", MakeMapCanvasV2.ToolMode.EYEDROPPER)
    tool_picker.item_selected.connect(_on_tool_selected)
    edit_toolbar.add_child(tool_picker)
    edit_toolbar.add_child(_label("编辑层"))
    layer_picker = OptionButton.new()
    layer_picker.add_item("地面 frame_id", MakeMapDocumentV2.Layer.GROUND)
    layer_picker.add_item("建筑 frame_id", MakeMapDocumentV2.Layer.BUILDING)
    layer_picker.add_item("behavior", MakeMapDocumentV2.Layer.BEHAVIOR)
    layer_picker.add_item("阻挡 0/1", MakeMapDocumentV2.Layer.BLOCKED)
    layer_picker.item_selected.connect(_on_layer_selected)
    edit_toolbar.add_child(layer_picker)
    brush_spin = SpinBox.new()
    brush_spin.min_value = 0
    brush_spin.max_value = 2147483647
    brush_spin.step = 1
    brush_spin.custom_minimum_size.x = 115
    brush_spin.value_changed.connect(_on_brush_value_changed)
    edit_toolbar.add_child(brush_spin)
    _add_button(edit_toolbar, "居中", _center_canvas, "将选择格移到画布中央")
    transparent_black_check = CheckButton.new()
    transparent_black_check.text = "纯黑透明"
    transparent_black_check.button_pressed = true
    transparent_black_check.tooltip_text = "只切换编辑器内存预览, 不覆盖 PNG 或游戏透明背景设置"
    transparent_black_check.toggled.connect(_on_transparent_black_toggled)
    edit_toolbar.add_child(transparent_black_check)
    zoom_label = Label.new()
    edit_toolbar.add_child(zoom_label)

    var workspace := HSplitContainer.new()
    workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(workspace)
    workspace.add_child(_build_palette_panel())
    canvas = MakeMapCanvasV2.new()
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
    coordinate_label.custom_minimum_size.x = 190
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
    panel.custom_minimum_size.x = 310
    panel.add_child(_section_title("地图与 frame_id"))
    palette_search = LineEdit.new()
    palette_search.placeholder_text = "搜索 map_id、中文名或 frame_id"
    palette_search.text_changed.connect(_refresh_map_tree)
    panel.add_child(palette_search)
    map_tree = Tree.new()
    map_tree.hide_root = true
    map_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    map_tree.item_selected.connect(_on_map_tree_item_selected)
    map_tree.item_activated.connect(_on_map_tree_item_activated)
    map_tree.item_collapsed.connect(_on_map_tree_item_collapsed)
    map_tree.nothing_selected.connect(_clear_frame_highlight)
    panel.add_child(map_tree)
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
    panel.custom_minimum_size.x = 330
    panel.add_child(_section_title("显示层"))
    var visibility_grid := GridContainer.new()
    visibility_grid.columns = 2
    panel.add_child(visibility_grid)
    _add_layer_toggle(visibility_grid, "地面", &"ground", true)
    _add_layer_toggle(visibility_grid, "建筑", &"buildings", true)
    _add_layer_toggle(visibility_grid, "behavior", &"behavior", false)
    _add_layer_toggle(visibility_grid, "阻挡", &"blocked", false)
    _add_layer_toggle(visibility_grid, "传送", &"warps", true)
    _add_layer_toggle(visibility_grid, "NPC", &"npcs", true)
    _add_layer_toggle(visibility_grid, "交互物", &"interactives", true)
    _add_layer_toggle(visibility_grid, "网格", &"grid", false)
    _add_layer_toggle(visibility_grid, "建筑锚点", &"building_anchors", false)
    panel.add_child(HSeparator.new())
    panel.add_child(_section_title("地图实体"))
    entity_type_picker = OptionButton.new()
    for group in MakeMapDocumentV2.ENTITY_GROUPS:
        entity_type_picker.add_item(ENTITY_NAMES[group])
        entity_type_picker.set_item_metadata(entity_type_picker.item_count - 1, group)
    entity_type_picker.item_selected.connect(_on_entity_type_selected)
    panel.add_child(entity_type_picker)
    entity_list = ItemList.new()
    entity_list.custom_minimum_size.y = 135
    entity_list.item_selected.connect(_on_entity_selected)
    panel.add_child(entity_list)
    var entity_buttons := HBoxContainer.new()
    panel.add_child(entity_buttons)
    _add_button(entity_buttons, "增加", _add_entity, "在当前选择格增加实体")
    _add_button(entity_buttons, "应用 JSON", _apply_entity_json, "校验并保存当前实体完整 JSON")
    _add_button(entity_buttons, "删除", _delete_entity, "删除当前实体")
    entity_json_edit = CodeEdit.new()
    entity_json_edit.placeholder_text = "选择实体后编辑完整 JSON 对象"
    entity_json_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entity_json_edit.custom_minimum_size.y = 220
    panel.add_child(entity_json_edit)
    return panel

func _build_dialogs() -> void:
    runtime_dialog = _make_file_dialog("选择 v2 完整地图运行包", FileDialog.FILE_MODE_OPEN_DIR)
    runtime_dialog.dir_selected.connect(_on_runtime_selected)
    open_project_dialog = _make_file_dialog("打开 v2 地图工程目录", FileDialog.FILE_MODE_OPEN_DIR)
    open_project_dialog.dir_selected.connect(_open_project)
    save_project_dialog = _make_file_dialog("选择 v2 地图工程目录", FileDialog.FILE_MODE_OPEN_DIR)
    save_project_dialog.dir_selected.connect(_save_project_as)
    export_map_dialog = _make_file_dialog("选择单图运行文件输出目录", FileDialog.FILE_MODE_OPEN_DIR)
    export_map_dialog.dir_selected.connect(_export_runtime_map_files)
    _build_new_map_dialog()

func _build_new_map_dialog() -> void:
    new_map_dialog = ConfirmationDialog.new()
    new_map_dialog.title = "新建 v2 地图"
    new_map_dialog.min_size = Vector2i(480, 300)
    var form := GridContainer.new()
    form.columns = 2
    new_map_dialog.add_child(form)
    var definitions := [
        ["地图 ID", "map_id", 30000, 1, 2147483647],
        ["宽度", "width", 64, 1, 4096],
        ["高度", "height", 64, 1, 4096],
        ["默认地面 frame_id", "ground", 0, 0, 2147483647],
    ]
    for definition in definitions:
        form.add_child(_label(definition[0]))
        var spin := SpinBox.new()
        spin.value = definition[2]
        spin.min_value = definition[3]
        spin.max_value = definition[4]
        new_map_fields[definition[1]] = spin
        form.add_child(spin)
    form.add_child(_label("地图名称"))
    var name_edit := LineEdit.new()
    name_edit.text = "新地图"
    new_map_fields["display_name"] = name_edit
    form.add_child(name_edit)
    new_map_dialog.confirmed.connect(_create_new_map)
    add_child(new_map_dialog)

func _configure_runtime(path: String, persist: bool) -> void:
    var normalized := path.trim_suffix("/")
    if not FileAccess.file_exists(normalized.path_join("runtime.summary.json")) or not FileAccess.file_exists(normalized.path_join("frame.atlas.json")):
        _set_status("所选目录不是 v2 完整运行包: %s" % normalized, true)
        return
    var loaded_runtime := SaMapRuntimeV2.open(normalized)
    var error := catalog.configure(loaded_runtime)
    if error != OK:
        _set_status(catalog.last_error, true)
        return
    runtime = loaded_runtime
    runtime_label.text = "%s | maps=%d frames=%d pages=%d" % [normalized, runtime.map_count, runtime.frame_count, runtime.atlas_page_count]
    runtime_label.tooltip_text = normalized
    canvas.set_catalog(catalog)
    if persist:
        _save_runtime_root(normalized)
    if runtime.has_map(int(map_id_spin.value)):
        _load_runtime_map(int(map_id_spin.value))
    else:
        _refresh_map_tree(palette_search.text)
        _set_status("v2 运行包已加载, 请输入存在的 map_id.")

func _load_runtime_map(target_map_id: int) -> void:
    if runtime == null:
        _set_status("请先选择 v2 完整运行包.", true)
        return
    var next_document := MakeMapDocumentV2.new()
    var error := next_document.load_runtime_map(runtime, target_map_id)
    if error != OK:
        _set_status(next_document.last_error, true)
        return
    _replace_document(next_document)
    _after_document_loaded("已打开 v2 运行地图 %d" % target_map_id)

func _open_project(path: String) -> void:
    if runtime == null:
        _set_status("打开源工程前必须先选择共享图集运行包.", true)
        return
    var next_document := MakeMapDocumentV2.new()
    var error := next_document.load_project(path)
    if error != OK:
        _set_status(next_document.last_error, true)
        return
    _replace_document(next_document)
    _after_document_loaded("已打开 v2 地图工程")

func _replace_document(next_document: MakeMapDocumentV2) -> void:
    if document != null:
        if document.changed.is_connected(_on_document_changed):
            document.changed.disconnect(_on_document_changed)
        if document.dirty_changed.is_connected(_on_document_dirty_changed):
            document.dirty_changed.disconnect(_on_document_dirty_changed)
        if document.cell_value_changed.is_connected(_on_document_cell_value_changed):
            document.cell_value_changed.disconnect(_on_document_cell_value_changed)
    document = next_document
    _connect_document(document)
    canvas.set_document(document)

func _connect_document(target: MakeMapDocumentV2) -> void:
    target.changed.connect(_on_document_changed)
    target.dirty_changed.connect(_on_document_dirty_changed)
    target.cell_value_changed.connect(_on_document_cell_value_changed)

func _after_document_loaded(message: String) -> void:
    undo_redo.clear_history()
    canvas.clear_frame_highlight()
    _current_map_item_collapsed = true
    map_id_spin.value = document.map_id
    canvas.selected_coordinate = document.default_position
    canvas.center_on(document.default_position)
    _rebuild_layer_frame_counts()
    _refresh_map_tree(palette_search.text)
    _refresh_entity_list()
    _on_document_changed()
    _on_coordinate_selected(document.default_position)
    _set_status(message)

func _create_new_map() -> void:
    var default_ground := int((new_map_fields["ground"] as SpinBox).value)
    if default_ground > 0 and (catalog == null or not catalog.has_frame(default_ground)):
        _set_status("默认地面 frame_id 未登记: %d" % default_ground, true)
        return
    var next_document := MakeMapDocumentV2.new()
    var error := next_document.create_empty(
        int((new_map_fields["map_id"] as SpinBox).value),
        (new_map_fields["display_name"] as LineEdit).text.strip_edges(),
        int((new_map_fields["width"] as SpinBox).value),
        int((new_map_fields["height"] as SpinBox).value),
        default_ground
    )
    if error != OK:
        _set_status(next_document.last_error, true)
        return
    _replace_document(next_document)
    _after_document_loaded("已创建 v2 空地图")

func _save_project() -> void:
    var error := document.save_project()
    if error == ERR_UNCONFIGURED:
        _show_save_project_dialog()
        return
    _set_status("v2 地图工程已保存." if error == OK else document.last_error, error != OK)

func _save_project_as(path: String) -> void:
    var error := document.save_project_as(path)
    _set_status("v2 地图工程已保存: %s" % path if error == OK else document.last_error, error != OK)

func _export_runtime_map_files(path: String) -> void:
    var error := document.write_runtime_map_files(path, catalog)
    if error != OK:
        _set_status(document.last_error, true)
        return
    _set_status("单图运行文件已生成: %s. 完整 1290 图资源包仍需运行批量打包器." % path)

func _on_cell_edit_requested(layer: int, coordinate: Vector2i, value: int) -> void:
    if (layer == MakeMapDocumentV2.Layer.GROUND or layer == MakeMapDocumentV2.Layer.BUILDING) and value > 0 and not catalog.has_frame(value):
        _set_status("frame_id 未登记: %d" % value, true)
        return
    var old_value := document.get_cell_value(layer, coordinate)
    if old_value == value:
        return
    undo_redo.create_action("编辑 v2 地图格 %d,%d" % [coordinate.x, coordinate.y])
    undo_redo.add_do_method(document.set_cell_value.bind(layer, coordinate, value))
    undo_redo.add_undo_method(document.set_cell_value.bind(layer, coordinate, old_value))
    undo_redo.commit_action()
    _on_coordinate_selected(coordinate)

func _refresh_map_tree(query: String = "") -> void:
    map_tree.clear()
    _map_tree_items_by_id.clear()
    _frame_tree_items_by_layer = {
        MakeMapDocumentV2.Layer.GROUND: {},
        MakeMapDocumentV2.Layer.BUILDING: {},
    }
    preview_texture.texture = null
    preview_label.text = ""
    if runtime == null:
        return
    var root := map_tree.create_item()
    var normalized := query.strip_edges().to_lower()
    for metadata in runtime.map_catalog:
        var map_id := int(metadata["map_id"])
        var is_current := document.is_valid() and document.map_id == map_id
        var metadata_matches := normalized.is_empty() \
            or str(map_id).contains(normalized) \
            or str(metadata["display_name"]).to_lower().contains(normalized)
        if not metadata_matches and not (is_current and _current_map_frames_match(normalized)):
            continue
        _add_map_tree_item(root, metadata, is_current)

    if document.is_valid() and not runtime.has_map(document.map_id):
        var current_metadata := {
            "map_id": document.map_id,
            "display_name": document.display_name,
            "width": document.width,
            "height": document.height,
        }
        var current_matches := normalized.is_empty() \
            or str(document.map_id).contains(normalized) \
            or document.display_name.to_lower().contains(normalized) \
            or _current_map_frames_match(normalized)
        if current_matches:
            _add_map_tree_item(root, current_metadata, true)

    if not normalized.is_empty() and normalized.is_valid_int():
        var matches := catalog.search_frame_ids(normalized, PackedInt32Array())
        if not matches.is_empty():
            var global_group := map_tree.create_item(root)
            global_group.set_text(0, "全局 frame_id 搜索结果 (%d)" % matches.size())
            global_group.set_metadata(0, {"kind": TREE_KIND_GROUP})
            global_group.collapsed = false
            for frame_id in matches:
                var frame_item := map_tree.create_item(global_group)
                frame_item.set_text(0, "%d · %s" % [frame_id, catalog.get_frame_type(frame_id)])
                frame_item.set_metadata(0, {"kind": TREE_KIND_GLOBAL_FRAME, "frame_id": frame_id})
            if matches.size() >= 500:
                preview_label.text = "frame_id 结果已限制为前 500 项, 请继续输入数字缩小范围."

    if root.get_child_count() == 0:
        preview_label.text = "没有符合条件的地图或 frame_id."

func _add_map_tree_item(parent: TreeItem, metadata: Dictionary, is_current: bool) -> void:
    var map_id := int(metadata["map_id"])
    var display_name := document.display_name if is_current else str(metadata["display_name"])
    var width := document.width if is_current else int(metadata["width"])
    var height := document.height if is_current else int(metadata["height"])
    var map_item := map_tree.create_item(parent)
    map_item.set_text(0, "%d · %s · %dx%d格" % [map_id, display_name, width, height])
    map_item.set_tooltip_text(0, "双击打开地图")
    map_item.set_metadata(0, {"kind": TREE_KIND_MAP, "map_id": map_id})
    _map_tree_items_by_id[map_id] = map_item
    if not is_current:
        return
    map_item.collapsed = _current_map_item_collapsed
    _add_layer_frame_group(map_item, MakeMapDocumentV2.Layer.GROUND, "地面")
    _add_layer_frame_group(map_item, MakeMapDocumentV2.Layer.BUILDING, "建筑")

func _add_layer_frame_group(parent: TreeItem, layer: int, label: String) -> void:
    var counts := _layer_frame_counts[layer] as Dictionary
    var frame_ids := counts.keys()
    frame_ids.sort()
    var group_item := map_tree.create_item(parent)
    group_item.set_text(0, "%s (%d种)" % [label, frame_ids.size()])
    group_item.set_metadata(0, {"kind": TREE_KIND_GROUP, "layer": layer})
    group_item.collapsed = false
    var items := _frame_tree_items_by_layer[layer] as Dictionary
    for raw_frame_id in frame_ids:
        var frame_id := int(raw_frame_id)
        var frame_item := map_tree.create_item(group_item)
        frame_item.set_text(0, _frame_tree_label(frame_id, int(counts[frame_id])))
        frame_item.set_metadata(0, {"kind": TREE_KIND_FRAME, "frame_id": frame_id, "layer": layer})
        items[frame_id] = frame_item

func _current_map_frames_match(query: String) -> bool:
    if query.is_empty() or not query.is_valid_int():
        return false
    for layer in [MakeMapDocumentV2.Layer.GROUND, MakeMapDocumentV2.Layer.BUILDING]:
        for raw_frame_id in (_layer_frame_counts[layer] as Dictionary):
            if str(raw_frame_id).contains(query):
                return true
    return false

func _on_map_tree_item_selected() -> void:
    var item := map_tree.get_selected()
    if item == null:
        return
    var raw_metadata = item.get_metadata(0)
    if raw_metadata is not Dictionary:
        return
    var metadata := raw_metadata as Dictionary
    match str(metadata.get("kind", "")):
        TREE_KIND_MAP:
            _clear_frame_highlight()
            var map_id := int(metadata["map_id"])
            map_id_spin.value = map_id
            var map_metadata := runtime.get_map_metadata(map_id) if runtime.has_map(map_id) else {
                "display_name": document.display_name,
                "width": document.width,
                "height": document.height,
            }
            preview_texture.texture = null
            preview_label.text = "%d · %s · %dx%d格\n双击打开地图." % [
                map_id,
                str(map_metadata["display_name"]),
                int(map_metadata["width"]),
                int(map_metadata["height"]),
            ]
        TREE_KIND_FRAME:
            _show_frame_preview(int(metadata["frame_id"]), int(metadata["layer"]))
        TREE_KIND_GLOBAL_FRAME:
            _show_frame_preview(int(metadata["frame_id"]))
        TREE_KIND_GROUP:
            _clear_frame_highlight()

func _on_map_tree_item_activated() -> void:
    var item := map_tree.get_selected()
    if item == null:
        return
    var raw_metadata = item.get_metadata(0)
    if raw_metadata is not Dictionary:
        return
    var metadata := raw_metadata as Dictionary
    if str(metadata.get("kind", "")) == TREE_KIND_MAP:
        var map_id := int(metadata["map_id"])
        if not document.is_valid() or document.map_id != map_id:
            _load_runtime_map(map_id)
    else:
        _on_map_tree_item_selected()

func _on_map_tree_item_collapsed(item: TreeItem) -> void:
    var raw_metadata = item.get_metadata(0)
    if raw_metadata is not Dictionary:
        return
    var metadata := raw_metadata as Dictionary
    if str(metadata.get("kind", "")) == TREE_KIND_MAP and int(metadata.get("map_id", 0)) == document.map_id:
        _current_map_item_collapsed = item.collapsed

func _show_frame_preview(frame_id: int, layer: int = -1) -> void:
    var frame := catalog.get_frame(frame_id, true)
    if frame.is_empty():
        _set_status(catalog.last_error, true)
        return
    var atlas_texture := AtlasTexture.new()
    atlas_texture.atlas = frame["texture"] as Texture2D
    atlas_texture.region = frame["region"] as Rect2
    preview_texture.texture = atlas_texture
    preview_label.text = "frame_id: %d\n类型: %s\n图集: %s\noffset: %s\n尺寸: %s" % [
        frame_id,
        catalog.get_frame_type(frame_id),
        catalog.get_page_path(frame_id),
        str(frame["top_left_from_anchor"]),
        str((frame["region"] as Rect2).size),
    ]
    if layer == MakeMapDocumentV2.Layer.GROUND or layer == MakeMapDocumentV2.Layer.BUILDING:
        var highlight_error := canvas.set_frame_highlight(layer, frame_id)
        if highlight_error != OK:
            _set_status("无法标记 frame_id: %d" % frame_id, true)
            return
        var layer_index := layer_picker.get_item_index(layer)
        layer_picker.select(layer_index)
        _on_layer_selected(layer_index)
        brush_spin.value = frame_id
        _set_status("已在画布标记%s frame_id: %d. 点击地图/分组或按 Esc 清除." % ["地面" if layer == MakeMapDocumentV2.Layer.GROUND else "建筑", frame_id])
    else:
        _clear_frame_highlight()
        if canvas.edit_layer == MakeMapDocumentV2.Layer.GROUND or canvas.edit_layer == MakeMapDocumentV2.Layer.BUILDING:
            brush_spin.value = frame_id

func _clear_frame_highlight() -> void:
    if canvas != null:
        canvas.clear_frame_highlight()

func _frame_tree_label(frame_id: int, count: int) -> String:
    return "%d · 引用 %d次" % [frame_id, count]

func _refresh_entity_list(select_index: int = -1) -> void:
    entity_list.clear()
    entity_json_edit.text = ""
    if not document.is_valid():
        return
    var group := _current_entity_group()
    var items := document.get_entities(group)
    for index in range(items.size()):
        var entity := items[index] as Dictionary
        var label := "#%d [%d] %s (%d,%d)" % [index, int(entity.get("id", 0)), str(entity.get("name", "")), int(entity.get("x", -1)), int(entity.get("y", -1))]
        entity_list.add_item(label)
        entity_list.set_item_metadata(index, index)
    if select_index >= 0 and select_index < items.size():
        entity_list.select(select_index)
        _on_entity_selected(select_index)

func _on_entity_selected(list_index: int) -> void:
    var entity_index := int(entity_list.get_item_metadata(list_index))
    var entity := document.get_entities(_current_entity_group())[entity_index] as Dictionary
    entity_json_edit.text = JSON.stringify(entity, "  ")
    var coordinate := Vector2i(int(entity["x"]), int(entity["y"]))
    canvas.selected_coordinate = coordinate
    _on_coordinate_selected(coordinate)
    canvas.queue_redraw()

func _add_entity() -> void:
    if not document.is_valid_coordinate(canvas.selected_coordinate):
        _set_status("请先在地图内选择坐标.", true)
        return
    var group := _current_entity_group()
    var coordinate := canvas.selected_coordinate
    var entity := {
        "id": document.next_entity_id(),
        "name": "新%s" % ENTITY_NAMES[group],
        "x": coordinate.x,
        "y": coordinate.y,
    }
    if group == &"npcs":
        entity["visual"] = {"type": "none"}
        entity["movement"] = {"type": "fixed"}
    elif group == &"warps":
        entity["trigger"] = "step"
        entity["selection"] = "first_match"
        entity["destinations"] = [{"condition": "always", "target": {"map_id": document.map_id, "x": coordinate.x, "y": coordinate.y}}]
    else:
        entity["visual"] = {"type": "none"}
    var after := document.entities.duplicate(true)
    (after[group] as Array).append(entity)
    _commit_entity_snapshot(after, "增加%s" % ENTITY_NAMES[group], (after[group] as Array).size() - 1)

func _apply_entity_json() -> void:
    var selected := entity_list.get_selected_items()
    if selected.is_empty():
        _set_status("请先选择实体.", true)
        return
    var parsed = JSON.parse_string(entity_json_edit.text)
    if parsed is not Dictionary:
        _set_status("实体内容必须是有效 JSON 对象.", true)
        return
    var group := _current_entity_group()
    var entity_index := int(entity_list.get_item_metadata(selected[0]))
    var after := document.entities.duplicate(true)
    (after[group] as Array)[entity_index] = (parsed as Dictionary).duplicate(true)
    _commit_entity_snapshot(after, "修改%s" % ENTITY_NAMES[group], entity_index)

func _delete_entity() -> void:
    var selected := entity_list.get_selected_items()
    if selected.is_empty():
        _set_status("请先选择实体.", true)
        return
    var group := _current_entity_group()
    var entity_index := int(entity_list.get_item_metadata(selected[0]))
    var after := document.entities.duplicate(true)
    (after[group] as Array).remove_at(entity_index)
    _commit_entity_snapshot(after, "删除%s" % ENTITY_NAMES[group])

func _commit_entity_snapshot(after: Dictionary, action_name: String, select_index: int = -1) -> void:
    var before := document.entities.duplicate(true)
    var validation_document := MakeMapDocumentV2.new()
    validation_document.map_id = document.map_id
    validation_document.width = document.width
    validation_document.height = document.height
    if validation_document.replace_entities(after, false) != OK:
        _set_status(validation_document.last_error, true)
        return
    undo_redo.create_action(action_name)
    undo_redo.add_do_method(document.replace_entities.bind(after, true))
    undo_redo.add_undo_method(document.replace_entities.bind(before, true))
    undo_redo.commit_action()
    _refresh_entity_list(select_index)

func _current_entity_group() -> StringName:
    return StringName(str(entity_type_picker.get_item_metadata(entity_type_picker.selected)))

func _on_entity_type_selected(_index: int) -> void:
    _refresh_entity_list()

func _on_tool_selected(index: int) -> void:
    canvas.tool_mode = tool_picker.get_item_id(index)

func _on_layer_selected(index: int) -> void:
    canvas.edit_layer = layer_picker.get_item_id(index)
    if canvas.edit_layer == MakeMapDocumentV2.Layer.BLOCKED:
        brush_spin.max_value = 1
        brush_spin.tooltip_text = "0=可行走, 1=阻挡"
    elif canvas.edit_layer == MakeMapDocumentV2.Layer.BEHAVIOR:
        brush_spin.max_value = 65535
        brush_spin.tooltip_text = "完整保留 uint16 behavior"
    else:
        brush_spin.max_value = 2147483647
        brush_spin.tooltip_text = "视觉元素只使用全局唯一 frame_id"
    if document.is_valid_coordinate(canvas.selected_coordinate):
        brush_spin.value = document.get_cell_value(canvas.edit_layer, canvas.selected_coordinate)

func _on_brush_value_changed(value: float) -> void:
    canvas.brush_value = int(value)

func _on_transparent_black_toggled(enabled: bool) -> void:
    catalog.set_transparent_black(enabled)
    _set_status("纯黑透明预览已%s, 源图和游戏设置未修改." % ("开启" if enabled else "关闭"))

func _on_coordinate_selected(coordinate: Vector2i) -> void:
    coordinate_label.text = "坐标: %d,%d" % [coordinate.x, coordinate.y]

func _on_value_picked(value: int) -> void:
    brush_spin.value = value
    _set_status("已取样: %d" % value)

func _on_view_changed(value: float) -> void:
    zoom_label.text = "%d%%" % roundi(value * 100.0)

func _rebuild_layer_frame_counts() -> void:
    _layer_frame_counts = {
        MakeMapDocumentV2.Layer.GROUND: {},
        MakeMapDocumentV2.Layer.BUILDING: {},
    }
    if not document.is_valid():
        return
    for frame_id in document.ground_frame_ids:
        _increase_frame_count(MakeMapDocumentV2.Layer.GROUND, frame_id)
    for frame_id in document.building_frame_ids:
        _increase_frame_count(MakeMapDocumentV2.Layer.BUILDING, frame_id)

func _increase_frame_count(layer: int, frame_id: int) -> void:
    if frame_id <= 0:
        return
    var counts := _layer_frame_counts[layer] as Dictionary
    counts[frame_id] = int(counts.get(frame_id, 0)) + 1

func _on_document_cell_value_changed(layer: int, _coordinate: Vector2i, old_value: int, new_value: int) -> void:
    if layer != MakeMapDocumentV2.Layer.GROUND and layer != MakeMapDocumentV2.Layer.BUILDING:
        return
    var counts := _layer_frame_counts[layer] as Dictionary
    var removed_unique_frame := false
    if old_value > 0:
        var old_count := int(counts.get(old_value, 0)) - 1
        if old_count <= 0:
            counts.erase(old_value)
            removed_unique_frame = true
        else:
            counts[old_value] = old_count
    var added_unique_frame := new_value > 0 and not counts.has(new_value)
    if new_value > 0:
        counts[new_value] = int(counts.get(new_value, 0)) + 1
    if removed_unique_frame or added_unique_frame:
        _refresh_map_tree(palette_search.text)
        return
    var items := _frame_tree_items_by_layer[layer] as Dictionary
    for frame_id in [old_value, new_value]:
        if frame_id > 0 and items.has(frame_id) and counts.has(frame_id):
            (items[frame_id] as TreeItem).set_text(0, _frame_tree_label(frame_id, int(counts[frame_id])))

func _on_document_changed() -> void:
    document_label.text = "%s | %d | %dx%d%s" % [
        document.display_name,
        document.map_id,
        document.width,
        document.height,
        " *" if document.is_dirty() else "",
    ]

func _on_document_dirty_changed(_dirty: bool) -> void:
    _on_document_changed()

func _center_canvas() -> void:
    canvas.center_on(canvas.selected_coordinate if document.is_valid_coordinate(canvas.selected_coordinate) else document.default_position)

func _undo() -> void:
    if undo_redo.has_undo():
        undo_redo.undo()
        _refresh_entity_list()

func _redo() -> void:
    if undo_redo.has_redo():
        undo_redo.redo()
        _refresh_entity_list()

func _autosave() -> void:
    if document.is_dirty() and not document.project_dir.is_empty():
        var error := document.save_project()
        _set_status("v2 地图工程已自动保存." if error == OK else document.last_error, error != OK)

func _show_runtime_dialog() -> void:
    runtime_dialog.popup_centered_ratio(0.75)

func _show_open_project_dialog() -> void:
    open_project_dialog.popup_centered_ratio(0.75)

func _show_save_project_dialog() -> void:
    save_project_dialog.popup_centered_ratio(0.75)

func _show_export_map_dialog() -> void:
    export_map_dialog.popup_centered_ratio(0.75)

func _show_new_map_dialog() -> void:
    new_map_dialog.popup_centered()

func _open_selected_runtime_map() -> void:
    _load_runtime_map(int(map_id_spin.value))

func _on_runtime_selected(path: String) -> void:
    _configure_runtime(path, true)

func _make_file_dialog(title: String, mode: FileDialog.FileMode) -> FileDialog:
    var dialog := FileDialog.new()
    dialog.title = title
    dialog.file_mode = mode
    dialog.access = FileDialog.ACCESS_FILESYSTEM
    dialog.use_native_dialog = false
    add_child(dialog)
    return dialog

func _add_button(parent: Control, text: String, callback: Callable, tooltip: String) -> Button:
    var button := Button.new()
    button.text = text
    button.tooltip_text = tooltip
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _add_layer_toggle(parent: Control, text: String, layer_name: StringName, enabled: bool) -> void:
    var toggle := CheckButton.new()
    toggle.text = text
    toggle.button_pressed = enabled
    toggle.toggled.connect(_on_layer_visibility_toggled.bind(layer_name))
    parent.add_child(toggle)

func _on_layer_visibility_toggled(enabled: bool, layer_name: StringName) -> void:
    canvas.set_layer_visibility(layer_name, enabled)

func _label(text: String) -> Label:
    var result := Label.new()
    result.text = text
    return result

func _section_title(text: String) -> Label:
    var result := _label(text)
    result.add_theme_font_size_override("font_size", 17)
    return result

func _set_status(message: String, is_error: bool = false) -> void:
    status_label.text = message
    status_label.modulate = Color("ff6b7a") if is_error else Color("b9c3d4")

func _load_saved_runtime_root() -> String:
    var input := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if input == null:
        return ""
    var parsed = JSON.parse_string(input.get_as_text())
    input.close()
    return str((parsed as Dictionary).get("runtime_root", "")) if parsed is Dictionary else ""

func _save_runtime_root(path: String) -> void:
    var output := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if output == null:
        _set_status("无法保存本机 v2 运行包路径设置.", true)
        return
    output.store_string(JSON.stringify({"runtime_root": path}, "  ") + "\n")
    output.close()
