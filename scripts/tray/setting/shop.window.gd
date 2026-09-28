class_name ShopWindow
extends Window

# 开放购买商品展示已经完成load -> check -> assemble的ConfigItem数据; 敬请期待允许缺少道具详情.
# 购买请求统一交给 GTray, 仅在服务端成功响应后更新支付道具资产数量和装备背包.

const DIALOG_SIZE := Vector2i(760, 520)
# 武器和防具的商店分组 type 都按子分类连续排列, 相邻分组相差 10000.
const STORE_TYPE_STEP := 10000
const PRIMARY_CATEGORY_NAMES := ["武器", "防具", "首饰", "素材", "道具"]
const ITEM_STORE_TYPE := 3000000
const MATERIAL_STORE_TYPE := 3100000
const WEAPON_STORE_TYPE_FIRST := 3900000
const WEAPON_CATEGORY_NAMES := ["爪", "斧", "棍", "枪", "弓", "回旋镖", "投掷斧", "投掷石"]
const ARMOR_STORE_TYPE_FIRST := 3500000
const ARMOR_CATEGORY_NAMES := ["头盔", "铠甲", "盾牌", "手套", "腰带", "鞋子"]
const ATTRIBUTE_ALL := -1
const MAX_PURCHASE_QUANTITY := 30
const ITEM_COLUMN_COUNT := 2
const ITEM_ICON_MAX_SIZE := Vector2(56.0, 43.0)
const ITEM_ROW_HEIGHT := 60.0
const ITEM_ROW_SEPARATION := 4.0
const LIST_WIDTH := 440.0
const PAGER_HEIGHT := 28.0
const ATTRIBUTE_LABEL_BY_VALUE := {
	0: "无属性",
	1: "地",
	2: "水",
	3: "火",
	4: "风",
}
# 素材现代 ID 使用 310GGLL, GG 与素材目录中的基础素材标签一一对应.
const MATERIAL_TAG_LABEL_BY_CODE := {
	1: "石",
	2: "木",
	3: "骨",
	4: "牙",
	5: "皮",
	6: "爪",
	7: "贝壳",
	8: "壳",
	9: "线",
	10: "花",
	11: "黏土",
	12: "鳞",
	13: "叶",
	14: "水晶",
	15: "地",
	16: "水",
	17: "火",
	18: "风",
	19: "毒",
	20: "石化",
	21: "混乱",
	22: "酒醉",
	23: "昏睡",
	24: "回复",
	25: "复活",
}

const BACKGROUND_COLOR := Color("#282D32")
const PANEL_COLOR := Color("#343A40")
const INPUT_COLOR := Color("#3D444B")
const INPUT_HOVER_COLOR := Color("#4A535C")
const INPUT_PRESSED_COLOR := Color("#614424")
const DISABLED_COLOR := Color("#30353A")
const BORDER_COLOR := Color("#666F78")
const ACCENT_COLOR := Color("#E4A23A")
const TEXT_COLOR := Color("#F4F1EA")
const SECONDARY_TEXT_COLOR := Color("#BEC5CB")
const DISABLED_TEXT_COLOR := Color("#737B83")
const ERROR_TEXT_COLOR := Color("#E78A8A")

var character_uuid := 0
var attribute_filter := ATTRIBUTE_ALL
var material_tag_filter := ATTRIBUTE_ALL
var page_index := 0
var page_size := 1
var selected_item_id := 0 # 选中商品的商店商品 ID(商店.yaml entry id)
var purchase_quantity := 1
var current_store_type := WEAPON_STORE_TYPE_FIRST # 当前浏览的商店分组 type; 0 表示该主分类还没有商店商品(首饰未开放)

var primary_category_tabs: TabBar
var subcategory_tabs: TabBar
var all_filter_button: Button
var attribute_filter_button: MenuButton
var material_tag_buttons: Dictionary = {}
var item_list: GridContainer
var item_list_viewport: Control
var item_list_layout: VBoxContainer
var page_previous_button: Button
var page_label: Label
var page_next_button: Button
var detail_texture: TextureRect
var detail_name_label: Label
var detail_effect_label: Label
var detail_attribute_label: Label
var detail_level_label: Label
var detail_cost_label: Label
var purchase_quantity_minus_button: Button
var purchase_quantity_label: Label
var purchase_quantity_plus_button: Button
var detail_total_cost_label: Label
var purchase_button: Button
var purchase_status_label: Label

var _content_built := false
var _page_size_refresh_queued := false
var _purchase_feedback_message := ""
var _purchase_feedback_error := false

func _init() -> void:
	name = "ShopWindow"
	title = "商店"
	visible = false
	force_native = true
	transparent = false
	transparent_bg = false
	initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	size = DIALOG_SIZE
	min_size = DIALOG_SIZE
	max_size = DIALOG_SIZE
	unresizable = true
	maximize_disabled = true
	close_requested.connect(hide)

func _ready() -> void:
	_ensure_content()
	if not GTray.shop_purchase_completed.is_connected(_on_shop_purchase_completed):
		GTray.shop_purchase_completed.connect(_on_shop_purchase_completed)
	if not GTray.shop_purchase_failed.is_connected(_on_shop_purchase_failed):
		GTray.shop_purchase_failed.connect(_on_shop_purchase_failed)
	if not GTray.shop_purchase_session_reset.is_connected(_on_shop_purchase_session_reset):
		GTray.shop_purchase_session_reset.connect(_on_shop_purchase_session_reset)
	if not GTray.character_runtime_changed.is_connected(_on_character_runtime_changed):
		GTray.character_runtime_changed.connect(_on_character_runtime_changed)
	if not GTray.character_online_completed.is_connected(_on_character_runtime_changed):
		GTray.character_online_completed.connect(_on_character_runtime_changed)
	if not GTray.character_offline_completed.is_connected(_on_character_runtime_changed):
		GTray.character_offline_completed.connect(_on_character_runtime_changed)
	if not GRecord.character_changed.is_connected(_on_character_record_changed):
		GRecord.character_changed.connect(_on_character_record_changed)

