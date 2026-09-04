@tool
class_name MakeTaskCatalog
extends RefCounted

const DEFAULT_TASK_PATH := "res://../server/docs/任务/task.yaml"
const REVIEW_STATUSES := {"unreviewed": true, "partial": true, "verified": true}
const TASK_SCOPES := {"original": true, "extension": true}
const TASK_TYPES := {"quest": true, "dungeon": true, "activity": true, "route": true}
const REPEAT_MODES := {"unknown": true, "once": true, "repeatable": true, "daily": true}
const UNRESOLVED_VERSION_KEY := "unresolvedExtension"

var task_path := ""
var last_error := ""
var summary: Dictionary = {}
var tasks: Array[Dictionary] = []

var _task_by_id: Dictionary = {}
var _job_by_id: Dictionary = {}
var _flag_evidence_by_id: Dictionary = {}
var _direct_sources_by_flag: Dictionary = {}
var _battle_sources_by_flag: Dictionary = {}
var _enemy_by_id: Dictionary = {}

# 一次加载task.yaml及其声明的三份只读证据文件. 任一文件无法解析、字段非法或
# 跨表引用不一致时立即失败, 不保留上一次成功加载的数据供界面误用.
func load_from_path(source_path: String = DEFAULT_TASK_PATH) -> Error:
    _clear()
    task_path = ProjectSettings.globalize_path(source_path)
    var task_result := _load_yaml(task_path)
    if task_result.has("__error"):
        return _fail(str(task_result["__error"]), ERR_PARSE_ERROR)
    var task_root := task_result as Dictionary
    if int(task_root.get("schemaVersion", 0)) != 2 or str(task_root.get("kind", "")) != "taskEditorDraft":
        return _fail("task.yaml必须是schemaVersion=2的taskEditorDraft.", ERR_INVALID_DATA)
    if typeof(task_root.get("runtimeLoaded")) != TYPE_BOOL or bool(task_root["runtimeLoaded"]):
        return _fail("task.yaml框架阶段必须明确runtimeLoaded:false.", ERR_INVALID_DATA)

    var evidence_sources = task_root.get("evidenceSources")
    if evidence_sources is not Dictionary:
        return _fail("task.yaml缺少evidenceSources对象.", ERR_INVALID_DATA)
    var source_paths_result := _resolve_evidence_paths(evidence_sources as Dictionary)
    if source_paths_result.has("__error"):
        return _fail(str(source_paths_result["__error"]), ERR_INVALID_DATA)

    var task_log_result := _load_yaml(str(source_paths_result["taskLog"]))
    if task_log_result.has("__error"):
        return _fail(str(task_log_result["__error"]), ERR_PARSE_ERROR)
    var script_result := _load_yaml(str(source_paths_result["scriptEvidence"]))
    if script_result.has("__error"):
        return _fail(str(script_result["__error"]), ERR_PARSE_ERROR)
    var enemy_result := _load_yaml(str(source_paths_result["enemyEvidence"]))
    if enemy_result.has("__error"):
        return _fail(str(enemy_result["__error"]), ERR_PARSE_ERROR)

    var error := _index_task_log(task_log_result as Dictionary)
    if error != OK:
        return error
    error = _index_script_evidence(script_result as Dictionary)
    if error != OK:
        return error
    error = _index_enemy_evidence(enemy_result as Dictionary)
    if error != OK:
        return error
    error = _load_tasks(task_root)
    if error != OK:
        return error

    last_error = ""
    return OK

func get_task_count() -> int:
    return tasks.size()

func get_stage_count() -> int:
    var count := 0
    for task in tasks:
        count += (task["stages"] as Array).size()
    return count

func get_version_keys() -> Array[String]:
    var keys: Array[String] = []
    for task in tasks:
        var key := version_key(task)
        if not keys.has(key):
            keys.append(key)
    return keys

func get_tasks_for_version(key: String) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for task in tasks:
        if version_key(task) == key:
            result.append(task)
    return result

func get_task(task_id: String) -> Dictionary:
    return _task_by_id.get(task_id, {}) as Dictionary

func get_stage(task_id: String, stage_id: String) -> Dictionary:
    var task := get_task(task_id)
    for raw_stage in task.get("stages", []) as Array:
        var stage := raw_stage as Dictionary
        if str(stage.get("stageId", "")) == stage_id:
            return stage
    return {}

