@tool
class_name MakeMapMainV2
extends Control

const WORKSPACE_ROOT := "res://map"
const SERVER_CONFIG_ROOT := "res://../server/config"
const DEFAULT_MAP_ID := 2000
const SHARED_THEME := preload("res://addons/shared/stone_editor_theme.gd")
const NpcFunctionPanelScript := preload("res://addons/make_map/ui/npc_function_panel.v1.gd")
const NpcContentPanelScript := preload("res://addons/make_map/ui/npc_content_panel.v1.gd")
const ENTITY_NAMES := {
    &"npcs": "NPC",
    &"warps": "传送点",
    &"interactives": "交互物",
}
const TREE_KIND_MAP := "map"
const TREE_KIND_GROUP := "group"
const TREE_KIND_FRAME := "frame"
const TREE_KIND_GLOBAL_FRAME := "global_frame"
const NEW_MAP_STATUS_PUBLISHED := 0
const NEW_MAP_STATUS_DRAFT := 1
const NEW_MAP_STATUS_DELETE := 2
const NEW_MAP_STATUS_LABELS := ["已发布", "草稿", "删除"]

var workspace: SaMapRuntimeV2
var catalog := MakeMapFrameCatalogV2.new()
var original_document := MakeMapDocumentV2.new()
var document := MakeMapDocumentV2.new()
var server_scene := MakeMapServerSceneConfigV1.new()
var original_server_scene := MakeMapServerSceneConfigV1.new()
var save_transaction := MakeMapSceneSaveTransactionV1.new()
var undo_redo := UndoRedo.new()
var canvas: MakeMapCanvasV2
var original_canvas: MakeMapCanvasV2
var center_split: HSplitContainer
var new_map_tree: Tree
var new_map_search: LineEdit
var save_button: Button
var withdraw_button: Button
var view_mode := 0
var link_views := false
var server_scene_panel: MakeMapServerScenePanelV1
var _drawing_encounter_region_index := -1
var workspace_label: Label
var document_label: Label
var coordinate_label: Label
var status_label: Label
var zoom_label: Label
var tool_picker: OptionButton
var layer_picker: OptionButton
var brush_spin: SpinBox
var transparent_black_check: CheckButton
var palette_search: LineEdit
var map_tree: Tree
var preview_texture: TextureRect
var preview_label: Label
var original_tabs: TabContainer
var original_info_label: Label
var original_entity_type_picker: OptionButton
var original_entity_list: ItemList
var original_entity_json: CodeEdit
var original_scene_summary: Label
var original_scene_text: TextEdit
var original_layer_toggles: Dictionary = {}
var entity_type_picker: OptionButton
var entity_list: ItemList
var npc_tree: Tree
var entity_split: VSplitContainer
var add_entity_button: Button
var delete_entity_dialog: ConfirmationDialog
var pending_delete_entity_id := 0
var _refreshing_npc_tree := false
var entity_json_edit: CodeEdit
var inspector_tabs: TabContainer
var settings_tabs: TabContainer
var entity_detail_tabs: TabContainer
var npc_function_panel
var npc_content_panel
var _entity_json_baseline := ""
var _selected_entity_index := -1
var _entity_group_picker_index := 0
var _entity_detail_tab_index := 0
var _restoring_entity_tab := false
var _inspector_tab_index := 0
var _settings_tab_index := 0
var _restoring_inspector_tab := false
var _restoring_settings_tab := false
var new_map_dialog: ConfirmationDialog
var crop_map_dialog: ConfirmationDialog
var crop_fields: Dictionary = {}
var crop_summary: Label
var delete_map_dialog: ConfirmationDialog
var pending_delete_map_id := 0
var new_map_fields: Dictionary = {}
var copy_warp_preview: TextEdit
var autosave_timer: Timer
var _activated := false
var _current_map_item_collapsed := true
var _map_tree_items_by_id: Dictionary = {}
var _npc_names_by_map_id: Dictionary = {}
var _frame_tree_items_by_layer: Dictionary = {
    MakeMapDocumentV2.Layer.GROUND: {},
    MakeMapDocumentV2.Layer.BUILDING: {},
}
var _layer_frame_counts: Dictionary = {
    MakeMapDocumentV2.Layer.GROUND: {},
    MakeMapDocumentV2.Layer.BUILDING: {},
}

func _ready() -> void:
    var shared := SHARED_THEME.create(EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0)
    theme = shared["theme"] as Theme
    var palette := shared["palette"] as Dictionary
    SHARED_THEME.add_panel(theme, "MapRootPanel", palette["root"], Color.TRANSPARENT, 0, 0, 8)
    SHARED_THEME.add_list_tree(theme, "MapListTree", palette, 1.0)
    _build_interface()
    _build_new_map_dialog()
    _build_crop_map_dialog()
    delete_map_dialog = ConfirmationDialog.new()
    delete_map_dialog.title = "删除新地图"
    delete_map_dialog.confirmed.connect(_delete_map_confirmed)
    delete_map_dialog.canceled.connect(_refresh_new_map_list)
    add_child(delete_map_dialog)
    delete_entity_dialog = ConfirmationDialog.new()
    delete_entity_dialog.title = "删除 NPC"
    delete_entity_dialog.confirmed.connect(_delete_npc_confirmed)
    delete_entity_dialog.canceled.connect(_on_delete_npc_cancelled)
    add_child(delete_entity_dialog)
    _connect_document(document)
    server_scene.changed.connect(_on_server_scene_changed)
    server_scene.dirty_changed.connect(_on_server_scene_dirty_changed)
    canvas.set_catalog(catalog)
    canvas.set_document(document)
    canvas.encounter_region_drawn.connect(_on_encounter_region_drawn)
    original_canvas.set_catalog(catalog)
    original_canvas.set_document(original_document)
    _set_status("正在加载项目内 v2 地图工作区.")

func activate_editor() -> void:
    if _activated:
        return
    _activated = true
    _configure_workspace()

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
    if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE and original_canvas != null and original_canvas.frame_highlight_id > 0:
        _clear_frame_highlight()
        map_tree.deselect_all()
        get_viewport().set_input_as_handled()

