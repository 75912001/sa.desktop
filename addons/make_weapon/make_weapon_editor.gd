@tool
class_name MakeWeaponEditor
extends Control

const Proto := preload("res://proto/sa.pb.gd")
const CatalogSet := preload("res://addons/make_weapon/model/weapon_catalog_set.gd")
const SetCatalog := preload("res://addons/make_set/model/set_catalog.gd")
const SkillCatalog := preload("res://addons/make_skill/model/skill_catalog_document.gd")
const WEAPON_THEME := preload("res://addons/make_weapon/make_weapon_theme.gd")
const SHARED_THEME := preload("res://addons/shared/stone_editor_theme.gd")
const LIST_SPRITE_MAX_SIZE := 32
const DEFAULT_COLUMN_PREFERENCES_PATH := "user://make_weapon_preferences.cfg"

const STATUS_OPTIONS := [
    {"status": "published", "label": "已发布"},
    {"status": "draft", "label": "草稿"},
    {"status": "deleted", "label": "删除"},
]
const STATUS_LABELS := ["已发布", "草稿", "删除"]
const ELEMENT_VALUE_OPTIONS := [10, 20, 30, 40, 50, 60, 70, 80, 90, 100]
const BATCH_STATUS_OPTIONS := [
    {"status": "published", "label": "发布"},
    {"status": "draft", "label": "草稿"},
]

const EXPORT_STATE_BLOCKED := "blocked"
const EXPORT_STATE_OUTDATED := "outdated"
const EXPORT_STATE_SYNCED := "synced"
const EXPORT_STATE_INVALID := "invalid"

const ENUM_OPTIONS := {
    "profession": [
        [Proto.CharacterProfession.CharacterProfession_None, "无职业"],
        [Proto.CharacterProfession.CharacterProfession_Fighter, "战士"],
        [Proto.CharacterProfession.CharacterProfession_Wizard, "巫师"],
        [Proto.CharacterProfession.CharacterProfession_Hunter, "猎人"],
    ],
    "elementType": [
        [Proto.AssetElemental.AssetElemental_Unspecified, "无元素"],
        [Proto.AssetElemental.AssetElemental_Earth, "地"],
        [Proto.AssetElemental.AssetElemental_Water, "水"],
        [Proto.AssetElemental.AssetElemental_Fire, "火"],
        [Proto.AssetElemental.AssetElemental_Wind, "风"],
    ],
}

const NUMERIC_GROUPS := [
    {
        "title": "基础",
        "fields": [
            ["level", "角色等级"],
            ["profession", "职业限制"],
            ["setId", "套装ID"],
            ["elementType", "元素类型"],
            ["elementValue", "元素值"],
            ["magicId", "魔法ID"],
            ["magicMp", "魔法耗蓝"],
        ],
    },
    {
        "title": "数值",
        "fields": [
            ["attackCount", "攻击次数"],
            ["attack", "攻击"],
            ["defence", "防御"],
            ["quick", "敏捷"],
            ["hp", "生命"],
            ["mp", "魔力"],
            ["luck", "运气"],
            ["charm", "魅力"],
            ["avoid", "回避"],
            ["critical", "暴击"],
            ["counterModifier", "反击(万分比)"],
            ["damageBonusPercent", "伤害加成(万分比)"],
            ["critDamageBonusPercent", "暴击伤害加成(万分比)"],
        ],
    },
    {
        "title": "抗性",
        "fields": [
            ["poison", "中毒抗性"],
            ["paralysis", "麻痹抗性"],
            ["sleep", "睡眠抗性"],
            ["stone", "石化抗性"],
            ["drunk", "酒醉抗性"],
            ["confusion", "混乱抗性"],
        ],
    },
]

const LIST_COLUMNS := [
    {"field": "id", "label": "ID", "kind": "optional_int", "width": 210},
    {"field": "status", "label": "状态", "kind": "status", "width": 120},
    {"field": "idTier", "label": "等级", "kind": "int", "width": 90},
    {"field": "name", "label": "名称", "kind": "text", "width": 220},
    {"field": "effectString", "label": "说明", "kind": "text", "width": 380},
    {"field": "level", "label": "角色等级", "kind": "int", "width": 90},
    {"field": "profession", "label": "职业限制", "kind": "enum", "width": 100},
    {"field": "setId", "label": "套装ID", "kind": "set", "width": 220},
    {"field": "elementType", "label": "元素类型", "kind": "enum", "width": 90},
    {"field": "elementValue", "label": "元素值", "kind": "element_value", "width": 80},
    # 魔法ID 单元格显示 "技能ID. 技能名称", 长技能名(如 "8100200. 乾坤大挪移[未完成]")
    # 加上右侧下拉箭头会超过普通文本列宽度, 因此这里给足宽度避免当前魔法被裁切.
    {"field": "magicId", "label": "魔法ID", "kind": "character_skill", "width": 360},
    {"field": "attackCount", "label": "攻击次数", "kind": "range", "width": 120},
    {"field": "attack", "label": "攻击", "kind": "range", "width": 120},
    {"field": "defence", "label": "防御", "kind": "range", "width": 120},
    {"field": "quick", "label": "敏捷", "kind": "range", "width": 120},
    {"field": "hp", "label": "HP", "kind": "range", "width": 120},
    {"field": "mp", "label": "MP", "kind": "range", "width": 120},
    {"field": "luck", "label": "运气", "kind": "range", "width": 120},
    {"field": "charm", "label": "魅力", "kind": "range", "width": 120},
    {"field": "avoid", "label": "回避", "kind": "range", "width": 120},
    {"field": "critical", "label": "暴击", "kind": "range", "width": 120},
    {"field": "counterModifier", "label": "反击(万分比)", "kind": "range", "width": 140},
    {"field": "damageBonusPercent", "label": "伤害加成(万分比)", "kind": "range", "width": 160},
    {"field": "critDamageBonusPercent", "label": "暴击伤害加成(万分比)", "kind": "range", "width": 180},
    {"field": "poison", "label": "中毒抗性", "kind": "range", "width": 120},
    {"field": "paralysis", "label": "麻痹抗性", "kind": "range", "width": 120},
    {"field": "sleep", "label": "睡眠抗性", "kind": "range", "width": 120},
    {"field": "stone", "label": "石化抗性", "kind": "range", "width": 120},
    {"field": "drunk", "label": "酒醉抗性", "kind": "range", "width": 120},
    {"field": "confusion", "label": "混乱抗性", "kind": "range", "width": 120},
    {"field": "originalId", "label": "原版ID", "kind": "readonly", "width": 90},
    {"field": "atlas", "label": "图集", "kind": "readonly", "width": 150},
    {"field": "frameId", "label": "帧ID", "kind": "optional_int", "width": 90},
    {"field": "originalPrice", "label": "价格", "kind": "readonly_optional_int", "width": 90},
]

const COLUMN_GROUPS := [
    {
        "title": "常用",
        "fields": ["id", "status", "idTier", "name", "effectString"],
    },
    {
        "title": "基础",
        "fields": ["level", "profession", "setId", "elementType", "elementValue", "magicId"],
    },
    {
        "title": "数值",
        "fields": [
            "attackCount", "attack", "defence", "quick", "hp", "mp", "luck", "charm",
            "avoid", "critical", "counterModifier", "damageBonusPercent", "critDamageBonusPercent",
        ],
    },
    {
        "title": "抗性",
        "fields": ["poison", "paralysis", "sleep", "stone", "drunk", "confusion"],
    },
    {
        "title": "资源参考",
        "fields": ["originalId", "atlas", "frameId", "originalPrice"],
    },
]

var catalog := CatalogSet.new()
var set_catalog := SetCatalog.new()
var skill_catalog := SkillCatalog.new()
var assets := MakeWeaponAssetCatalog.new()
var validator := MakeWeaponValidator.new()
var renderer := MakeWeaponRuntimeRenderer.new()
var storage := MakeWeaponStorage.new()
var reference_scanner := MakeWeaponReferenceScanner.new()
var loaded := false
var current_identity := ""
var _tree_item_by_identity: Dictionary = {}
var _pending_id_change: Dictionary = {}
var _pending_target_field := ""

