@tool
class_name MakeTaskRuntimeDocument
extends RefCounted

const UINT32_MAX := 4_294_967_295
const ITEM_ID_MIN := 3_000_000
const ITEM_ID_MAX := 3_999_999
const PET_ID_MIN := 4_000_000
const PET_ID_MAX := 4_999_999
const VISUAL_TYPES := ["static", "pet", "character", "characterMount"]
const DIRECTIONS := ["up", "upright", "right", "downright", "down", "downleft", "left", "upleft"]
const PET_ACTIONS := ["attack", "faint", "hurt", "defense", "stand", "walk"]
const CHARACTER_ACTIONS := ["attack", "wave", "faint", "hurt", "defense", "sad", "angry", "sit", "stand", "throw", "nod", "walk", "happy"]
const CHARACTER_WEAPONS := ["unarmed", "axe", "bow", "spear", "stick"]

var root_key := ""
var file_path := ""
var source_text := ""
var data: Dictionary = {}
var last_error := ""

var _original_data: Dictionary = {}
var _prefix := ""
var _blocks: Dictionary = {}
var _original_blocks: Dictionary = {}

# 每个顶层条目保留原始文本. 编辑步骤时只重新序列化所属任务,
# 其他任务、奖励包及文件头不随保存被格式化, 外部修改由保存事务检查.
func load_file(path: String, key: String) -> Error:
    if not FileAccess.file_exists(path):
        return _fail("配置文件不存在: %s" % path, ERR_FILE_NOT_FOUND)
    return load_text(FileAccess.get_file_as_string(path), key, path)

func load_text(text: String, key: String, path: String = "") -> Error:
    if key not in ["tasks", "rewards"]:
        return _fail("不支持的任务配置根字段: %s" % key, ERR_INVALID_PARAMETER)
    var parsed := _parse_dictionary(text)
    if parsed.has("error"):
        return _fail(str(parsed["error"]), ERR_PARSE_ERROR)
    var candidate := parsed["data"] as Dictionary
    var validation_error := _validate(candidate, key)
    if not validation_error.is_empty():
        return _fail(validation_error, ERR_INVALID_DATA)
    var scanned := _scan_blocks(text, key, candidate[key] as Array)
    if scanned.has("error"):
        return _fail(str(scanned["error"]), ERR_INVALID_DATA)
    root_key = key
    file_path = path
    source_text = text
    data = candidate.duplicate(true)
    _original_data = candidate.duplicate(true)
    _prefix = str(scanned["prefix"])
    _blocks = scanned["blocks"] as Dictionary
    _original_blocks = _blocks.duplicate(true)
    last_error = ""
    return OK

func get_entries() -> Array:
    return data.get(root_key, []) as Array

func get_entry(entry_id: int) -> Dictionary:
    for entry in get_entries():
        if int(entry["id"]) == entry_id:
            return entry as Dictionary
    return {}

func get_entry_text(entry_id: int) -> String:
    var block := str(_blocks.get(entry_id, ""))
    if block.is_empty():
        return ""
    var lines := block.replace("\r\n", "\n").split("\n")
    lines[0] = lines[0].trim_prefix("  - ")
    for index in range(1, lines.size()):
        lines[index] = lines[index].trim_prefix("    ")
    return "\n".join(lines)

func get_step_text(task_id: int, step_id: int) -> String:
    var task := get_entry(task_id)
    if root_key != "tasks" or task.is_empty() or step_id <= 0 or step_id > (task["steps"] as Array).size():
        return ""
    return _stringify_entry((task["steps"] as Array)[step_id - 1] as Dictionary)

func set_entry_text(entry_id: int, text: String) -> Error:
    if get_entry(entry_id).is_empty():
        return _fail("配置条目不存在: %d" % entry_id, ERR_DOES_NOT_EXIST)
    var parsed := _parse_dictionary(text)
    if parsed.has("error"):
        return _fail(str(parsed["error"]), ERR_PARSE_ERROR)
    var entry := parsed["data"] as Dictionary
    if entry.get("id") != entry_id:
        return _fail("已有条目ID不可修改, 请使用新增或删除: %d" % entry_id, ERR_INVALID_DATA)
    if not text.strip_edges().begins_with("id:"):
        return _fail("条目片段必须以id字段开始.", ERR_INVALID_DATA)
    var candidate := data.duplicate(true)
    _replace_entry(candidate, entry_id, entry)
    return _apply_candidate(candidate, entry_id, _to_block(text))

