@tool
class_name MakeTaskRuntimeForm
extends VBoxContainer

signal changed()
signal step_requested(step_id: int)

const PickerScript := preload("res://addons/make_task/ui/reference_picker.gd")
const PreviewPlayerScript := preload("res://addons/make_pet/ui/pet_preview_player.gd")
const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")
const TaskVisualCatalogScript := preload("res://scripts/task/task.visual.catalog.gd")
const CONDITION_NAMES := {
    "characterLevel": "角色等级", "itemPossession": "持有道具或装备", "petPossession": "持有宠物",
    "taskCompleted": "完成任务", "taskRewardsClaimed": "任务奖励已全部领取", "battleVictory": "战斗胜利",
}
const SECONDARY := Color("aab8cb")
const ACCENT := Color("8bd5f7")

var data: Dictionary = {}
var baseline: Dictionary = {}
var fields: Dictionary = {}
var condition_lists: Dictionary = {}
var item_lists: Dictionary = {}
var pet_lists: Dictionary = {}
var npc_checks: Dictionary = {}
var form_tabs: TabContainer
var error_label: Label
var bgm_player: AudioStreamPlayer
var bgm_options: OptionButton
var bgm_play_button: Button
var bgm_stop_button: Button
var preview_players: Array[MakePetPreviewPlayer] = []

var _kind := ""
var _references: MakeTaskEditorReferences
var _task_options: Array[Dictionary] = []
var _reward_options: Array[Dictionary] = []
var _content: HSplitContainer
var _main: VBoxContainer
var _sidebar: VBoxContainer
var _members: VBoxContainer
var _challenge_controls: VBoxContainer
var _preview_stage: Control
var _preview_labels: VBoxContainer
var _preview_bounds: Array[Rect2] = []
var _summary_name: Label
var _summary_description: Label
var _disabled_challenge: Dictionary = {}

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    error_label = _label("", Color("ff8b98"))
    error_label.visible = false
    add_child(error_label)
    _content = HSplitContainer.new()
    _content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    add_child(_content)
    bgm_player = AudioStreamPlayer.new()
    bgm_player.name = "TaskBgmPreviewPlayer"
    bgm_player.finished.connect(stop_preview)
    add_child(bgm_player)
    visibility_changed.connect(func() -> void:
        if not is_visible_in_tree():
            stop_preview()
        for player in preview_players:
            player.set_process(is_visible_in_tree())
    )

func set_references(references: MakeTaskEditorReferences, task_options: Array[Dictionary], reward_options: Array[Dictionary]) -> void:
    _references = references
    _task_options = task_options
    _reward_options = reward_options

func refresh_reference_options() -> void:
    if fields.has("rewardId"):
        (fields["rewardId"] as MakeTaskReferencePicker).configure("奖励包", _reward_options, int(data.get("rewardId", 0)))
    for field_name in condition_lists:
        _rebuild_conditions(str(field_name))

# 控件只修改当前对象的副本. 切换对象或保存时由主编辑器提交, 输入不完整时仍保留原位置和内容.
func edit_entry(kind: String, entry: Dictionary) -> void:
    stop_preview()
    data = entry.duplicate(true)
    baseline = entry.duplicate(true)
    _kind = kind
    fields.clear()
    condition_lists.clear()
    item_lists.clear()
    pet_lists.clear()
    npc_checks.clear()
    preview_players.clear()
    _preview_bounds.clear()
    form_tabs = null
    bgm_options = null
    bgm_play_button = null
    bgm_stop_button = null
    _preview_stage = null
    _preview_labels = null
    _summary_name = null
    _summary_description = null
    _disabled_challenge = {}
    _clear(_content)
    set_validation_error("")
    if data.is_empty():
        var empty := _label("从左侧选择一个条目, 或点击新增开始配置.", SECONDARY)
        empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        _content.add_child(empty)
        return
    _main = _scroll_column(_content, 420)
    _sidebar = _scroll_column(_content, 310)
    if kind == "task":
        _build_task()
    elif kind == "step":
        _build_step()
    else:
        _build_reward()

func is_dirty() -> bool:
    return data != baseline

func accept_changes() -> void:
    baseline = data.duplicate(true)

func set_validation_error(message: String) -> void:
    error_label.text = message
    error_label.visible = not message.is_empty()

