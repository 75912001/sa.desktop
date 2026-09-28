@tool
class_name MakeTaskMain
extends Control

const TaskCatalogScript := preload("res://addons/make_task/model/task_catalog.gd")
const RuntimeEditorScript := preload("res://addons/make_task/ui/runtime_editor.gd")
const RemovalHistoryScript := preload("res://addons/make_task/model/removal_history.gd")
const SET_THEME := preload("res://addons/make_set/make_set_theme.gd")
const DEFAULT_TASK_PATH := "res://../server/docs/任务/task.yaml"
const MAX_RECORDS_PER_GROUP := 12

var catalog: MakeTaskCatalog = TaskCatalogScript.new()
var removal_history := RemovalHistoryScript.new()
var removal_history_path := RemovalHistoryScript.DEFAULT_PATH
var search_edit: LineEdit
var task_tree: Tree
var summary_label: Label
var detail_title: Label
var detail_text: RichTextLabel
var evidence_title: Label
var evidence_text: RichTextLabel
var status_label: Label
var workspace_split: HSplitContainer
var runtime_editor: MakeTaskRuntimeEditor

var _interface_built := false
var _catalog_loaded := false
var _saved_runtime_tasks: Array = []
var _original_tab_index := -1
var _ui_scale := 1.0

func _ready() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _ui_scale = SET_THEME.apply(self)
    if not _interface_built:
        _build_interface()

# 只在用户真正切换到“任务”主屏后读取约3.6MB证据YAML, 避免启用插件时拖慢
# Godot其余编辑工作. 后续再次切换复用已校验目录, “重新加载”才主动重读磁盘.
func activate_editor() -> void:
    if not _interface_built:
        _build_interface()
    runtime_editor.ensure_loaded()
    if not _catalog_loaded:
        load_catalog(DEFAULT_TASK_PATH)

func shutdown_editor() -> void:
    runtime_editor.stop_bgm_preview()

func load_catalog(path: String = DEFAULT_TASK_PATH) -> Error:
    runtime_editor.tabs.set_tab_tooltip(
        _original_tab_index,
        "资料加载路径:\n%s" % ProjectSettings.globalize_path(path).simplify_path()
    )
    var error := catalog.load_from_path(path)
    var message := catalog.last_error
    if error == OK:
        error = removal_history.load_file(removal_history_path)
        message = removal_history.last_error
    if error == OK:
        error = _record_saved_runtime_tasks()
        message = removal_history.last_error
    if error != OK:
        _catalog_loaded = false
        task_tree.clear()
        summary_label.text = "任务资料加载失败"
        detail_title.text = "任务资料加载失败"
        detail_text.text = message
        evidence_title.text = "原版证据"
        evidence_text.text = ""
        _set_status(message, true)
        return error
    _catalog_loaded = true
    _rebuild_tree()
    _set_status("原版任务资料及证据已加载, 本页只读, 不写入运行配置.")
    return OK