var summary_label: Label
var status_label: Label
var save_button: Button
var export_button: Button
var catalog_status_select: OptionButton
var catalog_note_edit: LineEdit
var search_edit: LineEdit
var status_filter: OptionButton
var weapon_type_tabs: TabBar
var weapon_tree: Tree
var error_dialog: AcceptDialog
var reload_dialog: ConfirmationDialog
var id_change_dialog: ConfirmationDialog
var reference_dialog: AcceptDialog
var client_reference_text: TextEdit
var server_reference_text: TextEdit
var add_dialog: ConfirmationDialog
var add_type_option: OptionButton
var add_id_edit: LineEdit
var status_menu: PopupMenu
var field_target_menu: PopupMenu
var column_button: Button
var column_dialog: ConfirmationDialog
var column_search_edit: LineEdit
var column_empty_state: VBoxContainer
var _column_checkbox_by_field: Dictionary = {}
var _hidden_column_fields: Dictionary = {}
var _pending_hidden_column_fields: Dictionary = {}
var _visible_columns: Array[Dictionary] = []
var column_preferences_path := DEFAULT_COLUMN_PREFERENCES_PATH
var _ui_scale := 1.0
var _updating_catalog_metadata := false
var _runtime_export_state_cache: Dictionary = {}
var _character_skill_options: Array[Dictionary] = []
var _set_options: Array[Dictionary] = []

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _ui_scale = WEAPON_THEME.apply(self)
    _load_column_preferences()
    _build_interface()

func activate_editor() -> void:
    if not loaded:
        call_deferred("_reload_now")
    else:
        # 再次进入主屏时重新读取运行文件, 及时反映编辑器外部产生的C/S变化.
        _runtime_export_state_cache.clear()
        _refresh_action_buttons()

func shutdown_editor() -> void:
    pass

func has_unsaved_changes() -> bool:
    return loaded and catalog.is_dirty()

