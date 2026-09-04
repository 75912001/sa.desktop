class_name ShopWindow
extends Window

# 商店商品展示只读取已经完成 load -> check -> assemble 的 ConfigItem 数据.
# 购买请求统一交给 GTray, 仅在服务端成功响应后更新支付道具资产数量和装备背包.

const DIALOG_SIZE := Vector2i(760, 520)
const ITEM_GROUP_NAME := "weaponClaw"
const PRIMARY_CATEGORY_NAMES := ["武器", "防具", "首饰"]
const WEAPON_CATEGORY_NAMES := ["爪", "斧", "棍", "枪", "弓", "回旋镖", "投掷斧", "投掷石"]
const WEAPON_GROUP_NAMES := [
	"weaponClaw",
	"weaponAxe",
	"weaponStaff",
	"weaponSpear",
	"weaponBow",
	"weaponBoomerang",
	"weaponThrowingAxe",
	"weaponThrowingStone",
]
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
var page_index := 0
var page_size := 1
var selected_item_id := 0
var purchase_quantity := 1
var current_item_group_name := ITEM_GROUP_NAME

var primary_category_tabs: TabBar
var weapon_category_tabs: TabBar
var all_filter_button: Button
var attribute_filter_button: MenuButton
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
	title = "商店-%s" % str(base_record.get_nick())
	_purchase_feedback_message = ""
	_purchase_feedback_error = false
	_refresh_attribute_filter_menu()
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
	root_layout.add_child(_build_weapon_category_tabs())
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

func _build_weapon_category_tabs() -> TabBar:
	weapon_category_tabs = TabBar.new()
	weapon_category_tabs.name = "ShopWeaponCategoryTabs"
	weapon_category_tabs.custom_minimum_size = Vector2(0.0, 28.0)
	for category_name in WEAPON_CATEGORY_NAMES:
		weapon_category_tabs.add_tab(category_name)
	weapon_category_tabs.current_tab = 0
	weapon_category_tabs.tab_changed.connect(_on_weapon_category_changed)
	_apply_tab_theme(weapon_category_tabs, 14)
	return weapon_category_tabs

func _build_filter_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "ShopFilterRow"
	row.add_theme_constant_override("separation", 6)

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

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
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

func _refresh_attribute_filter_menu() -> void:
	var popup := attribute_filter_button.get_popup()
	popup.clear()
	var attribute_values: Array[int] = []
	if not current_item_group_name.is_empty():
		var attribute_value_set: Dictionary = {}
		for item_id in GCfgMgr.item_config.get_ids_by_group(current_item_group_name):
			var entry = GCfgMgr.item_config.get_by_id(item_id)
			if entry != null and int(entry.cost) > 0:
				attribute_value_set[int(entry.attribute)] = true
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
	all_filter_button.disabled = current_item_group_name.is_empty() or purchase_pending
	_sync_filter_button_state()

func _sync_filter_button_state() -> void:
	all_filter_button.set_pressed_no_signal(attribute_filter == ATTRIBUTE_ALL)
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
	if current_item_group_name.is_empty():
		return filtered_item_ids
	for item_id in GCfgMgr.item_config.get_ids_by_group(current_item_group_name):
		var entry = GCfgMgr.item_config.get_by_id(item_id)
		if entry != null and int(entry.cost) > 0 and (attribute_filter == ATTRIBUTE_ALL or entry.attribute == attribute_filter):
			filtered_item_ids.append(item_id)
	return filtered_item_ids

