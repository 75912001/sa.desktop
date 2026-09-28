@tool
class_name MakeSkillRuntimeDocument
extends RefCounted

const DEFAULT_PATH := "res://config.raw/技能.yaml"
const MIN_SKILL_ID := 8_000_000
const MAX_SKILL_ID := 9_999_999

var file_path := ""
var source_text := ""
var source_fingerprint := ""
var original_data: Dictionary = {}
var data: Dictionary = {}
var last_error := ""

var _prefix := ""
var _ordered_ids: Array[int] = []
var _original_blocks: Dictionary = {}
var _blocks: Dictionary = {}

func load_default_file() -> Error:
    return load_file(ProjectSettings.globalize_path(DEFAULT_PATH))

func load_file(path: String) -> Error:
    if not FileAccess.file_exists(path):
        return _fail("技能RAW配置不存在: %s" % path, ERR_FILE_NOT_FOUND)
    var text := FileAccess.get_file_as_string(path)
    return load_raw_text(text, path) if text.contains("runtimeSkills:") else load_text(text, path)

func load_raw_text(text: String, path := "") -> Error:
    var marker := "runtimeSkills:"
    var start := 0 if text.begins_with(marker) else text.find("\n" + marker)
    if start < 0:
        return _fail("技能RAW配置缺少runtimeSkills段: %s" % path, ERR_PARSE_ERROR)
    if start > 0:
        start += 1
    var runtime_text := "skill:" + text.substr(start + marker.length())
    var error := load_text(runtime_text, path)
    if error != OK:
        return error
    # 编辑内容只保留runtimeSkills子段, 外部修改检测必须对比实际读取的完整RAW文件.
    source_fingerprint = text.sha256_text()
    return OK

func load_text(text: String, path := "") -> Error:
    var parsed := _parse_and_validate(text, path if not path.is_empty() else "内存运行技能配置")
    if parsed.has("error"):
        return _fail(str(parsed["error"]), ERR_PARSE_ERROR)
    var scan := _scan_blocks(text)
    if scan.has("error"):
        return _fail(str(scan["error"]), ERR_INVALID_DATA)
    var root := parsed["data"] as Dictionary
    var parsed_ids: Array[int] = []
    for raw_entry in root["skill"]:
        parsed_ids.append(int((raw_entry as Dictionary)["id"]))
    if parsed_ids != scan["ordered_ids"]:
        return _fail("运行技能源文本顺序与YAML解析结果不一致.", ERR_INVALID_DATA)
    file_path = path
    source_text = text
    source_fingerprint = text.sha256_text()
    original_data = root.duplicate(true)
    data = root.duplicate(true)
    _prefix = str(scan["prefix"])
    _ordered_ids.assign(scan["ordered_ids"])
    _original_blocks = (scan["blocks"] as Dictionary).duplicate(true)
    _blocks = _original_blocks.duplicate(true)
    last_error = ""
    return OK

func is_dirty() -> bool:
    return _blocks != _original_blocks or data != original_data

func has_external_change() -> bool:
    if file_path.is_empty() or not FileAccess.file_exists(file_path):
        return true
    return FileAccess.get_file_as_string(file_path).sha256_text() != source_fingerprint

func get_ids() -> Array[int]:
    return _ordered_ids.duplicate()

func get_entries() -> Array:
    return (data.get("skill", []) as Array).duplicate(true)

func has_id(skill_id: int) -> bool:
    return _blocks.has(skill_id)

func get_entry(skill_id: int) -> Dictionary:
    for raw_entry in data.get("skill", []):
        var entry := raw_entry as Dictionary
        if int(entry.get("id", 0)) == skill_id:
            return entry
    return {}

func get_entry_text(skill_id: int) -> String:
    return str(_blocks.get(skill_id, ""))

func set_entry_text(skill_id: int, block_text: String) -> Error:
    if not _blocks.has(skill_id):
        return _fail("运行技能不存在: %d" % skill_id, ERR_DOES_NOT_EXIST)
    var normalized := _normalize_block(block_text)
    var block_result := _parse_single_block(normalized, skill_id)
    if block_result.has("error"):
        return _fail(str(block_result["error"]), ERR_INVALID_DATA)
    _blocks[skill_id] = normalized
    _replace_data_entry(skill_id, block_result["entry"] as Dictionary)
    last_error = ""
    return OK