func _build_interface() -> void:
    var background := PanelContainer.new()
    background.name = "WeaponBackground"
    background.theme_type_variation = &"WeaponRootPanel"
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    background.size_flags_vertical = Control.SIZE_EXPAND_FILL
    add_child(background)

    var page := VBoxContainer.new()
    page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_theme_constant_override("separation", roundi(6 * _ui_scale))
    background.add_child(page)

    var header_panel := PanelContainer.new()
    header_panel.theme_type_variation = &"WeaponToolbarPanel"
    page.add_child(header_panel)
    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", roundi(6 * _ui_scale))
    header_panel.add_child(header)
    var title := Label.new()
    title.name = "EditorTitle"
    title.text = "武器编辑器"
    title.theme_type_variation = &"WeaponTitleLabel"
    header.add_child(title)
    catalog_status_select = OptionButton.new()
    catalog_status_select.name = "CatalogStatus"
    catalog_status_select.tooltip_text = "武器目录整体编辑状态, 保存到8个RAW文件的顶层status字段."
    catalog_status_select.add_item("发布")
    catalog_status_select.set_item_metadata(0, "published")
    catalog_status_select.add_item("草稿")
    catalog_status_select.set_item_metadata(1, "draft")
    catalog_status_select.item_selected.connect(_on_catalog_status_selected)
    header.add_child(catalog_status_select)
    catalog_note_edit = LineEdit.new()
    catalog_note_edit.name = "CatalogNote"
    catalog_note_edit.placeholder_text = "备注"
    catalog_note_edit.tooltip_text = "记录武器目录整体备注, 保存到8个RAW文件的顶层note字段."
    catalog_note_edit.custom_minimum_size.x = roundi(260 * _ui_scale)
    catalog_note_edit.text_changed.connect(_on_catalog_note_changed)
    header.add_child(catalog_note_edit)
    summary_label = Label.new()
    summary_label.theme_type_variation = &"WeaponSummaryLabel"
    summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(summary_label)
    save_button = _add_button(header, "RAW尚未加载", _save_catalog)
    export_button = _add_button(header, "C/S尚未加载", _export_runtime)
    SHARED_THEME.apply_action_button(save_button, "RAW尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "武器目录尚未加载")
    SHARED_THEME.apply_action_button(export_button, "C/S尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "武器目录尚未加载")
    _add_button(header, "新增武器", _open_add_dialog)
    _add_button(header, "扫描ID引用", _scan_current_id)
    _add_button(header, "重新加载", _request_reload)

    var filter_panel := PanelContainer.new()
    filter_panel.theme_type_variation = &"WeaponFilterPanel"
    page.add_child(filter_panel)
    var filters := HBoxContainer.new()
    filters.add_theme_constant_override("separation", roundi(6 * _ui_scale))
    filter_panel.add_child(filters)
    search_edit = LineEdit.new()
    search_edit.placeholder_text = "搜索ID、原版ID、帧ID、名称或说明"
    search_edit.clear_button_enabled = true
    search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    search_edit.text_changed.connect(func(_value): _rebuild_tree())
    filters.add_child(search_edit)
    filters.add_child(_new_label("状态"))
    status_filter = OptionButton.new()
    status_filter.add_item("全部")
    status_filter.set_item_metadata(0, "")
    status_filter.add_item("草稿")
    status_filter.set_item_metadata(1, "draft")
    status_filter.add_item("已发布")
    status_filter.set_item_metadata(2, "published")
    status_filter.item_selected.connect(func(_index): _rebuild_tree())
    filters.add_child(status_filter)
    column_button = _add_button(filters, "", _open_column_dialog)
    _refresh_column_button()

    # 8 个标签分别对应8个武器源文件, 每次只展示和编辑当前类型的记录及文件级字段归属.
    weapon_type_tabs = TabBar.new()
    weapon_type_tabs.name = "WeaponTypeTabs"
    weapon_type_tabs.theme_type_variation = &"WeaponTypeTabs"
    weapon_type_tabs.custom_minimum_size = Vector2(0, 30)
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        weapon_type_tabs.add_tab(MakeWeaponSchema.type_label(weapon_type))
    weapon_type_tabs.current_tab = 0
    weapon_type_tabs.tab_changed.connect(_on_type_tab_changed)
    page.add_child(weapon_type_tabs)

    weapon_tree = Tree.new()
    weapon_tree.theme_type_variation = &"WeaponListTree"
    # 武器表格使用字段级映射和业务分组选择器, 避免共享视觉隐藏影响动态编辑列.
    weapon_tree.set_meta("stone_column_visibility_disabled", true)
    weapon_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    weapon_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    weapon_tree.select_mode = Tree.SELECT_ROW
    weapon_tree.hide_root = true
    weapon_tree.column_titles_visible = true
    weapon_tree.add_theme_constant_override("icon_max_width", LIST_SPRITE_MAX_SIZE)
    weapon_tree.item_selected.connect(_on_tree_selected)
    weapon_tree.item_edited.connect(_on_tree_item_edited)
    weapon_tree.column_title_clicked.connect(_on_tree_column_title_clicked)
    weapon_tree.gui_input.connect(_on_weapon_tree_gui_input)
    page.add_child(weapon_tree)

    column_empty_state = VBoxContainer.new()
    column_empty_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column_empty_state.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column_empty_state.alignment = BoxContainer.ALIGNMENT_CENTER
    var empty_label := _new_label("未选择显示列")
    empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column_empty_state.add_child(empty_label)
    var choose_columns_button := Button.new()
    choose_columns_button.text = "选择显示列"
    choose_columns_button.pressed.connect(_open_column_dialog)
    column_empty_state.add_child(choose_columns_button)
    page.add_child(column_empty_state)
    _configure_tree_columns()

    var status_panel := PanelContainer.new()
    status_panel.theme_type_variation = &"WeaponStatusPanel"
    page.add_child(status_panel)
    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_panel.add_child(status_label)

    _build_dialogs()

func _build_dialogs() -> void:
    status_menu = PopupMenu.new()
    status_menu.name = "WeaponListStatusMenu"
    for option_index in range(BATCH_STATUS_OPTIONS.size()):
        status_menu.add_item(str(BATCH_STATUS_OPTIONS[option_index]["label"]), option_index)
    status_menu.id_pressed.connect(_set_visible_status_by_option_index)
    add_child(status_menu)
    field_target_menu = PopupMenu.new()
    field_target_menu.name = "WeaponFieldTargetMenu"
    for option_index in range(3):
        field_target_menu.add_item(["[C]", "[S]", "[C/S]"][option_index], option_index)
    field_target_menu.id_pressed.connect(_set_field_target_by_option_index)
    add_child(field_target_menu)
    _build_column_dialog()
    error_dialog = AcceptDialog.new()
    error_dialog.min_size = Vector2i(700, 260)
    add_child(error_dialog)
    reload_dialog = ConfirmationDialog.new()
    reload_dialog.title = "放弃未保存修改"
    reload_dialog.dialog_text = "重新加载会丢弃武器目录中尚未保存的修改. 是否继续?"
    reload_dialog.ok_button_text = "放弃并重新加载"
    reload_dialog.confirmed.connect(_reload_now)
    add_child(reload_dialog)
    id_change_dialog = ConfirmationDialog.new()
    id_change_dialog.title = "修改已发布武器ID"
    id_change_dialog.ok_button_text = "确认修改"
    id_change_dialog.confirmed.connect(_confirm_published_id_change)
    id_change_dialog.canceled.connect(_cancel_published_id_change)
    add_child(id_change_dialog)
    reference_dialog = AcceptDialog.new()
    reference_dialog.title = "武器ID引用扫描"
    reference_dialog.min_size = Vector2i(1400, 820)
    var reference_sections := VBoxContainer.new()
    reference_sections.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT,
        Control.PRESET_MODE_MINSIZE,
        16
    )
    reference_sections.offset_bottom = -56
    reference_sections.add_theme_constant_override("separation", 12)
    for definition in [
        ["client/config", "client_reference_text"],
        ["server/config", "server_reference_text"],
    ]:
        var column := VBoxContainer.new()
        column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        column.size_flags_vertical = Control.SIZE_EXPAND_FILL
        column.add_child(_new_label(str(definition[0])))
        var output := TextEdit.new()
        output.editable = false
        output.wrap_mode = TextEdit.LINE_WRAPPING_NONE
        output.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        output.size_flags_vertical = Control.SIZE_EXPAND_FILL
        column.add_child(output)
        reference_sections.add_child(column)
        if str(definition[1]) == "client_reference_text":
            client_reference_text = output
        else:
            server_reference_text = output
    reference_dialog.add_child(reference_sections)
    add_child(reference_dialog)
    add_dialog = ConfirmationDialog.new()
    add_dialog.title = "新增武器草稿"
    add_dialog.ok_button_text = "新增"
    add_dialog.min_size = Vector2i(420, 160)
    add_dialog.confirmed.connect(_add_weapon)
    var add_form := GridContainer.new()
    add_form.columns = 2
    add_form.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
    add_form.offset_bottom = -56
    add_form.add_child(_new_label("武器类型"))
    add_type_option = OptionButton.new()
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        add_type_option.add_item(MakeWeaponSchema.type_label(weapon_type))
        add_type_option.set_item_metadata(add_type_option.item_count - 1, weapon_type)
    add_form.add_child(add_type_option)
    add_form.add_child(_new_label("ID"))
    add_id_edit = LineEdit.new()
    add_id_edit.placeholder_text = "请输入所属武器类型区间内的唯一ID"
    add_form.add_child(add_id_edit)
    add_dialog.add_child(add_form)
    add_child(add_dialog)
    for dialog in [column_dialog, error_dialog, reload_dialog, id_change_dialog, reference_dialog, add_dialog]:
        dialog.theme = theme

func _build_column_dialog() -> void:
    column_dialog = ConfirmationDialog.new()
    column_dialog.title = "显示列"
    column_dialog.ok_button_text = "应用"
    column_dialog.cancel_button_text = "取消"
    column_dialog.min_size = Vector2i(760, 640)
    column_dialog.confirmed.connect(_apply_column_selection)
    var content := VBoxContainer.new()
    content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
    content.offset_bottom = -56
    content.add_theme_constant_override("separation", 8)
    column_search_edit = LineEdit.new()
    column_search_edit.placeholder_text = "搜索列名"
    column_search_edit.clear_button_enabled = true
    column_search_edit.text_changed.connect(_filter_column_checkboxes)
    content.add_child(column_search_edit)
    var actions := HBoxContainer.new()
    actions.add_child(_dialog_button("全选", func(): _set_all_columns_pending(true)))
    actions.add_child(_dialog_button("清空", func(): _set_all_columns_pending(false)))
    actions.add_child(_dialog_button("恢复默认", func(): _set_all_columns_pending(true)))
    content.add_child(actions)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.add_child(scroll)
    var groups := VBoxContainer.new()
    groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    groups.add_theme_constant_override("separation", 10)
    scroll.add_child(groups)
    for raw_group in COLUMN_GROUPS:
        var group := raw_group as Dictionary
        groups.add_child(_new_label(str(group["title"])))
        var grid := GridContainer.new()
        grid.columns = 3
        grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        groups.add_child(grid)
        for raw_field in group["fields"]:
            var field := str(raw_field)
            var definition := _column_definition_by_field(field)
            var checkbox := CheckBox.new()
            checkbox.text = str(definition["label"])
            checkbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            checkbox.toggled.connect(func(pressed: bool):
                if pressed:
                    _pending_hidden_column_fields.erase(field)
                else:
                    _pending_hidden_column_fields[field] = true
            )
            grid.add_child(checkbox)
            _column_checkbox_by_field[field] = checkbox
    column_dialog.add_child(content)
    add_child(column_dialog)

func _dialog_button(text: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.pressed.connect(callback)
    return button

func _refresh_field_targets_ui() -> void:
    if not loaded:
        return
    var weapon_type := _current_weapon_type()
    for column in range(_visible_columns.size()):
        var definition := _visible_columns[column] as Dictionary
        var field := str(definition["field"])
        var title := str(definition["label"])
        if MakeWeaponSchema.is_field_target_configurable(field):
            title += " %s" % _field_target_label(catalog.get_field_target(weapon_type, field))
        weapon_tree.set_column_title(column, title)

func _load_column_preferences() -> void:
    _hidden_column_fields.clear()
    if column_preferences_path.is_empty() or not FileAccess.file_exists(column_preferences_path):
        _refresh_visible_columns()
        return
    var config := ConfigFile.new()
    var error := config.load(column_preferences_path)
    if error != OK:
        push_warning("无法加载武器编辑器列偏好, 已使用默认列: %s" % column_preferences_path)
        _refresh_visible_columns()
        return
    var stored_fields = config.get_value("columns", "hidden_fields", PackedStringArray())
    if stored_fields is not PackedStringArray and stored_fields is not Array:
        push_warning("武器编辑器列偏好格式无效, 已使用默认列: %s" % column_preferences_path)
        _refresh_visible_columns()
        return
    for raw_field in stored_fields:
        var field := str(raw_field)
        if not _column_definition_by_field(field).is_empty():
            _hidden_column_fields[field] = true
    _refresh_visible_columns()

func _save_column_preferences() -> Error:
    if column_preferences_path.is_empty():
        return OK
    var hidden_fields := PackedStringArray()
    for definition in LIST_COLUMNS:
        var field := str((definition as Dictionary)["field"])
        if _hidden_column_fields.has(field):
            hidden_fields.append(field)
    var config := ConfigFile.new()
    config.set_value("columns", "hidden_fields", hidden_fields)
    return config.save(column_preferences_path)

func _refresh_visible_columns() -> void:
    _visible_columns.clear()
    for definition in LIST_COLUMNS:
        var typed_definition := definition as Dictionary
        if not _hidden_column_fields.has(str(typed_definition["field"])):
            _visible_columns.append(typed_definition)

func _configure_tree_columns() -> void:
    _refresh_visible_columns()
    var has_visible_columns := not _visible_columns.is_empty()
    weapon_tree.visible = has_visible_columns
    column_empty_state.visible = not has_visible_columns
    weapon_tree.columns = maxi(1, _visible_columns.size())
    if has_visible_columns:
        for column in range(_visible_columns.size()):
            var definition := _visible_columns[column] as Dictionary
            weapon_tree.set_column_expand(column, false)
            weapon_tree.set_column_custom_minimum_width(column, int(definition["width"]))
            weapon_tree.set_column_title(column, str(definition["label"]))
        weapon_tree.set_column_clip_content(0, false)
    _refresh_column_button()

func _refresh_column_button() -> void:
    if column_button != null:
        column_button.text = "显示列 %d/%d" % [_visible_columns.size(), LIST_COLUMNS.size()]

func _open_column_dialog() -> void:
    _pending_hidden_column_fields = _hidden_column_fields.duplicate()
    column_search_edit.text = ""
    _sync_column_checkboxes()
    column_dialog.popup_centered(column_dialog.min_size)

func _sync_column_checkboxes() -> void:
    for raw_field in _column_checkbox_by_field:
        var field := str(raw_field)
        var checkbox := _column_checkbox_by_field[field] as CheckBox
        checkbox.set_pressed_no_signal(not _pending_hidden_column_fields.has(field))

func _filter_column_checkboxes(query: String) -> void:
    var normalized_query := query.strip_edges().to_lower()
    for raw_field in _column_checkbox_by_field:
        var field := str(raw_field)
        var checkbox := _column_checkbox_by_field[field] as CheckBox
        checkbox.visible = normalized_query.is_empty() or (
            normalized_query in checkbox.text.to_lower() or normalized_query in field.to_lower()
        )

func _set_all_columns_pending(visible: bool) -> void:
    _pending_hidden_column_fields.clear()
    if not visible:
        for definition in LIST_COLUMNS:
            _pending_hidden_column_fields[str((definition as Dictionary)["field"])] = true
    _sync_column_checkboxes()

func _apply_column_selection() -> void:
    _hidden_column_fields = _pending_hidden_column_fields.duplicate()
    var error := _save_column_preferences()
    if error != OK:
        _show_error("列偏好保存失败", "无法保存本机列显示偏好: %s" % column_preferences_path)
    _configure_tree_columns()
    if loaded:
        _refresh_field_targets_ui()
        _rebuild_tree()

func _column_definition_by_field(field: String) -> Dictionary:
    for definition in LIST_COLUMNS:
        var typed_definition := definition as Dictionary
        if str(typed_definition["field"]) == field:
            return typed_definition
    return {}

func _visible_column_index(field: String) -> int:
    for column in range(_visible_columns.size()):
        if str((_visible_columns[column] as Dictionary)["field"]) == field:
            return column
    return -1

func _visible_column_definition(column: int) -> Dictionary:
    if column < 0 or column >= _visible_columns.size():
        return {}
    return _visible_columns[column]

func _on_type_tab_changed(_index: int) -> void:
    _refresh_field_targets_ui()
    _rebuild_tree()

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
    _set_status("武器目录整体状态已修改, 尚未保存RAW.", false)

func _apply_catalog_status_color(status: String) -> void:
    var color := WEAPON_THEME.status_color(self, status)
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
    _set_status("武器目录整体备注已修改, 尚未保存RAW.", false)

func _set_field_target_by_option_index(option_index: int) -> void:
    if _pending_target_field.is_empty() or option_index < 0 or option_index >= 3:
        return
    var field := _pending_target_field
    _pending_target_field = ""
    var target: String = ["client", "server", "both"][option_index]
    var weapon_type := _current_weapon_type()
    var error := catalog.set_field_target(weapon_type, field, target)
    if error != OK:
        _set_status("字段归属修改失败: %s" % catalog.last_error, true)
        return
    _set_status("%s文件的字段%s归属已改为%s, 保存RAW后写回源文件." % [
        MakeWeaponSchema.type_label(weapon_type), field, _field_target_label(target),
    ], false)
    _refresh_field_targets_ui()

func _field_target_label(target: String) -> String:
    return {"client": "[C]", "server": "[S]", "both": "[C/S]"}.get(target, "[C/S]")

func _reload_now() -> void:
    _set_status("正在加载武器目录、套装、角色技能和8类道具图集...", false)
    var new_catalog := CatalogSet.new()
    var load_error := new_catalog.load_default_files()
    if load_error != OK:
        _show_error("武器目录加载失败", new_catalog.last_error)
        _set_status("加载失败: %s" % new_catalog.last_error, true)
        return
    var new_set_catalog := SetCatalog.new()
    var set_load_error := new_set_catalog.load_default_file()
    if set_load_error != OK:
        _show_error("套装目录加载失败", new_set_catalog.last_error)
        _set_status("套装目录加载失败: %s" % new_set_catalog.last_error, true)
        return
    var new_skill_catalog := SkillCatalog.new()
    var skill_error := new_skill_catalog.load_default_file()
    if skill_error != OK:
        _show_error("技能目录加载失败", new_skill_catalog.last_error)
        _set_status("技能目录加载失败: %s" % new_skill_catalog.last_error, true)
        return
    var new_assets := MakeWeaponAssetCatalog.new()
    var asset_error := new_assets.load_weapon_assets()
    if asset_error != OK:
        _show_error("武器资源加载失败", new_assets.last_error)
        _set_status("资源加载失败: %s" % new_assets.last_error, true)
        return
    catalog = new_catalog
    set_catalog = new_set_catalog
    _set_options = _build_set_options(set_catalog)
    skill_catalog = new_skill_catalog
    _character_skill_options = _build_character_skill_options(skill_catalog)
    assets = new_assets
    loaded = true
    _runtime_export_state_cache.clear()
    current_identity = ""
    _refresh_catalog_metadata()
    _refresh_field_targets_ui()
    _rebuild_tree()
    _refresh_summary()
    _refresh_action_buttons()
    _set_status("武器目录已加载. 保存RAW与导出C/S是两个独立操作.", false)

func _rebuild_tree() -> void:
    if not loaded:
        return
    var previous_identity := current_identity
    weapon_tree.clear()
    _tree_item_by_identity.clear()
    var root := weapon_tree.create_item()
    var query := search_edit.text.strip_edges().to_lower()
    var selected_status := str(status_filter.get_item_metadata(status_filter.selected))
    var type_tab_index := clampi(weapon_type_tabs.current_tab, 0, MakeWeaponSchema.WEAPON_TYPE_ORDER.size() - 1)
    var weapon_type: String = MakeWeaponSchema.WEAPON_TYPE_ORDER[type_tab_index]
    var first_item: TreeItem
    var records: Array[Dictionary] = []
    for raw_record in catalog.get_records():
        var record := raw_record as Dictionary
        if str(record["weaponType"]) != weapon_type:
            continue
        if not selected_status.is_empty() and str(record["status"]) != selected_status:
            continue
        if not _matches_search(record, query):
            continue
        records.append(record)
    if not records.is_empty():
        records.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
            var left_id := int(left["id"]) if left.get("id") is int else 2_147_483_647
            var right_id := int(right["id"]) if right.get("id") is int else 2_147_483_647
            if left_id != right_id:
                return left_id < right_id
            var left_original := int(left["originalId"]) if left.get("originalId") is int else 2_147_483_647
            var right_original := int(right["originalId"]) if right.get("originalId") is int else 2_147_483_647
            return left_original < right_original
        )
        for record in records:
            if _visible_columns.is_empty():
                break
            var identity := catalog.get_record_identity(record)
            var item := weapon_tree.create_item(root)
            item.set_metadata(0, identity)
            for column in range(_visible_columns.size()):
                _populate_tree_cell(item, column, record)
            _refresh_tree_item_sprite(item, record)
            _tree_item_by_identity[identity] = item
            if first_item == null:
                first_item = item
    # 当前标签文本附带搜索和状态筛选后的记录数.
    weapon_type_tabs.set_tab_title(type_tab_index, "%s(%d)" % [
        MakeWeaponSchema.type_label(weapon_type),
        records.size(),
    ])
    if _tree_item_by_identity.has(previous_identity):
        _select_tree_identity(previous_identity)
    elif first_item != null:
        _select_tree_identity(str(first_item.get_metadata(0)))
    elif not _visible_columns.is_empty():
        current_identity = ""

func _populate_tree_cell(item: TreeItem, column: int, record: Dictionary) -> void:
    var definition := _visible_column_definition(column)
    var field := str(definition["field"])
    var kind := str(definition["kind"])
    var value = MakeWeaponSchema.atlas_name(str(record["weaponType"])) if field == "atlas" else record.get(field)
    if kind == "status":
        var status := str(value)
        item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
        item.set_text(column, ",".join(STATUS_LABELS))
        item.set_range_config(column, 0, STATUS_OPTIONS.size() - 1, 1.0)
        item.set_range(column, _status_option_index(status))
        item.set_custom_color(column, WEAPON_THEME.status_color(self, status))
        item.set_tooltip_text(column, "点击当前行可单独修改; 点击表头可统一修改当前列表.")
    elif kind == "enum":
        var options := ENUM_OPTIONS[field] as Array
        item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
        item.set_text(column, _enum_labels(options))
        item.set_range_config(column, 0, options.size() - 1, 1.0)
        item.set_range(column, _enum_option_index(options, int(value)))
    elif kind == "set":
        var option_index := _set_option_index(_set_options, int(value))
        if option_index < 0:
            item.set_text(column, _invalid_set_label(int(value)))
            item.set_tooltip_text(column, "当前套装未发布或不存在, 不能作为新选择. 请先修正套装目录.")
        else:
            item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
            item.set_text(column, _set_option_labels(_set_options))
            item.set_range_config(column, 0, _set_options.size() - 1, 1.0)
            item.set_range(column, option_index)
    elif kind == "element_value":
        if int(record.get("elementType", 0)) == Proto.AssetElemental.AssetElemental_Unspecified:
            item.set_text(column, "0")
        else:
            item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
            item.set_text(column, _integer_labels(ELEMENT_VALUE_OPTIONS))
            item.set_range_config(column, 0, ELEMENT_VALUE_OPTIONS.size() - 1, 1.0)
            item.set_range(column, ELEMENT_VALUE_OPTIONS.find(int(value)))
    elif kind == "character_skill":
        var options := _character_skill_options_for_value(int(value))
        item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
        item.set_text(column, _character_skill_labels(options))
        item.set_range_config(column, 0, options.size() - 1, 1.0)
        item.set_range(column, _character_skill_option_index(options, int(value)))
        item.set_tooltip_text(column, "仅可选择技能目录中已发布且角色可用的技能.")
    elif kind == "range":
        item.set_text(column, _format_range(value as Array))
    elif kind in ["optional_int", "readonly_optional_int"]:
        item.set_text(column, str(value) if value is int else "")
    else:
        item.set_text(column, str(value))
    item.set_editable(
        column,
        kind not in ["readonly", "readonly_optional_int"]
        and not (kind == "element_value" and int(record.get("elementType", 0)) == 0)
        and not (kind == "set" and _set_option_index(_set_options, int(value)) < 0)
    )
    item.set_metadata(column, catalog.get_record_identity(record))
    # 整行统一使用状态色, 横向滚动时无需回到状态列也能识别发布状态.
    item.set_custom_color(column, WEAPON_THEME.status_color(self, str(record["status"])))
    if field == "id":
        item.set_text_overrun_behavior(column, TextServer.OVERRUN_NO_TRIMMING)

func _status_option_index(status: String) -> int:
    for option_index in range(STATUS_OPTIONS.size()):
        if str(STATUS_OPTIONS[option_index]["status"]) == status:
            return option_index
    return 1

func _enum_labels(options: Array) -> String:
    var labels := PackedStringArray()
    for option in options:
        labels.append(str((option as Array)[1]))
    return ",".join(labels)

func _integer_labels(options: Array) -> String:
    var labels := PackedStringArray()
    for option in options:
        labels.append(str(option))
    return ",".join(labels)

func _build_set_options(source_catalog: MakeSetCatalog) -> Array[Dictionary]:
    var options: Array[Dictionary] = [{"id": 0, "label": "0 - 无套装"}]
    for raw_record in source_catalog.find_sets("", "published"):
        var record := raw_record as Dictionary
        var set_id := int(record["setId"])
        # Tree 范围选项使用半角逗号分隔, 名称中的逗号只在下拉显示时替换为空格.
        var name := str(record["name"]).replace(",", " ")
        options.append({"id": set_id, "label": "%d - %s" % [set_id, name]})
    return options

func _set_option_labels(options: Array[Dictionary]) -> String:
    var labels := PackedStringArray()
    for option in options:
        labels.append(str(option["label"]))
    return ",".join(labels)

func _set_option_index(options: Array[Dictionary], set_id: int) -> int:
    for option_index in range(options.size()):
        if int(options[option_index]["id"]) == set_id:
            return option_index
    return -1

func _invalid_set_label(set_id: int) -> String:
    var record := set_catalog.get_set(set_id)
    if record.is_empty():
        return "%d - 不存在" % set_id
    return "%d - %s (未发布)" % [set_id, str(record["name"])]

func _build_character_skill_options(source_catalog: MakeSkillCatalogDocument) -> Array[Dictionary]:
    var options: Array[Dictionary] = [{"id": 0, "label": "0. 无魔法"}]
    for raw_entity in source_catalog.get_skill_entities():
        var entity := raw_entity as Dictionary
        var skill_id = entity.get("modernId")
        if (
            skill_id is int
            and str(entity.get("implementationStatus", "draft")) == "published"
            and "character" in (entity.get("usableBy", []) as Array)
        ):
            options.append({
                "id": int(skill_id),
                "label": _character_skill_label(int(skill_id), str(entity.get("name", ""))),
            })
    options.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
        return int(left["id"]) < int(right["id"])
    )
    return options

