@tool
class_name MakeArmorEditor
extends Control

const ReferenceScannerScript := preload("res://addons/make_weapon/model/weapon_reference_scanner.gd")
const SetCatalog := preload("res://addons/make_set/model/set_catalog.gd")
const SkillCatalog := preload("res://addons/make_skill/model/skill_catalog_document.gd")
const SET_THEME := preload("res://addons/make_set/make_set_theme.gd")
const SHARED_THEME := preload("res://addons/shared/stone_editor_theme.gd")
const EXPORT_STATE := preload("res://addons/shared/stone_editor_export_state.gd")
const LIST_SPRITE_MAX_SIZE := 32
const STATUS_COLUMN := 1
const TIER_COLUMN := 2
const NAME_COLUMN := 3
const PUBLISHED_COLOR := Color("#397847")
const UNPUBLISHED_COLOR := Color("#9B641D")
const DELETED_COLOR := Color("#B85F43")
const STATUS_OPTIONS := [
    {"status": "published", "label": "发布"},
    {"status": "draft", "label": "草稿"},
    {"status": "deleted", "label": "删除"},
]
const STATUS_LABELS := ["发布", "草稿", "删除"]
const BATCH_STATUS_OPTIONS := [
    {"status": "published", "label": "发布"},
    {"status": "draft", "label": "草稿"},
]
const ELEMENT_OPTIONS := [
    [MakeArmorRuntime.Proto.AssetElemental.AssetElemental_Unspecified, "无元素"],
    [MakeArmorRuntime.Proto.AssetElemental.AssetElemental_Earth, "地"],
    [MakeArmorRuntime.Proto.AssetElemental.AssetElemental_Water, "水"],
    [MakeArmorRuntime.Proto.AssetElemental.AssetElemental_Fire, "火"],
    [MakeArmorRuntime.Proto.AssetElemental.AssetElemental_Wind, "风"],
]
const PROFESSION_OPTIONS := [
    [MakeArmorRuntime.Proto.CharacterProfession.CharacterProfession_None, "无职业"],
    [MakeArmorRuntime.Proto.CharacterProfession.CharacterProfession_Fighter, "战士"],
    [MakeArmorRuntime.Proto.CharacterProfession.CharacterProfession_Wizard, "巫师"],
    [MakeArmorRuntime.Proto.CharacterProfession.CharacterProfession_Hunter, "猎人"],
]
const FIELD_LABELS := {
    "帧ID": "帧 ID", "分类": "原表分类", "匹配状态": "原表匹配状态", "id": "原版 ID",
    "name": "名称", "secretname": "内部名称", "effectstring": "说明", "argument": "效果参数",
    "cost": "价格", "level": "角色等级", "attrib": "元素类型", "attribvalue": "元素值",
    "magicid": "魔法", "magicprob": "魔法概率", "magicusemp": "魔法耗蓝",
    "neprof": "职业", "setId": "套装", "otdmags": "其他伤害", "otdefcs": "其他防御",
    "initfunc": "初始化函数", "usefunc": "使用函数", "attachfunc": "装备函数",
    "detachfunc": "卸下函数", "dropfunc": "丢弃函数", "pickupfunc": "拾取函数",
    "relifefunc": "复活函数", "fieldtype": "场景类型", "target": "使用目标",
    "useaction": "使用动作", "dropatlogout": "退出时丢弃", "vanishatdrop": "丢弃时消失",
    "isovered": "结束标志", "canpetmail": "宠物邮寄", "canmergefrom": "合并来源", "canmergeto": "合并目标",
}
const RANGE_LABELS := {
    "attacknum": "攻击次数", "attack": "攻击", "defence": "防御", "quick": "敏捷",
    "hp": "HP", "mp": "MP", "luck": "运气", "charm": "魅力", "avoid": "回避",
    "poison": "中毒抗性", "paralysis": "麻痹抗性", "sleep": "睡眠抗性",
    "stone": "石化抗性", "drunk": "酒醉抗性", "confusion": "混乱抗性", "critical": "暴击",
    "counter_modifier": "反击(万分比)", "damage_bonus_percent": "伤害加成(万分比)",
    "crit_damage_bonus_percent": "暴击伤害加成(万分比)",
}
# 与武器编辑器保持相同的常用、基础、数值、抗性顺序. 装备独有和原版参考字段随后保留原目录顺序.
const COLUMN_FIELD_ORDER := [
    "effectstring", "level", "neprof", "setId", "attrib", "attribvalue", "magicid",
    "attacknum_min", "attack_min", "defence_min", "quick_min", "hp_min", "mp_min",
    "luck_min", "charm_min", "avoid_min", "critical_min", "counter_modifier_min",
    "damage_bonus_percent_min", "crit_damage_bonus_percent_min", "poison_min", "paralysis_min",
    "sleep_min", "stone_min", "drunk_min", "confusion_min",
]
const TRAILING_FIELD_ORDER := ["id", "帧ID"]
const HIDDEN_FIELDS := ["分类", "匹配状态", "secretname"]
# 铠甲编辑只展示当前维护所需字段. 隐藏列仍保留在 RAW 和运行导出链路中,
# 避免界面精简改变原版资料或既有配置语义.
const HIDDEN_FIELDS_BY_ARMOR_TYPE := {
    "chest": [
        "useaction", "dropatlogout", "vanishatdrop", "isovered", "canpetmail",
        "canmergefrom", "canmergeto", "arr", "seqce", "iapi", "hirt", "neguard",
        "magicusemp", "magicprob", "attacknum_min", "attacknum_max", "otdmags",
        "damcrushe", "maxdmce", "dambreak", "upinums", "campile",
    ],
}