func show_for_character(character_record) -> void:
	assert(character_record != null and character_record.get_base() != null, "商店缺少角色档案.")
	var base_record = character_record.get_base()
	character_uuid = int(base_record.get_uuid())
	assert(character_uuid > 0, "商店角色 UUID 非法: %d" % character_uuid)
	_ensure_content()
	# 每次打开都统一回到"武器-爪"分组, 避免保留上一次的主分类和子分类状态.
	primary_category_tabs.set_block_signals(true)
	primary_category_tabs.current_tab = 0
	primary_category_tabs.set_block_signals(false)
	_configure_subcategory_tabs(0)
	title = "商店-%s" % str(base_record.get_nick())
	_purchase_feedback_message = ""
	_purchase_feedback_error = false
	_refresh_filter_controls()
	_refresh_items()

	var screen := DisplayServer.window_get_current_screen()
	current_screen = screen
	position = _centered_position(DIALOG_SIZE, screen)
	size = DIALOG_SIZE
	min_size = DIALOG_SIZE
	max_size = DIALOG_SIZE
	mode = Window.MODE_WINDOWED
	show()
	grab_focus()
	_queue_page_size_refresh()

func _ensure_content() -> void:
	if _content_built:
		return
	_content_built = true

	var root_panel := PanelContainer.new()
	root_panel.name = "ShopRootPanel"
	root_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_panel.add_theme_stylebox_override("panel", _style_box(BACKGROUND_COLOR, BORDER_COLOR))
	add_child(root_panel)

	var root_margin := MarginContainer.new()
	root_margin.name = "ShopRootMargin"
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		root_margin.add_theme_constant_override(side, 8)
	root_panel.add_child(root_margin)

	var root_layout := VBoxContainer.new()
	root_layout.name = "ShopLayout"
	root_layout.add_theme_constant_override("separation", 8)
	root_margin.add_child(root_layout)
	root_layout.add_child(_build_primary_category_tabs())
	root_layout.add_child(_build_subcategory_tabs())
	root_layout.add_child(_build_filter_row())
	root_layout.add_child(_build_content_row())

func _build_primary_category_tabs() -> TabBar:
	primary_category_tabs = TabBar.new()
	primary_category_tabs.name = "ShopPrimaryCategoryTabs"
	primary_category_tabs.custom_minimum_size = Vector2(0.0, 30.0)
	for category_name in PRIMARY_CATEGORY_NAMES:
		primary_category_tabs.add_tab(category_name)
	primary_category_tabs.current_tab = 0
	primary_category_tabs.tab_changed.connect(_on_primary_category_changed)
	_apply_tab_theme(primary_category_tabs, 16)
	return primary_category_tabs

func _build_subcategory_tabs() -> TabBar:
	subcategory_tabs = TabBar.new()
	subcategory_tabs.name = "ShopSubcategoryTabs"
	subcategory_tabs.custom_minimum_size = Vector2(0.0, 28.0)
	subcategory_tabs.tab_changed.connect(_on_subcategory_changed)
	_apply_tab_theme(subcategory_tabs, 14)
	_configure_subcategory_tabs(0)
	return subcategory_tabs

func _build_filter_row() -> HFlowContainer:
	# 素材系数量较多, 使用流式容器按实际可用宽度自动换行; 武器和防具仍复用同一区域的属性菜单.
	var row := HFlowContainer.new()
	row.name = "ShopFilterRow"
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 4)

	all_filter_button = Button.new()
	all_filter_button.name = "ShopAllFilterButton"
	all_filter_button.text = "全部"
	all_filter_button.toggle_mode = true
	all_filter_button.focus_mode = Control.FOCUS_NONE
	all_filter_button.custom_minimum_size = Vector2(74.0, 26.0)
	_apply_button_theme(all_filter_button)
	all_filter_button.pressed.connect(_on_all_filter_pressed)
	row.add_child(all_filter_button)

	attribute_filter_button = MenuButton.new()
	attribute_filter_button.name = "ShopAttributeFilterButton"
	attribute_filter_button.text = "属性"
	attribute_filter_button.focus_mode = Control.FOCUS_NONE
	attribute_filter_button.custom_minimum_size = Vector2(112.0, 26.0)
	_apply_button_theme(attribute_filter_button)
	var attribute_popup := attribute_filter_button.get_popup()
	_apply_popup_theme(attribute_popup)
	attribute_popup.id_pressed.connect(_on_attribute_filter_selected)
	row.add_child(attribute_filter_button)

	# 按配置编码顺序一次创建全部按钮, 刷新时只显示当前确实有售商品的素材系.
	for material_tag_code in range(1, MATERIAL_TAG_LABEL_BY_CODE.size() + 1):
		var material_tag_button := Button.new()
		material_tag_button.name = "ShopMaterialTagButton%d" % material_tag_code
		material_tag_button.text = str(MATERIAL_TAG_LABEL_BY_CODE[material_tag_code])
		material_tag_button.toggle_mode = true
		material_tag_button.focus_mode = Control.FOCUS_NONE
		material_tag_button.custom_minimum_size = Vector2(48.0, 26.0)
		material_tag_button.visible = false
		_apply_button_theme(material_tag_button)
		material_tag_button.pressed.connect(_on_attribute_filter_selected.bind(material_tag_code))
		row.add_child(material_tag_button)
		material_tag_buttons[material_tag_code] = material_tag_button
	return row

