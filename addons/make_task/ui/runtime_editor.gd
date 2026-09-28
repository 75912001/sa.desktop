@tool
class_name MakeTaskRuntimeEditor
extends VBoxContainer

signal saved_tasks_changed(tasks: Array)

const DocumentScript := preload("res://addons/make_task/model/runtime_document.gd")
const WorkspaceScript := preload("res://addons/make_task/model/workspace_document.gd")
const TransactionScript := preload("res://addons/make_task/model/save_transaction.gd")
const ReferencesScript := preload("res://addons/make_task/model/editor_references.gd")
const FormScript := preload("res://addons/make_task/ui/runtime_form.gd")
const SET_THEME := preload("res://addons/make_set/make_set_theme.gd")
const SHARED_THEME := preload("res://addons/shared/stone_editor_theme.gd")
const EXPORT_STATE := preload("res://addons/shared/stone_editor_export_state.gd")
const DEFAULT_RAW_PATH := "res://config.raw/task.yaml"
const DEFAULT_REFERENCE_DIR := "res://../server/config"

var workspace: MakeTaskWorkspaceDocument = WorkspaceScript.new()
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
var catalog_status_select: OptionButton
var save_button: Button
var sync_button: Button

var _loaded := false
var _reference_dir := DEFAULT_REFERENCE_DIR
var _selections := {"tasks": {}, "rewards": {}}
var _updating_tree := false
var _previous_tab := 0
var _reload_dialog: ConfirmationDialog
var _delete_dialog: ConfirmationDialog
var _error_dialog: AcceptDialog
var _delete_target: Dictionary = {}
var _ui_scale := 1.0
var _updating_catalog_status := false
var _runtime_sync_state_cache: Dictionary = {}

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    _ui_scale = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
    add_theme_constant_override("separation", roundi(10 * _ui_scale))
    _build_interface()

func ensure_loaded() -> Error:
    return OK if _loaded else load_files()

func load_files(raw_path: String = DEFAULT_RAW_PATH, reference_dir: String = DEFAULT_REFERENCE_DIR) -> Error:
    stop_bgm_preview()
    var next_workspace := WorkspaceScript.new() as MakeTaskWorkspaceDocument
    var tasks := DocumentScript.new() as MakeTaskRuntimeDocument
    var rewards := DocumentScript.new() as MakeTaskRuntimeDocument
    var next_references := ReferencesScript.new() as MakeTaskEditorReferences
    var error := next_workspace.load_file(raw_path, tasks, rewards)
    if error == OK:
        error = next_references.load_files(reference_dir)
    if error != OK:
        var message := next_workspace.last_error if not next_workspace.last_error.is_empty() else next_references.last_error
        _set_status(message, true)
        return error
    workspace = next_workspace
    task_document = tasks
    reward_document = rewards
    references = next_references
    _reference_dir = reference_dir
    _loaded = true
    _runtime_sync_state_cache.clear()
    transaction.capture_runtime_targets()
    _refresh_catalog_status()
    for key in ["tasks", "rewards"]:
        _selections[key] = {}
        _rebuild_tree(key)
    _refresh_dirty_label()
    _set_status("任务RAW已加载. 保存RAW与同步C/S是两个独立操作.")
    saved_tasks_changed.emit(task_document.get_entries().duplicate(true))
    return OK

func has_unsaved_changes() -> bool:
    return (
        workspace.is_dirty(task_document, reward_document)
        or _form_is_dirty("tasks")
        or _form_is_dirty("rewards")
    )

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

func save_raw() -> Error:
    var error := _apply_all_forms()
    if error != OK:
        return error
    error = transaction.save_raw(workspace, task_document, reward_document, _reference_dir)
    if error != OK:
        _show_error("保存RAW失败", transaction.last_error)
        _set_status(transaction.last_error, true)
        return error
    for key in ["tasks", "rewards"]:
        _rebuild_tree(key)
    _refresh_dirty_label()
    _runtime_sync_state_cache.clear()
    _set_status("config.raw/task.yaml已安全保存. 运行配置尚未同步.")
    saved_tasks_changed.emit(task_document.get_entries().duplicate(true))
    return OK

