@tool
class_name MakeCharacterEditor
extends Control

const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")
const CHARACTER_THEME := preload("res://addons/make_character/make_character_theme.gd")
const SHARED_THEME := preload("res://addons/shared/stone_editor_theme.gd")
const EXPORT_STATE := preload("res://addons/shared/stone_editor_export_state.gd")

const FILTER_ALL := 0
const FILTER_CHARACTER_UNTESTED := 1
const FILTER_SPRITE_UNTESTED := 2
const FILTER_EITHER_UNTESTED := 3
const FILTER_EITHER_FAILED := 4
const FILTER_ALL_PASSED := 5
const VIEW_CHARACTERS := 0
const VIEW_SPRITES := 1
const DETAIL_RAW_YAML_TAB := 2
const TEST_STATUS_COLORS := [
    Color("#F2C94C"),
    Color("#57C96B"),
    Color("#EF5B5B"),
]
const RAW_EVENT_KEYS := [
    "attackImpactFrameNumberListRaw",
    "attackImpactSoundIdListRaw",
    "attackActionSoundFrameNumberListRaw",
    "attackActionSoundIdListRaw",
]
const ACTIVE_EVENT_KEYS := [
    "attackImpactFrameNumberList",
    "attackImpactSoundIdList",
    "attackActionSoundFrameNumberList",
    "attackActionSoundIdList",
    "throwReleaseFrameNumber",
    "throwActionSoundFrameNumberList",
    "throwActionSoundIdList",
]

var document := MakeCharacterEditorDocument.new()
var asset_catalog := MakeCharacterAssetCatalog.new()
var reference_index := MakeCharacterReferenceIndex.new()
var save_transaction := MakeCharacterSaveTransaction.new()
var loaded := false
var assets_loaded := false
var current_document_kind := MakeCharacterLosslessYamlDocument.Kind.CHARACTER
var current_entry_id := 0
var current_sprite_id := -1
var current_context_key := ""

var save_button: Button
var sync_button: Button
var reload_button: Button
var undo_button: Button
var redo_button: Button
var status_label: Label
var view_tabs: TabBar
var search_edit: LineEdit
var filter_option: OptionButton
var entry_tree: Tree
var detail_tabs: TabContainer
var character_section: VBoxContainer
var sprite_section: VBoxContainer
var context_option: OptionButton
var direction_option: OptionButton
var action_option: OptionButton
var play_button: Button
var loop_check: CheckButton
var guides_check: CheckButton
var fps_spin: SpinBox
var preview_panel: Control
var preview_player: MakeCharacterPreviewPlayer
var frame_status_label: Label
var timeline_root: HBoxContainer
var frame_id_spin: SpinBox
var action_audio_check: CheckButton
var impact_audio_check: CheckButton
var sound_buttons: HBoxContainer
var raw_original: CodeEdit
var raw_preview: CodeEdit
var error_dialog: AcceptDialog
var reload_dialog: ConfirmationDialog
var shared_status_dialog: ConfirmationDialog
var action_audio_player: AudioStreamPlayer
var impact_audio_player: AudioStreamPlayer
var summary_label: Label

var _visible_entries: Array[Dictionary] = []
var _tree_item_by_key: Dictionary = {}
var _preview_contexts: Array[Dictionary] = []
var _compatible_sprite_ids_by_table: Dictionary = {}
var _pending_status_change: Dictionary = {}
var _building_details := false
var _building_preview := false
var _ui_scale := 1.0
var _runtime_export_state_cache: Dictionary = {}

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _ui_scale = CHARACTER_THEME.apply(self)
    _build_interface()
    document.data_changed.connect(_on_document_data_changed)
    document.history_changed.connect(_refresh_history_buttons)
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
    preview_player.pause()

func has_unsaved_changes() -> bool:
    return loaded and document.is_dirty()

func save_external_data() -> Error:
    return save()

func save() -> Error:
    if not loaded:
        return ERR_UNCONFIGURED
    _set_status("正在严格校验并保存两份角色RAW配置...", false)
    var save_error := save_transaction.save(document, asset_catalog)
    if save_error != OK:
        _show_error("保存失败", save_transaction.last_error)
        _set_status("保存失败: %s" % save_transaction.last_error, true)
        return save_error
    var message := "config.raw中的character.yaml和character.sprite.yaml已保存. 运行配置尚未同步."
    if not save_transaction.last_warnings.is_empty():
        message += " 警告: %s" % " ".join(save_transaction.last_warnings)
    _set_status(message, false)
    _populate_entry_tree()
    _refresh_selection()
    _refresh_history_buttons()
    _runtime_export_state_cache.clear()
    _refresh_summary()
    _refresh_action_buttons()
    return OK

func sync_runtime() -> Error:
    if not loaded:
        return ERR_UNCONFIGURED
    _set_status("正在校验并同步角色C/S运行配置...", false)
    var sync_error := save_transaction.sync_runtime(document, asset_catalog)
    if sync_error != OK:
        _show_error("同步C/S失败", save_transaction.last_error)
        _set_status("同步失败: %s" % save_transaction.last_error, true)
        _runtime_export_state_cache.clear()
        _refresh_action_buttons()
        return sync_error
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    _set_status("client/server中的角色与精灵运行配置已安全同步.", false)
    return OK

func _initial_load() -> void:
    if loaded:
        return
    _reload_now()

func _reload_now() -> void:
    loaded = false
    _runtime_export_state_cache.clear()
    _refresh_action_buttons()
    _set_status("正在加载角色RAW配置...", false)
    var load_error := document.load_default_files()
    if load_error != OK:
        _show_error("加载失败", document.last_error)
        _set_status("加载失败: %s" % document.last_error, true)
        return
    loaded = true
    save_transaction.capture_runtime_targets()
    if not assets_loaded:
        _set_status("正在扫描角色本体和骑宠PNG及tpsheet资源...", false)
        asset_catalog.load_character_assets()
        assets_loaded = true
    _compatible_sprite_ids_by_table.clear()
    if reference_index.build(document, asset_catalog) != OK:
        _show_error("引用索引失败", reference_index.last_error)
        _set_status("引用索引失败: %s" % reference_index.last_error, true)
        return
    _populate_entry_tree()
    if not _visible_entries.is_empty():
        _select_entry(
            int(_visible_entries[0]["kind"]),
            int(_visible_entries[0]["id"])
        )
    _refresh_history_buttons()
    _runtime_export_state_cache.clear()
    _refresh_summary()
    _refresh_action_buttons()
    _set_status(
        "已加载%d个角色和%d个精灵. 修改必须先保存RAW, 再按需同步C/S." % [
            (document.get_character_entries()["ordered_ids"] as Array).size(),
            (document.get_sprite_entries()["ordered_ids"] as Array).size(),
        ],
        false
    )

