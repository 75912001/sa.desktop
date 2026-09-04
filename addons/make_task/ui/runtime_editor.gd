@tool
class_name MakeTaskRuntimeEditor
extends VBoxContainer

signal saved_tasks_changed(tasks: Array)

const DocumentScript := preload("res://addons/make_task/model/runtime_document.gd")
const TransactionScript := preload("res://addons/make_task/model/save_transaction.gd")
const ReferencesScript := preload("res://addons/make_task/model/editor_references.gd")
const FormScript := preload("res://addons/make_task/ui/runtime_form.gd")
const DEFAULT_TASK_PATH := "res://../server/config/task.yaml"
const DEFAULT_REWARD_PATH := "res://../server/config/reward.yaml"
const DEFAULT_REFERENCE_DIR := "res://../server/config"

var task_document: MakeTaskRuntimeDocument = DocumentScript.new()
var reward_document: MakeTaskRuntimeDocument = DocumentScript.new()
var transaction: MakeTaskSaveTransaction = TransactionScript.new()
var references: MakeTaskEditorReferences = ReferencesScript.new()
var tabs: TabContainer
var trees: Dictionary = {}
var forms: Dictionary = {}
var selection_labels: Dictionary = {}
var search_edits: Dictionary = {}
var status_label: Label
var dirty_label: Label

var _loaded := false
var _reference_dir := DEFAULT_REFERENCE_DIR
var _selections := {"tasks": {}, "rewards": {}}
var _updating_tree := false
var _previous_tab := 0
var _reload_dialog: ConfirmationDialog
var _delete_dialog: ConfirmationDialog
var _delete_target: Dictionary = {}

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    add_theme_constant_override("separation", 12)
    _build_interface()

func ensure_loaded() -> Error:
    return OK if _loaded else load_files()

func load_files(task_path: String = DEFAULT_TASK_PATH, reward_path: String = DEFAULT_REWARD_PATH, reference_dir: String = DEFAULT_REFERENCE_DIR) -> Error:
    stop_bgm_preview()
    var tasks := DocumentScript.new() as MakeTaskRuntimeDocument
    var rewards := DocumentScript.new() as MakeTaskRuntimeDocument
    var next_references := ReferencesScript.new() as MakeTaskEditorReferences
    var error := tasks.load_file(task_path, "tasks")
    if error == OK:
        error = rewards.load_file(reward_path, "rewards")
    if error == OK:
        error = next_references.load_files(reference_dir)
    if error != OK:
        var message := tasks.last_error
        if message.is_empty():
            message = rewards.last_error if not rewards.last_error.is_empty() else next_references.last_error
        _set_status(message, true)
        return error
    task_document = tasks
    reward_document = rewards
    references = next_references
    _reference_dir = reference_dir
    _loaded = true
    for key in ["tasks", "rewards"]:
        _selections[key] = {}
        _rebuild_tree(key)
    _refresh_dirty_label()
    _set_status("选择任务查看概览, 选择步骤配置条件、奖励和挑战.")
    saved_tasks_changed.emit(task_document.get_entries().duplicate(true))
    return OK

func has_unsaved_changes() -> bool:
    return task_document.is_dirty() or reward_document.is_dirty() or _form_is_dirty("tasks") or _form_is_dirty("rewards")

func apply_form(key: String) -> Error:
    if not forms.has(key):
        return ERR_INVALID_PARAMETER
    if not _form_is_dirty(key):
        return OK
    var selection := _selections[key] as Dictionary
    if selection.is_empty():
        return ERR_UNCONFIGURED
    var form := forms[key] as MakeTaskRuntimeForm
    var message := _form_error(key)
    form.set_validation_error(message)
    if not message.is_empty():
        _set_status(message, true)
        return ERR_INVALID_DATA
    var document := _document(key)
    var error := document.apply_edit(int(selection["id"]), form.data, int(selection.get("step_id", 0)))
    if error != OK:
        form.set_validation_error(document.last_error)
        _set_status(document.last_error, true)
        return error
    form.accept_changes()
    _refresh_dirty_label()
    return OK