# 任务总核对状态不写入task.yaml, 始终由阶段状态计算, 避免任务级缓存与阶段内容不一致.
func get_task_review_status(task: Dictionary) -> String:
    var has_reviewed := false
    var has_unreviewed := false
    for raw_stage in task.get("stages", []) as Array:
        var status := str((raw_stage as Dictionary).get("reviewStatus", "unreviewed"))
        if status == "partial":
            return "partial"
        if status == "verified":
            has_reviewed = true
        else:
            has_unreviewed = true
    if has_reviewed and not has_unreviewed:
        return "verified"
    return "partial" if has_reviewed else "unreviewed"

func version_key(task: Dictionary) -> String:
    var value = task.get("firstVersion")
    return UNRESOLVED_VERSION_KEY if value == null else str(value)

func version_label(key: String) -> String:
    return "未确认扩展版本" if key == UNRESOLVED_VERSION_KEY else key

# 只在用户选择阶段时聚合相关证据, UI不需要理解四份YAML之间的索引关系.
func get_stage_evidence(task_id: String, stage_id: String) -> Dictionary:
    var stage := get_stage(task_id, stage_id)
    if stage.is_empty():
        return {}
    var legacy_refs := stage["legacyRefs"] as Dictionary
    var raw_job_id = legacy_refs.get("jobId")
    var job: Dictionary = {}
    if typeof(raw_job_id) == TYPE_INT:
        job = _job_by_id.get(int(raw_job_id), {}) as Dictionary
    var flags := legacy_refs["eventFlags"] as Array
    var flag_evidence: Array[Dictionary] = []
    var direct_sources: Array[Dictionary] = []
    var battle_sources: Array[Dictionary] = []
    var enemies: Array[Dictionary] = []
    var seen_direct: Dictionary = {}
    var seen_battle: Dictionary = {}
    var seen_enemy: Dictionary = {}
    for raw_flag in flags:
        var event_flag := int(raw_flag)
        flag_evidence.append(_flag_evidence_by_id[event_flag] as Dictionary)
        for raw_source in _direct_sources_by_flag.get(event_flag, []) as Array:
            var source := raw_source as Dictionary
            var source_key := str(source.get("source", ""))
            if not seen_direct.has(source_key):
                seen_direct[source_key] = true
                direct_sources.append(source)
        for raw_source in _battle_sources_by_flag.get(event_flag, []) as Array:
            var source := raw_source as Dictionary
            var source_key := str(source.get("source", ""))
            if seen_battle.has(source_key):
                continue
            seen_battle[source_key] = true
            battle_sources.append(source)
            for raw_enemy_id in source.get("enemyIds", []) as Array:
                var enemy_id := int(raw_enemy_id)
                if not seen_enemy.has(enemy_id) and _enemy_by_id.has(enemy_id):
                    seen_enemy[enemy_id] = true
                    enemies.append(_enemy_by_id[enemy_id] as Dictionary)
    return {
        "job": job,
        "flags": flag_evidence,
        "directSources": direct_sources,
        "battleSources": battle_sources,
        "enemies": enemies,
        "originalSources": ((stage["evidenceRefs"] as Dictionary).get("originalSources", []) as Array).duplicate(true),
    }

func _resolve_evidence_paths(raw_sources: Dictionary) -> Dictionary:
    var result: Dictionary = {}
    for key in ["taskLog", "scriptEvidence", "enemyEvidence"]:
        var raw_entry = raw_sources.get(key)
        if raw_entry is not Dictionary:
            return {"__error": "evidenceSources.%s必须是对象." % key}
        var relative_path = (raw_entry as Dictionary).get("path")
        if typeof(relative_path) != TYPE_STRING or str(relative_path).strip_edges().is_empty():
            return {"__error": "evidenceSources.%s.path必须是非空字符串." % key}
        result[key] = task_path.get_base_dir().path_join(str(relative_path))
    return result

func _index_task_log(root: Dictionary) -> Error:
    if int(root.get("schemaVersion", 0)) != 1 or root.get("jobs") is not Array:
        return _fail("任务日志证据缺少schemaVersion=1或jobs数组.", ERR_INVALID_DATA)
    for raw_job in root["jobs"] as Array:
        if raw_job is not Dictionary:
            return _fail("任务日志条目必须是对象.", ERR_INVALID_DATA)
        var job := raw_job as Dictionary
        if typeof(job.get("jobId")) != TYPE_INT or int(job["jobId"]) <= 0:
            return _fail("任务日志jobId必须是正整数.", ERR_INVALID_DATA)
        var job_id := int(job["jobId"])
        if _job_by_id.has(job_id) or typeof(job.get("chainId")) != TYPE_STRING or job.get("rows") is not Array:
            return _fail("任务日志jobId重复或缺少chainId/rows: %d" % job_id, ERR_INVALID_DATA)
        _job_by_id[job_id] = job
    return OK