var catalog_dir := MakeArmorSchema.CATALOG_DIR
var server_runtime_output_directory := MakeArmorSchema.SERVER_RUNTIME_DIRECTORY
var client_runtime_output_directory := MakeArmorSchema.CLIENT_RUNTIME_DIRECTORY
var catalog := MakeArmorCatalog.new()
var set_catalog := SetCatalog.new()
var skill_catalog := SkillCatalog.new()
var previews := MakeArmorPreviews.new()
var storage := MakeArmorStorage.new()
var reference_scanner := ReferenceScannerScript.new()
var loaded := false
var current_key := ""

var equipment_tree: Tree
var search_edit: LineEdit
var group_tabs: TabBar
var publication_filter: OptionButton
var summary_label: Label
var status_label: Label
var save_button: Button
var export_button: Button
var reload_button: Button

var _error_dialog: AcceptDialog
var _reload_dialog: ConfirmationDialog
var reference_dialog: AcceptDialog
var client_reference_text: TextEdit
var server_reference_text: TextEdit
var status_menu: PopupMenu
var field_target_menu: PopupMenu
var _filter_timer: Timer
var _filtered_records: Array = []
var _tree_item_by_key: Dictionary = {}
var _building_tree := false
var _pending_target_field := ""
var _list_columns: Array[Dictionary] = []
var _ui_scale := 1.0
var _runtime_export_state_cache: Dictionary = {}
var _set_options: Array[Dictionary] = []
var _character_skill_options: Array[Dictionary] = []

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _ui_scale = SET_THEME.apply(self)
    _build_interface()

func activate_editor() -> void:
    if not loaded:
        call_deferred("reload_catalog")
    else:
        _runtime_export_state_cache.clear()
        _refresh_action_buttons()

func has_unsaved_changes() -> bool:
    return loaded and catalog.is_dirty()

# 装备主屏自行加载轻量资料, 不调用运行时配置管理器或扫描角色、宠物、地图资源.
func reload_catalog() -> void:
    var candidate := MakeArmorCatalog.new()
    var error := candidate.load_files(MakeArmorSchema.catalog_paths(catalog_dir))
    if error != OK:
        _show_error(candidate.last_error)
        return
    var next_set_catalog := SetCatalog.new()
    if next_set_catalog.load_default_file() != OK:
        _show_error("套装目录加载失败: %s" % next_set_catalog.last_error)
        return
    var next_skill_catalog := SkillCatalog.new()
    if next_skill_catalog.load_default_file() != OK:
        _show_error("技能目录加载失败: %s" % next_skill_catalog.last_error)
        return
    catalog = candidate
    set_catalog = next_set_catalog
    _set_options = _build_set_options(set_catalog)
    skill_catalog = next_skill_catalog
    _character_skill_options = _build_character_skill_options(skill_catalog)
    previews.clear()
    loaded = true
    _runtime_export_state_cache.clear()
    _populate_filters()
    _configure_tree_columns()
    _refresh_list(current_key)
    _set_status("装备目录已加载.")

func _build_interface() -> void:
    var background := PanelContainer.new()
    background.name = "ArmorBackground"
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
    toolbar_panel.name = "ArmorToolbarPanel"
    toolbar_panel.theme_type_variation = &"SetToolbarPanel"
    page.add_child(toolbar_panel)
    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", roundi(10 * _ui_scale))
    toolbar_panel.add_child(header)
    var title := Label.new()
    title.text = "✦ 装备工坊"
    title.theme_type_variation = &"SetTitleLabel"
    header.add_child(title)
    summary_label = Label.new()
    summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    summary_label.theme_type_variation = &"SetMutedLabel"
    header.add_child(summary_label)
    save_button = _add_button(header, "保存RAW", save_catalog)
    export_button = _add_button(header, "导出C/S", export_runtime)
    _add_button(header, "新增装备", _request_add)
    _add_button(header, "扫描ID引用", _scan_current_id)
    reload_button = _add_button(header, "重新加载", _request_reload)
    reload_button.tooltip_text = _raw_file_details("重新加载RAW文件:")

    var filter_panel := PanelContainer.new()
    filter_panel.name = "ArmorFilterPanel"
    filter_panel.theme_type_variation = &"SetFilterPanel"
    page.add_child(filter_panel)
    var filters := HBoxContainer.new()
    filters.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    filter_panel.add_child(filters)
    search_edit = LineEdit.new()
    search_edit.placeholder_text = "搜索名称、ID、原版 ID、帧 ID 或说明"
    search_edit.clear_button_enabled = true
    search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    search_edit.text_changed.connect(func(_text: String): _filter_timer.start())
    filters.add_child(search_edit)
    filters.add_child(_new_label("状态"))
    publication_filter = OptionButton.new()
    for option in [["全部", ""], ["发布", "published"], ["草稿", "draft"]]:
        var index := publication_filter.item_count
        publication_filter.add_item(str(option[0]))
        publication_filter.set_item_metadata(index, str(option[1]))
    publication_filter.item_selected.connect(func(_index: int): _apply_filters())
    filters.add_child(publication_filter)

    group_tabs = TabBar.new()
    group_tabs.name = "EquipmentGroupTabs"
    group_tabs.custom_minimum_size = Vector2(0, 30)
    group_tabs.tab_changed.connect(_on_group_tab_changed)
    page.add_child(group_tabs)

    equipment_tree = Tree.new()
    equipment_tree.hide_root = true
    equipment_tree.column_titles_visible = true
    equipment_tree.select_mode = Tree.SELECT_ROW
    equipment_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    equipment_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    equipment_tree.item_selected.connect(_on_tree_selected)
    equipment_tree.item_edited.connect(_on_tree_item_edited)
    equipment_tree.column_title_clicked.connect(_on_tree_column_title_clicked)
    equipment_tree.gui_input.connect(_on_equipment_tree_gui_input)
    equipment_tree.theme_type_variation = &"SetListTree"
    page.add_child(equipment_tree)
    var status_panel := PanelContainer.new()
    status_panel.name = "ArmorStatusPanel"
    status_panel.theme_type_variation = &"SetStatusPanel"
    page.add_child(status_panel)
    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.theme_type_variation = &"SetMutedLabel"
    status_panel.add_child(status_label)

    _filter_timer = Timer.new()
    _filter_timer.one_shot = true
    _filter_timer.wait_time = 0.2
    _filter_timer.timeout.connect(_apply_filters)
    add_child(_filter_timer)
    _error_dialog = AcceptDialog.new()
    _error_dialog.title = "装备编辑器"
    add_child(_error_dialog)
    status_menu = PopupMenu.new()
    status_menu.name = "ArmorListStatusMenu"
    for option_index in range(BATCH_STATUS_OPTIONS.size()):
        status_menu.add_item(str(BATCH_STATUS_OPTIONS[option_index]["label"]), option_index)
    status_menu.id_pressed.connect(_set_visible_status_by_option_index)
    add_child(status_menu)
    field_target_menu = PopupMenu.new()
    field_target_menu.name = "ArmorFieldTargetMenu"
    for label in ["[C]", "[S]", "[C/S]"]:
        field_target_menu.add_item(label)
    field_target_menu.id_pressed.connect(_set_pending_field_target)
    add_child(field_target_menu)
    _reload_dialog = ConfirmationDialog.new()
    _reload_dialog.title = "重新加载装备目录"
    _reload_dialog.dialog_text = "放弃当前未保存修改, 重新读取磁盘上的装备目录?"
    _reload_dialog.confirmed.connect(reload_catalog)
    add_child(_reload_dialog)
    reference_dialog = AcceptDialog.new()
    reference_dialog.title = "装备ID引用扫描"
    reference_dialog.min_size = Vector2i(1400, 820)
    var reference_sections := VBoxContainer.new()
    reference_sections.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
    reference_sections.offset_bottom = -56
    reference_sections.add_theme_constant_override("separation", 12)
    for definition in [["client/config", "client"], ["server/config", "server"]]:
        var section := VBoxContainer.new()
        section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        section.size_flags_vertical = Control.SIZE_EXPAND_FILL
        section.add_child(_new_label(str(definition[0])))
        var output := TextEdit.new()
        output.editable = false
        output.wrap_mode = TextEdit.LINE_WRAPPING_NONE
        output.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        output.size_flags_vertical = Control.SIZE_EXPAND_FILL
        section.add_child(output)
        reference_sections.add_child(section)
        if str(definition[1]) == "client":
            client_reference_text = output
        else:
            server_reference_text = output
    reference_dialog.add_child(reference_sections)
    add_child(reference_dialog)
    for dialog in [_error_dialog, _reload_dialog, reference_dialog]:
        dialog.theme = theme
    _refresh_summary()