func set_entry_mp_cost(skill_id: int, mp_cost: int) -> Error:
    if mp_cost < 0:
        return _fail("技能耗蓝必须是非负整数: %d" % skill_id, ERR_INVALID_PARAMETER)
    var entry := get_entry(skill_id)
    if entry.is_empty():
        return _fail("运行技能不存在: %d" % skill_id, ERR_DOES_NOT_EXIST)
    if not entry.has("mpCost"):
        return _fail("运行技能没有可编辑的mpCost字段: %d" % skill_id, ERR_INVALID_DATA)
    # 只替换技能块顶层字段, 保留行为参数、字段顺序和人工注释等无损内容.
    var lines := get_entry_text(skill_id).split("\n", true)
    var matched := 0
    for index in range(lines.size()):
        var line := str(lines[index])
        if not line.begins_with("    mpCost:"):
            continue
        matched += 1
        var comment_index := line.find("#")
        var comment := "" if comment_index < 0 else " " + line.substr(comment_index)
        lines[index] = "    mpCost: %d%s" % [mp_cost, comment]
    if matched != 1:
        return _fail("运行技能顶层mpCost字段数量必须为1: %d" % skill_id, ERR_INVALID_DATA)
    return set_entry_text(skill_id, "\n".join(lines))

func add_entry(skill_id: int, name: String, description: String) -> Error:
    if skill_id < MIN_SKILL_ID or skill_id > MAX_SKILL_ID:
        return _fail("技能ID必须位于[8000000,9999999]: %d" % skill_id, ERR_INVALID_PARAMETER)
    if has_id(skill_id):
        return _fail("运行技能ID已存在: %d" % skill_id, ERR_ALREADY_EXISTS)
    if name.strip_edges().is_empty() or description.strip_edges().is_empty():
        return _fail("技能名称和说明不能为空.", ERR_INVALID_PARAMETER)
    var block := (
        "  - id: %d\n" % skill_id
        + "    name: %s\n" % _yaml_scalar(name.strip_edges())
        + "    description: %s\n" % _yaml_scalar(description.strip_edges())
    )
    var block_result := _parse_single_block(block, skill_id)
    if block_result.has("error"):
        return _fail(str(block_result["error"]), ERR_INVALID_DATA)
    _ordered_ids.append(skill_id)
    _blocks[skill_id] = block
    (data["skill"] as Array).append(block_result["entry"])
    last_error = ""
    return OK

func remove_added_entry(skill_id: int) -> Error:
    if not has_id(skill_id):
        return _fail("运行技能不存在: %d" % skill_id, ERR_DOES_NOT_EXIST)
    if _original_blocks.has(skill_id):
        return _fail("只能撤销本次新增且尚未保存的运行技能.", ERR_UNAUTHORIZED)
    return remove_entry(skill_id)

func remove_entry(skill_id: int) -> Error:
    if not has_id(skill_id):
        return _fail("运行技能不存在: %d" % skill_id, ERR_DOES_NOT_EXIST)
    var entries := data["skill"] as Array
    var remove_index := -1
    for index in range(entries.size()):
        if int((entries[index] as Dictionary).get("id", 0)) == skill_id:
            remove_index = index
            break
    if remove_index < 0:
        return _fail("运行技能内存索引不一致: %d" % skill_id, ERR_BUG)
    _ordered_ids.erase(skill_id)
    _blocks.erase(skill_id)
    entries.remove_at(remove_index)
    last_error = ""
    return OK

func render() -> Dictionary:
    if not is_dirty():
        return {"text": source_text}
    var text := _prefix
    for skill_id in _ordered_ids:
        if not text.is_empty() and not text.ends_with("\n") and not text.ends_with("\r"):
            text += "\n"
        text += str(_blocks[skill_id])
    var parsed := _parse_and_validate(text, file_path if not file_path.is_empty() else "内存运行技能配置")
    if parsed.has("error"):
        return parsed
    if parsed["data"] != data:
        return {"error": "运行技能无损写回后与内存数据不一致, 已阻止保存."}
    return {"text": text}

func render_raw_section() -> Dictionary:
    var rendered := render()
    if rendered.has("error"):
        return rendered
    var text := str(rendered["text"])
    if not text.begins_with("skill:"):
        return {"error": "运行技能渲染结果缺少skill根节点."}
    return {"text": "runtimeSkills:" + text.substr("skill:".length())}

func accept_saved(rendered_text: String) -> Error:
    return load_text(rendered_text, file_path)