func _character_skill_options_for_value(skill_id: int) -> Array[Dictionary]:
    var options := _character_skill_options.duplicate(true) as Array[Dictionary]
    if _character_skill_option_index(options, skill_id) < 0:
        options.append({"id": skill_id, "label": "%d. [不可用]" % skill_id})
    return options

func _character_skill_labels(options: Array[Dictionary]) -> String:
    var labels := PackedStringArray()
    for option in options:
        labels.append(str(option["label"]))
    return ",".join(labels)

func _character_skill_option_index(options: Array[Dictionary], skill_id: int) -> int:
    for option_index in range(options.size()):
        if int(options[option_index]["id"]) == skill_id:
            return option_index
    return -1

func _character_skill_label(skill_id: int, skill_name: String) -> String:
    # Tree的范围下拉使用逗号分隔选项, 技能名中的逗号必须转换为全角字符.
    var cleaned_name := skill_name.replace(",", "，").replace("\n", " ").strip_edges()
    return "%d. %s" % [skill_id, cleaned_name]

func _enum_option_index(options: Array, value: int) -> int:
    for option_index in range(options.size()):
        if int((options[option_index] as Array)[0]) == value:
            return option_index
    return 0

func _format_range(value: Array) -> String:
    return "[%d, %d]" % [int(value[0]), int(value[1])]