# 表单直接提交结构化对象. 先在副本中检查稳定 ID 和完整任务约束,
# 再交给已有序列化/保存链路, 无效草稿不会污染文档中的有效数据.
func validate_edit(entry_id: int, replacement: Dictionary, step_id: int = 0) -> String:
    var entry := get_entry(entry_id)
    if entry.is_empty():
        return "配置条目不存在: %d" % entry_id
    if step_id < 0 or (step_id > 0 and (root_key != "tasks" or step_id > (entry["steps"] as Array).size())):
        return "任务步骤不存在: %d" % step_id
    if replacement.get("id") != (step_id if step_id > 0 else entry_id):
        return "已有任务、步骤或奖励包的 ID 不可修改."
    var candidate := data.duplicate(true)
    var updated := replacement.duplicate(true)
    if step_id > 0:
        updated = entry.duplicate(true)
        updated["steps"][step_id - 1] = replacement.duplicate(true)
    _replace_entry(candidate, entry_id, updated)
    return _validate(candidate, root_key)

func apply_edit(entry_id: int, replacement: Dictionary, step_id: int = 0) -> Error:
    var error := validate_edit(entry_id, replacement, step_id)
    if not error.is_empty():
        return _fail(error, ERR_INVALID_DATA)
    var updated := replacement.duplicate(true)
    if step_id > 0:
        updated = get_entry(entry_id).duplicate(true)
        updated["steps"][step_id - 1] = replacement.duplicate(true)
    return _set_serialized_entry(entry_id, updated)

func set_step_text(task_id: int, step_id: int, text: String) -> Error:
    var task := get_entry(task_id)
    if root_key != "tasks" or task.is_empty() or step_id <= 0 or step_id > (task["steps"] as Array).size():
        return _fail("任务步骤不存在: task:%d step:%d" % [task_id, step_id], ERR_DOES_NOT_EXIST)
    var parsed := _parse_dictionary(text)
    if parsed.has("error"):
        return _fail(str(parsed["error"]), ERR_PARSE_ERROR)
    var step := parsed["data"] as Dictionary
    if step.get("id") != step_id:
        return _fail("步骤ID按顺序维护, 不可在片段中修改.", ERR_INVALID_DATA)
    var replacement := task.duplicate(true)
    (replacement["steps"] as Array)[step_id - 1] = step
    return _set_serialized_entry(task_id, replacement)

func add_entry(entry: Dictionary) -> Error:
    var entry_id = entry.get("id")
    if entry_id is not int or not _positive_id(entry_id) or _blocks.has(entry_id):
        return _fail("新增条目ID必须为未使用的正整数.", ERR_INVALID_PARAMETER)
    var candidate := data.duplicate(true)
    (candidate[root_key] as Array).append(entry.duplicate(true))
    var fragment := _stringify_entry(entry)
    if fragment.is_empty():
        return ERR_INVALID_DATA
    return _apply_candidate(candidate, int(entry_id), _to_block(fragment))

func remove_entry(entry_id: int) -> Error:
    if get_entry(entry_id).is_empty():
        return _fail("配置条目不存在: %d" % entry_id, ERR_DOES_NOT_EXIST)
    var candidate := data.duplicate(true)
    var entries := candidate[root_key] as Array
    for index in range(entries.size()):
        if int(entries[index]["id"]) == entry_id:
            entries.remove_at(index)
            break
    var validation_error := _validate(candidate, root_key)
    if not validation_error.is_empty():
        return _fail(validation_error, ERR_INVALID_DATA)
    data = candidate
    _blocks.erase(entry_id)
    last_error = ""
    return OK

func add_step(task_id: int) -> Error:
    var task := get_entry(task_id)
    if root_key != "tasks" or task.is_empty():
        return _fail("任务不存在: %d" % task_id, ERR_DOES_NOT_EXIST)
    var replacement := task.duplicate(true)
    var steps := replacement["steps"] as Array
    steps.append(new_step(steps.size() + 1))
    return _set_serialized_entry(task_id, replacement)

func remove_step(task_id: int, step_id: int) -> Error:
    var task := get_entry(task_id)
    if root_key != "tasks" or task.is_empty():
        return _fail("任务不存在: %d" % task_id, ERR_DOES_NOT_EXIST)
    var replacement := task.duplicate(true)
    var steps := replacement["steps"] as Array
    if steps.size() <= 1 or step_id <= 0 or step_id > steps.size():
        return _fail("任务至少保留一个步骤, 且待删除步骤必须存在.", ERR_INVALID_PARAMETER)
    steps.remove_at(step_id - 1)
    for index in range(steps.size()):
        (steps[index] as Dictionary)["id"] = index + 1
    return _set_serialized_entry(task_id, replacement)