func _build_item_button(item_id: int) -> Button:
	var entry = GCfgMgr.item_config.get_by_id(item_id)
	assert(entry != null, "商店商品不存在: ID:%d" % item_id)
	var button := Button.new()
	button.name = "ShopItemButton%d" % item_id
	button.toggle_mode = true
	button.disabled = _is_purchase_pending()
	button.set_pressed_no_signal(item_id == selected_item_id)
	button.custom_minimum_size = Vector2(0.0, ITEM_ROW_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.focus_mode = Control.FOCUS_NONE
	_apply_button_theme(button, 3.0, 3.0)
	button.pressed.connect(_on_item_selected.bind(item_id))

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
	icon.texture = entry.get_texture()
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
	name_label.text = entry.get_display_name()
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
	currency_label.text = "石币"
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
	price_value_label.text = str(entry.cost)
	price_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price_value_label.add_theme_font_size_override("font_size", 12)
	price_value_label.add_theme_color_override("font_color", ACCENT_COLOR)
	price_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_child(price_value_label)
	return button

func _refresh_detail() -> void:
	var entry = GCfgMgr.item_config.get_by_id(selected_item_id)
	if entry == null:
		detail_texture.texture = null
		detail_name_label.text = "没有符合条件的商品"
		detail_effect_label.text = ""
		detail_attribute_label.text = ""
		detail_level_label.text = ""
		_refresh_purchase_panel(null)
		return

	detail_texture.texture = entry.get_texture()
	detail_name_label.text = entry.get_display_name()
	detail_effect_label.text = entry.effect_string if not entry.effect_string.is_empty() else "无额外说明"
	detail_attribute_label.text = "属性: %s" % _attribute_text(entry.attribute, entry.attribute_value)
	detail_level_label.text = "装备等级: %d" % entry.level
	_refresh_purchase_panel(entry)

func _refresh_purchase_panel(entry) -> void:
	var purchase_pending := _is_purchase_pending()
	if entry == null:
		purchase_quantity = 1
		detail_cost_label.text = "单价: -"
		purchase_quantity_label.text = "1"
		detail_total_cost_label.text = "总价: -"
		purchase_quantity_minus_button.disabled = true
		purchase_quantity_plus_button.disabled = true
		purchase_button.disabled = true
		purchase_status_label.text = ""
		return
	var purchase_limit := _purchase_quantity_limit(entry)
	if purchase_limit > 0:
		purchase_quantity = clampi(purchase_quantity, 1, purchase_limit)
	else:
		purchase_quantity = 1
	var block_reason := _purchase_block_reason(entry)
	detail_cost_label.text = "单价: %d 石币" % entry.cost
	purchase_quantity_label.text = str(purchase_quantity)
	detail_total_cost_label.text = "总价: %d 石币" % (entry.cost * purchase_quantity)
	purchase_quantity_minus_button.disabled = purchase_pending or purchase_limit <= 0 or purchase_quantity <= 1
	purchase_quantity_plus_button.disabled = purchase_pending or purchase_limit <= 0 or purchase_quantity >= purchase_limit
	purchase_button.disabled = purchase_pending or purchase_limit <= 0 or not block_reason.is_empty()
	if purchase_pending:
		_set_purchase_status("购买请求处理中...", false)
	elif not block_reason.is_empty():
		_set_purchase_status(block_reason, true)
	else:
		_set_purchase_status(_purchase_feedback_message, _purchase_feedback_error)

func _purchase_quantity_limit(entry) -> int:
	if entry == null or int(entry.cost) <= 0:
		return 0
	var character_record = _current_character_record()
	if character_record == null or character_record.get_item_bag() == null:
		return 0
	var item_bag = character_record.get_item_bag()
	var used_slot_count: int = item_bag.get_item_count_map().size() + item_bag.get_equipment_record_map().size()
	var remaining_slot_count := maxi(0, int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount) - used_slot_count)
	var affordable_quantity := GRecord.get_character_item_count(character_record, GPB.AssetID.AssetID_Stone) / int(entry.cost)
	return mini(MAX_PURCHASE_QUANTITY, mini(remaining_slot_count, affordable_quantity))

func _purchase_block_reason(entry) -> String:
	if entry == null or int(entry.cost) <= 0:
		return "该商品不可购买."
	if not GTray.is_character_online(character_uuid):
		return "角色尚未上线, 无法购买."
	if GTray.is_character_in_combat(character_uuid):
		return "角色战斗中, 无法购买."
	var character_record = _current_character_record()
	if character_record == null or character_record.get_item_bag() == null:
		return "角色背包数据不可用."
	var item_bag = character_record.get_item_bag()
	if item_bag.get_item_count_map().size() + item_bag.get_equipment_record_map().size() >= int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
		return "角色背包已满."
	if GRecord.get_character_item_count(character_record, GPB.AssetID.AssetID_Stone) < int(entry.cost):
		return "角色石币不足."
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
	for tab_index in range(weapon_category_tabs.tab_count):
		weapon_category_tabs.set_tab_disabled(tab_index, pending)
	all_filter_button.disabled = pending or current_item_group_name.is_empty()
	attribute_filter_button.disabled = pending or attribute_filter_button.get_popup().get_item_count() == 0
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
	page_index = 0
	_refresh_attribute_filter_menu()
	_refresh_items()

