@tool
class_name MakeSkillRuntimeDocument
extends RefCounted

const DEFAULT_PATH := "res://../server/config/skill.yaml"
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
        return _fail("运行技能配置不存在: %s" % path, ERR_FILE_NOT_FOUND)
    return load_text(FileAccess.get_file_as_string(path), path)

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
    if skill_id < MIN_SKILL_ID or skill_id > MAX_SKILL_ID:
        return "运行技能ID超出[8000000,9999999]: %d" % skill_id
    if entry.get("name") is not String or str(entry["name"]).strip_edges().is_empty():
        return "运行技能名称不能为空: %d" % skill_id
    if entry.get("description") is not String or str(entry["description"]).strip_edges().is_empty():
        return "运行技能说明不能为空: %d" % skill_id
    if int(entry.has("continuationAttack")) + int(entry.has("mightyAttack")) + int(entry.has("poisonAttack")) + int(entry.has("chargeAttack")) + int(entry.has("showMercy")) > 1:
        return "技能continuationAttack, mightyAttack, poisonAttack, chargeAttack和showMercy互斥: %d" % skill_id
    if entry.has("showMercy"):
        var show_mercy = entry["showMercy"]
        if show_mercy is not Dictionary or not (show_mercy as Dictionary).is_empty():
            return "手下留情showMercy必须为空对象, 不接受参数: %d" % skill_id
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
            return "猛毒攻击必须配置整数durationActions和attackPercentModifier: %d" % skill_id
        var duration := int(poison_data["durationActions"])
        var attack_modifier := int(poison_data["attackPercentModifier"])
        if duration < 1 or duration > 32767:
            return "poisonAttack.durationActions必须位于[1,32767]: %d" % skill_id
        if attack_modifier < -100 or attack_modifier > 0:
            return "poisonAttack.attackPercentModifier必须位于[-100,0]: %d" % skill_id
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
