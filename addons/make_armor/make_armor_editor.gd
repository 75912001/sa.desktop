@tool
class_name MakeArmorEditor
extends Control

const PAGE_SIZE := 200
const LIST_SPRITE_MAX_SIZE := 32
const PUBLISHED_COLOR := Color("#75CF95")
const UNPUBLISHED_COLOR := Color("#E6B85C")
const BASIC_FIELDS := [
    "帧ID", "分类", "匹配状态", "id", "name", "secretname", "effectstring", "argument", "cost", "level",
]
const ATTRIBUTE_FIELDS := ["attrib", "attribvalue", "magicid", "magicprob", "magicusemp"]
const FIELD_LABELS := {
    "帧ID": "帧 ID", "分类": "原表分类", "匹配状态": "原表匹配状态", "id": "原版 ID",
    "name": "名称", "secretname": "内部名称", "effectstring": "效果说明", "argument": "效果参数",
    "cost": "价格", "level": "等级", "attrib": "属性类型", "attribvalue": "原版属性值",
    "magicid": "魔法 ID", "magicprob": "魔法概率", "magicusemp": "魔法耗蓝",
    "neprof": "职业限制", "nsuit": "套装编号", "otdmags": "其他伤害", "otdefcs": "其他防御",
    "initfunc": "初始化函数", "usefunc": "使用函数", "attachfunc": "装备函数",
    "detachfunc": "卸下函数", "dropfunc": "丢弃函数", "pickupfunc": "拾取函数",
    "relifefunc": "复活函数", "fieldtype": "场景类型", "target": "使用目标",
    "useaction": "使用动作", "dropatlogout": "退出时丢弃", "vanishatdrop": "丢弃时消失",
    "isovered": "结束标志", "canpetmail": "宠物邮寄", "canmergefrom": "合并来源", "canmergeto": "合并目标",
}
const RANGE_LABELS := {
    "attacknum": "攻击次数", "attack": "攻击", "defence": "防御", "quick": "敏捷",
    "hp": "生命", "mp": "魔力", "luck": "运气", "charm": "魅力", "avoid": "回避",
    "poison": "中毒抗性", "paralysis": "麻痹抗性", "sleep": "睡眠抗性",
    "stone": "石化抗性", "drunk": "酒醉抗性", "confusion": "混乱抗性", "critical": "暴击",
}

var catalog_path := MakeArmorCatalog.DEFAULT_PATH
var runtime_output_path := MakeArmorRuntime.DEFAULT_OUTPUT_PATH
var accessory_runtime_output_path := MakeArmorRuntime.DEFAULT_ACCESSORY_OUTPUT_PATH
var catalog := MakeArmorCatalog.new()
var previews := MakeArmorPreviews.new()
var storage := MakeArmorStorage.new()
var loaded := false
var current_key := ""
var page_index := 0

var equipment_tree: Tree
var search_edit: LineEdit
var sheet_filter: OptionButton
var category_filter: OptionButton
var id_filter: OptionButton
var publication_filter: OptionButton
var modern_id_edit: LineEdit
var accessory_type_row: HBoxContainer
var accessory_type_option: OptionButton
var id_range_label: Label
var publication_label: Label
var publish_issue_label: Label
var summary_label: Label
var status_label: Label
var page_label: Label
var detail_title: Label
var source_label: Label
var issue_label: Label
var preview_rect: TextureRect
var preview_label: Label
var detail_tabs: TabContainer
var field_controls: Dictionary = {}
var undo_button: Button
var redo_button: Button
var save_button: Button
var export_button: Button
var publish_button: Button
var delete_button: Button
var previous_button: Button
var next_button: Button

var _error_dialog: AcceptDialog
var _delete_dialog: ConfirmationDialog
var _reload_dialog: ConfirmationDialog
var _add_dialog: ConfirmationDialog
var _add_sheet_option: OptionButton
var _filter_timer: Timer
var _filtered_records: Array = []
var _tree_item_by_key: Dictionary = {}
var _building_form := false
var _building_tree := false
var _pending_form := false

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_interface()