func validate_all() -> Error:
    var error := _apply_all_forms()
    if error != OK:
        return error
    error = transaction.validate(task_document, reward_document, _reference_dir)
    if error != OK:
        _set_status(transaction.last_error, true)
        return error
    _set_status("校验通过. 任务、步骤、条件、形象和奖励引用均有效.")
    return OK

func save_all() -> Error:
    var error := _apply_all_forms()
    if error != OK:
        return error
    error = transaction.save(task_document, reward_document, _reference_dir)
    if error != OK:
        _set_status(transaction.last_error, true)
        return error
    for key in ["tasks", "rewards"]:
        _rebuild_tree(key)
    _refresh_dirty_label()
    _set_status("任务和奖励包已保存. 需要在客户端使用时, 请按现有流程同步配置.")
    saved_tasks_changed.emit(task_document.get_entries().duplicate(true))
    return OK

func select_entry(key: String, entry_id: int, step_id: int = 0) -> Error:
    if not forms.has(key) or step_id < 0:
        return ERR_INVALID_PARAMETER
    var entry := _document(key).get_entry(entry_id)
    if entry.is_empty() or (step_id > 0 and (key != "tasks" or step_id > (entry["steps"] as Array).size())):
        return ERR_DOES_NOT_EXIST
    var error := apply_form(key)
    if error != OK:
        return error
    (search_edits[key] as LineEdit).text = ""
    _selections[key] = {"id": entry_id, "step_id": step_id}
    _rebuild_tree(key)
    return OK

func stop_bgm_preview() -> void:
    for form in forms.values():
        (form as MakeTaskRuntimeForm).stop_preview()

func _build_interface() -> void:
    var toolbar := HBoxContainer.new()
    toolbar.add_theme_constant_override("separation", 12)
    add_child(toolbar)
    var title := Label.new()
    title.text = "任务工作台"
    title.add_theme_font_size_override("font_size", 22)
    toolbar.add_child(title)
    dirty_label = Label.new()
    dirty_label.text = "尚未加载"
    dirty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    toolbar.add_child(dirty_label)
    _add_button(toolbar, "校验全部", validate_all)
    _add_button(toolbar, "保存全部", save_all)
    _add_button(toolbar, "重新加载", _request_reload)
    tabs = TabContainer.new()
    tabs.name = "TaskEditorTabs"
    tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    # 页签内容的显隐会延后到布局更新, 收到切页信号时就先停止试听.
    tabs.tab_changed.connect(_on_tab_changed)
    add_child(tabs)
    _build_config_page("tasks", "运行任务")
    _build_config_page("rewards", "奖励包")
    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.add_theme_font_size_override("font_size", 13)
    add_child(status_label)
    _reload_dialog = ConfirmationDialog.new()
    _reload_dialog.title = "重新加载任务配置"
    _reload_dialog.dialog_text = "存在未保存修改. 重新加载会放弃这些修改, 是否继续?"
    _reload_dialog.confirmed.connect(_reload_files)
    add_child(_reload_dialog)
    _delete_dialog = ConfirmationDialog.new()
    _delete_dialog.title = "删除配置"
    _delete_dialog.confirmed.connect(_confirm_delete)
    add_child(_delete_dialog)

