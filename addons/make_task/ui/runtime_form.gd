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
    "taskCompleted": "完成任务", "taskRewardsClaimed": "任务奖励已全部领取",
    "anyTaskRewardsClaimed": "任一任务奖励已全部领取", "battleVictory": "战斗胜利",
}
const SECONDARY := Color("806A50")
const ACCENT := Color("276E68")
const ERROR := Color("B85F43")
const DIRECTION_LABELS := {"up": "上", "upright": "右上", "right": "右", "downright": "右下", "down": "下", "downleft": "左下", "left": "左", "upleft": "左上"}
const PET_ACTION_LABELS := {"attack": "攻击", "faint": "倒地", "hurt": "受伤", "defense": "防御", "stand": "站立", "walk": "行走"}
const CHARACTER_ACTION_LABELS := {"attack": "攻击", "wave": "挥手", "faint": "倒地", "hurt": "受伤", "defense": "防御", "sad": "悲伤", "angry": "生气", "sit": "坐下", "stand": "站立", "throw": "投掷", "nod": "点头", "walk": "行走", "happy": "高兴"}
const WEAPON_LABELS := {"unarmed": "空手", "axe": "斧", "bow": "弓", "spear": "枪", "stick": "棍"}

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
var _task_visual_controls: VBoxContainer
var _step_npc_controls: VBoxContainer
var _step_navigation_controls: VBoxContainer
var _reward_reissue_controls: VBoxContainer
var _interaction_controls: VBoxContainer
var _reward_contents: VBoxContainer
var _task_preview_stage: Control
var _preview_stage: Control
var _preview_labels: VBoxContainer
var _preview_bounds: Array[Rect2] = []
var _summary_name: Label
var _summary_description: Label
var _disabled_challenge: Dictionary = {}

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    error_label = _label("", ERROR)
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
    if fields.has("rewardReissueItemId"):
        var reissue := data.get("rewardReissue", {}) as Dictionary
        (fields["rewardReissueItemId"] as MakeTaskReferencePicker).configure("补领判断道具", _references.get_options("task_items"), int(reissue.get("whenItemAbsent", 0)))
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
    _task_visual_controls = null
    _step_npc_controls = null
    _step_navigation_controls = null
    _reward_reissue_controls = null
    _interaction_controls = null
    _reward_contents = null
    _task_preview_stage = null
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
    repeatable_check.text = "领取最终奖励后自动接取下一轮"
    repeatable_check.tooltip_text = "勾选后, 玩家领取最后一步奖励时, 系统会重置本任务的全部步骤进度并自动接取下一轮, 无需再次手动接取."
    repeatable_check.button_pressed = bool(data.get("repeatable", false))
    repeatable_check.toggled.connect(func(value: bool) -> void: _set_field("repeatable", value))
    fields["repeatable"] = repeatable_check
    flags.add_child(repeatable_check)
    var completion_rewards_check := CheckBox.new()
    completion_rewards_check.text = "领取全部步骤奖励后才完成"
    completion_rewards_check.tooltip_text = "用于最终奖励属于任务完成条件的非循环任务."
    completion_rewards_check.button_pressed = bool(data.get("completionRequiresRewardsClaimed", false))
    completion_rewards_check.toggled.connect(func(value: bool) -> void: _set_field("completionRequiresRewardsClaimed", value))
    fields["completionRequiresRewardsClaimed"] = completion_rewards_check
    flags.add_child(completion_rewards_check)
    flags.add_child(_label("显示顺序", SECONDARY))
    var sort_spin := _spin(-2_147_483_648, 2_147_483_647, int(data.get("sort", 0)))
    sort_spin.custom_minimum_size.x = 110
    sort_spin.value_changed.connect(func(value: float) -> void: _set_field("sort", int(value)))
    fields["sort"] = sort_spin
    flags.add_child(sort_spin)
    var presentation := _section(_main, "NPC 与接取对话", "NPC 可使用静态帧、宠物动作或带武器的角色动作.")
    var npc_data := data.get("npc", {}) as Dictionary
    var npc_name := LineEdit.new()
    npc_name.text = str(npc_data.get("name", ""))
    npc_name.placeholder_text = "NPC 名称"
    npc_name.text_changed.connect(func(value: String) -> void: _set_nested_field("npc", "name", value))
    fields["npcName"] = npc_name
    _field(presentation, "NPC 名称", npc_name)
    _task_visual_controls = VBoxContainer.new()
    presentation.add_child(_task_visual_controls)
    _rebuild_task_visual_controls()
    var offer_dialogue := _text_area(str((data.get("dialogue", {}) as Dictionary).get("offer", "")), 145)
    offer_dialogue.text_changed.connect(func() -> void: _set_nested_field("dialogue", "offer", offer_dialogue.text))
    _field(presentation, "接取前对话", offer_dialogue)
    _build_conditions(_section(_main, "接取条件", "所有条件同时满足后, 玩家才能接取. 留空表示无额外限制."), "acceptConditions")
    _build_summary("任务概览")
    var npc_preview_box := _section(_sidebar, "NPC 预览")
    _task_preview_stage = Control.new()
    _task_preview_stage.name = "TaskNpcPreview"
    _task_preview_stage.custom_minimum_size = Vector2(280, 190)
    _task_preview_stage.clip_contents = true
    npc_preview_box.add_child(_task_preview_stage)
    _refresh_task_npc_preview()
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
    var npc_box := _section(info, "步骤 NPC", "启用后, 客户端会在选中的步骤内展示 NPC 形象, 并使用其名称作为步骤对话署名.")
    var npc_enabled := CheckBox.new()
    npc_enabled.text = "在此步骤显示 NPC"
    npc_enabled.button_pressed = data.has("npc")
    npc_enabled.toggled.connect(_on_step_npc_toggled)
    fields["stepNpcEnabled"] = npc_enabled
    npc_box.add_child(npc_enabled)
    _step_npc_controls = VBoxContainer.new()
    npc_box.add_child(_step_npc_controls)
    _rebuild_step_npc_controls()
    var navigation_box := _section(info, "步骤地图入口", "启用后, 客户端会在当前步骤框内显示进入地图按钮.")
    var navigation_enabled := CheckBox.new()
    navigation_enabled.text = "显示进入任务地图按钮"
    navigation_enabled.button_pressed = data.has("navigation") and data["navigation"] is Dictionary and not (data["navigation"] as Dictionary).is_empty()
    navigation_enabled.toggled.connect(_on_step_navigation_toggled)
    fields["navigationEnabled"] = navigation_enabled
    navigation_box.add_child(navigation_enabled)
    _step_navigation_controls = VBoxContainer.new()
    navigation_box.add_child(_step_navigation_controls)
    _rebuild_step_navigation_controls()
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
    mode.add_item("常驻交互")
    var completion_mode := str(data.get("completionMode", "automatic"))
    mode.select({"automatic": 0, "submit": 1, "persistent": 2}.get(completion_mode, 0))
    mode.item_selected.connect(_on_completion_mode_selected)
    fields["completionMode"] = mode
    _field(mode_box, "完成方式", mode)
    _build_conditions(_section(rules, "开始条件", "前一步完成后, 还需满足这些条件. 留空表示立即开始."), "startConditions")
    var completion_box := _section(rules, "完成", "依次配置完成条件、提交消耗和完成奖励.")
    _build_conditions(_subsection(completion_box, "完成条件", "所有条件同时满足. 战斗胜利只能用于自动完成."), "completionConditions")
    var consume_box := _subsection(completion_box, "提交消耗", "玩家主动提交时, 从玩家资产中扣除以下内容.")
    _build_items(consume_box, "consumeItems")
    _build_pets(consume_box, "consumePets", false)
    var reward_box := _subsection(completion_box, "完成奖励", "步骤完成后, 玩家可领取以下奖励包.")
    var reward_picker := _picker("奖励包", _reward_options, int(data.get("rewardId", 0)))
    reward_picker.value_changed.connect(func(id: int) -> void: _set_field("rewardId", id))
    fields["rewardId"] = reward_picker
    _field(reward_box, "奖励包", reward_picker)
    var reissue_enabled := CheckBox.new()
    reissue_enabled.text = "任务未完成且指定道具为0时允许再次领取"
    reissue_enabled.button_pressed = data.has("rewardReissue")
    reissue_enabled.toggled.connect(func(enabled: bool) -> void:
        if enabled:
            data["rewardReissue"] = {"whenItemAbsent": 0}
        else:
            data.erase("rewardReissue")
        _build_reward_reissue_picker()
        _emit_changed()
    )
    fields["rewardReissueEnabled"] = reissue_enabled
    reward_box.add_child(reissue_enabled)
    _reward_reissue_controls = VBoxContainer.new()
    reward_box.add_child(_reward_reissue_controls)
    _build_reward_reissue_picker()
    _interaction_controls = VBoxContainer.new()
    completion_box.add_child(_interaction_controls)
    _build_interaction_controls()

    var challenge_page := _tab("挑战配置")
    var box := _section(challenge_page, "挑战入口", "选择敌群, 再勾选展示给玩家的 NPC 形象.")
    var enabled := CheckBox.new()
    enabled.text = "配置任务挑战"
    enabled.button_pressed = data.has("challenge")
    enabled.toggled.connect(_on_challenge_toggled)
    fields["challengeEnabled"] = enabled
    box.add_child(enabled)
    _challenge_controls = VBoxContainer.new()
    _challenge_controls.add_theme_constant_override("separation", 12)
    box.add_child(_challenge_controls)
    _build_summary("玩家看到的挑战形象")
    var step_npc_preview := _section(_sidebar, "步骤 NPC 预览")
    _task_preview_stage = Control.new()
    _task_preview_stage.name = "StepNpcPreview"
    _task_preview_stage.custom_minimum_size = Vector2(280, 190)
    _task_preview_stage.clip_contents = true
    step_npc_preview.add_child(_task_preview_stage)
    _refresh_task_npc_preview()
    var preview := _section(_sidebar, "挑战 NPC 预览")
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