func next_entry_id() -> int:
    var next_id := 1
    for entry in get_entries():
        next_id = maxi(next_id, int(entry["id"]) + 1)
    return next_id

func is_dirty() -> bool:
    return data != _original_data or _blocks != _original_blocks

func has_external_change() -> bool:
    return file_path.is_empty() or not FileAccess.file_exists(file_path) or FileAccess.get_file_as_string(file_path) != source_text

func render() -> Dictionary:
    var validation_error := _validate(data, root_key)
    if not validation_error.is_empty():
        return {"error": validation_error}
    if not is_dirty():
        return {"text": source_text}
    var text := _prefix
    if get_entries().is_empty():
        text = _empty_root_text(_prefix, root_key)
    else:
        for entry in get_entries():
            if not text.ends_with("\n"):
                text += "\n"
            text += str(_blocks[int(entry["id"])])
    var parsed := _parse_dictionary(text)
    if parsed.has("error"):
        return parsed
    if parsed["data"] != data:
        return {"error": "配置序列化后与内存数据不一致, 已阻止保存."}
    return {"text": text}

func accept_saved(text: String) -> Error:
    return load_text(text, root_key, file_path)

static func new_step(step_id: int) -> Dictionary:
    return {
        "id": step_id, "name": "新步骤", "description": "请按实际玩法修改完成条件.",
        "startConditions": [], "completionConditions": [{"kind": "characterLevel", "level": 1}],
        "completionMode": "submit", "consumeItems": [], "consumePets": [],
        "dialogue": {"active": "", "ready": "", "completed": ""}, "rewardId": 0,
    }

static func new_task(task_id: int) -> Dictionary:
    return {
        "id": task_id, "name": "新任务", "description": "请填写任务说明.",
        "isMain": false, "repeatable": false, "sort": task_id,
        "npc": {}, "dialogue": {"offer": ""},
        "acceptConditions": [], "steps": [new_step(1)],
    }

static func new_reward(reward_id: int) -> Dictionary:
    return {"id": reward_id, "name": "新奖励包", "mode": "all", "items": [{"itemId": 3490000, "quantity": 1}], "pets": []}

func _set_serialized_entry(entry_id: int, replacement: Dictionary) -> Error:
    var fragment := _stringify_entry(replacement)
    if fragment.is_empty():
        return ERR_INVALID_DATA
    var candidate := data.duplicate(true)
    _replace_entry(candidate, entry_id, replacement)
    return _apply_candidate(candidate, entry_id, _to_block(fragment))

func _apply_candidate(candidate: Dictionary, entry_id: int, block: String) -> Error:
    var validation_error := _validate(candidate, root_key)
    if not validation_error.is_empty():
        return _fail(validation_error, ERR_INVALID_DATA)
    data = candidate
    _blocks[entry_id] = block
    last_error = ""
    return OK

func _replace_entry(candidate: Dictionary, entry_id: int, replacement: Dictionary) -> void:
    var entries := candidate[root_key] as Array
    for index in range(entries.size()):
        if int(entries[index]["id"]) == entry_id:
            entries[index] = replacement.duplicate(true)
            return

func _stringify_entry(entry: Dictionary) -> String:
    var fields := entry.duplicate(true)
    fields.erase("id")
    var result = YAML.stringify(fields)
    if result.has_error():
        last_error = "配置片段序列化失败: %s" % result.get_error()
        return ""
    return "id: %d\n%s" % [int(entry["id"]), str(result.get_data())]

func _to_block(fragment: String) -> String:
    var normalized := fragment.replace("\r\n", "\n").replace("\r", "\n").strip_edges()
    var lines := normalized.split("\n")
    var text := "  - " + lines[0] + "\n"
    for index in range(1, lines.size()):
        text += ("    " + lines[index] if not lines[index].is_empty() else "") + "\n"
    return text

func _scan_blocks(text: String, key: String, entries: Array) -> Dictionary:
    var regex := RegEx.new()
    regex.compile("(?m)^  - id:[ \\t]*([0-9]+)[ \\t]*(?:#.*)?\\r?$")
    var matches := regex.search_all(text)
    if entries.is_empty():
        var root_regex := RegEx.new()
        root_regex.compile("(?m)^" + key + ":[ \\t]*\\[\\][ \\t]*(?:#.*)?\\r?$")
        var root_match := root_regex.search(text)
        if root_match == null or not matches.is_empty():
            return {"error": "空配置必须使用%s: []格式." % key}
        return {"prefix": text.substr(0, root_match.get_start()) + key + ":\n", "blocks": {}}
    if matches.size() != entries.size():
        return {"error": "顶层条目必须以两个空格缩进的'- id:'开始."}
    var blocks: Dictionary = {}
    for index in range(matches.size()):
        var matched := matches[index] as RegExMatch
        var entry_id := int(matched.get_string(1))
        if entry_id != int(entries[index]["id"]):
            return {"error": "配置文本条目顺序与解析结果不一致."}
        var end := (matches[index + 1] as RegExMatch).get_start() if index + 1 < matches.size() else text.length()
        blocks[entry_id] = text.substr(matched.get_start(), end - matched.get_start())
    return {"prefix": text.substr(0, (matches[0] as RegExMatch).get_start()), "blocks": blocks}