func _build_config_page(key: String, title: String) -> void:
    var margin := MarginContainer.new()
    margin.name = title
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 12)
    tabs.add_child(margin)
    var page := HSplitContainer.new()
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    margin.add_child(page)
    var left := VBoxContainer.new()
    left.custom_minimum_size.x = 255
    left.add_theme_constant_override("separation", 10)
    page.add_child(left)
    var search := LineEdit.new()
    search.placeholder_text = "搜索名称或 ID"
    search.clear_button_enabled = true
    search.custom_minimum_size.y = 34
    search.text_changed.connect(_on_search_changed.bind(key))
    search_edits[key] = search
    left.add_child(search)
    var actions := HBoxContainer.new()
    left.add_child(actions)
    _add_button(actions, "+ 任务" if key == "tasks" else "+ 奖励包", _add_entry.bind(key))
    if key == "tasks":
        _add_button(actions, "+ 步骤", _add_step)
    _add_button(actions, "删除", _request_delete.bind(key))
    var tree := Tree.new()
    tree.hide_root = true
    tree.allow_reselect = true
    tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    tree.add_theme_font_size_override("font_size", 15)
    tree.item_selected.connect(_on_item_selected.bind(key))
    trees[key] = tree
    left.add_child(tree)
    var hint := Label.new()
    hint.text = "选择任务编辑基本信息\n展开任务, 选择步骤配置玩法" if key == "tasks" else "奖励包可被多个任务步骤复用"
    hint.modulate = Color("aab8cb")
    hint.add_theme_font_size_override("font_size", 13)
    left.add_child(hint)
    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right.add_theme_constant_override("separation", 10)
    page.add_child(right)
    var selection_label := Label.new()
    selection_label.text = "请选择条目"
    selection_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    selection_label.add_theme_font_size_override("font_size", 19)
    selection_labels[key] = selection_label
    right.add_child(selection_label)
    var form := FormScript.new() as MakeTaskRuntimeForm
    forms[key] = form
    right.add_child(form)
    form.changed.connect(_on_form_changed.bind(key))
    form.step_requested.connect(func(step_id: int) -> void:
        select_entry("tasks", int((_selections["tasks"] as Dictionary).get("id", 0)), step_id)
    )

func _rebuild_tree(key: String) -> void:
    if not trees.has(key):
        return
    _updating_tree = true
    var tree := trees[key] as Tree
    tree.clear()
    var root := tree.create_item()
    var query := (search_edits[key] as LineEdit).text.strip_edges().to_lower()
    var selection := _selections[key] as Dictionary
    var selected: TreeItem
    var first: TreeItem
    for entry in _document(key).get_entries():
        var label := "%d · %s" % [int(entry["id"]), str(entry["name"])]
        var search_text := label
        for step in entry.get("steps", []):
            search_text += " " + str(step["name"])
        if not query.is_empty() and not search_text.to_lower().contains(query):
            continue
        var item := tree.create_item(root)
        item.set_text(0, label + (" [主线]" if key == "tasks" and bool(entry.get("isMain", false)) else ""))
        item.set_metadata(0, {"id": int(entry["id"]), "step_id": 0})
        if first == null:
            first = item
        if selection == item.get_metadata(0):
            selected = item
        if key == "tasks":
            for step in entry["steps"]:
                var child := tree.create_item(item)
                child.set_text(0, "%02d   %s" % [int(step["id"]), str(step["name"])])
                child.set_metadata(0, {"id": int(entry["id"]), "step_id": int(step["id"])})
                if selection == child.get_metadata(0):
                    selected = child
    if selected == null:
        selected = first
    if selected != null:
        selected.select(0)
        _show_selection(key, selected.get_metadata(0) as Dictionary)
    else:
        _show_selection(key, {})
    _updating_tree = false

# 切换条目前提交有效表单; 校验失败则恢复原选择, 保留尚未完成的输入.
func _on_item_selected(key: String) -> void:
    if _updating_tree:
        return
    var tree := trees[key] as Tree
    var selected := tree.get_selected()
    if selected == null:
        return
    var next_selection := selected.get_metadata(0) as Dictionary
    if next_selection == _selections[key]:
        return
    if apply_form(key) != OK:
        _updating_tree = true
        _restore_selection(tree.get_root(), _selections[key] as Dictionary)
        _updating_tree = false
        return
    _show_selection(key, next_selection)

func _on_search_changed(_text: String, key: String) -> void:
    if apply_form(key) == OK:
        _rebuild_tree(key)

func _restore_selection(item: TreeItem, selection: Dictionary) -> void:
    if item == null:
        return
    if item.get_metadata(0) == selection:
        item.select(0)
    for child in item.get_children():
        _restore_selection(child, selection)

