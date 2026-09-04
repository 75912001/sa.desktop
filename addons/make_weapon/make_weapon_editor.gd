@tool
class_name MakeWeaponEditor
extends Control

const LIST_SPRITE_MAX_SIZE := 32

const STATUS_COLORS := {
    "draft": Color("#F2C94C"),
    "published": Color("#57C96B"),
}

const NUMERIC_GROUPS := [
    {
        "title": "装备规则",
        "fields": [
            ["cost", "商店价格"],
            ["level", "装备等级"],
            ["profession", "职业限制"],
            ["otherDamage", "其他伤害"],
            ["otherDefense", "其他防御"],
            ["suitCode", "套装编号"],
            ["attackCountMin", "攻击次数最小"],
            ["attackCountMax", "攻击次数最大"],
            ["elementType", "元素类型"],
            ["elementValue", "元素值"],
            ["magicId", "附带魔法ID"],
            ["magicMp", "附带魔法耗蓝"],
        ],
    },
    {
        "title": "能力范围",
        "fields": [
            ["attackMin", "攻击最小"],
            ["attackMax", "攻击最大"],
            ["defenceMin", "防御最小"],
            ["defenceMax", "防御最大"],
            ["quickMin", "敏捷最小"],
            ["quickMax", "敏捷最大"],
            ["hpMin", "生命最小"],
            ["hpMax", "生命最大"],
            ["mpMin", "魔力最小"],
            ["mpMax", "魔力最大"],
            ["luckMin", "运气最小"],
            ["luckMax", "运气最大"],
            ["charmMin", "魅力最小"],
            ["charmMax", "魅力最大"],
            ["avoidMin", "回避最小"],
            ["avoidMax", "回避最大"],
        ],
    },
    {
        "title": "状态与暴击",
        "fields": [
            ["poisonMin", "中毒抗性最小"],
            ["poisonMax", "中毒抗性最大"],
            ["paralysisMin", "麻痹抗性最小"],
            ["paralysisMax", "麻痹抗性最大"],
            ["sleepMin", "睡眠抗性最小"],
            ["sleepMax", "睡眠抗性最大"],
            ["stoneMin", "石化抗性最小"],
            ["stoneMax", "石化抗性最大"],
            ["drunkMin", "酒醉抗性最小"],
            ["drunkMax", "酒醉抗性最大"],
            ["confusionMin", "混乱抗性最小"],
            ["confusionMax", "混乱抗性最大"],
            ["criticalMin", "暴击最小"],
            ["criticalMax", "暴击最大"],
        ],
    },
    {
        "title": "原版保留字段",
        "fields": [
            ["legacyHitRight", "原版hirt"],
            ["legacyNeglectGuard", "原版neguard"],
        ],
    },
]

var catalog := MakeWeaponCatalogDocument.new()
var assets := MakeWeaponAssetCatalog.new()
var validator := MakeWeaponValidator.new()
var renderer := MakeWeaponRuntimeRenderer.new()
var storage := MakeWeaponStorage.new()
var reference_scanner := MakeWeaponReferenceScanner.new()

var loaded := false
var current_key := ""
var _building_form := false
var _tree_item_by_key: Dictionary = {}
var _numeric_controls: Dictionary = {}
var _pending_modern_id = null

var summary_label: Label
var status_label: Label
var search_edit: LineEdit
var status_filter: OptionButton
var type_filter: OptionButton
var weapon_tree: Tree
var detail_title: Label
var key_edit: LineEdit
var status_edit: LineEdit
var type_option: OptionButton
var id_tier_spin: SpinBox
var original_id_edit: LineEdit
var modern_id_edit: LineEdit
var frame_id_edit: LineEdit
var name_edit: LineEdit
var secret_name_edit: LineEdit
var effect_edit: TextEdit
var issue_label: Label
var yaml_preview: TextEdit
var publish_button: Button
var delete_button: Button
var error_dialog: AcceptDialog
var reload_dialog: ConfirmationDialog
var delete_dialog: ConfirmationDialog
var id_change_dialog: ConfirmationDialog
var add_dialog: ConfirmationDialog
var add_type_option: OptionButton

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_interface()

