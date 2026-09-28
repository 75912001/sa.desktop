@tool
class_name MakePetEditor
extends Control

const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")
const PET_THEME := preload("res://addons/make_pet/make_pet_theme.gd")
const SHARED_THEME := preload("res://addons/shared/stone_editor_theme.gd")
const EXPORT_STATE := preload("res://addons/shared/stone_editor_export_state.gd")

const FILTER_ALL := 0
const FILTER_PET_UNTESTED := 1
const FILTER_SPRITE_UNTESTED := 2
const FILTER_EITHER_UNTESTED := 3
const FILTER_EITHER_FAILED := 4
const FILTER_BOTH_PASSED := 5
const VIEW_PETS := 0
const VIEW_SPRITES := 1
const DETAIL_CONFIG_TAB := 0
const DETAIL_PREVIEW_TAB := 1
const DETAIL_RAW_YAML_TAB := 2
const DETAIL_SPRITE_TAB := 3
const TREE_COLUMN_ENTRY := 0
const TREE_COLUMN_PET_STATUS := 1
const TREE_COLUMN_SPRITE_STATUS := 2
const TREE_COLUMN_COMBINED_STATUS := 3
const TREE_COLUMN_REFERENCE := 4
const SOUND_EVENT_ACTION := 0
const SOUND_EVENT_IMPACT := 1
const TEST_STATUS_COLORS := [
    Color("#F2C94C"),
    Color("#57C96B"),
    Color("#EF5B5B"),
]
const RARITY_LABELS := ["", "普通", "稀有", "史诗", "传说", "神话"]
const ELEMENT_LABEL_BY_KEY := {
    "earth": "地",
    "water": "水",
    "fire": "火",
    "wind": "风",
}
const ATTRIBUTE_LABEL_BY_KEY := {
    "poisonResist": "毒抗性",
    "paralysisResist": "麻痹抗性",
    "sleepResist": "睡眠抗性",
    "stoneResist": "石化抗性",
    "drunkResist": "酒醉抗性",
    "confusionResist": "混乱抗性",
    "critical": "暴击",
    "counter": "反击",
    "rate": "原版稀有度",
    "get": "捕获值",
    "ultimateKnockbackImmune": "终极击飞免疫",
    "inanimate": "无生物",
}
const PANEL_REFERENCE_ROWS := [
    "level1CommonAverage",
    "level1MythicAverage",
    "level140CommonAverage",
    "level140MythicAverage",
]
const PANEL_ATTRIBUTE_KEYS := ["hp", "attack", "defense", "agility"]
const PANEL_ATTRIBUTE_LABELS := ["HP", "攻击", "防御", "敏捷"]
const PREVIEW_GRID_DIRECTIONS := [
    "upleft", "up", "upright",
    "left", "", "right",
    "downleft", "down", "downright",
]
const PREVIEW_GRID_MAX_SIZE := Vector2(480.0, 330.0)
const PREVIEW_GRID_TOP_LEFT := Vector2(8.0, 8.0)

var document := MakePetEditorDocument.new()
var asset_catalog := MakePetAssetCatalog.new()
var save_transaction := MakePetSaveTransaction.new()
var loaded := false
var assets_loaded := false
var skill_entries: Dictionary = {"ids": {}, "ordered_ids": [], "entry_by_id": {}}
var growth_attribute_entries: Dictionary = {"ids": {}, "options": []}
var current_document_kind := MakePetLosslessYamlDocument.Kind.PET
var current_entry_id := 0
var current_sprite_id := 0

var save_button: Button
var sync_button: Button
var reload_button: Button
var catalog_status_select: OptionButton
var summary_label: Label
var status_label: Label
var view_tabs: TabBar
var search_edit: LineEdit
var filter_option: OptionButton
var entry_tree: Tree
var detail_tabs: TabContainer
var config_root: VBoxContainer
var pet_section: VBoxContainer
var sprite_section: VBoxContainer
var preview_player: MakePetPreviewPlayer
var preview_panel: Control
var preview_grid: GridContainer
var preview_player_by_direction: Dictionary = {}
var preview_cell_by_direction: Dictionary = {}
var direction_option: OptionButton
var action_buttons: Array[Button] = []
var current_action_index := 0
var play_button: Button
var loop_check: CheckButton
var guides_check: CheckButton
var fps_spin: SpinBox
var frame_status_label: Label
var timeline_root: HBoxContainer
var frame_id_spin: SpinBox
var action_audio_check: CheckButton
var impact_audio_check: CheckButton
var sound_event_type_option: OptionButton
var frame_sound_option: OptionButton
var set_frame_sound_button: Button
var remove_frame_sound_button: Button
var current_frame_sound_label: Label
var sound_buttons: HBoxContainer
var raw_original: CodeEdit
var raw_preview: CodeEdit
var error_dialog: AcceptDialog
var reload_dialog: ConfirmationDialog
var action_audio_player: AudioStreamPlayer
var impact_audio_player: AudioStreamPlayer

var _visible_entries: Array[Dictionary] = []
var _tree_item_by_key: Dictionary = {}
var _building_details := false
var _building_preview := false
var _ui_scale := 1.0
var _runtime_export_state_cache: Dictionary = {}

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _ui_scale = PET_THEME.apply(self)
    _build_interface()
    document.data_changed.connect(_on_document_data_changed)
    call_deferred("_initial_load")

func activate_editor() -> void:
    if not loaded:
        call_deferred("_initial_load")
    else:
        _runtime_export_state_cache.clear()
        _refresh_action_buttons()

func shutdown_editor() -> void:
    action_audio_player.stop()
    impact_audio_player.stop()
    _pause_all_preview_players()

func has_unsaved_changes() -> bool:
    return loaded and document.is_dirty()

func save_external_data() -> Error:
    return save()

func save() -> Error:
    if not loaded:
        return ERR_UNCONFIGURED
    _set_status("正在校验并保存两份宠物RAW配置...", false)
    var frame_tables = asset_catalog.pet_frame_table_by_sprite_id if assets_loaded else null
    var save_error := save_transaction.save_raw(document, frame_tables)
    if save_error != OK:
        _show_error("保存失败", save_transaction.last_error)
        _set_status("保存失败: %s" % save_transaction.last_error, true)
        return save_error
    var message := "config.raw中的pet.yaml和pet.sprite.yaml已保存. 运行配置尚未同步."
    if not save_transaction.last_warnings.is_empty():
        message += " 警告: %s" % " ".join(save_transaction.last_warnings)
    _set_status(message, false)
    _populate_entry_tree()
    _refresh_selection()
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    return OK

func sync_runtime() -> Error:
    if not loaded:
        return ERR_UNCONFIGURED
    _set_status("正在校验并同步宠物C/S运行配置...", false)
    var frame_tables = asset_catalog.pet_frame_table_by_sprite_id if assets_loaded else null
    var sync_error := save_transaction.sync_runtime(document, frame_tables)
    if sync_error != OK:
        _show_error("同步C/S失败", save_transaction.last_error)
        _set_status("同步失败: %s" % save_transaction.last_error, true)
        _runtime_export_state_cache.clear()
        _refresh_action_buttons()
        return sync_error
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    _set_status("client/server中的宠物与精灵运行配置已安全同步.", false)
    return OK

func _initial_load() -> void:
    if loaded:
        return
    _reload_now()

func _reload_now() -> void:
    loaded = false
    catalog_status_select.disabled = true
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    _set_status("正在加载宠物RAW配置...", false)
    var skill_result := MakePetValidator.load_skill_ids(
        ProjectSettings.globalize_path(MakePetSaveTransaction.DEFAULT_SKILL_PATH)
    )
    if skill_result.has("error"):
        _show_error("加载失败", str(skill_result["error"]))
        _set_status("加载失败: %s" % str(skill_result["error"]), true)
        return
    var growth_result := MakePetValidator.load_growth_attribute_ids(
        ProjectSettings.globalize_path(MakePetSaveTransaction.DEFAULT_GROWTH_ATTRIBUTE_PATH)
    )
    if growth_result.has("error"):
        _show_error("加载失败", str(growth_result["error"]))
        _set_status("加载失败: %s" % str(growth_result["error"]), true)
        return
    var load_error := document.load_default_files()
    if load_error != OK:
        _show_error("加载失败", document.last_error)
        _set_status("加载失败: %s" % document.last_error, true)
        return
    skill_entries = skill_result
    growth_attribute_entries = growth_result
    loaded = true
    save_transaction.capture_runtime_targets()
    if not assets_loaded:
        _set_status("正在扫描宠物PNG和tpsheet资源...", false)
        asset_catalog.load_pet_assets()
        asset_catalog.load_bestiary_assets()
        assets_loaded = true
    _populate_entry_tree()
    if not _visible_entries.is_empty():
        _select_entry(
            int(_visible_entries[0]["kind"]),
            int(_visible_entries[0]["id"])
        )
    catalog_status_select.select(0 if document.get_status() == "published" else 1)
    catalog_status_select.disabled = false
    _refresh_catalog_status_color()
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    _refresh_summary()
    _set_status(
        "已加载%d个宠物和%d个精灵. 修改必须先保存RAW, 再按需同步C/S." % [
            (document.get_pet_entries()["ordered_ids"] as Array).size(),
            (document.get_sprite_entries()["ordered_ids"] as Array).size(),
        ],
        false
    )