func _on_step_npc_toggled(enabled: bool) -> void:
    if enabled:
        data["npc"] = {"name": "新 NPC", "visual": {"type": "static", "frameId": 1}}
    else:
        data.erase("npc")
    _rebuild_step_npc_controls()
    _refresh_task_npc_preview()
    _emit_changed()

func _rebuild_step_npc_controls() -> void:
    if _step_npc_controls == null:
        return
    _clear(_step_npc_controls)
    for field_name in ["npcName", "npcVisualType", "npcFrameId", "npcResourceId", "npcMountPetId", "npcWeapon", "npcAction", "npcDirection", "npcStaticPreview"]:
        fields.erase(field_name)
    _task_visual_controls = null
    if not data.has("npc"):
        return
    var npc := data["npc"] as Dictionary
    var npc_name := LineEdit.new()
    npc_name.text = str(npc.get("name", ""))
    npc_name.placeholder_text = "NPC 名称"
    npc_name.text_changed.connect(func(value: String) -> void: _set_nested_field("npc", "name", value))
    fields["npcName"] = npc_name
    _field(_step_npc_controls, "NPC 名称", npc_name)
    _task_visual_controls = VBoxContainer.new()
    _step_npc_controls.add_child(_task_visual_controls)
    _rebuild_task_visual_controls()