func activate_editor() -> void:
    if not loaded:
        call_deferred("reload_catalog")

func has_unsaved_changes() -> bool:
    return loaded and (catalog.is_dirty() or _pending_form)

# 装备主屏自行加载轻量资料, 不调用运行时配置管理器或扫描角色、宠物、地图资源.
func reload_catalog() -> void:
    var candidate := MakeArmorCatalog.new()
    var error := candidate.load_file(catalog_path)
    if error != OK:
        _show_error(candidate.last_error)
        return
    catalog = candidate
    previews.clear()
    loaded = true
    _pending_form = false
    _populate_filters()
    _build_field_tabs()
    page_index = 0
    _refresh_list(current_key, true)
    _set_status("装备目录已加载.")

func _build_interface() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "top", "right", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 8)
    add_child(margin)
    var page := VBoxContainer.new()
    page.add_theme_constant_override("separation", 8)
    margin.add_child(page)

    var header := HBoxContainer.new()
    page.add_child(header)
    var title := Label.new()
    title.text = "石器装备编辑器"
    title.add_theme_font_size_override("font_size", 20)
    header.add_child(title)
    summary_label = Label.new()
    summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    header.add_child(summary_label)

    var toolbar := HFlowContainer.new()
    page.add_child(toolbar)
    save_button = _add_button(toolbar, "保存目录", save_catalog)
    save_button.tooltip_text = "保存全部装备资料到 item.armor.catalog.yaml"
    export_button = _add_button(toolbar, "导出运行配置", export_runtime)
    export_button.tooltip_text = "先保存目录. 首饰导出到 server/config/item.accessory.yaml, 其他装备导出到 config/item.equipment.yaml."
    publish_button = _add_button(toolbar, "发布", toggle_publication)
    _add_button(toolbar, "新增装备", _request_add)
    delete_button = _add_button(toolbar, "删除装备", _request_delete)
    undo_button = _add_button(toolbar, "撤销", undo_edit)
    redo_button = _add_button(toolbar, "重做", redo_edit)
    _add_button(toolbar, "重新加载", _request_reload)

    var split := HSplitContainer.new()
    split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    split.split_offset = 570
    page.add_child(split)
    var left := VBoxContainer.new()
    left.custom_minimum_size.x = 600
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    split.add_child(left)
    search_edit = LineEdit.new()
    search_edit.placeholder_text = "搜索名称、现代 ID、原版 ID、帧 ID 或说明"
    search_edit.clear_button_enabled = true
    search_edit.text_changed.connect(func(_text: String): _filter_timer.start())
    left.add_child(search_edit)
    var filter_row := HBoxContainer.new()
    left.add_child(filter_row)
    sheet_filter = OptionButton.new()
    sheet_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sheet_filter.item_selected.connect(func(_index: int): _apply_filters())
    filter_row.add_child(sheet_filter)
    id_filter = OptionButton.new()
    for label in ["全部资料", "有原版 ID", "无原版 ID"]:
        id_filter.add_item(label)
    id_filter.item_selected.connect(func(_index: int): _apply_filters())
    filter_row.add_child(id_filter)
    publication_filter = OptionButton.new()
    for option in [["全部状态", ""], ["发布", "published"], ["未发布", "draft"]]:
        var index := publication_filter.item_count
        publication_filter.add_item(str(option[0]))
        publication_filter.set_item_metadata(index, str(option[1]))
    publication_filter.item_selected.connect(func(_index: int): _apply_filters())
    filter_row.add_child(publication_filter)
    category_filter = OptionButton.new()
    category_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    category_filter.item_selected.connect(func(_index: int): _apply_filters())
    left.add_child(category_filter)

    equipment_tree = Tree.new()
    equipment_tree.columns = 5
    equipment_tree.hide_root = true
    equipment_tree.column_titles_visible = true
    equipment_tree.set_column_title(0, "装备 / 图片")
    equipment_tree.set_column_title(1, "现代 ID")
    equipment_tree.set_column_title(2, "原版 ID")
    equipment_tree.set_column_title(3, "帧 ID")
    equipment_tree.set_column_title(4, "状态")
    equipment_tree.set_column_expand(0, true)
    for column in [1, 2, 3, 4]:
        equipment_tree.set_column_expand(column, false)
        equipment_tree.set_column_custom_minimum_width(column, 90)
    equipment_tree.select_mode = Tree.SELECT_ROW
    equipment_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    equipment_tree.item_selected.connect(_on_tree_selected)
    left.add_child(equipment_tree)
    var pager := HBoxContainer.new()
    left.add_child(pager)
    previous_button = _add_button(pager, "上一页", func(): _change_page(-1))
    page_label = Label.new()
    page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pager.add_child(page_label)
    next_button = _add_button(pager, "下一页", func(): _change_page(1))

    var right := VBoxContainer.new()
    right.custom_minimum_size.x = 430
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    split.add_child(right)
    var identity_row := HBoxContainer.new()
    right.add_child(identity_row)
    var identity_label := Label.new()
    identity_label.text = "现代装备 ID"
    identity_row.add_child(identity_label)
    modern_id_edit = LineEdit.new()
    modern_id_edit.custom_minimum_size.x = 210
    modern_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    modern_id_edit.placeholder_text = "%d-%d, 未发布可留空" % [MakeArmorRuntime.ID_MIN, MakeArmorRuntime.ID_MAX]
    modern_id_edit.tooltip_text = "导出配置使用的装备 ID, 与原表的原版 ID 分开保存."
    modern_id_edit.clear_button_enabled = true
    modern_id_edit.text_changed.connect(func(_text: String): _on_form_changed("modernId"))
    modern_id_edit.text_submitted.connect(func(_text: String): _apply_and_refresh())
    identity_row.add_child(modern_id_edit)
    publication_label = Label.new()
    identity_row.add_child(publication_label)
    accessory_type_row = HBoxContainer.new()
    right.add_child(accessory_type_row)
    var accessory_label := Label.new()
    accessory_label.text = "首饰类型"
    accessory_type_row.add_child(accessory_label)
    accessory_type_option = OptionButton.new()
    accessory_type_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    accessory_type_option.add_item("未确认", 0)
    for accessory_type in AccessoryRules.DEFINITIONS:
        var bounds := AccessoryRules.id_range(int(accessory_type))
        accessory_type_option.add_item("%s (%d-%d)" % [AccessoryRules.type_name(int(accessory_type)), bounds.x, bounds.y], int(accessory_type))
    accessory_type_option.item_selected.connect(func(_index: int): _on_form_changed("accessoryType"))
    accessory_type_row.add_child(accessory_type_option)
    id_range_label = Label.new()
    id_range_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    right.add_child(id_range_label)
    var detail_header := HBoxContainer.new()
    right.add_child(detail_header)
    var heading := VBoxContainer.new()
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    detail_header.add_child(heading)
    detail_title = Label.new()
    detail_title.text = "选择一条装备资料"
    detail_title.add_theme_font_size_override("font_size", 20)
    detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    heading.add_child(detail_title)
    source_label = Label.new()
    source_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    heading.add_child(source_label)
    issue_label = Label.new()
    issue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    issue_label.add_theme_color_override("font_color", Color("#E6B85C"))
    heading.add_child(issue_label)
    publish_issue_label = Label.new()
    publish_issue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    publish_issue_label.add_theme_color_override("font_color", UNPUBLISHED_COLOR)
    heading.add_child(publish_issue_label)
    var picture := VBoxContainer.new()
    detail_header.add_child(picture)
    preview_rect = TextureRect.new()
    preview_rect.custom_minimum_size = Vector2(132, 112)
    preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    picture.add_child(preview_rect)
    preview_label = Label.new()
    preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    picture.add_child(preview_label)
    detail_tabs = TabContainer.new()
    detail_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    right.add_child(detail_tabs)
    _add_button(right, "应用当前修改", _apply_and_refresh)
    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    page.add_child(status_label)

    _filter_timer = Timer.new()
    _filter_timer.one_shot = true
    _filter_timer.wait_time = 0.2
    _filter_timer.timeout.connect(_apply_filters)
    add_child(_filter_timer)
    _error_dialog = AcceptDialog.new()
    _error_dialog.title = "装备编辑器"
    add_child(_error_dialog)
    _delete_dialog = ConfirmationDialog.new()
    _delete_dialog.title = "删除装备资料"
    _delete_dialog.confirmed.connect(_confirm_delete)
    add_child(_delete_dialog)
    _reload_dialog = ConfirmationDialog.new()
    _reload_dialog.title = "重新加载装备目录"
    _reload_dialog.dialog_text = "放弃当前未保存修改, 重新读取磁盘上的装备目录?"
    _reload_dialog.confirmed.connect(reload_catalog)
    add_child(_reload_dialog)
    _add_dialog = ConfirmationDialog.new()
    _add_dialog.title = "新增装备资料"
    var add_box := VBoxContainer.new()
    _add_dialog.add_child(add_box)
    var add_label := Label.new()
    add_label.text = "选择装备分组"
    add_box.add_child(add_label)
    _add_sheet_option = OptionButton.new()
    add_box.add_child(_add_sheet_option)
    _add_dialog.confirmed.connect(_confirm_add)
    add_child(_add_dialog)
    _refresh_summary()

