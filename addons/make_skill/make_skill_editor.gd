@tool
class_name MakeSkillEditor
extends Control

const SET_THEME := preload("res://addons/make_set/make_set_theme.gd")
const SHARED_THEME := preload("res://addons/shared/stone_editor_theme.gd")
const EXPORT_STATE := preload("res://addons/shared/stone_editor_export_state.gd")
const GROUP_FUNCTION := 0
const GROUP_VERSION := 1
const GROUP_SOURCE := 2
const TREE_COLUMN_VERSION := 1
const TREE_COLUMN_ORIGINAL_PRICE := 2
const TREE_COLUMN_MP_COST := 3
const TREE_COLUMN_CHARACTER := 4
const TREE_COLUMN_PET := 5
const TREE_COLUMN_IMPLEMENTATION_STATUS := 6

const IMPLEMENTATION_STATUS_PUBLISHED := 0
const IMPLEMENTATION_STATUS_TESTED := 1
const IMPLEMENTATION_STATUS_PENDING_TEST := 2
const IMPLEMENTATION_STATUS_DRAFT := 3
const IMPLEMENTATION_STATUS_DELETE := 4
const IMPLEMENTATION_STATUS_KEYS := ["published", "tested", "pending_test", "draft", "delete"]
const IMPLEMENTATION_STATUS_LABELS := ["已发布", "已测试", "待测试", "草稿", "删除"]
const IMPLEMENTATION_STATUS_COLORS := [
    Color("#22C55E"),
    Color("#3B82F6"),
    Color("#F59E0B"),
    Color("#6B7280"),
    Color("#EF4444"),
]

const CONFIDENCE_LABELS := {
    "confirmed": "已确认",
    "inferred": "推断",
    "unknown": "未知",
}
var catalog := MakeSkillCatalogDocument.new()
var runtime := MakeSkillRuntimeDocument.new()
var save_transaction := MakeSkillSaveTransaction.new()
var reference_scanner := MakeSkillReferenceScanner.new()
var loaded := false

var summary_label: Label
var status_label: Label
var catalog_status_select: OptionButton
var catalog_note_edit: LineEdit
var search_edit: LineEdit
var group_option: OptionButton
var usable_by_filter_option: OptionButton
var implementation_filter_option: OptionButton
var show_all_check: CheckButton
var skill_tree: Tree
var catalog_details: VBoxContainer
var detail_title: Label
var delete_button: Button
var detail_meta: RichTextLabel
var family_option: OptionButton
var confidence_option: OptionButton
var implementation_option: OptionButton
var evidence_edit: TextEdit
var runtime_header: HBoxContainer
var runtime_label: Label
var runtime_tabs: TabContainer
var runtime_code: CodeEdit
var runtime_export_preview: CodeEdit
var apply_runtime_button: Button
var promote_button: Button
var save_button: Button
var export_button: Button
var error_dialog: AcceptDialog
var reload_dialog: ConfirmationDialog
var delete_dialog: ConfirmationDialog
var reference_dialog: AcceptDialog
var client_reference_text: TextEdit
var server_reference_text: TextEdit
var promote_dialog: ConfirmationDialog
var promote_id_spin: SpinBox
var promote_name_edit: LineEdit
var promote_description_edit: LineEdit
var add_skill_dialog: ConfirmationDialog
var add_skill_id_spin: SpinBox
var add_skill_name_edit: LineEdit
var add_skill_description_edit: LineEdit

var current_key := ""
var current_runtime_id := 0
var _building_details := false
var _changing_selection := false
var _tree_item_by_key: Dictionary = {}
var _ui_scale := 1.0
var _runtime_export_state_cache: Dictionary = {}
var _pending_delete_key := ""
var _pending_delete_neighbor_key := ""
var _updating_catalog_metadata := false

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _ui_scale = SET_THEME.apply(self)
    _build_interface()

func activate_editor() -> void:
    if not loaded:
        call_deferred("_initial_load")
    else:
        _runtime_export_state_cache.clear()
        _refresh_action_buttons()

func shutdown_editor() -> void:
    pass

func has_unsaved_changes() -> bool:
    return loaded and (
        catalog.is_dirty()
        or runtime.is_dirty()
        or _runtime_buffer_changed()
    )

func save_external_data() -> Error:
    return save()

func save() -> Error:
    if not loaded:
        return ERR_UNCONFIGURED
    if not _commit_runtime_buffer():
        return ERR_INVALID_DATA
    _set_status("正在校验并保存技能RAW...", false)
    var save_error := save_transaction.save_raw(catalog, runtime)
    if save_error != OK:
        _show_error("保存失败", save_transaction.last_error)
        _set_status("保存失败: %s" % save_transaction.last_error, true)
        return save_error
    _runtime_export_state_cache.clear()
    _set_status("config.raw/技能.yaml已安全保存. 运行配置尚未导出.", false)
    _refresh_summary()
    _show_entry(current_key)
    return OK

func _initial_load() -> void:
    if not loaded:
        _reload_now()

func _reload_now() -> void:
    _set_status("正在加载config.raw/技能.yaml...", false)
    var load_error := catalog.load_default_file()
    if load_error == OK:
        load_error = runtime.load_default_file()
    if load_error != OK:
        var detail := catalog.last_error if not catalog.last_error.is_empty() else runtime.last_error
        _show_error("加载失败", detail)
        _set_status("加载失败: %s" % detail, true)
        return
    save_transaction.capture_export_targets()
    loaded = true
    _runtime_export_state_cache.clear()
    current_key = ""
    current_runtime_id = 0
    _refresh_catalog_metadata()
    _rebuild_tree()
    _refresh_summary()
    _set_status("技能RAW已加载. 保存RAW与导出C/S是两个独立操作.", false)