func _build_interface() -> void:
    _interface_built = true
    var background := PanelContainer.new()
    background.name = "TaskBackground"
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.theme_type_variation = &"SetRootPanel"
    add_child(background)

    var page_margin := MarginContainer.new()
    for side in ["left", "top", "right", "bottom"]:
        page_margin.add_theme_constant_override("margin_" + side, roundi(12 * _ui_scale))
    background.add_child(page_margin)

    var page := VBoxContainer.new()
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_theme_constant_override("separation", roundi(10 * _ui_scale))
    page_margin.add_child(page)

    runtime_editor = RuntimeEditorScript.new() as MakeTaskRuntimeEditor
    # 运行编辑器会创建独立弹窗, 显式传递主题可保证弹窗与主屏使用同一套样式.
    runtime_editor.theme = theme
    runtime_editor.saved_tasks_changed.connect(_on_saved_tasks_changed)
    page.add_child(runtime_editor)
    var original_page := MarginContainer.new()
    original_page.name = "原版资料"
    original_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    original_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    for side in ["left", "top", "right", "bottom"]:
        original_page.add_theme_constant_override("margin_" + side, roundi(8 * _ui_scale))
    runtime_editor.tabs.add_child(original_page)
    _original_tab_index = runtime_editor.tabs.get_tab_count() - 1
    runtime_editor.tabs.set_tab_tooltip(
        _original_tab_index,
        "资料加载路径:\n%s" % ProjectSettings.globalize_path(DEFAULT_TASK_PATH).simplify_path()
    )

    var original_content := VBoxContainer.new()
    original_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    original_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    original_content.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    original_page.add_child(original_content)

    var header_panel := PanelContainer.new()
    header_panel.theme_type_variation = &"SetFilterPanel"
    original_content.add_child(header_panel)
    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    header_panel.add_child(header)
    var title := Label.new()
    title.text = "原版资料(只读)"
    title.theme_type_variation = &"SetPaneTitle"
    header.add_child(title)
    summary_label = Label.new()
    summary_label.text = "尚未加载任务资料"
    summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    summary_label.theme_type_variation = &"SetMutedLabel"
    header.add_child(summary_label)
    var reload_button := Button.new()
    reload_button.text = "重新加载"
    reload_button.tooltip_text = "重新读取task.yaml及三份只读证据文件"
    reload_button.pressed.connect(func() -> void: load_catalog(DEFAULT_TASK_PATH))
    header.add_child(reload_button)

    workspace_split = HSplitContainer.new()
    workspace_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    workspace_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    original_content.add_child(workspace_split)

    var tree_surface := PanelContainer.new()
    tree_surface.custom_minimum_size.x = roundi(360 * _ui_scale)
    tree_surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
    tree_surface.theme_type_variation = &"SetPanePanel"
    workspace_split.add_child(tree_surface)
    var tree_panel := VBoxContainer.new()
    tree_panel.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    tree_surface.add_child(tree_panel)
    search_edit = LineEdit.new()
    search_edit.placeholder_text = "搜索版本、任务、阶段、类型或原始job id"
    search_edit.clear_button_enabled = true
    search_edit.text_changed.connect(_on_search_changed)
    tree_panel.add_child(search_edit)
    task_tree = Tree.new()
    task_tree.columns = 1
    task_tree.hide_root = true
    task_tree.allow_reselect = true
    task_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    task_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
    task_tree.theme_type_variation = &"SetListTree"
    task_tree.item_selected.connect(_on_tree_item_selected)
    tree_panel.add_child(task_tree)

    var content_split := HSplitContainer.new()
    content_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    workspace_split.add_child(content_split)
    var detail_panel := _create_text_panel("任务配置")
    detail_panel.custom_minimum_size.x = 340
    content_split.add_child(detail_panel)
    var detail_content := detail_panel.get_child(0) as VBoxContainer
    detail_title = detail_content.get_child(0) as Label
    detail_text = detail_content.get_child(1) as RichTextLabel
    var evidence_panel := _create_text_panel("原版证据")
    evidence_panel.custom_minimum_size.x = 480
    content_split.add_child(evidence_panel)
    var evidence_content := evidence_panel.get_child(0) as VBoxContainer
    evidence_title = evidence_content.get_child(0) as Label
    evidence_text = evidence_content.get_child(1) as RichTextLabel

    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.theme_type_variation = &"SetMutedLabel"
    original_content.add_child(status_label)

func _create_text_panel(title: String) -> PanelContainer:
    var panel := PanelContainer.new()
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.theme_type_variation = &"SetPanePanel"
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", roundi(8 * _ui_scale))
    panel.add_child(content)
    var heading := Label.new()
    heading.text = title
    heading.theme_type_variation = &"SetPaneTitle"
    content.add_child(heading)
    var body := RichTextLabel.new()
    body.bbcode_enabled = false
    body.fit_content = false
    body.scroll_active = true
    body.selection_enabled = true
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_color_override("default_color", theme.get_color("font_color", "Label"))
    content.add_child(body)
    return panel