func _refresh_tree_item_sprite(item: TreeItem, record: Dictionary) -> void:
    var name_column := _visible_column_index("name")
    if name_column < 0:
        return
    var frame_id = record.get("frameId")
    var texture: AtlasTexture
    if frame_id is int:
        texture = assets.get_texture(str(record["weaponType"]), int(frame_id))
    item.set_icon(name_column, texture)
    if texture != null:
        # 复用缓存图集帧, 不生成缩略图资源. Tree只有宽度限制, 按比例换算以同时限制高度.
        var sprite_scale := minf(
            1.0,
            float(LIST_SPRITE_MAX_SIZE) / maxf(texture.get_width(), texture.get_height())
        )
        item.set_icon_max_width(name_column, maxi(1, floori(texture.get_width() * sprite_scale)))
    item.set_tooltip_text(name_column, "ID: %s | 原版ID: %s | 帧ID: %s" % [
        str(record.get("id", "待分配")),
        str(record.get("originalId")),
        str(frame_id),
    ])

func _on_tree_selected() -> void:
    var item := weapon_tree.get_selected()
    if item == null:
        return
    var metadata = item.get_metadata(0)
    if metadata is String and not str(metadata).is_empty():
        _show_record(str(metadata))

func _show_record(identity: String) -> void:
    var record := catalog.get_record(identity)
    if record.is_empty():
        return
    current_identity = identity
    _refresh_summary()