func _empty_root_text(prefix: String, key: String) -> String:
    var regex := RegEx.new()
    regex.compile("(?m)^" + key + ":[ \\t]*(?:#.*)?\\r?$")
    return regex.sub(prefix, key + ": []")

func _parse_dictionary(text: String) -> Dictionary:
    var parsed = YAML.parse(text)
    if parsed.has_error():
        return {"error": "YAML解析失败: %s" % parsed.get_error()}
    if parsed.get_data() is not Dictionary:
        return {"error": "配置片段必须是一个YAML对象."}
    return {"data": parsed.get_data()}

func _validate(root: Dictionary, key: String) -> String:
    if root.size() != 1 or root.get(key) is not Array:
        return "配置根节点必须只包含%s数组." % key
    var entries := root[key] as Array
    var ids: Dictionary = {}
    for raw_entry in entries:
        if raw_entry is not Dictionary:
            return "%s条目必须是对象." % key
        var entry := raw_entry as Dictionary
        if not _positive_id(entry.get("id")) or ids.has(entry["id"]):
            return "%s条目ID非法或重复: %s" % [key, str(entry.get("id"))]
        ids[entry["id"]] = true
        if not _non_empty_string(entry.get("name")):
            return "%s条目名称不能为空: %d" % [key, int(entry["id"])]
        var error := _validate_task(entry) if key == "tasks" else _validate_reward(entry)
        if not error.is_empty():
            return "%s %d: %s" % [key, int(entry["id"]), error]
    if key == "tasks":
        for task in entries:
            var condition_groups: Array = [task.get("acceptConditions", [])]
            for step in task["steps"]:
                condition_groups.append(step.get("startConditions", []))
                condition_groups.append(step["completionConditions"])
            for conditions in condition_groups:
                for condition in conditions:
                    if condition["kind"] in ["taskCompleted", "taskRewardsClaimed"] and (condition["taskId"] == task["id"] or not ids.has(condition["taskId"])):
                        return "任务%d引用了自身或不存在的前置任务%d." % [int(task["id"]), int(condition["taskId"])]
                    if condition["kind"] == "anyTaskRewardsClaimed":
                        for required_task_id in condition["taskIds"]:
                            if required_task_id == task["id"] or not ids.has(required_task_id):
                                return "任务%d引用了自身或不存在的任一前置任务%d." % [int(task["id"]), int(required_task_id)]
    return ""