func _populate_filters() -> void:
    var previous_sheet := _selected_value(sheet_filter)
    var previous_category := _selected_value(category_filter)
    _set_options(sheet_filter, "全部分组", catalog.get_sheets(), previous_sheet)
    _set_options(category_filter, "全部原表分类", catalog.get_categories(), previous_category)
    _add_sheet_option.clear()
    for sheet in catalog.get_sheets():
        _add_sheet_option.add_item(str(sheet))

# 字段定义和原表说明随目录保存, 悬停标签可查原始含义.
# 使用文本输入保留原版的空值和字符串数值, 不把空白隐式变成 0.
func _build_field_tabs() -> void:
    for child in detail_tabs.get_children():
        detail_tabs.remove_child(child)
        child.queue_free()
    field_controls.clear()
    var grids: Dictionary = {}
    for group in ["基础", "数值", "规则", "材料"]:
        var scroll := ScrollContainer.new()
        scroll.name = group
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        detail_tabs.add_child(scroll)
        var grid := GridContainer.new()
        grid.columns = 2
        grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        grid.add_theme_constant_override("h_separation", 12)
        grid.add_theme_constant_override("v_separation", 8)
        scroll.add_child(grid)
        grids[group] = grid
    for column in catalog.get_columns():
        var field := str(column["name"])
        if field == "帧图片":
            continue
        var group := "规则"
        if field in BASIC_FIELDS:
            group = "基础"
        elif field.ends_with("_min") or field.ends_with("_max") or field in ATTRIBUTE_FIELDS:
            group = "数值"
        elif field.begins_with("ingname") or field.begins_with("ingvalue"):
            group = "材料"
        var grid := grids[group] as GridContainer
        var label := Label.new()
        label.text = _field_label(field)
        label.custom_minimum_size.x = 130
        label.tooltip_text = "%s\n%s" % [field, str(column["description"])]
        grid.add_child(label)
        var control: Control
        if field in ["effectstring", "argument"]:
            var text := TextEdit.new()
            text.custom_minimum_size = Vector2(190, 78)
            text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
            text.text_changed.connect(_on_form_changed.bind(field))
            control = text
        else:
            var edit := LineEdit.new()
            edit.custom_minimum_size.x = 190
            edit.clear_button_enabled = true
            edit.text_changed.connect(func(_text: String): _on_form_changed(field))
            edit.text_submitted.connect(func(_text: String): _apply_and_refresh())
            control = edit
        control.tooltip_text = str(column["description"])
        control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        grid.add_child(control)
        field_controls[field] = control