func _build_interface() -> void:
    var background := PanelContainer.new()
    background.name = "PetBackground"
    background.theme_type_variation = &"PetRootPanel"
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    background.size_flags_vertical = Control.SIZE_EXPAND_FILL
    add_child(background)

    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    root.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_theme_constant_override("separation", roundi(6 * _ui_scale))
    background.add_child(root)

    var toolbar_panel := PanelContainer.new()
    toolbar_panel.name = "PetToolbarPanel"
    toolbar_panel.theme_type_variation = &"PetToolbarPanel"
    root.add_child(toolbar_panel)
    var toolbar := HBoxContainer.new()
    toolbar.add_theme_constant_override("separation", roundi(6 * _ui_scale))
    toolbar_panel.add_child(toolbar)
    var title := Label.new()
    title.name = "EditorTitle"
    title.text = "宠物编辑器"
    title.theme_type_variation = &"PetTitleLabel"
    toolbar.add_child(title)
    catalog_status_select = OptionButton.new()
    catalog_status_select.name = "CatalogStatus"
    catalog_status_select.add_item("发布")
    catalog_status_select.set_item_metadata(0, "published")
    catalog_status_select.add_item("草稿")
    catalog_status_select.set_item_metadata(1, "draft")
    catalog_status_select.disabled = true
    catalog_status_select.item_selected.connect(_on_catalog_status_selected)
    toolbar.add_child(catalog_status_select)
    summary_label = Label.new()
    summary_label.name = "CatalogSummary"
    summary_label.theme_type_variation = &"PetSummaryLabel"
    summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    toolbar.add_child(summary_label)
    save_button = _add_button(toolbar, "RAW尚未加载", save)
    save_button.name = "SaveRawButton"
    sync_button = _add_button(toolbar, "C/S尚未加载", sync_runtime)
    sync_button.name = "SyncRuntimeButton"
    reload_button = _add_button(toolbar, "重新加载", _request_reload)
    reload_button.name = "ReloadButton"
    _refresh_action_buttons()

    var split := HSplitContainer.new()
    split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    split.split_offset = 470
    root.add_child(split)

    var browser := VBoxContainer.new()
    browser.custom_minimum_size.x = 400
    split.add_child(browser)
    view_tabs = TabBar.new()
    view_tabs.add_tab("宠物")
    view_tabs.add_tab("全部精灵")
    view_tabs.tab_changed.connect(_on_view_tab_changed)
    browser.add_child(view_tabs)
    var filter_panel := PanelContainer.new()
    filter_panel.name = "PetFilterPanel"
    filter_panel.theme_type_variation = &"PetFilterPanel"
    browser.add_child(filter_panel)
    var search_row := HBoxContainer.new()
    search_row.add_theme_constant_override("separation", roundi(6 * _ui_scale))
    filter_panel.add_child(search_row)
    search_edit = LineEdit.new()
    search_edit.placeholder_text = "搜索ID、名称或系别"
    search_edit.clear_button_enabled = true
    search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    search_edit.text_changed.connect(func(_value): _populate_entry_tree())
    search_row.add_child(search_edit)
    filter_option = OptionButton.new()
    filter_option.add_item("全部", FILTER_ALL)
    filter_option.add_item("宠物未测试", FILTER_PET_UNTESTED)
    filter_option.add_item("精灵未测试", FILTER_SPRITE_UNTESTED)
    filter_option.add_item("任一未测试", FILTER_EITHER_UNTESTED)
    filter_option.add_item("任一未通过", FILTER_EITHER_FAILED)
    filter_option.add_item("全部通过", FILTER_BOTH_PASSED)
    filter_option.item_selected.connect(func(_index): _populate_entry_tree())
    search_row.add_child(filter_option)
    entry_tree = Tree.new()
    entry_tree.columns = 5
    entry_tree.hide_root = true
    entry_tree.column_titles_visible = true
    entry_tree.set_column_title(TREE_COLUMN_ENTRY, "ID / 名称")
    entry_tree.set_column_title(TREE_COLUMN_PET_STATUS, "宠物")
    entry_tree.set_column_title(TREE_COLUMN_SPRITE_STATUS, "精灵")
    entry_tree.set_column_title(TREE_COLUMN_COMBINED_STATUS, "整体")
    entry_tree.set_column_title(TREE_COLUMN_REFERENCE, "引用")
    entry_tree.set_column_expand(TREE_COLUMN_ENTRY, true)
    for column in range(TREE_COLUMN_PET_STATUS, TREE_COLUMN_REFERENCE + 1):
        entry_tree.set_column_expand(column, false)
    entry_tree.set_column_custom_minimum_width(TREE_COLUMN_PET_STATUS, 76)
    entry_tree.set_column_custom_minimum_width(TREE_COLUMN_SPRITE_STATUS, 76)
    entry_tree.set_column_custom_minimum_width(TREE_COLUMN_COMBINED_STATUS, 68)
    entry_tree.set_column_custom_minimum_width(TREE_COLUMN_REFERENCE, 96)
    entry_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entry_tree.theme_type_variation = &"PetListTree"
    entry_tree.item_selected.connect(_on_tree_item_selected)
    entry_tree.item_edited.connect(_on_tree_item_edited)
    browser.add_child(entry_tree)

    detail_tabs = TabContainer.new()
    detail_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    detail_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    detail_tabs.tab_changed.connect(_on_detail_tab_changed)
    split.add_child(detail_tabs)
    _build_config_tab()
    _build_preview_tab()
    _build_raw_yaml_tab()
    _build_sprite_tab()

    var status_panel := PanelContainer.new()
    status_panel.name = "PetStatusPanel"
    status_panel.theme_type_variation = &"PetStatusPanel"
    root.add_child(status_panel)
    status_label = Label.new()
    status_label.theme_type_variation = &"PetStatusLabel"
    status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    status_panel.add_child(status_label)

    error_dialog = AcceptDialog.new()
    error_dialog.min_size = Vector2i(760, 420)
    add_child(error_dialog)
    reload_dialog = ConfirmationDialog.new()
    reload_dialog.title = "放弃未保存修改"
    reload_dialog.dialog_text = "重新加载会丢弃两份RAW配置的全部未保存修改. 是否继续?"
    reload_dialog.confirmed.connect(_reload_now)
    add_child(reload_dialog)
    for dialog in [error_dialog, reload_dialog]:
        dialog.theme = theme

func _build_config_tab() -> void:
    var scroll := ScrollContainer.new()
    scroll.name = "配置"
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    detail_tabs.add_child(scroll)
    config_root = VBoxContainer.new()
    config_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    config_root.add_theme_constant_override("separation", 10)
    scroll.add_child(config_root)
    pet_section = VBoxContainer.new()
    config_root.add_child(pet_section)

func _build_preview_tab() -> void:
    var root := VBoxContainer.new()
    root.name = "动画测试"
    root.add_theme_constant_override("separation", 6)
    detail_tabs.add_child(root)

    var action_row := HBoxContainer.new()
    root.add_child(action_row)
    action_row.add_child(_new_label("动作"))
    var action_group := ButtonGroup.new()
    action_buttons.clear()
    for action_index in range(MakePetValidator.ACTIONS.size()):
        var action: String = str(MakePetValidator.ACTIONS[action_index])
        var action_button := Button.new()
        action_button.name = "ActionButton_%s" % action
        action_button.text = action
        action_button.toggle_mode = true
        action_button.button_group = action_group
        action_button.button_pressed = action_index == current_action_index
        action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        action_button.pressed.connect(_on_action_button_pressed.bind(action_index))
        action_buttons.append(action_button)
        action_row.add_child(action_button)

    var selection_row := HBoxContainer.new()
    root.add_child(selection_row)
    selection_row.add_child(_new_label("编辑方向"))
    direction_option = OptionButton.new()
    for direction in MakePetValidator.DIRECTIONS:
        direction_option.add_item(direction)
    direction_option.item_selected.connect(_on_preview_direction_selected)
    selection_row.add_child(direction_option)
    play_button = _add_button(selection_row, "暂停", _toggle_playback)
    _add_button(selection_row, "上一帧", func(): _step_all_preview_frames(-1))
    _add_button(selection_row, "下一帧", func(): _step_all_preview_frames(1))
    loop_check = CheckButton.new()
    loop_check.text = "循环"
    loop_check.button_pressed = true
    loop_check.toggled.connect(_on_loop_toggled)
    selection_row.add_child(loop_check)
    guides_check = CheckButton.new()
    guides_check.text = "脚底锚点/边界"
    guides_check.button_pressed = true
    guides_check.toggled.connect(_on_guides_toggled)
    selection_row.add_child(guides_check)
    selection_row.add_child(_new_label("FPS"))
    fps_spin = SpinBox.new()
    fps_spin.min_value = 0.001
    fps_spin.max_value = 1000.0
    fps_spin.step = 0.001
    fps_spin.custom_arrow_step = 0.1
    fps_spin.value_changed.connect(_on_preview_fps_changed)
    selection_row.add_child(fps_spin)

    preview_panel = Panel.new()
    preview_panel.theme_type_variation = &"PetPreviewPanel"
    preview_panel.custom_minimum_size.y = 360
    preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    preview_panel.clip_contents = false
    preview_panel.resized.connect(_center_preview_player)
    root.add_child(preview_panel)
    preview_grid = GridContainer.new()
    preview_grid.name = "EightDirectionPreviewGrid"
    preview_grid.columns = 3
    preview_grid.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    preview_grid.add_theme_constant_override("h_separation", 4)
    preview_grid.add_theme_constant_override("v_separation", 4)
    preview_panel.add_child(preview_grid)
    preview_player_by_direction.clear()
    preview_cell_by_direction.clear()
    for direction in PREVIEW_GRID_DIRECTIONS:
        var cell := Control.new()
        cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
        cell.clip_contents = false
        cell.set_meta("direction", direction)
        preview_grid.add_child(cell)
        if direction.is_empty():
            continue
        var player := MakePetPreviewPlayer.new()
        player.enable_guides()
        player.frame_entered.connect(_on_direction_preview_frame_entered.bind(direction))
        player.playback_finished.connect(_on_direction_preview_finished.bind(direction))
        cell.add_child(player)
        preview_player_by_direction[direction] = player
        preview_cell_by_direction[direction] = cell
        cell.resized.connect(_center_direction_preview.bind(direction))
    preview_player = preview_player_by_direction.get(_current_direction()) as MakePetPreviewPlayer
    frame_status_label = Label.new()
    frame_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    frame_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    root.add_child(frame_status_label)

    var timeline_toolbar := HBoxContainer.new()
    root.add_child(timeline_toolbar)
    frame_id_spin = SpinBox.new()
    frame_id_spin.min_value = 1
    frame_id_spin.max_value = 999999999
    frame_id_spin.step = 1
    timeline_toolbar.add_child(frame_id_spin)
    _add_button(timeline_toolbar, "插入帧", _insert_frame)
    _add_button(timeline_toolbar, "删除帧", _delete_frame)
    _add_button(timeline_toolbar, "复制帧", _duplicate_frame)
    _add_button(timeline_toolbar, "左移", func(): _move_frame(-1))
    _add_button(timeline_toolbar, "右移", func(): _move_frame(1))
    _add_button(timeline_toolbar, "粘贴完整列表", _paste_frame_list)
    timeline_toolbar.add_child(VSeparator.new())
    action_audio_check = CheckButton.new()
    action_audio_check.text = "自动动作音"
    action_audio_check.tooltip_text = "默认关闭. 攻击动画进入配置帧时播放动作音."
    timeline_toolbar.add_child(action_audio_check)
    impact_audio_check = CheckButton.new()
    impact_audio_check.text = "自动命中音"
    impact_audio_check.tooltip_text = "默认关闭. 攻击动画进入配置帧时播放命中音."
    timeline_toolbar.add_child(impact_audio_check)

    var frame_sound_editor := HBoxContainer.new()
    root.add_child(frame_sound_editor)
    frame_sound_editor.add_child(_new_label("当前帧音效"))
    sound_event_type_option = OptionButton.new()
    sound_event_type_option.name = "SoundEventTypeOption"
    sound_event_type_option.add_item("动作音效", SOUND_EVENT_ACTION)
    sound_event_type_option.add_item("命中音效", SOUND_EVENT_IMPACT)
    sound_event_type_option.item_selected.connect(_on_sound_event_type_selected)
    frame_sound_editor.add_child(sound_event_type_option)
    frame_sound_option = OptionButton.new()
    frame_sound_option.name = "FrameSoundOption"
    frame_sound_option.custom_minimum_size.x = 280
    frame_sound_editor.add_child(frame_sound_option)
    set_frame_sound_button = _add_button(
        frame_sound_editor,
        "设置/替换",
        _set_current_frame_sound
    )
    set_frame_sound_button.name = "SetFrameSoundButton"
    remove_frame_sound_button = _add_button(
        frame_sound_editor,
        "移除",
        _remove_current_frame_sound
    )
    remove_frame_sound_button.name = "RemoveFrameSoundButton"
    current_frame_sound_label = _new_label("")
    frame_sound_editor.add_child(current_frame_sound_label)
    _disable_frame_sound_editor("等待攻击动画.")

    var timeline_scroll := ScrollContainer.new()
    timeline_scroll.custom_minimum_size.y = 135
    timeline_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    timeline_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    root.add_child(timeline_scroll)
    timeline_root = HBoxContainer.new()
    timeline_root.add_theme_constant_override("separation", 4)
    timeline_scroll.add_child(timeline_root)
    sound_buttons = HBoxContainer.new()
    root.add_child(sound_buttons)
    action_audio_player = AudioStreamPlayer.new()
    add_child(action_audio_player)
    impact_audio_player = AudioStreamPlayer.new()
    add_child(impact_audio_player)