func _show_selection(key: String, selection: Dictionary) -> void:
    _selections[key] = selection.duplicate()
    var entry: Dictionary = {}
    var label := "请选择条目"
    var kind := "task" if key == "tasks" else "reward"
    if not selection.is_empty():
        var entry_id := int(selection["id"])
        var step_id := int(selection.get("step_id", 0))
        entry = _document(key).get_entry(entry_id)
        label = str(entry["name"])
        if step_id > 0:
            entry = entry["steps"][step_id - 1]
            label += "  /  %02d %s" % [step_id, str(entry["name"])]
            kind = "step"
    (selection_labels[key] as Label).text = label
    _refresh_references(key)
    (forms[key] as MakeTaskRuntimeForm).edit_entry(kind, entry)
    _refresh_dirty_label()

func _refresh_references(key: String) -> void:
    var task_options: Array[Dictionary] = []
    var current_task_id := int((_selections["tasks"] as Dictionary).get("id", 0))
    for task in task_document.get_entries():
        if int(task["id"]) != current_task_id:
            task_options.append({"id": int(task["id"]), "name": str(task["name"])})
    var reward_options: Array[Dictionary] = [{"id": 0, "name": "不发放奖励"}]
    for reward in reward_document.get_entries():
        reward_options.append({"id": int(reward["id"]), "name": str(reward["name"])})
    (forms[key] as MakeTaskRuntimeForm).set_references(references, task_options, reward_options)

func _on_tab_changed(index: int) -> void:
    stop_bgm_preview()
    if _loaded:
        var previous_key := "tasks" if _previous_tab == 0 else "rewards"
        if _previous_tab in [0, 1]:
            apply_form(previous_key)
        if index in [0, 1]:
            var key := "tasks" if index == 0 else "rewards"
            _refresh_references(key)
            (forms[key] as MakeTaskRuntimeForm).refresh_reference_options()
    _previous_tab = index

func _on_form_changed(key: String) -> void:
    var error := _form_error(key)
    (forms[key] as MakeTaskRuntimeForm).set_validation_error(error)
    _refresh_dirty_label()
    _set_status(error if not error.is_empty() else "填写完成后点击保存全部.", not error.is_empty())

func _form_error(key: String) -> String:
    var selection := _selections[key] as Dictionary
    var form := forms[key] as MakeTaskRuntimeForm
    if selection.is_empty():
        return ""
    var error := _document(key).validate_edit(int(selection["id"]), form.data, int(selection.get("step_id", 0)))
    if not error.is_empty():
        var labels := {
            "characterLevel": "角色等级", "itemPossession": "持有道具", "taskCompleted": "完成任务",
            "description": "说明", "name": "名称", "rewardId": "奖励包", "itemId": "道具",
            "quantity": "数量", "completionConditions": "完成条件", "startConditions": "开始条件",
            "acceptConditions": "接取条件", "completionMode": "完成方式", "consumeItems": "提交消耗",
            "npcPetIds": "展示形象", "battleBgmIndex": "战斗音乐", "enemyGroupId": "敌群",
            "automatic": "自动完成", "submit": "玩家主动提交", "battleVictory": "战斗胜利",
            "tasks": "任务", "rewards": "奖励包", "challenge": "挑战", "steps": "步骤",
            "items": "物品", "isMain": "主线标记", "sort": "显示顺序", "kind": "条件类型", "level": "等级",
        }
        for field in labels:
            error = error.replace(field, labels[field])
        return error
    var steps: Array = []
    if key == "tasks":
        steps = form.data["steps"] if int(selection.get("step_id", 0)) == 0 else [form.data]
    for step in steps:
        if not step.has("challenge"):
            continue
        var challenge := step["challenge"] as Dictionary
        var enemy_id := int(challenge["enemyGroupId"])
        if not references.enemies.has(enemy_id):
            return "请选择有效的挑战敌群."
        var members := references.get_enemy_pet_ids(enemy_id)
        for pet_id in challenge["npcPetIds"]:
            if not members.has(int(pet_id)):
                return "%s 不属于当前挑战敌群, 请重新选择展示形象." % references.get_pet_name(int(pet_id))
    return ""