func _on_step_navigation_toggled(enabled: bool) -> void:
    if enabled:
        data["navigation"] = {"mapId": 1, "x": 0, "y": 0, "label": "进入任务地图"}
    else:
        data.erase("navigation")
    _rebuild_step_navigation_controls()
    _emit_changed()

func _rebuild_step_navigation_controls() -> void:
    if _step_navigation_controls == null:
        return
    _clear(_step_navigation_controls)
    fields.erase("navigationMapId")
    fields.erase("navigationX")
    fields.erase("navigationY")
    fields.erase("navigationLabel")
    if not data.has("navigation") or data["navigation"] is not Dictionary or (data["navigation"] as Dictionary).is_empty():
        return
    var navigation := data["navigation"] as Dictionary
    var map_id := _spin(1, 4_294_967_295, int(navigation.get("mapId", 1)))
    map_id.value_changed.connect(func(value: float) -> void: _set_nested_field("navigation", "mapId", int(value)))
    fields["navigationMapId"] = map_id
    _field(_step_navigation_controls, "目标地图 ID", map_id)
    for axis in ["x", "y"]:
        var coordinate := _spin(0, 4_294_967_295, int(navigation.get(axis, 0)))
        coordinate.value_changed.connect(_on_navigation_coordinate_changed.bind(axis))
        fields["navigation%s" % axis.to_upper()] = coordinate
        _field(_step_navigation_controls, "入场坐标 %s" % axis.to_upper(), coordinate)
    var map_label := LineEdit.new()
    map_label.text = str(navigation.get("label", ""))
    map_label.placeholder_text = "进入任务地图"
    map_label.text_changed.connect(func(value: String) -> void: _set_nested_field("navigation", "label", value))
    fields["navigationLabel"] = map_label
    _field(_step_navigation_controls, "按钮文字", map_label)

func _build_reward_reissue_picker() -> void:
    if _reward_reissue_controls == null:
        return
    _clear(_reward_reissue_controls)
    fields.erase("rewardReissueItemId")
    if not data.has("rewardReissue"):
        return
    var reissue := data["rewardReissue"] as Dictionary
    var picker := _picker("补领判断道具", _references.get_options("task_items"), int(reissue.get("whenItemAbsent", 0)))
    picker.value_changed.connect(func(item_id: int) -> void: _set_nested_field("rewardReissue", "whenItemAbsent", item_id))
    fields["rewardReissueItemId"] = picker
    _field(_reward_reissue_controls, "补领判断道具", picker)

func _on_completion_mode_selected(index: int) -> void:
    var preserved_baseline := baseline.duplicate(true)
    var next_mode: String = ["automatic", "submit", "persistent"][index]
    data["completionMode"] = next_mode
    if next_mode == "persistent":
        data["completionConditions"] = []
        data["consumeItems"] = []
        data["consumePets"] = []
        data["rewardId"] = 0
        data.erase("rewardReissue")
        data.erase("challenge")
        if (data.get("interactions", []) as Array).is_empty():
            data["interactions"] = [_default_character_rebirth_interaction()]
    else:
        data.erase("interactions")
        if (data.get("completionConditions", []) as Array).is_empty():
            data["completionConditions"] = [{"kind": "characterLevel", "level": 1}]
    edit_entry(_kind, data)
    baseline = preserved_baseline
    _emit_changed()

func _default_character_rebirth_interaction() -> Dictionary:
    return {
        "id": "characterRebirth",
        "label": "转生",
        "state": "unavailable",
        "unavailableMessage": "转生功能暂未开放.",
        "requirementsByRebirth": [
            {"rebirthCount": 0, "pets": [{"petId": 4100000, "level": 50, "quantity": 1}]},
            {"rebirthCount": 1, "pets": [{"petId": 4100001, "level": 50, "quantity": 1}]},
            {"rebirthCount": 2, "pets": [{"petId": 4100002, "level": 50, "quantity": 1}]},
            {"rebirthCount": 3, "pets": [{"petId": 4100003, "level": 50, "quantity": 1}]},
            {"rebirthCount": 4, "pets": [
                {"petId": 4100000, "level": 50, "quantity": 1},
                {"petId": 4100001, "level": 50, "quantity": 1},
                {"petId": 4100002, "level": 50, "quantity": 1},
                {"petId": 4100003, "level": 50, "quantity": 1},
            ]},
        ],
    }