func _populate_filters() -> void:
    var previous_type := _selected_armor_type()
    group_tabs.set_block_signals(true)
    group_tabs.clear_tabs()
    for armor_type in catalog.get_armor_types():
        var index := group_tabs.tab_count
        group_tabs.add_tab(MakeArmorSchema.type_label(str(armor_type)))
        group_tabs.set_tab_metadata(index, str(armor_type))
        if str(armor_type) == previous_type:
            group_tabs.current_tab = index
    group_tabs.set_block_signals(false)

func _configure_tree_columns() -> void:
    _list_columns = [
        {"field": "modernId", "label": "ID", "kind": "optional_int", "width": 130},
        {"field": "status", "label": "状态", "kind": "status", "width": 100},
        {"field": "idTier", "label": "等级", "kind": "record_int", "width": 90},
        {"field": "name", "label": "名称", "kind": "value", "width": 180, "runtime_fields": ["name"]},
    ]
    var columns_by_name: Dictionary = {}
    for column in catalog.get_columns():
        columns_by_name[str(column["name"])] = column
    var ordered_columns: Array = []
    for field in COLUMN_FIELD_ORDER:
        if columns_by_name.has(field):
            ordered_columns.append(columns_by_name[field])
    for column in catalog.get_columns():
        if str(column["name"]) not in COLUMN_FIELD_ORDER and str(column["name"]) not in TRAILING_FIELD_ORDER:
            ordered_columns.append(column)
    for field in TRAILING_FIELD_ORDER:
        if columns_by_name.has(field):
            ordered_columns.append(columns_by_name[field])
    var hidden_fields: Array = HIDDEN_FIELDS_BY_ARMOR_TYPE.get(_selected_armor_type(), [])
    for column in ordered_columns:
        var field := str(column["name"])
        if field in ["帧图片", "name"] or field in HIDDEN_FIELDS or field in MakeArmorCatalog.MATERIAL_FIELDS or field in hidden_fields:
            continue
        if field.ends_with("_max") and columns_by_name.has(field.trim_suffix("_max") + "_min"):
            continue
        var definition := {
            "field": field,
            "label": _field_label(field),
            "kind": (
                "enum" if field in ["attrib", "neprof"]
                else "set" if field == "setId"
                else "character_skill" if field == "magicid"
                else "value"
            ),
            "width": 260 if field in ["effectstring", "argument"] else 120,
        }
        if field == "帧ID":
            definition["runtime_fields"] = ["sprite"]
        elif field in MakeArmorSchema.RUNTIME_FIELDS:
            definition["runtime_fields"] = [field]
        if field.ends_with("_min"):
            var maximum_field := field.trim_suffix("_min") + "_max"
            if columns_by_name.has(maximum_field):
                definition["kind"] = "range"
                definition["fields"] = [field, maximum_field]
                definition["runtime_fields"] = [field, maximum_field]
                definition["label"] = str(RANGE_LABELS.get(field.trim_suffix("_min"), field))
        _list_columns.append(definition)
        if field == "setId":
            _list_columns.append({
                "field": "accessoryType", "label": "首饰类型", "kind": "accessory", "width": 110,
                "runtime_fields": ["accessory_type"],
            })
        if field == "帧ID":
            _list_columns.append({
                "field": "atlas", "label": "图集", "kind": "atlas", "width": 160,
                "runtime_fields": ["atlas"],
            })
    equipment_tree.columns = _list_columns.size()
    for column_index in range(_list_columns.size()):
        var definition := _list_columns[column_index]
        equipment_tree.set_column_title(column_index, _column_title(definition))
        equipment_tree.set_column_expand(column_index, false)
        equipment_tree.set_column_custom_minimum_width(column_index, int(definition["width"]))
        equipment_tree.set_column_clip_content(column_index, false)