func _build_interface() -> void:
    var background := PanelContainer.new()
    background.theme_type_variation = &"MapRootPanel"
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)
    var root := VBoxContainer.new()
    root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    root.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_theme_constant_override("separation", 4)
    background.add_child(root)

    var file_toolbar := HBoxContainer.new()
    root.add_child(file_toolbar)
    workspace_label = Label.new()
    workspace_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    workspace_label.custom_minimum_size.x = 180
    workspace_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    file_toolbar.add_child(workspace_label)
    _add_button(file_toolbar, "新建空白/复制原图", _show_new_map_dialog, "创建100000-200000的新地图草稿")
    _add_button(file_toolbar, "裁剪新图", _show_crop_map_dialog, "裁去新地图的空白边缘, 同步调整地图坐标")
    save_button = _add_button(file_toolbar, "保存", _save_current_state, "草稿地图保存编辑内容; 已发布地图同时更新运行配置")
    withdraw_button = _add_button(file_toolbar, "撤回", _withdraw_project, "撤回运行配置, 保留编辑源数据")
    document_label = Label.new()
    document_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    document_label.custom_minimum_size.x = 170
    file_toolbar.add_child(document_label)

    var edit_toolbar := HBoxContainer.new()
    root.add_child(edit_toolbar)
    _add_button(edit_toolbar, "并排", _show_both_canvases, "原图与新图并排显示")
    _add_button(edit_toolbar, "原图独占", _show_original_canvas, "原图占满中间区域")
    _add_button(edit_toolbar, "新图独占", _show_new_canvas, "新图占满中间区域")
    var link_check := CheckButton.new()
    link_check.text = "联动对照"
    link_check.toggled.connect(func(enabled: bool) -> void: link_views = enabled)
    edit_toolbar.add_child(link_check)
    edit_toolbar.add_child(VSeparator.new())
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
    workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(workspace)
    workspace.add_child(_build_palette_panel())
    center_split = HSplitContainer.new()
    center_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    center_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    workspace.add_child(center_split)
    var original_panel := VBoxContainer.new()
    original_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    center_split.add_child(original_panel)
    original_panel.add_child(_section_title("原图预览 · 只读"))
    original_canvas = MakeMapCanvasV2.new()
    original_canvas.custom_minimum_size = Vector2(310, 360)
    original_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    original_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
    original_canvas.coordinate_selected.connect(_on_original_coordinate_selected)
    original_canvas.value_picked.connect(_on_value_picked)
    original_canvas.view_transform_changed.connect(_on_original_transform_changed)
    original_panel.add_child(original_canvas)
    var new_panel := VBoxContainer.new()
    new_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    center_split.add_child(new_panel)
    new_panel.add_child(_section_title("新地图编辑"))
    canvas = MakeMapCanvasV2.new()
    canvas.custom_minimum_size = Vector2(310, 360)
    canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
    canvas.cell_edit_requested.connect(_on_cell_edit_requested)
    canvas.coordinate_selected.connect(_on_coordinate_selected)
    canvas.value_picked.connect(_on_value_picked)
    canvas.view_changed.connect(_on_view_changed)
    canvas.view_transform_changed.connect(_on_new_transform_changed)
    new_panel.add_child(canvas)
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
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    original_tabs = TabContainer.new()
    original_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_child(original_tabs)
    var list_panel := VBoxContainer.new()
    list_panel.name = "原图列表"
    original_tabs.add_child(list_panel)
    list_panel.add_child(_section_title("地图与 frame_id"))
    palette_search = LineEdit.new()
    palette_search.placeholder_text = "搜索 map_id、地图名、NPC名或 frame_id"
    palette_search.text_changed.connect(_refresh_map_tree)
    list_panel.add_child(palette_search)
    map_tree = Tree.new()
    map_tree.theme_type_variation = &"MapListTree"
    map_tree.hide_root = true
    map_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    map_tree.item_selected.connect(_on_map_tree_item_selected)
    map_tree.item_activated.connect(_on_map_tree_item_activated)
    map_tree.item_collapsed.connect(_on_map_tree_item_collapsed)
    map_tree.nothing_selected.connect(_clear_frame_highlight)
    list_panel.add_child(map_tree)
    preview_texture = TextureRect.new()
    preview_texture.custom_minimum_size = Vector2(220, 150)
    preview_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    preview_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    list_panel.add_child(preview_texture)
    preview_label = Label.new()
    preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    list_panel.add_child(preview_label)
    var details_panel := VBoxContainer.new()
    details_panel.name = "实体/服务端场景"
    original_tabs.add_child(details_panel)
    original_tabs.set_tab_title(1, "实体/服务端场景")
    original_info_label = Label.new()
    original_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    details_panel.add_child(original_info_label)
    var detail_tabs := TabContainer.new()
    detail_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    details_panel.add_child(detail_tabs)
    var entity_panel := VBoxContainer.new()
    entity_panel.name = "地图实体"
    detail_tabs.add_child(entity_panel)
    original_entity_type_picker = OptionButton.new()
    for group in MakeMapDocumentV2.ENTITY_GROUPS:
        original_entity_type_picker.add_item(ENTITY_NAMES[group])
        original_entity_type_picker.set_item_metadata(original_entity_type_picker.item_count - 1, group)
    original_entity_type_picker.item_selected.connect(_on_original_entity_type_selected)
    entity_panel.add_child(original_entity_type_picker)
    original_entity_list = ItemList.new()
    original_entity_list.custom_minimum_size.y = 120
    original_entity_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    original_entity_list.item_selected.connect(_on_original_entity_selected)
    entity_panel.add_child(original_entity_list)
    original_entity_json = CodeEdit.new()
    original_entity_json.editable = false
    original_entity_json.custom_minimum_size.y = 140
    original_entity_json.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entity_panel.add_child(original_entity_json)
    var scene_panel := VBoxContainer.new()
    scene_panel.name = "服务端场景"
    detail_tabs.add_child(scene_panel)
    original_scene_summary = Label.new()
    original_scene_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    scene_panel.add_child(original_scene_summary)
    original_scene_text = TextEdit.new()
    original_scene_text.editable = false
    original_scene_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scene_panel.add_child(original_scene_text)
    var visibility_panel := VBoxContainer.new()
    visibility_panel.name = "显示层"
    original_tabs.add_child(visibility_panel)
    var visibility_grid := GridContainer.new()
    visibility_grid.columns = 2
    visibility_panel.add_child(visibility_grid)
    _add_original_layer_toggle(visibility_grid, "地面", &"ground", true)
    _add_original_layer_toggle(visibility_grid, "建筑", &"buildings", true)
    _add_original_layer_toggle(visibility_grid, "behavior", &"behavior", false)
    _add_original_layer_toggle(visibility_grid, "阻挡", &"blocked", false)
    _add_original_layer_toggle(visibility_grid, "传送", &"warps", true)
    _add_original_layer_toggle(visibility_grid, "NPC", &"npcs", true)
    _add_original_layer_toggle(visibility_grid, "交互物", &"interactives", true)
    _add_original_layer_toggle(visibility_grid, "网格", &"grid", false)
    _add_original_layer_toggle(visibility_grid, "建筑锚点", &"building_anchors", false)
    return panel

func _build_inspector_panel() -> Control:
    var panel := VBoxContainer.new()
    panel.custom_minimum_size.x = 420
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var right_tabs := TabContainer.new()
    inspector_tabs = right_tabs
    right_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_child(right_tabs)
    var list_panel := VBoxContainer.new()
    list_panel.name = "新图列表"
    right_tabs.add_child(list_panel)
    new_map_search = LineEdit.new()
    new_map_search.placeholder_text = "搜索新地图 ID 或名称"
    new_map_search.text_changed.connect(_refresh_new_map_list)
    list_panel.add_child(new_map_search)
    new_map_tree = Tree.new()
    new_map_tree.theme_type_variation = &"MapListTree"
    new_map_tree.columns = 3
    new_map_tree.column_titles_visible = true
    new_map_tree.set_column_title(0, "ID")
    new_map_tree.set_column_title(1, "名称")
    new_map_tree.set_column_title(2, "状态")
    new_map_tree.set_column_expand(0, false)
    new_map_tree.set_column_custom_minimum_width(0, 120)
    new_map_tree.set_column_custom_minimum_width(1, 160)
    new_map_tree.set_column_expand(2, false)
    new_map_tree.set_column_custom_minimum_width(2, 110)
    new_map_tree.hide_root = true
    new_map_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    new_map_tree.gui_input.connect(_on_new_map_tree_gui_input)
    new_map_tree.item_edited.connect(_on_new_map_item_edited)
    list_panel.add_child(new_map_tree)
    _add_button(list_panel, "新建空白/复制左侧原图", _show_new_map_dialog, "创建新地图草稿")
    var settings_panel := VBoxContainer.new()
    settings_panel.name = "实体/服务端场景"
    settings_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    right_tabs.add_child(settings_panel)
    right_tabs.set_tab_title(1, "实体/服务端场景")
    var outer_panel := panel
    panel = settings_panel
    var tabs := TabContainer.new()
    settings_tabs = tabs
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_child(tabs)
    var entity_panel := VBoxContainer.new()
    entity_panel.name = "地图实体"
    entity_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    tabs.add_child(entity_panel)
    entity_split = VSplitContainer.new()
    entity_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entity_panel.add_child(entity_split)
    var entity_list_panel := VBoxContainer.new()
    entity_list_panel.custom_minimum_size.y = 135
    entity_list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entity_split.add_child(entity_list_panel)
    entity_type_picker = OptionButton.new()
    for group in MakeMapDocumentV2.ENTITY_GROUPS:
        entity_type_picker.add_item(ENTITY_NAMES[group])
        entity_type_picker.set_item_metadata(entity_type_picker.item_count - 1, group)
    entity_type_picker.item_selected.connect(_on_entity_type_selected)
    entity_list_panel.add_child(entity_type_picker)
    entity_list = ItemList.new()
    entity_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entity_list.item_selected.connect(_on_entity_selected)
    entity_list_panel.add_child(entity_list)
    npc_tree = Tree.new()
    npc_tree.theme_type_variation = &"MapListTree"
    npc_tree.columns = 3
    npc_tree.column_titles_visible = true
    npc_tree.hide_root = true
    npc_tree.set_column_title(0, "ID")
    npc_tree.set_column_title(1, "名称")
    npc_tree.set_column_title(2, "状态")
    npc_tree.set_column_expand(0, false)
    npc_tree.set_column_custom_minimum_width(0, 70)
    npc_tree.set_column_expand(2, false)
    npc_tree.set_column_custom_minimum_width(2, 100)
    npc_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    npc_tree.item_selected.connect(_on_npc_tree_selected)
    npc_tree.item_edited.connect(_on_npc_tree_edited)
    entity_list_panel.add_child(npc_tree)
    var entity_buttons := HBoxContainer.new()
    entity_list_panel.add_child(entity_buttons)
    add_entity_button = _add_button(entity_buttons, "新增 NPC", _add_entity, "在当前选择格增加实体")
    _add_button(entity_buttons, "删除", _delete_entity, "删除当前实体")
    entity_detail_tabs = TabContainer.new()
    entity_detail_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entity_detail_tabs.tab_changed.connect(_on_entity_detail_tab_changed)
    entity_split.add_child(entity_detail_tabs)
    npc_function_panel = NpcFunctionPanelScript.new()
    npc_function_panel.build_interface()
    npc_function_panel.apply_requested.connect(_apply_npc_function_options)
    npc_function_panel.status_changed.connect(_set_status)
    npc_content_panel = NpcContentPanelScript.new()
    npc_content_panel.name = "NPC 编辑"
    npc_content_panel.frame_catalog = catalog
    npc_content_panel.build_interface(npc_function_panel)
    npc_content_panel.entity_requested.connect(_apply_npc_basic)
    npc_content_panel.options_requested.connect(_apply_npc_function_options)
    npc_content_panel.status_changed.connect(_set_status)
    entity_detail_tabs.add_child(npc_content_panel)
    var json_panel := VBoxContainer.new()
    json_panel.name = "完整 JSON"
    json_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entity_detail_tabs.add_child(json_panel)
    entity_json_edit = CodeEdit.new()
    entity_json_edit.placeholder_text = "选择实体后编辑完整 JSON 对象"
    entity_json_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entity_json_edit.custom_minimum_size.y = 220
    json_panel.add_child(entity_json_edit)
    var json_buttons := HBoxContainer.new()
    json_panel.add_child(json_buttons)
    _add_button(json_buttons, "应用 JSON", _apply_entity_json, "校验并保存当前实体完整 JSON")
    _add_button(json_buttons, "放弃 JSON 改动", _discard_entity_json, "恢复当前已应用的实体内容")
    server_scene_panel = MakeMapServerScenePanelV1.new()
    var scene_scroll := ScrollContainer.new()
    scene_scroll.name = "服务端场景"
    scene_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    tabs.add_child(scene_scroll)
    server_scene_panel.build_interface()
    server_scene_panel.generate_current_requested.connect(_save_current_state)
    server_scene_panel.status_changed.connect(_set_status)
    server_scene_panel.region_draw_requested.connect(_on_encounter_region_draw_requested)
    server_scene_panel.region_selected.connect(_on_encounter_region_selected)
    scene_scroll.add_child(server_scene_panel)
    var visibility_panel := VBoxContainer.new()
    visibility_panel.name = "显示层"
    right_tabs.add_child(visibility_panel)
    var visibility_grid := GridContainer.new()
    visibility_grid.columns = 2
    visibility_panel.add_child(visibility_grid)
    _add_layer_toggle(visibility_grid, "地面", &"ground", true)
    _add_layer_toggle(visibility_grid, "建筑", &"buildings", true)
    _add_layer_toggle(visibility_grid, "behavior", &"behavior", false)
    _add_layer_toggle(visibility_grid, "阻挡", &"blocked", false)
    _add_layer_toggle(visibility_grid, "传送", &"warps", true)
    _add_layer_toggle(visibility_grid, "NPC", &"npcs", true)
    _add_layer_toggle(visibility_grid, "交互物", &"interactives", true)
    _add_layer_toggle(visibility_grid, "网格", &"grid", false)
    _add_layer_toggle(visibility_grid, "建筑锚点", &"building_anchors", false)
    inspector_tabs.tab_changed.connect(_on_inspector_tab_changed)
    settings_tabs.tab_changed.connect(_on_settings_tab_changed)
    var split_settings := ConfigFile.new()
    if split_settings.load("user://make_map_entity_layout.cfg") == OK:
        entity_split.split_offset = int(split_settings.get_value("layout", "entity_split", 0))
    entity_split.dragged.connect(_save_entity_split_offset)
    return outer_panel