func sync_runtime() -> Error:
    var error := _apply_all_forms()
    if error != OK:
        return error
    error = transaction.sync_runtime(workspace, task_document, reward_document, _reference_dir)
    if error != OK:
        _show_error("同步C/S失败", transaction.last_error)
        _set_status(transaction.last_error, true)
        return error
    _runtime_sync_state_cache.clear()
    _set_status("任务和奖励包已安全同步到server/client配置.")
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
    var toolbar_panel := PanelContainer.new()
    toolbar_panel.name = "TaskToolbarPanel"
    toolbar_panel.theme_type_variation = &"SetToolbarPanel"
    add_child(toolbar_panel)
    var toolbar := HBoxContainer.new()
    toolbar.add_theme_constant_override("separation", roundi(10 * _ui_scale))
    toolbar_panel.add_child(toolbar)
    var title := Label.new()
    title.text = "✦ 任务工坊"
    title.theme_type_variation = &"SetTitleLabel"
    toolbar.add_child(title)
    catalog_status_select = OptionButton.new()
    catalog_status_select.name = "CatalogStatus"
    catalog_status_select.tooltip_text = "任务目录整体编辑状态, 保存到config.raw/task.yaml的顶层status字段."
    catalog_status_select.add_item("发布")
    catalog_status_select.set_item_metadata(0, "published")
    catalog_status_select.add_item("草稿")
    catalog_status_select.set_item_metadata(1, "draft")
    catalog_status_select.item_selected.connect(_on_catalog_status_selected)
    toolbar.add_child(catalog_status_select)
    dirty_label = Label.new()
    dirty_label.text = "尚未加载"
    dirty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    dirty_label.theme_type_variation = &"SetMutedLabel"
    toolbar.add_child(dirty_label)
    var validate_button := _add_button(toolbar, "校验全部", validate_all)
    validate_button.tooltip_text = "检查当前全部任务和奖励包的结构、步骤 ID、条件及跨表引用. 只校验内存草稿, 不写入文件."
    save_button = _add_button(toolbar, "RAW尚未加载", save_raw)
    sync_button = _add_button(toolbar, "C/S尚未加载", sync_runtime)
    SHARED_THEME.apply_action_button(save_button, "RAW尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "任务RAW尚未加载")
    SHARED_THEME.apply_action_button(sync_button, "C/S尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "任务RAW尚未加载")
    var reload_button := _add_button(toolbar, "重新加载", _request_reload)
    reload_button.tooltip_text = "从config.raw/task.yaml重新加载任务和奖励包. 有未保存修改时会先要求确认."
    tabs = TabContainer.new()
    tabs.name = "TaskEditorTabs"
    tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    # 页签内容的显隐会延后到布局更新, 收到切页信号时就先停止试听.
    tabs.tab_changed.connect(_on_tab_changed)
    add_child(tabs)
    _build_config_page("tasks", "运行任务")
    _build_config_page("rewards", "奖励包")
    var status_panel := PanelContainer.new()
    status_panel.theme_type_variation = &"SetStatusPanel"
    add_child(status_panel)
    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.theme_type_variation = &"SetMutedLabel"
    status_panel.add_child(status_label)
    _reload_dialog = ConfirmationDialog.new()
    _reload_dialog.title = "重新加载任务配置"
    _reload_dialog.dialog_text = "存在未保存修改. 重新加载会放弃这些修改, 是否继续?"
    _reload_dialog.confirmed.connect(_reload_files)
    _reload_dialog.theme = theme
    add_child(_reload_dialog)
    _delete_dialog = ConfirmationDialog.new()
    _delete_dialog.title = "删除配置"
    _delete_dialog.confirmed.connect(_confirm_delete)
    _delete_dialog.theme = theme
    add_child(_delete_dialog)
    _error_dialog = AcceptDialog.new()
    _error_dialog.min_size = Vector2i(720, 260)
    _error_dialog.theme = theme
    add_child(_error_dialog)

func _build_config_page(key: String, title: String) -> void:
    var margin := MarginContainer.new()
    margin.name = title
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, roundi(8 * _ui_scale))
    tabs.add_child(margin)
    var page := HSplitContainer.new()
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    margin.add_child(page)
    var left_panel := PanelContainer.new()
    left_panel.custom_minimum_size.x = roundi(275 * _ui_scale)
    left_panel.theme_type_variation = &"SetPanePanel"
    page.add_child(left_panel)
    var left := VBoxContainer.new()
    left.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    left_panel.add_child(left)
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
    tree.theme_type_variation = &"SetListTree"
    tree.item_selected.connect(_on_item_selected.bind(key))
    trees[key] = tree
    left.add_child(tree)
    var hint := Label.new()
    hint.text = "选择任务编辑基本信息\n展开任务, 选择步骤配置玩法" if key == "tasks" else "奖励包可被多个任务步骤复用"
    hint.theme_type_variation = &"SetMutedLabel"
    left.add_child(hint)
    var right_panel := PanelContainer.new()
    right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right_panel.theme_type_variation = &"SetPanePanel"
    page.add_child(right_panel)
    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    right_panel.add_child(right)
    var selection_label := Label.new()
    selection_label.text = "请选择条目"
    selection_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    selection_label.theme_type_variation = &"SetPaneTitle"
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
    _set_status(error if not error.is_empty() else "填写完成后点击保存RAW.", not error.is_empty())

func _form_error(key: String) -> String:
    var selection := _selections[key] as Dictionary
    var form := forms[key] as MakeTaskRuntimeForm
    if selection.is_empty():
        return ""
    var error := _document(key).validate_edit(int(selection["id"]), form.data, int(selection.get("step_id", 0)))
    if not error.is_empty():
        var labels := {
            "characterLevel": "角色等级", "itemPossession": "持有道具", "taskCompleted": "完成任务",
            "anyTaskRewardsClaimed": "任一任务奖励已全部领取", "taskIds": "任务列表",
            "description": "说明", "name": "名称", "rewardId": "奖励包", "itemId": "道具",
            "quantity": "数量", "completionConditions": "完成条件", "startConditions": "开始条件",
            "acceptConditions": "接取条件", "completionMode": "完成方式", "consumeItems": "提交消耗",
            "npcs": "展示形象", "battleBgmIndex": "战斗音乐", "enemyGroupId": "敌群",
            "automatic": "自动完成", "submit": "玩家主动提交", "battleVictory": "战斗胜利",
            "tasks": "任务", "rewards": "奖励包", "challenge": "挑战", "steps": "步骤",
            "items": "物品", "isMain": "主线标记", "sort": "显示顺序", "kind": "条件类型", "level": "等级",
        }
        for field in labels:
            error = error.replace(field, labels[field])
        return error
    var steps: Array = []
    if key == "tasks":
        if int(selection.get("step_id", 0)) == 0:
            var npc := form.data.get("npc", {}) as Dictionary
            if not npc.is_empty():
                var preview := references.get_visual_preview(npc["visual"] as Dictionary)
                if preview.has("error"):
                    return str(preview["error"])
        steps = form.data["steps"] if int(selection.get("step_id", 0)) == 0 else [form.data]
    for step in steps:
        if not step.has("challenge"):
            continue
        var challenge := step["challenge"] as Dictionary
        var enemy_id := int(challenge["enemyGroupId"])
        if not references.enemies.has(enemy_id):
            return "请选择有效的挑战敌群."
        for npc in challenge["npcs"]:
            var visual := npc["visual"] as Dictionary
            if not references.enemy_has_appearance(enemy_id, visual):
                var appearance_name := references.get_pet_name(int(visual.get("petId", 0))) if visual.get("type") == "pet" else references.get_character_name(int(visual.get("characterId", 0)))
                return "%s 不属于当前挑战敌群, 请重新选择展示形象." % appearance_name
            var preview := references.get_visual_preview(visual)
            if preview.has("error"):
                return str(preview["error"])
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
    _set_status("已新增%s. 填写右侧表单后点击保存RAW." % ("任务" if key == "tasks" else "奖励包"))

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
    _delete_dialog.dialog_text = "删除当前%s? 保存RAW后生效. 删除步骤会重新编号, 请确认无需兼容已有角色记录." % ("任务或步骤" if key == "tasks" else "奖励包")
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
    _set_status("已从内存删除. 保存RAW后生效.")

func _request_reload() -> void:
    if has_unsaved_changes():
        _reload_dialog.popup_centered()
    else:
        _reload_files()

func _reload_files() -> void:
    load_files(workspace.file_path if _loaded else DEFAULT_RAW_PATH, _reference_dir)

func _document(key: String) -> MakeTaskRuntimeDocument:
    return task_document if key == "tasks" else reward_document

func _form_is_dirty(key: String) -> bool:
    return forms.has(key) and (forms[key] as MakeTaskRuntimeForm).is_dirty()

func _refresh_dirty_label() -> void:
    if dirty_label == null:
        return
    dirty_label.text = "尚未加载" if not _loaded else ("● 有未保存修改" if has_unsaved_changes() else "已保存")
    dirty_label.add_theme_color_override(
        "font_color",
        get_theme_color("font_color", "SetStatusDraft") if has_unsaved_changes() else get_theme_color("font_color", "SetMutedLabel")
    )
    _refresh_action_buttons()

func _refresh_catalog_status() -> void:
    if catalog_status_select == null or not _loaded:
        return
    _updating_catalog_status = true
    catalog_status_select.select(0 if workspace.status == "published" else 1)
    _apply_catalog_status_color(workspace.status)
    _updating_catalog_status = false

func _on_catalog_status_selected(index: int) -> void:
    if _updating_catalog_status or not _loaded:
        return
    var status := str(catalog_status_select.get_item_metadata(index))
    var error := workspace.set_status(status)
    if error != OK:
        _show_error("状态修改失败", workspace.last_error)
        _refresh_catalog_status()
        return
    _apply_catalog_status_color(status)
    _runtime_sync_state_cache.clear()
    _refresh_dirty_label()
    _set_status("任务目录整体状态已修改, 尚未保存RAW.")

func _apply_catalog_status_color(status: String) -> void:
    var color := SET_THEME.status_color(self, status)
    for color_name in ["font_color", "font_focus_color", "font_hover_color", "font_hover_pressed_color", "font_pressed_color"]:
        catalog_status_select.add_theme_color_override(color_name, color)

func _refresh_action_buttons() -> void:
    if save_button == null or sync_button == null:
        return
    var raw_path := ProjectSettings.globalize_path(DEFAULT_RAW_PATH).simplify_path()
    var output_paths := transaction.runtime_paths()
    var runtime_details := "同步位置:\nS task: %s\nC task: %s\nS reward: %s\nC reward: %s" % [
        ProjectSettings.globalize_path(output_paths[0]).simplify_path(),
        ProjectSettings.globalize_path(output_paths[1]).simplify_path(),
        ProjectSettings.globalize_path(output_paths[2]).simplify_path(),
        ProjectSettings.globalize_path(output_paths[3]).simplify_path(),
    ]
    if not _loaded:
        SHARED_THEME.apply_action_button(save_button, "RAW尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "任务RAW尚未加载\n保存位置: %s" % raw_path)
        SHARED_THEME.apply_action_button(sync_button, "C/S尚未加载", SHARED_THEME.ACTION_BLOCKED, true, "任务RAW尚未加载\n%s" % runtime_details)
        return
    if has_unsaved_changes():
        SHARED_THEME.apply_action_button(save_button, "保存RAW *", SHARED_THEME.ACTION_NEEDS, false, "存在未保存修改\n保存位置: %s" % raw_path)
        SHARED_THEME.apply_action_button(sync_button, "请先保存RAW", SHARED_THEME.ACTION_BLOCKED, true, "必须先保存RAW再检查并同步C/S\n%s" % runtime_details)
        return
    SHARED_THEME.apply_action_button(save_button, "RAW已保存", SHARED_THEME.ACTION_COMPLETE, true, "当前没有需要保存的RAW修改\n保存位置: %s" % raw_path)
    if _runtime_sync_state_cache.is_empty():
        _runtime_sync_state_cache = _inspect_runtime_sync_state()
    match str(_runtime_sync_state_cache.get("state", SHARED_THEME.ACTION_ERROR)):
        SHARED_THEME.ACTION_COMPLETE:
            SHARED_THEME.apply_action_button(sync_button, "C/S已同步", SHARED_THEME.ACTION_COMPLETE, true, "RAW生成的数据与C/S运行配置一致\n%s" % runtime_details)
        SHARED_THEME.ACTION_NEEDS:
            var mismatch_count := int((_runtime_sync_state_cache.get("paths", []) as Array).size())
            SHARED_THEME.apply_action_button(sync_button, "同步C/S *", SHARED_THEME.ACTION_NEEDS, false, "发现%d个运行配置与RAW生成的数据不一致\n%s" % [mismatch_count, runtime_details])
        _:
            SHARED_THEME.apply_action_button(sync_button, "C/S校验失败", SHARED_THEME.ACTION_ERROR, false, "%s\n%s" % [str(_runtime_sync_state_cache.get("message", "运行配置状态检查失败")), runtime_details])

func _inspect_runtime_sync_state(override_paths: Array = []) -> Dictionary:
    if not _loaded or has_unsaved_changes():
        return EXPORT_STATE.blocked()
    if workspace.has_external_change():
        return EXPORT_STATE.invalid("任务RAW已被外部修改, 请重新加载后再操作.")
    var validation_error := transaction.validate(task_document, reward_document, _reference_dir)
    if validation_error != OK:
        return EXPORT_STATE.invalid(transaction.last_error)
    var rendered := transaction.render_runtime_outputs(workspace, task_document, reward_document, override_paths)
    if rendered.has("error"):
        return EXPORT_STATE.invalid(str(rendered["error"]))
    var outputs: Array[Dictionary] = []
    outputs.assign(rendered["outputs"] as Array)
    return EXPORT_STATE.inspect_yaml_outputs(outputs)

func _set_status(message: String, is_error: bool = false) -> void:
    if status_label != null:
        status_label.text = message
        status_label.add_theme_color_override(
            "font_color",
            get_theme_color("font_color", "SetDangerButton") if is_error else get_theme_color("font_color", "SetMutedLabel")
        )
    if _loaded:
        _refresh_action_buttons()

func _show_error(title: String, message: String) -> void:
    _error_dialog.title = title
    _error_dialog.dialog_text = message
    _error_dialog.popup_centered()

func _add_button(parent: Node, text: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size.y = 32
    button.pressed.connect(callback)
    parent.add_child(button)
    return button