func _column_title(definition: Dictionary) -> String:
    var runtime_fields := definition.get("runtime_fields", []) as Array
    if runtime_fields.is_empty():
        return str(definition["label"])
    for field in runtime_fields:
        if not MakeArmorSchema.is_field_target_configurable(str(field)):
            return str(definition["label"])
    var armor_type := _selected_armor_type()
    var target := catalog.get_field_target(armor_type, str(runtime_fields[0]))
    for field in runtime_fields:
        if catalog.get_field_target(armor_type, str(field)) != target:
            return "[?] %s" % definition["label"]
    var marker := {"client": "[C]", "server": "[S]", "both": "[C/S]"}.get(target, "[C/S]")
    return "%s %s" % [definition["label"], marker]

func _accessory_labels() -> String:
    var labels := PackedStringArray(["未确认"])
    for accessory_type in AccessoryRules.DEFINITIONS:
        labels.append(AccessoryRules.type_name(int(accessory_type)))
    return ",".join(labels)

func _accessory_option_index(value: int) -> int:
    if value == 0:
        return 0
    return AccessoryRules.DEFINITIONS.keys().find(value) + 1

func _enum_options(field: String) -> Array:
    return PROFESSION_OPTIONS if field == "neprof" else ELEMENT_OPTIONS

func _enum_labels(options: Array) -> String:
    var labels := PackedStringArray()
    for option in options:
        labels.append(str((option as Array)[1]))
    return ",".join(labels)

func _enum_option_index(options: Array, value: int) -> int:
    for option_index in range(options.size()):
        if int((options[option_index] as Array)[0]) == value:
            return option_index
    return 0

func _build_set_options(source_catalog: MakeSetCatalog) -> Array[Dictionary]:
    var options: Array[Dictionary] = [{"id": 0, "label": "0 - 无套装"}]
    for raw_record in source_catalog.find_sets("", "published"):
        var record := raw_record as Dictionary
        options.append({
            "id": int(record["setId"]),
            "label": "%d - %s" % [int(record["setId"]), str(record["name"]).replace(",", " ")],
        })
    return options

func _set_option_labels() -> String:
    var labels := PackedStringArray()
    for option in _set_options:
        labels.append(str(option["label"]))
    return ",".join(labels)

func _set_option_index(set_id: int) -> int:
    for option_index in range(_set_options.size()):
        if int(_set_options[option_index]["id"]) == set_id:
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
            var name := str(entity.get("name", "")).replace(",", "，").replace("\n", " ").strip_edges()
            options.append({"id": int(skill_id), "label": "%d. %s" % [int(skill_id), name]})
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

func _apply_filters() -> void:
    if not loaded:
        return
    _refresh_list(current_key)

func _on_group_tab_changed(_index: int) -> void:
    _configure_tree_columns()
    _apply_filters()

func _refresh_list(preferred_key := "") -> void:
    var selected_type := _selected_armor_type()
    _filtered_records = catalog.find_records(
        search_edit.text, selected_type, "", 0, _selected_value(publication_filter)
    )
    _filtered_records.sort_custom(_record_sort_less)
    _building_tree = true
    equipment_tree.clear()
    _tree_item_by_key.clear()
    var root := equipment_tree.create_item()
    var first_key := ""
    for record in _filtered_records:
        var item := equipment_tree.create_item(root)
        var key := str(record["key"])
        _update_tree_item(item, record)
        _tree_item_by_key[key] = item
        if first_key.is_empty():
            first_key = key
    _fit_id_columns()
    var selected_key := preferred_key if _tree_item_by_key.has(preferred_key) else first_key
    if not selected_key.is_empty():
        SHARED_THEME.restore_tree_selection(
            equipment_tree, _tree_item_by_key[selected_key] as TreeItem
        )
    _building_tree = false
    _show_record(selected_key)
    if group_tabs.current_tab >= 0:
        group_tabs.set_tab_title(group_tabs.current_tab, "%s(%d)" % [
            MakeArmorSchema.type_label(selected_type), _filtered_records.size(),
        ])
    _refresh_summary()