func _build_interface() -> void:
    var background := PanelContainer.new()
    background.name = "SkillBackground"
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.theme_type_variation = &"SetRootPanel"
    add_child(background)

    var page_margin := MarginContainer.new()
    page_margin.add_theme_constant_override("margin_left", roundi(12 * _ui_scale))
    page_margin.add_theme_constant_override("margin_top", roundi(12 * _ui_scale))
    page_margin.add_theme_constant_override("margin_right", roundi(12 * _ui_scale))
    page_margin.add_theme_constant_override("margin_bottom", roundi(12 * _ui_scale))
    background.add_child(page_margin)

    var page := VBoxContainer.new()
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_theme_constant_override("separation", roundi(10 * _ui_scale))
    page_margin.add_child(page)

    var toolbar_panel := PanelContainer.new()
    toolbar_panel.name = "SkillToolbarPanel"
    toolbar_panel.theme_type_variation = &"SetToolbarPanel"
    page.add_child(toolbar_panel)
    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", roundi(10 * _ui_scale))
    toolbar_panel.add_child(header)
    var title := Label.new()
    title.name = "EditorTitle"
    title.text = "✦ 技能工坊"
    title.theme_type_variation = &"SetTitleLabel"
    header.add_child(title)
    catalog_status_select = OptionButton.new()
    catalog_status_select.name = "CatalogStatus"
    catalog_status_select.tooltip_text = "技能目录整体编辑状态, 保存到RAW文件的顶层status字段."
    catalog_status_select.add_item("发布")
    catalog_status_select.set_item_metadata(0, "published")
    catalog_status_select.add_item("草稿")
    catalog_status_select.set_item_metadata(1, "draft")
    catalog_status_select.item_selected.connect(_on_catalog_status_selected)
    header.add_child(catalog_status_select)
    catalog_note_edit = LineEdit.new()
    catalog_note_edit.name = "CatalogNote"
    catalog_note_edit.placeholder_text = "备注"
    catalog_note_edit.tooltip_text = "记录技能目录整体备注, 保存到RAW文件的顶层note字段."
    catalog_note_edit.custom_minimum_size.x = roundi(260 * _ui_scale)
    catalog_note_edit.text_changed.connect(_on_catalog_note_changed)
    header.add_child(catalog_note_edit)
    summary_label = Label.new()
    summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    summary_label.theme_type_variation = &"SetMutedLabel"
    header.add_child(summary_label)
    save_button = _add_button(header, "保存RAW", save)
    save_button.tooltip_text = "保存唯一编辑源config.raw/技能.yaml"
    export_button = _add_button(header, "导出C/S", _export_runtime)
    export_button.tooltip_text = "客户端导出完整技能; 服务端导出时移除name/description"
    _add_button(header, "扫描ID引用", _scan_current_id)
    _add_button(header, "新增技能", _open_add_skill_dialog)
    _add_button(header, "重新加载", _request_reload)

    var filter_panel := PanelContainer.new()
    filter_panel.name = "SkillFilterPanel"
    filter_panel.theme_type_variation = &"SetFilterPanel"
    page.add_child(filter_panel)
    var filters := HBoxContainer.new()
    filters.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    filter_panel.add_child(filters)
    search_edit = LineEdit.new()
    search_edit.placeholder_text = "搜索ID、名称、说明、处理器或稳定键"
    search_edit.clear_button_enabled = true
    search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    search_edit.text_changed.connect(func(_value): _request_tree_rebuild())
    filters.add_child(search_edit)
    filters.add_child(_new_label("分组"))
    group_option = OptionButton.new()
    group_option.add_item("功能", GROUP_FUNCTION)
    group_option.add_item("版本", GROUP_VERSION)
    group_option.add_item("来源", GROUP_SOURCE)
    group_option.item_selected.connect(func(_index): _request_tree_rebuild())
    filters.add_child(group_option)
    filters.add_child(_new_label("技能主体"))
    usable_by_filter_option = OptionButton.new()
    for definition in [["全部", ""], ["宠物技能", "pet"], ["角色技能", "character"]]:
        usable_by_filter_option.add_item(str(definition[0]))
        usable_by_filter_option.set_item_metadata(
            usable_by_filter_option.item_count - 1,
            str(definition[1])
        )
    usable_by_filter_option.item_selected.connect(func(_index): _request_tree_rebuild())
    filters.add_child(usable_by_filter_option)
    filters.add_child(_new_label("实现状态"))
    implementation_filter_option = OptionButton.new()
    implementation_filter_option.add_item("全部")
    implementation_filter_option.set_item_metadata(0, "")
    for index in range(IMPLEMENTATION_STATUS_DELETE):
        implementation_filter_option.add_item(str(IMPLEMENTATION_STATUS_LABELS[index]))
        implementation_filter_option.set_item_metadata(
            implementation_filter_option.item_count - 1,
            IMPLEMENTATION_STATUS_KEYS[index]
        )
    implementation_filter_option.item_selected.connect(func(_index): _request_tree_rebuild())
    filters.add_child(implementation_filter_option)
    show_all_check = CheckButton.new()
    show_all_check.text = "显示未生效/未注册技能"
    show_all_check.toggled.connect(func(_enabled): _request_tree_rebuild())
    filters.add_child(show_all_check)

    var split := HSplitContainer.new()
    split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    split.split_offset = roundi(650 * _ui_scale)
    page.add_child(split)

    var list_panel := PanelContainer.new()
    list_panel.name = "SkillListPanel"
    list_panel.custom_minimum_size.x = 650 * _ui_scale
    list_panel.theme_type_variation = &"SetPanePanel"
    split.add_child(list_panel)
    var list_margin := MarginContainer.new()
    for side in ["left", "top", "right", "bottom"]:
        list_margin.add_theme_constant_override("margin_" + side, roundi(8 * _ui_scale))
    list_panel.add_child(list_margin)
    skill_tree = Tree.new()
    skill_tree.columns = 7
    skill_tree.hide_root = true
    skill_tree.column_titles_visible = true
    skill_tree.set_column_title(0, "技能")
    skill_tree.set_column_title(1, "版本")
    skill_tree.set_column_title(2, "原价")
    skill_tree.set_column_title(3, "耗蓝")
    skill_tree.set_column_title(4, "角色")
    skill_tree.set_column_title(5, "宠物")
    skill_tree.set_column_title(6, "状态")
    skill_tree.set_column_expand(0, true)
    skill_tree.set_column_expand(1, false)
    skill_tree.set_column_expand(2, false)
    skill_tree.set_column_expand(3, false)
    skill_tree.set_column_expand(4, false)
    skill_tree.set_column_expand(5, false)
    skill_tree.set_column_expand(6, false)
    skill_tree.set_column_custom_minimum_width(1, 75)
    skill_tree.set_column_custom_minimum_width(2, 80)
    skill_tree.set_column_custom_minimum_width(3, 70)
    skill_tree.set_column_custom_minimum_width(4, 55)
    skill_tree.set_column_custom_minimum_width(5, 55)
    skill_tree.set_column_custom_minimum_width(6, 85)
    skill_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    skill_tree.theme_type_variation = &"SetListTree"
    skill_tree.item_selected.connect(_on_tree_item_selected)
    skill_tree.item_edited.connect(_on_tree_item_edited)
    list_margin.add_child(skill_tree)

    var detail_panel := PanelContainer.new()
    detail_panel.name = "SkillDetailPanel"
    detail_panel.theme_type_variation = &"SetPanePanel"
    detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    split.add_child(detail_panel)
    var detail_margin := MarginContainer.new()
    for side in ["left", "top", "right", "bottom"]:
        detail_margin.add_theme_constant_override("margin_" + side, roundi(8 * _ui_scale))
    detail_panel.add_child(detail_margin)
    var detail_scroll := ScrollContainer.new()
    detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    detail_margin.add_child(detail_scroll)
    var detail := VBoxContainer.new()
    detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
    detail.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    detail_scroll.add_child(detail)
    var detail_header := HBoxContainer.new()
    detail.add_child(detail_header)
    detail_title = Label.new()
    detail_title.text = "请选择技能"
    detail_title.theme_type_variation = &"SetPaneTitle"
    detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    detail_header.add_child(detail_title)
    delete_button = _add_button(detail_header, "删除技能", _request_delete_skill)
    delete_button.theme_type_variation = &"SetDangerButton"
    delete_button.visible = false
    catalog_details = VBoxContainer.new()
    catalog_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    catalog_details.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    detail.add_child(catalog_details)
    detail_meta = RichTextLabel.new()
    detail_meta.fit_content = true
    detail_meta.selection_enabled = true
    detail_meta.custom_minimum_size.y = 170
    detail_meta.add_theme_color_override("default_color", theme.get_color("font_color", "Label"))
    catalog_details.add_child(detail_meta)

    var form := GridContainer.new()
    form.columns = 2
    catalog_details.add_child(form)
    form.add_child(_new_label("功能分类"))
    family_option = OptionButton.new()
    family_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    family_option.item_selected.connect(_on_family_selected)
    form.add_child(family_option)
    form.add_child(_new_label("版本可信度"))
    confidence_option = OptionButton.new()
    for key in CONFIDENCE_LABELS:
        confidence_option.add_item(str(CONFIDENCE_LABELS[key]))
        confidence_option.set_item_metadata(confidence_option.item_count - 1, key)
    confidence_option.item_selected.connect(_on_confidence_selected)
    form.add_child(confidence_option)
    form.add_child(_new_label("实现状态"))
    implementation_option = OptionButton.new()
    for index in range(IMPLEMENTATION_STATUS_KEYS.size()):
        implementation_option.add_item(str(IMPLEMENTATION_STATUS_LABELS[index]))
        implementation_option.set_item_metadata(
            implementation_option.item_count - 1,
            IMPLEMENTATION_STATUS_KEYS[index]
        )
    implementation_option.item_selected.connect(_on_implementation_selected)
    form.add_child(implementation_option)

    catalog_details.add_child(_new_label("版本证据, 每行一条"))
    evidence_edit = TextEdit.new()
    evidence_edit.custom_minimum_size.y = 120
    evidence_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    evidence_edit.text_changed.connect(_on_evidence_changed)
    catalog_details.add_child(evidence_edit)

    runtime_header = HBoxContainer.new()
    detail.add_child(runtime_header)
    runtime_label = Label.new()
    runtime_label.text = "运行配置"
    runtime_label.theme_type_variation = &"SetPaneTitle"
    runtime_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    runtime_header.add_child(runtime_label)
    promote_button = _add_button(runtime_header, "导入开发", _open_promote_dialog)
    apply_runtime_button = _add_button(runtime_header, "应用当前YAML块", _apply_runtime_block)
    runtime_tabs = TabContainer.new()
    runtime_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    runtime_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    detail.add_child(runtime_tabs)
    var preview_page := VBoxContainer.new()
    preview_page.name = "完整YAML"
    preview_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    preview_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    runtime_tabs.add_child(preview_page)
    runtime_export_preview = CodeEdit.new()
    runtime_export_preview.editable = false
    runtime_export_preview.custom_minimum_size.y = 260
    runtime_export_preview.wrap_mode = TextEdit.LINE_WRAPPING_NONE
    runtime_export_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    runtime_export_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
    preview_page.add_child(runtime_export_preview)
    var raw_page := VBoxContainer.new()
    raw_page.name = "RAW编辑"
    raw_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    raw_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    runtime_tabs.add_child(raw_page)
    runtime_code = CodeEdit.new()
    runtime_code.custom_minimum_size.y = 260
    runtime_code.wrap_mode = TextEdit.LINE_WRAPPING_NONE
    runtime_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    runtime_code.size_flags_vertical = Control.SIZE_EXPAND_FILL
    runtime_code.text_changed.connect(_refresh_action_buttons)
    raw_page.add_child(runtime_code)

    var status_panel := PanelContainer.new()
    status_panel.name = "SkillStatusPanel"
    status_panel.theme_type_variation = &"SetStatusPanel"
    page.add_child(status_panel)
    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.theme_type_variation = &"SetMutedLabel"
    status_panel.add_child(status_label)
    _build_dialogs()