func activate_editor() -> void:
    if not loaded:
        call_deferred("_reload_now")

func shutdown_editor() -> void:
    pass

func has_unsaved_changes() -> bool:
    return loaded and catalog.is_dirty()

func _build_interface() -> void:
    var page := VBoxContainer.new()
    page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_theme_constant_override("separation", 6)
    add_child(page)

    var header := HBoxContainer.new()
    page.add_child(header)
    var title := Label.new()
    title.text = "石器武器编辑器"
    title.add_theme_font_size_override("font_size", 20)
    header.add_child(title)
    summary_label = Label.new()
    summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(summary_label)
    var save_button := _add_button(header, "保存目录", _save_catalog)
    save_button.tooltip_text = "只保存server/docs/item.weapon.catalog.yaml"
    var export_button := _add_button(header, "导出item.weapon.yaml", _export_runtime)
    export_button.tooltip_text = "目录无未保存修改时, 显式生成server/config/item.weapon.yaml"
    _add_button(header, "新增武器", _open_add_dialog)
    delete_button = _add_button(header, "删除武器", _request_delete)
    publish_button = _add_button(header, "发布", _toggle_publish)
    _add_button(header, "扫描ID引用", _scan_current_id)
    _add_button(header, "重新加载", _request_reload)

    var filters := HBoxContainer.new()
    page.add_child(filters)
    search_edit = LineEdit.new()
    search_edit.placeholder_text = "搜索现代ID、原版ID、帧ID、名称、说明或稳定键"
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
    filters.add_child(_new_label("类型"))
    type_filter = OptionButton.new()
    type_filter.add_item("全部")
    type_filter.set_item_metadata(0, "")
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        type_filter.add_item(MakeWeaponSchema.type_label(weapon_type))
        type_filter.set_item_metadata(type_filter.item_count - 1, weapon_type)
    type_filter.item_selected.connect(func(_index): _rebuild_tree())
    filters.add_child(type_filter)

    var split := HSplitContainer.new()
    split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    split.split_offset = 430
    page.add_child(split)

    weapon_tree = Tree.new()
    weapon_tree.custom_minimum_size.x = 350
    weapon_tree.columns = 4
    weapon_tree.hide_root = true
    weapon_tree.column_titles_visible = true
    weapon_tree.set_column_title(0, "武器")
    weapon_tree.set_column_title(1, "现代ID")
    weapon_tree.set_column_title(2, "层级")
    weapon_tree.set_column_title(3, "状态")
    weapon_tree.set_column_expand(0, true)
    for column in [1, 2, 3]:
        weapon_tree.set_column_expand(column, false)
    # ID列按当前字体和完整文本测宽, 避免固定像素宽度在编辑器缩放后截断数字.
    weapon_tree.set_column_clip_content(1, false)
    weapon_tree.set_column_custom_minimum_width(2, 55)
    weapon_tree.set_column_custom_minimum_width(3, 75)
    weapon_tree.add_theme_constant_override("icon_max_width", LIST_SPRITE_MAX_SIZE)
    weapon_tree.item_selected.connect(_on_tree_selected)
    split.add_child(weapon_tree)

    var right_scroll := ScrollContainer.new()
    right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    split.add_child(right_scroll)
    var details := VBoxContainer.new()
    details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    details.add_theme_constant_override("separation", 8)
    right_scroll.add_child(details)
    detail_title = Label.new()
    detail_title.text = "请选择武器"
    detail_title.add_theme_font_size_override("font_size", 18)
    details.add_child(detail_title)

    var tabs := TabContainer.new()
    tabs.custom_minimum_size.y = 520
    tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    details.add_child(tabs)
    _build_basic_tab(tabs)
    for raw_group in NUMERIC_GROUPS:
        _build_numeric_tab(tabs, raw_group as Dictionary)

    issue_label = Label.new()
    issue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    issue_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    details.add_child(issue_label)
    var yaml_title := Label.new()
    yaml_title.text = "只读运行YAML预览"
    yaml_title.add_theme_font_size_override("font_size", 16)
    details.add_child(yaml_title)
    yaml_preview = TextEdit.new()
    yaml_preview.editable = false
    yaml_preview.custom_minimum_size.y = 300
    yaml_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    details.add_child(yaml_preview)

    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    page.add_child(status_label)
    _build_dialogs()
    _set_detail_enabled(false)