func _update_tree_item(item: TreeItem, record: Dictionary) -> void:
    var values: Dictionary = record["values"]
    var status := str(record.get("status", "draft"))
    var status_index := 0 if status == "published" else 1
    var key := str(record["key"])
    for column in range(_list_columns.size()):
        var definition := _list_columns[column]
        var field := str(definition["field"])
        var kind := str(definition["kind"])
        if kind == "status":
            item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
            item.set_text(column, ",".join(STATUS_LABELS))
            item.set_range_config(column, 0, STATUS_OPTIONS.size() - 1, 1.0)
            item.set_range(column, status_index)
            item.set_tooltip_text(column, "点击更改状态; 删除立即从内存移除, 修改需保存RAW.")
        elif kind == "optional_int":
            item.set_text(column, MakeArmorCatalog.value_text(record.get(field)))
        elif kind == "record_int":
            item.set_text(column, str(int(record.get(field, 0))))
        elif kind == "accessory":
            item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
            item.set_text(column, _accessory_labels())
            item.set_range_config(column, 0, AccessoryRules.DEFINITIONS.size(), 1.0)
            item.set_range(column, _accessory_option_index(int(record.get("accessoryType", 0))))
        elif kind == "enum":
            var options := _enum_options(field)
            item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
            item.set_text(column, _enum_labels(options))
            item.set_range_config(column, 0, options.size() - 1, 1.0)
            item.set_range(column, _enum_option_index(options, int(values.get(field, 0))))
        elif kind == "set":
            var set_id := int(values.get(field, 0))
            var option_index := _set_option_index(set_id)
            if option_index < 0:
                item.set_text(column, _invalid_set_label(set_id))
                item.set_tooltip_text(column, "当前套装未发布或不存在, 不能作为新选择.")
            else:
                item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
                item.set_text(column, _set_option_labels())
                item.set_range_config(column, 0, _set_options.size() - 1, 1.0)
                item.set_range(column, option_index)
        elif kind == "character_skill":
            var skill_id := int(values.get(field, 0))
            var options := _character_skill_options_for_value(skill_id)
            item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
            item.set_text(column, _character_skill_labels(options))
            item.set_range_config(column, 0, options.size() - 1, 1.0)
            item.set_range(column, _character_skill_option_index(options, skill_id))
            item.set_tooltip_text(column, "仅可选择技能目录中已发布且角色可用的技能.")
        elif kind == "range":
            var fields := definition["fields"] as Array
            item.set_text(column, "[%s, %s]" % [
                MakeArmorCatalog.value_text(values.get(fields[0], 0)),
                MakeArmorCatalog.value_text(values.get(fields[1], 0)),
            ])
        elif kind == "atlas":
            var frame_id := MakeArmorCatalog.value_text(values.get("帧ID"))
            item.set_text(column, str(catalog.data.get("frames", {}).get(frame_id, {}).get("atlas", "")))
        else:
            item.set_text(column, MakeArmorCatalog.value_text(values.get(field)))
        item.set_editable(
            column,
            kind not in ["readonly", "atlas"]
            and (kind != "accessory" or MakeArmorCatalog.is_accessory_record(record))
            and (kind != "set" or _set_option_index(int(values.get(field, 0))) >= 0)
        )
        item.set_metadata(column, key)
        item.set_custom_color(column, PUBLISHED_COLOR if status == "published" else UNPUBLISHED_COLOR)
        item.set_text_overrun_behavior(column, TextServer.OVERRUN_NO_TRIMMING)
    var frame_id := MakeArmorCatalog.value_text(values.get("帧ID"))
    var texture := previews.get_texture(catalog, frame_id)
    item.set_icon(NAME_COLUMN, texture)
    if texture != null:
        var scale_factor := minf(1.0, float(LIST_SPRITE_MAX_SIZE) / maxf(texture.get_width(), texture.get_height()))
        item.set_icon_max_width(NAME_COLUMN, maxi(1, floori(texture.get_width() * scale_factor)))
    item.set_tooltip_text(NAME_COLUMN, "%s\n来源: %s, 第 %d 行\n%s" % [
        MakeArmorCatalog.record_title(record), str(record["sheet"]), int(record["sourceRow"]),
        MakeArmorCatalog.value_text(values.get("分类")),
    ])

func _on_tree_item_edited() -> void:
    var item := equipment_tree.get_edited()
    var column := equipment_tree.get_edited_column()
    if column == STATUS_COLUMN:
        _commit_tree_status(item, column)
    else:
        _commit_tree_value(item, column)

func _on_tree_column_title_clicked(column: int, mouse_button_index: int) -> void:
    if mouse_button_index != MOUSE_BUTTON_LEFT or column < 0 or column >= _list_columns.size():
        return
    if column == STATUS_COLUMN:
        status_menu.popup(Rect2i(DisplayServer.mouse_get_position(), Vector2i(120, 0)))
        return
    var runtime_fields := (_list_columns[column] as Dictionary).get("runtime_fields", []) as Array
    if runtime_fields.is_empty() or not MakeArmorSchema.is_field_target_configurable(str(runtime_fields[0])):
        return
    _pending_target_field = str(runtime_fields[0])
    field_target_menu.popup(Rect2i(DisplayServer.mouse_get_position(), Vector2i(120, 0)))

func _on_equipment_tree_gui_input(event: InputEvent) -> void:
    if event is not InputEventMouseMotion:
        return
    var mouse_event := event as InputEventMouseMotion
    if equipment_tree.get_item_at_position(mouse_event.position) != null:
        equipment_tree.tooltip_text = ""
        return
    equipment_tree.tooltip_text = _column_export_tooltip(_column_at_tree_x(mouse_event.position.x))

func _column_at_tree_x(mouse_x: float) -> int:
    var content_x := mouse_x + _tree_horizontal_scroll_value()
    var column_right := 0.0
    for column in range(_list_columns.size()):
        column_right += equipment_tree.get_column_width(column)
        if content_x < column_right:
            return column
    return -1

func _tree_horizontal_scroll_value() -> float:
    for child in equipment_tree.get_children(true):
        if child is HScrollBar:
            return float((child as HScrollBar).value)
    return 0.0

func _column_export_tooltip(column: int) -> String:
    if column < 0 or column >= _list_columns.size():
        return ""
    var definition := _list_columns[column] as Dictionary
    var field := str(definition["field"])
    if field == "modernId" or field == "idTier":
        return "导出: C/S"
    if field == "status":
        return "导出: 仅已发布状态"
    var runtime_fields := definition.get("runtime_fields", []) as Array
    if runtime_fields.is_empty():
        return "导出: 不导出"
    if not MakeArmorSchema.is_field_target_configurable(str(runtime_fields[0])):
        var fixed_target := MakeArmorSchema.field_target(str(runtime_fields[0]))
        return "导出: %s" % {"client": "C", "server": "S", "both": "C/S"}.get(fixed_target, "C/S")
    var target := catalog.get_field_target(_selected_armor_type(), str(runtime_fields[0])) if loaded else MakeArmorSchema.TARGET_BOTH
    for runtime_field in runtime_fields:
        if catalog.get_field_target(_selected_armor_type(), str(runtime_field)) != target:
            return "点击设置导出: 多个字段归属不一致"
    return "点击设置导出: %s" % {"client": "C", "server": "S", "both": "C/S"}.get(target, "C/S")