func _build_raw_yaml_tab() -> void:
    var tabs := TabContainer.new()
    tabs.name = "原始YAML"
    detail_tabs.add_child(tabs)
    raw_original = _add_code_tab(tabs, "原文")
    raw_preview = _add_code_tab(tabs, "内存预览")

func _build_sprite_tab() -> void:
    var scroll := ScrollContainer.new()
    scroll.name = "精灵"
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    detail_tabs.add_child(scroll)
    sprite_section = VBoxContainer.new()
    sprite_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sprite_section.add_theme_constant_override("separation", 10)
    scroll.add_child(sprite_section)

func _add_code_tab(tabs: TabContainer, title: String) -> CodeEdit:
    var code := CodeEdit.new()
    code.name = title
    code.editable = false
    code.wrap_mode = TextEdit.LINE_WRAPPING_NONE
    code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    code.size_flags_vertical = Control.SIZE_EXPAND_FILL
    tabs.add_child(code)
    return code

func _populate_entry_tree() -> void:
    if not loaded:
        return
    var previous_kind := current_document_kind
    var previous_id := current_entry_id
    entry_tree.clear()
    _visible_entries.clear()
    _tree_item_by_key.clear()
    var root := entry_tree.create_item()
    var pet_entries := document.get_pet_entries()
    var sprite_entries := document.get_sprite_entries()
    var pet_by_id := pet_entries["entry_by_id"] as Dictionary
    var sprite_by_id := sprite_entries["entry_by_id"] as Dictionary
    var family_by_id := pet_entries["family_by_id"] as Dictionary
    var search := search_edit.text.strip_edges().to_lower()
    var filter_id := filter_option.get_selected_id()

    if view_tabs.current_tab == VIEW_PETS:
        var family_item_by_name: Dictionary = {}
        for raw_pet_id in pet_entries["ordered_ids"]:
            var pet_id := int(raw_pet_id)
            var pet := pet_by_id[pet_id] as Dictionary
            var sprite := sprite_by_id.get(int(pet.get("sprite", 0)), {}) as Dictionary
            var family := str(family_by_id.get(pet_id, ""))
            if not _matches_search(search, [str(pet_id), str(pet.get("name", "")), family, str(pet.get("sprite", ""))]):
                continue
            if not _matches_filter(filter_id, pet, sprite):
                continue
            var family_item := family_item_by_name.get(family, null) as TreeItem
            if family_item == null:
                family_item = entry_tree.create_item(root)
                family_item.set_text(0, family)
                family_item.set_selectable(0, false)
                family_item_by_name[family] = family_item
            var item := entry_tree.create_item(family_item)
            item.set_text(0, "%d  %s" % [pet_id, str(pet.get("name", ""))])
            _set_status_columns(item, pet, sprite)
            item.set_text(4, str(pet.get("sprite", "")))
            item.set_metadata(0, {"kind": MakePetLosslessYamlDocument.Kind.PET, "id": pet_id})
            _add_visible_entry(item, MakePetLosslessYamlDocument.Kind.PET, pet_id)
    else:
        var pet_by_sprite := _index_pets_by_sprite(pet_by_id)
        for raw_sprite_id in sprite_entries["ordered_ids"]:
            var sprite_id := int(raw_sprite_id)
            var sprite := sprite_by_id[sprite_id] as Dictionary
            var pet := pet_by_sprite.get(sprite_id, {}) as Dictionary
            var pet_name := str(pet.get("name", "未引用"))
            if not _matches_search(search, [str(sprite_id), pet_name, str(pet.get("id", ""))]):
                continue
            if not _matches_filter(filter_id, pet, sprite):
                continue
            var item := entry_tree.create_item(root)
            item.set_text(0, "%d  %s" % [sprite_id, pet_name])
            _set_status_columns(item, pet, sprite)
            item.set_text(4, str(pet.get("id", "-")))
            item.set_metadata(0, {"kind": MakePetLosslessYamlDocument.Kind.SPRITE, "id": sprite_id})
            _add_visible_entry(item, MakePetLosslessYamlDocument.Kind.SPRITE, sprite_id)
    if _tree_item_by_key.has(_entry_key(previous_kind, previous_id)):
        _select_entry(previous_kind, previous_id)

func _add_visible_entry(item: TreeItem, document_kind: int, entry_id: int) -> void:
    _visible_entries.append({"kind": document_kind, "id": entry_id})
    _tree_item_by_key[_entry_key(document_kind, entry_id)] = item

func _set_status_columns(item: TreeItem, pet: Dictionary, sprite: Dictionary) -> void:
    var has_pet := not pet.is_empty()
    var has_sprite := not sprite.is_empty()
    var pet_status := MakePetEditorDocument.test_status_of(pet)
    var sprite_status := MakePetEditorDocument.test_status_of(sprite)
    if has_pet:
        _set_editable_status_cell(
            item,
            TREE_COLUMN_PET_STATUS,
            pet_status,
            MakePetLosslessYamlDocument.Kind.PET,
            int(pet["id"])
        )
    else:
        _set_status_cell(item, TREE_COLUMN_PET_STATUS, pet_status, false)
    if has_sprite:
        _set_editable_status_cell(
            item,
            TREE_COLUMN_SPRITE_STATUS,
            sprite_status,
            MakePetLosslessYamlDocument.Kind.SPRITE,
            int(sprite["id"])
        )
    else:
        _set_status_cell(item, TREE_COLUMN_SPRITE_STATUS, sprite_status, false)
    _set_status_cell(
        item,
        TREE_COLUMN_COMBINED_STATUS,
        _combined_test_status(pet_status, sprite_status, has_pet, has_sprite),
        has_pet or has_sprite
    )

func _set_editable_status_cell(
    item: TreeItem,
    column: int,
    test_status: int,
    document_kind: int,
    entry_id: int
) -> void:
    item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
    item.set_text(column, ",".join(MakePetEditorDocument.TEST_STATUS_LABELS))
    item.set_range_config(
        column,
        MakePetEditorDocument.TEST_STATUS_UNTESTED,
        MakePetEditorDocument.TEST_STATUS_FAILED,
        1.0
    )
    item.set_range(column, test_status)
    item.set_editable(column, true)
    item.set_custom_color(column, _test_status_color(test_status))
    item.set_tooltip_text(column, "点击选择测试状态; 修改仅保存在内存, 需全局保存.")
    item.set_metadata(column, {"kind": document_kind, "id": entry_id})

func _set_status_cell(
    item: TreeItem,
    column: int,
    test_status: int,
    has_entry: bool
) -> void:
    if not has_entry:
        item.set_text(column, "-")
        return
    item.set_text(column, _test_status_label(test_status))
    item.set_custom_color(column, _test_status_color(test_status))

func _combined_test_status(
    pet_status: int,
    sprite_status: int,
    has_pet: bool,
    has_sprite: bool
) -> int:
    if (
        (has_pet and pet_status == MakePetEditorDocument.TEST_STATUS_FAILED)
        or (has_sprite and sprite_status == MakePetEditorDocument.TEST_STATUS_FAILED)
    ):
        return MakePetEditorDocument.TEST_STATUS_FAILED
    if (
        (not has_pet or pet_status == MakePetEditorDocument.TEST_STATUS_PASSED)
        and (not has_sprite or sprite_status == MakePetEditorDocument.TEST_STATUS_PASSED)
    ):
        return MakePetEditorDocument.TEST_STATUS_PASSED
    return MakePetEditorDocument.TEST_STATUS_UNTESTED

func _test_status_label(test_status: int) -> String:
    return str(MakePetEditorDocument.TEST_STATUS_LABELS[
        clampi(
            test_status,
            MakePetEditorDocument.TEST_STATUS_UNTESTED,
            MakePetEditorDocument.TEST_STATUS_FAILED
        )
    ])

func _test_status_color(test_status: int) -> Color:
    return TEST_STATUS_COLORS[
        clampi(
            test_status,
            MakePetEditorDocument.TEST_STATUS_UNTESTED,
            MakePetEditorDocument.TEST_STATUS_FAILED
        )
    ]

func _matches_search(search: String, values: Array) -> bool:
    if search.is_empty():
        return true
    for value in values:
        if str(value).to_lower().contains(search):
            return true
    return false