func _build_task() -> void:
    var info := _section(_main, "任务信息", "任务名称和说明会展示给玩家.")
    _build_identity(info, "任务")
    var flags := HBoxContainer.new()
    info.add_child(flags)
    var main_check := CheckBox.new()
    main_check.text = "主线任务"
    main_check.button_pressed = bool(data.get("isMain", false))
    main_check.toggled.connect(func(value: bool) -> void: _set_field("isMain", value))
    fields["isMain"] = main_check
    flags.add_child(main_check)
    var repeatable_check := CheckBox.new()
    repeatable_check.text = "完成后自动开始下一轮"
    repeatable_check.button_pressed = bool(data.get("repeatable", false))
    repeatable_check.toggled.connect(func(value: bool) -> void: _set_field("repeatable", value))
    fields["repeatable"] = repeatable_check
    flags.add_child(repeatable_check)
    flags.add_child(_label("显示顺序", SECONDARY))
    var sort_spin := _spin(-2_147_483_648, 2_147_483_647, int(data.get("sort", 0)))
    sort_spin.custom_minimum_size.x = 110
    sort_spin.value_changed.connect(func(value: float) -> void: _set_field("sort", int(value)))
    fields["sort"] = sort_spin
    flags.add_child(sort_spin)
    var presentation := _section(_main, "NPC、对话与地图入口", "NPC 使用静态帧; 接取对话和进入地图按钮会显示在玩家任务详情中.")
    var npc_data := data.get("npc", {}) as Dictionary
    var npc_name := LineEdit.new()
    npc_name.text = str(npc_data.get("name", ""))
    npc_name.placeholder_text = "NPC 名称"
    npc_name.text_changed.connect(func(value: String) -> void: _set_nested_field("npc", "name", value))
    _field(presentation, "NPC 名称", npc_name)
    var npc_frame := _spin(1, 4_294_967_295, int(npc_data.get("frameId", 1)))
    npc_frame.value_changed.connect(func(value: float) -> void:
        _set_nested_field("npc", "frameId", int(value))
        _refresh_static_npc_preview()
    )
    fields["npcFrameId"] = npc_frame
    _field(presentation, "NPC PNG 帧编号", npc_frame)
    var offer_dialogue := _text_area(str((data.get("dialogue", {}) as Dictionary).get("offer", "")), 145)
    offer_dialogue.text_changed.connect(func() -> void: _set_nested_field("dialogue", "offer", offer_dialogue.text))
    _field(presentation, "接取前对话", offer_dialogue)
    var navigation_data := data.get("navigation", {}) as Dictionary
    var map_id := _spin(1, 4_294_967_295, int(navigation_data.get("mapId", 1)))
    map_id.value_changed.connect(func(value: float) -> void: _set_nested_field("navigation", "mapId", int(value)))
    _field(presentation, "目标地图 ID", map_id)
    var map_label := LineEdit.new()
    map_label.text = str(navigation_data.get("label", ""))
    map_label.placeholder_text = "进入目标地图"
    map_label.text_changed.connect(func(value: String) -> void: _set_nested_field("navigation", "label", value))
    _field(presentation, "地图按钮文字", map_label)
    _build_conditions(_section(_main, "接取条件", "所有条件同时满足后, 玩家才能接取. 留空表示无额外限制."), "acceptConditions")
    _build_summary("任务概览")
    var npc_preview_box := _section(_sidebar, "卡坦静态形象")
    var npc_preview := TextureRect.new()
    npc_preview.name = "TaskNpcStaticPreview"
    npc_preview.custom_minimum_size = Vector2(280, 190)
    npc_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    npc_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    npc_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    fields["npcStaticPreview"] = npc_preview
    npc_preview_box.add_child(npc_preview)
    _refresh_static_npc_preview()
    var steps := _section(_sidebar, "任务步骤", "按下列顺序依次推进. 点击步骤进入配置.")
    for step in data["steps"]:
        var button := _button(steps, "%02d   %s  →" % [int(step["id"]), str(step["name"])], step_requested.emit.bind(int(step["id"])))
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.clip_text = true
        button.tooltip_text = str(step["description"])
    _sidebar.add_child(_label("新增和删除步骤请使用左侧按钮.", SECONDARY))