func _set_pending_field_target(option_index: int) -> void:
    if _pending_target_field.is_empty() or option_index < 0 or option_index > 2:
        return
    var target: String = [MakeArmorSchema.TARGET_CLIENT, MakeArmorSchema.TARGET_SERVER, MakeArmorSchema.TARGET_BOTH][option_index]
    var armor_type := _selected_armor_type()
    for definition in _list_columns:
        var runtime_fields := (definition as Dictionary).get("runtime_fields", []) as Array
        if _pending_target_field not in runtime_fields:
            continue
        for field in runtime_fields:
            if catalog.set_field_target(armor_type, str(field), target) != OK:
                _show_error(catalog.last_error)
                return
        break
    _pending_target_field = ""
    _configure_tree_columns()
    _refresh_list(current_key)
    _set_status("字段导出归属已修改为%s, 尚未保存RAW." % target)

func _set_visible_status_by_option_index(option_index: int) -> void:
    if option_index < 0 or option_index >= BATCH_STATUS_OPTIONS.size():
        _set_status("批量状态修改失败: 状态超出范围.")
        return
    var keys: Array = _tree_item_by_key.keys()
    if keys.is_empty():
        _set_status("当前列表没有可修改的装备.")
        return
    var next_status := str(BATCH_STATUS_OPTIONS[option_index]["status"])
    if next_status == "published":
        var publish_errors := PackedStringArray()
        var runtime := MakeArmorRuntime.new()
        for raw_key in keys:
            var key := str(raw_key)
            for blocker in runtime.get_publish_blockers(catalog, catalog.get_record(key)):
                publish_errors.append("%s: %s" % [key, blocker])
        if not publish_errors.is_empty():
            _show_error("当前列表存在不能发布的装备:\n%s" % "\n".join(publish_errors))
            _set_status("批量发布失败: 当前列表状态未修改.")
            return
    var previous_statuses: Dictionary = {}
    for index in range(keys.size()):
        var key := str(keys[index])
        previous_statuses[key] = str(catalog.get_record(key).get("status", "draft"))
        var error := catalog.set_status(key, next_status)
        if error != OK:
            var error_message := catalog.last_error
            for rollback_index in range(index):
                var rollback_key := str(keys[rollback_index])
                catalog.set_status(rollback_key, str(previous_statuses[rollback_key]))
            _show_error(error_message)
            _set_status("批量状态修改失败: 当前列表状态未修改.")
            _refresh_list.call_deferred(current_key)
            return
    _set_status("当前列表%d件装备已统一设为%s, 尚未保存RAW." % [
        keys.size(), BATCH_STATUS_OPTIONS[option_index]["label"],
    ])
    _refresh_list.call_deferred(current_key)

func _commit_tree_status(item: TreeItem, column: int) -> void:
    if column != STATUS_COLUMN or item == null:
        return
    var key := str(item.get_metadata(STATUS_COLUMN))
    var status_index := int(item.get_range(STATUS_COLUMN))
    if key.is_empty() or status_index < 0 or status_index >= STATUS_OPTIONS.size():
        _refresh_list(current_key)
        return
    var next_status := str(STATUS_OPTIONS[status_index]["status"])
    if next_status == "deleted":
        var neighbor_key := SHARED_THEME.tree_neighbor_metadata_for_removal(
            equipment_tree, item, 0
        )
        if catalog.remove_record(key) != OK:
            _show_error(catalog.last_error)
            _refresh_list.call_deferred(current_key)
            return
        _refresh_list.call_deferred(str(neighbor_key) if neighbor_key is String else "")
        _set_status("已删除装备资料, 保存RAW后写入文件.")
        return
    if catalog.set_status(key, next_status) != OK:
        _show_error(catalog.last_error)
        _refresh_list.call_deferred(current_key)
        return
    _refresh_list.call_deferred(key)
    _set_status("状态已改为%s, 尚未保存RAW." % STATUS_OPTIONS[status_index]["label"])