func _request_published_id_change(identity: String, previous_id: int, value) -> void:
    _pending_id_change = {"identity": identity, "value": value}
    _set_status("正在扫描已发布武器ID %d的配置引用..." % previous_id, false)
    await get_tree().process_frame
    var references := reference_scanner.scan(previous_id)
    var client_references := references["client"] as Array
    var server_references := references["server"] as Array
    var lines := PackedStringArray([
        "当前处于测试阶段, 本操作不会迁移旧存档或自动修改引用.",
        "原ID: %d" % previous_id,
        "新ID: %s" % (str(value) if value is int else "留空"),
        "client/config命中: %d处%s" % [client_references.size(), "(最多显示100处)" if client_references.size() >= 100 else ""],
        "server/config命中: %d处%s" % [server_references.size(), "(最多显示100处)" if server_references.size() >= 100 else ""],
    ])
    for reference in (client_references + server_references).slice(0, 20):
        lines.append("%s:%d  %s" % [
            str((reference as Dictionary)["path"]),
            int((reference as Dictionary)["line"]),
            str((reference as Dictionary)["text"]),
        ])
    id_change_dialog.dialog_text = "\n".join(lines)
    id_change_dialog.popup_centered(Vector2i(900, 520))

func _confirm_published_id_change() -> void:
    var identity := str(_pending_id_change.get("identity", ""))
    var value = _pending_id_change.get("value")
    _pending_id_change.clear()
    if not identity.is_empty():
        _apply_value(identity, "id", value)

func _cancel_published_id_change() -> void:
    _pending_id_change.clear()
    _rebuild_tree()

func _apply_value(identity: String, field: String, value) -> void:
    var record := catalog.get_record(identity)
    var error := catalog.set_record_value(identity, field, value)
    if error != OK:
        _show_error("武器字段修改失败", catalog.last_error)
        _rebuild_tree()
        return
    current_identity = catalog.get_record_identity(record)
    _set_status("武器目录修改尚未保存: %s" % current_identity, false)
    _rebuild_tree()

func _on_tree_column_title_clicked(column: int, mouse_button_index: int) -> void:
    if mouse_button_index != MOUSE_BUTTON_LEFT:
        return
    var definition := _visible_column_definition(column)
    if definition.is_empty():
        return
    var field := str(definition["field"])
    if field == "status":
        status_menu.popup(Rect2i(DisplayServer.mouse_get_position(), Vector2i(120, 0)))
    elif MakeWeaponSchema.is_field_target_configurable(field):
        _pending_target_field = field
        field_target_menu.popup(Rect2i(DisplayServer.mouse_get_position(), Vector2i(120, 0)))

func _on_weapon_tree_gui_input(event: InputEvent) -> void:
    if event is not InputEventMouseMotion:
        return
    var mouse_event := event as InputEventMouseMotion
    if weapon_tree.get_item_at_position(mouse_event.position) != null:
        weapon_tree.tooltip_text = ""
        return
    var column := _column_at_tree_x(mouse_event.position.x)
    weapon_tree.tooltip_text = _column_export_tooltip(column)

func _column_at_tree_x(mouse_x: float) -> int:
    var content_x := mouse_x + _tree_horizontal_scroll_value()
    var column_right := 0.0
    for column in range(_visible_columns.size()):
        column_right += weapon_tree.get_column_width(column)
        if content_x < column_right:
            return column
    return -1

func _tree_horizontal_scroll_value() -> float:
    for child in weapon_tree.get_children(true):
        if child is HScrollBar:
            return float((child as HScrollBar).value)
    return 0.0

func _column_export_tooltip(column: int) -> String:
    var definition := _visible_column_definition(column)
    if definition.is_empty():
        return ""
    var field := str(definition["field"])
    if MakeWeaponSchema.is_field_target_configurable(field):
        var target := catalog.get_field_target(_current_weapon_type(), field) if loaded else MakeWeaponSchema.field_target(field)
        return "点击设置导出: %s" % _field_target_label(target)
    return MakeWeaponSchema.field_export_tooltip(field)

func _on_tree_item_edited() -> void:
    var item := weapon_tree.get_edited()
    var column := weapon_tree.get_edited_column()
    var definition := _visible_column_definition(column)
    if item == null or definition.is_empty():
        return
    if str(definition["field"]) == "status":
        _commit_tree_status(item, column)
    else:
        _commit_tree_value(item, column)

func _commit_tree_value(item: TreeItem, column: int) -> void:
    var definition := _visible_column_definition(column)
    if definition.is_empty():
        return
    var identity := str(item.get_metadata(column))
    var field := str(definition["field"])
    var kind := str(definition["kind"])
    var record := catalog.get_record(identity)
    if record.is_empty():
        _rebuild_tree()
        return
    var value = item.get_text(column)
    if kind == "enum":
        var options := ENUM_OPTIONS[field] as Array
        var option_index := int(item.get_range(column))
        if option_index < 0 or option_index >= options.size():
            _show_error("字段格式无效", "%s选项超出范围." % field)
            _rebuild_tree()
            return
        value = int((options[option_index] as Array)[0])
    elif kind == "set":
        var option_index := int(item.get_range(column))
        if option_index < 0 or option_index >= _set_options.size():
            _show_error("字段格式无效", "setId选项超出范围.")
            _rebuild_tree()
            return
        value = int(_set_options[option_index]["id"])
    elif kind == "element_value":
        var option_index := int(item.get_range(column))
        if option_index < 0 or option_index >= ELEMENT_VALUE_OPTIONS.size():
            _show_error("字段格式无效", "elementValue选项超出范围.")
            _rebuild_tree()
            return
        value = int(ELEMENT_VALUE_OPTIONS[option_index])
    elif kind == "character_skill":
        var options := _character_skill_options_for_value(int(record.get(field, 0)))
        var option_index := int(item.get_range(column))
        if option_index < 0 or option_index >= options.size():
            _show_error("字段格式无效", "magicId选项超出范围.")
            _rebuild_tree()
            return
        value = int(options[option_index]["id"])
    elif kind == "int":
        var integer_text := str(value).strip_edges()
        if not integer_text.is_valid_int():
            _show_error("字段格式无效", "%s必须是整数." % field)
            _rebuild_tree()
            return
        value = int(integer_text)
    elif kind == "optional_int":
        var optional_text := str(value).strip_edges()
        if optional_text.is_empty():
            value = null
        elif optional_text.is_valid_int():
            value = int(optional_text)
        else:
            _show_error("字段格式无效", "%s必须是整数或留空." % field)
            _rebuild_tree()
            return
    elif kind == "range":
        value = _parse_range(str(value))
        if value == null:
            _show_error("字段格式无效", "%s必须使用[min, max]格式填写两个整数." % field)
            _rebuild_tree()
            return
    if record.get(field) == value:
        _rebuild_tree()
        return
    if field == "id" and str(record["status"]) == "published" and record.get("id") is int:
        _request_published_id_change(identity, int(record["id"]), value)
        return
    if field == "elementType":
        _apply_element_type(identity, int(value))
        return
    _apply_value(identity, field, value)