func _build_dialogs() -> void:
    error_dialog = AcceptDialog.new()
    error_dialog.min_size = Vector2i(720, 360)
    add_child(error_dialog)
    reload_dialog = ConfirmationDialog.new()
    reload_dialog.title = "放弃未保存修改"
    reload_dialog.dialog_text = "重新加载会丢弃技能目录、运行配置和当前YAML块的未保存修改. 是否继续?"
    reload_dialog.confirmed.connect(_reload_now)
    add_child(reload_dialog)
    delete_dialog = ConfirmationDialog.new()
    delete_dialog.title = "删除技能"
    delete_dialog.ok_button_text = "删除"
    delete_dialog.confirmed.connect(_confirm_delete_skill)
    delete_dialog.canceled.connect(func():
        _pending_delete_key = ""
        _pending_delete_neighbor_key = ""
    )
    add_child(delete_dialog)
    reference_dialog = AcceptDialog.new()
    reference_dialog.title = "技能ID引用扫描"
    reference_dialog.min_size = Vector2i(1400, 820)
    var reference_sections := VBoxContainer.new()
    reference_sections.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
    reference_sections.offset_bottom = -56
    reference_sections.add_theme_constant_override("separation", 12)
    for definition in [["client/config", "client"], ["server/config", "server"]]:
        var section := VBoxContainer.new()
        section.size_flags_vertical = Control.SIZE_EXPAND_FILL
        section.add_child(_new_label(str(definition[0])))
        var output := TextEdit.new()
        output.editable = false
        output.size_flags_vertical = Control.SIZE_EXPAND_FILL
        section.add_child(output)
        reference_sections.add_child(section)
        if str(definition[1]) == "client":
            client_reference_text = output
        else:
            server_reference_text = output
    reference_dialog.add_child(reference_sections)
    add_child(reference_dialog)
    promote_dialog = ConfirmationDialog.new()
    promote_dialog.title = "将原版技能导入开发"
    promote_dialog.ok_button_text = "导入"
    promote_dialog.min_size = Vector2i(560, 260)
    promote_dialog.confirmed.connect(_promote_current_entry)
    var form := GridContainer.new()
    form.columns = 2
    form.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
    form.offset_bottom = -56
    form.add_child(_new_label("现代技能ID"))
    promote_id_spin = SpinBox.new()
    promote_id_spin.min_value = MakeSkillRuntimeDocument.MIN_SKILL_ID
    promote_id_spin.max_value = MakeSkillRuntimeDocument.MAX_SKILL_ID
    promote_id_spin.step = 1
    promote_id_spin.allow_greater = false
    promote_id_spin.allow_lesser = false
    form.add_child(promote_id_spin)
    form.add_child(_new_label("名称"))
    promote_name_edit = LineEdit.new()
    promote_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    form.add_child(promote_name_edit)
    form.add_child(_new_label("说明"))
    promote_description_edit = LineEdit.new()
    promote_description_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    form.add_child(promote_description_edit)
    promote_dialog.add_child(form)
    add_child(promote_dialog)
    add_skill_dialog = ConfirmationDialog.new()
    add_skill_dialog.title = "新增技能"
    add_skill_dialog.ok_button_text = "新增"
    add_skill_dialog.min_size = Vector2i(560, 260)
    add_skill_dialog.confirmed.connect(_add_custom_skill)
    var add_form := GridContainer.new()
    add_form.columns = 2
    add_form.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
    add_form.offset_bottom = -56
    add_form.add_child(_new_label("现代技能ID"))
    add_skill_id_spin = SpinBox.new()
    add_skill_id_spin.min_value = MakeSkillRuntimeDocument.MIN_SKILL_ID
    add_skill_id_spin.max_value = MakeSkillRuntimeDocument.MAX_SKILL_ID
    add_skill_id_spin.step = 1
    add_skill_id_spin.allow_greater = false
    add_skill_id_spin.allow_lesser = false
    add_form.add_child(add_skill_id_spin)
    add_form.add_child(_new_label("名称"))
    add_skill_name_edit = LineEdit.new()
    add_skill_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    add_form.add_child(add_skill_name_edit)
    add_form.add_child(_new_label("说明"))
    add_skill_description_edit = LineEdit.new()
    add_skill_description_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    add_form.add_child(add_skill_description_edit)
    add_skill_dialog.add_child(add_form)
    add_child(add_skill_dialog)
    for dialog in [error_dialog, reload_dialog, delete_dialog, reference_dialog, promote_dialog, add_skill_dialog]:
        dialog.theme = theme
    delete_dialog.get_ok_button().theme_type_variation = &"SetDangerButton"

func _refresh_catalog_metadata() -> void:
    if catalog_status_select == null or catalog_note_edit == null or not loaded:
        return
    _updating_catalog_metadata = true
    var status := catalog.get_document_status()
    _select_option_metadata(catalog_status_select, status)
    _apply_catalog_status_color(status)
    catalog_note_edit.text = catalog.get_note()
    _updating_catalog_metadata = false

func _on_catalog_status_selected(index: int) -> void:
    if _updating_catalog_metadata or not loaded:
        return
    var status := str(catalog_status_select.get_item_metadata(index))
    var error := catalog.set_document_status(status)
    if error != OK:
        _show_error("状态修改失败", catalog.last_error)
        _refresh_catalog_metadata()
        return
    _apply_catalog_status_color(status)
    _runtime_export_state_cache.clear()
    _refresh_summary()
    _set_status("技能目录整体状态已修改, 尚未保存RAW.", false)