func _build_interface() -> void:
    var background := PanelContainer.new()
    background.name = "CharacterBackground"
    background.theme_type_variation = &"CharacterRootPanel"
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
    toolbar_panel.name = "CharacterToolbarPanel"
    toolbar_panel.theme_type_variation = &"CharacterToolbarPanel"
    root.add_child(toolbar_panel)
    var toolbar := HBoxContainer.new()
    toolbar.add_theme_constant_override("separation", roundi(6 * _ui_scale))
    toolbar_panel.add_child(toolbar)
    var title := Label.new()
    title.name = "EditorTitle"
    title.text = "角色编辑器"
    title.theme_type_variation = &"CharacterTitleLabel"
    toolbar.add_child(title)
    summary_label = Label.new()
    summary_label.name = "CatalogSummary"
    summary_label.theme_type_variation = &"CharacterSummaryLabel"
    summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    toolbar.add_child(summary_label)
    save_button = _add_button(toolbar, "RAW尚未加载", save)
    save_button.name = "SaveRawButton"
    sync_button = _add_button(toolbar, "C/S尚未加载", sync_runtime)
    sync_button.name = "SyncRuntimeButton"
    reload_button = _add_button(toolbar, "重新加载", _request_reload)
    reload_button.name = "ReloadButton"
    undo_button = _add_button(toolbar, "撤销", _undo)
    redo_button = _add_button(toolbar, "重做", _redo)
    toolbar.add_child(VSeparator.new())
    _add_button(toolbar, "上一个", func(): _navigate(-1))
    _add_button(toolbar, "下一个", func(): _navigate(1))
    _add_button(toolbar, "下一个未测试", _navigate_next_untested)
    _refresh_action_buttons()

    var split := HSplitContainer.new()
    split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    split.split_offset = 430
    root.add_child(split)

    var browser := VBoxContainer.new()
    browser.custom_minimum_size.x = 350
    split.add_child(browser)
    view_tabs = TabBar.new()
    view_tabs.add_tab("角色")
    view_tabs.add_tab("全部精灵")
    view_tabs.tab_changed.connect(_on_view_tab_changed)
    browser.add_child(view_tabs)
    var filter_panel := PanelContainer.new()
    filter_panel.name = "CharacterFilterPanel"
    filter_panel.theme_type_variation = &"CharacterFilterPanel"
    browser.add_child(filter_panel)
    var search_row := HBoxContainer.new()
    search_row.add_theme_constant_override("separation", roundi(6 * _ui_scale))
    filter_panel.add_child(search_row)
    search_edit = LineEdit.new()
    search_edit.placeholder_text = "搜索角色/精灵ID、名称、颜色或引用上下文"
    search_edit.clear_button_enabled = true
    search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    search_edit.text_changed.connect(func(_value): _populate_entry_tree())
    search_row.add_child(search_edit)
    filter_option = OptionButton.new()
    filter_option.add_item("全部", FILTER_ALL)
    filter_option.add_item("角色未测试", FILTER_CHARACTER_UNTESTED)
    filter_option.add_item("精灵未测试", FILTER_SPRITE_UNTESTED)
    filter_option.add_item("任一未测试", FILTER_EITHER_UNTESTED)
    filter_option.add_item("任一未通过", FILTER_EITHER_FAILED)
    filter_option.add_item("全部通过", FILTER_ALL_PASSED)
    filter_option.item_selected.connect(func(_index): _populate_entry_tree())
    search_row.add_child(filter_option)
    entry_tree = Tree.new()
    entry_tree.columns = 5
    entry_tree.hide_root = true
    entry_tree.column_titles_visible = true
    entry_tree.set_column_title(0, "ID / 名称")
    entry_tree.set_column_title(1, "角色")
    entry_tree.set_column_title(2, "精灵")
    entry_tree.set_column_title(3, "整体")
    entry_tree.set_column_title(4, "引用")
    entry_tree.set_column_expand(0, true)
    for column in range(1, 5):
        entry_tree.set_column_expand(column, false)
        entry_tree.set_column_custom_minimum_width(column, 66)
    entry_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    entry_tree.theme_type_variation = &"CharacterListTree"
    entry_tree.item_selected.connect(_on_tree_item_selected)
    browser.add_child(entry_tree)

    detail_tabs = TabContainer.new()
    detail_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    detail_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    detail_tabs.tab_changed.connect(_on_detail_tab_changed)
    split.add_child(detail_tabs)
    _build_config_tab()
    _build_preview_tab()
    _build_raw_yaml_tab()

    var status_panel := PanelContainer.new()
    status_panel.name = "CharacterStatusPanel"
    status_panel.theme_type_variation = &"CharacterStatusPanel"
    root.add_child(status_panel)
    status_label = Label.new()
    status_label.theme_type_variation = &"CharacterStatusLabel"
    status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    status_panel.add_child(status_label)

    error_dialog = AcceptDialog.new()
    error_dialog.min_size = Vector2i(820, 460)
    add_child(error_dialog)
    reload_dialog = ConfirmationDialog.new()
    reload_dialog.title = "放弃未保存修改"
    reload_dialog.dialog_text = (
        "重新加载会丢弃两份RAW配置的全部未保存修改和撤销记录. 是否继续?"
    )
    reload_dialog.confirmed.connect(_reload_now)
    add_child(reload_dialog)
    shared_status_dialog = ConfirmationDialog.new()
    shared_status_dialog.title = "确认共享精灵测试通过"
    shared_status_dialog.confirmed.connect(_confirm_shared_status)
    shared_status_dialog.canceled.connect(_refresh_selection)
    add_child(shared_status_dialog)

func _build_config_tab() -> void:
    var scroll := ScrollContainer.new()
    scroll.name = "配置"
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    detail_tabs.add_child(scroll)
    var root := VBoxContainer.new()
    root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    root.add_theme_constant_override("separation", 12)
    scroll.add_child(root)
    character_section = VBoxContainer.new()
    root.add_child(character_section)
    sprite_section = VBoxContainer.new()
    root.add_child(sprite_section)

func _build_preview_tab() -> void:
    var root := VBoxContainer.new()
    root.name = "动画测试"
    root.add_theme_constant_override("separation", 6)
    detail_tabs.add_child(root)

    var context_row := HBoxContainer.new()
    root.add_child(context_row)
    context_row.add_child(_new_label("资源上下文"))
    context_option = OptionButton.new()
    context_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    context_option.item_selected.connect(_on_context_selected)
    context_row.add_child(context_option)

    var selection_row := HBoxContainer.new()
    root.add_child(selection_row)
    selection_row.add_child(_new_label("方向"))
    direction_option = OptionButton.new()
    for direction in MakeCharacterValidator.DIRECTIONS:
        direction_option.add_item(direction)
    direction_option.item_selected.connect(func(_index): _update_preview_sequence())
    selection_row.add_child(direction_option)
    selection_row.add_child(_new_label("动作"))
    action_option = OptionButton.new()
    for action in MakeCharacterValidator.ACTIONS:
        action_option.add_item(action)
    action_option.item_selected.connect(func(_index): _update_preview_sequence())
    selection_row.add_child(action_option)
    play_button = _add_button(selection_row, "暂停", _toggle_playback)
    _add_button(selection_row, "上一帧", func(): preview_player.step_frame(-1))
    _add_button(selection_row, "下一帧", func(): preview_player.step_frame(1))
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
    preview_panel.theme_type_variation = &"CharacterPreviewPanel"
    preview_panel.custom_minimum_size.y = 340
    preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    preview_panel.clip_contents = true
    preview_panel.resized.connect(_center_preview_player)
    root.add_child(preview_panel)
    preview_player = MakeCharacterPreviewPlayer.new()
    preview_player.enable_guides()
    preview_player.frame_entered.connect(_on_preview_frame_entered)
    preview_player.playback_finished.connect(func(): play_button.text = "播放")
    preview_panel.add_child(preview_player)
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
    action_audio_check.tooltip_text = "默认关闭. Attack或Throw进入配置帧时播放角色动作音."
    timeline_toolbar.add_child(action_audio_check)
    impact_audio_check = CheckButton.new()
    impact_audio_check.text = "自动命中音"
    impact_audio_check.tooltip_text = "默认关闭. Attack进入配置帧时播放命中音."
    timeline_toolbar.add_child(impact_audio_check)

    var timeline_scroll := ScrollContainer.new()
    timeline_scroll.custom_minimum_size.y = 142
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
    var character_entries := document.get_character_entries()
    var sprite_entries := document.get_sprite_entries()
    var character_by_id := character_entries["entry_by_id"] as Dictionary
    var sprite_by_id := sprite_entries["entry_by_id"] as Dictionary
    var search := search_edit.text.strip_edges().to_lower()
    var filter_id := filter_option.get_selected_id()

    if view_tabs.current_tab == VIEW_CHARACTERS:
        for raw_character_id in character_entries["ordered_ids"]:
            var character_id := int(raw_character_id)
            var character := character_by_id[character_id] as Dictionary
            var sprite_status := _aggregate_sprite_status_for_character(character_id)
            var character_status := MakeCharacterEditorDocument.test_status_of(character)
            var contexts := reference_index.get_character_contexts(character_id)
            if not _matches_search(search, [
                str(character_id),
                str(character.get("name", "")),
                str(character.get("description", "")),
                str(character.get("color", "")),
                " ".join(contexts.map(func(context): return str(context["label"]))),
            ]):
                continue
            if not _matches_filter(filter_id, character_status, sprite_status):
                continue
            var item := entry_tree.create_item(root)
            item.set_text(0, "%d  %s" % [character_id, str(character.get("name", ""))])
            _set_status_columns(item, character_status, sprite_status, true, true)
            item.set_text(4, str(reference_index.get_referenced_sprite_ids(character_id).size()))
            item.set_metadata(0, {
                "kind": MakeCharacterLosslessYamlDocument.Kind.CHARACTER,
                "id": character_id,
            })
            _add_visible_entry(
                item, MakeCharacterLosslessYamlDocument.Kind.CHARACTER, character_id
            )
    else:
        for raw_sprite_id in sprite_entries["ordered_ids"]:
            var sprite_id := int(raw_sprite_id)
            var sprite := sprite_by_id[sprite_id] as Dictionary
            var contexts := reference_index.get_sprite_contexts(sprite_id)
            var character_status := _aggregate_character_status_for_contexts(contexts)
            var sprite_status := MakeCharacterEditorDocument.test_status_of(sprite)
            var context_labels := contexts.map(func(context): return str(context["label"]))
            if not _matches_search(search, [str(sprite_id), " ".join(context_labels)]):
                continue
            if not _matches_filter(filter_id, character_status, sprite_status):
                continue
            var item := entry_tree.create_item(root)
            item.set_text(
                0,
                "%d  %s" % [
                    sprite_id,
                    "未引用" if contexts.is_empty() else str(contexts[0]["label"]),
                ]
            )
            _set_status_columns(
                item, character_status, sprite_status, not contexts.is_empty(), true
            )
            item.set_text(4, str(contexts.size()))
            item.set_metadata(0, {
                "kind": MakeCharacterLosslessYamlDocument.Kind.SPRITE,
                "id": sprite_id,
            })
            _add_visible_entry(item, MakeCharacterLosslessYamlDocument.Kind.SPRITE, sprite_id)
    var previous_item = _tree_item_by_key.get(
        _entry_key(previous_kind, previous_id), null
    ) as TreeItem
    if previous_item != null:
        previous_item.select(0)
        entry_tree.scroll_to_item(previous_item, true)