func _apply_filters() -> void:
    if not loaded or not apply_current_form():
        return
    page_index = 0
    _refresh_list(current_key)

func _change_page(offset: int) -> void:
    if not apply_current_form():
        return
    page_index += offset
    _refresh_list()

func _refresh_list(preferred_key := "", locate_preferred := false) -> void:
    _filtered_records = catalog.find_records(
        search_edit.text, _selected_value(sheet_filter), _selected_value(category_filter), id_filter.selected,
        _selected_value(publication_filter)
    )
    if locate_preferred and not preferred_key.is_empty():
        for index in range(_filtered_records.size()):
            if str(_filtered_records[index]["key"]) == preferred_key:
                page_index = floori(float(index) / PAGE_SIZE)
                break
    var page_count := maxi(1, ceili(float(_filtered_records.size()) / PAGE_SIZE))
    page_index = clampi(page_index, 0, page_count - 1)
    _building_tree = true
    equipment_tree.clear()
    _tree_item_by_key.clear()
    var root := equipment_tree.create_item()
    var groups: Dictionary = {}
    var first_key := ""
    var begin := page_index * PAGE_SIZE
    for record in _filtered_records.slice(begin, begin + PAGE_SIZE):
        var sheet := str(record["sheet"])
        if not groups.has(sheet):
            var parent := equipment_tree.create_item(root)
            parent.set_text(0, sheet)
            for column in range(5):
                parent.set_selectable(column, false)
            groups[sheet] = parent
        var item := equipment_tree.create_item(groups[sheet])
        var key := str(record["key"])
        _update_tree_item(item, record)
        _tree_item_by_key[key] = item
        if first_key.is_empty():
            first_key = key
    _fit_id_columns()
    var selected_key := preferred_key if _tree_item_by_key.has(preferred_key) else first_key
    if not selected_key.is_empty():
        (_tree_item_by_key[selected_key] as TreeItem).select(0)
    _building_tree = false
    _show_record(selected_key)
    page_label.text = "%d / %d 页 · %d 条" % [page_index + 1, page_count, _filtered_records.size()]
    previous_button.disabled = page_index == 0
    next_button.disabled = page_index >= page_count - 1
    _refresh_summary()