func _apply_catalog_status_color(status: String) -> void:
    var color := SET_THEME.status_color(self, status)
    for color_name in [
        "font_color",
        "font_focus_color",
        "font_hover_color",
        "font_hover_pressed_color",
        "font_pressed_color",
    ]:
        catalog_status_select.add_theme_color_override(color_name, color)

func _on_catalog_note_changed(note: String) -> void:
    if _updating_catalog_metadata or not loaded:
        return
    catalog.set_note(note)
    _runtime_export_state_cache.clear()
    _refresh_summary()
    _set_status("技能目录整体备注已修改, 尚未保存RAW.", false)

func _request_tree_rebuild() -> void:
    if loaded and _commit_runtime_buffer():
        _rebuild_tree()

func _rebuild_tree() -> void:
    var previous_key := current_key
    skill_tree.clear()
    _tree_item_by_key.clear()
    var root := skill_tree.create_item()
    var grouped: Dictionary = {}
    var query := search_edit.text.strip_edges().to_lower()
    var implementation_filter := str(
        implementation_filter_option.get_item_metadata(implementation_filter_option.selected)
    )
    var usable_by_filter := str(
        usable_by_filter_option.get_item_metadata(usable_by_filter_option.selected)
    )
    for raw_entity in catalog.get_skill_entities():
        var entity := raw_entity as Dictionary
        if not show_all_check.button_pressed and not bool(entity.get("effective", false)):
            continue
        if not usable_by_filter.is_empty() \
            and usable_by_filter not in (entity.get("usableBy", []) as Array):
            continue
        if not implementation_filter.is_empty() \
            and str(entity.get("implementationStatus", "draft")) != implementation_filter:
            continue
        if not _matches_search(entity, query):
            continue
        var group_key := _group_key(entity)
        if not grouped.has(group_key):
            grouped[group_key] = []
        (grouped[group_key] as Array).append(entity)
    var first_item: TreeItem
    for group_key in _ordered_group_keys(grouped):
        var entities := grouped[group_key] as Array
        var group_item := skill_tree.create_item(root)
        group_item.set_text(0, "%s (%d)" % [_group_label(str(group_key)), entities.size()])
        group_item.set_selectable(0, false)
        for raw_entity in entities:
            var entity := raw_entity as Dictionary
            var key := str(entity["key"])
            var item := skill_tree.create_item(group_item)
            var primary := entity["primaryEntry"] as Dictionary
            var modern_id = entity.get("modernId")
            var legacy_id = primary.get("legacyId")
            var id_text := str(modern_id) if modern_id is int else "待分配 · 原版%s" % str(legacy_id)
            item.set_text(0, "%s  %s" % [id_text, str(entity.get("name", ""))])
            _set_editable_version_cell(item, str(entity.get("firstVersion", "unknown")), key)
            _set_read_only_original_price_cell(item, entity.get("originalPrices", []))
            _set_editable_mp_cost_cell(item, modern_id, key)
            _set_editable_usable_by_cells(item, entity.get("usableBy", []), key)
            _set_editable_implementation_status_cell(
                item,
                entity.get("implementationStatus", "draft"),
                key
            )
            item.set_metadata(0, key)
            _tree_item_by_key[key] = item
            if first_item == null:
                first_item = item
    if _tree_item_by_key.has(previous_key):
        _select_tree_key(previous_key)
    elif first_item != null:
        SHARED_THEME.restore_tree_selection(skill_tree, first_item)
        _show_entry(str(first_item.get_metadata(0)))
    else:
        current_key = ""
        current_runtime_id = 0
        detail_title.text = "没有匹配技能"
        detail_meta.text = "请调整搜索或显示范围."
        runtime_code.text = ""
        runtime_export_preview.text = ""
        delete_button.visible = false
        _update_detail_visibility("draft")
    _refresh_summary()

func _on_tree_item_selected() -> void:
    if _changing_selection:
        return
    var item := skill_tree.get_selected()
    if item == null:
        return
    var next_key := str(item.get_metadata(0))
    if next_key.is_empty() or next_key == current_key:
        return
    if not _commit_runtime_buffer():
        _select_tree_key(current_key)
        return
    _show_entry(next_key)

func _on_tree_item_edited() -> void:
    var item := skill_tree.get_edited()
    var column := skill_tree.get_edited_column()
    match column:
        TREE_COLUMN_VERSION:
            _commit_tree_version(item)
        TREE_COLUMN_MP_COST:
            _commit_tree_mp_cost(item)
        TREE_COLUMN_CHARACTER, TREE_COLUMN_PET:
            _commit_tree_usable_by(item, column)
        TREE_COLUMN_IMPLEMENTATION_STATUS:
            _commit_tree_implementation_status(item, column)

func _commit_tree_version(item: TreeItem) -> void:
    if item == null:
        return
    # 按实际编辑行定位技能, 版本仍写入该实体主来源的人工覆盖层.
    var key := str(item.get_metadata(TREE_COLUMN_VERSION))
    var entity := catalog.get_skill_entity(key)
    if entity.is_empty():
        _show_error("版本修改失败", "技能实体不存在: %s" % key)
        _request_tree_rebuild.call_deferred()
        return
    var versions := catalog.data["versionOrder"] as Array
    var version_index := int(item.get_range(TREE_COLUMN_VERSION))
    var previous_version := str(entity["firstVersion"])
    if version_index < 0 or version_index >= versions.size():
        _set_status("版本修改失败: 技能版本超出范围.", true)
        _set_editable_version_cell(item, previous_version, key)
        return
    # 重建列表会刷新右侧详情, 先提交YAML草稿; 校验失败时恢复原版本.
    if not _commit_runtime_buffer():
        _set_editable_version_cell(item, previous_version, key)
        return
    var error := catalog.set_curated_value(
        str(entity["primaryKey"]),
        "firstVersion",
        str(versions[version_index])
    )
    if error != OK:
        _show_error("版本修改失败", catalog.last_error)
        _set_editable_version_cell(item, previous_version, key)
        return
    _set_status("目录修改尚未保存: %s" % key, false)
    # 等单元格编辑信号结束后再重建, 同步版本分组和搜索结果.
    _rebuild_tree.call_deferred()

func _set_editable_version_cell(item: TreeItem, version: String, key: String) -> void:
    # 下拉索引直接对应目录的版本顺序, 与分组和保存校验共用同一份选项.
    var versions := catalog.data["versionOrder"] as Array
    item.set_cell_mode(TREE_COLUMN_VERSION, TreeItem.CELL_MODE_RANGE)
    item.set_text(TREE_COLUMN_VERSION, ",".join(versions))
    item.set_range_config(TREE_COLUMN_VERSION, 0, versions.size() - 1, 1.0)
    item.set_range(TREE_COLUMN_VERSION, versions.find(version))
    item.set_editable(TREE_COLUMN_VERSION, true)
    item.set_metadata(TREE_COLUMN_VERSION, key)
    item.set_tooltip_text(
        TREE_COLUMN_VERSION,
        "点击选择首发版本; 修改仅保存在内存, 需保存RAW."
    )

func _set_read_only_original_price_cell(item: TreeItem, value) -> void:
    var prices := value as Array
    if prices.is_empty():
        item.set_text(TREE_COLUMN_ORIGINAL_PRICE, "-")
        item.set_tooltip_text(TREE_COLUMN_ORIGINAL_PRICE, "原版资料没有可证明的技能学习价格.")
        return
    var labels := PackedStringArray()
    for price in prices:
        labels.append(str(price))
    item.set_text(TREE_COLUMN_ORIGINAL_PRICE, "/".join(labels))
    item.set_tooltip_text(
        TREE_COLUMN_ORIGINAL_PRICE,
        "原版技能学习基础价: %s石币. 该列只读, 数据来自config.raw/技能.yaml."
        % "/".join(labels)
    )