func _add_visible_entry(item: TreeItem, document_kind: int, entry_id: int) -> void:
    _visible_entries.append({"kind": document_kind, "id": entry_id})
    _tree_item_by_key[_entry_key(document_kind, entry_id)] = item

func _set_status_columns(
    item: TreeItem,
    character_status: int,
    sprite_status: int,
    has_character: bool,
    has_sprite: bool
) -> void:
    _set_status_cell(item, 1, character_status, has_character)
    _set_status_cell(item, 2, sprite_status, has_sprite)
    _set_status_cell(
        item,
        3,
        _combined_test_status(
            character_status, sprite_status, has_character, has_sprite
        ),
        has_character or has_sprite
    )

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
    character_status: int,
    sprite_status: int,
    has_character: bool,
    has_sprite: bool
) -> int:
    if (
        (has_character and character_status == MakeCharacterEditorDocument.TEST_STATUS_FAILED)
        or (has_sprite and sprite_status == MakeCharacterEditorDocument.TEST_STATUS_FAILED)
    ):
        return MakeCharacterEditorDocument.TEST_STATUS_FAILED
    if (
        (not has_character or character_status == MakeCharacterEditorDocument.TEST_STATUS_PASSED)
        and (not has_sprite or sprite_status == MakeCharacterEditorDocument.TEST_STATUS_PASSED)
    ):
        return MakeCharacterEditorDocument.TEST_STATUS_PASSED
    return MakeCharacterEditorDocument.TEST_STATUS_UNTESTED

func _aggregate_sprite_status_for_character(character_id: int) -> int:
    var statuses: Array[int] = []
    for sprite_id in reference_index.get_referenced_sprite_ids(character_id):
        var sprite := document.get_sprite(sprite_id)
        if not sprite.is_empty():
            statuses.append(MakeCharacterEditorDocument.test_status_of(sprite))
    return _aggregate_statuses(statuses)

func _aggregate_character_status_for_contexts(contexts: Array[Dictionary]) -> int:
    var seen: Dictionary = {}
    var statuses: Array[int] = []
    for context in contexts:
        var character_id := int(context["character_id"])
        if seen.has(character_id):
            continue
        seen[character_id] = true
        var character := document.get_character(character_id)
        if not character.is_empty():
            statuses.append(MakeCharacterEditorDocument.test_status_of(character))
    return _aggregate_statuses(statuses)

func _aggregate_statuses(statuses: Array[int]) -> int:
    if statuses.is_empty():
        return MakeCharacterEditorDocument.TEST_STATUS_UNTESTED
    if MakeCharacterEditorDocument.TEST_STATUS_FAILED in statuses:
        return MakeCharacterEditorDocument.TEST_STATUS_FAILED
    for status in statuses:
        if status != MakeCharacterEditorDocument.TEST_STATUS_PASSED:
            return MakeCharacterEditorDocument.TEST_STATUS_UNTESTED
    return MakeCharacterEditorDocument.TEST_STATUS_PASSED

func _test_status_label(test_status: int) -> String:
    return str(MakeCharacterEditorDocument.TEST_STATUS_LABELS[
        clampi(
            test_status,
            MakeCharacterEditorDocument.TEST_STATUS_UNTESTED,
            MakeCharacterEditorDocument.TEST_STATUS_FAILED
        )
    ])

func _test_status_color(test_status: int) -> Color:
    return TEST_STATUS_COLORS[
        clampi(
            test_status,
            MakeCharacterEditorDocument.TEST_STATUS_UNTESTED,
            MakeCharacterEditorDocument.TEST_STATUS_FAILED
        )
    ]

func _matches_search(search: String, values: Array) -> bool:
    if search.is_empty():
        return true
    for value in values:
        if str(value).to_lower().contains(search):
            return true
    return false

func _matches_filter(
    filter_id: int,
    character_status: int,
    sprite_status: int
) -> bool:
    match filter_id:
        FILTER_CHARACTER_UNTESTED:
            return character_status == MakeCharacterEditorDocument.TEST_STATUS_UNTESTED
        FILTER_SPRITE_UNTESTED:
            return sprite_status == MakeCharacterEditorDocument.TEST_STATUS_UNTESTED
        FILTER_EITHER_UNTESTED:
            return (
                character_status == MakeCharacterEditorDocument.TEST_STATUS_UNTESTED
                or sprite_status == MakeCharacterEditorDocument.TEST_STATUS_UNTESTED
            )
        FILTER_EITHER_FAILED:
            return (
                character_status == MakeCharacterEditorDocument.TEST_STATUS_FAILED
                or sprite_status == MakeCharacterEditorDocument.TEST_STATUS_FAILED
            )
        FILTER_ALL_PASSED:
            return (
                character_status == MakeCharacterEditorDocument.TEST_STATUS_PASSED
                and sprite_status == MakeCharacterEditorDocument.TEST_STATUS_PASSED
            )
        _:
            return true

func _on_tree_item_selected() -> void:
    var item := entry_tree.get_selected()
    if item == null:
        return
    var metadata = item.get_metadata(0)
    if metadata is not Dictionary:
        return
    current_document_kind = int(metadata["kind"])
    current_entry_id = int(metadata["id"])
    current_context_key = ""
    current_sprite_id = _default_sprite_id_for_selection()
    _refresh_selection()

func _select_entry(document_kind: int, entry_id: int) -> void:
    var item = _tree_item_by_key.get(_entry_key(document_kind, entry_id)) as TreeItem
    if item == null:
        return
    item.select(0)
    entry_tree.scroll_to_item(item, true)
    current_document_kind = document_kind
    current_entry_id = entry_id
    current_context_key = ""
    current_sprite_id = _default_sprite_id_for_selection()
    _refresh_selection()