func _index_script_evidence(root: Dictionary) -> Error:
    if int(root.get("schemaVersion", 0)) != 1 or root.get("flags") is not Array:
        return _fail("任务脚本证据缺少schemaVersion=1或flags数组.", ERR_INVALID_DATA)
    for raw_flag in root["flags"] as Array:
        if raw_flag is not Dictionary or typeof((raw_flag as Dictionary).get("eventFlag")) != TYPE_INT:
            return _fail("任务脚本证据eventFlag条目非法.", ERR_INVALID_DATA)
        var flag := raw_flag as Dictionary
        var event_flag := int(flag["eventFlag"])
        if event_flag < 0 or event_flag >= 256 or _flag_evidence_by_id.has(event_flag):
            return _fail("任务脚本证据eventFlag越界或重复: %d" % event_flag, ERR_INVALID_DATA)
        _flag_evidence_by_id[event_flag] = flag
    var error := _index_sources_by_flag(root.get("directSources"), _direct_sources_by_flag, "directSources")
    if error != OK:
        return error
    return _index_sources_by_flag(root.get("battleSourceCandidates"), _battle_sources_by_flag, "battleSourceCandidates")

func _index_sources_by_flag(raw_sources, target: Dictionary, field_name: String) -> Error:
    if raw_sources is not Array:
        return _fail("任务脚本证据%s必须是数组." % field_name, ERR_INVALID_DATA)
    for raw_source in raw_sources as Array:
        if raw_source is not Dictionary:
            return _fail("任务脚本证据%s条目必须是对象." % field_name, ERR_INVALID_DATA)
        var source := raw_source as Dictionary
        if typeof(source.get("source")) != TYPE_STRING or source.get("relatedFlags") is not Array:
            return _fail("任务脚本证据%s条目缺少source或relatedFlags." % field_name, ERR_INVALID_DATA)
        for raw_flag in source["relatedFlags"] as Array:
            if typeof(raw_flag) != TYPE_INT:
                return _fail("任务脚本证据%s.relatedFlags必须是整数." % field_name, ERR_INVALID_DATA)
            var event_flag := int(raw_flag)
            var entries: Array = target.get(event_flag, []) as Array
            entries.append(source)
            target[event_flag] = entries
    return OK

func _index_enemy_evidence(root: Dictionary) -> Error:
    if int(root.get("schemaVersion", 0)) != 1 or root.get("enemies") is not Array:
        return _fail("敌人证据缺少schemaVersion=1或enemies数组.", ERR_INVALID_DATA)
    for raw_enemy in root["enemies"] as Array:
        if raw_enemy is not Dictionary or typeof((raw_enemy as Dictionary).get("enemyId")) != TYPE_INT:
            return _fail("敌人证据条目或enemyId非法.", ERR_INVALID_DATA)
        var enemy := raw_enemy as Dictionary
        var enemy_id := int(enemy["enemyId"])
        if enemy_id <= 0 or _enemy_by_id.has(enemy_id):
            return _fail("敌人证据enemyId非法或重复: %d" % enemy_id, ERR_INVALID_DATA)
        _enemy_by_id[enemy_id] = enemy
    return OK