func _build_content_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "ShopContentRow"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)

	var list_panel := PanelContainer.new()
	list_panel.name = "ShopListPanel"
	list_panel.custom_minimum_size = Vector2(LIST_WIDTH, 0.0)
	list_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR))
	row.add_child(list_panel)

	var list_margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		list_margin.add_theme_constant_override(side, 7)
	list_panel.add_child(list_margin)

	item_list_layout = VBoxContainer.new()
	item_list_layout.name = "ShopListLayout"
	item_list_layout.add_theme_constant_override("separation", 6)
	list_margin.add_child(item_list_layout)
	item_list_viewport = Control.new()
	item_list_viewport.name = "ShopItemListViewport"
	item_list_viewport.clip_contents = true
	item_list_viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_list_viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_list_viewport.resized.connect(_queue_page_size_refresh)
	item_list_layout.add_child(item_list_viewport)

	item_list = GridContainer.new()
	item_list.name = "ShopItemList"
	item_list.columns = ITEM_COLUMN_COUNT
	item_list.add_theme_constant_override("h_separation", int(ITEM_ROW_SEPARATION))
	item_list.add_theme_constant_override("v_separation", int(ITEM_ROW_SEPARATION))
	item_list_viewport.add_child(item_list)
	item_list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item_list_layout.add_child(_build_pager())

	var right_layout := VBoxContainer.new()
	right_layout.name = "ShopRightLayout"
	right_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_layout.add_theme_constant_override("separation", 8)
	row.add_child(right_layout)

	var detail_panel := PanelContainer.new()
	detail_panel.name = "ShopDetailPanel"
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", _style_box(PANEL_COLOR, BORDER_COLOR))
	right_layout.add_child(detail_panel)

	var detail_margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		detail_margin.add_theme_constant_override(side, 12)
	detail_panel.add_child(detail_margin)

	var display_layout := VBoxContainer.new()
	display_layout.name = "ShopDisplayLayout"
	display_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	display_layout.add_theme_constant_override("separation", 8)
	detail_margin.add_child(display_layout)

	detail_texture = TextureRect.new()
	detail_texture.name = "ShopDetailTexture"
	detail_texture.custom_minimum_size = Vector2(0.0, 64.0)
	detail_texture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_texture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	detail_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display_layout.add_child(detail_texture)

	detail_name_label = _detail_label("ShopDetailName", 18, TEXT_COLOR)
	detail_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	display_layout.add_child(detail_name_label)
	detail_effect_label = _detail_label("ShopDetailEffect", 14, TEXT_COLOR)
	display_layout.add_child(detail_effect_label)
	detail_attribute_label = _detail_label("ShopDetailAttribute", 14, SECONDARY_TEXT_COLOR)
	display_layout.add_child(detail_attribute_label)
	detail_level_label = _detail_label("ShopDetailLevel", 14, SECONDARY_TEXT_COLOR)
	display_layout.add_child(detail_level_label)
	right_layout.add_child(_build_purchase_panel())
	return row

func _build_purchase_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "ShopPurchasePanel"
	panel.add_theme_stylebox_override("panel", _style_box(INPUT_COLOR, BORDER_COLOR))

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 8)
	panel.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	margin.add_child(layout)

	detail_cost_label = _detail_label("ShopDetailCost", 14, SECONDARY_TEXT_COLOR)
	detail_cost_label.text = "单价: -"
	layout.add_child(detail_cost_label)

	var quantity_row := HBoxContainer.new()
	quantity_row.name = "ShopPurchaseQuantityRow"
	quantity_row.add_theme_constant_override("separation", 4)
	layout.add_child(quantity_row)
	var quantity_title := _detail_label("ShopPurchaseQuantityTitle", 14, SECONDARY_TEXT_COLOR)
	quantity_title.text = "数量:"
	quantity_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	quantity_title.custom_minimum_size = Vector2(42.0, 22.0)
	quantity_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	quantity_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	quantity_row.add_child(quantity_title)
	var quantity_spacer := Control.new()
	quantity_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quantity_row.add_child(quantity_spacer)
	purchase_quantity_minus_button = _pager_button("ShopPurchaseQuantityMinusButton", "-")
	purchase_quantity_minus_button.custom_minimum_size = Vector2(22.0, 22.0)
	purchase_quantity_minus_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_apply_button_theme(purchase_quantity_minus_button, 4.0, 1.0)
	purchase_quantity_minus_button.pressed.connect(_on_purchase_quantity_decreased)
	quantity_row.add_child(purchase_quantity_minus_button)
	purchase_quantity_label = _detail_label("ShopPurchaseQuantity", 14, TEXT_COLOR)
	purchase_quantity_label.text = "1"
	purchase_quantity_label.custom_minimum_size = Vector2(36.0, 22.0)
	purchase_quantity_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purchase_quantity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	purchase_quantity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	quantity_row.add_child(purchase_quantity_label)
	purchase_quantity_plus_button = _pager_button("ShopPurchaseQuantityPlusButton", "+")
	purchase_quantity_plus_button.custom_minimum_size = Vector2(22.0, 22.0)
	purchase_quantity_plus_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_apply_button_theme(purchase_quantity_plus_button, 4.0, 1.0)
	purchase_quantity_plus_button.pressed.connect(_on_purchase_quantity_increased)
	quantity_row.add_child(purchase_quantity_plus_button)

	detail_total_cost_label = _detail_label("ShopDetailTotalCost", 16, ACCENT_COLOR)
	detail_total_cost_label.text = "总价: -"
	layout.add_child(detail_total_cost_label)

	purchase_status_label = _detail_label("ShopPurchaseStatus", 12, SECONDARY_TEXT_COLOR)
	purchase_status_label.custom_minimum_size = Vector2(0.0, 18.0)
	purchase_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(purchase_status_label)

	purchase_button = Button.new()
	purchase_button.name = "ShopPurchaseButton"
	purchase_button.text = "购买"
	purchase_button.custom_minimum_size = Vector2(0.0, 34.0)
	purchase_button.focus_mode = Control.FOCUS_NONE
	_apply_button_theme(purchase_button, 8.0, 4.0)
	purchase_button.pressed.connect(_on_purchase_pressed)
	layout.add_child(purchase_button)
	return panel