func _build_basic_tab(tabs: TabContainer) -> void:
    var scroll := ScrollContainer.new()
    scroll.name = "基础"
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    tabs.add_child(scroll)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(grid)

    key_edit = _new_readonly_edit()
    _add_labeled_control(grid, "稳定键", key_edit)
    status_edit = _new_readonly_edit()
    _add_labeled_control(grid, "状态", status_edit)
    type_option = OptionButton.new()
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        type_option.add_item(MakeWeaponSchema.type_label(weapon_type))
        type_option.set_item_metadata(type_option.item_count - 1, weapon_type)
    type_option.item_selected.connect(_on_type_selected)
    _add_labeled_control(grid, "武器类型", type_option)
    id_tier_spin = _new_spin(0, 99)
    id_tier_spin.value_changed.connect(_on_id_tier_changed)
    _add_labeled_control(grid, "ID层级", id_tier_spin)
    original_id_edit = _new_readonly_edit()
    _add_labeled_control(grid, "原版ID", original_id_edit)
    modern_id_edit = LineEdit.new()
    modern_id_edit.placeholder_text = "草稿可留空"
    modern_id_edit.text_submitted.connect(_on_optional_integer_submitted.bind("modernId", modern_id_edit))
    modern_id_edit.focus_exited.connect(_commit_optional_integer.bind("modernId", modern_id_edit))
    _add_labeled_control(grid, "现代武器ID", modern_id_edit)
    frame_id_edit = LineEdit.new()
    frame_id_edit.placeholder_text = "草稿可留空"
    frame_id_edit.text_submitted.connect(_on_optional_integer_submitted.bind("frameId", frame_id_edit))
    frame_id_edit.focus_exited.connect(_commit_optional_integer.bind("frameId", frame_id_edit))
    _add_labeled_control(grid, "帧ID", frame_id_edit)
    name_edit = LineEdit.new()
    name_edit.text_changed.connect(_on_text_changed.bind("name"))
    _add_labeled_control(grid, "名称", name_edit)
    secret_name_edit = LineEdit.new()
    secret_name_edit.text_changed.connect(_on_text_changed.bind("secretName"))
    _add_labeled_control(grid, "隐藏名称", secret_name_edit)
    effect_edit = TextEdit.new()
    effect_edit.custom_minimum_size.y = 90
    effect_edit.text_changed.connect(_on_effect_changed)
    _add_labeled_control(grid, "效果说明", effect_edit)

func _build_numeric_tab(tabs: TabContainer, group: Dictionary) -> void:
    var scroll := ScrollContainer.new()
    scroll.name = str(group["title"])
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    tabs.add_child(scroll)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(grid)
    for raw_definition in group["fields"]:
        var definition := raw_definition as Array
        var field := str(definition[0])
        var minimum := 0 if field in MakeWeaponSchema.NON_NEGATIVE_FIELDS else -2_147_483_648
        var maximum := 2_147_483_647
        if field == "profession":
            maximum = 3
        elif field == "elementType":
            maximum = 4
        elif field == "elementValue":
            maximum = 10
        var spin := _new_spin(minimum, maximum)
        spin.value_changed.connect(_on_numeric_changed.bind(field))
        _numeric_controls[field] = spin
        _add_labeled_control(grid, str(definition[1]), spin)

func _build_dialogs() -> void:
    error_dialog = AcceptDialog.new()
    error_dialog.min_size = Vector2i(700, 260)
    add_child(error_dialog)
    reload_dialog = ConfirmationDialog.new()
    reload_dialog.title = "放弃未保存修改"
    reload_dialog.dialog_text = "重新加载会丢弃武器目录中尚未保存的修改. 是否继续?"
    reload_dialog.ok_button_text = "放弃并重新加载"
    reload_dialog.confirmed.connect(_reload_now)
    add_child(reload_dialog)
    delete_dialog = ConfirmationDialog.new()
    delete_dialog.title = "删除武器"
    delete_dialog.ok_button_text = "标记删除"
    delete_dialog.confirmed.connect(_delete_current)
    add_child(delete_dialog)
    id_change_dialog = ConfirmationDialog.new()
    id_change_dialog.title = "修改已发布武器ID"
    id_change_dialog.ok_button_text = "确认修改"
    id_change_dialog.confirmed.connect(_confirm_published_id_change)
    id_change_dialog.canceled.connect(_cancel_published_id_change)
    add_child(id_change_dialog)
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
    add_dialog.add_child(add_form)
    add_child(add_dialog)