func _load_tasks(root: Dictionary) -> Error:
    var raw_summary = root.get("summary")
    var raw_tasks = root.get("tasks")
    if raw_summary is not Dictionary or raw_tasks is not Array or (raw_tasks as Array).is_empty():
        return _fail("task.yaml缺少summary对象或非空tasks数组.", ERR_INVALID_DATA)
    summary = (raw_summary as Dictionary).duplicate(true)
    var global_stage_ids: Dictionary = {}
    for raw_task in raw_tasks as Array:
        if raw_task is not Dictionary:
            return _fail("task.yaml任务条目必须是对象.", ERR_INVALID_DATA)
        var task := (raw_task as Dictionary).duplicate(true)
        var task_id := str(task.get("id", "")).strip_edges()
        var task_name := str(task.get("name", "")).strip_edges()
        if task_id.is_empty() or task_name.is_empty() or _task_by_id.has(task_id):
            return _fail("task.yaml任务id/name为空或id重复: %s" % task_id, ERR_INVALID_DATA)
        if not TASK_SCOPES.has(str(task.get("scope", ""))):
            return _fail("任务%s的scope非法." % task_id, ERR_INVALID_DATA)
        var task_type := str(task.get("taskType", "quest"))
        if not TASK_TYPES.has(task_type):
            return _fail("任务%s的taskType非法." % task_id, ERR_INVALID_DATA)
        task["taskType"] = task_type
        var first_version = task.get("firstVersion")
        if first_version != null and (typeof(first_version) != TYPE_STRING or str(first_version).strip_edges().is_empty()):
            return _fail("任务%s的firstVersion必须是非空字符串或null." % task_id, ERR_INVALID_DATA)
        if typeof(task.get("firstVersionStatus")) != TYPE_STRING or str(task["firstVersionStatus"]).strip_edges().is_empty():
            return _fail("任务%s缺少firstVersionStatus." % task_id, ERR_INVALID_DATA)
        var repeat_policy = task.get("repeatPolicy")
        if repeat_policy is not Dictionary or not REVIEW_STATUSES.has(str((repeat_policy as Dictionary).get("reviewStatus", ""))) or not REPEAT_MODES.has(str((repeat_policy as Dictionary).get("mode", ""))):
            return _fail("任务%s的repeatPolicy非法." % task_id, ERR_INVALID_DATA)
        for field_name in ["prerequisites", "actors", "stages"]:
            if task.get(field_name) is not Array:
                return _fail("任务%s的%s必须是数组." % [task_id, field_name], ERR_INVALID_DATA)
        if (task["stages"] as Array).is_empty():
            return _fail("任务%s必须至少包含一个阶段." % task_id, ERR_INVALID_DATA)
        var legacy_refs = task.get("legacyRefs")
        if legacy_refs is not Dictionary:
            return _fail("任务%s缺少legacyRefs." % task_id, ERR_INVALID_DATA)
        var task_job_result := _parse_int_array((legacy_refs as Dictionary).get("jobIds"), 1, 2147483647, "任务%s legacyRefs.jobIds" % task_id)
        if task_job_result.has("__error"):
            return _fail(str(task_job_result["__error"]), ERR_INVALID_DATA)
        var stage_job_ids: Array[int] = []
        var local_stage_ids: Dictionary = {}
        for raw_stage in task["stages"] as Array:
            var stage_result := _validate_stage(raw_stage, task_id, local_stage_ids, global_stage_ids)
            if stage_result.has("__error"):
                return _fail(str(stage_result["__error"]), ERR_INVALID_DATA)
            if typeof(stage_result.get("jobId")) == TYPE_INT:
                stage_job_ids.append(int(stage_result["jobId"]))
        if task_job_result["items"] != stage_job_ids:
            return _fail("任务%s的jobIds与阶段jobId顺序不一致." % task_id, ERR_INVALID_DATA)
        for raw_stage in task["stages"] as Array:
            for raw_transition in (raw_stage as Dictionary)["transitions"] as Array:
                if raw_transition is not Dictionary:
                    return _fail("任务%s阶段transition必须是对象." % task_id, ERR_INVALID_DATA)
                var transition := raw_transition as Dictionary
                var target_stage := str(transition.get("toStageId", ""))
                var result := str(transition.get("result", ""))
                if target_stage.is_empty() == result.is_empty():
                    return _fail("任务%s阶段transition必须且只能配置toStageId或result." % task_id, ERR_INVALID_DATA)
                if not target_stage.is_empty() and not local_stage_ids.has(target_stage):
                    return _fail("任务%s阶段transition引用不存在的阶段%s." % [task_id, target_stage], ERR_INVALID_DATA)
        tasks.append(task)
        _task_by_id[task_id] = task
    if int(summary.get("taskCount", -1)) != tasks.size() or int(summary.get("stageCount", -1)) != get_stage_count() or int(summary.get("jobCount", -1)) != _job_by_id.size():
        return _fail("task.yaml summary与实际任务、阶段或日志数量不一致.", ERR_INVALID_DATA)
    return OK