func _default_sprite_id_for_selection() -> int:
    if current_document_kind == MakeCharacterLosslessYamlDocument.Kind.SPRITE:
        return current_entry_id
    var character := document.get_character(current_entry_id)
    return int((character.get("sprite", {}) as Dictionary).get("unarmed", -1))

func _refresh_selection() -> void:
    if not loaded or current_entry_id < 0:
        return
    if reference_index.build(document, asset_catalog) != OK:
        _set_status("引用索引失败: %s" % reference_index.last_error, true)
        return
    _building_details = true
    _clear_children(character_section)
    _clear_children(sprite_section)
    if current_document_kind == MakeCharacterLosslessYamlDocument.Kind.CHARACTER:
        _build_character_section(
            document.get_character(current_entry_id), current_entry_id
        )
    else:
        _add_section_title(character_section, "角色引用")
        var contexts := reference_index.get_sprite_contexts(current_entry_id)
        character_section.add_child(_new_label(
            "当前精灵未被任何角色引用, 可编辑但不能预览."
            if contexts.is_empty()
            else "当前精灵被%d个角色/资源上下文引用, 可在动画测试页逐项切换." % contexts.size()
        ))
    _populate_preview_contexts()
    var sprite := document.get_sprite(current_sprite_id)
    if sprite.is_empty():
        _add_section_title(sprite_section, "角色精灵")
        sprite_section.add_child(_new_label("当前引用的精灵不存在: %d" % current_sprite_id))
    else:
        _build_sprite_section(sprite, current_sprite_id)
    _building_details = false
    _update_preview_sequence()
    if detail_tabs.current_tab == DETAIL_RAW_YAML_TAB:
        _refresh_raw_yaml()

func _build_character_section(character: Dictionary, character_id: int) -> void:
    _add_section_title(
        character_section,
        "角色 %d  %s" % [character_id, str(character.get("name", ""))]
    )
    var header := HBoxContainer.new()
    character_section.add_child(header)
    header.add_child(_new_label("ID和名称由资源命名约定固定, 只读."))
    header.add_child(_new_label("测试状态"))
    header.add_child(_create_test_status_option(
        MakeCharacterLosslessYamlDocument.Kind.CHARACTER,
        character_id,
        MakeCharacterEditorDocument.test_status_of(character)
    ))

    var basic_grid := GridContainer.new()
    basic_grid.columns = 2
    basic_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    character_section.add_child(basic_grid)
    for key in ["id", "name", "isRole", "description", "color"]:
        basic_grid.add_child(_new_label(key))
        basic_grid.add_child(_make_field_control(
            MakeCharacterLosslessYamlDocument.Kind.CHARACTER,
            character_id,
            [key],
            character.get(key),
            key in ["id", "name"]
        ))

    _add_section_title(character_section, "角色本体: 5种武器精灵")
    var body_table := asset_catalog.get_character_frame_table(character_id)
    var body_grid := GridContainer.new()
    body_grid.columns = 4
    body_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    character_section.add_child(body_grid)
    for title in ["武器", "spriteId", "兼容性", "操作"]:
        body_grid.add_child(_new_label(title))
    var sprite_refs := character.get("sprite", {}) as Dictionary
    for weapon in MakeCharacterValidator.WEAPONS:
        var sprite_id := int(sprite_refs.get(weapon, -1))
        body_grid.add_child(_new_label(weapon))
        body_grid.add_child(_create_compatible_sprite_option(
            character_id, ["sprite", weapon], sprite_id, body_table
        ))
        body_grid.add_child(_new_label(_compatibility_label(sprite_id, body_table)))
        _add_button(body_grid, "跳转", func(): _jump_to_sprite(sprite_id))

    _add_section_title(character_section, "骑宠: 固定行, 仅可修改petId和spriteId")
    var mount_grid := GridContainer.new()
    mount_grid.columns = 6
    mount_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    character_section.add_child(mount_grid)
    for title in ["行", "petId / 资源", "spriteId", "兼容性", "上下文", "操作"]:
        mount_grid.add_child(_new_label(title))
    var mounts := character.get("mounts", []) as Array
    for mount_index in range(mounts.size()):
        var mount := mounts[mount_index] as Dictionary
        var pet_id := int(mount.get("petId", 0))
        var sprite_id := int(mount.get("spriteId", -1))
        var mount_table := asset_catalog.get_mount_frame_table(
            character_id, str(character.get("name", "")), pet_id
        )
        mount_grid.add_child(_new_label(str(mount_index + 1)))
        mount_grid.add_child(_create_mount_pet_option(
            character, character_id, mount_index, pet_id
        ))
        mount_grid.add_child(_create_compatible_sprite_option(
            character_id,
            ["mounts", mount_index, "spriteId"],
            sprite_id,
            mount_table
        ))
        mount_grid.add_child(_new_label(_compatibility_label(sprite_id, mount_table)))
        mount_grid.add_child(_new_label(
            "资源缺失" if mount_table == null else mount_table.resource_name
        ))
        _add_button(mount_grid, "跳转", func(): _jump_to_sprite(sprite_id))

func _create_mount_pet_option(
    character: Dictionary,
    character_id: int,
    mount_index: int,
    current_pet_id: int
) -> OptionButton:
    var option := OptionButton.new()
    option.custom_minimum_size.x = 210
    var pet_ids := asset_catalog.get_mount_pet_ids(
        character_id, str(character.get("name", ""))
    )
    if current_pet_id not in pet_ids:
        option.add_item("%d (当前资源缺失或冲突)" % current_pet_id, current_pet_id)
    for pet_id in pet_ids:
        var frame_table := asset_catalog.get_mount_frame_table(
            character_id, str(character.get("name", "")), pet_id
        )
        var label := "%d  %s" % [
            pet_id,
            "未知" if frame_table == null else frame_table.resource_name,
        ]
        option.add_item(label, pet_id)
    _select_option_by_id(option, current_pet_id)
    option.item_selected.connect(func(index):
        _commit_character_reference(
            character_id,
            ["mounts", mount_index, "petId"],
            option.get_item_id(index),
            "修改骑宠资源"
        )
    )
    return option

func _create_compatible_sprite_option(
    character_id: int,
    path: Array,
    current_sprite: int,
    frame_table: AssetsConfig.FrameTable
) -> OptionButton:
    var option := OptionButton.new()
    option.custom_minimum_size.x = 160
    var compatible_ids := _compatible_sprite_ids(frame_table)
    if current_sprite not in compatible_ids:
        option.add_item("%d (当前不兼容)" % current_sprite, current_sprite)
    for sprite_id in compatible_ids:
        option.add_item(str(sprite_id), sprite_id)
    _select_option_by_id(option, current_sprite)
    option.item_selected.connect(func(index):
        _commit_character_reference(
            character_id,
            path,
            option.get_item_id(index),
            "修改角色精灵引用"
        )
    )
    return option

func _compatible_sprite_ids(frame_table: AssetsConfig.FrameTable) -> Array[int]:
    if frame_table == null:
        return []
    var cache_key := frame_table.get_instance_id()
    if not _compatible_sprite_ids_by_table.has(cache_key):
        _compatible_sprite_ids_by_table[cache_key] = (
            MakeCharacterValidator.compatible_sprite_ids(
                document.get_sprite_entries(), frame_table
            )
        )
    return (_compatible_sprite_ids_by_table[cache_key] as Array[int]).duplicate()

func _compatibility_label(
    sprite_id: int,
    frame_table: AssetsConfig.FrameTable
) -> String:
    if frame_table == null:
        return "资源不可用"
    return (
        "兼容"
        if MakeCharacterValidator.sprite_is_compatible(
            document.get_sprite(sprite_id), frame_table
        )
        else "不兼容, 保存会被阻止"
    )

func _commit_character_reference(
    character_id: int,
    path: Array,
    value: int,
    action_name: String
) -> void:
    if _building_details:
        return
    var edit_error := document.apply_character_edit(
        character_id, path, value, action_name
    )
    if edit_error != OK:
        _set_status("角色引用修改失败: %s" % document.last_error, true)
        return
    _set_status(
        "已修改%s. 当前不兼容引用会在保存校验时被阻止." % _path_text(path),
        false
    )