func _validate_task(task: Dictionary) -> String:
    var error := _unexpected_field(task, ["id", "name", "description", "isMain", "repeatable", "completionRequiresRewardsClaimed", "sort", "npc", "dialogue", "acceptConditions", "steps"])
    if not error.is_empty():
        return error
    if not _non_empty_string(task.get("description")) or task.get("isMain", false) is not bool or task.get("repeatable", false) is not bool or task.get("completionRequiresRewardsClaimed", false) is not bool:
        return "description不能为空, isMain、repeatable和completionRequiresRewardsClaimed必须是布尔值."
    var sort_value = task.get("sort", 0)
    if sort_value is not int or int(sort_value) < -2_147_483_648 or int(sort_value) > 2_147_483_647:
        return "sort必须在int32范围内."
    error = _validate_task_presentation(task)
    if not error.is_empty():
        return error
    error = _validate_conditions(task.get("acceptConditions", []), false)
    if not error.is_empty():
        return "acceptConditions: " + error
    if task.get("steps") is not Array or (task["steps"] as Array).is_empty():
        return "steps必须是非空数组."
    for index in range((task["steps"] as Array).size()):
        var raw_step = task["steps"][index]
        if raw_step is not Dictionary:
            return "步骤必须是对象."
        var step := raw_step as Dictionary
        if step.get("id") is not int or step.get("id") != index + 1:
            return "步骤ID必须从1连续递增."
        error = _unexpected_field(step, ["id", "name", "description", "npc", "navigation", "startConditions", "completionConditions", "completionMode", "challenge", "consumeItems", "consumePets", "dialogue", "rewardId", "rewardReissue", "interactions"])
        if not error.is_empty():
            return "步骤%d: %s" % [index + 1, error]
        if not _non_empty_string(step.get("name")) or not _non_empty_string(step.get("description")):
            return "步骤名称和说明不能为空."
        if step.has("npc"):
            error = _validate_npc(step["npc"], true)
            if not error.is_empty():
                return "步骤%d npc: %s" % [index + 1, error]
        error = _validate_navigation(step.get("navigation", {}))
        if not error.is_empty():
            return "步骤%d navigation: %s" % [index + 1, error]
        var mode = step.get("completionMode", "automatic")
        if mode not in ["automatic", "submit", "persistent"]:
            return "completionMode仅支持automatic、submit或persistent."
        if not _non_negative_id(step.get("rewardId")):
            return "rewardId必须显式配置为非负整数."
        if step.has("rewardReissue"):
            var reissue = step["rewardReissue"]
            if reissue is not Dictionary:
                return "rewardReissue必须是对象."
            error = _unexpected_field(reissue, ["whenItemAbsent"])
            if not error.is_empty():
                return "rewardReissue: " + error
            if not _positive_id(reissue.get("whenItemAbsent")) or int(step["rewardId"]) == 0:
                return "rewardReissue.whenItemAbsent和rewardId必须大于0."
        error = _validate_conditions(step.get("startConditions", []), false)
        if not error.is_empty():
            return "步骤%d startConditions: %s" % [index + 1, error]
        error = _validate_conditions(step.get("completionConditions"), mode == "automatic")
        if not error.is_empty():
            return "步骤%d completionConditions: %s" % [index + 1, error]
        if mode != "persistent" and (step["completionConditions"] as Array).is_empty():
            return "步骤完成条件不能为空."
        var items = step.get("consumeItems", [])
        error = _validate_items(items, false)
        if not error.is_empty():
            return "consumeItems: " + error
        var pets = step.get("consumePets", [])
        error = _validate_pets(pets, false)
        if not error.is_empty():
            return "consumePets: " + error
        if (not (items as Array).is_empty() or not (pets as Array).is_empty()) and mode != "submit":
            return "配置扣除内容时必须使用submit."
        error = _validate_interactions(step.get("interactions", []))
        if not error.is_empty():
            return "步骤%d interactions: %s" % [index + 1, error]
        if mode == "persistent":
            if index != (task["steps"] as Array).size() - 1 or not (step["completionConditions"] as Array).is_empty() or not (items as Array).is_empty() or not (pets as Array).is_empty() or int(step["rewardId"]) != 0 or step.has("challenge") or (step.get("interactions", []) as Array).is_empty():
                return "persistent只能用于无完成条件、挑战、消耗和奖励且包含交互的最后一步."
        elif not (step.get("interactions", []) as Array).is_empty():
            return "只有persistent步骤可以配置interactions."
        error = _validate_dialogue(step.get("dialogue", {}), ["active", "ready", "completed"])
        if not error.is_empty():
            return "步骤%d dialogue: %s" % [index + 1, error]
        if step.has("challenge"):
            error = _validate_challenge(step)
            if not error.is_empty():
                return "步骤%d challenge: %s" % [index + 1, error]
    return ""

func _validate_task_presentation(task: Dictionary) -> String:
    var npc = task.get("npc", {})
    if npc is not Dictionary:
        return "npc必须是对象."
    if not (npc as Dictionary).is_empty():
        var error := _validate_npc(npc, true)
        if not error.is_empty():
            return "npc: " + error
    var dialogue_error := _validate_dialogue(task.get("dialogue", {}), ["offer"])
    return "dialogue: " + dialogue_error if not dialogue_error.is_empty() else ""

func _validate_npc(raw_npc, allow_all_types: bool) -> String:
    if raw_npc is not Dictionary:
        return "必须是对象."
    var npc := raw_npc as Dictionary
    var error := _unexpected_field(npc, ["name", "visual"])
    if not error.is_empty():
        return error
    if not _non_empty_string(npc.get("name")):
        return "必须配置名称."
    error = _validate_visual(npc.get("visual"), allow_all_types)
    return "visual: " + error if not error.is_empty() else ""

func _validate_navigation(raw_navigation) -> String:
    if raw_navigation is not Dictionary:
        return "必须是对象."
    var navigation := raw_navigation as Dictionary
    if navigation.is_empty():
        return ""
    var error := _unexpected_field(navigation, ["mapId", "x", "y", "label"])
    if not error.is_empty():
        return error
    if not _positive_id(navigation.get("mapId")) or not _non_empty_string(navigation.get("label")):
        return "必须配置正整数mapId和按钮文字."
    if navigation.has("x") != navigation.has("y") or (navigation.has("x") and (not _non_negative_id(navigation["x"]) or not _non_negative_id(navigation["y"]))):
        return "入场坐标x和y必须同时配置为非负整数."
    return ""