# 运行任务 ID 自动分配, 不能用数字后缀猜测原版任务. 首次按完整名称匹配,
# 随后记录稳定的原版 ID, 保证运行任务改名、删除或编辑器重启后都不会恢复.
func _record_saved_runtime_tasks() -> Error:
    var runtime_names: Dictionary = {}
    for task in _saved_runtime_tasks:
        runtime_names[str(task["name"]).strip_edges()] = true
    var removed_ids: Array[String] = []
    for task in catalog.tasks:
        if runtime_names.has(str(task["name"]).strip_edges()):
            removed_ids.append(str(task["id"]))
    return removal_history.record_task_ids(removed_ids)

func _on_saved_tasks_changed(tasks: Array) -> void:
    _saved_runtime_tasks = tasks.duplicate(true)
    if not _catalog_loaded:
        return
    if _record_saved_runtime_tasks() != OK:
        var message := "运行配置已加载或保存, 但原版资料移除记录更新失败: %s" % removal_history.last_error
        _set_status(message, true)
        runtime_editor._set_status(message, true)
        return
    _rebuild_tree()
    _set_status("已加入运行任务的条目已从原版资料移除.")

func _get_reference_tasks_for_version(version: String, query: String = "") -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for task in catalog.get_tasks_for_version(version):
        if not removal_history.task_ids.has(str(task["id"])) and _task_matches(task, version, query):
            result.append(task)
    return result

func _rebuild_tree() -> void:
    task_tree.clear()
    var root := task_tree.create_item()
    var query := search_edit.text.strip_edges().to_lower()
    var first_selectable: TreeItem
    var task_count := 0
    var stage_count := 0
    for version in catalog.get_version_keys():
        var version_tasks: Array[Dictionary] = []
        for task in _get_reference_tasks_for_version(version):
            task_count += 1
            stage_count += (task["stages"] as Array).size()
            if _task_matches(task, version, query):
                version_tasks.append(task)
        if version_tasks.is_empty():
            continue
        var version_item := task_tree.create_item(root)
        version_item.set_text(0, "%s (%d)" % [catalog.version_label(version), version_tasks.size()])
        version_item.set_metadata(0, {"kind": "version", "version": version})
        version_item.collapsed = false
        for task in version_tasks:
            var task_item := task_tree.create_item(version_item)
            var stages := task["stages"] as Array
            task_item.set_text(0, "%s · %s (%d阶段)" % [str(task["id"]), str(task["name"]), stages.size()])
            task_item.set_metadata(0, {"kind": "task", "taskId": str(task["id"])})
            task_item.collapsed = query.is_empty()
            if first_selectable == null:
                first_selectable = task_item
            for raw_stage in stages:
                var stage := raw_stage as Dictionary
                var stage_item := task_tree.create_item(task_item)
                stage_item.set_text(0, "%s · %s" % [str(stage["stageId"]), str(stage["name"])])
                stage_item.set_metadata(0, {
                    "kind": "stage",
                    "taskId": str(task["id"]),
                    "stageId": str(stage["stageId"]),
                })
    summary_label.text = "%d条任务 / %d个阶段 / 已移除%d条" % [task_count, stage_count, catalog.get_task_count() - task_count]
    if first_selectable == null:
        detail_title.text = "没有匹配任务"
        detail_text.text = "请调整搜索条件."
        evidence_title.text = "原版证据"
        evidence_text.text = ""
        return
    first_selectable.select(0)
    _show_selected_item(first_selectable)

func _task_matches(task: Dictionary, version: String, query: String) -> bool:
    if query.is_empty():
        return true
    var fields: Array[String] = [
        str(task.get("id", "")),
        str(task.get("name", "")),
        catalog.version_label(version),
        str(task.get("sourceCategory", "")),
        str(task.get("taskType", "")),
    ]
    for raw_job_id in (task["legacyRefs"] as Dictionary).get("jobIds", []) as Array:
        fields.append(str(raw_job_id))
    for raw_stage in task["stages"] as Array:
        fields.append(str((raw_stage as Dictionary).get("stageId", "")))
        fields.append(str((raw_stage as Dictionary).get("name", "")))
    return " ".join(fields).to_lower().contains(query)

func _on_search_changed(_text: String) -> void:
    if _catalog_loaded:
        _rebuild_tree()

func _on_tree_item_selected() -> void:
    _show_selected_item(task_tree.get_selected())