func _build_pager() -> HBoxContainer:
	var pager := HBoxContainer.new()
	pager.name = "ShopPager"
	pager.custom_minimum_size = Vector2(0.0, PAGER_HEIGHT)
	pager.add_theme_constant_override("separation", 4)

	var left_spacer := Control.new()
	left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.add_child(left_spacer)
	page_previous_button = _pager_button("ShopPagePreviousButton", "<")
	page_previous_button.pressed.connect(_on_previous_page_pressed)
	pager.add_child(page_previous_button)
	page_label = Label.new()
	page_label.name = "ShopPageLabel"
	page_label.custom_minimum_size = Vector2(64.0, 26.0)
	page_label.text = "0/0"
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_text_theme(page_label)
	pager.add_child(page_label)
	page_next_button = _pager_button("ShopPageNextButton", ">")
	page_next_button.pressed.connect(_on_next_page_pressed)
	pager.add_child(page_next_button)
	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.add_child(right_spacer)
	return pager

# 武器和防具使用各自的 type 起点映射子分类; 素材直接映射单一分组, 首饰暂未开放.
func _store_type_for_subcategory(primary_category_index: int, subcategory_index: int) -> int:
	if primary_category_index == 3:
		return MATERIAL_STORE_TYPE
	if primary_category_index == 4:
		return ITEM_STORE_TYPE
	if subcategory_index < 0:
		return 0
	match primary_category_index:
		0:
			return WEAPON_STORE_TYPE_FIRST + subcategory_index * STORE_TYPE_STEP
		1:
			return ARMOR_STORE_TYPE_FIRST + subcategory_index * STORE_TYPE_STEP
		_:
			return 0

func _subcategory_names(primary_category_index: int) -> Array:
	match primary_category_index:
		0:
			return WEAPON_CATEGORY_NAMES
		1:
			return ARMOR_CATEGORY_NAMES
		_:
			return []

func _configure_subcategory_tabs(primary_category_index: int) -> void:
	var category_names := _subcategory_names(primary_category_index)
	subcategory_tabs.set_block_signals(true)
	subcategory_tabs.clear_tabs()
	for category_name in category_names:
		subcategory_tabs.add_tab(str(category_name))
	if not category_names.is_empty():
		subcategory_tabs.current_tab = 0
	subcategory_tabs.set_block_signals(false)
	subcategory_tabs.visible = not category_names.is_empty()
	current_store_type = _store_type_for_subcategory(primary_category_index, 0)

func _store_entry(store_id: int) -> ConfigStore.Entry:
	if store_id <= 0:
		return null
	return GCfgMgr.store_config.get_entry(store_id)

# 商店商品对应的道具配置条目(名称/图标/属性等展示信息), 不存在返回 null.
func _item_entry_of_store(store_id: int) -> ConfigItem.Entry:
	var store_entry := _store_entry(store_id)
	if store_entry == null:
		return null
	return GCfgMgr.item_config.get_by_id(store_entry.id)

func _refresh_filter_controls() -> void:
	var popup := attribute_filter_button.get_popup()
	popup.clear()
	if current_store_type == MATERIAL_STORE_TYPE:
		var material_tag_codes: Array[int] = []
		for store_entry in GCfgMgr.store_config.get_entries_by_type(current_store_type):
			var material_tag_code := _material_tag_code(store_entry.id)
			assert(MATERIAL_TAG_LABEL_BY_CODE.has(material_tag_code), "商店素材标签无显示名称: ID:%d tag:%d" % [store_entry.id, material_tag_code])
			if MATERIAL_TAG_LABEL_BY_CODE.has(material_tag_code) and not material_tag_codes.has(material_tag_code):
				material_tag_codes.append(material_tag_code)
		material_tag_codes.sort()
		attribute_filter_button.visible = false
		for raw_material_tag_code in material_tag_buttons:
			var material_tag_code := int(raw_material_tag_code)
			var material_tag_button := material_tag_buttons[material_tag_code] as Button
			material_tag_button.visible = material_tag_codes.has(material_tag_code)
			material_tag_button.disabled = not material_tag_button.visible or _is_purchase_pending()
		var purchase_pending := _is_purchase_pending()
		all_filter_button.disabled = material_tag_codes.is_empty() or purchase_pending
		_sync_filter_button_state()
		return
	attribute_filter_button.visible = true
	for material_tag_button in material_tag_buttons.values():
		(material_tag_button as Button).visible = false
	var attribute_values: Array[int] = []
	if current_store_type > 0:
		var attribute_value_set: Dictionary = {}
		for store_entry in GCfgMgr.store_config.get_entries_by_type(current_store_type):
			var item_entry = GCfgMgr.item_config.get_by_id(store_entry.id)
			if item_entry != null and item_entry.is_equipment():
				attribute_value_set[int(item_entry.attribute)] = true
		for raw_attribute_value in attribute_value_set.keys():
			attribute_values.append(int(raw_attribute_value))
		attribute_values.sort()
	for attribute_value in attribute_values:
		assert(ATTRIBUTE_LABEL_BY_VALUE.has(attribute_value), "商店商品属性无显示名称: %d" % attribute_value)
		popup.add_item(str(ATTRIBUTE_LABEL_BY_VALUE[attribute_value]), attribute_value)
		var item_index := popup.get_item_count() - 1
		popup.set_item_as_radio_checkable(item_index, true)
		popup.set_item_checked(item_index, attribute_filter == attribute_value)
	var purchase_pending := _is_purchase_pending()
	attribute_filter_button.disabled = attribute_values.is_empty() or purchase_pending
	all_filter_button.disabled = current_store_type <= 0 or purchase_pending
	_sync_filter_button_state()