func _validate_dialogue(raw_dialogue, allowed_fields: Array) -> String:
    if raw_dialogue is not Dictionary:
        return "必须是对象."
    var dialogue := raw_dialogue as Dictionary
    var error := _unexpected_field(dialogue, allowed_fields)
    if not error.is_empty():
        return error
    for field_name in allowed_fields:
        if dialogue.has(field_name) and dialogue[field_name] is not String:
            return "%s必须是字符串." % field_name
    return ""

func _validate_challenge(step: Dictionary) -> String:
    if step["challenge"] is not Dictionary:
        return "必须是对象."
    var challenge := step["challenge"] as Dictionary
    var error := _unexpected_field(challenge, ["enemyGroupId", "npcs", "battleBgmIndex", "showTaskButton"])
    if not error.is_empty():
        return error
    if challenge.has("showTaskButton") and challenge["showTaskButton"] is not bool:
        return "showTaskButton必须是布尔值."
    if not _positive_id(challenge.get("enemyGroupId")) or not _non_negative_id(challenge.get("battleBgmIndex")):
        return "必须指定正整数enemyGroupId和非负整数battleBgmIndex."
    var npcs = challenge.get("npcs")
    if npcs is not Array or (npcs as Array).is_empty():
        return "npcs必须是非空NPC数组."
    var seen_appearances: Dictionary = {}
    for raw_npc in npcs:
        if raw_npc is not Dictionary:
            return "npcs条目必须是对象."
        var npc := raw_npc as Dictionary
        error = _unexpected_field(npc, ["name", "visual"])
        if not error.is_empty() or not _non_empty_string(npc.get("name")):
            return "npcs条目必须只配置非空name和visual."
        error = _validate_visual(npc.get("visual"), false)
        if not error.is_empty():
            return "npcs.visual: " + error
        var visual := npc["visual"] as Dictionary
        var appearance_key := "pet:%d" % int(visual["petId"]) if visual["type"] == "pet" else "character:%d:%s" % [int(visual["characterId"]), str(visual["weapon"])]
        if seen_appearances.has(appearance_key):
            return "npcs中的形象重复."
        seen_appearances[appearance_key] = true
    if step.get("completionMode", "automatic") != "automatic":
        return "挑战步骤必须使用automatic."
    for condition in step["completionConditions"]:
        if condition["kind"] == "battleVictory" and condition["enemyGroupId"] == challenge["enemyGroupId"]:
            return ""
    return "挑战敌群必须匹配当前步骤的battleVictory条件."

func _validate_visual(raw_visual, allow_all_types: bool) -> String:
    if raw_visual is not Dictionary:
        return "必须是对象."
    var visual := raw_visual as Dictionary
    var visual_type = visual.get("type")
    if visual_type is not String or visual_type not in VISUAL_TYPES:
        return "type仅支持static、pet、character或characterMount."
    if not allow_all_types and visual_type not in ["pet", "character"]:
        return "挑战NPC只支持pet或character类型."
    var allowed_fields := ["type"]
    match visual_type:
        "static":
            allowed_fields.append("frameId")
            if not _positive_id(visual.get("frameId")):
                return "static必须配置正整数frameId."
        "pet":
            allowed_fields.append_array(["petId", "action", "direction"])
            var pet_id = visual.get("petId")
            if pet_id is not int or int(pet_id) < PET_ID_MIN or int(pet_id) > PET_ID_MAX:
                return "petId超出宠物ID范围."
            if visual.get("action") not in PET_ACTIONS or visual.get("direction") not in DIRECTIONS:
                return "宠物动作或方向无效."
        "character":
            allowed_fields.append_array(["characterId", "weapon", "action", "direction"])
            var character_id = visual.get("characterId")
            if character_id is not int or int(character_id) < 1_000_000 or int(character_id) > 1_999_999:
                return "characterId超出角色ID范围."
            if visual.get("weapon") not in CHARACTER_WEAPONS or visual.get("action") not in CHARACTER_ACTIONS or visual.get("direction") not in DIRECTIONS:
                return "角色武器、动作或方向无效."
        "characterMount":
            allowed_fields.append_array(["characterId", "petId", "action", "direction"])
            var character_id = visual.get("characterId")
            var pet_id = visual.get("petId")
            if character_id is not int or int(character_id) < 1_000_000 or int(character_id) > 1_999_999:
                return "characterId超出角色ID范围."
            if not _pet_id(pet_id) or visual.get("action") not in CHARACTER_ACTIONS or visual.get("direction") not in DIRECTIONS:
                return "骑乘宠物、角色动作或方向无效."
    var error := _unexpected_field(visual, allowed_fields)
    return error