func _build_interaction_controls() -> void:
    if _interaction_controls == null:
        return
    _clear(_interaction_controls)
    if str(data.get("completionMode", "automatic")) != "persistent":
        return
    var interactions := data.get("interactions", []) as Array
    if interactions.is_empty():
        return
    var interaction := interactions[0] as Dictionary
    var box := _subsection(_interaction_controls, "常驻交互", "当前仅支持不可用状态的角色转生占位交互. 宠物要求由配置展示, 点击不会发送请求.")
    var label_edit := LineEdit.new()
    label_edit.text = str(interaction.get("label", ""))
    label_edit.text_changed.connect(func(value: String) -> void:
        interaction["label"] = value
        _emit_changed()
    )
    _field(box, "按钮文字", label_edit)
    var message_edit := LineEdit.new()
    message_edit.text = str(interaction.get("unavailableMessage", ""))
    message_edit.text_changed.connect(func(value: String) -> void:
        interaction["unavailableMessage"] = value
        _emit_changed()
    )
    _field(box, "未开放提示", message_edit)
    box.add_child(_label("0-3转各需对应50级守护兽, 4转需四种50级守护兽, 5转及以上显示角色转生上限.", SECONDARY))

func _build_reward() -> void:
    var box := _section(_main, "奖励包信息", "同一奖励包可以被多个任务步骤引用.")
    var name_edit := LineEdit.new()
    name_edit.text = str(data["name"])
    name_edit.text_changed.connect(func(value: String) -> void: _set_field("name", value))
    fields["name"] = name_edit
    _field(box, "奖励包名称", name_edit)
    box.add_child(_label("奖励包 ID: %d" % int(data["id"]), SECONDARY))
    var mode := _choice({"all": "全部发放", "randomOne": "按权重随机一组"}, str(data.get("mode", "all")))
    mode.item_selected.connect(func(index: int) -> void:
        _change_reward_mode(str(mode.get_item_metadata(index)))
    )
    fields["mode"] = mode
    _field(box, "发放模式", mode)
    _reward_contents = VBoxContainer.new()
    _reward_contents.add_theme_constant_override("separation", 10)
    _main.add_child(_reward_contents)
    _rebuild_reward_contents()
    _build_summary("奖励包概览")
    _sidebar.add_child(_label("保存奖励包后, 在任务步骤的条件与奖励页选择它. 已领取的历史奖励不会重复发放.", SECONDARY))

func _change_reward_mode(next_mode: String) -> void:
    if next_mode == str(data.get("mode", "all")):
        return
    if next_mode == "randomOne":
        var first := {"weight": 1, "items": data.get("items", []).duplicate(true), "pets": data.get("pets", []).duplicate(true)}
        data.erase("items")
        data.erase("pets")
        data["candidates"] = [first]
    else:
        var candidates := data.get("candidates", []) as Array
        var first := candidates[0] as Dictionary if not candidates.is_empty() else {"items": [], "pets": []}
        data["items"] = first.get("items", []).duplicate(true)
        data["pets"] = first.get("pets", []).duplicate(true)
        data.erase("candidates")
    data["mode"] = next_mode
    _rebuild_reward_contents()
    _emit_changed()

func _rebuild_reward_contents() -> void:
    _clear(_reward_contents)
    if str(data.get("mode", "all")) == "all":
        var rewards := _section(_reward_contents, "奖励内容", "包内道具和宠物全部发放.")
        _build_items(rewards, "items")
        _build_pets(rewards, "pets", true)
        return
    var candidates := data.get("candidates", []) as Array
    for index in range(candidates.size()):
        _build_reward_candidate(candidates[index] as Dictionary, index)
    _button(_reward_contents, "+ 添加随机候选组", func() -> void:
        candidates.append({"weight": 1, "items": [{"itemId": 3490000, "quantity": 1}], "pets": []})
        _rebuild_reward_contents()
        _emit_changed()
    )

func _build_reward_candidate(candidate: Dictionary, index: int) -> void:
    var card := _section(_reward_contents, "候选组 %d" % (index + 1), "抽中后组内内容全部发放.")
    var header := HBoxContainer.new()
    card.add_child(header)
    header.add_child(_label("相对权重", SECONDARY))
    header.add_child(_quantity_input(candidate.get("weight", 1), func(value: Variant) -> void:
        candidate["weight"] = value
        _emit_changed()
    ))
    _button(header, "移除候选组", func() -> void:
        (data["candidates"] as Array).remove_at(index)
        _rebuild_reward_contents()
        _emit_changed()
    )
    _build_candidate_items(card, candidate)
    _build_candidate_pets(card, candidate)

func _build_candidate_items(parent: VBoxContainer, candidate: Dictionary) -> void:
    var section := _section(parent, "道具", "可只配置一种道具, 也可与其他道具或宠物组成一组.")
    var items := candidate.get("items", []) as Array
    for index in range(items.size()):
        var item := items[index] as Dictionary
        var row := HBoxContainer.new()
        section.add_child(row)
        var picker := _picker("道具或资产", _references.get_options("items"), int(item.get("itemId", 0)))
        picker.value_changed.connect(func(id: int) -> void:
            item["itemId"] = id
            _rebuild_reward_contents()
            _emit_changed()
        )
        row.add_child(picker)
        row.add_child(_quantity_input(item.get("quantity", 1), func(value: Variant) -> void:
            item["quantity"] = value
            _emit_changed()
        ))
        _button(row, "移除", func() -> void:
            items.remove_at(index)
            _rebuild_reward_contents()
            _emit_changed()
        )
        _add_editor_item_preview(section, int(item.get("itemId", 0)))
    _button(section, "+ 添加道具", func() -> void:
        items.append({"itemId": 3490000, "quantity": 1})
        candidate["items"] = items
        _rebuild_reward_contents()
        _emit_changed()
    )