func _apply_element_type(identity: String, element_type: int) -> void:
    var record := catalog.get_record(identity)
    var previous_type := int(record.get("elementType", 0))
    var error := catalog.set_record_value(identity, "elementType", element_type)
    if error == OK and element_type == Proto.AssetElemental.AssetElemental_Unspecified:
        error = catalog.set_record_value(identity, "elementValue", 0)
    elif error == OK and previous_type == Proto.AssetElemental.AssetElemental_Unspecified:
        error = catalog.set_record_value(identity, "elementValue", MakeWeaponSchema.ELEMENT_VALUE_MIN)
    if error != OK:
        _show_error("武器字段修改失败", catalog.last_error)
        _rebuild_tree()
        return
    current_identity = identity
    _set_status("武器目录修改尚未保存: %s" % identity, false)
    _rebuild_tree()

func _parse_range(text: String):
    var cleaned := text.strip_edges()
    if cleaned.begins_with("[") and cleaned.ends_with("]"):
        cleaned = cleaned.substr(1, cleaned.length() - 2)
    var parts := cleaned.split(",", false)
    if parts.size() != 2:
        return null
    var minimum := str(parts[0]).strip_edges()
    var maximum := str(parts[1]).strip_edges()
    if not minimum.is_valid_int() or not maximum.is_valid_int():
        return null
    return [int(minimum), int(maximum)]

func _commit_tree_status(item: TreeItem, column: int) -> void:
    var definition := _visible_column_definition(column)
    if item == null or str(definition.get("field", "")) != "status":
        return
    var identity := str(item.get_metadata(column))
    if identity.is_empty():
        identity = str(item.get_metadata(0))
    var status_index := int(item.get_range(column))
    if status_index < 0 or status_index >= STATUS_OPTIONS.size():
        _set_status("状态修改失败: 状态超出范围.", true)
        _rebuild_tree()
        return
    var next_status := str(STATUS_OPTIONS[status_index]["status"])
    item.set_custom_color(column, WEAPON_THEME.status_color(self, next_status))
    var record := catalog.get_record(identity)
    if record.is_empty():
        return
    if next_status == "deleted":
        var neighbor_identity := SHARED_THEME.tree_neighbor_metadata_for_removal(
            weapon_tree, item, 0
        )
        var remove_error := catalog.remove_weapon(identity)
        if remove_error != OK:
            _show_error("删除失败", catalog.last_error)
            _rebuild_tree.call_deferred()
            return
        current_identity = str(neighbor_identity) if neighbor_identity is String else ""
        _set_status("已删除%s, 保存RAW后永久生效." % identity, false)
        _rebuild_tree.call_deferred()
        return
    if str(record["status"]) == next_status:
        return
    if next_status == "published" and not validator.can_publish(record, assets):
        _show_error("发布失败", validator.last_error)
        _rebuild_tree.call_deferred()
        return
    var error := catalog.set_status(identity, next_status)
    if error != OK:
        _show_error("状态修改失败", catalog.last_error)
        _rebuild_tree.call_deferred()
        return
    var action := "发布" if next_status == "published" else "撤回为草稿"
    _set_status("已%s%s, 尚未保存RAW." % [action, identity], false)
    _rebuild_tree.call_deferred()

func _set_visible_status_by_option_index(option_index: int) -> void:
    if option_index < 0 or option_index >= BATCH_STATUS_OPTIONS.size():
        _set_status("状态修改失败: 状态超出范围.", true)
        return
    var identities: Array = _tree_item_by_identity.keys()
    if identities.is_empty():
        _set_status("当前列表没有可修改的武器.", true)
        return
    var next_status := str(BATCH_STATUS_OPTIONS[option_index]["status"])
    if next_status == "published":
        var publish_errors: Array[String] = []
        for raw_identity in identities:
            var identity := str(raw_identity)
            var record := catalog.get_record(identity)
            for blocker in validator.get_publish_blockers(record, assets):
                publish_errors.append("%s: %s" % [identity, blocker])
        if not publish_errors.is_empty():
            _show_error("批量发布失败", "当前列表存在不能发布的武器:\n%s" % "\n".join(publish_errors))
            _set_status("批量发布失败: 当前列表状态未修改.", true)
            return
    var previous_statuses: Dictionary = {}
    var changed_count := 0
    for raw_identity in identities:
        var identity := str(raw_identity)
        var record := catalog.get_record(identity)
        var previous_status := str(record.get("status", ""))
        previous_statuses[identity] = previous_status
        if previous_status == next_status:
            continue
        var error := catalog.set_status(identity, next_status)
        if error != OK:
            var error_message := catalog.last_error
            for changed_identity in previous_statuses:
                catalog.set_status(str(changed_identity), str(previous_statuses[changed_identity]))
            _show_error("批量状态修改失败", error_message)
            _set_status("批量状态修改失败: 当前列表状态未修改.", true)
            _rebuild_tree.call_deferred()
            return
        changed_count += 1
    _set_status("当前列表%d条武器已统一设为%s, 其中%d条发生修改, 尚未保存RAW." % [
        identities.size(),
        _status_label(next_status),
        changed_count,
    ], false)
    # PopupMenu 回调返回后再重建, 避免状态筛选导致菜单回调期间销毁列表项.
    _rebuild_tree.call_deferred()

func _status_label(status: String) -> String:
    for option in STATUS_OPTIONS:
        if str(option["status"]) == status:
            return str(option["label"])
    return "草稿"

func _open_add_dialog() -> void:
    if not loaded:
        return
    var preferred_type := ""
    var current := catalog.get_record(current_identity)
    if not current.is_empty():
        preferred_type = str(current["weaponType"])
    else:
        # 未选中记录时, 新武器默认落在当前武器类型标签对应的源文件.
        var type_index := clampi(weapon_type_tabs.current_tab, 0, MakeWeaponSchema.WEAPON_TYPE_ORDER.size() - 1)
        preferred_type = str(MakeWeaponSchema.WEAPON_TYPE_ORDER[type_index])
    _select_option_metadata(add_type_option, preferred_type)
    add_id_edit.text = ""
    add_dialog.popup_centered()

func _add_weapon() -> void:
    var weapon_type := str(add_type_option.get_item_metadata(add_type_option.selected))
    var id_text := add_id_edit.text.strip_edges()
    if not id_text.is_valid_int():
        _show_error("新增武器失败", "ID必须是整数.")
        return
    var record := catalog.add_weapon(weapon_type, int(id_text))
    if record.is_empty():
        _show_error("新增武器失败", catalog.last_error)
        return
    current_identity = catalog.get_record_identity(record)
    weapon_type_tabs.current_tab = MakeWeaponSchema.WEAPON_TYPE_ORDER.find(weapon_type)
    status_filter.select(0)
    search_edit.text = ""
    _set_status("已新增武器草稿%s, 尚未保存RAW." % current_identity, false)
    _rebuild_tree()

func _save_catalog() -> Error:
    if not loaded:
        return ERR_UNCONFIGURED
    _set_status("正在校验并保存武器目录...", false)
    var error := storage.save_catalog(catalog, validator, assets)
    if error != OK:
        _show_error("保存武器目录失败", storage.last_error)
        _set_status("保存失败: %s" % storage.last_error, true)
        return error
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    _set_status("config.raw中的8个武器源文件已安全保存. 运行配置尚未导出.", false)
    _rebuild_tree()
    return OK