func _commit_tree_value(item: TreeItem, column: int) -> void:
    if item == null or column < 0 or column >= _list_columns.size():
        return
    var definition := _list_columns[column]
    var kind := str(definition["kind"])
    if kind in ["readonly", "atlas", "status"]:
        return
    var key := str(item.get_metadata(column))
    var record := catalog.get_record(key)
    if record.is_empty():
        return
    var values: Dictionary = record["values"].duplicate(true)
    var modern_id = record.get("modernId")
    var accessory_type = record.get("accessoryType")
    var id_tier := int(record.get("idTier", 0))
    if kind == "optional_int":
        var id_text := item.get_text(column).strip_edges()
        if not id_text.is_empty() and not id_text.is_valid_int():
            _show_error("ID必须填写整数或留空.")
            _refresh_list.call_deferred(key)
            return
        modern_id = null if id_text.is_empty() else int(id_text)
    elif kind == "record_int":
        var tier_text := item.get_text(column).strip_edges()
        if not tier_text.is_valid_int():
            _show_error("等级必须填写0-99的整数.")
            _refresh_list.call_deferred(key)
            return
        id_tier = int(tier_text)
    elif kind == "accessory":
        var option_index := int(item.get_range(column))
        accessory_type = 0 if option_index == 0 else int(AccessoryRules.DEFINITIONS.keys()[option_index - 1])
    elif kind == "enum":
        var field := str(definition["field"])
        var options := _enum_options(field)
        values[field] = _typed_cell_value(values.get(field), int(options[int(item.get_range(column))][0]))
    elif kind == "set":
        var option_index := int(item.get_range(column))
        if option_index < 0 or option_index >= _set_options.size():
            _refresh_list.call_deferred(key)
            return
        var field := str(definition["field"])
        values[field] = _typed_cell_value(values.get(field), int(_set_options[option_index]["id"]))
    elif kind == "character_skill":
        var field := str(definition["field"])
        var options := _character_skill_options_for_value(int(values.get(field, 0)))
        var option_index := int(item.get_range(column))
        if option_index < 0 or option_index >= options.size():
            _refresh_list.call_deferred(key)
            return
        values[field] = _typed_cell_value(values.get(field), int(options[option_index]["id"]))
    elif kind == "range":
        var parsed_range = _parse_range(item.get_text(column))
        if parsed_range == null:
            _show_error("%s必须使用[min, max]格式填写两个整数." % definition["label"])
            _refresh_list.call_deferred(key)
            return
        var fields := definition["fields"] as Array
        values[str(fields[0])] = _typed_cell_value(values.get(fields[0]), int(parsed_range[0]))
        values[str(fields[1])] = _typed_cell_value(values.get(fields[1]), int(parsed_range[1]))
    else:
        var field := str(definition["field"])
        var text := item.get_text(column)
        if text.is_empty():
            values.erase(field)
        else:
            values[field] = _typed_cell_value(values.get(field), text)
    if catalog.apply_record(key, values, modern_id, accessory_type, id_tier) != OK:
        _show_error(catalog.last_error)
        _refresh_list.call_deferred(key)
        return
    current_key = key
    _refresh_list.call_deferred(key)
    _set_status("装备字段已修改, 尚未保存RAW.")

func _typed_cell_value(previous, value):
    if previous is int:
        return int(value)
    return str(value)

func _parse_range(text: String):
    var normalized := text.strip_edges()
    if not normalized.begins_with("[") or not normalized.ends_with("]"):
        return null
    var parts := normalized.substr(1, normalized.length() - 2).split(",")
    if parts.size() != 2 or not parts[0].strip_edges().is_valid_int() or not parts[1].strip_edges().is_valid_int():
        return null
    return [int(parts[0].strip_edges()), int(parts[1].strip_edges())]