func _build_candidate_pets(parent: VBoxContainer, candidate: Dictionary) -> void:
    var section := _section(parent, "宠物", "宠物按配置等级生成随机品质实例.")
    var pets := candidate.get("pets", []) as Array
    for index in range(pets.size()):
        var pet := pets[index] as Dictionary
        var row := HBoxContainer.new()
        section.add_child(row)
        var picker := _picker("宠物", _references.get_options("pets"), int(pet.get("petId", 0)))
        picker.value_changed.connect(func(id: int) -> void:
            pet["petId"] = id
            _rebuild_reward_contents()
            _emit_changed()
        )
        row.add_child(picker)
        var level := _spin(1, 140, int(pet.get("level", 1)))
        level.value_changed.connect(func(value: float) -> void:
            pet["level"] = int(value)
            _emit_changed()
        )
        row.add_child(level)
        row.add_child(_quantity_input(pet.get("quantity", 1), func(value: Variant) -> void:
            pet["quantity"] = value
            _emit_changed()
        ))
        _button(row, "移除", func() -> void:
            pets.remove_at(index)
            _rebuild_reward_contents()
            _emit_changed()
        )
        _add_editor_pet_preview(section, int(pet.get("petId", 0)))
    _button(section, "+ 添加宠物", func() -> void:
        pets.append({"petId": 0, "level": 1, "grade": "random", "quantity": 1})
        candidate["pets"] = pets
        _rebuild_reward_contents()
        _emit_changed()
    )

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

func _rebuild_task_visual_controls() -> void:
    _clear(_task_visual_controls)
    var npc := data.get("npc", {}) as Dictionary
    var visual := npc.get("visual", {"type": "static", "frameId": 1}) as Dictionary
    var visual_type := str(visual.get("type", "static"))
    var type_option := _choice({"static": "静态帧", "pet": "宠物动作", "character": "角色动作", "characterMount": "角色骑乘动作"}, visual_type)
    type_option.item_selected.connect(func(index: int) -> void:
        var next_type := str(type_option.get_item_metadata(index))
        if data.get("npc") is not Dictionary:
            data["npc"] = {"name": ""}
        var next_visual := {"type": next_type}
        if next_type == "static":
            next_visual["frameId"] = 1
        elif next_type == "pet":
            next_visual.merge({"petId": 0, "action": "stand", "direction": "downleft"})
        elif next_type == "characterMount":
            next_visual.merge({"characterId": 0, "petId": 0, "action": "stand", "direction": "downleft"})
        else:
            next_visual.merge({"characterId": 0, "weapon": "unarmed", "action": "stand", "direction": "downleft"})
        data["npc"]["visual"] = next_visual
        _rebuild_task_visual_controls()
        _refresh_task_npc_preview()
        _emit_changed()
    )
    fields["npcVisualType"] = type_option
    _field(_task_visual_controls, "形象类型", type_option)
    if visual_type == "static":
        var frame := _spin(1, 4_294_967_295, int(visual.get("frameId", 1)))
        frame.value_changed.connect(func(value: float) -> void:
            _set_task_visual_field("frameId", int(value))
        )
        fields["npcFrameId"] = frame
        _field(_task_visual_controls, "NPC PNG 帧编号", frame)
        return
    var resource_kind := "pets" if visual_type == "pet" else "characters"
    var id_field := "petId" if visual_type == "pet" else "characterId"
    var resource_picker := _picker("宠物" if visual_type == "pet" else "角色", _references.get_options(resource_kind), int(visual.get(id_field, 0)))
    resource_picker.value_changed.connect(func(id: int) -> void:
        _set_task_visual_field(id_field, id)
        var current_name := str((data.get("npc", {}) as Dictionary).get("name", ""))
        if current_name.is_empty():
            data["npc"]["name"] = _references.get_pet_name(id) if visual_type == "pet" else _references.get_character_name(id)
            (fields["npcName"] as LineEdit).text = str(data["npc"]["name"])
        _emit_changed()
    )
    fields["npcResourceId"] = resource_picker
    _field(_task_visual_controls, "宠物形象" if visual_type == "pet" else "角色形象", resource_picker)
    if visual_type == "characterMount":
        var mount_picker := _picker("骑宠", _references.get_options("pets"), int(visual.get("petId", 0)))
        mount_picker.value_changed.connect(func(id: int) -> void: _set_task_visual_field("petId", id))
        fields["npcMountPetId"] = mount_picker
        _field(_task_visual_controls, "骑宠形象", mount_picker)
    if visual_type == "character":
        var weapon := _choice(WEAPON_LABELS, str(visual.get("weapon", "unarmed")))
        weapon.item_selected.connect(func(index: int) -> void: _set_task_visual_field("weapon", str(weapon.get_item_metadata(index))))
        fields["npcWeapon"] = weapon
        _field(_task_visual_controls, "武器", weapon)
    var action_labels := PET_ACTION_LABELS if visual_type == "pet" else CHARACTER_ACTION_LABELS
    var action := _choice(action_labels, str(visual.get("action", "stand")))
    action.item_selected.connect(func(index: int) -> void: _set_task_visual_field("action", str(action.get_item_metadata(index))))
    fields["npcAction"] = action
    _field(_task_visual_controls, "动作", action)
    var direction := _choice(DIRECTION_LABELS, str(visual.get("direction", "downleft")))
    direction.item_selected.connect(func(index: int) -> void: _set_task_visual_field("direction", str(direction.get_item_metadata(index))))
    fields["npcDirection"] = direction
    _field(_task_visual_controls, "方向", direction)