func _sync_filter_button_state() -> void:
	var is_material_store := current_store_type == MATERIAL_STORE_TYPE
	var active_filter := material_tag_filter if is_material_store else attribute_filter
	all_filter_button.set_pressed_no_signal(active_filter == ATTRIBUTE_ALL)
	for raw_material_tag_code in material_tag_buttons:
		var material_tag_code := int(raw_material_tag_code)
		var material_tag_button := material_tag_buttons[material_tag_code] as Button
		material_tag_button.set_pressed_no_signal(is_material_store and active_filter == material_tag_code)
	attribute_filter_button.text = (
		"属性"
		if attribute_filter == ATTRIBUTE_ALL
		else "属性: %s" % str(ATTRIBUTE_LABEL_BY_VALUE[attribute_filter])
	)

func _refresh_items() -> void:
	var filtered_item_ids := _filtered_item_ids()
	var page_count := ceili(float(filtered_item_ids.size()) / float(page_size))
	var purchase_pending := _is_purchase_pending()
	page_index = 0 if page_count == 0 else clampi(page_index, 0, page_count - 1)
	page_label.text = "0/0" if page_count == 0 else "%d/%d" % [page_index + 1, page_count]
	page_previous_button.disabled = purchase_pending or page_count == 0 or page_index <= 0
	page_next_button.disabled = purchase_pending or page_count == 0 or page_index >= page_count - 1

	var page_item_ids: Array[int] = []
	if page_count > 0:
		var page_start := page_index * page_size
		var page_end := mini(page_start + page_size, filtered_item_ids.size())
		for item_index in range(page_start, page_end):
			page_item_ids.append(filtered_item_ids[item_index])
	var previous_selected_item_id := selected_item_id
	if not page_item_ids.has(selected_item_id):
		selected_item_id = page_item_ids[0] if not page_item_ids.is_empty() else 0
	if selected_item_id != previous_selected_item_id:
		purchase_quantity = 1

	for child in item_list.get_children():
		item_list.remove_child(child)
		child.queue_free()
	for item_id in page_item_ids:
		item_list.add_child(_build_item_button(item_id))
	_set_category_controls_pending(purchase_pending)
	_refresh_detail()

func _filtered_item_ids() -> Array[int]:
	var filtered_item_ids: Array[int] = []
	if current_store_type <= 0:
		return filtered_item_ids
	for store_entry in GCfgMgr.store_config.get_entries_by_type(current_store_type):
		if current_store_type == MATERIAL_STORE_TYPE and material_tag_filter != ATTRIBUTE_ALL:
			if _material_tag_code(store_entry.id) != material_tag_filter:
				continue
		elif attribute_filter != ATTRIBUTE_ALL:
			var item_entry = GCfgMgr.item_config.get_by_id(store_entry.id)
			if item_entry == null or int(item_entry.attribute) != attribute_filter:
				continue
		filtered_item_ids.append(store_entry.id)
	return filtered_item_ids

func _material_tag_code(item_id: int) -> int:
	if item_id < MATERIAL_STORE_TYPE:
		return 0
	return floori(float(item_id - MATERIAL_STORE_TYPE) / 100.0)

func _build_item_button(store_id: int) -> Button:
	var store_entry := _store_entry(store_id)
	var item_entry := _item_entry_of_store(store_id)
	assert(store_entry != null, "商店商品不存在: ID:%d" % store_id)
	var button := Button.new()
	button.name = "ShopItemButton%d" % store_id
	button.toggle_mode = true
	button.disabled = _is_purchase_pending()
	button.set_pressed_no_signal(store_id == selected_item_id)
	button.custom_minimum_size = Vector2(0.0, ITEM_ROW_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.focus_mode = Control.FOCUS_NONE
	_apply_button_theme(button, 3.0, 3.0)
	button.pressed.connect(_on_item_selected.bind(store_id))

	var content_margin := MarginContainer.new()
	content_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		content_margin.add_theme_constant_override(side, 4)
	button.add_child(content_margin)

	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_margin.add_child(content)

	var icon := TextureRect.new()
	icon.name = "ShopItemIcon"
	icon.texture = item_entry.get_texture() if item_entry != null else null
	icon.custom_minimum_size = ITEM_ICON_MAX_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)

	var information := VBoxContainer.new()
	information.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	information.alignment = BoxContainer.ALIGNMENT_CENTER
	information.add_theme_constant_override("separation", 3)
	information.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(information)

	var name_label := Label.new()
	name_label.name = "ShopItemName"
	var display_name := item_entry.get_display_name() if item_entry != null else "商品%d" % store_id
	if not store_entry.is_purchasable():
		display_name = "%s(敬请期待)" % display_name
	name_label.text = display_name
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", TEXT_COLOR)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	information.add_child(name_label)

	var price_row := HBoxContainer.new()
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	information.add_child(price_row)
	var currency_label := Label.new()
	currency_label.name = "ShopItemCurrency"
	currency_label.text = "价格"
	currency_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	currency_label.add_theme_font_size_override("font_size", 12)
	currency_label.add_theme_color_override("font_color", SECONDARY_TEXT_COLOR)
	currency_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_child(currency_label)
	var price_spacer := Control.new()
	price_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_child(price_spacer)
	var price_value_label := Label.new()
	price_value_label.name = "ShopItemCost"
	price_value_label.text = GCfgMgr.store_config.format_costs(store_entry) if store_entry.is_purchasable() else "-"
	price_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price_value_label.add_theme_font_size_override("font_size", 12)
	price_value_label.add_theme_color_override("font_color", ACCENT_COLOR)
	price_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_child(price_value_label)
	return button