func _reload_now() -> void:
    _set_status("正在加载武器目录和8类道具图集...", false)
    var new_catalog := MakeWeaponCatalogDocument.new()
    var load_error := new_catalog.load_default_file()
    if load_error != OK:
        _show_error("武器目录加载失败", new_catalog.last_error)
        _set_status("加载失败: %s" % new_catalog.last_error, true)
        return
    var new_assets := MakeWeaponAssetCatalog.new()
    var asset_error := new_assets.load_weapon_assets()
    if asset_error != OK:
        _show_error("武器资源加载失败", new_assets.last_error)
        _set_status("资源加载失败: %s" % new_assets.last_error, true)
        return
    catalog = new_catalog
    assets = new_assets
    loaded = true
    current_key = ""
    _rebuild_tree()
    _refresh_summary()
    _set_status("武器目录已加载. 保存目录与导出运行配置是两个独立操作.", false)

func _rebuild_tree() -> void:
    if not loaded:
        return
    var previous_key := current_key
    weapon_tree.clear()
    _tree_item_by_key.clear()
    var root := weapon_tree.create_item()
    var query := search_edit.text.strip_edges().to_lower()
    var selected_status := str(status_filter.get_item_metadata(status_filter.selected))
    var selected_type := str(type_filter.get_item_metadata(type_filter.selected))
    var first_item: TreeItem
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        if not selected_type.is_empty() and selected_type != weapon_type:
            continue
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
        if records.is_empty():
            continue
        records.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
            var left_id := int(left["modernId"]) if left.get("modernId") is int else 2_147_483_647
            var right_id := int(right["modernId"]) if right.get("modernId") is int else 2_147_483_647
            if left_id != right_id:
                return left_id < right_id
            var left_original := int(left["originalId"]) if left.get("originalId") is int else 2_147_483_647
            var right_original := int(right["originalId"]) if right.get("originalId") is int else 2_147_483_647
            return left_original < right_original
        )
        var group_item := weapon_tree.create_item(root)
        group_item.set_text(0, "%s (%d)" % [MakeWeaponSchema.type_label(weapon_type), records.size()])
        group_item.set_selectable(0, false)
        for record in records:
            var key := str(record["key"])
            var item := weapon_tree.create_item(group_item)
            item.set_text(0, str(record.get("name", "")) if not str(record.get("name", "")).is_empty() else "未命名武器")
            item.set_text(1, str(record["modernId"]) if record.get("modernId") is int else "待分配")
            # 禁止单元格省略, 才会把完整ID计入列的最小宽度.
            item.set_text_overrun_behavior(1, TextServer.OVERRUN_NO_TRIMMING)
            item.set_text(2, str(record["idTier"]))
            var status := str(record["status"])
            item.set_text(3, "已发布" if status == "published" else "草稿")
            item.set_custom_color(3, STATUS_COLORS[status])
            item.set_metadata(0, key)
            _refresh_tree_item_sprite(item, record)
            _tree_item_by_key[key] = item
            if first_item == null:
                first_item = item
    if _tree_item_by_key.has(previous_key):
        _select_tree_key(previous_key)
    elif first_item != null:
        _select_tree_key(str(first_item.get_metadata(0)))
    else:
        current_key = ""
        _set_detail_enabled(false)
        detail_title.text = "当前筛选没有武器"