func _build_step() -> void:
    form_tabs = TabContainer.new()
    form_tabs.custom_minimum_size.y = 560
    form_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    form_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _main.add_child(form_tabs)
    form_tabs.tab_changed.connect(func(_index: int) -> void: stop_preview())
    var info := _tab("基本信息")
    _build_identity(_section(info, "步骤信息", "名称和说明会显示在玩家的任务详情中."), "步骤")
    var dialogue_box := _section(info, "原版对话", "进行中、满足交付条件、提交后待领奖时分别显示.")
    for dialogue_field in ["active", "ready", "completed"]:
        var dialogue_data := data.get("dialogue", {}) as Dictionary
        var dialogue_edit := _text_area(str(dialogue_data.get(dialogue_field, "")), 110)
        dialogue_edit.text_changed.connect(func() -> void: _set_nested_field("dialogue", dialogue_field, dialogue_edit.text))
        _field(dialogue_box, {"active": "进行中", "ready": "可交付", "completed": "提交完成"}[dialogue_field], dialogue_edit)
    var rules := _tab("条件与奖励")
    var mode_box := _section(rules, "完成方式")
    var mode := OptionButton.new()
    mode.add_item("自动完成")
    mode.add_item("玩家主动提交")
    mode.select(1 if str(data.get("completionMode", "automatic")) == "submit" else 0)
    mode.item_selected.connect(func(index: int) -> void:
        _set_field("completionMode", "submit" if index == 1 else "automatic")
    )
    fields["completionMode"] = mode
    _field(mode_box, "完成方式", mode)
    _build_conditions(_section(rules, "开始条件", "前一步完成后, 还需满足这些条件. 留空表示立即开始."), "startConditions")
    _build_conditions(_section(rules, "完成条件", "所有条件同时满足. 战斗胜利只能用于自动完成."), "completionConditions")
    var reward_box := _section(rules, "完成奖励与提交消耗")
    var reward_picker := _picker("奖励包", _reward_options, int(data.get("rewardId", 0)))
    reward_picker.value_changed.connect(func(id: int) -> void: _set_field("rewardId", id))
    fields["rewardId"] = reward_picker
    _field(reward_box, "奖励包", reward_picker)
    reward_box.add_child(_label("提交消耗只用于玩家主动提交的步骤.", SECONDARY))
    _build_items(reward_box, "consumeItems")
    _build_pets(reward_box, "consumePets", false)

    var challenge_page := _tab("挑战配置")
    var box := _section(challenge_page, "挑战入口", "选择敌群, 再勾选展示给玩家的 NPC 形象.")
    var enabled := CheckBox.new()
    enabled.text = "在此步骤显示挑战入口"
    enabled.button_pressed = data.has("challenge")
    enabled.toggled.connect(_on_challenge_toggled)
    fields["challengeEnabled"] = enabled
    box.add_child(enabled)
    _challenge_controls = VBoxContainer.new()
    _challenge_controls.add_theme_constant_override("separation", 12)
    box.add_child(_challenge_controls)
    _build_summary("玩家看到的挑战形象")
    var preview := _section(_sidebar, "NPC 站立预览")
    _preview_stage = Control.new()
    _preview_stage.name = "NpcPreviewStage"
    _preview_stage.custom_minimum_size = Vector2(280, 210)
    _preview_stage.clip_contents = true
    _preview_stage.resized.connect(_layout_previews)
    preview.add_child(_preview_stage)
    _preview_labels = VBoxContainer.new()
    preview.add_child(_preview_labels)
    _build_music(_section(_sidebar, "战斗音乐", "选择后点击试听. 切换页面会自动停止."))
    _rebuild_challenge()
    form_tabs.current_tab = 2 if data.has("challenge") else 0

func _build_reward() -> void:
    var box := _section(_main, "奖励包信息", "同一奖励包可以被多个任务步骤引用.")
    var name_edit := LineEdit.new()
    name_edit.text = str(data["name"])
    name_edit.text_changed.connect(func(value: String) -> void: _set_field("name", value))
    fields["name"] = name_edit
    _field(box, "奖励包名称", name_edit)
    box.add_child(_label("奖励包 ID: %d" % int(data["id"]), SECONDARY))
    var rewards := _section(_main, "奖励内容", "可发放普通道具、首饰或1级随机品质宠物.")
    _build_items(rewards, "items")
    _build_pets(rewards, "pets", true)
    _build_summary("奖励包概览")
    _sidebar.add_child(_label("保存奖励包后, 在任务步骤的条件与奖励页选择它. 已领取的历史奖励不会重复发放.", SECONDARY))

func _build_identity(parent: VBoxContainer, label_text: String) -> void:
    var name_edit := LineEdit.new()
    name_edit.text = str(data.get("name", ""))
    name_edit.placeholder_text = "请输入%s名称" % label_text
    name_edit.text_changed.connect(func(value: String) -> void: _set_field("name", value))
    fields["name"] = name_edit
    _field(parent, label_text + "名称", name_edit)
    var description := TextEdit.new()
    description.text = str(data.get("description", ""))
    description.custom_minimum_size.y = 110
    description.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    description.text_changed.connect(func() -> void: _set_field("description", description.text))
    fields["description"] = description
    _field(parent, "说明", description)
    parent.add_child(_label("%s ID: %d" % [label_text, int(data["id"])], SECONDARY))

func _build_summary(title: String) -> void:
    var box := _section(_sidebar, title)
    _summary_name = _label(str(data.get("name", "")), ACCENT, 19)
    box.add_child(_summary_name)
    _summary_description = _label(str(data.get("description", "选择左侧字段开始编辑.")), SECONDARY)
    box.add_child(_summary_description)