func _export_runtime() -> Error:
    if not loaded:
        return ERR_UNCONFIGURED
    _set_status("正在校验目录并导出运行武器配置...", false)
    var error := storage.export_runtime(catalog, validator, assets, renderer)
    if error != OK:
        _show_error("导出C/S失败", storage.last_error)
        _set_status("导出失败: %s" % storage.last_error, true)
        _runtime_export_state_cache.clear()
        _refresh_action_buttons()
        return error
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    _set_status(
        "server/client各8个武器运行配置已安全导出. server SHA-256:%s, client SHA-256:%s."
        % [storage.last_output_sha256, storage.last_client_output_sha256],
        false
    )
    return OK

func _scan_current_id() -> void:
    var record := catalog.get_record(current_identity)
    if record.is_empty() or record.get("id") is not int:
        _show_error("无法扫描引用", "当前武器尚未设置ID.")
        return
    var id := int(record["id"])
    _set_status("正在扫描武器ID %d的配置引用..." % id, false)
    await get_tree().process_frame
    var references := reference_scanner.scan(id)
    client_reference_text.text = _format_reference_results(
        id,
        "client/config",
        references["client"] as Array
    )
    server_reference_text.text = _format_reference_results(
        id,
        "server/config",
        references["server"] as Array
    )
    reference_dialog.popup_centered(Vector2i(1400, 820))
    _set_status("武器ID %d引用扫描完成." % id, false)

func _format_reference_results(id: int, scope: String, references: Array) -> String:
    var lines := PackedStringArray(["武器ID %d在%s命中%d处:" % [id, scope, references.size()]])
    for reference in references:
        lines.append("%s:%d  %s" % [
            str((reference as Dictionary)["path"]),
            int((reference as Dictionary)["line"]),
            str((reference as Dictionary)["text"]),
        ])
    return "\n".join(lines)

func _request_reload() -> void:
    if has_unsaved_changes():
        reload_dialog.popup_centered()
    else:
        _reload_now()

func _matches_search(record: Dictionary, query: String) -> bool:
    if query.is_empty():
        return true
    var values := [
        record.get("id", ""),
        record.get("originalId", ""),
        record.get("frameId", ""),
        record.get("name", ""),
        record.get("effectString", ""),
    ]
    for value in values:
        if str(value).to_lower().contains(query):
            return true
    return false

func _refresh_summary() -> void:
    if not loaded:
        summary_label.text = "尚未加载"
        return
    summary_label.text = "%d条武器 · %d已发布 · %d草稿%s" % [
        catalog.get_records().size(),
        catalog.get_count_by_status("published"),
        catalog.get_count_by_status("draft"),
        " · 有未保存修改" if catalog.is_dirty() else "",
    ]

func _refresh_action_buttons() -> void:
    if save_button == null or export_button == null:
        return
    if not loaded:
        SHARED_THEME.apply_action_button(save_button, "RAW尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "武器目录尚未加载")
        SHARED_THEME.apply_action_button(export_button, "C/S尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "武器目录尚未加载")
        return
    if catalog.is_dirty():
        SHARED_THEME.apply_action_button(
            save_button,
            "保存RAW *",
            SHARED_THEME.ACTION_NEEDS,
            false,
            "武器目录存在未保存修改, 点击写入8个RAW文件"
        )
        SHARED_THEME.apply_action_button(
            export_button,
            "请先保存RAW",
            SHARED_THEME.ACTION_BLOCKED,
            true,
            "必须先保存RAW, 才能判断并导出C/S运行配置"
        )
        return

    SHARED_THEME.apply_action_button(save_button, "RAW已保存", SHARED_THEME.ACTION_COMPLETE, true, "当前没有需要保存的RAW修改")
    if _runtime_export_state_cache.is_empty():
        _runtime_export_state_cache = _inspect_runtime_export_state()
    var state := str(_runtime_export_state_cache.get("state", EXPORT_STATE_INVALID))
    match state:
        EXPORT_STATE_SYNCED:
            SHARED_THEME.apply_action_button(export_button, "C/S已同步", SHARED_THEME.ACTION_COMPLETE, true, "RAW生成的数据与server/client各8个运行配置一致")
        EXPORT_STATE_OUTDATED:
            var mismatch_count := int((_runtime_export_state_cache.get("paths", []) as Array).size())
            SHARED_THEME.apply_action_button(
                export_button,
                "导出C/S *",
                SHARED_THEME.ACTION_NEEDS,
                false,
                "发现%d个运行配置与RAW生成的数据不一致, 点击重新导出" % mismatch_count
            )
        _:
            SHARED_THEME.apply_action_button(
                export_button,
                "C/S校验失败",
                SHARED_THEME.ACTION_ERROR,
                false,
                str(_runtime_export_state_cache.get("message", "运行配置状态检查失败, 点击查看详细错误"))
            )

func _inspect_runtime_export_state(server_output_directory := "", client_output_directory := "") -> Dictionary:
    if not loaded or catalog.is_dirty():
        return {"state": EXPORT_STATE_BLOCKED, "paths": []}
    if catalog.has_external_change():
        return {"state": EXPORT_STATE_INVALID, "message": "武器RAW已被外部修改, 请重新加载后再操作.", "paths": []}
    var validation_errors := validator.validate_catalog_for_export(catalog, assets)
    if not validation_errors.is_empty():
        return {"state": EXPORT_STATE_INVALID, "message": "\n".join(validation_errors), "paths": []}

    var mismatched_paths: Array[String] = []
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        var document = catalog.get_document(weapon_type)
        for target in [MakeWeaponRuntimeRenderer.TARGET_SERVER, MakeWeaponRuntimeRenderer.TARGET_CLIENT]:
            var rendered := renderer.render(document, target)
            if rendered.has("error"):
                return {"state": EXPORT_STATE_INVALID, "message": str(rendered["error"]), "paths": []}
            var output_directory := server_output_directory if target == MakeWeaponRuntimeRenderer.TARGET_SERVER else client_output_directory
            var target_path := ProjectSettings.globalize_path(MakeWeaponSchema.runtime_path(weapon_type, target))
            if not output_directory.is_empty():
                target_path = ProjectSettings.globalize_path(output_directory).path_join(
                    MakeWeaponSchema.runtime_path(weapon_type, target).get_file()
                )
            if not FileAccess.file_exists(target_path):
                mismatched_paths.append(target_path)
                continue
            var comparison := renderer.semantic_equals(
                str(rendered["text"]),
                FileAccess.get_file_as_string(target_path),
                weapon_type
            )
            if comparison.has("error"):
                return {"state": EXPORT_STATE_INVALID, "message": str(comparison["error"]), "paths": []}
            if not bool(comparison["equal"]):
                mismatched_paths.append(target_path)
    return {
        "state": EXPORT_STATE_SYNCED if mismatched_paths.is_empty() else EXPORT_STATE_OUTDATED,
        "paths": mismatched_paths,
    }

func _select_tree_identity(identity: String) -> void:
    var item := _tree_item_by_identity.get(identity, null) as TreeItem
    if item == null:
        return
    SHARED_THEME.restore_tree_selection(weapon_tree, item)
    _show_record(identity)

func _select_option_metadata(option: OptionButton, value) -> void:
    for index in range(option.item_count):
        if option.get_item_metadata(index) == value:
            option.select(index)
            return

func _set_status(message: String, is_error: bool) -> void:
    status_label.text = message
    status_label.modulate = WEAPON_THEME.message_color(self, is_error)
    _refresh_summary()
    if loaded:
        _refresh_action_buttons()

func _show_error(title: String, message: String) -> void:
    error_dialog.title = title
    error_dialog.dialog_text = message
    error_dialog.popup_centered()

func _add_button(parent: Control, text: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _current_weapon_type() -> String:
    var index := clampi(weapon_type_tabs.current_tab, 0, MakeWeaponSchema.WEAPON_TYPE_ORDER.size() - 1)
    return str(MakeWeaponSchema.WEAPON_TYPE_ORDER[index])

func _new_label(text: String) -> Label:
    var label := Label.new()
    label.text = text
    return label