func _build_sprite_section(sprite: Dictionary, sprite_id: int) -> void:
    _add_section_title(sprite_section, "角色精灵 %d" % sprite_id)
    var contexts := reference_index.get_sprite_contexts(sprite_id)
    var status_row := HBoxContainer.new()
    sprite_section.add_child(status_row)
    status_row.add_child(_new_label("测试状态"))
    status_row.add_child(_create_test_status_option(
        MakeCharacterLosslessYamlDocument.Kind.SPRITE,
        sprite_id,
        MakeCharacterEditorDocument.test_status_of(sprite)
    ))
    status_row.add_child(_new_label(
        "未引用, 无法动画预览."
        if contexts.is_empty()
        else "共%d个引用上下文. 标记通过表示已在全部上下文人工验证." % contexts.size()
    ))

    _add_section_title(sprite_section, "13个动作FPS")
    var fps_grid := GridContainer.new()
    fps_grid.columns = 4
    fps_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sprite_section.add_child(fps_grid)
    var fps_data := sprite.get("framesPerSecondByAction", {}) as Dictionary
    for action in MakeCharacterValidator.ACTIONS:
        fps_grid.add_child(_new_label(action))
        fps_grid.add_child(_make_field_control(
            MakeCharacterLosslessYamlDocument.Kind.SPRITE,
            sprite_id,
            ["framesPerSecondByAction", action],
            fps_data.get(action),
            false
        ))

    _add_section_title(sprite_section, "生效事件元数据")
    var event_grid := GridContainer.new()
    event_grid.columns = 2
    event_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sprite_section.add_child(event_grid)
    for key in ACTIVE_EVENT_KEYS:
        event_grid.add_child(_new_label(key))
        event_grid.add_child(_make_field_control(
            MakeCharacterLosslessYamlDocument.Kind.SPRITE,
            sprite_id,
            [key],
            sprite.get(key),
            false
        ))

    _add_section_title(sprite_section, "原版Raw事件对照: 只读")
    var raw_event_grid := GridContainer.new()
    raw_event_grid.columns = 3
    raw_event_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sprite_section.add_child(raw_event_grid)
    for raw_key in RAW_EVENT_KEYS:
        var active_key: String = str(raw_key).trim_suffix("Raw")
        raw_event_grid.add_child(_new_label(raw_key))
        raw_event_grid.add_child(_make_field_control(
            MakeCharacterLosslessYamlDocument.Kind.SPRITE,
            sprite_id,
            [raw_key],
            sprite.get(raw_key),
            true
        ))
        raw_event_grid.add_child(_new_label(
            "与生效值相同" if sprite.get(raw_key) == sprite.get(active_key) else "与生效值不同"
        ))

    _add_section_title(sprite_section, "8方向 x 13动作帧")
    var direction_tabs := TabContainer.new()
    direction_tabs.custom_minimum_size.y = 590
    direction_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sprite_section.add_child(direction_tabs)
    for direction in MakeCharacterValidator.DIRECTIONS:
        var direction_scroll := ScrollContainer.new()
        direction_scroll.name = direction
        direction_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        direction_tabs.add_child(direction_scroll)
        var direction_grid := GridContainer.new()
        direction_grid.columns = 4
        direction_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        direction_scroll.add_child(direction_grid)
        for title in ["动作", "生效帧", "Raw帧(只读)", "差异"]:
            direction_grid.add_child(_new_label(title))
        var direction_data := sprite.get(direction, {}) as Dictionary
        for action in MakeCharacterValidator.ACTIONS:
            var active_frames = direction_data.get(action, [])
            var raw_key := "%sRaw" % action
            direction_grid.add_child(_new_label(action))
            direction_grid.add_child(_make_field_control(
                MakeCharacterLosslessYamlDocument.Kind.SPRITE,
                sprite_id,
                [direction, action],
                active_frames,
                false
            ))
            if direction_data.has(raw_key):
                var raw_frames = direction_data[raw_key]
                var raw_edit := _make_field_control(
                    MakeCharacterLosslessYamlDocument.Kind.SPRITE,
                    sprite_id,
                    [direction, raw_key],
                    raw_frames,
                    true
                )
                raw_edit.tooltip_text = "%s/%s只读, %s" % [
                    direction,
                    raw_key,
                    "与生效值相同" if raw_frames == active_frames else "与生效值不同",
                ]
                direction_grid.add_child(raw_edit)
                direction_grid.add_child(_new_label(
                    "相同" if raw_frames == active_frames else "不同"
                ))
            else:
                direction_grid.add_child(_new_label("无Raw参考"))
                direction_grid.add_child(_new_label("-"))

func _create_test_status_option(
    document_kind: int,
    entry_id: int,
    test_status: int
) -> OptionButton:
    var option := OptionButton.new()
    option.custom_minimum_size.x = 112
    option.tooltip_text = (
        "0=未测试, 1=通过, 2=未通过. 状态随保存RAW写回唯一编辑源."
    )
    for status in range(
        MakeCharacterEditorDocument.TEST_STATUS_UNTESTED,
        MakeCharacterEditorDocument.TEST_STATUS_FAILED + 1
    ):
        option.add_item(_test_status_label(status), status)
    option.select(clampi(
        test_status,
        MakeCharacterEditorDocument.TEST_STATUS_UNTESTED,
        MakeCharacterEditorDocument.TEST_STATUS_FAILED
    ))
    _apply_test_status_color(option, test_status)
    option.item_selected.connect(func(index):
        var selected_status := option.get_item_id(index)
        _apply_test_status_color(option, selected_status)
        _request_test_status(document_kind, entry_id, selected_status)
    )
    return option

func _apply_test_status_color(option: OptionButton, test_status: int) -> void:
    var color := _test_status_color(test_status)
    for color_name in [
        "font_color",
        "font_focus_color",
        "font_hover_color",
        "font_hover_pressed_color",
        "font_pressed_color",
    ]:
        option.add_theme_color_override(color_name, color)

func _request_test_status(
    document_kind: int,
    entry_id: int,
    test_status: int
) -> void:
    if _building_details:
        return
    if (
        document_kind == MakeCharacterLosslessYamlDocument.Kind.SPRITE
        and test_status == MakeCharacterEditorDocument.TEST_STATUS_PASSED
    ):
        var contexts := reference_index.get_sprite_contexts(entry_id)
        if contexts.size() > 1:
            _pending_status_change = {
                "kind": document_kind,
                "id": entry_id,
                "status": test_status,
            }
            shared_status_dialog.dialog_text = (
                "精灵%d被%d个角色/资源上下文共享. 标记通过表示你已在全部上下文人工验证. 是否确认?" % [
                    entry_id, contexts.size()
                ]
            )
            shared_status_dialog.popup_centered()
            return
    _apply_test_status(document_kind, entry_id, test_status)

func _confirm_shared_status() -> void:
    if _pending_status_change.is_empty():
        return
    _apply_test_status(
        int(_pending_status_change["kind"]),
        int(_pending_status_change["id"]),
        int(_pending_status_change["status"])
    )
    _pending_status_change.clear()

func _apply_test_status(
    document_kind: int,
    entry_id: int,
    test_status: int
) -> void:
    var edit_error := document.set_test_status(document_kind, entry_id, test_status)
    if edit_error != OK:
        _set_status("状态修改失败: %s" % document.last_error, true)
        return
    _set_status(
        "测试状态已改为%s, 尚未保存." % _test_status_label(test_status),
        false
    )

func _make_field_control(
    document_kind: int,
    entry_id: int,
    path: Array,
    value,
    read_only: bool
) -> Control:
    if value is bool:
        var check := CheckBox.new()
        check.button_pressed = bool(value)
        check.disabled = read_only
        if not read_only:
            check.toggled.connect(func(checked):
                _commit_field(document_kind, entry_id, path, checked)
            )
        return check
    if value is float:
        var spin := SpinBox.new()
        spin.min_value = -1000000.0
        spin.max_value = 1000000.0
        spin.step = 0.001
        spin.value = float(value)
        spin.editable = not read_only
        spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        if not read_only:
            spin.value_changed.connect(func(new_value):
                _commit_field(document_kind, entry_id, path, float(new_value))
            )
        return spin
    var edit := LineEdit.new()
    edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    edit.text = _field_text(value)
    edit.editable = not read_only
    edit.tooltip_text = _path_text(path) + (" (只读)" if read_only else "")
    if not read_only:
        edit.text_submitted.connect(func(_text):
            _commit_line_edit(document_kind, entry_id, path, value, edit)
        )
        edit.focus_exited.connect(func():
            _commit_line_edit(document_kind, entry_id, path, value, edit)
        )
    return edit