func _set_editable_mp_cost_cell(item: TreeItem, modern_id, key: String) -> void:
    if modern_id is not int or not runtime.has_id(int(modern_id)):
        item.set_text(TREE_COLUMN_MP_COST, "-")
        item.set_editable(TREE_COLUMN_MP_COST, false)
        item.set_tooltip_text(TREE_COLUMN_MP_COST, "此技能尚无运行配置.")
        return
    var entry := runtime.get_entry(int(modern_id))
    if not entry.has("mpCost"):
        item.set_text(TREE_COLUMN_MP_COST, "-")
        item.set_editable(TREE_COLUMN_MP_COST, false)
        item.set_tooltip_text(TREE_COLUMN_MP_COST, "此技能没有mpCost字段, 不具备耗蓝编辑项.")
        return
    item.set_cell_mode(TREE_COLUMN_MP_COST, TreeItem.CELL_MODE_STRING)
    item.set_text(TREE_COLUMN_MP_COST, str(entry["mpCost"]))
    item.set_editable(TREE_COLUMN_MP_COST, true)
    item.set_metadata(TREE_COLUMN_MP_COST, key)
    item.set_tooltip_text(TREE_COLUMN_MP_COST, "输入非负整数; 修改保存在内存, 需保存RAW并导出C/S.")

func _commit_tree_mp_cost(item: TreeItem) -> void:
    if item == null:
        return
    var key := str(item.get_metadata(TREE_COLUMN_MP_COST))
    var entity := catalog.get_skill_entity(key)
    var modern_id = entity.get("modernId")
    if entity.is_empty() or modern_id is not int or not runtime.has_id(int(modern_id)):
        _set_status("耗蓝修改失败: 技能运行配置不存在.", true)
        _rebuild_tree()
        return
    var previous_entry := runtime.get_entry(int(modern_id))
    if not previous_entry.has("mpCost"):
        _set_status("耗蓝修改失败: 技能没有mpCost字段.", true)
        _set_editable_mp_cost_cell(item, modern_id, key)
        return
    var value_text := item.get_text(TREE_COLUMN_MP_COST).strip_edges()
    if not value_text.is_valid_int() or int(value_text) < 0:
        _show_error("耗蓝修改失败", "技能耗蓝必须是非负整数.")
        _set_editable_mp_cost_cell(item, modern_id, key)
        return
    # 左侧快捷编辑与右侧RAW共用同一份内存块; 先提交右侧草稿, 防止覆盖用户输入.
    if not _commit_runtime_buffer():
        _set_editable_mp_cost_cell(item, modern_id, key)
        return
    var error := runtime.set_entry_mp_cost(int(modern_id), int(value_text))
    if error != OK:
        _show_error("耗蓝修改失败", runtime.last_error)
        _set_editable_mp_cost_cell(item, modern_id, key)
        return
    _set_editable_mp_cost_cell(item, modern_id, key)
    if key == current_key:
        runtime_code.text = runtime.get_entry_text(int(modern_id))
        _refresh_runtime_export_preview()
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    _set_status("技能耗蓝尚未保存: %d" % int(modern_id), false)

func _commit_tree_implementation_status(item: TreeItem, column: int) -> void:
    if item == null or column != TREE_COLUMN_IMPLEMENTATION_STATUS:
        return
    var metadata = item.get_metadata(column)
    if metadata is not String or str(metadata).is_empty():
        _set_status("状态修改失败: 列表单元格缺少技能标识.", true)
        _rebuild_tree()
        return
    var status_index := int(item.get_range(column))
    if status_index < IMPLEMENTATION_STATUS_PUBLISHED or status_index > IMPLEMENTATION_STATUS_DELETE:
        _set_status("状态修改失败: 技能状态超出范围.", true)
        _rebuild_tree()
        return
    var key := str(metadata)
    if status_index == IMPLEMENTATION_STATUS_DELETE:
        var entity := catalog.get_skill_entity(key)
        _request_delete_skill(key)
        call_deferred(
            "_sync_implementation_controls",
            key,
            str(entity.get("implementationStatus", "draft"))
        )
        return
    var status := str(IMPLEMENTATION_STATUS_KEYS[status_index])
    var error := catalog.set_entity_implementation_status(key, status)
    if error != OK:
        _show_error("目录修改失败", catalog.last_error)
        _rebuild_tree()
        return
    _sync_implementation_controls(key, status)
    _set_status("目录修改尚未保存: %s" % key, false)

func _commit_tree_usable_by(item: TreeItem, column: int) -> void:
    if item == null or column not in [TREE_COLUMN_CHARACTER, TREE_COLUMN_PET]:
        return
    var key := str(item.get_metadata(column))
    var entity := catalog.get_skill_entity(key)
    if entity.is_empty():
        _rebuild_tree()
        return
    var usable_by: Array[String] = []
    if item.is_checked(TREE_COLUMN_CHARACTER):
        usable_by.append("character")
    if item.is_checked(TREE_COLUMN_PET):
        usable_by.append("pet")
    var error := catalog.set_entity_usable_by(key, usable_by)
    if error != OK:
        _show_error("可用主体修改失败", catalog.last_error)
        _set_editable_usable_by_cells(item, entity.get("usableBy", []), key)
        return
    detail_meta.text = _entity_detail_text(catalog.get_skill_entity(key))
    if key == current_key:
        _refresh_runtime_export_preview()
    _set_status("技能可用主体尚未保存: %s" % key, false)

func _set_editable_usable_by_cells(item: TreeItem, value, key: String) -> void:
    var usable_by := value as Array
    for definition in [[TREE_COLUMN_CHARACTER, "character"], [TREE_COLUMN_PET, "pet"]]:
        var column := int(definition[0])
        item.set_cell_mode(column, TreeItem.CELL_MODE_CHECK)
        item.set_checked(column, str(definition[1]) in usable_by)
        item.set_editable(column, true)
        item.set_metadata(column, key)
        item.set_tooltip_text(column, "勾选后允许对应单位使用; 已发布技能至少勾选一项.")

func _set_editable_implementation_status_cell(item: TreeItem, value, key: String) -> void:
    var status_index := _implementation_status_index(value)
    item.set_cell_mode(
        TREE_COLUMN_IMPLEMENTATION_STATUS,
        TreeItem.CELL_MODE_RANGE
    )
    item.set_text(
        TREE_COLUMN_IMPLEMENTATION_STATUS,
        ",".join(IMPLEMENTATION_STATUS_LABELS)
    )
    item.set_range_config(
        TREE_COLUMN_IMPLEMENTATION_STATUS,
        IMPLEMENTATION_STATUS_PUBLISHED,
        IMPLEMENTATION_STATUS_DELETE,
        1.0
    )
    item.set_range(TREE_COLUMN_IMPLEMENTATION_STATUS, status_index)
    item.set_editable(TREE_COLUMN_IMPLEMENTATION_STATUS, true)
    item.set_custom_color(
        TREE_COLUMN_IMPLEMENTATION_STATUS,
        IMPLEMENTATION_STATUS_COLORS[status_index]
    )
    item.set_tooltip_text(
        TREE_COLUMN_IMPLEMENTATION_STATUS,
        "前4项修改技能状态并需保存RAW; 选择删除会先弹出二次确认."
    )
    item.set_metadata(TREE_COLUMN_IMPLEMENTATION_STATUS, key)

func _implementation_status_index(value) -> int:
    var index := IMPLEMENTATION_STATUS_KEYS.find(
        MakeSkillCatalogDocument.visible_implementation_status(value)
    )
    return IMPLEMENTATION_STATUS_DRAFT if index < 0 else index

func _implementation_status_label(value) -> String:
    return str(IMPLEMENTATION_STATUS_LABELS[_implementation_status_index(value)])