func _scan_blocks(text: String) -> Dictionary:
    var regex := RegEx.new()
    var compile_error := regex.compile("(?m)^  - id:[ \\t]*([0-9]+)[ \\t]*(?:#.*)?(?:\\r)?$")
    if compile_error != OK:
        return {"error": "内部技能块正则编译失败."}
    var matches := regex.search_all(text)
    if matches.is_empty():
        return {"error": "运行技能源文本中没有找到'  - id:'条目."}
    var ordered_ids: Array[int] = []
    var blocks: Dictionary = {}
    for index in range(matches.size()):
        var match_data := matches[index] as RegExMatch
        var id_text := match_data.get_string(1)
        if not id_text.is_valid_int():
            return {"error": "运行技能ID行非法: %s" % id_text}
        var skill_id := int(id_text)
        if blocks.has(skill_id):
            return {"error": "运行技能ID重复: %d" % skill_id}
        var start := match_data.get_start()
        var end := (matches[index + 1] as RegExMatch).get_start() if index + 1 < matches.size() else text.length()
        ordered_ids.append(skill_id)
        blocks[skill_id] = text.substr(start, end - start)
    return {
        "prefix": text.substr(0, (matches[0] as RegExMatch).get_start()),
        "ordered_ids": ordered_ids,
        "blocks": blocks,
    }

func _parse_single_block(block_text: String, expected_id: int) -> Dictionary:
    if not block_text.begins_with("  - id:"):
        return {"error": "技能块必须以两个空格缩进的'- id:'开始."}
    var result = YAML.parse("skill:\n" + block_text)
    if result.has_error():
        return {"error": "技能块YAML解析失败: %s" % result.get_error()}
    var root = result.get_data()
    if root is not Dictionary or (root as Dictionary).get("skill") is not Array:
        return {"error": "技能块必须包含一个skill条目."}
    var entries := (root as Dictionary)["skill"] as Array
    if entries.size() != 1 or entries[0] is not Dictionary:
        return {"error": "一次只能编辑一个运行技能条目."}
    var entry := entries[0] as Dictionary
    if int(entry.get("id", 0)) != expected_id:
        return {"error": "技能ID不可修改: 期望%d, 实际%s" % [expected_id, str(entry.get("id"))]}
    var validation_error := _validate_entry(entry)
    if not validation_error.is_empty():
        return {"error": validation_error}
    return {"entry": entry}

func _parse_and_validate(text: String, label: String) -> Dictionary:
    var result = YAML.parse(text)
    if result.has_error():
        return {"error": "YAML解析失败: %s, %s" % [label, result.get_error()]}
    var root = result.get_data()
    if root is not Dictionary:
        return {"error": "YAML根节点必须是对象: %s" % label}
    var raw_entries = (root as Dictionary).get("skill")
    if raw_entries is not Array or (raw_entries as Array).is_empty():
        return {"error": "运行技能配置缺少非空skill数组."}
    var ids: Dictionary = {}
    for raw_entry in raw_entries:
        if raw_entry is not Dictionary:
            return {"error": "运行技能条目不是对象."}
        var entry := raw_entry as Dictionary
        var validation_error := _validate_entry(entry)
        if not validation_error.is_empty():
            return {"error": validation_error}
        var skill_id := int(entry["id"])
        if ids.has(skill_id):
            return {"error": "运行技能ID重复: %d" % skill_id}
        ids[skill_id] = true
    return {"data": root}