func _apply_all_forms() -> Error:
    if not _loaded:
        _set_status("运行配置尚未加载.", true)
        return ERR_UNCONFIGURED
    for key in ["tasks", "rewards"]:
        var error := apply_form(key)
        if error != OK:
            return error
    return OK

func _add_entry(key: String) -> void:
    if not _loaded or apply_form(key) != OK:
        return
    var document := _document(key)
    var entry_id := document.next_entry_id()
    var entry := DocumentScript.new_task(entry_id) if key == "tasks" else DocumentScript.new_reward(entry_id)
    if document.add_entry(entry) != OK:
        _set_status(document.last_error, true)
        return
    (search_edits[key] as LineEdit).text = ""
    _selections[key] = {"id": entry_id, "step_id": 0}
    _rebuild_tree(key)
    _set_status("已新增%s. 填写右侧表单后点击保存全部." % ("任务" if key == "tasks" else "奖励包"))

func _add_step() -> void:
    if not _loaded or apply_form("tasks") != OK:
        return
    var selection := _selections["tasks"] as Dictionary
    if selection.is_empty():
        _set_status("请先选择所属任务.", true)
        return
    var task_id := int(selection["id"])
    if task_document.add_step(task_id) != OK:
        _set_status(task_document.last_error, true)
        return
    _selections["tasks"] = {"id": task_id, "step_id": (task_document.get_entry(task_id)["steps"] as Array).size()}
    _rebuild_tree("tasks")
    _set_status("新步骤已追加到任务末尾. 可配置条件、奖励或挑战入口.")

func _request_delete(key: String) -> void:
    if not _loaded or apply_form(key) != OK or (_selections[key] as Dictionary).is_empty():
        return
    _delete_target = {"key": key, "selection": (_selections[key] as Dictionary).duplicate()}
    _delete_dialog.dialog_text = "删除当前%s? 保存全部后生效. 删除步骤会重新编号, 请确认无需兼容已有角色记录." % ("任务或步骤" if key == "tasks" else "奖励包")
    _delete_dialog.popup_centered()

func _confirm_delete() -> void:
    var key := str(_delete_target["key"])
    var selection := _delete_target["selection"] as Dictionary
    var document := _document(key)
    var step_id := int(selection.get("step_id", 0))
    var error := document.remove_step(int(selection["id"]), step_id) if step_id > 0 else document.remove_entry(int(selection["id"]))
    if error != OK:
        _set_status(document.last_error, true)
        return
    _selections[key] = {"id": int(selection["id"]), "step_id": 0} if step_id > 0 else {}
    _rebuild_tree(key)
    _set_status("已从内存删除. 保存全部后生效.")

func _request_reload() -> void:
    if has_unsaved_changes():
        _reload_dialog.popup_centered()
    else:
        _reload_files()

func _reload_files() -> void:
    load_files(task_document.file_path if _loaded else DEFAULT_TASK_PATH, reward_document.file_path if _loaded else DEFAULT_REWARD_PATH, _reference_dir)

func _document(key: String) -> MakeTaskRuntimeDocument:
    return task_document if key == "tasks" else reward_document

func _form_is_dirty(key: String) -> bool:
    return forms.has(key) and (forms[key] as MakeTaskRuntimeForm).is_dirty()

func _refresh_dirty_label() -> void:
    if dirty_label == null:
        return
    dirty_label.text = "尚未加载" if not _loaded else ("● 有未保存修改" if has_unsaved_changes() else "已保存")
    dirty_label.modulate = Color("e4b55d") if has_unsaved_changes() else Color("aab8cb")

func _set_status(message: String, is_error: bool = false) -> void:
    if status_label != null:
        status_label.text = message
        status_label.modulate = Color("ff8b98") if is_error else Color("aab8cb")

func _add_button(parent: Node, text: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size.y = 32
    button.pressed.connect(callback)
    parent.add_child(button)
    return button