func _show_selected_item(item: TreeItem) -> void:
    if item == null or item.get_metadata(0) is not Dictionary:
        return
    var metadata := item.get_metadata(0) as Dictionary
    match str(metadata.get("kind", "")):
        "version":
            _show_version(str(metadata["version"]))
        "task":
            _show_task(catalog.get_task(str(metadata["taskId"])))
        "stage":
            var task_id := str(metadata["taskId"])
            var stage_id := str(metadata["stageId"])
            _show_stage(catalog.get_task(task_id), catalog.get_stage(task_id, stage_id))
        _:
            pass

func _show_version(version: String) -> void:
    var version_tasks := _get_reference_tasks_for_version(version, search_edit.text.strip_edges().to_lower())
    var stage_count := 0
    for task in version_tasks:
        stage_count += (task["stages"] as Array).size()
    detail_title.text = "首次出现版本 %s" % catalog.version_label(version)
    detail_text.text = "任务: %d\n阶段: %d\n\n选择任务查看配置." % [version_tasks.size(), stage_count]
    evidence_title.text = "原版证据"
    evidence_text.text = "选择具体阶段后查看任务日志、原版文件行号、NPC脚本和敌人候选."

func _show_task(task: Dictionary) -> void:
    if task.is_empty():
        return
    var version := catalog.version_label(catalog.version_key(task))
    var repeat_policy := task["repeatPolicy"] as Dictionary
    var legacy_refs := task["legacyRefs"] as Dictionary
    detail_title.text = "%s · %s" % [str(task["id"]), str(task["name"])]
    detail_text.text = "\n".join([
        "首次出现版本: %s" % version,
        "版本核对状态: %s" % str(task["firstVersionStatus"]),
        "任务范围: %s" % _scope_label(str(task["scope"])),
        "任务类型: %s" % _task_type_label(str(task["taskType"])),
        "任务核对状态: %s" % _review_label(catalog.get_task_review_status(task)),
        "循环模式: %s (%s)" % [_repeat_label(str(repeat_policy["mode"])), _review_label(str(repeat_policy["reviewStatus"]))],
        "原始job id: %s" % _join_values(legacy_refs["jobIds"] as Array),
        "阶段数量: %d" % (task["stages"] as Array).size(),
        "前置任务: %d项" % (task["prerequisites"] as Array).size(),
        "任务NPC角色: %d项" % (task["actors"] as Array).size(),
        "来源分类: %s" % str(task.get("sourceCategory", "原版主任务")),
        "",
        "未核对字段保持为空; 空值不表示原版没有对应内容.",
    ])
    evidence_title.text = "原版证据"
    evidence_text.text = "选择该任务下的阶段后加载对应证据."

func _show_stage(task: Dictionary, stage: Dictionary) -> void:
    if task.is_empty() or stage.is_empty():
        return
    var legacy_refs := stage["legacyRefs"] as Dictionary
    var job_label := _optional_int_label(legacy_refs.get("jobId"))
    var detail_lines: Array[String] = [
        "所属任务: %s · %s" % [str(task["id"]), str(task["name"])],
        "核对状态: %s" % _review_label(str(stage["reviewStatus"])),
        "原始job id: %s" % job_label,
        "事件旗标: %s" % _join_values(legacy_refs["eventFlags"] as Array),
        "接取条件: %d项" % (stage["startConditions"] as Array).size(),
        "接取条件明细: %s" % _format_start_conditions(stage["startConditions"] as Array),
        "任务目标: %d项" % (stage["objectives"] as Array).size(),
        "NPC交互: %d项" % (stage["interactions"] as Array).size(),
        "任务奖励: %d项" % (stage["rewards"] as Array).size(),
        "推进关系: %d项" % (stage["transitions"] as Array).size(),
    ]
    var internal_setup_notes := stage.get("internalSetupNotes", []) as Array
    if not internal_setup_notes.is_empty():
        detail_lines.append("")
        detail_lines.append("设置说明(内部查看):")
        for raw_note in internal_setup_notes:
            detail_lines.append("- %s" % str(raw_note))
    detail_lines.append_array([
        "",
        "上述空字段表示尚未人工确认, 不是任务没有对应内容.",
    ])
    detail_title.text = "%s · %s" % [str(stage["stageId"]), str(stage["name"])]
    detail_text.text = "\n".join(detail_lines)
    evidence_title.text = "原版证据" if job_label == "无" else "原版证据 · job %s" % job_label
    evidence_text.text = _format_stage_evidence(catalog.get_stage_evidence(str(task["id"]), str(stage["stageId"])))