func _sync_implementation_controls(key: String, status: String) -> void:
    var item := _tree_item_by_key.get(key) as TreeItem
    if item != null:
        _set_editable_implementation_status_cell(item, status, key)
    if key != current_key:
        return
    var was_building_details := _building_details
    _building_details = true
    _select_option_metadata(
        implementation_option,
        MakeSkillCatalogDocument.visible_implementation_status(status)
    )
    _set_implementation_option_color(status)
    detail_meta.text = _entity_detail_text(catalog.get_skill_entity(key))
    _update_detail_visibility(status)
    _building_details = was_building_details

func _update_detail_visibility(status: String) -> void:
    # 已发布技能默认显示完整导出YAML; RAW标签继续保留无损编辑能力.
    var show_catalog := status != "published"
    catalog_details.visible = show_catalog
    runtime_header.visible = show_catalog
    runtime_tabs.current_tab = 0 if status == "published" else 1

func _set_implementation_option_color(value) -> void:
    var color: Color = IMPLEMENTATION_STATUS_COLORS[_implementation_status_index(value)]
    for theme_color in [
        "font_color",
        "font_focus_color",
        "font_hover_color",
        "font_hover_pressed_color",
        "font_pressed_color",
    ]:
        implementation_option.add_theme_color_override(theme_color, color)

func _show_entry(key: String) -> void:
    var entity := catalog.get_skill_entity(key)
    if entity.is_empty():
        return
    var entry := entity["primaryEntry"] as Dictionary
    current_key = str(entity["key"])
    _building_details = true
    var modern_id = entity.get("modernId")
    var id_text := str(modern_id) if modern_id is int else "待分配"
    detail_title.text = "%s · %s" % [str(entity.get("name", "")), id_text]
    delete_button.visible = true
    detail_meta.text = _entity_detail_text(entity)
    _populate_catalog_options(entry)
    var evidence = catalog.get_effective_value(entry, "versionEvidence", [])
    evidence_edit.text = _join_values(evidence, "\n")
    current_runtime_id = int(modern_id) if modern_id is int and runtime.has_id(int(modern_id)) else 0
    if current_runtime_id > 0:
        runtime_label.text = "运行配置 · %d" % current_runtime_id
        runtime_code.editable = true
        runtime_code.text = runtime.get_entry_text(current_runtime_id)
        _refresh_runtime_export_preview()
        apply_runtime_button.disabled = false
        promote_button.visible = false
    else:
        runtime_label.text = "开发配置 · 尚未导入"
        runtime_code.editable = false
        runtime_code.text = "# 此技能尚未创建RAW运行参数.\n"
        runtime_export_preview.text = "# 此技能尚未创建RAW运行参数.\n"
        apply_runtime_button.disabled = true
        promote_button.visible = true
    _update_detail_visibility(str(entity["implementationStatus"]))
    _building_details = false

func _populate_catalog_options(entry: Dictionary) -> void:
    family_option.clear()
    var family_labels := catalog.data.get("familyLabels", {}) as Dictionary
    var selected_family := str(catalog.get_effective_value(entry, "mechanicFamily", "other"))
    for key in family_labels.keys():
        family_option.add_item(str(family_labels[key]))
        family_option.set_item_metadata(family_option.item_count - 1, str(key))
        if str(key) == selected_family:
            family_option.select(family_option.item_count - 1)
    _select_option_metadata(confidence_option, str(catalog.get_effective_value(entry, "versionConfidence", "unknown")))
    var implementation_status = catalog.get_effective_value(
        entry,
        "implementationStatus",
        "draft"
    )
    _select_option_metadata(
        implementation_option,
        MakeSkillCatalogDocument.visible_implementation_status(implementation_status)
    )
    _set_implementation_option_color(implementation_status)

func _entity_detail_text(entity: Dictionary) -> String:
    var lines := PackedStringArray()
    var modern_id = entity.get("modernId")
    lines.append("技能实体: %s" % str(entity["key"]))
    lines.append("名称: %s" % str(entity.get("name", "")))
    lines.append("说明: %s" % str(entity.get("description", "")))
    lines.append("现代ID: %s" % (str(modern_id) if modern_id is int else "待分配"))
    lines.append("实现状态: %s" % _implementation_status_label(entity.get("implementationStatus")))
    lines.append("可用主体: %s" % _join_values(entity.get("usableBy", []), ", "))
    lines.append("来源对应关系: %d条" % (entity["entries"] as Array).size())
    for raw_entry in entity["entries"]:
        var entry := raw_entry as Dictionary
        lines.append("")
        lines.append("- %s · %s" % [
            str(entry["key"]),
            _source_label(str(entry.get("sourceSystem", ""))),
        ])
        lines.append("  原版ID: %s · 名称: %s · 有效记录: %s" % [
            str(entry.get("legacyId")),
            str(entry.get("name", "")),
            "是" if bool(entry.get("effective", false)) else "否",
        ])
        lines.append("  说明: %s" % str(entry.get("description", "")))
        lines.append("  处理器: %s · 注册状态: %s" % [
            str(entry.get("handler", "")),
            str(entry.get("registrationStatus", "")),
        ])
        lines.append("  可用主体: %s · 可用性: %s" % [
            _join_values(catalog.get_effective_value(entry, "usableBy", []), ", "),
            _join_values(entry.get("availability", []), ", "),
        ])
        lines.append("  来源: %s" % str(entry.get("sourceRef", "")))
        lines.append("  处理器证据: %s" % _join_values(entry.get("handlerEvidence", []), "; "))
        lines.append("  历史对应: %s" % _modern_mapping_text(entry))
        lines.append("  原始参数: %s" % JSON.stringify(entry.get("sourceData", {})))
    return "\n".join(lines)

func _modern_mapping_text(entry: Dictionary) -> String:
    var lines := PackedStringArray()
    for raw_mapping in entry.get("modernMappings", []):
        if raw_mapping is not Dictionary:
            continue
        var mapping := raw_mapping as Dictionary
        var state := "参考配置存在" if bool(mapping.get("referenceConfigured", false)) else "已从参考配置移除"
        lines.append("%s · %s · %s/%s · %s · %s" % [
            str(mapping.get("modernId", "")),
            str(mapping.get("name", "")),
            str(mapping.get("matchMethod", "unknown")),
            str(mapping.get("confidence", "unknown")),
            state,
            JSON.stringify(mapping.get("referenceConfig")),
        ])
    return "无" if lines.is_empty() else "\n".join(lines)

func _on_family_selected(index: int) -> void:
    if not _building_details and not current_key.is_empty():
        _apply_catalog_value("mechanicFamily", str(family_option.get_item_metadata(index)), true)

func _on_confidence_selected(index: int) -> void:
    if not _building_details and not current_key.is_empty():
        _apply_catalog_value("versionConfidence", str(confidence_option.get_item_metadata(index)), false)

func _on_implementation_selected(index: int) -> void:
    if _building_details or current_key.is_empty():
        return
    var status := str(implementation_option.get_item_metadata(index))
    if status == "delete":
        _request_delete_skill()
        _sync_implementation_controls(
            current_key,
            str(catalog.get_skill_entity(current_key).get("implementationStatus", "draft"))
        )
        return
    _apply_catalog_value("implementationStatus", status, false)

func _on_evidence_changed() -> void:
    if _building_details or current_key.is_empty():
        return
    var evidence: Array[String] = []
    for line in evidence_edit.text.split("\n"):
        var cleaned := str(line).strip_edges()
        if not cleaned.is_empty():
            evidence.append(cleaned)
    _apply_catalog_value("versionEvidence", evidence, false)