func _on_primary_category_changed(category_index: int) -> void:
	if _is_purchase_pending():
		return
	weapon_category_tabs.visible = category_index == 0
	current_item_group_name = WEAPON_GROUP_NAMES[weapon_category_tabs.current_tab] if category_index == 0 else ""
	if category_index == 2:
		current_item_group_name = "accessory"
	_reset_category_state()

func _on_weapon_category_changed(category_index: int) -> void:
	if _is_purchase_pending():
		return
	current_item_group_name = WEAPON_GROUP_NAMES[category_index]
	_reset_category_state()

func _reset_category_state() -> void:
	attribute_filter = ATTRIBUTE_ALL
	page_index = 0
	selected_item_id = 0
	purchase_quantity = 1
	_refresh_attribute_filter_menu()
	_refresh_items()
	_queue_page_size_refresh()

func _on_attribute_filter_selected(attribute_value: int) -> void:
	if _is_purchase_pending():
		return
	assert(ATTRIBUTE_LABEL_BY_VALUE.has(attribute_value), "商店属性过滤值非法: %d" % attribute_value)
	attribute_filter = attribute_value
	page_index = 0
	_refresh_attribute_filter_menu()
	_refresh_items()

func _on_item_selected(item_id: int) -> void:
	if _is_purchase_pending():
		return
	if selected_item_id != item_id:
		purchase_quantity = 1
		_purchase_feedback_message = ""
		_purchase_feedback_error = false
	selected_item_id = item_id
	_refresh_items()

func _on_purchase_quantity_decreased() -> void:
	if _is_purchase_pending() or purchase_quantity <= 1:
		return
	_purchase_feedback_message = ""
	_purchase_feedback_error = false
	purchase_quantity -= 1
	_refresh_purchase_panel(GCfgMgr.item_config.get_by_id(selected_item_id))

func _on_purchase_quantity_increased() -> void:
	if _is_purchase_pending():
		return
	var entry = GCfgMgr.item_config.get_by_id(selected_item_id)
	if purchase_quantity >= _purchase_quantity_limit(entry):
		return
	_purchase_feedback_message = ""
	_purchase_feedback_error = false
	purchase_quantity += 1
	_refresh_purchase_panel(entry)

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
	var entry = GCfgMgr.item_config.get_by_id(selected_item_id)
	if entry == null or _is_purchase_pending() or not _purchase_block_reason(entry).is_empty():
		return
	var purchase_limit := _purchase_quantity_limit(entry)
	if purchase_limit <= 0 or purchase_quantity > purchase_limit:
		_refresh_purchase_panel(entry)
		return
	_purchase_feedback_message = ""
	_purchase_feedback_error = false
	GTray.purchase_shop_item(character_uuid, selected_item_id, purchase_quantity)
	_refresh_items()

func _on_shop_purchase_completed(completed_character_uuid: int, item_id: int, quantity: int, total_cost: int, _affected_item_id: int, _affected_item_count: int) -> void:
	if completed_character_uuid != character_uuid:
		return
	purchase_quantity = 1
	var entry = GCfgMgr.item_config.get_by_id(item_id)
	var item_name := "武器 %d" % item_id if entry == null else entry.get_display_name()
	_purchase_feedback_message = "购买成功: %s x%d, 花费 %d 石币." % [item_name, quantity, total_cost]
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
		_refresh_purchase_panel(GCfgMgr.item_config.get_by_id(selected_item_id))

func _on_character_record_changed(changed_character_uuid: int) -> void:
	if changed_character_uuid == character_uuid and _content_built:
		_refresh_purchase_panel(GCfgMgr.item_config.get_by_id(selected_item_id))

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