func _format_stage_evidence(evidence: Dictionary) -> String:
    if evidence.is_empty():
        return "没有找到关联证据."
    var lines: Array[String] = []
    var job := evidence.get("job", {}) as Dictionary
    var rows := job.get("rows", []) as Array
    lines.append("[任务日志]")
    if rows.is_empty():
        lines.append("无")
    for raw_row in rows:
        var row := raw_row as Dictionary
        lines.append("第%d行 | %s | %s | %s" % [int(row.get("sourceLine", 0)), str(row.get("rule", "")), str(row.get("explanation", "")), str(row.get("state", ""))])
    lines.append("")
    lines.append("[事件旗标]")
    var flags := evidence.get("flags", []) as Array
    if flags.is_empty():
        lines.append("无")
    for raw_flag in flags:
        var flag := raw_flag as Dictionary
        var hit_parts: Array[String] = []
        for hit_kind in (flag.get("hits", {}) as Dictionary).keys():
            hit_parts.append("%s=%d" % [str(hit_kind), ((flag["hits"] as Dictionary)[hit_kind] as Array).size()])
        lines.append("事件旗标: %d | 直接脚本候选: %d | %s" % [int(flag["eventFlag"]), (flag.get("directSourceCandidates", []) as Array).size(), ", ".join(hit_parts)])
    _append_original_sources(lines, evidence.get("originalSources", []) as Array)
    _append_direct_sources(lines, evidence.get("directSources", []) as Array)
    _append_battle_sources(lines, evidence.get("battleSources", []) as Array)
    _append_enemies(lines, evidence.get("enemies", []) as Array)
    return "\n".join(lines)

func _append_original_sources(lines: Array[String], sources: Array) -> void:
    lines.append("")
    lines.append("[原版来源] 共%d份" % sources.size())
    if sources.is_empty():
        lines.append("无")
    for raw_source in sources:
        var source := raw_source as Dictionary
        lines.append("- %s | %s:L%d-L%d | %s" % [str(source.get("source", "")), str(source.get("path", "")), int(source.get("lineStart", 0)), int(source.get("lineEnd", 0)), str(source.get("note", ""))])

func _append_direct_sources(lines: Array[String], sources: Array) -> void:
    lines.append("")
    lines.append("[NPC脚本直接候选] 共%d份" % sources.size())
    for raw_source in sources:
        var source := raw_source as Dictionary
        lines.append("- %s | 关系: %s" % [str(source.get("source", "")), _join_values(source.get("directRelationKinds", []) as Array)])
        _append_npc_placements(lines, source.get("npcPlacements", []) as Array)
        for raw_block in source.get("eventBlocks", []) as Array:
            var block := raw_block as Dictionary
            lines.append("  事件块%d | EventNo=%s" % [int(block.get("block", 0)), _join_values(block.get("eventNumbers", []) as Array)])
            _append_semantic(lines, block.get("semantic", {}) as Dictionary, "    ")

func _append_battle_sources(lines: Array[String], sources: Array) -> void:
    lines.append("")
    lines.append("[战斗脚本候选] 共%d份" % sources.size())
    for raw_source in sources:
        var source := raw_source as Dictionary
        lines.append("- %s | 证据级别: %s | enemyno: %s" % [str(source.get("source", "")), str(source.get("evidenceLevel", "")), _join_values(source.get("enemyIds", []) as Array)])
        _append_npc_placements(lines, source.get("npcPlacements", []) as Array)
        _append_semantic(lines, source.get("semantic", {}) as Dictionary, "  ")