func _build_conditions(parent: VBoxContainer, field_name: String) -> void:
    var list := VBoxContainer.new()
    list.add_theme_constant_override("separation", 8)
    parent.add_child(list)
    condition_lists[field_name] = list
    _button(parent, "+ 添加条件", func() -> void:
        if not data.has(field_name):
            data[field_name] = []
        data[field_name].append({"kind": "characterLevel", "level": 1})
        _rebuild_conditions(field_name)
        _emit_changed()
    )
    _rebuild_conditions(field_name)

func _rebuild_conditions(field_name: String) -> void:
    var list := condition_lists[field_name] as VBoxContainer
    _clear(list)
    var conditions := data.get(field_name, []) as Array
    if conditions.is_empty():
        list.add_child(_label("尚未添加条件", SECONDARY))
    for index in range(conditions.size()):
        var condition := conditions[index] as Dictionary
        var card := _section(list, "")
        var row := HBoxContainer.new()
        card.add_child(row)
        var kind_option := OptionButton.new()
        kind_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        for kind in CONDITION_NAMES:
            if kind == "battleVictory" and field_name != "completionConditions":
                continue
            kind_option.add_item(str(CONDITION_NAMES[kind]))
            kind_option.set_item_metadata(kind_option.item_count - 1, kind)
            if str(condition["kind"]) == kind:
                kind_option.select(kind_option.item_count - 1)
        kind_option.item_selected.connect(func(option_index: int) -> void:
            var kind := str(kind_option.get_item_metadata(option_index))
            var next := {"kind": kind}
            match kind:
                "characterLevel": next["level"] = 1
                "itemPossession": next.merge({"itemId": 0, "quantity": 1})
                "petPossession": next.merge({"petId": 0, "level": 25, "quantity": 1})
                "taskCompleted", "taskRewardsClaimed": next["taskId"] = 0
                "battleVictory": next["enemyGroupId"] = 0
            conditions[index] = next
            _rebuild_conditions(field_name)
            _emit_changed()
        )
        row.add_child(kind_option)
        _button(row, "移除", func() -> void:
            conditions.remove_at(index)
            _rebuild_conditions(field_name)
            _emit_changed()
        )
        var parameters := HBoxContainer.new()
        card.add_child(parameters)
        match str(condition["kind"]):
            "characterLevel":
                parameters.add_child(_label("角色等级至少", SECONDARY))
                var level := _spin(1, 140, int(condition["level"]))
                level.value_changed.connect(func(value: float) -> void:
                    condition["level"] = int(value)
                    _emit_changed()
                )
                parameters.add_child(level)
                parameters.add_child(_label("级", SECONDARY))
            "itemPossession":
                _condition_picker(parameters, condition, "itemId", "道具", _references.get_options("items"))
                var quantity := _quantity_input(condition["quantity"], func(value: Variant) -> void:
                    condition["quantity"] = value
                    _emit_changed()
                )
                parameters.add_child(quantity)
            "petPossession":
                _condition_picker(parameters, condition, "petId", "宠物", _references.get_options("pets"))
                var level := _spin(1, 140, int(condition["level"]))
                level.value_changed.connect(func(value: float) -> void:
                    condition["level"] = int(value)
                    _emit_changed()
                )
                parameters.add_child(level)
                var quantity := _quantity_input(condition["quantity"], func(value: Variant) -> void:
                    condition["quantity"] = value
                    _emit_changed()
                )
                parameters.add_child(quantity)
                _add_editor_pet_preview(card, int(condition["petId"]))
            "taskCompleted", "taskRewardsClaimed":
                _condition_picker(parameters, condition, "taskId", "任务", _task_options)
            "battleVictory":
                _condition_picker(parameters, condition, "enemyGroupId", "敌群", _references.get_options("enemies"))

func _condition_picker(parent: Node, condition: Dictionary, field_name: String, title: String, options: Array[Dictionary]) -> void:
    var picker := _picker(title, options, int(condition[field_name]))
    picker.value_changed.connect(func(id: int) -> void:
        condition[field_name] = id
        _emit_changed()
    )
    parent.add_child(picker)

func _build_items(parent: VBoxContainer, field_name: String) -> void:
    var list := VBoxContainer.new()
    list.add_theme_constant_override("separation", 8)
    parent.add_child(list)
    item_lists[field_name] = list
    _button(parent, "+ 添加物品", func() -> void:
        if not data.has(field_name):
            data[field_name] = []
        data[field_name].append({"itemId": 0, "quantity": 1})
        _rebuild_items(field_name)
        _emit_changed()
    )
    _rebuild_items(field_name)