func _apply_catalog_value(field: String, value, rebuild: bool) -> void:
    var entity := catalog.get_skill_entity(current_key)
    if entity.is_empty():
        _show_error("目录修改失败", "技能实体不存在: %s" % current_key)
        return
    var error := (
        catalog.set_entity_implementation_status(current_key, str(value))
        if field == "implementationStatus"
        else catalog.set_curated_value(str(entity["primaryKey"]), field, value)
    )
    if error != OK:
        _show_error("目录修改失败", catalog.last_error)
        if field == "implementationStatus":
            _sync_implementation_controls(current_key, str(entity.get("implementationStatus", "draft")))
        return
    _set_status("目录修改尚未保存: %s" % current_key, false)
    if field == "implementationStatus":
        _sync_implementation_controls(current_key, str(value))
    if rebuild:
        _rebuild_tree()

func _apply_runtime_block() -> void:
    if _commit_runtime_buffer():
        _refresh_runtime_export_preview()
        _set_status("运行技能YAML块已应用到内存, 尚未保存.", false)

func _refresh_runtime_export_preview() -> void:
    if current_runtime_id <= 0:
        runtime_export_preview.text = "# 此技能尚未创建RAW运行参数.\n"
        return
    var rendered := save_transaction.render_entry_preview(catalog, runtime, current_runtime_id)
    runtime_export_preview.text = (
        "# %s\n" % str(rendered["error"])
        if rendered.has("error")
        else str(rendered["text"])
    )

func _commit_runtime_buffer() -> bool:
    if not _runtime_buffer_changed():
        return true
    var error := runtime.set_entry_text(current_runtime_id, runtime_code.text)
    if error != OK:
        _show_error("运行配置块无效", runtime.last_error)
        _set_status("运行配置块无效: %s" % runtime.last_error, true)
        return false
    runtime_code.text = runtime.get_entry_text(current_runtime_id)
    return true

func _runtime_buffer_changed() -> bool:
    return (
        loaded
        and current_runtime_id > 0
        and runtime_code != null
        and runtime_code.text != runtime.get_entry_text(current_runtime_id)
    )

func _open_promote_dialog() -> void:
    var entity := catalog.get_skill_entity(current_key)
    if entity.is_empty():
        return
    var modern_id = entity.get("modernId")
    promote_id_spin.value = int(modern_id) if modern_id is int else _suggest_modern_id(entity)
    promote_id_spin.editable = modern_id is not int
    promote_name_edit.text = str(entity.get("name", ""))
    promote_description_edit.text = str(entity.get("description", ""))
    promote_dialog.popup_centered()

func _promote_current_entry() -> void:
    var entity := catalog.get_skill_entity(current_key)
    if entity.is_empty():
        return
    var skill_id := int(promote_id_spin.value)
    var current_modern_id = entity.get("modernId")
    if current_modern_id is int and int(current_modern_id) != skill_id:
        _show_error("导入开发失败", "已有现代技能ID不可在导入时修改: %d" % int(current_modern_id))
        return
    var error := runtime.add_entry(skill_id, promote_name_edit.text, promote_description_edit.text)
    if error != OK:
        _show_error("导入开发失败", runtime.last_error)
        return
    error = catalog.assign_entity_modern_id(current_key, skill_id)
    if error == OK:
        error = catalog.set_entity_implementation_status("id:%d" % skill_id, "draft")
    if error != OK:
        runtime.remove_added_entry(skill_id)
        _show_error("更新技能目录失败", catalog.last_error)
        return
    current_key = "id:%d" % skill_id
    _rebuild_tree()
    _set_status("技能%d已导入开发, 状态为草稿, 尚未保存." % skill_id, false)

func _open_add_skill_dialog() -> void:
    if not loaded:
        return
    add_skill_id_spin.value = _suggest_free_modern_id()
    add_skill_name_edit.text = ""
    add_skill_description_edit.text = ""
    add_skill_dialog.popup_centered()

func _add_custom_skill() -> void:
    var skill_id := int(add_skill_id_spin.value)
    var error := catalog.add_custom_skill(
        skill_id,
        add_skill_name_edit.text,
        add_skill_description_edit.text
    )
    if error != OK:
        _show_error("新增技能失败", catalog.last_error)
        return
    error = runtime.add_entry(skill_id, add_skill_name_edit.text, add_skill_description_edit.text)
    if error != OK:
        catalog.remove_custom_skill("custom:%d" % skill_id)
        _show_error("新增技能失败", runtime.last_error)
        return
    current_key = "id:%d" % skill_id
    _rebuild_tree()
    _set_status("已新增技能%d并创建开发配置, 状态为草稿, 尚未保存." % skill_id, false)

func _request_delete_skill(identifier := "") -> void:
    var key := current_key if str(identifier).is_empty() else str(identifier)
    if key != current_key and not _commit_runtime_buffer():
        return
    var entity := catalog.get_skill_entity(key)
    if entity.is_empty():
        return
    var modern_id = entity.get("modernId")
    var id_text := str(modern_id) if modern_id is int else "待分配"
    _pending_delete_key = str(entity["key"])
    var removing_item := _tree_item_by_key.get(_pending_delete_key) as TreeItem
    var neighbor_key := SHARED_THEME.tree_neighbor_metadata_for_removal(
        skill_tree, removing_item, 0
    )
    _pending_delete_neighbor_key = str(neighbor_key) if neighbor_key is String else ""
    delete_dialog.dialog_text = (
        "确定删除技能%s \"%s\" 吗?\n确认后将移除该技能的全部来源记录和RAW运行配置, 保存RAW后写入文件."
        % [id_text, str(entity.get("name", ""))]
    )
    delete_dialog.popup_centered(Vector2i(520, 180))

func _confirm_delete_skill() -> void:
    var key := _pending_delete_key
    _pending_delete_key = ""
    var neighbor_key := _pending_delete_neighbor_key
    _pending_delete_neighbor_key = ""
    var entity := catalog.get_skill_entity(key)
    if entity.is_empty():
        _show_error("删除技能失败", "技能实体不存在: %s" % key)
        return
    var skill_name := str(entity.get("name", ""))
    var modern_id = entity.get("modernId")
    if modern_id is int and runtime.has_id(int(modern_id)):
        var runtime_error := runtime.remove_entry(int(modern_id))
        if runtime_error != OK:
            _show_error("删除技能失败", runtime.last_error)
            return
    var error := catalog.remove_skill_entity(key)
    if error != OK:
        _show_error("删除技能失败", catalog.last_error)
        return
    current_key = neighbor_key
    current_runtime_id = 0
    _runtime_export_state_cache.clear()
    _rebuild_tree()
    _set_status("技能%s已从内存移除, 保存RAW后生效." % skill_name, false)

func _suggest_modern_id(entity: Dictionary) -> int:
    for raw_entry in entity.get("entries", []):
        for raw_mapping in (raw_entry as Dictionary).get("modernMappings", []):
            if raw_mapping is not Dictionary:
                continue
            var mapped_id = (raw_mapping as Dictionary).get("modernId")
            if (
                mapped_id is int
                and int(mapped_id) >= MakeSkillRuntimeDocument.MIN_SKILL_ID
                and int(mapped_id) <= MakeSkillRuntimeDocument.MAX_SKILL_ID
                and not catalog.has_modern_id(int(mapped_id))
                and not runtime.has_id(int(mapped_id))
            ):
                return int(mapped_id)
    return _suggest_free_modern_id()

func _suggest_free_modern_id() -> int:
    for skill_id in range(
        MakeSkillRuntimeDocument.MIN_SKILL_ID,
        MakeSkillRuntimeDocument.MAX_SKILL_ID + 1
    ):
        if not catalog.has_modern_id(skill_id) and not runtime.has_id(skill_id):
            return skill_id
    return MakeSkillRuntimeDocument.MAX_SKILL_ID

func _request_reload() -> void:
    if has_unsaved_changes():
        reload_dialog.popup_centered()
    else:
        _reload_now()