func _refresh_detail() -> void:
	var store_entry := _store_entry(selected_item_id)
	var item_entry := _item_entry_of_store(selected_item_id)
	if store_entry == null:
		detail_texture.texture = null
		detail_name_label.text = "没有符合条件的商品"
		detail_effect_label.text = ""
		detail_attribute_label.text = ""
		detail_level_label.text = ""
		_refresh_purchase_panel(null)
		return
	if item_entry == null:
		detail_texture.texture = null
		detail_name_label.text = "商品%d(敬请期待)" % selected_item_id
		detail_effect_label.text = ""
		detail_attribute_label.text = ""
		detail_level_label.text = ""
		_refresh_purchase_panel(store_entry)
		return

	detail_texture.texture = item_entry.get_texture()
	var name_text := item_entry.get_display_name()
	if not store_entry.is_purchasable():
		name_text = "%s(敬请期待)" % name_text
	detail_name_label.text = name_text
	var effect_description := item_entry.get_catalog_effect_description()
	detail_effect_label.text = effect_description if not effect_description.is_empty() else "无额外说明"
	if item_entry.is_equipment():
		detail_attribute_label.text = "属性: %s" % _attribute_text(item_entry.attribute, item_entry.attribute_value)
		detail_level_label.text = "装备等级: %d" % item_entry.level
	else:
		detail_attribute_label.text = ""
		detail_level_label.text = ""
	_refresh_purchase_panel(store_entry)

func _refresh_purchase_panel(store_entry) -> void:
	var purchase_pending := _is_purchase_pending()
	if store_entry == null:
		purchase_quantity = 1
		detail_cost_label.text = "单价: -"
		purchase_quantity_label.text = "1"
		detail_total_cost_label.text = "总价: -"
		purchase_quantity_minus_button.disabled = true
		purchase_quantity_plus_button.disabled = true
		purchase_button.disabled = true
		purchase_status_label.text = ""
		return
	if not store_entry.is_purchasable():
		purchase_quantity = 1
		detail_cost_label.text = "单价: -"
		purchase_quantity_label.text = "1"
		detail_total_cost_label.text = "总价: -"
		purchase_quantity_minus_button.disabled = true
		purchase_quantity_plus_button.disabled = true
		purchase_button.disabled = true
		_set_purchase_status(_purchase_block_reason(store_entry), true)
		return
	var purchase_limit := _purchase_quantity_limit(store_entry)
	if purchase_limit > 0:
		purchase_quantity = clampi(purchase_quantity, 1, purchase_limit)
	else:
		purchase_quantity = 1
	var block_reason := _purchase_block_reason(store_entry)
	detail_cost_label.text = "单价: %s" % GCfgMgr.store_config.format_costs(store_entry)
	purchase_quantity_label.text = str(purchase_quantity)
	detail_total_cost_label.text = "总价: %s" % GCfgMgr.store_config.format_costs(store_entry, purchase_quantity)
	purchase_quantity_minus_button.disabled = purchase_pending or purchase_limit <= 0 or purchase_quantity <= 1
	purchase_quantity_plus_button.disabled = purchase_pending or purchase_limit <= 0 or purchase_quantity >= purchase_limit
	purchase_button.disabled = purchase_pending or purchase_limit <= 0 or not block_reason.is_empty()
	if purchase_pending:
		_set_purchase_status("购买请求处理中...", false)
	elif not block_reason.is_empty():
		_set_purchase_status(block_reason, true)
	else:
		_set_purchase_status(_purchase_feedback_message, _purchase_feedback_error)

# 装备逐件占格; 可堆叠素材仅在尚未持有时占一个格. 购买份数仍受支付能力和协议上限约束.
func _purchase_quantity_limit(store_entry) -> int:
	if store_entry == null or store_entry.item_count <= 0 or not store_entry.is_purchasable():
		return 0
	var character_record = _current_character_record()
	if character_record == null or character_record.get_item_bag() == null:
		return 0
	var item_bag = character_record.get_item_bag()
	var used_slot_count: int = item_bag.get_item_count_map().size() + item_bag.get_equipment_record_map().size()
	var affordable_quantity := MAX_PURCHASE_QUANTITY
	for cost in store_entry.costs:
		affordable_quantity = mini(affordable_quantity, floori(float(GRecord.get_character_item_count(character_record, cost.item_id)) / float(cost.count)))
	var item_entry := GCfgMgr.item_config.get_by_id(store_entry.id)
	if item_entry == null:
		return 0
	if item_entry.is_equipment():
		var remaining_slot_count := maxi(0, int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount) - used_slot_count)
		affordable_quantity = mini(affordable_quantity, remaining_slot_count / store_entry.item_count)
	elif GRecord.get_character_item_count(character_record, store_entry.id) == 0 and used_slot_count >= int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
		return 0
	return mini(MAX_PURCHASE_QUANTITY, affordable_quantity)

func _purchase_block_reason(store_entry) -> String:
	if store_entry == null:
		return "该商品不可购买."
	if not store_entry.is_purchasable():
		return "该商品敬请期待, 暂不可购买."
	if not GTray.is_character_online(character_uuid):
		return "角色尚未上线, 无法购买."
	if GTray.is_character_in_combat(character_uuid):
		return "角色战斗中, 无法购买."
	var character_record = _current_character_record()
	if character_record == null or character_record.get_item_bag() == null:
		return "角色背包数据不可用."
	var item_bag = character_record.get_item_bag()
	var item_entry := GCfgMgr.item_config.get_by_id(store_entry.id)
	if item_entry == null:
		return "商品道具配置不存在."
	var required_slots: int = int(store_entry.item_count) if item_entry.is_equipment() else int(GRecord.get_character_item_count(character_record, store_entry.id) == 0)
	if item_bag.get_item_count_map().size() + item_bag.get_equipment_record_map().size() + required_slots > int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
		return "角色背包空间不足."
	for cost in store_entry.costs:
		if GRecord.get_character_item_count(character_record, cost.item_id) < cost.count:
			return "%s不足." % GCfgMgr.store_config.currency_label(cost.item_id)
	return ""

func _current_character_record():
	if GRecord.account_record == null or character_uuid <= 0:
		return null
	for character_record in GRecord.account_record.get_character_record_list():
		if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) == character_uuid:
			return character_record
	return null