func _matches_filter(filter_id: int, pet: Dictionary, sprite: Dictionary) -> bool:
    var pet_status := MakePetEditorDocument.test_status_of(pet)
    var sprite_status := MakePetEditorDocument.test_status_of(sprite)
    match filter_id:
        FILTER_PET_UNTESTED:
            return pet_status == MakePetEditorDocument.TEST_STATUS_UNTESTED
        FILTER_SPRITE_UNTESTED:
            return sprite_status == MakePetEditorDocument.TEST_STATUS_UNTESTED
        FILTER_EITHER_UNTESTED:
            return (
                pet_status == MakePetEditorDocument.TEST_STATUS_UNTESTED
                or sprite_status == MakePetEditorDocument.TEST_STATUS_UNTESTED
            )
        FILTER_EITHER_FAILED:
            return (
                pet_status == MakePetEditorDocument.TEST_STATUS_FAILED
                or sprite_status == MakePetEditorDocument.TEST_STATUS_FAILED
            )
        FILTER_BOTH_PASSED:
            return (
                pet_status == MakePetEditorDocument.TEST_STATUS_PASSED
                and sprite_status == MakePetEditorDocument.TEST_STATUS_PASSED
            )
        _:
            return true

func _index_pets_by_sprite(pet_by_id: Dictionary) -> Dictionary:
    var result: Dictionary = {}
    for pet in pet_by_id.values():
        var pet_data := pet as Dictionary
        result[int(pet_data.get("sprite", 0))] = pet_data
    return result

func _on_tree_item_selected() -> void:
    var item := entry_tree.get_selected()
    if item == null:
        return
    var metadata = item.get_metadata(0)
    if metadata is not Dictionary:
        return
    current_document_kind = int(metadata["kind"])
    current_entry_id = int(metadata["id"])
    if current_document_kind == MakePetLosslessYamlDocument.Kind.PET:
        var pet := document.get_pet(current_entry_id)
        current_sprite_id = int(pet.get("sprite", 0))
    else:
        current_sprite_id = current_entry_id
    _refresh_selection()

func _on_tree_item_edited() -> void:
    _commit_tree_test_status(entry_tree.get_edited(), entry_tree.get_edited_column())

func _commit_tree_test_status(item: TreeItem, column: int) -> void:
    if item == null or column not in [TREE_COLUMN_PET_STATUS, TREE_COLUMN_SPRITE_STATUS]:
        return
    var metadata = item.get_metadata(column)
    if metadata is not Dictionary:
        _set_status("状态修改失败: 列表单元格缺少条目标识.", true)
        _populate_entry_tree()
        return
    var test_status := int(item.get_range(column))
    if (
        test_status < MakePetEditorDocument.TEST_STATUS_UNTESTED
        or test_status > MakePetEditorDocument.TEST_STATUS_FAILED
    ):
        _set_status("状态修改失败: 测试状态超出范围.", true)
        _populate_entry_tree()
        return
    _set_test_status(int(metadata["kind"]), int(metadata["id"]), test_status)

func _select_entry(document_kind: int, entry_id: int) -> void:
    var item = _tree_item_by_key.get(_entry_key(document_kind, entry_id)) as TreeItem
    if item == null:
        return
    item.select(0)
    entry_tree.scroll_to_item(item, true)
    current_document_kind = document_kind
    current_entry_id = entry_id
    if document_kind == MakePetLosslessYamlDocument.Kind.PET:
        current_sprite_id = int(document.get_pet(entry_id).get("sprite", 0))
    else:
        current_sprite_id = entry_id
    _refresh_selection()

func _refresh_selection() -> void:
    if not loaded or current_entry_id <= 0:
        return
    if (
        current_document_kind == MakePetLosslessYamlDocument.Kind.SPRITE
        and detail_tabs.current_tab == DETAIL_CONFIG_TAB
    ):
        detail_tabs.current_tab = DETAIL_SPRITE_TAB
    elif (
        current_document_kind == MakePetLosslessYamlDocument.Kind.PET
        and detail_tabs.current_tab == DETAIL_SPRITE_TAB
    ):
        detail_tabs.current_tab = DETAIL_CONFIG_TAB
    _building_details = true
    _clear_children(pet_section)
    _clear_children(sprite_section)
    if current_document_kind == MakePetLosslessYamlDocument.Kind.PET:
        _build_pet_section(document.get_pet(current_entry_id), current_entry_id)
    else:
        _add_section_title(pet_section, "宠物")
        var hint := Label.new()
        hint.text = "当前为全部精灵页. 未引用精灵也可以独立查阅、编辑和测试."
        pet_section.add_child(hint)
    var sprite := document.get_sprite(current_sprite_id)
    if sprite.is_empty():
        _add_section_title(sprite_section, "精灵")
        sprite_section.add_child(_new_label("引用的精灵不存在: %d" % current_sprite_id))
    else:
        _build_sprite_section(sprite, current_sprite_id)
    _building_details = false
    _update_preview_sequence()
    if detail_tabs.current_tab == DETAIL_RAW_YAML_TAB:
        _refresh_raw_yaml()

func _build_pet_section(pet: Dictionary, pet_id: int) -> void:
    _add_section_title(pet_section, "宠物 %d  %s" % [pet_id, str(pet.get("name", ""))])
    var header := HBoxContainer.new()
    pet_section.add_child(header)
    var family_name := str((document.get_pet_entries()["family_by_id"] as Dictionary).get(pet_id, ""))
    header.add_child(_new_label("系别: %s (只读)" % family_name))
    header.add_child(_new_label("精灵引用"))
    var sprite_option := OptionButton.new()
    var sprite_entries := document.get_sprite_entries()
    var selected_index := -1
    for raw_sprite_id in sprite_entries["ordered_ids"]:
        var sprite_id := int(raw_sprite_id)
        sprite_option.add_item(str(sprite_id), sprite_id)
        if sprite_id == int(pet.get("sprite", 0)):
            selected_index = sprite_option.item_count - 1
    if selected_index >= 0:
        sprite_option.select(selected_index)
    sprite_option.item_selected.connect(func(index): _change_pet_sprite(pet_id, sprite_option.get_item_id(index)))
    header.add_child(sprite_option)
    var jump_button := _add_button(
        header,
        "跳转到精灵",
        func(): _jump_to_sprite(int(pet.get("sprite", 0)))
    )
    jump_button.name = "JumpToSpriteButton"
    jump_button.tooltip_text = "切换到全部精灵并选中当前宠物引用的sprite."
    _build_dictionary_form(
        pet_section,
        MakePetLosslessYamlDocument.Kind.PET,
        pet_id,
        pet,
        [],
        {"id": true, "sprite": true, "panelReference": true, "testStatus": true}
    )

func _build_sprite_section(sprite: Dictionary, sprite_id: int) -> void:
    _add_section_title(sprite_section, "精灵 %d" % sprite_id)
    _build_dictionary_form(
        sprite_section,
        MakePetLosslessYamlDocument.Kind.SPRITE,
        sprite_id,
        sprite,
        [],
        {"id": true, "testStatus": true}
    )

func _build_dictionary_form(
    parent: VBoxContainer,
    document_kind: int,
    entry_id: int,
    data: Dictionary,
    base_path: Array[String],
    read_only_roots: Dictionary
) -> void:
    var grid := GridContainer.new()
    grid.columns = 2
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 4)
    parent.add_child(grid)
    _append_dictionary_rows(
        grid, document_kind, entry_id, data, base_path, read_only_roots
    )

func _append_dictionary_rows(
    grid: GridContainer,
    document_kind: int,
    entry_id: int,
    data: Dictionary,
    base_path: Array[String],
    read_only_roots: Dictionary
) -> void:
    for raw_key in data.keys():
        var key := str(raw_key)
        if key == "testStatus":
            continue
        var path := base_path.duplicate()
        path.append(key)
        var value = data[raw_key]
        var root_key: String = path[0]
        var read_only := read_only_roots.has(root_key)
        if document_kind == MakePetLosslessYamlDocument.Kind.PET and path.size() == 1:
            if key == "growthAttributeId":
                grid.add_child(_new_label("growthAttributeId"))
                grid.add_child(_create_growth_attribute_option(entry_id, int(value)))
                continue
            if key == "elemental" and value is Dictionary:
                grid.add_child(_new_label("elemental"))
                grid.add_child(_create_elemental_sliders(entry_id, value as Dictionary))
                continue
            if key == "panelReference" and value is Dictionary:
                grid.add_child(_new_label("panelReference"))
                grid.add_child(_create_panel_reference_table(value as Dictionary))
                continue
            if key == "skill" and value is Array:
                grid.add_child(_new_label("skill"))
                grid.add_child(_create_skill_slot_options(entry_id, value as Array))
                continue
        if value is Dictionary:
            var heading := Label.new()
            heading.text = "  ".repeat(path.size() - 1) + key
            heading.add_theme_font_size_override("font_size", 16)
            grid.add_child(heading)
            grid.add_child(HSeparator.new())
            _append_dictionary_rows(
                grid, document_kind, entry_id, value, path, read_only_roots
            )
            continue
        var label := Label.new()
        label.text = "  ".repeat(path.size() - 1) + _field_display_name(path, key)
        label.tooltip_text = "/".join(path)
        grid.add_child(label)
        grid.add_child(_make_field_control(
            document_kind, entry_id, path, value, read_only
        ))

func _make_field_control(
    document_kind: int,
    entry_id: int,
    path: Array[String],
    value,
    read_only: bool
) -> Control:
    if (
        document_kind == MakePetLosslessYamlDocument.Kind.PET
        and path.size() == 1
        and path[0] == "rarity"
        and value is int
    ):
        return _create_rarity_option(entry_id, int(value))
    if (
        document_kind == MakePetLosslessYamlDocument.Kind.PET
        and path.size() == 1
        and path[0] == "bestiary"
        and value is int
    ):
        return _create_bestiary_option(entry_id, int(value))
    if value is bool:
        var check := CheckBox.new()
        check.button_pressed = bool(value)
        check.disabled = read_only
        if not read_only:
            check.toggled.connect(func(checked): _commit_field(document_kind, entry_id, path, checked))
        return check
    var edit := LineEdit.new()
    edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    edit.text = _field_text(value)
    edit.editable = not read_only
    edit.tooltip_text = "/".join(path) + (" (只读)" if read_only else "")
    if not read_only:
        edit.text_submitted.connect(func(_text): _commit_line_edit(document_kind, entry_id, path, value, edit))
        edit.focus_exited.connect(func(): _commit_line_edit(document_kind, entry_id, path, value, edit))
    return edit

func _field_display_name(path: Array[String], key: String) -> String:
    if path.size() == 2 and path[0] == "attribute":
        var chinese_name := str(ATTRIBUTE_LABEL_BY_KEY.get(key, "未定义"))
        return "%s[%s]" % [key, chinese_name]
    return key