func _export_runtime() -> void:
    if not _commit_runtime_buffer():
        return
    _set_status("正在导出已发布技能到server/client...", false)
    var error := save_transaction.export_runtime(catalog, runtime)
    if error != OK:
        _show_error("导出C/S失败", save_transaction.last_error)
        _set_status("导出失败: %s" % save_transaction.last_error, true)
        return
    _runtime_export_state_cache.clear()
    _set_status("已发布技能已安全导出到server/config和client/config.", false)

func _scan_current_id() -> void:
    var entity := catalog.get_skill_entity(current_key)
    if entity.is_empty() or entity.get("modernId") is not int:
        _show_error("无法扫描引用", "当前技能尚未设置现代ID.")
        return
    var skill_id := int(entity["modernId"])
    _set_status("正在扫描技能ID %d的配置引用..." % skill_id, false)
    await get_tree().process_frame
    var references := reference_scanner.scan(skill_id)
    client_reference_text.text = _format_reference_results(skill_id, "client/config", references["client"] as Array)
    server_reference_text.text = _format_reference_results(skill_id, "server/config", references["server"] as Array)
    reference_dialog.popup_centered(Vector2i(1400, 820))
    _set_status("技能ID %d引用扫描完成." % skill_id, false)

func _format_reference_results(skill_id: int, scope: String, references: Array) -> String:
    var lines := PackedStringArray(["技能ID %d在%s命中%d处:" % [skill_id, scope, references.size()]])
    for reference in references:
        lines.append("%s:%d  %s" % [
            str((reference as Dictionary)["path"]),
            int((reference as Dictionary)["line"]),
            str((reference as Dictionary)["text"]),
        ])
    return "\n".join(lines)

func _matches_search(entity: Dictionary, query: String) -> bool:
    if query.is_empty():
        return true
    var values := [
        entity.get("key", ""),
        entity.get("modernId", ""),
        entity.get("name", ""),
        entity.get("description", ""),
        entity.get("firstVersion", "unknown"),
        _group_label(_group_key(entity)),
    ]
    for raw_entry in entity.get("entries", []):
        var entry := raw_entry as Dictionary
        values.append_array([
            entry.get("key", ""),
            entry.get("legacyId", ""),
            entry.get("name", ""),
            entry.get("description", ""),
            entry.get("handler", ""),
            entry.get("sourceRef", ""),
            _modern_mapping_text(entry),
        ])
    for value in values:
        if str(value).to_lower().contains(query):
            return true
    return false

func _group_key(entity: Dictionary) -> String:
    match group_option.get_selected_id():
        GROUP_VERSION:
            return str(entity.get("firstVersion", "unknown"))
        GROUP_SOURCE:
            return str(entity.get("sourceSystem", "unknown"))
        _:
            return str(entity.get("mechanicFamily", "other"))

func _group_label(key: String) -> String:
    match group_option.get_selected_id():
        GROUP_VERSION:
            return "%s版本" % key
        GROUP_SOURCE:
            return _source_label(key)
        _:
            return str((catalog.data.get("familyLabels", {}) as Dictionary).get(key, key))

func _ordered_group_keys(grouped: Dictionary) -> Array[String]:
    var result: Array[String] = []
    var preferred: Array = []
    match group_option.get_selected_id():
        GROUP_VERSION:
            preferred = catalog.data.get("versionOrder", []) as Array
        GROUP_SOURCE:
            preferred = (catalog.data.get("sourceLabels", {}) as Dictionary).keys()
        _:
            preferred = (catalog.data.get("familyLabels", {}) as Dictionary).keys()
    for raw_key in preferred:
        var key := str(raw_key)
        if grouped.has(key):
            result.append(key)
    for raw_key in grouped.keys():
        var key := str(raw_key)
        if key not in result:
            result.append(key)
    return result

func _source_label(key: String) -> String:
    return str((catalog.data.get("sourceLabels", {}) as Dictionary).get(key, key))

func _select_tree_key(key: String) -> void:
    var item := _tree_item_by_key.get(key) as TreeItem
    if item == null:
        return
    _changing_selection = true
    SHARED_THEME.restore_tree_selection(skill_tree, item)
    _changing_selection = false
    _show_entry(key)

func _select_option_metadata(option: OptionButton, value: String) -> void:
    for index in range(option.item_count):
        if str(option.get_item_metadata(index)) == value:
            option.select(index)
            return

func _refresh_summary() -> void:
    if not loaded:
        summary_label.text = "尚未加载"
        _refresh_action_buttons()
        return
    summary_label.text = "%d个技能 · %d条来源记录 · %d条运行配置%s" % [
        catalog.get_skill_entities().size(),
        catalog.get_skills().size(),
        runtime.get_ids().size(),
        " · 有未保存修改" if has_unsaved_changes() else "",
    ]
    var statistics := catalog.data.get("statistics", {}) as Dictionary
    summary_label.text += " · %d条宠物迁移参考" % int(statistics.get("petRuntimeReferenceSkills", 0))
    _refresh_action_buttons()

func _refresh_action_buttons() -> void:
    if save_button == null or export_button == null:
        return
    var dirty := loaded and has_unsaved_changes()
    if loaded and not dirty and _runtime_export_state_cache.is_empty():
        _runtime_export_state_cache = _inspect_runtime_export_state()
    SHARED_THEME.apply_save_export_buttons(
        save_button,
        export_button,
        loaded,
        dirty,
        _runtime_export_state_cache,
        "保存位置: %s" % ProjectSettings.globalize_path(MakeSkillCatalogDocument.DEFAULT_PATH).simplify_path(),
        "C: %s\nS: %s" % [
            ProjectSettings.globalize_path(MakeSkillSaveTransaction.CLIENT_RUNTIME_PATH).simplify_path(),
            ProjectSettings.globalize_path(MakeSkillSaveTransaction.SERVER_RUNTIME_PATH).simplify_path(),
        ]
    )

func _inspect_runtime_export_state(server_path := MakeSkillSaveTransaction.SERVER_RUNTIME_PATH, client_path := MakeSkillSaveTransaction.CLIENT_RUNTIME_PATH) -> Dictionary:
    if not loaded or has_unsaved_changes():
        return EXPORT_STATE.blocked()
    if catalog.has_external_change() or runtime.has_external_change():
        return EXPORT_STATE.invalid("技能RAW已被外部修改, 请重新加载后再操作.")
    var validation_error := save_transaction._validate_cross_file(catalog, runtime)
    if not validation_error.is_empty():
        return EXPORT_STATE.invalid(validation_error)
    var server_rendered := save_transaction.render_export(catalog, runtime, MakeSkillSaveTransaction.TARGET_SERVER)
    if server_rendered.has("error"):
        return EXPORT_STATE.invalid(str(server_rendered["error"]))
    var client_rendered := save_transaction.render_export(catalog, runtime, MakeSkillSaveTransaction.TARGET_CLIENT)
    if client_rendered.has("error"):
        return EXPORT_STATE.invalid(str(client_rendered["error"]))
    return EXPORT_STATE.inspect_yaml_outputs([
        {"path": server_path, "text": server_rendered["text"]},
        {"path": client_path, "text": client_rendered["text"]},
    ])

func _set_status(message: String, is_error: bool) -> void:
    status_label.text = message
    status_label.modulate = SET_THEME.status_color(self, "deleted") if is_error else Color.WHITE
    _refresh_summary()

func _show_error(title: String, message: String) -> void:
    error_dialog.title = title
    error_dialog.dialog_text = message
    error_dialog.popup_centered()

func _join_values(values, separator: String) -> String:
    if values is not Array:
        return str(values)
    var strings := PackedStringArray()
    for value in values:
        strings.append(str(value))
    return separator.join(strings)

func _add_button(parent: Control, text: String, callable: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.pressed.connect(callable)
    parent.add_child(button)
    return button

func _new_label(text: String) -> Label:
    var label := Label.new()
    label.text = text
    return label