func _append_npc_placements(lines: Array[String], placements: Array) -> void:
    for index in range(mini(placements.size(), MAX_RECORDS_PER_GROUP)):
        var placement := placements[index] as Dictionary
        lines.append("  NPC: %s | frame=%d | map=%d | born=%s | create=%s" % [str(placement.get("name", "")), int(placement.get("frameId", 0)), int(placement.get("floorId", 0)), str(placement.get("bornCenter", [])), str(placement.get("createSource", ""))])
    if placements.size() > MAX_RECORDS_PER_GROUP:
        lines.append("  ...另有%d个NPC放置记录, 请查看原始证据文件." % (placements.size() - MAX_RECORDS_PER_GROUP))

func _append_semantic(lines: Array[String], semantic: Dictionary, indent: String) -> void:
    var group_labels := {
        "conditions": "条件",
        "dialogues": "对白",
        "options": "选项",
        "rewardsAndStateChanges": "奖励/状态",
        "battleAndWarp": "战斗/传送",
    }
    for key in group_labels.keys():
        var records := semantic.get(key, []) as Array
        if records.is_empty():
            continue
        lines.append("%s%s(%d):" % [indent, str(group_labels[key]), records.size()])
        for index in range(mini(records.size(), MAX_RECORDS_PER_GROUP)):
            var record := records[index] as Dictionary
            lines.append("%s  L%d %s=%s" % [indent, int(record.get("line", 0)), str(record.get("key", "")), str(record.get("value", ""))])
        if records.size() > MAX_RECORDS_PER_GROUP:
            lines.append("%s  ...另有%d条, 请查看原始证据文件." % [indent, records.size() - MAX_RECORDS_PER_GROUP])

func _append_enemies(lines: Array[String], enemies: Array) -> void:
    lines.append("")
    lines.append("[敌人候选] 共%d个" % enemies.size())
    for raw_enemy in enemies:
        var candidate := raw_enemy as Dictionary
        var enemy := candidate.get("enemy", {}) as Dictionary
        var enemy_values := enemy.get("values", {}) as Dictionary
        var template := candidate.get("template", {}) as Dictionary
        lines.append("- enemyId=%d %s | Lv%d-%d | templateId=%d %s | frame=%d" % [int(candidate.get("enemyId", 0)), str(enemy.get("name", "")), int(enemy_values.get("levelMin", 0)), int(enemy_values.get("levelMax", 0)), int(enemy_values.get("templateId", 0)), str(template.get("name", "")), int(template.get("frameId", 0))])

func _join_values(values: Array) -> String:
    var parts: Array[String] = []
    for value in values:
        parts.append(str(value))
    return ", ".join(parts) if not parts.is_empty() else "无"

func _optional_int_label(value) -> String:
    return str(int(value)) if typeof(value) == TYPE_INT else "无"

func _format_start_conditions(conditions: Array) -> String:
    var parts: Array[String] = []
    for raw_condition in conditions:
        var condition := raw_condition as Dictionary
        match str(condition["kind"]):
            "characterLevel":
                parts.append("角色等级至少%d级" % int(condition["minimum"]))
            "itemPossession":
                parts.append("持有%s(id=%d) x%d" % [str(condition.get("itemName", "道具")), int(condition["itemId"]), int(condition["quantity"])])
            "timeOfDay":
                var value := str(condition["value"])
                parts.append("时段为%s" % {"day": "白天", "night": "夜晚"}.get(value, value))
            _:
                parts.append(str(condition["kind"]))
    return ", ".join(parts) if not parts.is_empty() else "无"

func _task_type_label(task_type: String) -> String:
    return {"quest": "任务", "dungeon": "洞窟", "activity": "活动", "route": "路线"}.get(task_type, task_type)

func _review_label(status: String) -> String:
    return {"unreviewed": "未核对", "partial": "部分核对", "verified": "已确认"}.get(status, status)

func _scope_label(scope: String) -> String:
    return "原版" if scope == "original" else "扩展"

func _repeat_label(mode: String) -> String:
    return {"unknown": "待确认", "once": "仅一次", "repeatable": "可循环", "daily": "每日循环"}.get(mode, mode)

func _set_status(message: String, is_error: bool = false) -> void:
    status_label.text = message
    status_label.add_theme_color_override(
        "font_color",
        theme.get_color("font_color", "SetDangerButton") if is_error else theme.get_color("font_color", "SetMutedLabel")
    )