func _commit_line_edit(
    document_kind: int,
    entry_id: int,
    path: Array,
    original_value,
    edit: LineEdit
) -> void:
    if not is_instance_valid(edit):
        return
    var parsed := _parse_field_text(edit.text, original_value)
    if parsed.has("error"):
        _set_status(
            "字段%s输入非法: %s" % [_path_text(path), str(parsed["error"])],
            true
        )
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
    path: Array,
    value
) -> void:
    if _building_details:
        return
    var edit_error := document.apply_character_edit(entry_id, path, value) \
        if document_kind == MakeCharacterLosslessYamlDocument.Kind.CHARACTER \
        else document.apply_sprite_edit(entry_id, path, value)
    if edit_error != OK:
        _set_status("编辑失败: %s" % document.last_error, true)
        return
    _set_status(
        "已修改%s, 尚未保存. 时间轴事件位置不会自动随帧列表平移." % _path_text(path),
        false
    )

func _populate_preview_contexts() -> void:
    _preview_contexts.clear()
    context_option.clear()
    var contexts := (
        reference_index.get_character_contexts(current_entry_id)
        if current_document_kind == MakeCharacterLosslessYamlDocument.Kind.CHARACTER
        else reference_index.get_sprite_contexts(current_entry_id)
    )
    var selected_index := -1
    for context in contexts:
        var index := context_option.item_count
        context_option.add_item(str(context["label"]), index)
        _preview_contexts.append(context)
        var context_key := _context_key(context)
        if context_key == current_context_key:
            selected_index = index
        elif selected_index < 0 and int(context["sprite_id"]) == current_sprite_id:
            selected_index = index
    if _preview_contexts.is_empty():
        context_option.add_item("无可预览引用上下文")
        context_option.disabled = true
        current_context_key = ""
        if current_document_kind == MakeCharacterLosslessYamlDocument.Kind.SPRITE:
            current_sprite_id = current_entry_id
        return
    context_option.disabled = false
    if selected_index < 0:
        selected_index = 0
    context_option.select(selected_index)
    var selected_context := _preview_contexts[selected_index]
    current_context_key = _context_key(selected_context)
    current_sprite_id = int(selected_context["sprite_id"])

func _on_context_selected(index: int) -> void:
    if _building_details or index < 0 or index >= _preview_contexts.size():
        return
    var context := _preview_contexts[index]
    current_context_key = _context_key(context)
    current_sprite_id = int(context["sprite_id"])
    _building_details = true
    _clear_children(sprite_section)
    var sprite := document.get_sprite(current_sprite_id)
    if sprite.is_empty():
        _add_section_title(sprite_section, "角色精灵")
        sprite_section.add_child(_new_label("精灵不存在: %d" % current_sprite_id))
    else:
        _build_sprite_section(sprite, current_sprite_id)
    _building_details = false
    _update_preview_sequence()

func _current_context() -> Dictionary:
    if context_option == null or context_option.disabled:
        return {}
    var index := context_option.selected
    if index < 0 or index >= _preview_contexts.size():
        return {}
    return _preview_contexts[index]

func _update_preview_sequence() -> void:
    if not loaded or preview_player == null or current_sprite_id < 0:
        return
    var sprite := document.get_sprite(current_sprite_id)
    var context := _current_context()
    if sprite.is_empty() or context.is_empty() or not assets_loaded:
        preview_player.pause()
        _clear_children(timeline_root)
        _clear_children(sound_buttons)
        frame_status_label.text = "当前精灵没有可用资源上下文, 可编辑配置但不能预览."
        return
    var frame_table = context.get("frame_table") as AssetsConfig.FrameTable
    if frame_table == null:
        preview_player.pause()
        frame_status_label.text = "当前引用上下文找不到唯一PNG或tpsheet资源."
        return
    var direction := direction_option.get_item_text(direction_option.selected)
    var action := action_option.get_item_text(action_option.selected)
    var direction_data = sprite.get(direction)
    if direction_data is not Dictionary or (direction_data as Dictionary).get(action) is not Array:
        preview_player.pause()
        frame_status_label.text = "当前方向动作缺少帧列表."
        return
    var frame_ids: Array[int] = []
    frame_ids.assign((direction_data as Dictionary)[action])
    var fps_data := sprite.get("framesPerSecondByAction", {}) as Dictionary
    var fps := float(fps_data.get(action, 1.0))
    _building_preview = true
    fps_spin.value = fps
    _building_preview = false
    preview_player.play(
        frame_table.get_atlas(),
        frame_table.frame_by_id,
        frame_ids,
        fps,
        loop_check.button_pressed
    )
    if guides_check.button_pressed:
        preview_player.enable_guides()
    else:
        preview_player.disable_guides()
    play_button.text = "暂停"
    _center_preview_player()
    _rebuild_timeline(frame_table, frame_ids, sprite, action)
    _rebuild_sound_buttons(sprite)

func _rebuild_timeline(
    frame_table: AssetsConfig.FrameTable,
    frame_ids: Array[int],
    sprite: Dictionary,
    action: String
) -> void:
    _clear_children(timeline_root)
    var attack_action_frames := sprite.get("attackActionSoundFrameNumberList", []) as Array
    var attack_action_ids := sprite.get("attackActionSoundIdList", []) as Array
    var impact_frames := sprite.get("attackImpactFrameNumberList", []) as Array
    var impact_ids := sprite.get("attackImpactSoundIdList", []) as Array
    var throw_release := int(sprite.get("throwReleaseFrameNumber", 0))
    var throw_sound_frames := sprite.get("throwActionSoundFrameNumberList", []) as Array
    var throw_sound_ids := sprite.get("throwActionSoundIdList", []) as Array
    for index in range(frame_ids.size()):
        var frame_id := frame_ids[index]
        var frame := frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame
        var button := Button.new()
        button.custom_minimum_size = Vector2(106, 122)
        button.toggle_mode = true
        button.button_pressed = index == preview_player.frame_index
        button.text = "%d\n%d" % [index + 1, frame_id]
        if action == "attack":
            var action_event_index := attack_action_frames.find(index + 1)
            var impact_event_index := impact_frames.find(index + 1)
            if action_event_index >= 0 and action_event_index < attack_action_ids.size():
                button.text += "\n动作音:%d" % int(attack_action_ids[action_event_index])
            if impact_event_index >= 0:
                button.text += "\n命中"
                if impact_event_index < impact_ids.size():
                    button.text += ":%d" % int(impact_ids[impact_event_index])
        elif action == "throw":
            if throw_release == index + 1:
                button.text += "\n投射物释放"
            var throw_sound_index := throw_sound_frames.find(index + 1)
            if throw_sound_index >= 0 and throw_sound_index < throw_sound_ids.size():
                button.text += "\n动作音:%d" % int(throw_sound_ids[throw_sound_index])
        if frame != null:
            var texture := AtlasTexture.new()
            texture.atlas = frame_table.get_atlas()
            texture.region = frame.region
            button.icon = texture
            button.expand_icon = true
        button.pressed.connect(func(): preview_player.select_frame(index))
        timeline_root.add_child(button)