func _validate_interactions(raw_interactions) -> String:
    if raw_interactions is not Array:
        return "必须是数组."
    var ids: Dictionary = {}
    for raw_interaction in raw_interactions:
        if raw_interaction is not Dictionary:
            return "交互必须是对象."
        var interaction := raw_interaction as Dictionary
        var error := _unexpected_field(interaction, ["id", "label", "state", "unavailableMessage", "requirementsByRebirth"])
        if not error.is_empty():
            return error
        if interaction.get("id") != "characterRebirth" or ids.has(interaction["id"]):
            return "交互ID必须是唯一的characterRebirth."
        ids[interaction["id"]] = true
        if not _non_empty_string(interaction.get("label")) or interaction.get("state") != "unavailable" or not _non_empty_string(interaction.get("unavailableMessage")):
            return "characterRebirth必须配置按钮文字、unavailable状态和提示文案."
        var requirements = interaction.get("requirementsByRebirth")
        if requirements is not Array or (requirements as Array).is_empty():
            return "requirementsByRebirth必须是非空数组."
        var rebirth_counts: Dictionary = {}
        for raw_requirement in requirements:
            if raw_requirement is not Dictionary:
                return "转生需求必须是对象."
            var requirement := raw_requirement as Dictionary
            error = _unexpected_field(requirement, ["rebirthCount", "pets"])
            if not error.is_empty():
                return error
            var rebirth_count = requirement.get("rebirthCount")
            if rebirth_count is not int or int(rebirth_count) < 0 or int(rebirth_count) > 4 or rebirth_counts.has(rebirth_count):
                return "rebirthCount必须是0至4且不能重复."
            rebirth_counts[rebirth_count] = true
            error = _validate_pets(requirement.get("pets", []), false)
            if not error.is_empty() or (requirement.get("pets", []) as Array).is_empty():
                return "转生宠物需求不能为空且必须合法."
        if rebirth_counts.size() != 5:
            return "requirementsByRebirth必须完整覆盖0至4转."
    return ""

func _validate_reward(reward: Dictionary) -> String:
    var error := _unexpected_field(reward, ["id", "name", "mode", "items", "pets", "candidates"])
    if not error.is_empty():
        return error
    var mode := str(reward.get("mode", ""))
    if mode == "all":
        if reward.has("candidates"):
            return "全部发放奖励包不能配置candidates."
        return _validate_reward_contents(reward.get("items", []), reward.get("pets", []))
    if mode != "randomOne":
        return "奖励包mode必须是all或randomOne."
    if not (reward.get("items", []) as Array).is_empty() or not (reward.get("pets", []) as Array).is_empty():
        return "randomOne奖励包不能配置根级items或pets."
    var candidates = reward.get("candidates", [])
    if candidates is not Array or (candidates as Array).is_empty():
        return "randomOne奖励包必须配置非空candidates."
    var total_weight := 0
    for raw_candidate in candidates:
        if raw_candidate is not Dictionary:
            return "随机奖励候选必须是对象."
        var candidate := raw_candidate as Dictionary
        error = _unexpected_field(candidate, ["weight", "items", "pets"])
        if not error.is_empty():
            return error
        if not _positive_quantity(candidate.get("weight")):
            return "随机奖励候选weight必须是正整数."
        if total_weight > 9223372036854775807 - int(candidate["weight"]):
            return "随机奖励候选总权重溢出."
        total_weight += int(candidate["weight"])
        error = _validate_reward_contents(candidate.get("items", []), candidate.get("pets", []))
        if not error.is_empty():
            return error
    return ""

func _validate_reward_contents(raw_items, raw_pets) -> String:
    var error := _validate_items(raw_items, false)
    if not error.is_empty():
        return error
    error = _validate_pets(raw_pets, true)
    if not error.is_empty():
        return error
    if (raw_items as Array).is_empty() and (raw_pets as Array).is_empty():
        return "奖励内容不能为空."
    return ""

func _validate_items(raw_items, require_non_empty: bool) -> String:
    if raw_items is not Array or (require_non_empty and (raw_items as Array).is_empty()):
        return "道具列表必须是%s数组." % ("非空" if require_non_empty else "")
    var ids: Dictionary = {}
    for raw_item in raw_items:
        if raw_item is not Dictionary:
            return "道具条目必须是对象."
        var item := raw_item as Dictionary
        var error := _unexpected_field(item, ["itemId", "quantity"])
        if not error.is_empty():
            return error
        if not _item_id(item.get("itemId")) or not _positive_quantity(item.get("quantity")):
            return "itemId必须引用道具或装备区间, quantity必须为正整数."
        if ids.has(item["itemId"]):
            return "同一道具列表不能重复配置itemId."
        ids[item["itemId"]] = true
    return ""