func _validate_entry(entry: Dictionary) -> String:
    if entry.get("id") is not int:
        return "运行技能缺少整数id."
    var skill_id := int(entry["id"])
    if entry.has("cost"):
        return "运行技能cost已迁移到商店.yaml: %d" % skill_id
    if skill_id < MIN_SKILL_ID or skill_id > MAX_SKILL_ID:
        return "运行技能ID超出[8000000,9999999]: %d" % skill_id
    if entry.get("name") is not String or str(entry["name"]).strip_edges().is_empty():
        return "运行技能名称不能为空: %d" % skill_id
    if entry.get("description") is not String or str(entry["description"]).strip_edges().is_empty():
        return "运行技能说明不能为空: %d" % skill_id
    if entry.has("usableBy"):
        var usable_by = entry["usableBy"]
        if usable_by is not Array or (usable_by as Array).is_empty():
            return "运行技能usableBy至少需要character或pet: %d" % skill_id
        var seen: Dictionary = {}
        for raw_subject in usable_by:
            var subject := str(raw_subject)
            if subject not in ["character", "pet"]:
                return "运行技能usableBy包含未知单位类型: %d.%s" % [skill_id, subject]
            if seen.has(subject):
                return "运行技能usableBy重复: %d.%s" % [skill_id, subject]
            seen[subject] = true
    var status_spirit_definitions := {
        "poisonSpirit": 1,
        "stoneSpirit": 4,
        "confusionSpirit": 6,
        "drunkSpirit": 5,
        "sleepSpirit": 3,
    }
    var behavior_count := int(entry.has("continuationAttack")) + int(entry.has("mightyAttack")) \
        + int(entry.has("poisonAttack")) + int(entry.has("stoneAttack")) + int(entry.has("confusionAttack")) + int(entry.has("drunkAttack")) + int(entry.has("sleepAttack")) + int(entry.has("deepPoisonAttack")) + int(entry.has("chargeAttack")) + int(entry.has("earthRound")) + int(entry.has("guardian")) + int(entry.has("noGuard")) + int(entry.has("powerBalance")) + int(entry.has("showMercy")) + int(entry.has("abduct"))
    for behavior in status_spirit_definitions:
        behavior_count += int(entry.has(behavior))
    var healing_spirit_definitions := {
        "healingSpirit": "self",
        "moistureSpirit": "singleAlly",
        "graceSpirit": "allyCamp",
    }
    for behavior in healing_spirit_definitions:
        behavior_count += int(entry.has(behavior))
    var status_recovery_definitions := {
        "poisonRecovery": 1,
        "stoneRecovery": 4,
        "confusionRecovery": 6,
        "drunkRecovery": 5,
        "sleepRecovery": 3,
    }
    for behavior in status_recovery_definitions:
        behavior_count += int(entry.has(behavior))
    if behavior_count > 1:
        return "技能行为参数块必须互斥: %d" % skill_id
    for behavior in status_spirit_definitions:
        if not entry.has(behavior):
            continue
        if entry.get("mpCost") is not int or int(entry["mpCost"]) < 0:
            return "异常精灵必须配置非负整数mpCost: %d" % skill_id
        if str(entry.get("targetScope", "")) not in ["singleOpponent", "opponentCamp"]:
            return "异常精灵targetScope必须为singleOpponent或opponentCamp: %d" % skill_id
        var parameters = entry[behavior]
        if parameters is not Dictionary:
            return "异常精灵参数必须为对象: %d.%s" % [skill_id, behavior]
        var spirit := parameters as Dictionary
        for field_name in ["statusId", "durationActions", "baseSuccess", "levelDifferenceRange", "castEffectId", "receiveEffectId", "statusEffectId"]:
            if spirit.get(field_name) is not int:
                return "异常精灵参数必须为整数: %d.%s.%s" % [skill_id, behavior, field_name]
        if int(spirit["statusId"]) != int(status_spirit_definitions[behavior]):
            return "异常精灵statusId与类型不匹配: %d.%s" % [skill_id, behavior]
        if int(spirit["durationActions"]) < 1 or int(spirit["durationActions"]) > 32767:
            return "异常精灵durationActions必须位于[1,32767]: %d" % skill_id
        if int(spirit["baseSuccess"]) < 0 or int(spirit["baseSuccess"]) > 100:
            return "异常精灵baseSuccess必须位于[0,100]: %d" % skill_id
        if int(spirit["levelDifferenceRange"]) < 0 or int(spirit["levelDifferenceRange"]) > 100:
            return "异常精灵levelDifferenceRange必须位于[0,100]: %d" % skill_id
        if int(spirit["castEffectId"]) <= 0 or int(spirit["receiveEffectId"]) <= 0 or int(spirit["statusEffectId"]) <= 0:
            return "异常精灵表现资源ID不能为0: %d" % skill_id
    for behavior in healing_spirit_definitions:
        if not entry.has(behavior):
            continue
        if entry.get("mpCost") is not int or int(entry["mpCost"]) < 0:
            return "治疗精灵必须配置非负整数mpCost: %d" % skill_id
        if str(entry.get("targetScope", "")) != str(healing_spirit_definitions[behavior]):
            return "治疗精灵targetScope与行为类型不匹配: %d.%s" % [skill_id, behavior]
        var parameters = entry[behavior]
        if parameters is not Dictionary:
            return "治疗精灵参数必须为对象: %d.%s" % [skill_id, behavior]
        var spirit := parameters as Dictionary
        for field_name in ["healPower", "castEffectId", "healEffectId"]:
            if spirit.get(field_name) is not int:
                return "治疗精灵参数必须为整数: %d.%s.%s" % [skill_id, behavior, field_name]
        if int(spirit["healPower"]) <= 0:
            return "治疗精灵healPower必须大于0: %d" % skill_id
        if int(spirit["castEffectId"]) <= 0 or int(spirit["healEffectId"]) <= 0:
            return "治疗精灵表现资源ID不能为0: %d" % skill_id
    for behavior in status_recovery_definitions:
        if not entry.has(behavior):
            continue
        if entry.get("mpCost") is not int or int(entry["mpCost"]) < 0:
            return "净化精灵必须配置非负整数mpCost: %d" % skill_id
        if str(entry.get("targetScope", "")) not in ["singleAlly", "allyCamp"]:
            return "净化精灵targetScope必须为singleAlly或allyCamp: %d" % skill_id
        var usable_by = entry.get("usableBy", [])
        if usable_by is not Array or not (usable_by as Array).has("character") or (usable_by as Array).has("pet"):
            return "净化精灵只允许character使用: %d" % skill_id
        var parameters = entry[behavior]
        if parameters is not Dictionary:
            return "净化精灵参数必须为对象: %d.%s" % [skill_id, behavior]
        var recovery := parameters as Dictionary
        for field_name in recovery:
            if str(field_name) not in ["statusId", "castEffectId", "cleanseEffectId"]:
                return "净化精灵不接受未知参数: %d.%s.%s" % [skill_id, behavior, str(field_name)]
        for field_name in ["statusId", "castEffectId", "cleanseEffectId"]:
            if recovery.get(field_name) is not int:
                return "净化精灵参数必须为整数: %d.%s.%s" % [skill_id, behavior, field_name]
        if int(recovery["statusId"]) != int(status_recovery_definitions[behavior]):
            return "净化精灵statusId与类型不匹配: %d.%s" % [skill_id, behavior]
        if int(recovery["castEffectId"]) <= 0 or int(recovery["cleanseEffectId"]) <= 0:
            return "净化精灵表现资源ID不能为0: %d" % skill_id
    if entry.has("showMercy"):
        var show_mercy = entry["showMercy"]
        if show_mercy is not Dictionary or not (show_mercy as Dictionary).is_empty():
            return "手下留情showMercy必须为空对象, 不接受参数: %d" % skill_id
    if entry.has("abduct"):
        var abduct = entry["abduct"]
        if abduct is not Dictionary:
            return "旅程伙伴abduct必须为对象: %d" % skill_id
        var abduct_data := abduct as Dictionary
        for field_name in abduct_data:
            if str(field_name) != "loyaltyThreshold":
                return "旅程伙伴abduct不接受未知参数: %d.%s" % [skill_id, str(field_name)]
        if abduct_data.has("loyaltyThreshold"):
            if abduct_data.get("loyaltyThreshold") is not int:
                return "旅程伙伴abduct.loyaltyThreshold必须为整数: %d" % skill_id
            var loyalty_threshold := int(abduct_data["loyaltyThreshold"])
            if loyalty_threshold < 1 or loyalty_threshold > 100:
                return "旅程伙伴abduct.loyaltyThreshold必须位于[1,100]: %d" % skill_id
        var usable_by = entry.get("usableBy", [])
        if usable_by is not Array or not (usable_by as Array).has("pet") or (usable_by as Array).has("character"):
            return "旅程伙伴只允许pet使用: %d" % skill_id
        if entry.has("mpCost") or not str(entry.get("targetScope", "")).is_empty():
            return "旅程伙伴不接受mpCost或targetScope: %d" % skill_id
    if entry.has("continuationAttack"):
        var continuation = entry["continuationAttack"]
        if continuation is not Dictionary or (continuation as Dictionary).get("segmentCount") is not int:
            return "连续攻击必须配置整数continuationAttack.segmentCount: %d" % skill_id
        var segment_count := int((continuation as Dictionary)["segmentCount"])
        if segment_count < 1 or segment_count > 10:
            return "continuationAttack.segmentCount必须位于[1,10]: %d" % skill_id
    if entry.has("mightyAttack"):
        var mighty = entry["mightyAttack"]
        if mighty is not Dictionary:
            return "mightyAttack必须为对象: %d" % skill_id
        var mighty_data := mighty as Dictionary
        if mighty_data.get("damageMultiplier") is not int or mighty_data.get("targetDodgeBonus") is not int:
            return "一击必杀必须配置整数damageMultiplier和targetDodgeBonus: %d" % skill_id
        var multiplier := int(mighty_data["damageMultiplier"])
        var dodge_bonus := int(mighty_data["targetDodgeBonus"])
        if multiplier < 1 or multiplier > 655:
            return "mightyAttack.damageMultiplier必须位于[1,655]: %d" % skill_id
        if dodge_bonus < 0 or dodge_bonus > 32767:
            return "mightyAttack.targetDodgeBonus必须位于[0,32767]: %d" % skill_id
    if entry.has("poisonAttack"):
        var poison = entry["poisonAttack"]
        if poison is not Dictionary:
            return "poisonAttack必须为对象: %d" % skill_id
        var poison_data := poison as Dictionary
        if poison_data.get("durationActions") is not int or poison_data.get("attackPercentModifier") is not int:
            return "中毒攻击必须配置整数durationActions和attackPercentModifier: %d" % skill_id
        var duration := int(poison_data["durationActions"])
        var attack_modifier := int(poison_data["attackPercentModifier"])
        if duration < 1 or duration > 32767:
            return "poisonAttack.durationActions必须位于[1,32767]: %d" % skill_id
        if attack_modifier < -100 or attack_modifier > 0:
            return "poisonAttack.attackPercentModifier必须位于[-100,0]: %d" % skill_id
    if entry.has("stoneAttack"):
        var stone = entry["stoneAttack"]
        if stone is not Dictionary:
            return "stoneAttack必须为对象: %d" % skill_id
        var stone_data := stone as Dictionary
        if stone_data.get("durationActions") is not int or stone_data.get("attackPercentModifier") is not int:
            return "石化攻击必须配置整数durationActions和attackPercentModifier: %d" % skill_id
        var duration := int(stone_data["durationActions"])
        var attack_modifier := int(stone_data["attackPercentModifier"])
        if duration < 1 or duration > 32767:
            return "stoneAttack.durationActions必须位于[1,32767]: %d" % skill_id
        if attack_modifier < -100 or attack_modifier > 0:
            return "stoneAttack.attackPercentModifier必须位于[-100,0]: %d" % skill_id
        var usable_by = entry.get("usableBy", [])
        if usable_by is not Array or not (usable_by as Array).has("pet") or (usable_by as Array).has("character"):
            return "石化攻击只允许pet使用: %d" % skill_id
        if entry.has("mpCost") or not str(entry.get("targetScope", "")).is_empty():
            return "石化攻击不接受mpCost或targetScope: %d" % skill_id
    if entry.has("confusionAttack"):
        var confusion = entry["confusionAttack"]
        if confusion is not Dictionary:
            return "confusionAttack必须为对象: %d" % skill_id
        var confusion_data := confusion as Dictionary
        for field_name in confusion_data:
            if str(field_name) not in ["durationActions", "attackPercentModifier"]:
                return "confusionAttack不接受未知参数: %d.%s" % [skill_id, str(field_name)]
        if confusion_data.get("durationActions") is not int or confusion_data.get("attackPercentModifier") is not int:
            return "混乱攻击必须配置整数durationActions和attackPercentModifier: %d" % skill_id
        var duration := int(confusion_data["durationActions"])
        var attack_modifier := int(confusion_data["attackPercentModifier"])
        if duration < 1 or duration > 32767:
            return "confusionAttack.durationActions必须位于[1,32767]: %d" % skill_id
        if attack_modifier < -100 or attack_modifier > 0:
            return "confusionAttack.attackPercentModifier必须位于[-100,0]: %d" % skill_id
        var usable_by = entry.get("usableBy", [])
        if usable_by is not Array or not (usable_by as Array).has("pet") or (usable_by as Array).has("character"):
            return "混乱攻击只允许pet使用: %d" % skill_id
        if entry.has("mpCost") or not str(entry.get("targetScope", "")).is_empty():
            return "混乱攻击不接受mpCost或targetScope: %d" % skill_id
    if entry.has("drunkAttack"):
        var drunk = entry["drunkAttack"]
        if drunk is not Dictionary:
            return "drunkAttack必须为对象: %d" % skill_id
        var drunk_data := drunk as Dictionary
        for field_name in drunk_data:
            if str(field_name) not in ["durationActions", "attackPercentModifier"]:
                return "drunkAttack不接受未知参数: %d.%s" % [skill_id, str(field_name)]
        if drunk_data.get("durationActions") is not int or drunk_data.get("attackPercentModifier") is not int:
            return "泥醉攻击必须配置整数durationActions和attackPercentModifier: %d" % skill_id
        var duration := int(drunk_data["durationActions"])
        var attack_modifier := int(drunk_data["attackPercentModifier"])
        if duration < 1 or duration > 32767:
            return "drunkAttack.durationActions必须位于[1,32767]: %d" % skill_id
        if attack_modifier < -100 or attack_modifier > 0:
            return "drunkAttack.attackPercentModifier必须位于[-100,0]: %d" % skill_id
        var usable_by = entry.get("usableBy", [])
        if usable_by is not Array or not (usable_by as Array).has("pet") or (usable_by as Array).has("character"):
            return "泥醉攻击只允许pet使用: %d" % skill_id
        if entry.has("mpCost") or not str(entry.get("targetScope", "")).is_empty():
            return "泥醉攻击不接受mpCost或targetScope: %d" % skill_id
    if entry.has("sleepAttack"):
        var sleep = entry["sleepAttack"]
        if sleep is not Dictionary:
            return "sleepAttack必须为对象: %d" % skill_id
        var sleep_data := sleep as Dictionary
        for field_name in sleep_data:
            if str(field_name) not in ["durationActions", "attackPercentModifier"]:
                return "sleepAttack不接受未知参数: %d.%s" % [skill_id, str(field_name)]
        if sleep_data.get("durationActions") is not int or sleep_data.get("attackPercentModifier") is not int:
            return "催眠攻击必须配置整数durationActions和attackPercentModifier: %d" % skill_id
        var duration := int(sleep_data["durationActions"])
        var attack_modifier := int(sleep_data["attackPercentModifier"])
        if duration < 1 or duration > 32767:
            return "sleepAttack.durationActions必须位于[1,32767]: %d" % skill_id
        if attack_modifier < -100 or attack_modifier > 0:
            return "sleepAttack.attackPercentModifier必须位于[-100,0]: %d" % skill_id
        var usable_by = entry.get("usableBy", [])
        if usable_by is not Array or not (usable_by as Array).has("pet") or (usable_by as Array).has("character"):
            return "催眠攻击只允许pet使用: %d" % skill_id
        if entry.has("mpCost") or not str(entry.get("targetScope", "")).is_empty():
            return "催眠攻击不接受mpCost或targetScope: %d" % skill_id
    if entry.has("deepPoisonAttack"):
        var deep_poison = entry["deepPoisonAttack"]
        if deep_poison is not Dictionary:
            return "deepPoisonAttack必须为对象: %d" % skill_id
        var deep_poison_data := deep_poison as Dictionary
        for field_name in deep_poison_data:
            if str(field_name) not in ["durationActions", "attackPercentModifier"]:
                return "deepPoisonAttack不接受未知参数: %d.%s" % [skill_id, str(field_name)]
        if deep_poison_data.get("durationActions") is not int or deep_poison_data.get("attackPercentModifier") is not int:
            return "剧毒攻击必须配置整数durationActions和attackPercentModifier: %d" % skill_id
        var duration := int(deep_poison_data["durationActions"])
        var attack_modifier := int(deep_poison_data["attackPercentModifier"])
        if duration < 1 or duration > 32767:
            return "deepPoisonAttack.durationActions必须位于[1,32767]: %d" % skill_id
        if attack_modifier < -100 or attack_modifier > 32767:
            return "deepPoisonAttack.attackPercentModifier必须位于[-100,32767]: %d" % skill_id
        var usable_by = entry.get("usableBy", [])
        if usable_by is not Array or not (usable_by as Array).has("pet") or (usable_by as Array).has("character"):
            return "剧毒攻击只允许pet使用: %d" % skill_id
        if entry.has("mpCost") or not str(entry.get("targetScope", "")).is_empty():
            return "剧毒攻击不接受mpCost或targetScope: %d" % skill_id
    if entry.has("chargeAttack"):
        var charge = entry["chargeAttack"]
        if charge is not Dictionary:
            return "chargeAttack必须为对象: %d" % skill_id
        var charge_data := charge as Dictionary
        if charge_data.get("chargeRounds") is not int or charge_data.get("attackPercentModifier") is not int:
            return "突击必须配置整数chargeRounds和attackPercentModifier: %d" % skill_id
        var charge_rounds := int(charge_data["chargeRounds"])
        var attack_modifier := int(charge_data["attackPercentModifier"])
        if charge_rounds < 1 or charge_rounds > 10:
            return "chargeAttack.chargeRounds必须位于[1,10]: %d" % skill_id
        if attack_modifier < 0 or attack_modifier > 32767:
            return "chargeAttack.attackPercentModifier必须位于[0,32767]: %d" % skill_id
    if entry.has("earthRound"):
        var earth_round = entry["earthRound"]
        if earth_round is not Dictionary:
            return "earthRound必须为对象: %d" % skill_id
        var earth_round_data := earth_round as Dictionary
        if earth_round_data.get("damagePercentModifier") is not int:
            return "地球一周必须配置整数earthRound.damagePercentModifier: %d" % skill_id
        var damage_modifier := int(earth_round_data["damagePercentModifier"])
        if damage_modifier < 0 or damage_modifier > 32767:
            return "earthRound.damagePercentModifier必须位于[0,32767]: %d" % skill_id
        var usable_by = entry.get("usableBy", [])
        if usable_by is not Array or not (usable_by as Array).has("pet") or (usable_by as Array).has("character"):
            return "地球一周只允许pet使用: %d" % skill_id
        if entry.has("mpCost") or not str(entry.get("targetScope", "")).is_empty():
            return "地球一周不接受mpCost或targetScope: %d" % skill_id
    if entry.has("guardian"):
        var guardian = entry["guardian"]
        if guardian is not Dictionary:
            return "guardian必须为对象: %d" % skill_id
        var guardian_data := guardian as Dictionary
        if guardian_data.get("attackPercentModifier") is not int:
            return "忠犬必须配置整数guardian.attackPercentModifier: %d" % skill_id
        var attack_modifier := int(guardian_data["attackPercentModifier"])
        if attack_modifier < -2147483648 or attack_modifier > 2147483647:
            return "guardian.attackPercentModifier必须位于int32范围: %d" % skill_id
        if guardian_data.has("defensePercentModifier"):
            if guardian_data.get("defensePercentModifier") is not int:
                return "guardian.defensePercentModifier必须为整数: %d" % skill_id
            var defense_modifier := int(guardian_data["defensePercentModifier"])
            if defense_modifier < -2147483648 or defense_modifier > 2147483647:
                return "guardian.defensePercentModifier必须位于int32范围: %d" % skill_id
    if entry.has("noGuard"):
        var no_guard = entry["noGuard"]
        if no_guard is not Dictionary:
            return "noGuard必须为对象: %d" % skill_id
        var no_guard_data := no_guard as Dictionary
        for field_name in ["dodgePercent", "counterPercent", "criticalPercent"]:
            if no_guard_data.get(field_name) is not int:
                return "不防守战法必须配置整数noGuard.%s: %d" % [field_name, skill_id]
        var dodge_percent := int(no_guard_data["dodgePercent"])
        var counter_percent := int(no_guard_data["counterPercent"])
        var critical_percent := int(no_guard_data["criticalPercent"])
        if dodge_percent < 0 or dodge_percent > 32767:
            return "noGuard.dodgePercent必须位于[0,32767]: %d" % skill_id
        if counter_percent < 0 or counter_percent > 255:
            return "noGuard.counterPercent必须位于[0,255]: %d" % skill_id
        if critical_percent < 0 or critical_percent > 255:
            return "noGuard.criticalPercent必须位于[0,255]: %d" % skill_id
    if entry.has("powerBalance"):
        var power_balance = entry["powerBalance"]
        if power_balance is not Dictionary:
            return "powerBalance必须为对象: %d" % skill_id
        var power_balance_data := power_balance as Dictionary
        for field_name in ["attackPercentModifier", "defensePercentModifier"]:
            if power_balance_data.get(field_name) is not int:
                return "背水之战必须配置整数powerBalance.%s: %d" % [field_name, skill_id]
            var modifier := int(power_balance_data[field_name])
            if modifier < -2147483648 or modifier > 2147483647:
                return "powerBalance.%s必须位于int32范围: %d" % [field_name, skill_id]
    return ""

func _replace_data_entry(skill_id: int, replacement: Dictionary) -> void:
    var entries := data["skill"] as Array
    for index in range(entries.size()):
        if int((entries[index] as Dictionary).get("id", 0)) == skill_id:
            entries[index] = replacement
            return

func _normalize_block(block_text: String) -> String:
    var normalized := block_text.replace("\r\n", "\n").replace("\r", "\n")
    return normalized if normalized.ends_with("\n") else normalized + "\n"

func _yaml_scalar(value: String) -> String:
    return '"%s"' % value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