func _set_task_visual_field(field_name: String, value: Variant) -> void:
    (data["npc"]["visual"] as Dictionary)[field_name] = value
    _refresh_task_npc_preview()
    _emit_changed()

func _refresh_task_npc_preview() -> void:
    if _task_preview_stage == null:
        return
    _clear(_task_preview_stage)
    var npc := data.get("npc", {}) as Dictionary
    if npc.is_empty() or npc.get("visual") is not Dictionary:
        return
    var preview := _references.get_visual_preview(npc["visual"] as Dictionary)
    if preview.has("error"):
        _task_preview_stage.add_child(_label(str(preview["error"]), ERROR))
        return
    if preview.has("texture"):
        var texture_rect := TextureRect.new()
        texture_rect.name = "TaskNpcStaticPreview"
        texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        texture_rect.texture = preview["texture"]
        _task_preview_stage.add_child(texture_rect)
        fields["npcStaticPreview"] = texture_rect
        return
    var table := preview["table"] as AssetsConfig.FrameTable
    var frames: Array[int] = []
    frames.assign(preview["frames"])
    var player := PreviewPlayerScript.new() as MakePetPreviewPlayer
    player.name = "TaskNpcAnimationPreview"
    player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _task_preview_stage.add_child(player)
    player.play(table.get_atlas(), table.frame_by_id, frames, float(preview["fps"]), true)
    player.disable_guides()
    preview_players.append(player)
    var bounds := _frame_bounds(table, frames)
    _task_preview_stage.resized.connect(_layout_editor_pet_preview.bind(_task_preview_stage, player, bounds))
    _layout_editor_pet_preview.call_deferred(_task_preview_stage, player, bounds)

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
                "anyTaskRewardsClaimed": next["taskIds"] = []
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
            "anyTaskRewardsClaimed":
                _build_any_task_condition(parameters, condition)
            "battleVictory":
                _condition_picker(parameters, condition, "enemyGroupId", "敌群", _references.get_options("enemies"))

func _condition_picker(parent: Node, condition: Dictionary, field_name: String, title: String, options: Array[Dictionary]) -> void:
    var picker := _picker(title, options, int(condition[field_name]))
    picker.value_changed.connect(func(id: int) -> void:
        condition[field_name] = id
        _emit_changed()
    )
    parent.add_child(picker)

func _build_any_task_condition(parent: Node, condition: Dictionary) -> void:
    var task_ids := condition.get("taskIds", []) as Array
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation", 6)
    parent.add_child(list)
    for task_index in range(task_ids.size()):
        var row := HBoxContainer.new()
        row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        list.add_child(row)
        var picker := _picker("任务", _task_options, int(task_ids[task_index]))
        picker.value_changed.connect(func(task_id: int) -> void:
            task_ids[task_index] = task_id
            _emit_changed()
        )
        row.add_child(picker)
        _button(row, "移除", func() -> void:
            task_ids.remove_at(task_index)
            _rebuild_all_condition_lists()
            _emit_changed()
        )
    _button(list, "+ 添加任一任务", func() -> void:
        var next_task_id := 0
        for option in _task_options:
            var candidate_id := int(option.get("id", 0))
            if candidate_id > 0 and candidate_id not in task_ids:
                next_task_id = candidate_id
                break
        task_ids.append(next_task_id)
        _rebuild_all_condition_lists()
        _emit_changed()
    )

func _rebuild_all_condition_lists() -> void:
    for field_name in condition_lists.keys():
        _rebuild_conditions(str(field_name))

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
        var item_parent: Node = list
        if field_name == "items":
            item_parent = _section(list, "")
        var row := HBoxContainer.new()
        item_parent.add_child(row)
        var picker := _picker("道具或资产", _references.get_options("items"), int(item["itemId"]))
        picker.value_changed.connect(func(id: int) -> void:
            item["itemId"] = id
            if field_name == "items":
                _rebuild_items(field_name)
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
        if field_name == "items":
            _add_editor_item_preview(item_parent as VBoxContainer, int(item["itemId"]))

func _add_editor_item_preview(parent: VBoxContainer, item_id: int) -> void:
    if item_id <= 0:
        return
    var preview := _references.get_item_preview(item_id)
    if preview.has("error"):
        parent.add_child(_label(str(preview["error"]), ERROR))
        return
    if preview.has("empty"):
        parent.add_child(_label("该物品未配置静态图", SECONDARY))
        return
    var texture_rect := TextureRect.new()
    texture_rect.name = "RewardItemStaticPreview%d" % item_id
    texture_rect.custom_minimum_size = Vector2(120, 80)
    texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    texture_rect.texture = preview["texture"]
    parent.add_child(texture_rect)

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
        parent.add_child(_label(str(preview["error"]), ERROR))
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
            "enemyGroupId": 0, "npcs": [], "battleBgmIndex": 5,
        }
        data["completionMode"] = "automatic"
        data.erase("interactions")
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
        var show_task_button := CheckBox.new()
        show_task_button.text = "在任务页显示挑战按钮"
        show_task_button.button_pressed = challenge.get("showTaskButton", true)
        show_task_button.toggled.connect(func(visible_on_task_page: bool) -> void:
            if visible_on_task_page:
                challenge.erase("showTaskButton")
            else:
                challenge["showTaskButton"] = false
            _emit_changed()
        )
        fields["showTaskButton"] = show_task_button
        _challenge_controls.add_child(show_task_button)
        var enemy_picker := _picker("敌群", _references.get_options("enemies"), int(challenge["enemyGroupId"]))
        enemy_picker.value_changed.connect(_on_enemy_selected)
        fields["enemyGroupId"] = enemy_picker
        _field(_challenge_controls, "挑战敌群", enemy_picker)
        _challenge_controls.add_child(_label("选择敌群会同步本步骤的战斗胜利条件. 展示形象按勾选顺序排列.", SECONDARY))
        _members = VBoxContainer.new()
        _members.add_theme_constant_override("separation", 7)
        _challenge_controls.add_child(_members)
        _rebuild_members()
        _build_possible_drops(_challenge_controls, int(challenge["enemyGroupId"]))
        _select_music(int(challenge["battleBgmIndex"]))
    bgm_options.disabled = not data.has("challenge")
    bgm_play_button.disabled = not data.has("challenge") or not OriginalAudioCatalog.has_bgm_index(_current_bgm_index())
    _refresh_npc_preview()