func _rebuild_sound_buttons(sprite: Dictionary) -> void:
    _clear_children(sound_buttons)
    sound_buttons.add_child(_new_label("单次试听:"))
    var seen_action: Dictionary = {}
    for key in ["attackActionSoundIdList", "throwActionSoundIdList"]:
        for raw_sound_id in sprite.get(key, []):
            var sound_id := int(raw_sound_id)
            if seen_action.has(sound_id):
                continue
            seen_action[sound_id] = true
            _add_button(
                sound_buttons,
                "动作 %d" % sound_id,
                func(): _play_action_sound(sound_id)
            )
    var seen_impact: Dictionary = {}
    for raw_sound_id in sprite.get("attackImpactSoundIdList", []):
        var sound_id := int(raw_sound_id)
        if seen_impact.has(sound_id):
            continue
        seen_impact[sound_id] = true
        _add_button(
            sound_buttons,
            "命中 %d" % sound_id,
            func(): _play_impact_sound(sound_id)
        )

func _on_preview_frame_entered(frame_number: int, frame_id: int) -> void:
    var context := _current_context()
    var frame_table = context.get("frame_table") as AssetsConfig.FrameTable
    var frame := null if frame_table == null else frame_table.frame_by_id.get(
        frame_id, null
    ) as TexturePackerFrame
    var anchor_text := "-"
    var bounds_text := "-"
    if frame != null:
        anchor_text = "(%d,%d)" % [
            int(frame.anchor_position.x), int(frame.anchor_position.y)
        ]
        bounds_text = "%dx%d" % [
            int(frame.region.size.x), int(frame.region.size.y)
        ]
    frame_status_label.text = (
        "位置 %d/%d | frame_id %d | FPS %.6f | 脚底锚点 %s | 帧边界 %s" % [
            frame_number,
            preview_player.frame_ids.size(),
            frame_id,
            preview_player.speed,
            anchor_text,
            bounds_text,
        ]
    )
    frame_id_spin.value = frame_id
    for index in range(timeline_root.get_child_count()):
        var button := timeline_root.get_child(index) as Button
        if button != null:
            button.set_pressed_no_signal(index == frame_number - 1)
    _play_automatic_frame_sounds(frame_number)

func _play_automatic_frame_sounds(frame_number: int) -> void:
    var action := action_option.get_item_text(action_option.selected)
    var sprite := document.get_sprite(current_sprite_id)
    if action_audio_check.button_pressed:
        var frame_key := ""
        var sound_key := ""
        if action == "attack":
            frame_key = "attackActionSoundFrameNumberList"
            sound_key = "attackActionSoundIdList"
        elif action == "throw":
            frame_key = "throwActionSoundFrameNumberList"
            sound_key = "throwActionSoundIdList"
        if not frame_key.is_empty():
            var frames := sprite.get(frame_key, []) as Array
            var index := frames.find(frame_number)
            var sound_ids := sprite.get(sound_key, []) as Array
            if index >= 0 and index < sound_ids.size():
                _play_action_sound(int(sound_ids[index]))
    if impact_audio_check.button_pressed and action == "attack":
        var frames := sprite.get("attackImpactFrameNumberList", []) as Array
        var index := frames.find(frame_number)
        var sound_ids := sprite.get("attackImpactSoundIdList", []) as Array
        if index >= 0 and index < sound_ids.size():
            _play_impact_sound(int(sound_ids[index]))

func _play_action_sound(sound_id: int) -> void:
    if OriginalAudioCatalog.is_silent_sfx_id(sound_id):
        _set_status("角色动作音效 %s 按原版规则静音." % OriginalAudioCatalog.sfx_option_label(sound_id), false)
        return
    var stream := OriginalAudioCatalog.sfx_stream(sound_id)
    if stream == null:
        _set_status("角色动作音效ID %d没有可播放资源." % sound_id, true)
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
    if preview_player.playing:
        preview_player.pause()
        play_button.text = "播放"
    else:
        preview_player.start()
        play_button.text = "暂停"

func _on_loop_toggled(value: bool) -> void:
    if value:
        preview_player.enable_loop()
    else:
        preview_player.disable_loop()

func _on_guides_toggled(value: bool) -> void:
    if value:
        preview_player.enable_guides()
    else:
        preview_player.disable_guides()

func _on_preview_fps_changed(value: float) -> void:
    if _building_preview or not loaded or current_sprite_id < 0:
        return
    var action := action_option.get_item_text(action_option.selected)
    _commit_field(
        MakeCharacterLosslessYamlDocument.Kind.SPRITE,
        current_sprite_id,
        ["framesPerSecondByAction", action],
        value
    )

func _insert_frame() -> void:
    var frames := _current_frame_ids()
    var index := clampi(preview_player.frame_index + 1, 0, frames.size())
    frames.insert(index, int(frame_id_spin.value))
    _apply_current_frame_ids(frames, index, "插入动画帧")

func _delete_frame() -> void:
    var frames := _current_frame_ids()
    if frames.size() <= 1:
        _set_status("每个方向动作至少保留一帧.", true)
        return
    var index := clampi(preview_player.frame_index, 0, frames.size() - 1)
    frames.remove_at(index)
    _apply_current_frame_ids(frames, mini(index, frames.size() - 1), "删除动画帧")

func _duplicate_frame() -> void:
    var frames := _current_frame_ids()
    if frames.is_empty():
        return
    var index := clampi(preview_player.frame_index, 0, frames.size() - 1)
    frames.insert(index + 1, frames[index])
    _apply_current_frame_ids(frames, index + 1, "复制动画帧")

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
    _apply_current_frame_ids(frames, target, "移动动画帧")

func _paste_frame_list() -> void:
    var parsed := _parse_int_array(DisplayServer.clipboard_get())
    if parsed.has("error") or (parsed.get("value", []) as Array).is_empty():
        _set_status("剪贴板必须是非空的逗号分隔整数帧列表.", true)
        return
    _apply_current_frame_ids(parsed["value"] as Array, 0, "粘贴完整动画帧列表")

func _current_frame_ids() -> Array:
    if current_sprite_id < 0:
        return []
    var sprite := document.get_sprite(current_sprite_id)
    var direction := direction_option.get_item_text(direction_option.selected)
    var action := action_option.get_item_text(action_option.selected)
    return ((sprite.get(direction, {}) as Dictionary).get(action, []) as Array).duplicate()

func _apply_current_frame_ids(
    frames: Array,
    selected_index: int,
    action_name: String
) -> void:
    if _current_context().is_empty():
        _set_status("当前精灵没有资源上下文, 请在配置页编辑帧列表.", true)
        return
    var direction := direction_option.get_item_text(direction_option.selected)
    var action := action_option.get_item_text(action_option.selected)
    var edit_error := document.apply_sprite_edit(
        current_sprite_id,
        [direction, action],
        frames,
        action_name
    )
    if edit_error != OK:
        _set_status("时间轴修改失败: %s" % document.last_error, true)
        return
    _set_status(
        "时间轴已修改. 攻击/Throw事件帧位置不会自动平移, 保存时将严格校验边界.",
        false
    )
    call_deferred("_select_preview_frame", selected_index)

func _select_preview_frame(index: int) -> void:
    preview_player.select_frame(index)

func _center_preview_player() -> void:
    if preview_player != null and preview_panel != null:
        preview_player.position = preview_panel.size * Vector2(0.5, 0.72)

func _jump_to_sprite(sprite_id: int) -> void:
    if document.get_sprite(sprite_id).is_empty():
        _set_status("无法跳转, 精灵不存在: %d" % sprite_id, true)
        return
    view_tabs.current_tab = VIEW_SPRITES
    search_edit.text = ""
    filter_option.select(FILTER_ALL)
    _populate_entry_tree()
    var key := _entry_key(MakeCharacterLosslessYamlDocument.Kind.SPRITE, sprite_id)
    if not _tree_item_by_key.has(key):
        _set_status("无法在全部精灵列表中定位: %d" % sprite_id, true)
        return
    _select_entry(MakeCharacterLosslessYamlDocument.Kind.SPRITE, sprite_id)
    _set_status("已跳转到角色精灵 %d." % sprite_id, false)

func _on_document_data_changed(document_kind: int, _entry_id: int) -> void:
    if document_kind == MakeCharacterLosslessYamlDocument.Kind.SPRITE:
        _compatible_sprite_ids_by_table.clear()
    if reference_index.build(document, asset_catalog) != OK:
        _set_status("引用索引失败: %s" % reference_index.last_error, true)
        return
    _populate_entry_tree()
    _refresh_selection()
    _runtime_export_state_cache.clear()
    _refresh_summary()
    _refresh_action_buttons()