func _validate_stage(raw_stage, task_id: String, local_stage_ids: Dictionary, global_stage_ids: Dictionary) -> Dictionary:
    if raw_stage is not Dictionary:
        return {"__error": "任务%s阶段条目必须是对象." % task_id}
    var stage := raw_stage as Dictionary
    var stage_id := str(stage.get("stageId", "")).strip_edges()
    if stage_id.is_empty() or local_stage_ids.has(stage_id) or global_stage_ids.has(stage_id):
        return {"__error": "任务%s阶段ID为空或重复: %s" % [task_id, stage_id]}
    if typeof(stage.get("name")) != TYPE_STRING or str(stage["name"]).strip_edges().is_empty():
        return {"__error": "任务%s阶段%s缺少名称." % [task_id, stage_id]}
    if not REVIEW_STATUSES.has(str(stage.get("reviewStatus", ""))):
        return {"__error": "任务%s阶段%s的reviewStatus非法." % [task_id, stage_id]}
    for field_name in ["startConditions", "objectives", "interactions", "rewards", "transitions"]:
        if stage.get(field_name) is not Array:
            return {"__error": "任务%s阶段%s的%s必须是数组." % [task_id, stage_id, field_name]}
    var internal_setup_notes = stage.get("internalSetupNotes", [])
    if internal_setup_notes is not Array:
        return {"__error": "任务%s阶段%s的internalSetupNotes必须是数组." % [task_id, stage_id]}
    for raw_note in internal_setup_notes as Array:
        if typeof(raw_note) != TYPE_STRING or str(raw_note).strip_edges().is_empty():
            return {"__error": "任务%s阶段%s的internalSetupNotes必须只包含非空字符串." % [task_id, stage_id]}
    var condition_result := _validate_start_conditions(stage["startConditions"] as Array, "任务%s阶段%s" % [task_id, stage_id])
    if condition_result.has("__error"):
        return condition_result
    var legacy_refs = stage.get("legacyRefs")
    var evidence_refs = stage.get("evidenceRefs")
    if legacy_refs is not Dictionary or evidence_refs is not Dictionary:
        return {"__error": "任务%s阶段%s缺少合法legacyRefs/evidenceRefs." % [task_id, stage_id]}
    var raw_job_id = (legacy_refs as Dictionary).get("jobId")
    var raw_task_log_job_id = (evidence_refs as Dictionary).get("taskLogJobId")
    if raw_job_id == null:
        if raw_task_log_job_id != null:
            return {"__error": "任务%s阶段%s没有legacy jobId时taskLogJobId也必须为null." % [task_id, stage_id]}
    elif typeof(raw_job_id) != TYPE_INT or int(raw_job_id) <= 0:
        return {"__error": "任务%s阶段%s的legacy jobId必须是正整数或null." % [task_id, stage_id]}
    else:
        var job_id := int(raw_job_id)
        if not _job_by_id.has(job_id) or str((_job_by_id[job_id] as Dictionary).get("chainId", "")) != task_id:
            return {"__error": "任务%s阶段%s引用的jobId不存在或属于其他任务: %d" % [task_id, stage_id, job_id]}
        if typeof(raw_task_log_job_id) != TYPE_INT or int(raw_task_log_job_id) != job_id:
            return {"__error": "任务%s阶段%s的taskLogJobId与legacy jobId不一致." % [task_id, stage_id]}
    var flag_result := _parse_int_array((legacy_refs as Dictionary).get("eventFlags"), 0, 255, "任务%s阶段%s eventFlags" % [task_id, stage_id])
    if flag_result.has("__error"):
        return flag_result
    var evidence_flag_result := _parse_int_array((evidence_refs as Dictionary).get("scriptEventFlags"), 0, 255, "任务%s阶段%s scriptEventFlags" % [task_id, stage_id])
    if evidence_flag_result.has("__error") or evidence_flag_result["items"] != flag_result["items"]:
        return {"__error": "任务%s阶段%s的脚本证据旗标与legacyRefs不一致." % [task_id, stage_id]}
    for event_flag in flag_result["items"] as Array:
        if not _flag_evidence_by_id.has(int(event_flag)):
            return {"__error": "任务%s阶段%s引用不存在的脚本证据旗标%d." % [task_id, stage_id, int(event_flag)]}
    var raw_original_sources = (evidence_refs as Dictionary).get("originalSources", [])
    var source_result := _validate_original_sources(raw_original_sources, "任务%s阶段%s originalSources" % [task_id, stage_id])
    if source_result.has("__error"):
        return source_result
    (evidence_refs as Dictionary)["originalSources"] = (raw_original_sources as Array).duplicate(true)
    local_stage_ids[stage_id] = true
    global_stage_ids[stage_id] = true
    return {"jobId": raw_job_id}