func _on_navigation_coordinate_changed(value: float, axis: String) -> void:
    _set_nested_field("navigation", axis, int(value))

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
    var member_keys: Dictionary = {}
    for appearance in _references.get_enemy_appearances(enemy_id):
        member_keys[appearance["key"]] = true
    var selected: Array = []
    for npc in challenge["npcs"]:
        if member_keys.has(_references.visual_key(npc["visual"] as Dictionary)):
            selected.append(npc)
    challenge["npcs"] = selected
    _rebuild_conditions("completionConditions")
    _rebuild_challenge()
    _emit_changed()

func _rebuild_members() -> void:
    _clear(_members)
    npc_checks.clear()
    var challenge := data["challenge"] as Dictionary
    var selected := challenge["npcs"] as Array
    var appearances := _references.get_enemy_appearances(int(challenge["enemyGroupId"]))
    var appearance_by_key: Dictionary = {}
    for appearance in appearances:
        appearance_by_key[appearance["key"]] = appearance
    var selected_keys: Array[String] = []
    for npc in selected:
        selected_keys.append(_references.visual_key((npc as Dictionary)["visual"] as Dictionary))
    var ordered: Array[String] = selected_keys.duplicate()
    for appearance in appearances:
        if not ordered.has(str(appearance["key"])):
            ordered.append(str(appearance["key"]))
    if ordered.is_empty():
        _members.add_child(_label("先选择敌群, 再勾选展示形象.", SECONDARY))
    for appearance_key in ordered:
        var selected_index := selected_keys.find(appearance_key)
        var appearance := appearance_by_key.get(appearance_key, {}) as Dictionary
        if appearance.is_empty() and selected_index >= 0:
            var stale_visual := (selected[selected_index] as Dictionary)["visual"] as Dictionary
            appearance = {
                "type": str(stale_visual.get("type", "")),
                "key": appearance_key,
                "name": "未知形象 %s" % appearance_key,
            }
            if appearance["type"] == "pet":
                appearance["petId"] = int(stale_visual.get("petId", 0))
            else:
                appearance["characterId"] = int(stale_visual.get("characterId", 0))
        var card := _section(_members, "")
        var row := HBoxContainer.new()
        card.add_child(row)
        var check := CheckBox.new()
        check.text = ("%d. " % (selected_index + 1) if selected_index >= 0 else "") + str(appearance["name"])
        check.tooltip_text = "%s · %s" % [appearance_key, _references.get_appearance_level_text(int(challenge["enemyGroupId"]), appearance)]
        check.clip_text = true
        check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        check.button_pressed = selected_index >= 0
        if not appearance_by_key.has(appearance_key):
            for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
                check.add_theme_color_override(color_name, ERROR)
            check.tooltip_text += "\n此形象不属于当前敌群, 请取消勾选."
        check.toggled.connect(func(value: bool) -> void:
            if value:
                selected.append(_default_challenge_npc(appearance))
            else:
                selected.remove_at(selected_keys.find(appearance_key))
            _rebuild_members()
            _refresh_npc_preview()
            _emit_changed()
        )
        npc_checks[appearance_key] = check
        row.add_child(check)
        if selected_index >= 0:
            var up := _button(row, "↑", _move_npc.bind(selected_index, -1))
            up.disabled = selected_index == 0
            up.tooltip_text = "向前排列"
            var down := _button(row, "↓", _move_npc.bind(selected_index, 1))
            down.disabled = selected_index == selected.size() - 1
            down.tooltip_text = "向后排列"
            var remove := _button(row, "移除", _remove_npc.bind(selected_index))
            remove.name = "ChallengeNpcRemove%d" % selected_index
            remove.tooltip_text = "从挑战入口移除此展示形象"
            var npc := selected[selected_index] as Dictionary
            var visual := npc["visual"] as Dictionary
            var settings := HBoxContainer.new()
            card.add_child(settings)
            var name_edit := LineEdit.new()
            name_edit.text = str(npc["name"])
            name_edit.placeholder_text = "显示名称"
            name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            name_edit.text_changed.connect(func(value: String) -> void:
                npc["name"] = value
                _refresh_npc_preview()
                _emit_changed()
            )
            settings.add_child(name_edit)
            var action_labels := PET_ACTION_LABELS if str(visual.get("type", "")) == "pet" else CHARACTER_ACTION_LABELS
            var action := _choice(action_labels, str(visual["action"]))
            action.item_selected.connect(func(index: int) -> void:
                visual["action"] = str(action.get_item_metadata(index))
                _refresh_npc_preview()
                _emit_changed()
            )
            settings.add_child(action)
            var direction_option := _choice(DIRECTION_LABELS, str(visual["direction"]))
            direction_option.item_selected.connect(func(index: int) -> void:
                visual["direction"] = str(direction_option.get_item_metadata(index))
                _refresh_npc_preview()
                _emit_changed()
            )
            settings.add_child(direction_option)