func _rebuild_items(field_name: String) -> void:
    var list := item_lists[field_name] as VBoxContainer
    _clear(list)
    var items := data.get(field_name, []) as Array
    if items.is_empty():
        list.add_child(_label("尚未添加物品", SECONDARY))
    for index in range(items.size()):
        var item := items[index] as Dictionary
        var row := HBoxContainer.new()
        list.add_child(row)
        var picker := _picker("道具或资产", _references.get_options("items"), int(item["itemId"]))
        picker.value_changed.connect(func(id: int) -> void:
            item["itemId"] = id
            _emit_changed()
        )
        row.add_child(picker)
        var quantity := _quantity_input(item["quantity"], func(value: Variant) -> void:
            item["quantity"] = value
            _emit_changed()
        )
        row.add_child(quantity)
        _button(row, "移除", func() -> void:
            items.remove_at(index)
            _rebuild_items(field_name)
            _emit_changed()
        )

func _build_pets(parent: VBoxContainer, field_name: String, reward_pets: bool) -> void:
    var list := VBoxContainer.new()
    list.add_theme_constant_override("separation", 8)
    parent.add_child(list)
    pet_lists[field_name] = {"list": list, "reward": reward_pets}
    _button(parent, "+ 添加宠物", func() -> void:
        if not data.has(field_name):
            data[field_name] = []
        var pet := {"petId": 0, "level": 1 if reward_pets else 25, "quantity": 1}
        if reward_pets:
            pet["grade"] = "random"
        data[field_name].append(pet)
        _rebuild_pets(field_name)
        _emit_changed()
    )
    _rebuild_pets(field_name)

func _rebuild_pets(field_name: String) -> void:
    var state := pet_lists[field_name] as Dictionary
    var list := state["list"] as VBoxContainer
    var reward_pets := bool(state["reward"])
    _clear(list)
    var pets := data.get(field_name, []) as Array
    if pets.is_empty():
        list.add_child(_label("尚未添加宠物", SECONDARY))
    for index in range(pets.size()):
        var pet := pets[index] as Dictionary
        var card := _section(list, "")
        var row := HBoxContainer.new()
        card.add_child(row)
        var picker := _picker("宠物", _references.get_options("pets"), int(pet["petId"]))
        picker.value_changed.connect(func(id: int) -> void:
            pet["petId"] = id
            _rebuild_pets(field_name)
            _emit_changed()
        )
        row.add_child(picker)
        var level := _spin(1, 140, int(pet["level"]))
        level.tooltip_text = "等级"
        level.value_changed.connect(func(value: float) -> void:
            pet["level"] = int(value)
            _emit_changed()
        )
        row.add_child(level)
        var quantity := _quantity_input(pet["quantity"], func(value: Variant) -> void:
            pet["quantity"] = value
            _emit_changed()
        )
        row.add_child(quantity)
        _button(row, "移除", func() -> void:
            pets.remove_at(index)
            _rebuild_pets(field_name)
            _emit_changed()
        )
        if reward_pets:
            card.add_child(_label("品质: 随机", ACCENT))
        _add_editor_pet_preview(card, int(pet["petId"]))

func _add_editor_pet_preview(parent: VBoxContainer, pet_id: int) -> void:
    if pet_id <= 0:
        return
    var preview := _references.get_preview(pet_id)
    if preview.has("error"):
        parent.add_child(_label(str(preview["error"]), Color("ff8b98")))
        return
    var table := preview["table"] as AssetsConfig.FrameTable
    var frames: Array[int] = []
    frames.assign(preview["frames"])
    var area := Control.new()
    area.custom_minimum_size = Vector2(120, 110)
    area.clip_contents = true
    parent.add_child(area)
    var player := PreviewPlayerScript.new() as MakePetPreviewPlayer
    player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    area.add_child(player)
    player.play(table.get_atlas(), table.frame_by_id, frames, float(preview["fps"]), true)
    player.disable_guides()
    player.set_process(is_visible_in_tree())
    var bounds := Rect2()
    for frame_id in frames:
        var frame = table.frame_by_id[frame_id]
        var frame_bounds := Rect2(-frame.anchor_position, frame.region.size)
        bounds = frame_bounds if bounds.size == Vector2.ZERO else bounds.merge(frame_bounds)
    area.resized.connect(_layout_editor_pet_preview.bind(area, player, bounds))
    _layout_editor_pet_preview.call_deferred(area, player, bounds)

func _layout_editor_pet_preview(area: Control, player: MakePetPreviewPlayer, bounds: Rect2) -> void:
    if not is_instance_valid(area) or not is_instance_valid(player) or bounds.size == Vector2.ZERO:
        return
    var scale_value := minf(1.0, minf(area.size.x / maxf(bounds.size.x, 1.0), area.size.y / maxf(bounds.size.y, 1.0)))
    player.scale = Vector2.ONE * scale_value
    player.position = Vector2(area.size.x * 0.5 - bounds.get_center().x * scale_value, area.size.y - bounds.end.y * scale_value)