func _fit_id_columns() -> void:
    var font := equipment_tree.get_theme_font("font")
    var font_size := equipment_tree.get_theme_font_size("font_size")
    for column in [0, STATUS_COLUMN]:
        var width := font.get_string_size(equipment_tree.get_column_title(column), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
        for item: TreeItem in _tree_item_by_key.values():
            width = maxf(width, font.get_string_size(item.get_text(column), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
        equipment_tree.set_column_custom_minimum_width(column, maxi(int(_list_columns[column]["width"]), ceili(width) + 24))

# 有ID的记录按ID升序显示; ID相同时发布优先于草稿, 最后用稳定键保证顺序确定.
func _record_sort_less(left: Dictionary, right: Dictionary) -> bool:
    var left_has_id := left.get("modernId") is int
    var right_has_id := right.get("modernId") is int
    if left_has_id != right_has_id:
        return left_has_id
    if left_has_id and int(left["modernId"]) != int(right["modernId"]):
        return int(left["modernId"]) < int(right["modernId"])
    var left_status := 0 if str(left.get("status", "draft")) == "published" else 1
    var right_status := 0 if str(right.get("status", "draft")) == "published" else 1
    if left_status != right_status:
        return left_status < right_status
    return str(left.get("key", "")) < str(right.get("key", ""))

func _on_tree_selected() -> void:
    if _building_tree:
        return
    var selected := equipment_tree.get_selected()
    if selected == null or selected.get_metadata(0) is not String:
        return
    var key := str(selected.get_metadata(0))
    if key == current_key:
        return
    _show_record(key)

func _show_record(key: String) -> void:
    current_key = key
    _refresh_summary()

func save_catalog() -> void:
    if not loaded:
        return
    if storage.save(catalog) != OK:
        _show_error(storage.last_error + ("\n" + storage.last_warning if not storage.last_warning.is_empty() else ""))
        return
    _runtime_export_state_cache.clear()
    _populate_filters()
    _refresh_list(current_key)
    _set_status(storage.last_warning if not storage.last_warning.is_empty() else "装备RAW已保存.")

func export_runtime() -> void:
    if not loaded:
        return
    if storage.export_runtime(catalog, server_runtime_output_directory, client_runtime_output_directory) != OK:
        _show_error(storage.last_error + ("\n" + storage.last_warning if not storage.last_warning.is_empty() else ""))
        return
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    _set_status("已导出 %d 条发布装备到 server/client.%s" % [
        catalog.get_published_count(),
        "\n" + storage.last_warning if not storage.last_warning.is_empty() else "",
    ])

func _request_add() -> void:
    if not loaded:
        return
    var record := catalog.add_record(_selected_armor_type())
    if record.is_empty():
        _show_error(catalog.last_error)
        return
    search_edit.text = ""
    publication_filter.select(0)
    _refresh_list(str(record["key"]))
    _set_status("已新增装备资料, 可填写已有帧 ID 查看图片.")

func _scan_current_id() -> void:
    if not loaded:
        return
    var record := catalog.get_record(current_key)
    if record.is_empty() or record.get("modernId") is not int:
        _show_error("当前装备尚未设置ID.")
        return
    var id := int(record["modernId"])
    _set_status("正在扫描装备ID %d的配置引用..." % id)
    await get_tree().process_frame
    var references: Dictionary = reference_scanner.scan(id)
    client_reference_text.text = _format_reference_results(id, "client/config", references["client"] as Array)
    server_reference_text.text = _format_reference_results(id, "server/config", references["server"] as Array)
    reference_dialog.popup_centered(Vector2i(1400, 820))
    _set_status("装备ID %d引用扫描完成." % id)

func _format_reference_results(id: int, scope: String, references: Array) -> String:
    var lines := PackedStringArray(["装备ID %d在%s命中%d处:" % [id, scope, references.size()]])
    for reference in references:
        lines.append("%s:%d  %s" % [
            str((reference as Dictionary)["path"]),
            int((reference as Dictionary)["line"]),
            str((reference as Dictionary)["text"]),
        ])
    return "\n".join(lines)

func _request_reload() -> void:
    if has_unsaved_changes():
        _reload_dialog.popup_centered(Vector2i(470, 150))
    else:
        reload_catalog()

func _refresh_summary() -> void:
    summary_label.text = "%d 条资料 · %d 发布 · %d 草稿%s" % [
        catalog.get_records().size(), catalog.get_published_count(),
        catalog.get_records().size() - catalog.get_published_count(),
        " · 未保存" if has_unsaved_changes() else "",
    ]
    _refresh_action_buttons()

func _refresh_action_buttons() -> void:
    if save_button == null or export_button == null or reload_button == null:
        return
    var export_state := EXPORT_STATE.blocked()
    if loaded and not has_unsaved_changes():
        if _runtime_export_state_cache.is_empty():
            _runtime_export_state_cache = _inspect_runtime_export_state()
        export_state = _runtime_export_state_cache
    SHARED_THEME.apply_save_export_buttons(
        save_button,
        export_button,
        loaded,
        has_unsaved_changes(),
        export_state,
        _raw_file_details("RAW文件:"),
        _runtime_file_details(),
    )
    reload_button.tooltip_text = _raw_file_details("重新加载RAW文件:")

func _raw_file_details(heading: String) -> String:
    var paths := MakeArmorSchema.catalog_paths(catalog_dir)
    var ordered_paths: Array = [paths["meta"]]
    for armor_type in MakeArmorSchema.ARMOR_TYPE_ORDER:
        ordered_paths.append(paths[armor_type])
    return "%s\n%s" % [heading, _absolute_file_list(ordered_paths)]

func _runtime_file_details() -> String:
    var server_paths: Array = []
    var client_paths: Array = []
    for armor_type in MakeArmorSchema.RUNTIME_TYPE_ORDER:
        var filename := MakeArmorSchema.runtime_file_name(armor_type)
        server_paths.append(server_runtime_output_directory.path_join(filename))
        client_paths.append(client_runtime_output_directory.path_join(filename))
    return "服务端文件:\n%s\n客户端文件:\n%s" % [
        _absolute_file_list(server_paths),
        _absolute_file_list(client_paths),
    ]

func _absolute_file_list(paths: Array) -> String:
    var lines := PackedStringArray()
    for path in paths:
        lines.append(ProjectSettings.globalize_path(str(path)).simplify_path())
    return "\n".join(lines)

# 使用正式运行时渲染器生成十四份候选, 再按YAML语义比较现有C/S文件.
func _inspect_runtime_export_state(
    server_output_directory := server_runtime_output_directory,
    client_output_directory := client_runtime_output_directory,
) -> Dictionary:
    if not loaded or has_unsaved_changes():
        return EXPORT_STATE.blocked()
    if catalog.has_external_change():
        return EXPORT_STATE.invalid("装备RAW已被外部修改, 请重新加载.")
    var runtime := MakeArmorRuntime.new()
    var outputs: Array[Dictionary] = []
    for target_definition in [
        [MakeArmorSchema.TARGET_SERVER, server_output_directory],
        [MakeArmorSchema.TARGET_CLIENT, client_output_directory],
    ]:
        var output_target := str(target_definition[0])
        var output_directory := str(target_definition[1])
        for armor_type in MakeArmorSchema.RUNTIME_TYPE_ORDER:
            var rendered: Dictionary = runtime.render(catalog, armor_type, output_target)
            if rendered.has("error"):
                return EXPORT_STATE.invalid(str(rendered["error"]))
            outputs.append({
                "path": output_directory.path_join(MakeArmorSchema.runtime_file_name(armor_type)),
                "text": str(rendered["text"]),
            })
    return EXPORT_STATE.inspect_yaml_outputs(outputs)

func _unhandled_key_input(event: InputEvent) -> void:
    if not is_visible_in_tree() or event is not InputEventKey:
        return
    var key := event as InputEventKey
    if not key.pressed or key.echo or not (key.ctrl_pressed or key.meta_pressed):
        return
    match key.keycode:
        KEY_S:
            save_catalog()
        _:
            return
    get_viewport().set_input_as_handled()

func _set_status(message: String) -> void:
    status_label.text = message
    status_label.modulate = PUBLISHED_COLOR

func _show_error(message: String) -> void:
    status_label.text = message
    status_label.modulate = DELETED_COLOR
    _error_dialog.dialog_text = message
    _error_dialog.popup_centered(Vector2i(640, 220))

func _add_button(parent: Node, label: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = label
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _selected_value(option: OptionButton) -> String:
    return "" if option.selected < 0 else str(option.get_item_metadata(option.selected))

func _selected_armor_type() -> String:
    if group_tabs == null or group_tabs.current_tab < 0:
        return ""
    return str(group_tabs.get_tab_metadata(group_tabs.current_tab))

func _field_label(field: String) -> String:
    if field.ends_with("_min") or field.ends_with("_max"):
        var prefix := field.trim_suffix("_min").trim_suffix("_max")
        return "%s%s" % [str(RANGE_LABELS.get(prefix, prefix)), "最小" if field.ends_with("_min") else "最大"]
    return str(FIELD_LABELS.get(field, field))

func _new_label(text: String) -> Label:
    var label := Label.new()
    label.text = text
    return label