func _build_possible_drops(parent: VBoxContainer, enemy_id: int) -> void:
    var box := _subsection(
        parent,
        "可能掉落",
        "自动聚合自挑战敌群. 概率表示对应敌人每个掉落槽的独立判定率."
    )
    box.name = "ChallengePossibleDrops"
    var drops := _references.get_possible_drops(enemy_id)
    if drops.is_empty():
        box.add_child(_label("当前敌群未配置普通掉落.", SECONDARY, 13))
        return
    for drop in drops:
        var source_texts: Array[String] = []
        for source in (drop["sources"] as Array):
            source_texts.append("%s %s" % [source["displayName"], _drop_probability_text(int(source["probability"]))])
        var label := _label("%s (%d)\n来源: %s" % [drop["name"], drop["itemId"], ", ".join(source_texts)], SECONDARY, 13)
        label.name = "ChallengePossibleDrop%d" % int(drop["itemId"])
        box.add_child(label)

func _drop_probability_text(probability: int) -> String:
    if probability % 100 == 0:
        return "%d%%" % (probability / 100)
    if probability % 10 == 0:
        return "%.1f%%" % (float(probability) / 100.0)
    return "%.2f%%" % (float(probability) / 100.0)

func _move_npc(index: int, direction: int) -> void:
    var selected := data["challenge"]["npcs"] as Array
    var target := index + direction
    if target < 0 or target >= selected.size():
        return
    var pet_id = selected[index]
    selected[index] = selected[target]
    selected[target] = pet_id
    _rebuild_members()
    _refresh_npc_preview()
    _emit_changed()

func _remove_npc(index: int) -> void:
    var selected := data["challenge"]["npcs"] as Array
    if index < 0 or index >= selected.size():
        return
    selected.remove_at(index)
    _rebuild_members()
    _refresh_npc_preview()
    _emit_changed()

func _default_challenge_npc(appearance: Dictionary) -> Dictionary:
    var visual := {"type": appearance["type"], "action": "stand", "direction": "downleft"}
    if appearance["type"] == "pet":
        visual["petId"] = int(appearance["petId"])
    else:
        visual["characterId"] = int(appearance["characterId"])
        visual["weapon"] = str(appearance.get("weapon", "unarmed"))
    return {"name": str(appearance["name"]), "visual": visual}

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
    if challenge.is_empty() or (challenge.get("npcs", []) as Array).is_empty():
        _preview_labels.add_child(_label("勾选形象后在此预览.", SECONDARY))
        return
    for npc in challenge["npcs"]:
        var visual := (npc as Dictionary)["visual"] as Dictionary
        var preview := _references.get_visual_preview(visual)
        _preview_labels.add_child(_label("%s   %s" % [str((npc as Dictionary)["name"]), _references.get_appearance_level_text(int(challenge["enemyGroupId"]), visual)], SECONDARY))
        if preview.has("error"):
            _preview_labels.add_child(_label(str(preview["error"]), ERROR))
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
        _preview_bounds.append(_frame_bounds(table, frames))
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
    panel.theme_type_variation = &"SetEffectSection"
    parent.add_child(panel)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 10)
    panel.add_child(content)
    if not title.is_empty():
        content.add_child(_label(title, ACCENT, 17))
    if not hint.is_empty():
        content.add_child(_label(hint, SECONDARY, 13))
    return content

func _subsection(parent: Node, title: String, hint: String = "") -> VBoxContainer:
    # 子区块使用较浅的内嵌面板和较小标题, 让字段在父级业务区块内保持清楚的从属关系.
    var panel := PanelContainer.new()
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.theme_type_variation = &"SetInsetPanel"
    parent.add_child(panel)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 10)
    panel.add_child(content)
    content.add_child(_label(title, ACCENT, 15))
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
    label.add_theme_color_override("font_color", color)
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

func _choice(labels: Dictionary, selected_value: String) -> OptionButton:
    var option := OptionButton.new()
    option.fit_to_longest_item = false
    for value in labels:
        option.add_item(str(labels[value]))
        option.set_item_metadata(option.item_count - 1, str(value))
        if str(value) == selected_value:
            option.select(option.item_count - 1)
    return option

func _frame_bounds(table: AssetsConfig.FrameTable, frames: Array[int]) -> Rect2:
    var bounds := Rect2()
    for frame_id in frames:
        var frame = table.frame_by_id[frame_id]
        var frame_bounds := Rect2(-frame.anchor_position, frame.region.size)
        bounds = frame_bounds if bounds.size == Vector2.ZERO else bounds.merge(frame_bounds)
    return bounds

func _clear(parent: Node) -> void:
    for child in parent.get_children():
        parent.remove_child(child)
        child.queue_free()