func _on_challenge_toggled(enabled: bool) -> void:
    stop_preview()
    if enabled:
        data["challenge"] = _disabled_challenge.duplicate(true) if not _disabled_challenge.is_empty() else {
            "enemyGroupId": 0, "npcPetIds": [], "battleBgmIndex": 5,
        }
        data["completionMode"] = "automatic"
        (fields["completionMode"] as OptionButton).select(0)
    else:
        _disabled_challenge = (data["challenge"] as Dictionary).duplicate(true)
        data.erase("challenge")
    _rebuild_challenge()
    _emit_changed()

func _rebuild_challenge() -> void:
    _clear(_challenge_controls)
    npc_checks.clear()
    _challenge_controls.visible = data.has("challenge")
    if data.has("challenge"):
        var challenge := data["challenge"] as Dictionary
        var enemy_picker := _picker("敌群", _references.get_options("enemies"), int(challenge["enemyGroupId"]))
        enemy_picker.value_changed.connect(_on_enemy_selected)
        fields["enemyGroupId"] = enemy_picker
        _field(_challenge_controls, "挑战敌群", enemy_picker)
        _challenge_controls.add_child(_label("选择敌群会同步本步骤的战斗胜利条件. 展示形象按勾选顺序排列.", SECONDARY))
        _members = VBoxContainer.new()
        _members.add_theme_constant_override("separation", 7)
        _challenge_controls.add_child(_members)
        _rebuild_members()
        _select_music(int(challenge["battleBgmIndex"]))
    bgm_options.disabled = not data.has("challenge")
    bgm_play_button.disabled = not data.has("challenge") or not OriginalAudioCatalog.has_bgm_index(_current_bgm_index())
    _refresh_npc_preview()

# 敌群与挑战胜利条件使用同一选择, 避免用户重复填写同一个引用.
# 已选形象只保留新敌群中仍存在的成员, 其余由用户重新勾选.
func _on_enemy_selected(enemy_id: int) -> void:
    var challenge := data["challenge"] as Dictionary
    var previous_id := int(challenge["enemyGroupId"])
    challenge["enemyGroupId"] = enemy_id
    var matched := false
    for condition in data["completionConditions"]:
        if condition["kind"] == "battleVictory" and int(condition["enemyGroupId"]) == previous_id:
            condition["enemyGroupId"] = enemy_id
            matched = true
    if not matched:
        data["completionConditions"].append({"kind": "battleVictory", "enemyGroupId": enemy_id})
    var member_ids := _references.get_enemy_pet_ids(enemy_id)
    var selected: Array = []
    for pet_id in challenge["npcPetIds"]:
        if member_ids.has(int(pet_id)):
            selected.append(int(pet_id))
    challenge["npcPetIds"] = selected
    _rebuild_conditions("completionConditions")
    _rebuild_members()
    _refresh_npc_preview()
    _emit_changed()

func _rebuild_members() -> void:
    _clear(_members)
    npc_checks.clear()
    var challenge := data["challenge"] as Dictionary
    var selected := challenge["npcPetIds"] as Array
    var member_ids := _references.get_enemy_pet_ids(int(challenge["enemyGroupId"]))
    var ordered: Array = selected.duplicate()
    for pet_id in member_ids:
        if not ordered.has(pet_id):
            ordered.append(pet_id)
    if ordered.is_empty():
        _members.add_child(_label("先选择敌群, 再勾选展示形象.", SECONDARY))
    for raw_id in ordered:
        var pet_id := int(raw_id)
        var selected_index := selected.find(pet_id)
        var row := HBoxContainer.new()
        _members.add_child(row)
        var check := CheckBox.new()
        check.text = ("%d. " % (selected_index + 1) if selected_index >= 0 else "") + _references.get_pet_name(pet_id)
        check.tooltip_text = "%d · %s" % [pet_id, _references.get_level_text(int(challenge["enemyGroupId"]), pet_id)]
        check.clip_text = true
        check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        check.button_pressed = selected_index >= 0
        if not member_ids.has(pet_id):
            check.modulate = Color("ff8b98")
            check.tooltip_text += "\n此形象不属于当前敌群, 请取消勾选."
        check.toggled.connect(func(value: bool) -> void:
            if value:
                selected.append(pet_id)
            else:
                selected.erase(pet_id)
            _rebuild_members()
            _refresh_npc_preview()
            _emit_changed()
        )
        npc_checks[pet_id] = check
        row.add_child(check)
        if selected_index >= 0:
            var up := _button(row, "↑", _move_npc.bind(selected_index, -1))
            up.disabled = selected_index == 0
            up.tooltip_text = "向前排列"
            var down := _button(row, "↓", _move_npc.bind(selected_index, 1))
            down.disabled = selected_index == selected.size() - 1
            down.tooltip_text = "向后排列"