func _refresh_tree_item_sprite(item: TreeItem, record: Dictionary) -> void:
    var frame_id = record.get("frameId")
    var texture: AtlasTexture
    if frame_id is int:
        texture = assets.get_texture(str(record["weaponType"]), int(frame_id))
    item.set_icon(0, texture)
    if texture != null:
        # 复用缓存图集帧, 不生成缩略图资源. Tree只有宽度限制, 按比例换算以同时限制高度.
        var sprite_scale := minf(
            1.0,
            float(LIST_SPRITE_MAX_SIZE) / maxf(texture.get_width(), texture.get_height())
        )
        item.set_icon_max_width(0, maxi(1, floori(texture.get_width() * sprite_scale)))
    item.set_tooltip_text(0, "%s | 原版ID: %s | 帧ID: %s" % [
        str(record["key"]),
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

func _show_record(key: String) -> void:
    var record := catalog.get_record(key)
    if record.is_empty():
        return
    current_key = key
    _building_form = true
    _set_detail_enabled(true)
    detail_title.text = "%s · %s" % [
        str(record.get("name", "未命名武器")),
        str(record["modernId"]) if record.get("modernId") is int else "待分配",
    ]
    key_edit.text = key
    status_edit.text = "已发布" if str(record["status"]) == "published" else "草稿"
    status_edit.add_theme_color_override("font_color", STATUS_COLORS[str(record["status"])])
    _select_option_metadata(type_option, str(record["weaponType"]))
    id_tier_spin.value = int(record["idTier"])
    original_id_edit.text = str(record["originalId"]) if record.get("originalId") is int else "无"
    modern_id_edit.text = str(record["modernId"]) if record.get("modernId") is int else ""
    frame_id_edit.text = str(record["frameId"]) if record.get("frameId") is int else ""
    name_edit.text = str(record["name"])
    secret_name_edit.text = str(record["secretName"])
    effect_edit.text = str(record["effectString"])
    for field in _numeric_controls.keys():
        (_numeric_controls[field] as SpinBox).value = int(record[field])
    publish_button.text = "撤回发布" if str(record["status"]) == "published" else "发布"
    _building_form = false
    _refresh_record_preview()
    _refresh_summary()

func _refresh_record_preview() -> void:
    var record := catalog.get_record(current_key)
    if record.is_empty():
        return
    var tree_item := _tree_item_by_key.get(current_key, null) as TreeItem
    if tree_item != null:
        _refresh_tree_item_sprite(tree_item, record)
    var blockers := validator.get_publish_blockers(record, assets)
    if blockers.is_empty():
        issue_label.text = "发布校验: 通过."
        issue_label.modulate = Color("#57C96B")
    else:
        issue_label.text = "发布阻止项:\n- %s" % "\n- ".join(blockers)
        issue_label.modulate = Color("#EF5B5B") if str(record["status"]) == "published" else Color("#F2C94C")
    yaml_preview.text = renderer.render_entry_preview(record)

func _on_type_selected(index: int) -> void:
    if _building_form or current_key.is_empty():
        return
    _apply_value("weaponType", str(type_option.get_item_metadata(index)), true)

func _on_id_tier_changed(value: float) -> void:
    if not _building_form and not current_key.is_empty():
        _apply_value("idTier", int(value), true)

func _on_text_changed(value: String, field: String) -> void:
    if _building_form or current_key.is_empty():
        return
    _apply_value(field, value, false)
    if field == "name":
        var item := _tree_item_by_key.get(current_key, null) as TreeItem
        if item != null:
            item.set_text(0, value if not value.is_empty() else "未命名武器")

func _on_effect_changed() -> void:
    if not _building_form and not current_key.is_empty():
        _apply_value("effectString", effect_edit.text, false)

func _on_numeric_changed(value: float, field: String) -> void:
    if not _building_form and not current_key.is_empty():
        _apply_value(field, int(value), false)

func _on_optional_integer_submitted(
    _submitted: String,
    field: String,
    edit: LineEdit
) -> void:
    _commit_optional_integer(field, edit)

func _commit_optional_integer(field: String, edit: LineEdit) -> void:
    if _building_form or current_key.is_empty():
        return
    var cleaned := edit.text.strip_edges()
    var value = null
    if not cleaned.is_empty():
        if not cleaned.is_valid_int():
            _show_error("字段格式无效", "%s必须是整数或留空." % field)
            _show_record(current_key)
            return
        value = int(cleaned)
    var record := catalog.get_record(current_key)
    var previous = record.get(field)
    if previous == value:
        return
    if (
        field == "modernId"
        and str(record.get("status", "")) == "published"
        and previous is int
    ):
        _request_published_id_change(int(previous), value)
        return
    _apply_value(field, value, field == "modernId")

func _request_published_id_change(previous_id: int, value) -> void:
    _pending_modern_id = value
    _set_status("正在扫描已发布武器ID %d的仓库引用..." % previous_id, false)
    await get_tree().process_frame
    var references := reference_scanner.scan(previous_id)
    var lines := PackedStringArray([
        "当前处于测试阶段, 本操作不会迁移旧存档或自动修改引用.",
        "原ID: %d" % previous_id,
        "新ID: %s" % (str(value) if value is int else "留空"),
        "仓库引用命中: %d处%s" % [references.size(), "(最多显示100处)" if references.size() >= 100 else ""],
    ])
    for reference in references.slice(0, 20):
        lines.append("%s:%d  %s" % [
            str((reference as Dictionary)["path"]),
            int((reference as Dictionary)["line"]),
            str((reference as Dictionary)["text"]),
        ])
    id_change_dialog.dialog_text = "\n".join(lines)
    id_change_dialog.popup_centered(Vector2i(900, 520))

func _confirm_published_id_change() -> void:
    var value = _pending_modern_id
    _pending_modern_id = null
    _apply_value("modernId", value, true)

func _cancel_published_id_change() -> void:
    _pending_modern_id = null
    if not current_key.is_empty():
        _show_record(current_key)

func _apply_value(field: String, value, rebuild_tree: bool) -> void:
    var error := catalog.set_record_value(current_key, field, value)
    if error != OK:
        _show_error("武器字段修改失败", catalog.last_error)
        _show_record(current_key)
        return
    _set_status("武器目录修改尚未保存: %s" % current_key, false)
    if rebuild_tree:
        _rebuild_tree()
    else:
        _refresh_record_preview()
        _refresh_summary()

func _toggle_publish() -> void:
    var record := catalog.get_record(current_key)
    if record.is_empty():
        return
    var status := str(record["status"])
    if status == "draft" and not validator.can_publish(record, assets):
        _show_error("发布失败", validator.last_error)
        _refresh_record_preview()
        return
    var next_status := "draft" if status == "published" else "published"
    var error := catalog.set_status(current_key, next_status)
    if error != OK:
        _show_error("状态修改失败", catalog.last_error)
        return
    _set_status("已%s%s, 尚未保存目录." % ["撤回" if next_status == "draft" else "发布", current_key], false)
    _rebuild_tree()

func _open_add_dialog() -> void:
    if not loaded:
        return
    var preferred_type := ""
    var current := catalog.get_record(current_key)
    if not current.is_empty():
        preferred_type = str(current["weaponType"])
    elif type_filter.selected > 0:
        preferred_type = str(type_filter.get_item_metadata(type_filter.selected))
    if preferred_type.is_empty():
        preferred_type = str(MakeWeaponSchema.WEAPON_TYPE_ORDER[0])
    _select_option_metadata(add_type_option, preferred_type)
    add_dialog.popup_centered()

func _add_weapon() -> void:
    var weapon_type := str(add_type_option.get_item_metadata(add_type_option.selected))
    var record := catalog.add_weapon(weapon_type)
    if record.is_empty():
        _show_error("新增武器失败", catalog.last_error)
        return
    current_key = str(record["key"])
    status_filter.select(0)
    search_edit.text = ""
    _set_status("已新增武器草稿%s, 尚未保存目录." % current_key, false)
    _rebuild_tree()

func _request_delete() -> void:
    var record := catalog.get_record(current_key)
    if record.is_empty():
        return
    delete_dialog.dialog_text = (
        "将标记删除%s(%s).\n"
        + "本次操作可在保存前通过重新加载撤销; 保存目录后将永久删除该条目."
    ) % [str(record.get("name", "未命名武器")), current_key]
    delete_dialog.popup_centered()

func _delete_current() -> void:
    var deleting_key := current_key
    var error := catalog.remove_weapon(deleting_key)
    if error != OK:
        _show_error("删除武器失败", catalog.last_error)
        return
    current_key = ""
    _set_status("已标记删除%s, 保存目录后生效." % deleting_key, false)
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
    _set_status("item.weapon.catalog.yaml已安全保存. 运行配置尚未导出.", false)
    _rebuild_tree()
    return OK

func _export_runtime() -> Error:
    if not loaded:
        return ERR_UNCONFIGURED
    _set_status("正在校验目录并导出运行武器配置...", false)
    var error := storage.export_runtime(catalog, validator, assets, renderer)
    if error != OK:
        _show_error("导出运行配置失败", storage.last_error)
        _set_status("导出失败: %s" % storage.last_error, true)
        return error
    _set_status(
        "server/config/item.weapon.yaml已安全导出. SHA-256:%s. 客户端副本未自动同步."
        % storage.last_output_sha256,
        false
    )
    return OK

func _scan_current_id() -> void:
    var record := catalog.get_record(current_key)
    if record.is_empty() or record.get("modernId") is not int:
        _show_error("无法扫描引用", "当前武器尚未设置现代ID.")
        return
    var modern_id := int(record["modernId"])
    _set_status("正在扫描武器ID %d的仓库引用..." % modern_id, false)
    await get_tree().process_frame
    var references := reference_scanner.scan(modern_id)
    var lines := PackedStringArray(["武器ID %d命中%d处引用:" % [modern_id, references.size()]])
    for reference in references.slice(0, 100):
        lines.append("%s:%d  %s" % [
            str((reference as Dictionary)["path"]),
            int((reference as Dictionary)["line"]),
            str((reference as Dictionary)["text"]),
        ])
    _show_error("武器ID引用扫描", "\n".join(lines))
    _set_status("武器ID %d引用扫描完成." % modern_id, false)

func _request_reload() -> void:
    if has_unsaved_changes():
        reload_dialog.popup_centered()
    else:
        _reload_now()

func _matches_search(record: Dictionary, query: String) -> bool:
    if query.is_empty():
        return true
    var values := [
        record.get("key", ""),
        record.get("modernId", ""),
        record.get("originalId", ""),
        record.get("frameId", ""),
        record.get("name", ""),
        record.get("secretName", ""),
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

func _select_tree_key(key: String) -> void:
    var item := _tree_item_by_key.get(key, null) as TreeItem
    if item == null:
        return
    item.select(0)
    weapon_tree.scroll_to_item(item)
    _show_record(key)

func _select_option_metadata(option: OptionButton, value: String) -> void:
    for index in range(option.item_count):
        if str(option.get_item_metadata(index)) == value:
            option.select(index)
            return

func _set_detail_enabled(enabled: bool) -> void:
    for control in [
        type_option,
        id_tier_spin,
        modern_id_edit,
        frame_id_edit,
        name_edit,
        secret_name_edit,
        effect_edit,
        publish_button,
        delete_button,
    ]:
        if control != null:
            (control as Control).set_process_mode(
                Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
            )
            if control is BaseButton:
                (control as BaseButton).disabled = not enabled
            elif control is LineEdit:
                (control as LineEdit).editable = enabled
            elif control is TextEdit:
                (control as TextEdit).editable = enabled
    if key_edit != null:
        key_edit.editable = false
    if status_edit != null:
        status_edit.editable = false
    if original_id_edit != null:
        original_id_edit.editable = false
    for spin in _numeric_controls.values():
        (spin as SpinBox).editable = enabled

func _set_status(message: String, is_error: bool) -> void:
    status_label.text = message
    status_label.modulate = Color("#EF5B5B") if is_error else Color.WHITE
    _refresh_summary()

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

func _add_labeled_control(grid: GridContainer, label_text: String, control: Control) -> void:
    grid.add_child(_new_label(label_text))
    control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_child(control)

func _new_label(text: String) -> Label:
    var label := Label.new()
    label.text = text
    return label

func _new_readonly_edit() -> LineEdit:
    var edit := LineEdit.new()
    edit.editable = false
    return edit

func _new_spin(minimum: int, maximum: int) -> SpinBox:
    var spin := SpinBox.new()
    spin.min_value = minimum
    spin.max_value = maximum
    spin.step = 1
    spin.allow_lesser = false
    spin.allow_greater = false
    return spin