func _validate_start_conditions(conditions: Array, context: String) -> Dictionary:
    for raw_condition in conditions:
        if raw_condition is not Dictionary:
            return {"__error": "%s startConditions条目必须是对象." % context}
        var condition := raw_condition as Dictionary
        var kind := str(condition.get("kind", "")).strip_edges()
        if kind.is_empty():
            return {"__error": "%s startConditions.kind不能为空." % context}
        match kind:
            "characterLevel":
                if typeof(condition.get("minimum")) != TYPE_INT or int(condition["minimum"]) <= 0:
                    return {"__error": "%s characterLevel.minimum必须是正整数." % context}
            "itemPossession":
                if typeof(condition.get("itemId")) != TYPE_INT or int(condition["itemId"]) <= 0:
                    return {"__error": "%s itemPossession.itemId必须是正整数." % context}
                if typeof(condition.get("quantity")) != TYPE_INT or int(condition["quantity"]) <= 0:
                    return {"__error": "%s itemPossession.quantity必须是正整数." % context}
            "timeOfDay":
                if typeof(condition.get("value")) != TYPE_STRING or str(condition["value"]).strip_edges().is_empty():
                    return {"__error": "%s timeOfDay.value必须是非空字符串." % context}
    return {}

func _validate_original_sources(raw_sources, context: String) -> Dictionary:
    if raw_sources is not Array:
        return {"__error": "%s必须是数组." % context}
    for raw_source in raw_sources as Array:
        if raw_source is not Dictionary:
            return {"__error": "%s条目必须是对象." % context}
        var source := raw_source as Dictionary
        if typeof(source.get("source")) != TYPE_STRING or str(source["source"]).strip_edges().is_empty():
            return {"__error": "%s.source必须是非空字符串." % context}
        if typeof(source.get("path")) != TYPE_STRING or str(source["path"]).strip_edges().is_empty():
            return {"__error": "%s.path必须是非空字符串." % context}
        if typeof(source.get("lineStart")) != TYPE_INT or int(source["lineStart"]) <= 0:
            return {"__error": "%s.lineStart必须是正整数." % context}
        if typeof(source.get("lineEnd")) != TYPE_INT or int(source["lineEnd"]) < int(source["lineStart"]):
            return {"__error": "%s.lineEnd不得小于lineStart." % context}
        if source.has("note") and (typeof(source["note"]) != TYPE_STRING or str(source["note"]).strip_edges().is_empty()):
            return {"__error": "%s.note必须是非空字符串." % context}
    return {}

func _parse_int_array(raw_value, minimum: int, maximum: int, context: String) -> Dictionary:
    if raw_value is not Array:
        return {"__error": "%s必须是数组." % context}
    var output: Array[int] = []
    var seen: Dictionary = {}
    for raw_item in raw_value as Array:
        if typeof(raw_item) != TYPE_INT:
            return {"__error": "%s只能包含整数." % context}
        var item := int(raw_item)
        if item < minimum or item > maximum or seen.has(item):
            return {"__error": "%s包含越界或重复值%d." % [context, item]}
        seen[item] = true
        output.append(item)
    return {"items": output}

func _load_yaml(path: String) -> Dictionary:
    var input := FileAccess.open(path, FileAccess.READ)
    if input == null:
        return {"__error": "无法读取YAML: %s, 错误: %s" % [path, error_string(FileAccess.get_open_error())]}
    var result = YAML.parse(input.get_as_text())
    input.close()
    if result.has_error():
        return {"__error": "YAML解析失败: %s, %s" % [path, result.get_error()]}
    var data = result.get_data()
    if data is Array and not (data as Array).is_empty():
        data = (data as Array)[0]
    return data as Dictionary if data is Dictionary else {"__error": "YAML根节点必须是对象: %s" % path}

func _clear() -> void:
    last_error = ""
    summary.clear()
    tasks.clear()
    _task_by_id.clear()
    _job_by_id.clear()
    _flag_evidence_by_id.clear()
    _direct_sources_by_flag.clear()
    _battle_sources_by_flag.clear()
    _enemy_by_id.clear()

func _fail(message: String, code: Error) -> Error:
    last_error = message
    return code