func _move_npc(index: int, direction: int) -> void:
    var selected := data["challenge"]["npcPetIds"] as Array
    var target := index + direction
    if target < 0 or target >= selected.size():
        return
    var pet_id = selected[index]
    selected[index] = selected[target]
    selected[target] = pet_id
    _rebuild_members()
    _refresh_npc_preview()
    _emit_changed()

func _build_music(parent: VBoxContainer) -> void:
    bgm_options = OptionButton.new()
    bgm_options.fit_to_longest_item = false
    bgm_options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for index in range(OriginalAudioCatalog.BGM_STREAMS.size()):
        var stream := OriginalAudioCatalog.bgm_stream(index)
        bgm_options.add_item("%02d · %s" % [index, stream.resource_path.get_file()], index)
    bgm_options.item_selected.connect(func(index: int) -> void:
        if data.has("challenge"):
            data["challenge"]["battleBgmIndex"] = bgm_options.get_item_id(index)
            bgm_play_button.disabled = false
            _emit_changed()
    )
    fields["battleBgmIndex"] = bgm_options
    parent.add_child(bgm_options)
    var row := HBoxContainer.new()
    parent.add_child(row)
    bgm_play_button = _button(row, "▶ 试听", play_preview)
    bgm_play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bgm_stop_button = _button(row, "■ 停止", stop_preview)
    bgm_stop_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bgm_stop_button.disabled = true

func _select_music(index: int) -> void:
    if OriginalAudioCatalog.has_bgm_index(index):
        bgm_options.select(bgm_options.get_item_index(index))
    else:
        bgm_options.add_item("索引不存在 · %d" % index, index)
        bgm_options.select(bgm_options.item_count - 1)

func _current_bgm_index() -> int:
    return int((data.get("challenge", {}) as Dictionary).get("battleBgmIndex", -1))

func play_preview() -> void:
    stop_preview()
    var index := _current_bgm_index()
    if not is_visible_in_tree() or not OriginalAudioCatalog.has_bgm_index(index):
        return
    bgm_player.stream = OriginalAudioCatalog.bgm_stream(index)
    bgm_player.play()
    bgm_stop_button.disabled = false

func stop_preview() -> void:
    if bgm_player != null:
        bgm_player.stop()
        bgm_player.stream = null
    if bgm_stop_button != null:
        bgm_stop_button.disabled = true

func _refresh_npc_preview() -> void:
    preview_players.clear()
    _preview_bounds.clear()
    _clear(_preview_stage)
    _clear(_preview_labels)
    var challenge := data.get("challenge", {}) as Dictionary
    if challenge.is_empty() or (challenge.get("npcPetIds", []) as Array).is_empty():
        _preview_labels.add_child(_label("勾选形象后在此预览.", SECONDARY))
        return
    for pet_id in challenge["npcPetIds"]:
        var preview := _references.get_preview(int(pet_id))
        _preview_labels.add_child(_label("%s   %s" % [_references.get_pet_name(int(pet_id)), _references.get_level_text(int(challenge["enemyGroupId"]), int(pet_id))], SECONDARY))
        if preview.has("error"):
            _preview_labels.add_child(_label(str(preview["error"]), Color("ff8b98")))
            continue
        var table := preview["table"] as AssetsConfig.FrameTable
        var frames: Array[int] = []
        frames.assign(preview["frames"])
        var player := PreviewPlayerScript.new() as MakePetPreviewPlayer
        player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        _preview_stage.add_child(player)
        player.play(table.get_atlas(), table.frame_by_id, frames, float(preview["fps"]), true)
        player.disable_guides()
        player.set_process(is_visible_in_tree())
        preview_players.append(player)
        var bounds := Rect2()
        for frame_id in frames:
            var frame := table.frame_by_id[frame_id]
            var rect := Rect2(-frame.anchor_position, frame.region.size)
            bounds = rect if bounds.size == Vector2.ZERO else bounds.merge(rect)
        _preview_bounds.append(bounds)
    _layout_previews.call_deferred()

# 所有形象共用锚点基线, 只按整组包围盒缩放, 防止长武器或不同帧尺寸改变脚底位置.
func _layout_previews() -> void:
    if _preview_stage == null or preview_players.is_empty():
        return
    var total_width := 12.0 * (preview_players.size() - 1)
    var top := 0.0
    var bottom := 0.0
    for bounds in _preview_bounds:
        total_width += bounds.size.x
        top = minf(top, bounds.position.y)
        bottom = maxf(bottom, bounds.end.y)
    var scale_value := minf(1.0, minf((_preview_stage.size.x - 12.0) / maxf(total_width, 1.0), (_preview_stage.size.y - 24.0) / maxf(bottom - top, 1.0)))
    var cursor := (_preview_stage.size.x - total_width * scale_value) * 0.5
    var baseline_y := _preview_stage.size.y - 12.0 - bottom * scale_value
    for index in range(preview_players.size()):
        var bounds := _preview_bounds[index]
        preview_players[index].scale = Vector2.ONE * scale_value
        preview_players[index].position = Vector2(cursor - bounds.position.x * scale_value, baseline_y)
        cursor += (bounds.size.x + 12.0) * scale_value