func _update_tree_item(item: TreeItem, record: Dictionary) -> void:
    var values: Dictionary = record["values"]
    var frame_id := MakeArmorCatalog.value_text(values.get("帧ID"))
    item.set_text(0, MakeArmorCatalog.record_title(record))
    item.set_text(1, MakeArmorCatalog.value_text(record.get("modernId")))
    item.set_text(2, MakeArmorCatalog.value_text(values.get("id")))
    item.set_text(3, frame_id)
    var published := str(record.get("status", "draft")) == "published"
    item.set_text(4, "发布" if published else "未发布")
    item.set_custom_color(4, PUBLISHED_COLOR if published else UNPUBLISHED_COLOR)
    for column in [1, 2, 3, 4]:
        item.set_text_overrun_behavior(column, TextServer.OVERRUN_NO_TRIMMING)
    var texture := previews.get_texture(catalog, frame_id)
    item.set_icon(0, texture)
    if texture != null:
        var scale_factor := minf(1.0, float(LIST_SPRITE_MAX_SIZE) / maxf(texture.get_width(), texture.get_height()))
        item.set_icon_max_width(0, maxi(1, floori(texture.get_width() * scale_factor)))
    item.set_tooltip_text(0, "%s\n来源: %s, 第 %d 行\n%s" % [
        MakeArmorCatalog.record_title(record), str(record["sheet"]), int(record["sourceRow"]),
        MakeArmorCatalog.value_text(values.get("分类")),
    ])
    item.set_metadata(0, str(record["key"]))