func _create_rarity_option(pet_id: int, selected_rarity: int) -> OptionButton:
    var option := OptionButton.new()
    option.name = "RarityOption"
    option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for rarity in range(1, RARITY_LABELS.size()):
        option.add_item("%d - %s" % [rarity, RARITY_LABELS[rarity]], rarity)
    var selected_index := option.get_item_index(selected_rarity)
    if selected_index >= 0:
        option.select(selected_index)
    option.item_selected.connect(func(index):
        _commit_field(
            MakePetLosslessYamlDocument.Kind.PET,
            pet_id,
            ["rarity"],
            option.get_item_id(index)
        )
    )
    return option

func _create_growth_attribute_option(pet_id: int, selected_id: int) -> OptionButton:
    var option := OptionButton.new()
    option.name = "GrowthAttributeOption"
    option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var selected_index := -1
    for raw_entry in growth_attribute_entries.get("options", []):
        var entry := raw_entry as Dictionary
        var growth_id := int(entry["id"])
        option.add_item("%d - %s" % [growth_id, str(entry["name"])], growth_id)
        if growth_id == selected_id:
            selected_index = option.item_count - 1
    if selected_index < 0:
        option.add_item("%d - [成长属性不存在]" % selected_id, selected_id)
        selected_index = option.item_count - 1
    option.select(selected_index)
    option.item_selected.connect(func(index):
        _commit_field(
            MakePetLosslessYamlDocument.Kind.PET,
            pet_id,
            ["growthAttributeId"],
            option.get_item_id(index)
        )
    )
    return option

func _create_bestiary_option(pet_id: int, selected_frame_id: int) -> OptionButton:
    var option := OptionButton.new()
    option.name = "BestiaryOption"
    option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    option.fit_to_longest_item = false
    var selected_index := -1
    for frame_id in asset_catalog.get_bestiary_frame_ids():
        var icon := asset_catalog.get_bestiary_icon(frame_id)
        option.add_icon_item(icon, "%d - [图]" % frame_id, frame_id)
        var item_index := option.item_count - 1
        option.get_popup().set_item_icon_max_width(item_index, 48)
        if frame_id == selected_frame_id:
            selected_index = item_index
    if selected_index < 0:
        option.add_item("%d - [图鉴帧不存在]" % selected_frame_id, selected_frame_id)
        selected_index = option.item_count - 1
    option.select(selected_index)
    option.tooltip_text = "从assets/common/宠物.图鉴选择frame ID."
    option.item_selected.connect(func(index):
        _commit_field(
            MakePetLosslessYamlDocument.Kind.PET,
            pet_id,
            ["bestiary"],
            option.get_item_id(index)
        )
    )
    return option

func _create_elemental_sliders(pet_id: int, elemental: Dictionary) -> Control:
    var grid := GridContainer.new()
    grid.name = "ElementalSliders"
    grid.columns = 3
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation", 8)
    var slider_by_key: Dictionary = {}
    for key in MakePetValidator.ELEMENT_KEYS:
        grid.add_child(_new_label("%s[%s]" % [key, ELEMENT_LABEL_BY_KEY[key]]))
        var slider := HSlider.new()
        slider.name = "ElementSlider_%s" % key
        slider.min_value = 0.0
        slider.max_value = float(MakePetValidator.ELEMENTAL_TOTAL)
        slider.step = 1.0
        slider.value = int(elemental.get(key, 0))
        slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        slider_by_key[key] = slider
        grid.add_child(slider)
        var value_label := _new_label(str(int(slider.value)))
        value_label.custom_minimum_size.x = 24
        value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        grid.add_child(value_label)
        slider.value_changed.connect(
            _on_elemental_slider_value_changed.bind(
                value_label, pet_id, slider_by_key
            )
        )
        slider.drag_ended.connect(
            _on_elemental_slider_drag_ended.bind(pet_id, slider_by_key)
        )
    return grid

func _on_elemental_slider_value_changed(
    new_value: float,
    value_label: Label,
    pet_id: int,
    slider_by_key: Dictionary
) -> void:
    value_label.text = str(int(new_value))
    if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        _commit_elemental_sliders(pet_id, slider_by_key)

func _on_elemental_slider_drag_ended(
    value_changed: bool,
    pet_id: int,
    slider_by_key: Dictionary
) -> void:
    if not value_changed:
        return
    _commit_elemental_sliders(pet_id, slider_by_key)

func _commit_elemental_sliders(pet_id: int, slider_by_key: Dictionary) -> void:
    var elemental: Dictionary = {}
    for key in MakePetValidator.ELEMENT_KEYS:
        var value := int((slider_by_key[key] as HSlider).value)
        if value > 0:
            elemental[key] = value
    _commit_field(
        MakePetLosslessYamlDocument.Kind.PET,
        pet_id,
        ["elemental"],
        elemental
    )

func _create_panel_reference_table(reference: Dictionary) -> Control:
    var root := VBoxContainer.new()
    var table := GridContainer.new()
    table.name = "PanelReferenceGrid"
    table.columns = 5
    table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    table.add_theme_constant_override("h_separation", 12)
    table.add_theme_constant_override("v_separation", 4)
    table.add_child(_new_label(""))
    for attribute_label in PANEL_ATTRIBUTE_LABELS:
        var header := _new_label(attribute_label)
        header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        header.custom_minimum_size.x = 72
        table.add_child(header)
    for row_key in PANEL_REFERENCE_ROWS:
        var row_label := _new_label(row_key)
        row_label.custom_minimum_size.x = 190
        table.add_child(row_label)
        var raw_row = reference.get(row_key, {})
        var row := raw_row as Dictionary if raw_row is Dictionary else {}
        for attribute_key in PANEL_ATTRIBUTE_KEYS:
            var value_label := _new_label(str(row.get(attribute_key, "-")))
            value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
            value_label.custom_minimum_size.x = 72
            table.add_child(value_label)
    root.add_child(table)
    var growth_row := HBoxContainer.new()
    growth_row.add_child(_new_label("growthRateMin: %s" % reference.get("growthRateMin", "-")))
    growth_row.add_child(_new_label("growthRateMax: %s" % reference.get("growthRateMax", "-")))
    root.add_child(growth_row)
    return root

func _create_skill_slot_options(pet_id: int, raw_slots: Array) -> Control:
    var grid := GridContainer.new()
    grid.name = "SkillSlotGrid"
    grid.columns = 7
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation", 4)
    var slots := raw_slots.duplicate()
    for slot_index in range(7):
        var option := OptionButton.new()
        option.name = "SkillSlotOption%d" % slot_index
        option.fit_to_longest_item = false
        option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        option.add_item("0 - 空", 0)
        var selected_skill_id := int(slots[slot_index]) if slot_index < slots.size() else 0
        var selected_index := 0 if selected_skill_id == 0 else -1
        var entry_by_id := skill_entries.get("entry_by_id", {}) as Dictionary
        for raw_skill_id in skill_entries.get("ordered_ids", []):
            var skill_id := int(raw_skill_id)
            var skill := entry_by_id.get(skill_id, {}) as Dictionary
            option.add_item(_skill_reference_label(skill_id, skill), skill_id)
            if skill_id == selected_skill_id:
                selected_index = option.item_count - 1
        if selected_index < 0:
            option.add_item("%d - 未定义" % selected_skill_id, selected_skill_id)
            selected_index = option.item_count - 1
        option.select(selected_index)
        option.tooltip_text = "槽%d: %s" % [
            slot_index + 1,
            option.get_item_text(selected_index),
        ]
        option.item_selected.connect(
            _on_skill_slot_selected.bind(pet_id, slot_index, option)
        )
        grid.add_child(option)
    return grid

func _skill_reference_label(skill_id: int, skill: Dictionary) -> String:
    return "%d - %s" % [skill_id, str(skill.get("name", ""))]

func _on_skill_slot_selected(
    selected_index: int,
    pet_id: int,
    slot_index: int,
    option: OptionButton
) -> void:
    var pet := document.get_pet(pet_id)
    var slots := (pet.get("skill", []) as Array).duplicate()
    if slots.size() != 7:
        _set_status("技能槽修改失败: skill必须包含7个槽位.", true)
        return
    slots[slot_index] = option.get_item_id(selected_index)
    _commit_field(
        MakePetLosslessYamlDocument.Kind.PET,
        pet_id,
        ["skill"],
        slots
    )

func _commit_line_edit(
    document_kind: int,
    entry_id: int,
    path: Array[String],
    original_value,
    edit: LineEdit
) -> void:
    if not is_instance_valid(edit):
        return
    var parsed := _parse_field_text(edit.text, original_value)
    if parsed.has("error"):
        _set_status("字段%s输入非法: %s" % ["/".join(path), str(parsed["error"])], true)
        edit.text = _field_text(original_value)
        return
    _commit_field(document_kind, entry_id, path, parsed["value"])

func _parse_field_text(text: String, original_value) -> Dictionary:
    if original_value is int:
        var trimmed := text.strip_edges()
        if not trimmed.is_valid_int():
            return {"error": "必须是整数."}
        return {"value": int(trimmed)}
    if original_value is float:
        var trimmed := text.strip_edges()
        if not trimmed.is_valid_float() or not is_finite(float(trimmed)):
            return {"error": "必须是有限数值."}
        return {"value": float(trimmed)}
    if original_value is Array:
        return _parse_int_array(text)
    return {"value": text}

func _parse_int_array(text: String) -> Dictionary:
    var trimmed := text.strip_edges().trim_prefix("[").trim_suffix("]").strip_edges()
    var result: Array = []
    if trimmed.is_empty():
        return {"value": result}
    for part in trimmed.split(",", true):
        var value := str(part).strip_edges()
        if not value.is_valid_int():
            return {"error": "数组只能包含逗号分隔的整数."}
        result.append(int(value))
    return {"value": result}

func _field_text(value) -> String:
    if value is Array:
        var values: Array[String] = []
        for item in value:
            values.append(str(item))
        return ",".join(values)
    return str(value)

func _commit_field(
    document_kind: int,
    entry_id: int,
    path: Array[String],
    value
) -> void:
    if _building_details:
        return
    var edit_error := document.apply_pet_edit(entry_id, path, value) \
        if document_kind == MakePetLosslessYamlDocument.Kind.PET \
        else document.apply_sprite_edit(entry_id, path, value)
    if edit_error != OK:
        _set_status("编辑失败: %s" % document.last_error, true)
        return
    _set_status("已修改%s, 尚未保存." % "/".join(path), false)