func _build_new_map_dialog() -> void:
    new_map_dialog = ConfirmationDialog.new()
    new_map_dialog.title = "新建 v2 地图"
    new_map_dialog.min_size = Vector2i(480, 300)
    var form := GridContainer.new()
    form.columns = 2
    new_map_dialog.add_child(form)
    var definitions := [
        ["地图 ID (可修改)", "map_id", SaMapRuntimeV2.NEW_MAP_MIN_ID, SaMapRuntimeV2.NEW_MAP_MIN_ID, SaMapRuntimeV2.NEW_MAP_MAX_ID],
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
    form.add_child(_label("创建方式"))
    var copy_source := CheckButton.new()
    copy_source.text = "完整复制左侧原图"
    copy_source.toggled.connect(_refresh_copy_warp_preview)
    new_map_fields["copy_source"] = copy_source
    form.add_child(copy_source)
    form.add_child(_label("传送目标预览"))
    copy_warp_preview = TextEdit.new()
    copy_warp_preview.editable = false
    copy_warp_preview.custom_minimum_size = Vector2(310, 125)
    form.add_child(copy_warp_preview)
    new_map_dialog.confirmed.connect(_create_new_map)
    add_child(new_map_dialog)

func _build_crop_map_dialog() -> void:
    crop_map_dialog = ConfirmationDialog.new()
    crop_map_dialog.title = "裁剪新地图"
    crop_map_dialog.min_size = Vector2i(420, 220)
    var form := VBoxContainer.new()
    form.custom_minimum_size.x = 360
    crop_map_dialog.add_child(form)
    var fields_grid := GridContainer.new()
    fields_grid.columns = 2
    form.add_child(fields_grid)
    for definition in [["左上 X", "x"], ["左上 Y", "y"], ["宽度", "width"], ["高度", "height"]]:
        fields_grid.add_child(_label(definition[0]))
        var spin := SpinBox.new()
        spin.min_value = 0
        spin.max_value = 4096
        spin.value_changed.connect(_update_crop_preview.unbind(1))
        crop_fields[definition[1]] = spin
        fields_grid.add_child(spin)
    crop_summary = Label.new()
    crop_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    crop_summary.custom_minimum_size.x = 360
    form.add_child(_label("预览"))
    form.add_child(crop_summary)
    crop_map_dialog.confirmed.connect(_apply_crop_map)
    crop_map_dialog.canceled.connect(_dismiss_crop_map_dialog)
    crop_map_dialog.close_requested.connect(_dismiss_crop_map_dialog)
    add_child(crop_map_dialog)

func _show_crop_map_dialog() -> void:
    if workspace == null or not workspace.is_new_map_id(document.map_id) or not document.is_valid():
        _set_status("只能裁剪右侧已打开的新地图.", true)
        return
    if not _require_applied_entity_changes():
        return
    var suggested := document.suggested_crop_rect()
    (crop_fields["x"] as SpinBox).value = suggested.position.x
    (crop_fields["y"] as SpinBox).value = suggested.position.y
    (crop_fields["width"] as SpinBox).value = suggested.size.x
    (crop_fields["height"] as SpinBox).value = suggested.size.y
    _update_crop_preview()
    crop_map_dialog.popup_centered()

func _crop_rect_from_fields() -> Rect2i:
    return Rect2i(
        int((crop_fields["x"] as SpinBox).value), int((crop_fields["y"] as SpinBox).value),
        int((crop_fields["width"] as SpinBox).value), int((crop_fields["height"] as SpinBox).value)
    )

func _update_crop_preview() -> void:
    var rect := _crop_rect_from_fields()
    canvas.set_crop_preview(rect)
    var result := document.build_cropped_geometry(rect)
    if result.has("error"):
        crop_summary.text = str(result["error"])
        return
    var original_region_count := (server_scene.get_current_encounter().get("regions", []) as Array).size()
    var kept_region_count := server_scene.cropped_encounter_regions(rect).size()
    crop_summary.text = "%dx%d -> %dx%d 格. 黄色轮廓为保留范围; 范围外的阻挡和 behavior 会被丢弃. 遇敌区域保留%d/%d个, 相交区域会截取并平移. 其他地图指向本图的落点需另行检查." % [document.width, document.height, rect.size.x, rect.size.y, kept_region_count, original_region_count]

func _clear_crop_preview() -> void:
    canvas.set_crop_preview(Rect2i())

func _dismiss_crop_map_dialog() -> void:
    crop_map_dialog.hide()
    _clear_crop_preview()

func _apply_crop_map() -> void:
    var rect := _crop_rect_from_fields()
    var cropped := document.build_cropped_geometry(rect)
    _clear_crop_preview()
    if cropped.has("error"):
        _set_status(str(cropped["error"]), true)
        return
    var previous := document.geometry_snapshot()
    var previous_regions := server_scene.get_current_encounter().get("regions", []) as Array
    var cropped_regions := server_scene.cropped_encounter_regions(rect)
    undo_redo.create_action("裁剪地图 %dx%d" % [rect.size.x, rect.size.y])
    undo_redo.add_do_method(_apply_crop_geometry.bind(cropped, cropped_regions))
    undo_redo.add_undo_method(_apply_crop_geometry.bind(previous, previous_regions))
    undo_redo.commit_action()
    _set_status("地图已裁剪到 %dx%d 格. 已发布地图点击保存后更新运行配置." % [document.width, document.height])

func _apply_crop_geometry(snapshot: Dictionary, regions: Array) -> void:
    document.apply_geometry(snapshot)
    server_scene.sync_current_map_size(document)
    assert(server_scene.set_encounter_regions(regions) == OK, server_scene.last_error)
    canvas.selected_coordinate = document.default_position
    canvas.center_on(document.default_position)
    _refresh_entity_list()
    server_scene_panel.refresh()
    _on_coordinate_selected(document.default_position)

func _configure_workspace() -> void:
    var normalized := ProjectSettings.globalize_path(WORKSPACE_ROOT).trim_suffix("/")
    if not FileAccess.file_exists(normalized.path_join("map.workspace.yaml")) or not FileAccess.file_exists(normalized.path_join("frame.atlas.json")):
        _set_status("项目内 v2 地图工作区不完整: %s" % normalized, true)
        return
    var loaded_workspace := SaMapRuntimeV2.open(normalized)
    var error := catalog.configure(loaded_workspace)
    if error != OK:
        _set_status(catalog.last_error, true)
        return
    workspace = loaded_workspace
    _build_npc_name_index()
    var server_error := server_scene.configure(SERVER_CONFIG_ROOT)
    if server_error != OK:
        _set_status(server_scene.last_error, true)
        return
    server_scene_panel.configure(server_scene)
    npc_function_panel.configure(server_scene)
    npc_content_panel.configure()
    var original_scene_error := original_server_scene.configure(SERVER_CONFIG_ROOT)
    if original_scene_error != OK:
        _set_status(original_server_scene.last_error, true)
        return
    workspace_label.text = "%s | maps=%d frames=%d pages=%d" % [WORKSPACE_ROOT, workspace.map_count, workspace.frame_count, workspace.atlas_page_count]
    workspace_label.tooltip_text = normalized
    canvas.set_catalog(catalog)
    original_canvas.set_catalog(catalog)
    if workspace.has_map(DEFAULT_MAP_ID):
        _load_reference_map(DEFAULT_MAP_ID)
    else:
        _refresh_map_tree(palette_search.text)
        _set_status("v2 地图工作区已加载, 请从原图列表双击打开地图.")
    _refresh_new_map_list()

func _load_reference_map(target_map_id: int) -> void:
    if workspace == null or target_map_id >= SaMapRuntimeV2.NEW_MAP_MIN_ID or not workspace.has_map(target_map_id):
        _set_status("原图不存在或不是只读原图区间: %d" % target_map_id, true)
        return
    var next_original := MakeMapDocumentV2.new()
    if next_original.load_workspace_map(workspace, target_map_id) != OK:
        _set_status(next_original.last_error, true)
        return
    original_document = next_original
    original_canvas.set_document(original_document)
    _refresh_original_details()
    _current_map_item_collapsed = true
    _rebuild_layer_frame_counts()
    _refresh_map_tree(palette_search.text)
    _set_status("已打开只读原图 %d" % target_map_id)

func _load_workspace_map(target_map_id: int) -> void:
    if workspace == null or not workspace.is_new_map_id(target_map_id):
        _set_status("仅能编辑100000-200000的新地图.", true)
        return
    if document.map_id == target_map_id:
        return
    if not _save_before_switch():
        return
    var next_document := MakeMapDocumentV2.new()
    var error := next_document.load_workspace_map(workspace, target_map_id)
    if error != OK:
        _set_status(next_document.last_error, true)
        return
    _replace_document(next_document)
    _after_document_loaded("已打开 v2 地图 %d" % target_map_id)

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
    canvas.selected_coordinate = document.default_position
    canvas.center_on(document.default_position)
    _refresh_new_map_list()
    _refresh_entity_list()
    var server_error := server_scene.load_current_map(document)
    if server_error != OK:
        _set_status(server_scene.last_error, true)
        return
    server_scene_panel.refresh()
    _on_document_changed()
    _on_coordinate_selected(document.default_position)
    _set_status(message)

func _create_new_map() -> void:
    if workspace == null:
        _set_status("请先选择 v2 地图工作区.", true)
        return
    var target_map_id := int((new_map_fields["map_id"] as SpinBox).value)
    if not workspace.is_new_map_id(target_map_id):
        _set_status("新地图 ID 必须在100000-200000之间.", true)
        return
    if workspace.has_map(target_map_id):
        _set_status("地图 ID 已存在: %d" % target_map_id, true)
        return
    var copy_source := (new_map_fields["copy_source"] as CheckButton).button_pressed
    var default_ground := int((new_map_fields["ground"] as SpinBox).value)
    if not copy_source and default_ground > 0 and (catalog == null or not catalog.has_frame(default_ground)):
        _set_status("默认地面 frame_id 未登记: %d" % default_ground, true)
        return
    if not _save_before_switch():
        return
    if workspace.has_map(target_map_id):
        _set_status("地图 ID 已存在: %d" % target_map_id, true)
        return
    var next_document := MakeMapDocumentV2.new()
    if copy_source and not original_document.is_valid():
        _set_status("请先在左侧打开要复制的原图.", true)
        return
    var error := next_document.create_empty(
        target_map_id,
        (new_map_fields["display_name"] as LineEdit).text.strip_edges(),
        original_document.width if copy_source else int((new_map_fields["width"] as SpinBox).value),
        original_document.height if copy_source else int((new_map_fields["height"] as SpinBox).value),
        0 if copy_source else default_ground
    )
    if error != OK:
        _set_status(next_document.last_error, true)
        return
    var copied_encounter := {}
    if copy_source:
        next_document.ground_frame_ids = original_document.ground_frame_ids.duplicate()
        next_document.building_frame_ids = original_document.building_frame_ids.duplicate()
        next_document.behavior_layer = original_document.behavior_layer.duplicate()
        next_document.blocked_bits = original_document.blocked_bits.duplicate()
        next_document.default_position = original_document.default_position
        next_document.bgm_markers = original_document.bgm_markers.duplicate(true)
        if next_document.replace_entities(original_document.entities.duplicate(true)) != OK:
            _set_status(next_document.last_error, true)
            return
        if server_scene.load_current_map(original_document) != OK:
            _set_status(server_scene.last_error, true)
            return
        copied_encounter = server_scene.get_current_encounter()
    next_document.project_dir = workspace.get_maps_root().path_join(str(target_map_id))
    _replace_document(next_document)
    _after_document_loaded("已创建 v2 空地图, 点击保存后写入工作区")
    if copy_source:
        if server_scene.set_current_encounter(bool(copied_encounter.get("enabled", false)), copied_encounter.get("enemyGroups", []), copied_encounter.get("regions", [])) != OK:
            _set_status(server_scene.last_error, true)
            return
        server_scene_panel.refresh()
        _set_status("已完整复制原图到新地图草稿, 传送目标保持原值.")

func _save_current_state() -> void:
    if not _require_applied_entity_changes():
        return
    if workspace == null or not workspace.is_new_map_id(document.map_id):
        _set_status("原图只读, 请选择或新建100000-200000的地图.", true)
        return
    var was_published := workspace.is_published(document.map_id)
    var error := save_transaction.save_current_state(document, workspace, server_scene, catalog)
    if error != OK:
        _set_status(save_transaction.last_error, true)
        _refresh_new_map_list()
        return
    _index_current_document_npc_names()
    _refresh_new_map_list()
    _set_status("地图已保存并更新发布版本. 客户端和服务端重启后生效." if was_published else "地图已保存, 当前状态为草稿.")

func _save_project() -> bool:
    if not _require_applied_entity_changes():
        return false
    if workspace == null or not workspace.is_new_map_id(document.map_id):
        _set_status("原图只读, 请选择或新建100000-200000的地图.", true)
        return false
    var error := save_transaction.save_current(document, workspace, server_scene)
    if error != OK:
        _set_status(save_transaction.last_error, true)
        return false
    _index_current_document_npc_names()
    _refresh_new_map_list()
    _set_status("地图编辑内容已保存, 点击保存可更新发布版本." if workspace.is_published(document.map_id) else "地图已保存, 当前状态为草稿.")
    return true

func _save_before_switch() -> bool:
    if not _require_applied_entity_changes():
        return false
    if not document.is_valid() or not (document.is_dirty() or server_scene.is_dirty()):
        return true
    return _save_project()

func _publish_project() -> void:
    if not _require_applied_entity_changes():
        return
    if workspace == null or not workspace.is_new_map_id(document.map_id):
        _set_status("请选择新地图再发布.", true)
        return
    if document.is_dirty() or server_scene.is_dirty() or not workspace.has_map(document.map_id):
        if not _save_project():
            return
    var error := save_transaction.publish_current(document, workspace, server_scene, catalog)
    if error != OK:
        _set_status(save_transaction.last_error, true)
        return
    _refresh_new_map_list()
    _set_status("地图已发布. 客户端和服务端重启后生效.")

func _withdraw_project() -> void:
    if not _require_applied_entity_changes():
        return
    if workspace == null or not workspace.is_new_map_id(document.map_id):
        _set_status("请选择新地图再撤回.", true)
        return
    var error := save_transaction.withdraw_current(document, workspace, server_scene)
    if error != OK:
        _set_status(save_transaction.last_error, true)
        return
    _refresh_new_map_list()
    _set_status("地图已撤回为草稿. 客户端和服务端重启后生效.")

func _refresh_new_map_list(_query: String = "") -> void:
    if new_map_tree == null:
        return
    var selected_item := new_map_tree.get_selected()
    var selected_map_id := int(selected_item.get_metadata(0)) if selected_item != null else 0
    new_map_tree.clear()
    var root := new_map_tree.create_item()
    if workspace == null:
        return
    var query := new_map_search.text.strip_edges().to_lower() if new_map_search != null else ""
    var colors := SHARED_THEME.palette()
    for metadata in workspace.map_catalog:
        var map_id := int(metadata["map_id"])
        if not workspace.is_new_map_id(map_id):
            continue
        var display_name := str(metadata["display_name"])
        if not query.is_empty() and not str(map_id).contains(query) and not display_name.to_lower().contains(query):
            continue
        var item := new_map_tree.create_item(root)
        var published := workspace.is_published(map_id)
        var pending := _has_unpublished_changes(map_id) if published else false
        item.set_text(0, str(map_id))
        item.set_text(1, display_name)
        item.set_editable(0, true)
        item.set_editable(1, true)
        item.set_tooltip_text(0, "双击打开地图; 选中后按 Enter 修改 ID, 已发布地图须先撤回为草稿.")
        item.set_tooltip_text(1, "双击打开地图; 选中后按 Enter 修改名称.")
        var status_color: Color = colors["success_text"] if published else colors["warning_text"]
        item.set_custom_color(0, status_color)
        item.set_custom_color(1, status_color)
        item.set_metadata(0, map_id)
        item.set_cell_mode(2, TreeItem.CELL_MODE_RANGE)
        item.set_text(2, ",".join(["已发布*", "草稿", "删除"] if pending else NEW_MAP_STATUS_LABELS))
        item.set_range_config(2, 0, NEW_MAP_STATUS_LABELS.size() - 1, 1.0)
        item.set_range(2, NEW_MAP_STATUS_PUBLISHED if published else NEW_MAP_STATUS_DRAFT)
        item.set_custom_color(2, status_color)
        item.set_editable(2, true)
        item.set_tooltip_text(2, "* 有未发布修改. 选择已发布、草稿或删除; 删除前会再次确认." if pending else "选择已发布、草稿或删除; 删除前会再次确认.")
        if map_id == selected_map_id:
            item.select(0)
    if document.is_valid() and workspace.is_new_map_id(document.map_id):
        save_button.disabled = false
        var needs_save := document.is_dirty() or server_scene.is_dirty() or (workspace.is_published(document.map_id) and _has_unpublished_changes(document.map_id))
        save_button.theme_type_variation = SHARED_THEME.ACTION_VARIATIONS[SHARED_THEME.ACTION_NEEDS] if needs_save else SHARED_THEME.ACTION_VARIATIONS[SHARED_THEME.ACTION_COMPLETE]
        withdraw_button.disabled = not workspace.is_published(document.map_id)
    else:
        save_button.disabled = true
        withdraw_button.disabled = true

func _has_unpublished_changes(map_id: int) -> bool:
    var source_dir := workspace.get_map_project_dir(map_id)
    var published_dir := workspace.root_path.path_join(SaMapRuntimeV2.PUBLISHED_DIR).path_join("maps").path_join(str(map_id))
    for filename in ["map.source.bin", "map.project.yaml", "map.encounter.json"]:
        if FileAccess.get_sha256(source_dir.path_join(filename)) != FileAccess.get_sha256(published_dir.path_join(filename)):
            return true
    var source_document := MakeMapDocumentV2.new()
    if source_document.load_project(source_dir) != OK or source_document._entity_yaml_text(true) != FileAccess.get_file_as_string(published_dir.path_join("map.entity.yaml")):
        return true
    if document.map_id == map_id and (document.is_dirty() or server_scene.is_dirty()):
        return true
    return false

func _on_new_map_tree_gui_input(event: InputEvent) -> void:
    if event is not InputEventMouseButton:
        return
    var click := event as InputEventMouseButton
    if not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
        return
    var item := new_map_tree.get_item_at_position(click.position)
    var column := new_map_tree.get_column_at_position(click.position)
    if item == null or column < 0:
        return
    if click.double_click:
        new_map_tree.accept_event()
        item.select(column)
        call_deferred("_load_workspace_map", int(item.get_metadata(0)))
    elif column < 2:
        # 阻止已选中的可编辑单元格在双击第一下弹出编辑器; Enter 仍可编辑所选单元格.
        new_map_tree.accept_event()
        item.select(column)
        new_map_tree.grab_focus()

func _on_new_map_item_edited() -> void:
    var item := new_map_tree.get_edited()
    if item == null:
        return
    var map_id := int(item.get_metadata(0))
    var column := new_map_tree.get_edited_column()
    if column == 2:
        call_deferred("_apply_new_map_status", map_id, int(item.get_range(2)))
    elif column == 0 or column == 1:
        call_deferred("_apply_new_map_field_edit", map_id, column, item.get_text(column))

func _apply_new_map_status(map_id: int, status_index: int) -> void:
    if workspace == null or not workspace.is_new_map_id(map_id) or not workspace.has_map(map_id):
        _set_status("新地图不存在或ID不在允许范围.", true)
        _refresh_new_map_list()
        return
    if status_index < NEW_MAP_STATUS_PUBLISHED or status_index > NEW_MAP_STATUS_DELETE:
        _set_status("新地图状态非法.", true)
        _refresh_new_map_list()
        return
    if status_index == NEW_MAP_STATUS_DELETE:
        pending_delete_map_id = map_id
        delete_map_dialog.dialog_text = "确定删除地图 %d 吗? 草稿、发布快照和服务端场景都会删除, 此操作不可撤销." % map_id
        delete_map_dialog.popup_centered()
        return
    if status_index == NEW_MAP_STATUS_DRAFT and not workspace.is_published(map_id):
        _refresh_new_map_list()
        return
    _load_workspace_map(map_id)
    if document.map_id != map_id:
        _refresh_new_map_list()
        return
    if status_index == NEW_MAP_STATUS_PUBLISHED:
        _publish_project()
    elif status_index == NEW_MAP_STATUS_DRAFT:
        _withdraw_project()
    _refresh_new_map_list()

func _delete_map_confirmed() -> void:
    if not _require_applied_entity_changes():
        _refresh_new_map_list()
        return
    var map_id := pending_delete_map_id
    pending_delete_map_id = 0
    if workspace == null or not workspace.is_new_map_id(map_id) or not workspace.has_map(map_id):
        _set_status("待删除的新地图不存在.", true)
        _refresh_new_map_list()
        return
    var error := save_transaction.delete_map(map_id, workspace, server_scene)
    if error != OK:
        _set_status(save_transaction.last_error, true)
        _refresh_new_map_list()
        return
    _npc_names_by_map_id.erase(map_id)
    if document.map_id == map_id:
        _replace_document(MakeMapDocumentV2.new())
        server_scene.clear_current_map()
        undo_redo.clear_history()
        _refresh_entity_list()
        server_scene_panel.refresh()
        _on_document_changed()
    _refresh_new_map_list()
    _set_status("新地图 %d 已删除. 客户端和服务端重启后生效." % map_id)

func _apply_new_map_field_edit(old_id: int, column: int, raw_value: String) -> void:
    if not _require_applied_entity_changes():
        _refresh_new_map_list()
        return
    if workspace == null or not workspace.is_new_map_id(old_id) or not workspace.has_map(old_id):
        _set_status("待编辑的新地图不存在.", true)
        _refresh_new_map_list()
        return
    var new_id := old_id
    var new_name := str(workspace.get_map_metadata(old_id)["display_name"])
    if column == 0:
        var id_text := raw_value.strip_edges()
        if not id_text.is_valid_int():
            _set_status("地图 ID 必须是100000-200000之间的整数.", true)
            _refresh_new_map_list()
            return
        new_id = int(id_text)
    elif column == 1:
        new_name = raw_value.strip_edges()
    else:
        _refresh_new_map_list()
        return
    if workspace == null or not workspace.is_new_map_id(old_id) or not workspace.is_new_map_id(new_id) or new_name.is_empty():
        _set_status("地图 ID 或名称非法.", true)
        _refresh_new_map_list()
        return
    if new_id != old_id and workspace.has_map(new_id):
        _set_status("目标地图 ID 已存在: %d" % new_id, true)
        _refresh_new_map_list()
        return
    if new_id == old_id and new_name == str(workspace.get_map_metadata(old_id)["display_name"]):
        _refresh_new_map_list()
        return
    _load_workspace_map(old_id)
    if document.map_id != old_id:
        _refresh_new_map_list()
        return
    if new_id == old_id:
        if document.set_display_name(new_name) != OK:
            _set_status(document.last_error, true)
            _refresh_new_map_list()
            return
        _save_project()
        _refresh_new_map_list()
        return
    if not _save_before_switch():
        _refresh_new_map_list()
        return
    var error := save_transaction.rename_draft_map(old_id, new_id, new_name, workspace, server_scene)
    if error != OK:
        _set_status(save_transaction.last_error, true)
        _refresh_new_map_list()
        return
    _npc_names_by_map_id.erase(old_id)
    _load_workspace_map(new_id)
    _index_current_document_npc_names()
    _refresh_new_map_list()
    _set_status("地图 ID 已改为 %d, 请重新发布后再用于游戏." % new_id)

func _set_view_mode(mode: int) -> void:
    view_mode = mode
    center_split.get_child(0).visible = mode != 2
    center_split.get_child(1).visible = mode != 1

func _show_both_canvases() -> void:
    _set_view_mode(0)

func _show_original_canvas() -> void:
    _set_view_mode(1)

func _show_new_canvas() -> void:
    _set_view_mode(2)

func _on_original_coordinate_selected(coordinate: Vector2i) -> void:
    if link_views and document.is_valid_coordinate(coordinate):
        canvas.selected_coordinate = coordinate
        canvas.queue_redraw()
    _on_coordinate_selected(coordinate)

func _refresh_original_details() -> void:
    if not original_document.is_valid():
        original_info_label.text = "尚未打开原图."
        original_entity_list.clear()
        original_entity_json.text = ""
        original_scene_summary.text = ""
        original_scene_text.text = ""
        return
    original_info_label.text = "ID: %d  %s\n尺寸: %d x %d  出生格: (%d,%d)\nBGM 标记: %d  NPC: %d  传送: %d  交互物: %d" % [
        original_document.map_id, original_document.display_name, original_document.width, original_document.height,
        original_document.default_position.x, original_document.default_position.y, original_document.bgm_markers.size(),
        original_document.get_entities(&"npcs").size(), original_document.get_entities(&"warps").size(),
        original_document.get_entities(&"interactives").size(),
    ]
    _refresh_original_entity_list()
    var scene_path := original_server_scene.scene_file_path(original_document.map_id)
    original_scene_text.text = FileAccess.get_file_as_string(scene_path) if FileAccess.file_exists(scene_path) else "此原图没有独立服务端场景配置."
    var scene_error := original_server_scene.load_current_map(original_document)
    if scene_error != OK:
        original_scene_summary.text = "场景配置读取失败: %s" % original_server_scene.last_error
        return
    var encounter := original_server_scene.get_current_encounter()
    original_scene_summary.text = "遇敌: %s  敌人组: %d\n场景文件: %s" % [
        "开启" if bool(encounter.get("enabled", false)) else "关闭",
        (encounter.get("enemyGroups", []) as Array).size(), scene_path,
    ]

func _refresh_original_entity_list() -> void:
    original_entity_list.clear()
    original_entity_json.text = ""
    if not original_document.is_valid():
        return
    var group := StringName(str(original_entity_type_picker.get_item_metadata(original_entity_type_picker.selected)))
    for index in range(original_document.get_entities(group).size()):
        var entity := original_document.get_entities(group)[index] as Dictionary
        original_entity_list.add_item("#%d [%d] %s (%d,%d)" % [
            index, int(entity.get("id", 0)), str(entity.get("name", "")),
            int(entity.get("x", -1)), int(entity.get("y", -1)),
        ])

func _on_original_entity_type_selected(_index: int) -> void:
    _refresh_original_entity_list()

func _on_original_entity_selected(index: int) -> void:
    var group := StringName(str(original_entity_type_picker.get_item_metadata(original_entity_type_picker.selected)))
    var entity := original_document.get_entities(group)[index] as Dictionary
    original_entity_json.text = JSON.stringify(entity, "  ")
    var coordinate := Vector2i(int(entity.get("x", 0)), int(entity.get("y", 0)))
    original_canvas.selected_coordinate = coordinate
    original_canvas.center_on(coordinate)
    _on_original_coordinate_selected(coordinate)

func _on_original_transform_changed() -> void:
    if link_views and document.is_valid():
        _copy_canvas_transform(original_canvas, canvas)

func _on_new_transform_changed() -> void:
    if link_views and original_document.is_valid():
        _copy_canvas_transform(canvas, original_canvas)

func _copy_canvas_transform(source: MakeMapCanvasV2, target: MakeMapCanvasV2) -> void:
    var center := source.screen_to_coordinate(source.size * 0.5)
    if center.x < 0:
        center = source.selected_coordinate
    center.x = clampi(center.x, 0, target.document.width - 1)
    center.y = clampi(center.y, 0, target.document.height - 1)
    target.zoom = source.zoom
    target.pan_offset = target.size * 0.5 - target.document.map_anchor(center) * target.zoom
    target.queue_redraw()

func _on_cell_edit_requested(layer: int, coordinate: Vector2i, value: int) -> void:
    if workspace == null or not workspace.is_new_map_id(document.map_id):
        _set_status("原图只读.", true)
        return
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
    if workspace == null:
        return
    var root := map_tree.create_item()
    var normalized := query.strip_edges().to_lower()
    for metadata in workspace.map_catalog:
        var map_id := int(metadata["map_id"])
        if map_id >= SaMapRuntimeV2.NEW_MAP_MIN_ID:
            continue
        var is_current := original_document.is_valid() and original_document.map_id == map_id
        var metadata_matches := normalized.is_empty() \
            or str(map_id).contains(normalized) \
            or str(metadata["display_name"]).to_lower().contains(normalized) \
            or _map_npc_name_matches(map_id, normalized)
        if not metadata_matches and not (is_current and _current_map_frames_match(normalized)):
            continue
        _add_map_tree_item(root, metadata, is_current)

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
        preview_label.text = "没有符合条件的地图、NPC或 frame_id."

func _build_npc_name_index() -> void:
    _npc_names_by_map_id.clear()
    for metadata in workspace.map_catalog:
        var map_id := int(metadata["map_id"])
        var entity_path := workspace.get_map_project_dir(map_id).path_join("map.entity.yaml")
        var parsed = YAML.parse(FileAccess.get_file_as_string(entity_path))
        if parsed.has_error():
            push_error("地图 NPC 搜索索引解析失败: %s, %s" % [entity_path, parsed.get_error()])
            continue
        var data = parsed.get_data()
        if data is Array and not data.is_empty():
            data = data[0]
        if data is not Dictionary:
            push_error("地图 NPC 搜索索引根节点不是对象: %s" % entity_path)
            continue
        var names := PackedStringArray()
        var raw_npcs = (data as Dictionary).get("npcs", [])
        if raw_npcs is Array:
            for raw_npc in raw_npcs as Array:
                if raw_npc is Dictionary:
                    var npc_name := str((raw_npc as Dictionary).get("name", "")).strip_edges().to_lower()
                    if not npc_name.is_empty():
                        names.append(npc_name)
        _npc_names_by_map_id[map_id] = names

func _map_npc_name_matches(map_id: int, query: String) -> bool:
    if query.is_empty():
        return false
    # 当前地图可能包含尚未保存的NPC改名,必须优先查询编辑内存而不是启动时索引.
    if original_document.is_valid() and original_document.map_id == map_id:
        for raw_npc in original_document.get_entities(&"npcs"):
            if str((raw_npc as Dictionary).get("name", "")).to_lower().contains(query):
                return true
        return false
    for npc_name in _npc_names_by_map_id.get(map_id, PackedStringArray()) as PackedStringArray:
        if npc_name.contains(query):
            return true
    return false

func _index_current_document_npc_names() -> void:
    if not document.is_valid():
        return
    var names := PackedStringArray()
    for raw_npc in document.get_entities(&"npcs"):
        var npc_name := str((raw_npc as Dictionary).get("name", "")).strip_edges().to_lower()
        if not npc_name.is_empty():
            names.append(npc_name)
    _npc_names_by_map_id[document.map_id] = names

func _add_map_tree_item(parent: TreeItem, metadata: Dictionary, is_current: bool) -> void:
    var map_id := int(metadata["map_id"])
    var display_name := original_document.display_name if is_current else str(metadata["display_name"])
    var width := original_document.width if is_current else int(metadata["width"])
    var height := original_document.height if is_current else int(metadata["height"])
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
            var map_metadata := workspace.get_map_metadata(map_id) if workspace.has_map(map_id) else {
                "display_name": original_document.display_name,
                "width": original_document.width,
                "height": original_document.height,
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
        if not original_document.is_valid() or original_document.map_id != map_id:
            _load_reference_map(map_id)
    else:
        _on_map_tree_item_selected()

func _on_map_tree_item_collapsed(item: TreeItem) -> void:
    var raw_metadata = item.get_metadata(0)
    if raw_metadata is not Dictionary:
        return
    var metadata := raw_metadata as Dictionary
    if str(metadata.get("kind", "")) == TREE_KIND_MAP and int(metadata.get("map_id", 0)) == original_document.map_id:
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
        var highlight_error := original_canvas.set_frame_highlight(layer, frame_id)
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
        if original_canvas.edit_layer == MakeMapDocumentV2.Layer.GROUND or original_canvas.edit_layer == MakeMapDocumentV2.Layer.BUILDING:
            brush_spin.value = frame_id

func _clear_frame_highlight() -> void:
    if original_canvas != null:
        original_canvas.clear_frame_highlight()

func _frame_tree_label(frame_id: int, count: int) -> String:
    return "%d · 引用 %d次" % [frame_id, count]

func _refresh_entity_list(select_index: int = -1) -> void:
    _refreshing_npc_tree = true
    entity_list.clear()
    npc_tree.clear()
    entity_json_edit.text = ""
    _entity_json_baseline = ""
    _selected_entity_index = -1
    _entity_group_picker_index = entity_type_picker.selected
    npc_content_panel.clear_entity()
    var is_npc := _current_entity_group() == &"npcs"
    entity_list.visible = not is_npc
    npc_tree.visible = is_npc
    add_entity_button.text = "新增 NPC" if is_npc else "增加"
    entity_detail_tabs.set_tab_hidden(0, not is_npc)
    _restoring_entity_tab = true
    entity_detail_tabs.current_tab = 0 if is_npc else 1
    _entity_detail_tab_index = entity_detail_tabs.current_tab
    _restoring_entity_tab = false
    if not document.is_valid():
        _refreshing_npc_tree = false
        return
    var group := _current_entity_group()
    var items := document.get_entities(group)
    var npc_root := npc_tree.create_item() if is_npc else null
    for index in range(items.size()):
        var entity := items[index] as Dictionary
        var label := "#%d [%d] %s (%d,%d)" % [index, int(entity.get("id", 0)), str(entity.get("name", "")), int(entity.get("x", -1)), int(entity.get("y", -1))]
        entity_list.add_item(label)
        entity_list.set_item_metadata(index, index)
        if is_npc:
            var row := npc_tree.create_item(npc_root)
            row.set_text(0, str(entity.get("id", 0)))
            row.set_text(1, str(entity.get("name", "")))
            row.set_metadata(0, index)
            row.set_editable(1, workspace != null and workspace.is_new_map_id(document.map_id))
            row.set_cell_mode(2, TreeItem.CELL_MODE_RANGE)
            row.set_text(2, "已发布,草稿,删除")
            row.set_range_config(2, 0, 2, 1.0)
            row.set_range(2, 0 if bool(entity.get("published", true)) else 1)
            row.set_editable(2, true)
    if select_index >= 0 and select_index < items.size():
        entity_list.select(select_index)
        if is_npc:
            _select_npc_tree_item(select_index)
        _refreshing_npc_tree = false
        _on_entity_selected(select_index)
    else:
        _refreshing_npc_tree = false

func _on_entity_selected(list_index: int) -> void:
    var entity_index := int(entity_list.get_item_metadata(list_index))
    if _selected_entity_index != entity_index and not _require_applied_entity_changes():
        if _selected_entity_index >= 0:
            entity_list.select(_selected_entity_index)
            _select_npc_tree_item(_selected_entity_index)
        return
    if _selected_entity_index == entity_index and _has_pending_entity_changes():
        return
    var entity := document.get_entities(_current_entity_group())[entity_index] as Dictionary
    _selected_entity_index = entity_index
    _entity_json_baseline = JSON.stringify(entity, "  ")
    entity_json_edit.text = _entity_json_baseline
    if _current_entity_group() == &"npcs":
        npc_content_panel.load_entity(entity, workspace != null and workspace.is_new_map_id(document.map_id))
    var coordinate := Vector2i(int(entity["x"]), int(entity["y"]))
    canvas.selected_coordinate = coordinate
    _on_coordinate_selected(coordinate)
    canvas.queue_redraw()

func _select_npc_tree_item(index: int) -> void:
    var row := npc_tree.get_root().get_first_child() if npc_tree.get_root() != null else null
    while row != null:
        if int(row.get_metadata(0)) == index:
            row.select(0)
            return
        row = row.get_next()

func _on_npc_tree_selected() -> void:
    if _refreshing_npc_tree:
        return
    var row := npc_tree.get_selected()
    if row == null:
        return
    var index := int(row.get_metadata(0))
    entity_list.select(index)
    _on_entity_selected(index)

func _on_npc_tree_edited() -> void:
    var row := npc_tree.get_edited()
    if row == null:
        return
    var index := int(row.get_metadata(0))
    var original := document.get_entities(&"npcs")[index] as Dictionary
    if npc_tree.get_edited_column() == 1:
        var name := row.get_text(1).strip_edges()
        if name.is_empty() or not _require_applied_entity_changes():
            row.set_text(1, str(original.get("name", "")))
            if name.is_empty():
                _set_status("NPC 名称不能为空.", true)
            return
        if name == str(original.get("name", "")):
            return
        var renamed := document.entities.duplicate(true)
        (renamed[&"npcs"] as Array)[index]["name"] = name
        if not _commit_entity_snapshot(renamed, "修改 NPC 名称", index):
            row.set_text(1, str(original.get("name", "")))
        return
    if npc_tree.get_edited_column() != 2:
        return
    if not _require_applied_entity_changes():
        row.set_range(2, 0 if bool(original.get("published", true)) else 1)
        return
    var status := int(row.get_range(2))
    if status == 2:
        pending_delete_entity_id = int((document.get_entities(&"npcs")[index] as Dictionary)["id"])
        delete_entity_dialog.dialog_text = "确定删除 NPC %d 吗? 保存已发布地图后会从游戏中移除." % pending_delete_entity_id
        delete_entity_dialog.popup_centered()
        return
    var after := document.entities.duplicate(true)
    (after[&"npcs"] as Array)[index]["published"] = status == 0
    _commit_entity_snapshot(after, "修改 NPC 发布状态", index)

func _delete_npc_confirmed() -> void:
    var npcs := document.get_entities(&"npcs")
    for index in range(npcs.size()):
        if int((npcs[index] as Dictionary).get("id", 0)) == pending_delete_entity_id:
            entity_list.select(index)
            _perform_delete_entity()
            break
    pending_delete_entity_id = 0

func _on_delete_npc_cancelled() -> void:
    pending_delete_entity_id = 0
    _refresh_entity_list(_selected_entity_index)

func _save_entity_split_offset(offset: int) -> void:
    var settings := ConfigFile.new()
    settings.load("user://make_map_entity_layout.cfg")
    settings.set_value("layout", "entity_split", offset)
    settings.save("user://make_map_entity_layout.cfg")

func _add_entity() -> void:
    if not _require_applied_entity_changes():
        return
    if workspace == null or not workspace.is_new_map_id(document.map_id):
        _set_status("原图只读.", true)
        return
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
        entity["functionOptions"] = []
        entity["published"] = false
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
    if npc_content_panel.has_pending_changes():
        _set_status("请先应用或放弃功能编辑改动.", true)
        return
    if workspace == null or not workspace.is_new_map_id(document.map_id):
        _set_status("原图只读.", true)
        return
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

func _discard_entity_json() -> void:
    entity_json_edit.text = _entity_json_baseline

func _apply_npc_function_options(options: Array) -> void:
    if workspace == null or not workspace.is_new_map_id(document.map_id) or _current_entity_group() != &"npcs":
        _set_status("请先选择新图 NPC.", true)
        return
    var selected := entity_list.get_selected_items()
    if selected.is_empty():
        _set_status("请先选择 NPC.", true)
        return
    var entity_index := int(entity_list.get_item_metadata(selected[0]))
    var after := document.entities.duplicate(true)
    var entity := (after[&"npcs"] as Array)[entity_index] as Dictionary
    entity["functionOptions"] = options.duplicate(true)
    _commit_entity_snapshot(after, "修改 NPC 功能", entity_index)

func _apply_npc_basic(entity: Dictionary) -> void:
    if workspace == null or not workspace.is_new_map_id(document.map_id) or _current_entity_group() != &"npcs":
        _set_status("请先选择新图 NPC.", true)
        return
    if _selected_entity_index < 0:
        _set_status("请先选择 NPC.", true)
        return
    var after := document.entities.duplicate(true)
    (after[&"npcs"] as Array)[_selected_entity_index] = entity.duplicate(true)
    _commit_entity_snapshot(after, "修改 NPC 基本信息", _selected_entity_index)

func _delete_entity() -> void:
    if not _require_applied_entity_changes():
        return
    if workspace == null or not workspace.is_new_map_id(document.map_id):
        _set_status("原图只读.", true)
        return
    var selected := entity_list.get_selected_items()
    if selected.is_empty():
        _set_status("请先选择实体.", true)
        return
    if _current_entity_group() == &"npcs":
        var selected_npc := document.get_entities(&"npcs")[int(entity_list.get_item_metadata(selected[0]))] as Dictionary
        pending_delete_entity_id = int(selected_npc["id"])
        delete_entity_dialog.dialog_text = "确定删除 NPC %d 吗? 保存已发布地图后会从游戏中移除." % pending_delete_entity_id
        delete_entity_dialog.popup_centered()
        return
    _perform_delete_entity()

func _perform_delete_entity() -> void:
    var selected := entity_list.get_selected_items()
    if selected.is_empty():
        return
    var group := _current_entity_group()
    var entity_index := int(entity_list.get_item_metadata(selected[0]))
    var after := document.entities.duplicate(true)
    (after[group] as Array).remove_at(entity_index)
    _commit_entity_snapshot(after, "删除%s" % ENTITY_NAMES[group])

func _commit_entity_snapshot(after: Dictionary, action_name: String, select_index: int = -1) -> bool:
    var before := document.entities.duplicate(true)
    var validation_document := MakeMapDocumentV2.new()
    validation_document.map_id = document.map_id
    validation_document.width = document.width
    validation_document.height = document.height
    if validation_document.replace_entities(after, false) != OK:
        _set_status(validation_document.last_error, true)
        return false
    undo_redo.create_action(action_name)
    undo_redo.add_do_method(document.replace_entities.bind(after, true))
    undo_redo.add_undo_method(document.replace_entities.bind(before, true))
    undo_redo.commit_action()
    _refresh_entity_list(select_index)
    if not palette_search.text.strip_edges().is_empty():
        _refresh_map_tree(palette_search.text)
    return true

func _has_pending_entity_changes() -> bool:
    return npc_content_panel.has_pending_changes() or (_selected_entity_index >= 0 and entity_json_edit.text != _entity_json_baseline)

func _require_applied_entity_changes() -> bool:
    if not _has_pending_entity_changes():
        return true
    _set_status("当前实体有未应用改动, 请先应用或放弃.", true)
    return false

func _on_entity_detail_tab_changed(tab_index: int) -> void:
    if _restoring_entity_tab:
        return
    if not _require_applied_entity_changes():
        _restoring_entity_tab = true
        entity_detail_tabs.current_tab = _entity_detail_tab_index
        _restoring_entity_tab = false
        return
    _entity_detail_tab_index = tab_index

func _on_inspector_tab_changed(tab_index: int) -> void:
    if _restoring_inspector_tab:
        return
    if not _require_applied_entity_changes():
        _restoring_inspector_tab = true
        inspector_tabs.current_tab = _inspector_tab_index
        _restoring_inspector_tab = false
        return
    _inspector_tab_index = tab_index

func _on_settings_tab_changed(tab_index: int) -> void:
    if _restoring_settings_tab:
        return
    if not _require_applied_entity_changes():
        _restoring_settings_tab = true
        settings_tabs.current_tab = _settings_tab_index
        _restoring_settings_tab = false
        return
    _settings_tab_index = tab_index

func _current_entity_group() -> StringName:
    return StringName(str(entity_type_picker.get_item_metadata(entity_type_picker.selected)))

func _on_entity_type_selected(_index: int) -> void:
    if not _require_applied_entity_changes():
        entity_type_picker.select(_entity_group_picker_index)
        return
    _refresh_entity_list()

func _on_tool_selected(index: int) -> void:
    canvas.tool_mode = tool_picker.get_item_id(index)

func _on_layer_selected(index: int) -> void:
    canvas.edit_layer = layer_picker.get_item_id(index)
    original_canvas.edit_layer = canvas.edit_layer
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
    if link_views and original_document.is_valid_coordinate(coordinate):
        original_canvas.selected_coordinate = coordinate
        original_canvas.queue_redraw()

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
    if not original_document.is_valid():
        return
    for frame_id in original_document.ground_frame_ids:
        _increase_frame_count(MakeMapDocumentV2.Layer.GROUND, frame_id)
    for frame_id in original_document.building_frame_ids:
        _increase_frame_count(MakeMapDocumentV2.Layer.BUILDING, frame_id)

func _increase_frame_count(layer: int, frame_id: int) -> void:
    if frame_id <= 0:
        return
    var counts := _layer_frame_counts[layer] as Dictionary
    counts[frame_id] = int(counts.get(frame_id, 0)) + 1

func _on_document_cell_value_changed(_layer: int, _coordinate: Vector2i, _old_value: int, _new_value: int) -> void:
    # 左侧frame引用只属于只读原图, 新图编辑不修改该索引.
    pass

func _on_document_changed() -> void:
    if document == null or not document.is_valid():
        document_label.text = "未选择新地图"
        return
    document_label.text = "%s | %d | %dx%d%s" % [
        document.display_name,
        document.map_id,
        document.width,
        document.height,
        " *" if document.is_dirty() or server_scene.is_dirty() else "",
    ]
    _refresh_new_map_list()

func _on_document_dirty_changed(_dirty: bool) -> void:
    _on_document_changed()

func _on_server_scene_changed() -> void:
    if canvas != null:
        canvas.set_encounter_regions(server_scene.get_current_encounter().get("regions", []), server_scene_panel.selected_region_index if server_scene_panel != null else -1)
    _on_document_changed()

func _on_encounter_region_draw_requested(index: int) -> void:
    if document == null or not document.is_valid() or workspace == null or not workspace.is_new_map_id(document.map_id):
        _set_status("请先打开可编辑的新地图.", true)
        return
    _drawing_encounter_region_index = index
    if not canvas.is_visible_in_tree():
        _show_new_canvas()
    canvas.begin_encounter_region_draw()
    _set_status("在新地图画布上拖拽区域的两个角.")

func _on_encounter_region_drawn(rect: Rect2i) -> void:
    var requested_index := _drawing_encounter_region_index
    _drawing_encounter_region_index = -1
    var regions := (server_scene.get_current_encounter().get("regions", []) as Array).duplicate(true)
    var region := {"x": rect.position.x, "y": rect.position.y, "width": rect.size.x, "height": rect.size.y, "enabled": false, "enemyGroups": []}
    var index := requested_index
    if index >= 0 and index < regions.size():
        var previous := regions[index] as Dictionary
        region["enabled"] = previous["enabled"]
        region["enemyGroups"] = (previous["enemyGroups"] as Array).duplicate(true)
        regions[index] = region
    else:
        index = regions.size()
        regions.append(region)
    if server_scene.set_encounter_regions(regions) != OK:
        _set_status(server_scene.last_error, true)
        return
    server_scene_panel.select_region(index)

func _on_encounter_region_selected(index: int) -> void:
    canvas.set_encounter_regions(server_scene.get_current_encounter().get("regions", []), index)

func _on_server_scene_dirty_changed(_dirty: bool) -> void:
    _on_document_changed()

func _center_canvas() -> void:
    canvas.center_on(canvas.selected_coordinate if document.is_valid_coordinate(canvas.selected_coordinate) else document.default_position)

func _undo() -> void:
    if not _require_applied_entity_changes():
        return
    if undo_redo.has_undo():
        undo_redo.undo()
        _refresh_entity_list()
        server_scene_panel.refresh()
        if not palette_search.text.strip_edges().is_empty():
            _refresh_map_tree(palette_search.text)

func _redo() -> void:
    if not _require_applied_entity_changes():
        return
    if undo_redo.has_redo():
        undo_redo.redo()
        _refresh_entity_list()
        server_scene_panel.refresh()
        if not palette_search.text.strip_edges().is_empty():
            _refresh_map_tree(palette_search.text)

func _autosave() -> void:
    if not _has_pending_entity_changes() and (document.is_dirty() or server_scene.is_dirty()) and not document.project_dir.is_empty():
        _save_project()

func _show_new_map_dialog() -> void:
    if workspace != null:
        var suggested_id := SaMapRuntimeV2.NEW_MAP_MIN_ID
        for metadata in workspace.map_catalog:
            var map_id := int(metadata["map_id"])
            if workspace.is_new_map_id(map_id):
                suggested_id = maxi(suggested_id, map_id + 1)
        if document.is_valid() and workspace.is_new_map_id(document.map_id) and not workspace.has_map(document.map_id):
            suggested_id = maxi(suggested_id, document.map_id + 1)
        if suggested_id > SaMapRuntimeV2.NEW_MAP_MAX_ID:
            suggested_id = SaMapRuntimeV2.NEW_MAP_MIN_ID
            while suggested_id <= SaMapRuntimeV2.NEW_MAP_MAX_ID and (workspace.has_map(suggested_id) or document.is_valid() and document.map_id == suggested_id):
                suggested_id += 1
        if suggested_id > SaMapRuntimeV2.NEW_MAP_MAX_ID:
            _set_status("新地图 ID 区间已用满.", true)
            return
        (new_map_fields["map_id"] as SpinBox).value = suggested_id
    _refresh_copy_warp_preview((new_map_fields["copy_source"] as CheckButton).button_pressed)
    new_map_dialog.popup_centered()

func _refresh_copy_warp_preview(copy_enabled: bool) -> void:
    if copy_warp_preview == null:
        return
    for field_name in ["width", "height", "ground"]:
        (new_map_fields[field_name] as SpinBox).editable = not copy_enabled
    if not copy_enabled or not original_document.is_valid():
        copy_warp_preview.text = "请先打开左侧原图." if copy_enabled else "空白新建不包含传送点."
        return
    var copied_map_id := SaMapRuntimeV2.NEW_MAP_MIN_ID + original_document.map_id
    (new_map_fields["map_id"] as SpinBox).value = copied_map_id
    (new_map_fields["width"] as SpinBox).value = original_document.width
    (new_map_fields["height"] as SpinBox).value = original_document.height
    (new_map_fields["display_name"] as LineEdit).text = original_document.display_name
    (new_map_fields["ground"] as SpinBox).value = original_document.get_cell_value(MakeMapDocumentV2.Layer.GROUND, original_document.default_position) if original_document.is_valid_coordinate(original_document.default_position) else 0
    var lines: Array[String] = ["复制原图 %d -> 新图 %d, 传送目标原样保留:" % [original_document.map_id, copied_map_id]]
    if workspace != null and workspace.has_map(copied_map_id):
        lines.append("建议 ID 已存在, 可手动修改 ID.")
    for raw_warp in original_document.get_entities(&"warps"):
        var warp := raw_warp as Dictionary
        for raw_destination in warp.get("destinations", []):
            var target := (raw_destination as Dictionary).get("target", {}) as Dictionary
            lines.append("#%d (%d,%d) -> 地图%d (%d,%d)" % [
                int(warp.get("id", 0)), int(warp.get("x", 0)), int(warp.get("y", 0)),
                int(target.get("map_id", target.get("mapId", 0))), int(target.get("x", 0)), int(target.get("y", 0)),
            ])
    if lines.size() == 1:
        lines.append("无传送点")
    copy_warp_preview.text = "\n".join(lines)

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
    canvas.set_layer_visibility(layer_name, enabled)

func _add_original_layer_toggle(parent: Control, text: String, layer_name: StringName, enabled: bool) -> void:
    var toggle := CheckButton.new()
    toggle.text = text
    toggle.button_pressed = enabled
    toggle.toggled.connect(_on_original_layer_visibility_toggled.bind(layer_name))
    parent.add_child(toggle)
    original_layer_toggles[layer_name] = toggle

func _on_layer_visibility_toggled(enabled: bool, layer_name: StringName) -> void:
    canvas.set_layer_visibility(layer_name, enabled)

func _on_original_layer_visibility_toggled(enabled: bool, layer_name: StringName) -> void:
    original_canvas.set_layer_visibility(layer_name, enabled)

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