func _set_purchase_status(message: String, is_error: bool) -> void:
	purchase_status_label.text = message
	purchase_status_label.add_theme_color_override("font_color", ERROR_TEXT_COLOR if is_error else ACCENT_COLOR)

func _is_purchase_pending() -> bool:
	return character_uuid > 0 and GTray.is_shop_purchase_pending(character_uuid)

func _set_category_controls_pending(pending: bool) -> void:
	for tab_index in range(primary_category_tabs.tab_count):
		primary_category_tabs.set_tab_disabled(tab_index, pending)
	for tab_index in range(subcategory_tabs.tab_count):
		subcategory_tabs.set_tab_disabled(tab_index, pending)
	all_filter_button.disabled = pending or current_store_type <= 0
	attribute_filter_button.disabled = pending or attribute_filter_button.get_popup().get_item_count() == 0
	for material_tag_button in material_tag_buttons.values():
		var button := material_tag_button as Button
		button.disabled = pending or not button.visible
	for child in item_list.get_children():
		if child is Button:
			(child as Button).disabled = pending

func _attribute_text(attribute_value: int, attribute_amount: int) -> String:
	assert(ATTRIBUTE_LABEL_BY_VALUE.has(attribute_value), "商店商品属性无显示名称: %d" % attribute_value)
	var attribute_name := str(ATTRIBUTE_LABEL_BY_VALUE[attribute_value])
	if attribute_value == 0 or attribute_amount == 0:
		return attribute_name
	return "%s %d" % [attribute_name, attribute_amount]

func _on_all_filter_pressed() -> void:
	if _is_purchase_pending():
		return
	attribute_filter = ATTRIBUTE_ALL
	material_tag_filter = ATTRIBUTE_ALL
	page_index = 0
	_refresh_filter_controls()
	_refresh_items()

func _on_primary_category_changed(category_index: int) -> void:
	if _is_purchase_pending():
		return
	# 武器和防具切换时重建子分类; 素材直接展示单一分组, 首饰暂未开放.
	_configure_subcategory_tabs(category_index)
	_reset_category_state()

func _on_subcategory_changed(category_index: int) -> void:
	if _is_purchase_pending():
		return
	current_store_type = _store_type_for_subcategory(primary_category_tabs.current_tab, category_index)
	_reset_category_state()

func _reset_category_state() -> void:
	attribute_filter = ATTRIBUTE_ALL
	material_tag_filter = ATTRIBUTE_ALL
	page_index = 0
	selected_item_id = 0
	purchase_quantity = 1
	_refresh_filter_controls()
	_refresh_items()
	_queue_page_size_refresh()

func _on_attribute_filter_selected(attribute_value: int) -> void:
	if _is_purchase_pending():
		return
	if current_store_type == MATERIAL_STORE_TYPE:
		assert(MATERIAL_TAG_LABEL_BY_CODE.has(attribute_value), "商店素材标签过滤值非法: %d" % attribute_value)
		material_tag_filter = attribute_value
	else:
		assert(ATTRIBUTE_LABEL_BY_VALUE.has(attribute_value), "商店属性过滤值非法: %d" % attribute_value)
		attribute_filter = attribute_value
	page_index = 0
	_refresh_filter_controls()
	_refresh_items()

func _on_item_selected(store_id: int) -> void:
	if _is_purchase_pending():
		return
	if selected_item_id != store_id:
		purchase_quantity = 1
		_purchase_feedback_message = ""
		_purchase_feedback_error = false
	selected_item_id = store_id
	_refresh_items()

func _on_purchase_quantity_decreased() -> void:
	if _is_purchase_pending() or purchase_quantity <= 1:
		return
	_purchase_feedback_message = ""
	_purchase_feedback_error = false
	purchase_quantity -= 1
	_refresh_purchase_panel(_store_entry(selected_item_id))

func _on_purchase_quantity_increased() -> void:
	if _is_purchase_pending():
		return
	var store_entry := _store_entry(selected_item_id)
	if purchase_quantity >= _purchase_quantity_limit(store_entry):
		return
	_purchase_feedback_message = ""
	_purchase_feedback_error = false
	purchase_quantity += 1
	_refresh_purchase_panel(store_entry)

func _on_previous_page_pressed() -> void:
	if _is_purchase_pending() or page_index <= 0:
		return
	page_index -= 1
	_refresh_items()

func _on_next_page_pressed() -> void:
	if _is_purchase_pending():
		return
	var item_count := _filtered_item_ids().size()
	var page_count := ceili(float(item_count) / float(page_size))
	if page_index >= page_count - 1:
		return
	page_index += 1
	_refresh_items()

func _on_purchase_pressed() -> void:
	var store_entry := _store_entry(selected_item_id)
	if store_entry == null or _is_purchase_pending() or not _purchase_block_reason(store_entry).is_empty():
		return
	var purchase_limit := _purchase_quantity_limit(store_entry)
	if purchase_limit <= 0 or purchase_quantity > purchase_limit:
		_refresh_purchase_panel(store_entry)
		return
	_purchase_feedback_message = ""
	_purchase_feedback_error = false
	GTray.purchase_shop_item(character_uuid, selected_item_id, purchase_quantity)
	_refresh_items()

func _on_shop_purchase_completed(completed_character_uuid: int, item_id: int, item_count: int, quantity: int, cost_text: String, equipment_name_text: String) -> void:
	if completed_character_uuid != character_uuid:
		return
	purchase_quantity = 1
	var item_entry = GCfgMgr.item_config.get_by_id(item_id)
	var item_name := "装备 %d" % item_id if item_entry == null else item_entry.get_display_name()
	var purchased_text := equipment_name_text if not equipment_name_text.is_empty() else "%s x%d" % [item_name, item_count * quantity]
	_purchase_feedback_message = "购买成功: %s, 花费 %s." % [purchased_text, cost_text]
	_purchase_feedback_error = false
	_refresh_items()