func _set_test_status(document_kind: int, entry_id: int, test_status: int) -> void:
    if _building_details:
        return
    var edit_error := document.set_test_status(document_kind, entry_id, test_status)
    if edit_error != OK:
        _set_status("状态修改失败: %s" % document.last_error, true)
        return
    _set_status(
        "测试状态已改为%s, 仅保存在内存中." % _test_status_label(test_status),
        false
    )

func _change_pet_sprite(pet_id: int, sprite_id: int) -> void:
    if _building_details:
        return
    if document.apply_pet_edit(pet_id, ["sprite"], sprite_id) != OK:
        _set_status("精灵引用修改失败: %s" % document.last_error, true)
        return
    current_sprite_id = sprite_id

func _jump_to_sprite(sprite_id: int) -> void:
    if document.get_sprite(sprite_id).is_empty():
        _set_status("无法跳转, 精灵不存在: %d" % sprite_id, true)
        return
    view_tabs.current_tab = VIEW_SPRITES
    var entry_key := _entry_key(MakePetLosslessYamlDocument.Kind.SPRITE, sprite_id)
    if not _tree_item_by_key.has(entry_key):
        search_edit.text = ""
        filter_option.select(FILTER_ALL)
        _populate_entry_tree()
    if not _tree_item_by_key.has(entry_key):
        _set_status("无法在全部精灵列表中定位: %d" % sprite_id, true)
        return
    _select_entry(MakePetLosslessYamlDocument.Kind.SPRITE, sprite_id)
    _set_status("已跳转到精灵 %d." % sprite_id, false)

func _on_document_data_changed(_document_kind: int, _entry_id: int) -> void:
    _populate_entry_tree()
    call_deferred("_refresh_selection")
    _runtime_export_state_cache.clear()
    _refresh_catalog_status_color()
    _refresh_summary()
    _refresh_action_buttons()

func _on_catalog_status_selected(index: int) -> void:
    if not loaded:
        return
    var status := str(catalog_status_select.get_item_metadata(index))
    if document.set_status(status) != OK:
        _show_error("状态修改失败", document.last_error)
        return
    _refresh_catalog_status_color()
    _set_status("宠物目录状态已改为%s, 尚未保存RAW." % catalog_status_select.get_item_text(index), false)

func _refresh_catalog_status_color() -> void:
    if catalog_status_select == null:
        return
    catalog_status_select.add_theme_color_override(
        "font_color", PET_THEME.status_color(self, document.get_status())
    )

func _refresh_summary() -> void:
    if summary_label == null:
        return
    if not loaded:
        summary_label.text = "尚未加载"
        return
    summary_label.text = "%d个宠物 · %d个精灵%s" % [
        (document.get_pet_entries()["ordered_ids"] as Array).size(),
        (document.get_sprite_entries()["ordered_ids"] as Array).size(),
        " · 有未保存修改" if document.is_dirty() else "",
    ]