func _validate_pets(raw_pets, reward_pets: bool) -> String:
    if raw_pets is not Array:
        return "宠物列表必须是数组."
    var ids: Dictionary = {}
    for raw_pet in raw_pets:
        if raw_pet is not Dictionary:
            return "宠物条目必须是对象."
        var pet := raw_pet as Dictionary
        var allowed := ["petId", "level", "quantity"]
        if reward_pets:
            allowed.append("grade")
        var error := _unexpected_field(pet, allowed)
        if not error.is_empty():
            return error
        if not _pet_id(pet.get("petId")) or pet.get("level") is not int or int(pet["level"]) < 1 or int(pet["level"]) > 140 or not _positive_quantity(pet.get("quantity")):
            return "petId、level或quantity无效."
        if reward_pets and pet.get("grade") != "random":
            return "奖励宠物grade当前只支持random."
        if ids.has(pet["petId"]):
            return "同一宠物列表不能重复配置petId."
        ids[pet["petId"]] = true
    return ""

func _validate_conditions(raw_conditions, allow_battle: bool) -> String:
    if raw_conditions is not Array:
        return "条件必须是数组."
    for raw_condition in raw_conditions:
        if raw_condition is not Dictionary:
            return "条件必须是对象."
        var condition := raw_condition as Dictionary
        var allowed: Array = ["kind"]
        match condition.get("kind"):
            "characterLevel":
                allowed.append("level")
                if condition.get("level") is not int or int(condition["level"]) < 1 or int(condition["level"]) > 140:
                    return "characterLevel.level必须位于[1,140]."
            "itemPossession":
                allowed.append_array(["itemId", "quantity"])
                if not _item_id(condition.get("itemId")) or not _positive_quantity(condition.get("quantity")):
                    return "itemPossession必须配置合法itemId和正整数quantity."
            "petPossession":
                allowed.append_array(["petId", "level", "quantity"])
                if not _pet_id(condition.get("petId")) or condition.get("level") is not int or int(condition["level"]) < 1 or int(condition["level"]) > 140 or not _positive_quantity(condition.get("quantity")):
                    return "petPossession必须配置合法petId、level和quantity."
            "taskCompleted", "taskRewardsClaimed":
                allowed.append("taskId")
                if not _positive_id(condition.get("taskId")):
                    return "%s.taskId必须为正整数." % str(condition.get("kind"))
            "anyTaskRewardsClaimed":
                allowed.append("taskIds")
                if condition.get("taskIds") is not Array or (condition["taskIds"] as Array).is_empty():
                    return "anyTaskRewardsClaimed.taskIds必须是非空数组."
                var task_ids: Dictionary = {}
                for task_id in condition["taskIds"]:
                    if not _positive_id(task_id):
                        return "anyTaskRewardsClaimed.taskIds必须只包含正整数."
                    if task_ids.has(task_id):
                        return "anyTaskRewardsClaimed.taskIds不能重复."
                    task_ids[task_id] = true
            "battleVictory":
                allowed.append("enemyGroupId")
                if not allow_battle or not _positive_id(condition.get("enemyGroupId")):
                    return "battleVictory仅能用于automatic步骤的完成条件, 且enemyGroupId必须为正整数."
            _:
                return "未知条件kind: %s" % str(condition.get("kind"))
        var error := _unexpected_field(condition, allowed)
        if not error.is_empty():
            return error
    return ""

func _unexpected_field(entry: Dictionary, allowed: Array) -> String:
    for key in entry.keys():
        if key not in allowed:
            return "不支持的字段: %s" % str(key)
    return ""

func _positive_id(value) -> bool:
    return value is int and int(value) > 0 and int(value) <= UINT32_MAX

func _non_negative_id(value) -> bool:
    return value is int and int(value) >= 0 and int(value) <= UINT32_MAX

func _positive_quantity(value) -> bool:
    return value is int and int(value) > 0

func _item_id(value) -> bool:
    return value is int and int(value) >= ITEM_ID_MIN and int(value) <= ITEM_ID_MAX

func _pet_id(value) -> bool:
    return value is int and int(value) >= PET_ID_MIN and int(value) <= PET_ID_MAX

func _non_empty_string(value) -> bool:
    return value is String and not str(value).strip_edges().is_empty()

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