func _set_field(field_name: String, value: Variant) -> void:
    data[field_name] = value
    _emit_changed()

func _set_nested_field(group_name: String, field_name: String, value: Variant) -> void:
    if data.get(group_name) is not Dictionary:
        data[group_name] = {}
    (data[group_name] as Dictionary)[field_name] = value
    _emit_changed()

func _refresh_static_npc_preview() -> void:
    var preview = fields.get("npcStaticPreview") as TextureRect
    if preview == null:
        return
    var frame_id := int((data.get("npc", {}) as Dictionary).get("frameId", 0))
    preview.texture = TaskVisualCatalogScript.get_static_npc_texture(frame_id)
    preview.tooltip_text = "PNG 帧编号: %d" % frame_id

func _emit_changed() -> void:
    stop_preview()
    if _summary_name != null:
        _summary_name.text = str(data.get("name", ""))
    if _summary_description != null and data.has("description"):
        _summary_description.text = str(data["description"])
    changed.emit()

func _tab(title: String) -> VBoxContainer:
    var scroll := ScrollContainer.new()
    scroll.name = title
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    form_tabs.add_child(scroll)
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    scroll.add_child(column)
    return column

func _scroll_column(parent: Node, minimum_width: float) -> VBoxContainer:
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size.x = minimum_width
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    parent.add_child(scroll)
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    scroll.add_child(column)
    return column

func _section(parent: Node, title: String, hint: String = "") -> VBoxContainer:
    var panel := PanelContainer.new()
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var style := StyleBoxFlat.new()
    style.bg_color = Color("272e3c")
    style.border_color = Color("3c485b")
    style.set_border_width_all(1)
    style.set_corner_radius_all(6)
    style.content_margin_left = 14
    style.content_margin_right = 14
    style.content_margin_top = 12
    style.content_margin_bottom = 12
    panel.add_theme_stylebox_override("panel", style)
    parent.add_child(panel)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 10)
    panel.add_child(content)
    if not title.is_empty():
        content.add_child(_label(title, ACCENT, 17))
    if not hint.is_empty():
        content.add_child(_label(hint, SECONDARY, 13))
    return content

func _field(parent: Node, caption: String, control: Control) -> void:
    parent.add_child(_label(caption, SECONDARY, 14))
    control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if control is LineEdit or control is OptionButton:
        control.custom_minimum_size.y = 34
    parent.add_child(control)

func _label(text: String, color: Color = Color.WHITE, font_size: int = 14) -> Label:
    var label := Label.new()
    label.text = text
    label.modulate = color
    label.add_theme_font_size_override("font_size", font_size)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return label

func _button(parent: Node, text: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size.y = 32
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _spin(minimum: int, maximum: int, value: int) -> SpinBox:
    var spin := SpinBox.new()
    spin.min_value = minimum
    spin.max_value = maximum
    spin.step = 1
    spin.value = value
    spin.custom_minimum_size = Vector2(105, 32)
    return spin

# 数量不经过 SpinBox 的浮点值, 保留现有配置整数精度. 不完整或溢出的输入留在草稿中交给校验提示.
func _quantity_input(value: Variant, on_change: Callable) -> LineEdit:
    var edit := LineEdit.new()
    edit.text = str(value)
    edit.placeholder_text = "数量"
    edit.tooltip_text = "数量, 请输入正整数"
    edit.custom_minimum_size = Vector2(105, 32)
    edit.text_changed.connect(func(text: String) -> void:
        var trimmed := text.strip_edges()
        var in_range := trimmed.length() < 19 or (trimmed.length() == 19 and trimmed <= "9223372036854775807")
        if in_range and trimmed.is_valid_int():
            var number := trimmed.to_int()
            if str(number) == trimmed:
                on_change.call(number)
                return
        on_change.call(text)
    )
    return edit

func _text_area(value: String, minimum_height: float) -> TextEdit:
    var edit := TextEdit.new()
    edit.text = value
    edit.custom_minimum_size.y = minimum_height
    edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    return edit

func _picker(caption: String, options: Array[Dictionary], value: int) -> MakeTaskReferencePicker:
    var picker := PickerScript.new() as MakeTaskReferencePicker
    picker.configure(caption, options, value)
    return picker

func _clear(parent: Node) -> void:
    for child in parent.get_children():
        parent.remove_child(child)
        child.queue_free()