func _refresh_action_buttons() -> void:
    if save_button == null or sync_button == null:
        return
    var save_paths := _raw_path_details()
    var sync_paths := _runtime_path_details()
    if not loaded:
        SHARED_THEME.apply_action_button(save_button, "RAW尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "宠物RAW尚未加载\n" + save_paths)
        SHARED_THEME.apply_action_button(sync_button, "C/S尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "宠物RAW尚未加载\n" + sync_paths)
    elif document.is_dirty():
        SHARED_THEME.apply_action_button(save_button, "保存RAW *", SHARED_THEME.ACTION_NEEDS, false, "存在未保存修改, 点击写入:\n" + save_paths)
        SHARED_THEME.apply_action_button(sync_button, "请先保存RAW", SHARED_THEME.ACTION_BLOCKED, true, "必须先保存RAW再同步C/S:\n" + sync_paths)
    else:
        SHARED_THEME.apply_action_button(save_button, "RAW已保存", SHARED_THEME.ACTION_COMPLETE, true, "当前没有需要保存的RAW修改:\n" + save_paths)
        if _runtime_export_state_cache.is_empty():
            _runtime_export_state_cache = _inspect_runtime_export_state()
        match str(_runtime_export_state_cache.get("state", SHARED_THEME.ACTION_ERROR)):
            SHARED_THEME.ACTION_COMPLETE:
                SHARED_THEME.apply_action_button(sync_button, "C/S已同步", SHARED_THEME.ACTION_COMPLETE, true, "RAW生成的数据与C/S运行配置一致:\n" + sync_paths)
            SHARED_THEME.ACTION_NEEDS:
                var count := int((_runtime_export_state_cache.get("paths", []) as Array).size())
                SHARED_THEME.apply_action_button(sync_button, "同步C/S *", SHARED_THEME.ACTION_NEEDS, false, "发现%d个运行配置不一致, 点击同步:\n%s" % [count, sync_paths])
            _:
                SHARED_THEME.apply_action_button(sync_button, "C/S校验失败", SHARED_THEME.ACTION_ERROR, false, "%s\n%s" % [str(_runtime_export_state_cache.get("message", "运行配置状态检查失败")), sync_paths])
    reload_button.tooltip_text = "重新加载RAW:\n" + save_paths

func _inspect_runtime_export_state() -> Dictionary:
    if not loaded or document.is_dirty():
        return EXPORT_STATE.blocked()
    if document.has_external_change():
        return EXPORT_STATE.invalid("宠物RAW已被外部修改, 请重新加载后再操作.")
    var validation := MakePetValidator.new().validate(
        document,
        asset_catalog.pet_frame_table_by_sprite_id if assets_loaded else null,
        skill_entries.get("ids", {}),
        growth_attribute_entries.get("ids", {})
    )
    var errors := validation.get("errors", []) as Array[String]
    if not errors.is_empty():
        return EXPORT_STATE.invalid("\n".join(errors))
    var outputs := save_transaction.render_runtime_outputs(document)
    if outputs.has("error"):
        return EXPORT_STATE.invalid(str(outputs["error"]))
    var typed_outputs: Array[Dictionary] = []
    typed_outputs.assign(outputs["outputs"])
    return EXPORT_STATE.inspect_yaml_outputs(typed_outputs)

func _raw_path_details() -> String:
    return "• %s\n• %s" % [
        ProjectSettings.globalize_path(MakePetEditorDocument.DEFAULT_PET_PATH).simplify_path(),
        ProjectSettings.globalize_path(MakePetEditorDocument.DEFAULT_SPRITE_PATH).simplify_path(),
    ]

func _runtime_path_details() -> String:
    var paths: Array[String] = []
    for path in save_transaction.runtime_paths():
        paths.append(ProjectSettings.globalize_path(path).simplify_path())
    return "C:\n• %s\n• %s\nS:\n• %s\n• %s" % paths

func _current_direction() -> String:
    if direction_option == null or direction_option.item_count == 0:
        return MakePetValidator.DIRECTIONS[0]
    return direction_option.get_item_text(direction_option.selected)

func _current_action() -> String:
    return MakePetValidator.ACTIONS[
        clampi(current_action_index, 0, MakePetValidator.ACTIONS.size() - 1)
    ]

func _on_action_button_pressed(action_index: int) -> void:
    _select_action(action_index)

func _select_action(action_index: int) -> void:
    current_action_index = posmod(action_index, MakePetValidator.ACTIONS.size())
    for index in range(action_buttons.size()):
        action_buttons[index].set_pressed_no_signal(index == current_action_index)
    _update_preview_sequence()

func _step_action(delta: int) -> void:
    _select_action(current_action_index + delta)

func _on_preview_direction_selected(_index: int) -> void:
    preview_player = preview_player_by_direction.get(_current_direction()) as MakePetPreviewPlayer
    _update_preview_sequence()

func _on_direction_preview_frame_entered(
    frame_number: int,
    frame_id: int,
    direction: String
) -> void:
    if direction == _current_direction():
        _on_preview_frame_entered(frame_number, frame_id)

func _on_direction_preview_finished(direction: String) -> void:
    if direction == _current_direction():
        play_button.text = "播放"

func _pause_all_preview_players() -> void:
    for raw_player in preview_player_by_direction.values():
        (raw_player as MakePetPreviewPlayer).pause()

func _start_all_preview_players() -> void:
    for raw_player in preview_player_by_direction.values():
        (raw_player as MakePetPreviewPlayer).start()

func _step_all_preview_frames(delta: int) -> void:
    for direction in MakePetValidator.DIRECTIONS:
        var player := preview_player_by_direction.get(direction) as MakePetPreviewPlayer
        if player != null:
            player.step_frame(delta)
    play_button.text = "播放"

func _set_all_preview_loop(value: bool) -> void:
    for raw_player in preview_player_by_direction.values():
        var player := raw_player as MakePetPreviewPlayer
        if value:
            player.enable_loop()
        else:
            player.disable_loop()

func _set_all_preview_guides(value: bool) -> void:
    for raw_player in preview_player_by_direction.values():
        var player := raw_player as MakePetPreviewPlayer
        if value:
            player.enable_guides()
        else:
            player.disable_guides()

func _update_preview_sequence() -> void:
    if not loaded or preview_player_by_direction.is_empty() or current_sprite_id <= 0:
        return
    preview_player = preview_player_by_direction.get(_current_direction()) as MakePetPreviewPlayer
    var sprite := document.get_sprite(current_sprite_id)
    if sprite.is_empty() or not assets_loaded:
        _pause_all_preview_players()
        _disable_frame_sound_editor("精灵配置或资源不可用.")
        frame_status_label.text = "精灵配置或资源不可用."
        return
    var action := _current_action()
    var frame_table := asset_catalog.get_pet_frame_table(current_sprite_id)
    if frame_table == null:
        _pause_all_preview_players()
        _disable_frame_sound_editor("当前精灵资源不可用.")
        frame_status_label.text = "找不到sprite %d的PNG或tpsheet." % current_sprite_id
        return
    var fps_data := sprite.get("framesPerSecondByAction", {}) as Dictionary
    var fps := float(fps_data.get(action, 1.0))
    _building_preview = true
    fps_spin.value = fps
    _building_preview = false
    var missing_directions: Array[String] = []
    for direction in MakePetValidator.DIRECTIONS:
        var player := preview_player_by_direction.get(direction) as MakePetPreviewPlayer
        var direction_data = sprite.get(direction)
        if (
            player == null
            or direction_data is not Dictionary
            or (direction_data as Dictionary).get(action) is not Array
        ):
            if player != null:
                player.pause()
            missing_directions.append(direction)
            continue
        var direction_frame_ids: Array[int] = []
        direction_frame_ids.assign((direction_data as Dictionary)[action])
        player.play(
            frame_table.get_atlas(),
            frame_table.frame_by_id,
            direction_frame_ids,
            fps,
            loop_check.button_pressed
        )
    _set_all_preview_guides(guides_check.button_pressed)
    var active_direction := _current_direction()
    var active_direction_data = sprite.get(active_direction)
    if (
        active_direction_data is not Dictionary
        or (active_direction_data as Dictionary).get(action) is not Array
    ):
        _disable_frame_sound_editor("当前编辑方向动作缺少帧列表.")
        frame_status_label.text = "当前编辑方向动作缺少帧列表."
        return
    var active_frame_ids: Array[int] = []
    active_frame_ids.assign((active_direction_data as Dictionary)[action])
    play_button.text = "暂停"
    _center_preview_player()
    _rebuild_timeline(frame_table, active_frame_ids, sprite, action)
    _rebuild_sound_buttons(sprite)
    _rebuild_frame_sound_editor(sprite, action)
    if not missing_directions.is_empty():
        frame_status_label.text = "以下方向缺少%s动作: %s" % [
            action,
            ",".join(missing_directions),
        ]

func _rebuild_timeline(
    frame_table: AssetsConfig.FrameTable,
    frame_ids: Array[int],
    sprite: Dictionary,
    action: String
) -> void:
    _clear_children(timeline_root)
    var action_frames := sprite.get(action + "ActionSoundFrameNumberList", []) as Array
    var action_ids := sprite.get(action + "ActionSoundIdList", []) as Array
    var impact_frames: Array = sprite.get("attackImpactFrameNumberList", []) if action == "attack" else []
    var impact_ids: Array = sprite.get("attackImpactSoundIdList", []) if action == "attack" else []
    for index in range(frame_ids.size()):
        var frame_id := frame_ids[index]
        var frame := frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame
        var button := Button.new()
        button.custom_minimum_size = Vector2(96, 116)
        button.toggle_mode = true
        button.button_pressed = index == preview_player.frame_index
        button.text = "%d\n%d" % [index + 1, frame_id]
        if action in ["attack", "walk"]:
            var action_event_index := action_frames.find(index + 1)
            var impact_event_index := impact_frames.find(index + 1)
            if action_event_index >= 0:
                button.text += "\n动作音:%d" % int(action_ids[action_event_index])
            if impact_event_index >= 0:
                button.text += "\n命中音:%d" % int(impact_ids[impact_event_index])
        if frame != null:
            var texture := AtlasTexture.new()
            texture.atlas = frame_table.get_atlas()
            texture.region = frame.region
            button.icon = texture
            button.expand_icon = true
        button.pressed.connect(func(): _select_preview_frame(index))
        timeline_root.add_child(button)

func _rebuild_sound_buttons(sprite: Dictionary) -> void:
    _clear_children(sound_buttons)
    sound_buttons.add_child(_new_label("单次试听:"))
    var action := _current_action()
    var seen_action: Dictionary = {}
    for raw_sound_id in sprite.get(action + "ActionSoundIdList", []):
        var sound_id := int(raw_sound_id)
        if seen_action.has(sound_id):
            continue
        seen_action[sound_id] = true
        _add_button(
            sound_buttons,
            "动作 %s" % OriginalAudioCatalog.sfx_option_label(sound_id),
            func(): _play_action_sound(sound_id)
        )
    var seen_impact: Dictionary = {}
    for raw_sound_id in (sprite.get("attackImpactSoundIdList", []) if action == "attack" else []):
        var sound_id := int(raw_sound_id)
        if seen_impact.has(sound_id):
            continue
        seen_impact[sound_id] = true
        _add_button(
            sound_buttons,
            "命中 %s" % OriginalAudioCatalog.sfx_option_label(sound_id),
            func(): _play_impact_sound(sound_id)
        )

func _on_sound_event_type_selected(_index: int) -> void:
    if not loaded or current_sprite_id <= 0:
        return
    var sprite := document.get_sprite(current_sprite_id)
    if sprite.is_empty():
        _disable_frame_sound_editor("精灵配置不可用.")
        return
    var action := _current_action()
    _rebuild_frame_sound_editor(sprite, action)

func _rebuild_frame_sound_editor(_sprite: Dictionary, action: String) -> void:
    frame_sound_option.clear()
    if action not in ["attack", "walk"]:
        _disable_frame_sound_editor("仅attack和walk动作支持逐帧音效编辑.")
        return
    sound_event_type_option.disabled = action == "walk"
    if action == "walk":
        sound_event_type_option.select(sound_event_type_option.get_item_index(SOUND_EVENT_ACTION))
    var sound_event_type := sound_event_type_option.get_selected_id()
    var supported_sound_ids: Array = []
    if sound_event_type == SOUND_EVENT_IMPACT:
        supported_sound_ids.assign(MakePetValidator.IMPACT_SOUND_IDS)
        frame_sound_option.tooltip_text = "原版全局音效表. 命中音效与命中事件绑定."
        set_frame_sound_button.tooltip_text = "新增当前帧命中事件或替换其命中音效."
    elif action == "walk":
        supported_sound_ids.assign(MakePetValidator.WALK_ACTION_SOUND_IDS)
        frame_sound_option.tooltip_text = "原版Walk动作帧音效, 普通移动与捕获失败返回共用."
        set_frame_sound_button.tooltip_text = "新增或替换当前Walk帧动作音效."
    else:
        supported_sound_ids.assign(MakePetValidator.ACTION_SOUND_IDS)
        frame_sound_option.tooltip_text = "原版全局音效表."
        set_frame_sound_button.tooltip_text = "新增或替换当前帧动作音效."
    for sound_id in supported_sound_ids:
        frame_sound_option.add_item(
            OriginalAudioCatalog.sfx_option_label(int(sound_id)),
            int(sound_id)
        )
    if supported_sound_ids.is_empty():
        _disable_frame_sound_editor("当前音效表配置非法.")
        return
    frame_sound_option.disabled = false
    set_frame_sound_button.disabled = false
    _refresh_frame_sound_editor_state(preview_player.frame_index + 1)

func _refresh_frame_sound_editor_state(frame_number: int) -> void:
    var action := _current_action()
    if action not in ["attack", "walk"]:
        _disable_frame_sound_editor("仅attack和walk动作支持逐帧音效编辑.")
        return
    var sprite := document.get_sprite(current_sprite_id)
    var is_impact := action == "attack" and sound_event_type_option.get_selected_id() == SOUND_EVENT_IMPACT
    var frame_number_key := (
        "attackImpactFrameNumberList"
        if is_impact
        else action + "ActionSoundFrameNumberList"
    )
    var sound_id_key := (
        "attackImpactSoundIdList"
        if is_impact
        else action + "ActionSoundIdList"
    )
    var frame_numbers := sprite.get(frame_number_key, []) as Array
    var sound_ids := sprite.get(sound_id_key, []) as Array
    var event_index := frame_numbers.find(frame_number)
    var current_sound_id := 0
    if event_index >= 0 and event_index < sound_ids.size():
        current_sound_id = int(sound_ids[event_index])
    var option_index := frame_sound_option.get_item_index(current_sound_id)
    if option_index >= 0:
        frame_sound_option.select(option_index)
    var is_last_impact_event := (
        is_impact and current_sound_id > 0 and frame_numbers.size() <= 1
    )
    if current_sound_id <= 0:
        current_frame_sound_label.text = "当前: 无"
    elif is_last_impact_event:
        current_frame_sound_label.text = "当前: %d (最后一个命中事件)" % current_sound_id
    else:
        current_frame_sound_label.text = "当前: %d" % current_sound_id
    frame_sound_option.disabled = frame_sound_option.item_count == 0
    set_frame_sound_button.disabled = frame_sound_option.item_count == 0
    remove_frame_sound_button.disabled = current_sound_id <= 0 or is_last_impact_event
    remove_frame_sound_button.tooltip_text = (
        "每个宠物精灵至少保留一个命中事件."
        if is_last_impact_event
        else "移除当前帧动作音效."
    )
    if is_impact and not is_last_impact_event:
        remove_frame_sound_button.tooltip_text = "同步移除当前帧命中事件和命中音效."

func _disable_frame_sound_editor(message: String) -> void:
    if sound_event_type_option == null:
        return
    sound_event_type_option.disabled = true
    frame_sound_option.disabled = true
    set_frame_sound_button.disabled = true
    remove_frame_sound_button.disabled = true
    current_frame_sound_label.text = message

func _set_current_frame_sound() -> void:
    var action := _current_action()
    if action not in ["attack", "walk"]:
        _set_status("只有attack和walk动作可以设置逐帧音效.", true)
        return
    if frame_sound_option.item_count == 0:
        _set_status("当前音效表没有可选音效ID.", true)
        return
    var selected_frame_index := preview_player.frame_index
    var frame_number := selected_frame_index + 1
    var sound_id := frame_sound_option.get_selected_id()
    var is_impact := action == "attack" and sound_event_type_option.get_selected_id() == SOUND_EVENT_IMPACT
    var edit_error: Error
    if action == "walk":
        edit_error = document.set_walk_action_sound(current_sprite_id, frame_number, sound_id)
    elif is_impact:
        edit_error = document.set_attack_impact_sound(current_sprite_id, frame_number, sound_id)
    else:
        edit_error = document.set_attack_action_sound(current_sprite_id, frame_number, sound_id)
    if edit_error != OK:
        _set_status("设置帧音效失败: %s" % document.last_error, true)
        return
    if is_impact:
        _set_status(
            "已将攻击第%d帧设为命中事件并使用音效%d, 命中时序已更新, 尚未保存." % [
                frame_number, sound_id,
            ],
            false
        )
    else:
        _set_status(
            "已将%s第%d帧动作音效设置为%d, 尚未保存." % [action, frame_number, sound_id],
            false
        )
    call_deferred("_select_preview_frame", selected_frame_index)

func _remove_current_frame_sound() -> void:
    var action := _current_action()
    if action not in ["attack", "walk"]:
        _set_status("只有attack和walk动作可以移除逐帧音效.", true)
        return
    var selected_frame_index := preview_player.frame_index
    var frame_number := selected_frame_index + 1
    var is_impact := action == "attack" and sound_event_type_option.get_selected_id() == SOUND_EVENT_IMPACT
    var edit_error: Error
    if action == "walk":
        edit_error = document.remove_walk_action_sound(current_sprite_id, frame_number)
    elif is_impact:
        edit_error = document.remove_attack_impact_sound(current_sprite_id, frame_number)
    else:
        edit_error = document.remove_attack_action_sound(current_sprite_id, frame_number)
    if edit_error != OK:
        _set_status("移除帧音效失败: %s" % document.last_error, true)
        return
    if is_impact:
        _set_status(
            "已移除攻击第%d帧命中事件及音效, 命中时序已更新, 尚未保存." % frame_number,
            false
        )
    else:
        _set_status("已移除%s第%d帧动作音效, 尚未保存." % [action, frame_number], false)
    call_deferred("_select_preview_frame", selected_frame_index)

func _on_preview_frame_entered(frame_number: int, frame_id: int) -> void:
    var frame_table := asset_catalog.get_pet_frame_table(current_sprite_id) if assets_loaded else null
    var frame := null if frame_table == null else frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame
    var anchor_text := "-"
    var bounds_text := "-"
    if frame != null:
        anchor_text = "(%d,%d)" % [int(frame.anchor_position.x), int(frame.anchor_position.y)]
        bounds_text = "%dx%d" % [int(frame.region.size.x), int(frame.region.size.y)]
    frame_status_label.text = "方向 %s | 位置 %d/%d | frame_id %d | FPS %.6f | 脚底锚点 %s | 帧边界 %s" % [
        _current_direction(),
        frame_number,
        preview_player.frame_ids.size(),
        frame_id,
        preview_player.speed,
        anchor_text,
        bounds_text,
    ]
    frame_id_spin.value = frame_id
    for index in range(timeline_root.get_child_count()):
        var button := timeline_root.get_child(index) as Button
        if button != null:
            button.set_pressed_no_signal(index == frame_number - 1)
    _refresh_frame_sound_editor_state(frame_number)
    _play_automatic_frame_sounds(frame_number)

func _play_automatic_frame_sounds(frame_number: int) -> void:
    var action := _current_action()
    if action not in ["attack", "walk"]:
        return
    var sprite := document.get_sprite(current_sprite_id)
    if action_audio_check.button_pressed:
        var frames := sprite.get(action + "ActionSoundFrameNumberList", []) as Array
        var index := frames.find(frame_number)
        if index >= 0:
            _play_action_sound(int((sprite.get(action + "ActionSoundIdList", []) as Array)[index]))
    if action == "attack" and impact_audio_check.button_pressed:
        var frames := sprite.get("attackImpactFrameNumberList", []) as Array
        var index := frames.find(frame_number)
        if index >= 0:
            _play_impact_sound(int((sprite.get("attackImpactSoundIdList", []) as Array)[index]))

func _play_action_sound(sound_id: int) -> void:
    if OriginalAudioCatalog.is_silent_sfx_id(sound_id):
        _set_status("动作音效 %s 按原版规则静音." % OriginalAudioCatalog.sfx_option_label(sound_id), false)
        return
    var stream := OriginalAudioCatalog.sfx_stream(sound_id)
    if stream == null:
        _set_status("动作音效ID %d没有可播放资源." % sound_id, true)
        return
    action_audio_player.stream = stream
    action_audio_player.play()

func _play_impact_sound(sound_id: int) -> void:
    var stream := OriginalAudioCatalog.sfx_stream(sound_id)
    if stream == null:
        _set_status("命中音效ID %d没有可播放资源." % sound_id, true)
        return
    impact_audio_player.stream = stream
    impact_audio_player.play()

func _toggle_playback() -> void:
    if preview_player == null:
        return
    if preview_player.playing:
        _pause_all_preview_players()
        play_button.text = "播放"
    else:
        _start_all_preview_players()
        play_button.text = "暂停"

func _on_loop_toggled(value: bool) -> void:
    _set_all_preview_loop(value)

func _on_guides_toggled(value: bool) -> void:
    _set_all_preview_guides(value)

func _on_preview_fps_changed(value: float) -> void:
    if _building_preview or not loaded or current_sprite_id <= 0:
        return
    var action := _current_action()
    _commit_field(
        MakePetLosslessYamlDocument.Kind.SPRITE,
        current_sprite_id,
        ["framesPerSecondByAction", action],
        value
    )

func _insert_frame() -> void:
    var frames := _current_frame_ids()
    var index := clampi(preview_player.frame_index + 1, 0, frames.size())
    frames.insert(index, int(frame_id_spin.value))
    _apply_current_frame_ids(frames, index)

func _delete_frame() -> void:
    var frames := _current_frame_ids()
    if frames.size() <= 1:
        _set_status("每个方向动作至少保留一帧.", true)
        return
    var index := clampi(preview_player.frame_index, 0, frames.size() - 1)
    frames.remove_at(index)
    _apply_current_frame_ids(frames, mini(index, frames.size() - 1))

func _duplicate_frame() -> void:
    var frames := _current_frame_ids()
    if frames.is_empty():
        return
    var index := clampi(preview_player.frame_index, 0, frames.size() - 1)
    frames.insert(index + 1, frames[index])
    _apply_current_frame_ids(frames, index + 1)

func _move_frame(delta: int) -> void:
    var frames := _current_frame_ids()
    if frames.is_empty():
        return
    var index := clampi(preview_player.frame_index, 0, frames.size() - 1)
    var target := index + delta
    if target < 0 or target >= frames.size():
        return
    var value = frames[index]
    frames[index] = frames[target]
    frames[target] = value
    _apply_current_frame_ids(frames, target)

func _paste_frame_list() -> void:
    var parsed := _parse_int_array(DisplayServer.clipboard_get())
    if parsed.has("error") or (parsed.get("value", []) as Array).is_empty():
        _set_status("剪贴板必须是非空的逗号分隔整数帧列表.", true)
        return
    _apply_current_frame_ids(parsed["value"] as Array, 0)

func _current_frame_ids() -> Array:
    var sprite := document.get_sprite(current_sprite_id)
    var direction := direction_option.get_item_text(direction_option.selected)
    var action := _current_action()
    return ((sprite.get(direction, {}) as Dictionary).get(action, []) as Array).duplicate()

func _apply_current_frame_ids(frames: Array, selected_index: int) -> void:
    var direction := direction_option.get_item_text(direction_option.selected)
    var action := _current_action()
    var edit_error := document.apply_sprite_edit(
        current_sprite_id,
        [direction, action],
        frames
    )
    if edit_error != OK:
        _set_status("时间轴修改失败: %s" % document.last_error, true)
        return
    call_deferred("_select_preview_frame", selected_index)

func _select_preview_frame(index: int) -> void:
    for direction in MakePetValidator.DIRECTIONS:
        var player := preview_player_by_direction.get(direction) as MakePetPreviewPlayer
        if player != null:
            player.select_frame(index)
    play_button.text = "播放"

func _center_preview_player() -> void:
    _layout_preview_grid()
    for direction in MakePetValidator.DIRECTIONS:
        _center_direction_preview(direction)

func _layout_preview_grid() -> void:
    if preview_panel == null or preview_grid == null:
        return
    # 网格在窄面板中按可用空间缩小, 但不会随宽屏无限拉伸. 宠物帧继续按原始
    # 1:1比例绘制, 这里只收紧八个播放器锚点之间的距离, 便于同时观察动作差异.
    var compact_size := Vector2(
        minf(
            maxf(preview_panel.size.x - PREVIEW_GRID_TOP_LEFT.x, 0.0),
            PREVIEW_GRID_MAX_SIZE.x
        ),
        minf(
            maxf(preview_panel.size.y - PREVIEW_GRID_TOP_LEFT.y, 0.0),
            PREVIEW_GRID_MAX_SIZE.y
        )
    )
    preview_grid.size = compact_size
    preview_grid.position = PREVIEW_GRID_TOP_LEFT

func _center_direction_preview(direction: String) -> void:
    var player := preview_player_by_direction.get(direction) as MakePetPreviewPlayer
    var cell := preview_cell_by_direction.get(direction) as Control
    if player != null and cell != null:
        player.position = cell.size * Vector2(0.5, 0.72)

func _refresh_raw_yaml() -> void:
    var yaml_document := document.pet_yaml \
        if current_document_kind == MakePetLosslessYamlDocument.Kind.PET \
        else document.sprite_yaml
    raw_original.text = yaml_document.get_entry_source(current_entry_id, false)
    raw_preview.text = yaml_document.get_entry_source(current_entry_id, true)

func _on_detail_tab_changed(tab: int) -> void:
    if tab == DETAIL_RAW_YAML_TAB:
        _refresh_raw_yaml()

func _on_view_tab_changed(_tab: int) -> void:
    _populate_entry_tree()
    if not _visible_entries.is_empty():
        _select_entry(int(_visible_entries[0]["kind"]), int(_visible_entries[0]["id"]))

func _request_reload() -> void:
    if document.is_dirty():
        reload_dialog.popup_centered()
    else:
        _reload_now()

func _input(event: InputEvent) -> void:
    if (
        not visible
        or detail_tabs == null
        or detail_tabs.current_tab != DETAIL_PREVIEW_TAB
        or event is not InputEventMouseButton
    ):
        return
    var mouse_event := event as InputEventMouseButton
    if not mouse_event.pressed:
        return
    if mouse_event.button_index == MOUSE_BUTTON_XBUTTON2:
        _step_action(1)
        get_viewport().set_input_as_handled()
    elif mouse_event.button_index == MOUSE_BUTTON_XBUTTON1:
        _step_action(-1)
        get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
    if not visible or event is not InputEventKey or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
        return
    var key_event := event as InputEventKey
    if key_event.ctrl_pressed and key_event.keycode == KEY_S:
        save()
        accept_event()

func _entry_key(document_kind: int, entry_id: int) -> String:
    return "%d:%d" % [document_kind, entry_id]

func _set_status(message: String, is_error: bool) -> void:
    status_label.text = message
    status_label.add_theme_color_override("font_color", PET_THEME.message_color(self, is_error))

func _show_error(title: String, message: String) -> void:
    error_dialog.title = title
    error_dialog.dialog_text = message
    error_dialog.popup_centered()

func _add_section_title(parent: VBoxContainer, text: String) -> void:
    var label := Label.new()
    label.text = text
    label.theme_type_variation = &"PetSectionTitle"
    parent.add_child(label)

func _new_label(text: String) -> Label:
    var label := Label.new()
    label.text = text
    return label

func _add_button(parent: Container, text: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _clear_children(parent: Node) -> void:
    for child in parent.get_children():
        parent.remove_child(child)
        child.queue_free()