func _on_shop_purchase_failed(failed_character_uuid: int, message: String) -> void:
	if failed_character_uuid > 0 and failed_character_uuid != character_uuid:
		return
	_purchase_feedback_message = message
	_purchase_feedback_error = true
	_refresh_items()

func _on_shop_purchase_session_reset() -> void:
	_purchase_feedback_message = ""
	_purchase_feedback_error = false
	if _content_built:
		_refresh_items()

func _on_character_runtime_changed(changed_character_uuid: int) -> void:
	if changed_character_uuid == character_uuid and _content_built:
		_refresh_purchase_panel(_store_entry(selected_item_id))

func _on_character_record_changed(changed_character_uuid: int) -> void:
	if changed_character_uuid == character_uuid and _content_built:
		_refresh_purchase_panel(_store_entry(selected_item_id))

func _queue_page_size_refresh() -> void:
	if _page_size_refresh_queued:
		return
	_page_size_refresh_queued = true
	call_deferred("_refresh_page_size")

func _refresh_page_size() -> void:
	_page_size_refresh_queued = false
	if item_list_viewport == null:
		return
	var available_height := item_list_viewport.size.y
	var calculated_row_count := maxi(
		1,
		floori((maxf(0.0, available_height) + ITEM_ROW_SEPARATION) / (ITEM_ROW_HEIGHT + ITEM_ROW_SEPARATION))
	)
	var calculated_page_size := calculated_row_count * ITEM_COLUMN_COUNT
	if calculated_page_size == page_size:
		return
	page_size = calculated_page_size
	_refresh_items()

func _detail_label(node_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _pager_button(node_name: String, label_text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label_text
	button.custom_minimum_size = Vector2(22.0, 22.0)
	button.focus_mode = Control.FOCUS_NONE
	_apply_button_theme(button)
	return button

func _apply_button_theme(button: BaseButton, horizontal_margin: float = 4.0, vertical_margin: float = 2.0) -> void:
	_apply_text_theme(button)
	button.add_theme_stylebox_override("normal", _style_box(INPUT_COLOR, BORDER_COLOR, horizontal_margin, vertical_margin))
	button.add_theme_stylebox_override("hover", _style_box(INPUT_HOVER_COLOR, ACCENT_COLOR, horizontal_margin, vertical_margin))
	button.add_theme_stylebox_override("pressed", _style_box(INPUT_PRESSED_COLOR, ACCENT_COLOR, horizontal_margin, vertical_margin))
	button.add_theme_stylebox_override("focus", _style_box(INPUT_COLOR, ACCENT_COLOR, horizontal_margin, vertical_margin))
	button.add_theme_stylebox_override("disabled", _style_box(DISABLED_COLOR, BORDER_COLOR, horizontal_margin, vertical_margin))

func _apply_popup_theme(popup: PopupMenu) -> void:
	popup.add_theme_font_size_override("font_size", 14)
	popup.add_theme_color_override("font_color", TEXT_COLOR)
	popup.add_theme_color_override("font_hover_color", TEXT_COLOR)
	popup.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
	popup.add_theme_stylebox_override("panel", _style_box(BACKGROUND_COLOR, BORDER_COLOR, 3.0, 2.0))
	popup.add_theme_stylebox_override("hover", _style_box(INPUT_HOVER_COLOR, ACCENT_COLOR, 3.0, 2.0))

func _apply_tab_theme(tab_bar: TabBar, font_size: int) -> void:
	tab_bar.tab_alignment = TabBar.ALIGNMENT_LEFT
	tab_bar.add_theme_constant_override("side_margin", 0)
	tab_bar.add_theme_font_size_override("font_size", font_size)
	tab_bar.add_theme_color_override("font_selected_color", TEXT_COLOR)
	tab_bar.add_theme_color_override("font_unselected_color", SECONDARY_TEXT_COLOR)
	tab_bar.add_theme_color_override("font_hovered_color", TEXT_COLOR)
	tab_bar.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)
	tab_bar.add_theme_stylebox_override("tab_selected", _style_box(INPUT_PRESSED_COLOR, ACCENT_COLOR, 8.0, 3.0))
	tab_bar.add_theme_stylebox_override("tab_unselected", _style_box(INPUT_COLOR, BORDER_COLOR, 8.0, 3.0))
	tab_bar.add_theme_stylebox_override("tab_hovered", _style_box(INPUT_HOVER_COLOR, ACCENT_COLOR, 8.0, 3.0))
	tab_bar.add_theme_stylebox_override("tab_disabled", _style_box(DISABLED_COLOR, BORDER_COLOR, 8.0, 3.0))
	tab_bar.add_theme_stylebox_override("tab_focus", StyleBoxEmpty.new())

func _apply_text_theme(control: Control) -> void:
	control.add_theme_font_size_override("font_size", 14)
	control.add_theme_color_override("font_color", TEXT_COLOR)
	control.add_theme_color_override("font_hover_color", TEXT_COLOR)
	control.add_theme_color_override("font_pressed_color", TEXT_COLOR)
	control.add_theme_color_override("font_focus_color", TEXT_COLOR)
	control.add_theme_color_override("font_disabled_color", DISABLED_TEXT_COLOR)

func _style_box(color: Color, border_color: Color, horizontal_margin: float = 0.0, vertical_margin: float = 0.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.content_margin_left = horizontal_margin
	style.content_margin_top = vertical_margin
	style.content_margin_right = horizontal_margin
	style.content_margin_bottom = vertical_margin
	style.set_corner_radius_all(3)
	return style

func _centered_position(window_size: Vector2i, screen: int) -> Vector2i:
	var screen_position := DisplayServer.screen_get_position(screen)
	var screen_size := DisplayServer.screen_get_size(screen)
	return screen_position + Vector2i(
		int((screen_size.x - window_size.x) * 0.5),
		int((screen_size.y - window_size.y) * 0.5)
	)