func _refresh_summary() -> void:
    if summary_label == null:
        return
    if not loaded:
        summary_label.text = "尚未加载"
        return
    summary_label.text = "%d个角色 · %d个精灵%s" % [
        (document.get_character_entries()["ordered_ids"] as Array).size(),
        (document.get_sprite_entries()["ordered_ids"] as Array).size(),
        " · 有未保存修改" if document.is_dirty() else "",
    ]

func _refresh_action_buttons() -> void:
    if save_button == null or sync_button == null:
        return
    SHARED_THEME.apply_save_export_buttons(
        save_button,
        sync_button,
        loaded,
        document.is_dirty() if loaded else false,
        _inspect_runtime_export_state() if loaded and not document.is_dirty() else EXPORT_STATE.blocked(),
        _raw_path_details(),
        _runtime_path_details()
    )
    if reload_button != null:
        reload_button.tooltip_text = "重新加载RAW:\n" + _raw_path_details()

func _inspect_runtime_export_state() -> Dictionary:
    if not loaded or document.is_dirty():
        return EXPORT_STATE.blocked()
    if not _runtime_export_state_cache.is_empty():
        return _runtime_export_state_cache
    if document.has_external_change():
        _runtime_export_state_cache = EXPORT_STATE.invalid("角色RAW已被外部修改, 请重新加载后再操作.")
        return _runtime_export_state_cache
    var validation := MakeCharacterValidator.new().validate(document, asset_catalog)
    var errors := validation.get("errors", []) as Array[String]
    if not errors.is_empty():
        _runtime_export_state_cache = EXPORT_STATE.invalid("\n".join(errors))
        return _runtime_export_state_cache
    var rendered := save_transaction.render_runtime_outputs(document)
    if rendered.has("error"):
        _runtime_export_state_cache = EXPORT_STATE.invalid(str(rendered["error"]))
        return _runtime_export_state_cache
    var outputs: Array[Dictionary] = []
    outputs.assign(rendered["outputs"])
    _runtime_export_state_cache = EXPORT_STATE.inspect_yaml_outputs(outputs)
    return _runtime_export_state_cache

func _raw_path_details() -> String:
    return "• %s\n• %s" % [
        ProjectSettings.globalize_path(MakeCharacterEditorDocument.DEFAULT_CHARACTER_PATH).simplify_path(),
        ProjectSettings.globalize_path(MakeCharacterEditorDocument.DEFAULT_SPRITE_PATH).simplify_path(),
    ]

func _runtime_path_details() -> String:
    var paths: Array[String] = []
    for path in save_transaction.runtime_paths():
        paths.append(ProjectSettings.globalize_path(path).simplify_path())
    return "C:\n• %s\n• %s\nS:\n• %s\n• %s" % paths

func _refresh_history_buttons() -> void:
    undo_button.disabled = not document.can_undo()
    redo_button.disabled = not document.can_redo()
    undo_button.tooltip_text = (
        "" if not document.can_undo() else "撤销: %s" % document.get_undo_name()
    )
    redo_button.tooltip_text = (
        "" if not document.can_redo() else "重做: %s" % document.get_redo_name()
    )

func _undo() -> void:
    if not document.undo() and not document.last_error.is_empty():
        _set_status("撤销失败: %s" % document.last_error, true)

func _redo() -> void:
    if not document.redo() and not document.last_error.is_empty():
        _set_status("重做失败: %s" % document.last_error, true)

func _navigate(delta: int) -> void:
    var index := _visible_index()
    if index < 0 or _visible_entries.is_empty():
        return
    var target := _visible_entries[posmod(index + delta, _visible_entries.size())]
    _select_entry(int(target["kind"]), int(target["id"]))

func _navigate_next_untested() -> void:
    if _visible_entries.is_empty():
        return
    var start := maxi(_visible_index(), 0)
    for offset in range(1, _visible_entries.size() + 1):
        var target := _visible_entries[(start + offset) % _visible_entries.size()]
        if _entry_needs_testing(int(target["kind"]), int(target["id"])):
            _select_entry(int(target["kind"]), int(target["id"]))
            return
    _set_status("当前筛选结果中没有未测试条目.", false)

func _visible_index() -> int:
    for index in range(_visible_entries.size()):
        var entry := _visible_entries[index]
        if int(entry["kind"]) == current_document_kind \
            and int(entry["id"]) == current_entry_id:
            return index
    return -1

func _entry_needs_testing(document_kind: int, entry_id: int) -> bool:
    if document_kind == MakeCharacterLosslessYamlDocument.Kind.SPRITE:
        return MakeCharacterEditorDocument.test_status_of(
            document.get_sprite(entry_id)
        ) != MakeCharacterEditorDocument.TEST_STATUS_PASSED
    var character_status := MakeCharacterEditorDocument.test_status_of(
        document.get_character(entry_id)
    )
    var sprite_status := _aggregate_sprite_status_for_character(entry_id)
    return _combined_test_status(
        character_status, sprite_status, true, true
    ) != MakeCharacterEditorDocument.TEST_STATUS_PASSED

func _refresh_raw_yaml() -> void:
    var yaml_document := document.character_yaml \
        if current_document_kind == MakeCharacterLosslessYamlDocument.Kind.CHARACTER \
        else document.sprite_yaml
    raw_original.text = yaml_document.get_entry_source(current_entry_id, false)
    raw_preview.text = yaml_document.get_entry_source(current_entry_id, true)

func _on_detail_tab_changed(tab: int) -> void:
    if tab == DETAIL_RAW_YAML_TAB:
        _refresh_raw_yaml()

func _on_view_tab_changed(_tab: int) -> void:
    current_context_key = ""
    _populate_entry_tree()
    if not _visible_entries.is_empty():
        _select_entry(
            int(_visible_entries[0]["kind"]), int(_visible_entries[0]["id"])
        )

func _request_reload() -> void:
    if document.is_dirty():
        reload_dialog.popup_centered()
    else:
        _reload_now()

func _unhandled_key_input(event: InputEvent) -> void:
    if (
        not visible
        or event is not InputEventKey
        or not (event as InputEventKey).pressed
        or (event as InputEventKey).echo
    ):
        return
    var key_event := event as InputEventKey
    if key_event.ctrl_pressed and key_event.keycode == KEY_S:
        save()
        accept_event()
    elif key_event.ctrl_pressed and key_event.keycode == KEY_Z and key_event.shift_pressed:
        _redo()
        accept_event()
    elif key_event.ctrl_pressed and key_event.keycode == KEY_Z:
        _undo()
        accept_event()
    elif key_event.ctrl_pressed and key_event.keycode == KEY_Y:
        _redo()
        accept_event()

func _context_key(context: Dictionary) -> String:
    return "%d:%d:%s:%d" % [
        int(context.get("kind", -1)),
        int(context.get("character_id", -1)),
        str(context.get("weapon", "")),
        int(context.get("mount_index", -1)),
    ]

func _entry_key(document_kind: int, entry_id: int) -> String:
    return "%d:%d" % [document_kind, entry_id]

func _path_text(path: Array) -> String:
    var parts: Array[String] = []
    for component in path:
        parts.append(str(component))
    return "/".join(parts)

func _select_option_by_id(option: OptionButton, item_id: int) -> void:
    for index in range(option.item_count):
        if option.get_item_id(index) == item_id:
            option.select(index)
            return

func _set_status(message: String, is_error: bool) -> void:
    status_label.text = message
    status_label.add_theme_color_override(
        "font_color", CHARACTER_THEME.message_color(self, is_error)
    )

func _show_error(title: String, message: String) -> void:
    error_dialog.title = title
    error_dialog.dialog_text = message
    error_dialog.popup_centered()

func _add_section_title(parent: VBoxContainer, text: String) -> void:
    var label := Label.new()
    label.text = text
    label.theme_type_variation = &"CharacterSectionTitle"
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