func _fit_id_columns() -> void:
    var font := equipment_tree.get_theme_font("font")
    var font_size := equipment_tree.get_theme_font_size("font_size")
    for column in [1, 2, 3, 4]:
        var width := font.get_string_size(equipment_tree.get_column_title(column), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
        for item: TreeItem in _tree_item_by_key.values():
            width = maxf(width, font.get_string_size(item.get_text(column), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
        equipment_tree.set_column_custom_minimum_width(column, maxi(80, ceili(width) + 24))

func _on_tree_selected() -> void:
    if _building_tree:
        return
    var selected := equipment_tree.get_selected()
    if selected == null or selected.get_metadata(0) is not String:
        return
    var key := str(selected.get_metadata(0))
    if key == current_key:
        return
    if not apply_current_form():
        _building_tree = true
        if _tree_item_by_key.has(current_key):
            (_tree_item_by_key[current_key] as TreeItem).select(0)
        _building_tree = false
        return
    _show_record(key)

func _show_record(key: String) -> void:
    current_key = key
    var record := catalog.get_record(key)
    var values: Dictionary = record.get("values", {})
    _building_form = true
    modern_id_edit.text = MakeArmorCatalog.value_text(record.get("modernId"))
    modern_id_edit.editable = not record.is_empty()
    accessory_type_row.visible = MakeArmorCatalog.is_accessory_record(record)
    accessory_type_option.select(accessory_type_option.get_item_index(int(record.get("accessoryType", 0))))
    _refresh_id_range()
    for field in field_controls:
        var control: Control = field_controls[field]
        control.set("text", MakeArmorCatalog.value_text(values.get(field)))
        control.set("editable", not record.is_empty())
    _building_form = false
    _pending_form = false
    detail_title.text = "当前筛选没有装备资料" if record.is_empty() else MakeArmorCatalog.record_title(record)
    source_label.text = ""
    issue_label.text = ""
    publish_issue_label.text = ""
    var published := str(record.get("status", "draft")) == "published"
    publication_label.text = "" if record.is_empty() else ("发布" if published else "未发布")
    publication_label.modulate = PUBLISHED_COLOR if published else UNPUBLISHED_COLOR
    publish_button.text = "撤回发布" if published else "发布"
    if not record.is_empty():
        source_label.text = "%s · %s" % [
            str(record["sheet"]),
            "新增资料" if int(record["sourceRow"]) == 0 else "原表第 %d 行" % int(record["sourceRow"]),
        ]
        issue_label.text = "\n".join(catalog.get_record_issues(key))
        var blockers := MakeArmorRuntime.new().get_publish_blockers(catalog, record)
        if not blockers.is_empty():
            publish_issue_label.text = "发布前需要完成:\n" + "\n".join(blockers)
    _refresh_preview()
    _refresh_summary()

func _on_form_changed(field: String) -> void:
    if _building_form or current_key.is_empty():
        return
    _pending_form = true
    if field in ["modernId", "accessoryType"]:
        _refresh_id_range()
    if field == "帧ID":
        _refresh_preview()
    _refresh_summary()

# 直接显示协议子区间, 类型切换不自动分配或改写 ID, 由同一次表单提交校验两者.
func _refresh_id_range() -> void:
    id_range_label.modulate = Color.WHITE
    if accessory_type_row.visible:
        var accessory_type := accessory_type_option.get_selected_id()
        var bounds := AccessoryRules.id_range(accessory_type)
        if bounds == Vector2i.ZERO:
            id_range_label.text = "请先确认首饰类型, 再填写该类型的现代装备 ID."
            modern_id_edit.placeholder_text = "选择首饰类型后显示 ID 范围"
        else:
            var interval := "%d-%d" % [bounds.x, bounds.y]
            id_range_label.text = "%s ID 范围: %s (proto)" % [AccessoryRules.type_name(accessory_type), interval]
            modern_id_edit.placeholder_text = interval + ", 未发布可留空"
            if not modern_id_edit.text.strip_edges().is_empty() and (not modern_id_edit.text.strip_edges().is_valid_int() or not AccessoryRules.matches_id(accessory_type, int(modern_id_edit.text))):
                id_range_label.text += " - 当前 ID 不在此范围内"
                id_range_label.modulate = Color("#EF8989")
    else:
        id_range_label.text = "装备 ID 范围: %d-%d, 首饰子区间仅供首饰使用." % [MakeArmorRuntime.ID_MIN, MakeArmorRuntime.ID_MAX]
        modern_id_edit.placeholder_text = "%d-%d, 未发布可留空" % [MakeArmorRuntime.ID_MIN, MakeArmorRuntime.ID_MAX]

func _refresh_preview() -> void:
    var frame_control := field_controls.get("帧ID") as LineEdit
    var frame_id := frame_control.text.strip_edges() if frame_control != null else ""
    preview_rect.texture = null if frame_id.is_empty() else previews.get_texture(catalog, frame_id)
    preview_label.text = "帧 " + frame_id if preview_rect.texture != null else "暂无图片"
    preview_rect.tooltip_text = "" if preview_rect.texture != null else previews.last_error

func apply_current_form() -> bool:
    if not loaded or not _pending_form or current_key.is_empty():
        return true
    var record := catalog.get_record(current_key)
    var modern_id = null
    var id_text := modern_id_edit.text.strip_edges()
    if not id_text.is_empty():
        if not id_text.is_valid_int():
            _show_error("现代装备 ID 必须填写整数或留空.")
            return false
        modern_id = int(id_text)
    var values: Dictionary = record["values"].duplicate(true)
    for field in field_controls:
        var text := str(field_controls[field].get("text"))
        var previous = values.get(field)
        if text == MakeArmorCatalog.value_text(previous):
            continue
        if text.is_empty():
            values.erase(field)
        elif previous is int and text.is_valid_int():
            values[field] = int(text)
        else:
            values[field] = text
    var accessory_type = accessory_type_option.get_selected_id() if accessory_type_row.visible else null
    if catalog.apply_record(current_key, values, modern_id, accessory_type) != OK:
        _show_error(catalog.last_error)
        return false
    _pending_form = false
    # Tree 的选中事件也会应用表单, 此处只更新对应行, 不在事件中销毁树节点.
    if _tree_item_by_key.has(current_key):
        _update_tree_item(_tree_item_by_key[current_key] as TreeItem, catalog.get_record(current_key))
        _fit_id_columns()
    _refresh_summary()
    return true

func _apply_and_refresh() -> void:
    if not loaded or not apply_current_form():
        return
    _populate_filters()
    _refresh_list(current_key, true)
    _set_status("当前修改已应用, 保存目录后写入文件.")

func save_catalog() -> void:
    if not loaded or not apply_current_form():
        return
    if storage.save(catalog) != OK:
        _show_error(storage.last_error + ("\n" + storage.last_warning if not storage.last_warning.is_empty() else ""))
        return
    _populate_filters()
    _refresh_list(current_key, true)
    _set_status(storage.last_warning if not storage.last_warning.is_empty() else "装备目录已保存.")

func toggle_publication() -> void:
    if not loaded or current_key.is_empty() or not apply_current_form():
        return
    var publish := str(catalog.get_record(current_key).get("status", "draft")) != "published"
    if catalog.set_published(current_key, publish) != OK:
        _show_error(catalog.last_error)
        return
    _refresh_list(current_key, true)
    _set_status("已发布到编辑目录, 请保存目录后导出." if publish else "已撤回发布, 请保存目录后重新导出.")

func export_runtime() -> void:
    if not loaded or not apply_current_form():
        return
    if storage.export_runtime(catalog, runtime_output_path, accessory_runtime_output_path) != OK:
        _show_error(storage.last_error + ("\n" + storage.last_warning if not storage.last_warning.is_empty() else ""))
        return
    _set_status("已导出 %d 条已发布装备. 首饰: %s, 其他装备: %s.%s" % [
        catalog.get_published_count(), accessory_runtime_output_path, runtime_output_path,
        "\n" + storage.last_warning if not storage.last_warning.is_empty() else "",
    ])

func undo_edit() -> void:
    if not loaded:
        return
    if _pending_form:
        _show_record(current_key)
        _set_status("已撤销当前表单修改.")
        return
    var key := catalog.undo()
    _populate_filters()
    _refresh_list(key, true)
    _set_status("已撤销上一步修改.")

func redo_edit() -> void:
    if not loaded or not apply_current_form():
        return
    var key := catalog.redo()
    _populate_filters()
    _refresh_list(key, true)
    _set_status("已重做修改.")

func _request_add() -> void:
    if loaded and apply_current_form():
        _add_dialog.popup_centered(Vector2i(390, 150))

func _confirm_add() -> void:
    var record := catalog.add_record(_add_sheet_option.get_item_text(_add_sheet_option.selected))
    if record.is_empty():
        _show_error(catalog.last_error)
        return
    search_edit.text = ""
    sheet_filter.select(0)
    category_filter.select(0)
    id_filter.select(0)
    publication_filter.select(0)
    _refresh_list(str(record["key"]), true)
    _set_status("已新增装备资料, 可填写已有帧 ID 查看图片.")

func _request_delete() -> void:
    if current_key.is_empty() or not apply_current_form():
        return
    _delete_dialog.dialog_text = "删除 %s?\n保存目录后才永久生效, 共用图片会保留." % MakeArmorCatalog.record_title(catalog.get_record(current_key))
    _delete_dialog.popup_centered(Vector2i(470, 170))

func _confirm_delete() -> void:
    if catalog.remove_record(current_key) != OK:
        _show_error(catalog.last_error)
        return
    current_key = ""
    _refresh_list()
    _set_status("已删除装备资料, 可以撤销; 保存目录后写入文件.")

func _request_reload() -> void:
    if has_unsaved_changes():
        _reload_dialog.popup_centered(Vector2i(470, 150))
    else:
        reload_catalog()

func _refresh_summary() -> void:
    summary_label.text = "%d 条资料 · %d 发布 · %d 未发布%s" % [
        catalog.get_records().size(), catalog.get_published_count(),
        catalog.get_records().size() - catalog.get_published_count(),
        " · 未保存" if has_unsaved_changes() else "",
    ]
    undo_button.disabled = not loaded or (not _pending_form and not catalog.can_undo())
    redo_button.disabled = not loaded or _pending_form or not catalog.can_redo()
    save_button.disabled = not loaded
    export_button.disabled = not loaded or has_unsaved_changes()
    publish_button.disabled = not loaded or current_key.is_empty()
    delete_button.disabled = current_key.is_empty()

func _unhandled_key_input(event: InputEvent) -> void:
    if not is_visible_in_tree() or event is not InputEventKey:
        return
    var key := event as InputEventKey
    if not key.pressed or key.echo or not (key.ctrl_pressed or key.meta_pressed):
        return
    match key.keycode:
        KEY_S:
            save_catalog()
        KEY_Z:
            if key.shift_pressed:
                redo_edit()
            else:
                undo_edit()
        KEY_Y:
            redo_edit()
        _:
            return
    get_viewport().set_input_as_handled()

func _set_status(message: String) -> void:
    status_label.text = message
    status_label.modulate = Color("#75CF95")

func _show_error(message: String) -> void:
    status_label.text = message
    status_label.modulate = Color("#F07878")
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

func _set_options(option: OptionButton, all_label: String, values: Array, previous: String) -> void:
    option.clear()
    option.add_item(all_label)
    option.set_item_metadata(0, "")
    for value in values:
        var index := option.item_count
        option.add_item(str(value))
        option.set_item_metadata(index, str(value))
        if str(value) == previous:
            option.select(index)

func _field_label(field: String) -> String:
    if field.ends_with("_min") or field.ends_with("_max"):
        var prefix := field.trim_suffix("_min").trim_suffix("_max")
        return "%s%s" % [str(RANGE_LABELS.get(prefix, prefix)), "最小" if field.ends_with("_min") else "最大"]
    if field.begins_with("ingname"):
        return "材料 %d 名称" % (int(field.trim_prefix("ingname")) + 1)
    if field.begins_with("ingvalue"):
        return "材料 %d 数值" % (int(field.trim_prefix("ingvalue")) + 1)
    return str(FIELD_LABELS.get(field, field))
