@tool
class_name MakePetValidator
extends RefCounted

const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")
const SkillCatalogDocument := preload("res://addons/make_skill/model/skill_catalog_document.gd")
const SkillRuntimeDocument := preload("res://addons/make_skill/model/skill_runtime_document.gd")

const DIRECTIONS := [
    "down", "downleft", "left", "upleft", "up", "upright", "right", "downright",
]
const ACTIONS := ["attack", "faint", "hurt", "defense", "stand", "walk"]
const PET_REQUIRED_KEYS := [
    "id", "name", "sprite", "enemyId", "rarity", "growthAttributeId", "skill",
]
const PET_OPTIONAL_KEYS := ["creationMode", "testStatus", "bestiary"]
const ATTRIBUTE_REQUIRED_KEYS := [
    "poisonResist", "paralysisResist", "sleepResist", "stoneResist", "drunkResist",
    "confusionResist", "critical", "counter", "rate", "get",
]
const ATTRIBUTE_OPTIONAL_KEYS := ["ultimateKnockbackImmune", "inanimate"]
const GROWTH_KEYS := [
    "initNum", "lvupPointSource", "baseVital", "baseStr", "baseTough", "baseDex",
]
const ELEMENT_KEYS: Array[String] = ["earth", "water", "fire", "wind"]
const ELEMENTAL_TOTAL := 100
const SPRITE_REQUIRED_KEYS := [
    "id", "framesPerSecondByAction",
    "attackImpactFrameNumberList", "attackImpactSoundIdList",
    "attackActionSoundFrameNumberList", "attackActionSoundIdList",
]
const SPRITE_OPTIONAL_KEYS := ["testStatus", "walkActionSoundFrameNumberList", "walkActionSoundIdList"]
const ACTION_SOUND_IDS := OriginalAudioCatalog.PET_ATTACK_ACTION_SOUND_IDS
const WALK_ACTION_SOUND_IDS := OriginalAudioCatalog.PET_WALK_ACTION_SOUND_IDS
const IMPACT_SOUND_IDS := OriginalAudioCatalog.PET_ATTACK_IMPACT_SOUND_IDS
const MAX_INT32 := 2147483647

static func load_skill_ids(path: String) -> Dictionary:
    var catalog := SkillCatalogDocument.new()
    var load_error := catalog.load_file(path)
    if load_error != OK:
        return {"error": catalog.last_error}
    var runtime := SkillRuntimeDocument.new()
    load_error = runtime.load_file(path)
    if load_error != OK:
        return {"error": runtime.last_error}

    # 宠物编辑器读取唯一RAW编辑源, 但只允许选择会进入正式运行配置的宠物技能.
    var selectable_ids: Dictionary = {}
    for raw_entity in catalog.get_skill_entities():
        var entity := raw_entity as Dictionary
        if str(entity.get("implementationStatus", "")) != "published":
            continue
        if "pet" not in (entity.get("usableBy", []) as Array):
            continue
        var modern_id = entity.get("modernId")
        if modern_id is not int:
            return {"error": "已发布宠物技能缺少整数现代ID: %s" % str(entity.get("key", ""))}
        selectable_ids[int(modern_id)] = true

    var ids: Dictionary = {}
    var ordered_ids: Array[int] = []
    var entry_by_id: Dictionary = {}
    for skill_id in runtime.get_ids():
        if not selectable_ids.has(skill_id):
            continue
        var skill := runtime.get_entry(skill_id)
        ids[skill_id] = true
        ordered_ids.append(skill_id)
        entry_by_id[skill_id] = skill
    for raw_skill_id in selectable_ids:
        var skill_id := int(raw_skill_id)
        if not ids.has(skill_id):
            return {"error": "已发布宠物技能缺少运行参数: %d" % skill_id}
    return {
        "ids": ids,
        "ordered_ids": ordered_ids,
        "entry_by_id": entry_by_id,
    }

static func load_growth_attribute_ids(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {"error": "成长属性RAW不存在: %s" % path}
    var parsed = YAML.parse(FileAccess.get_file_as_string(path))
    if parsed.has_error() or parsed.get_data() is not Dictionary:
        return {"error": "成长属性RAW无法解析: %s" % parsed.get_error()}
    var root := parsed.get_data() as Dictionary
    if root.get("format") != "sa-growth-attribute-catalog-v1" or root.get("growthAttributes") is not Array:
        return {"error": "成长属性RAW格式无效."}
    var ids: Dictionary = {}
    var options: Array[Dictionary] = []
    for raw_entry in root["growthAttributes"]:
        if raw_entry is not Dictionary:
            return {"error": "成长属性RAW包含非对象条目."}
        var entry := raw_entry as Dictionary
        if entry.get("status") != "published":
            continue
        if entry.get("id") is not int or int(entry["id"]) <= 0 or entry.get("name") is not String:
            return {"error": "已发布成长属性缺少有效id/name."}
        var entry_id := int(entry["id"])
        if ids.has(entry_id):
            return {"error": "成长属性ID重复: %d" % entry_id}
        ids[entry_id] = true
        options.append({"id": entry_id, "name": str(entry["name"])})
    options.sort_custom(func(left: Dictionary, right: Dictionary) -> bool: return int(left["id"]) < int(right["id"]))
    return {"ids": ids, "options": options}

func validate(
    document: MakePetEditorDocument,
    pet_frame_tables = null,
    skill_ids = null,
    growth_attribute_ids = null
) -> Dictionary:
    var errors: Array[String] = []
    var warnings: Array[String] = []
    if document == null:
        return {"errors": ["宠物编辑文档为空."], "warnings": []}
    var pet_entries := document.get_pet_entries()
    var sprite_entries := document.get_sprite_entries()
    if pet_entries.has("error"):
        errors.append(str(pet_entries["error"]))
        return {"errors": errors, "warnings": warnings}
    if sprite_entries.has("error"):
        errors.append(str(sprite_entries["error"]))
        return {"errors": errors, "warnings": warnings}

    var pet_by_id := pet_entries["entry_by_id"] as Dictionary
    var sprite_by_id := sprite_entries["entry_by_id"] as Dictionary
    var referenced_sprite_ids: Dictionary = {}
    var untested_pet_count := 0
    var untested_sprite_count := 0
    var failed_pet_count := 0
    var failed_sprite_count := 0
    for pet_id in pet_entries["ordered_ids"]:
        var pet := pet_by_id[pet_id] as Dictionary
        _validate_pet(pet, sprite_by_id, skill_ids, growth_attribute_ids, errors)
        if pet.has("sprite") and pet["sprite"] is int:
            referenced_sprite_ids[int(pet["sprite"])] = true
        var pet_test_status := MakePetEditorDocument.test_status_of(pet)
        if pet_test_status == MakePetEditorDocument.TEST_STATUS_UNTESTED:
            untested_pet_count += 1
        elif pet_test_status == MakePetEditorDocument.TEST_STATUS_FAILED:
            failed_pet_count += 1
    for sprite_id in sprite_entries["ordered_ids"]:
        var sprite := sprite_by_id[sprite_id] as Dictionary
        var frame_table = null
        if pet_frame_tables is Dictionary:
            frame_table = (pet_frame_tables as Dictionary).get(int(sprite_id), null)
        _validate_sprite(sprite, frame_table, pet_frame_tables is Dictionary, errors)
        var sprite_test_status := MakePetEditorDocument.test_status_of(sprite)
        if sprite_test_status == MakePetEditorDocument.TEST_STATUS_UNTESTED:
            untested_sprite_count += 1
        elif sprite_test_status == MakePetEditorDocument.TEST_STATUS_FAILED:
            failed_sprite_count += 1

    var orphan_sprite_ids: Array[int] = []
    for raw_sprite_id in sprite_by_id.keys():
        var sprite_id := int(raw_sprite_id)
        if not referenced_sprite_ids.has(sprite_id):
            orphan_sprite_ids.append(sprite_id)
    orphan_sprite_ids.sort()
    if untested_pet_count > 0:
        warnings.append("有%d个宠物的测试状态为未测试." % untested_pet_count)
    if untested_sprite_count > 0:
        warnings.append("有%d个宠物精灵的测试状态为未测试." % untested_sprite_count)
    if failed_pet_count > 0:
        warnings.append("有%d个宠物标记为测试未通过." % failed_pet_count)
    if failed_sprite_count > 0:
        warnings.append("有%d个宠物精灵标记为测试未通过." % failed_sprite_count)
    if not orphan_sprite_ids.is_empty():
        warnings.append("有%d个未被宠物引用的精灵: %s" % [
            orphan_sprite_ids.size(), ",".join(orphan_sprite_ids.map(func(value): return str(value)))
        ])
    return {"errors": errors, "warnings": warnings}

func _validate_pet(
    pet: Dictionary,
    sprite_by_id: Dictionary,
    skill_ids,
    growth_attribute_ids,
    errors: Array[String]
) -> void:
    var pet_id := int(pet.get("id", 0))
    var label := "pet:%d" % pet_id
    _validate_keys(pet, PET_REQUIRED_KEYS, PET_OPTIONAL_KEYS, label, errors)
    if pet_id < 4000101 or pet_id > 4999999:
        errors.append("%s id超出宠物资源范围." % label)
    _validate_test_status(pet, label, errors)
    _require_non_empty_string(pet, "name", label, errors)
    _require_integer(pet, "enemyId", label, errors)
    if pet.has("bestiary"):
        _require_positive_integer(pet, "bestiary", label, errors)
    if not _require_positive_integer(pet, "sprite", label, errors):
        pass
    elif not sprite_by_id.has(int(pet["sprite"])):
        errors.append("%s 引用了不存在的sprite:%d." % [label, int(pet["sprite"])])
    if not _require_integer(pet, "rarity", label, errors) or int(pet.get("rarity", 0)) not in range(1, 6):
        errors.append("%s rarity必须在[1,5]." % label)
    if pet.has("creationMode") and str(pet["creationMode"]) != "fusionEgg":
        errors.append("%s creationMode只能省略或为fusionEgg." % label)
    if not _require_positive_integer(pet, "growthAttributeId", label, errors):
        pass
    elif growth_attribute_ids is Dictionary and not (growth_attribute_ids as Dictionary).has(int(pet["growthAttributeId"])):
        errors.append("%s引用了不存在或未发布的成长属性%d." % [label, int(pet["growthAttributeId"])])
    _validate_skill_slots(pet.get("skill"), skill_ids, label, errors)

func _validate_elemental(value, label: String, errors: Array[String]) -> void:
    if value is not Dictionary:
        errors.append("%s elemental必须是对象." % label)
        return
    var elemental := value as Dictionary
    for key in elemental.keys():
        if str(key) not in ELEMENT_KEYS:
            errors.append("%s elemental包含未知元素:%s." % [label, str(key)])
    var total := 0
    var active_indexes: Array[int] = []
    for index in range(ELEMENT_KEYS.size()):
        var key: String = ELEMENT_KEYS[index]
        var point = elemental.get(key, 0)
        if point is not int or int(point) < 0 or int(point) > ELEMENTAL_TOTAL:
            errors.append("%s elemental.%s必须是[0,%d]整数." % [label, key, ELEMENTAL_TOTAL])
            continue
        total += int(point)
        if int(point) > 0:
            active_indexes.append(index)
    if total != ELEMENTAL_TOTAL:
        errors.append("%s elemental总和必须为%d, 当前为%d." % [label, ELEMENTAL_TOTAL, total])
    if active_indexes.size() not in [1, 2]:
        errors.append("%s elemental只能包含一个或两个正值元素." % label)
    elif active_indexes.size() == 2:
        var distance := absi(active_indexes[0] - active_indexes[1])
        if distance not in [1, ELEMENT_KEYS.size() - 1]:
            errors.append("%s elemental的两个正值元素必须相邻." % label)

func _validate_attribute(value, label: String, errors: Array[String]) -> void:
    if value is not Dictionary:
        errors.append("%s attribute必须是对象." % label)
        return
    var attribute := value as Dictionary
    _validate_keys(
        attribute, ATTRIBUTE_REQUIRED_KEYS, ATTRIBUTE_OPTIONAL_KEYS,
        "%s attribute" % label, errors
    )
    for key in ATTRIBUTE_REQUIRED_KEYS:
        _require_integer(attribute, key, "%s attribute" % label, errors)
    for key in ATTRIBUTE_OPTIONAL_KEYS:
        if attribute.has(key) and attribute[key] is not bool:
            errors.append("%s attribute.%s必须是布尔值." % [label, key])

func _validate_growth_and_panel(
    pet: Dictionary,
    label: String,
    errors: Array[String]
) -> void:
    var value = pet.get("growth")
    if value is not Dictionary:
        errors.append("%s growth必须是对象." % label)
        return
    var growth := value as Dictionary
    _validate_keys(growth, GROWTH_KEYS, [], "%s growth" % label, errors)
    if not _require_integer(growth, "initNum", "%s growth" % label, errors):
        return
    var lvup_point = growth.get("lvupPointSource")
    if not _is_number(lvup_point) or float(lvup_point) <= 0.0 or not is_finite(float(lvup_point)):
        errors.append("%s growth.lvupPointSource必须是有限正数." % label)
    for key in ["baseVital", "baseStr", "baseTough", "baseDex"]:
        if not _require_integer(growth, key, "%s growth" % label, errors):
            return
    if value is Dictionary and _growth_can_calculate(growth):
        var expected := MakePetPanelReference.calculate(growth)
        if not MakePetPanelReference.equals(pet.get("panelReference"), expected):
            errors.append("%s panelReference与GDScript实时计算结果不一致." % label)

func _validate_skill_slots(value, skill_ids, label: String, errors: Array[String]) -> void:
    if value is not Array or (value as Array).size() != 7:
        errors.append("%s skill必须完整包含7个槽位." % label)
        return
    var has_skill := false
    for raw_skill_id in value:
        if raw_skill_id is not int:
            errors.append("%s skill槽位必须是整数." % label)
            continue
        var skill_id := int(raw_skill_id)
        if skill_id == 0:
            continue
        has_skill = true
        if skill_id < 8000001 or skill_id > 8999999:
            errors.append("%s skill ID超出范围:%d." % [label, skill_id])
        elif skill_ids is Dictionary and not (skill_ids as Dictionary).has(skill_id):
            errors.append("%s 引用了技能.yaml中不存在的技能:%d." % [label, skill_id])
    if not has_skill:
        errors.append("%s skill至少需要一个非0技能." % label)

func _validate_sprite(
    sprite: Dictionary,
    frame_table,
    require_frame_table: bool,
    errors: Array[String]
) -> void:
    var sprite_id := int(sprite.get("id", 0))
    var label := "sprite:%d" % sprite_id
    var optional_keys := SPRITE_OPTIONAL_KEYS.duplicate()
    optional_keys.append_array(DIRECTIONS)
    _validate_keys(sprite, SPRITE_REQUIRED_KEYS, optional_keys, label, errors)
    _validate_test_status(sprite, label, errors)
    if sprite_id <= 0:
        errors.append("%s id必须大于0." % label)
    _validate_fps(sprite.get("framesPerSecondByAction"), label, errors)
    var action_sound_frames := _validate_increasing_positive_array(
        sprite.get("attackActionSoundFrameNumberList"), true,
        "%s attackActionSoundFrameNumberList" % label, errors
    )
    var action_sound_ids := _validate_sound_ids(
        sprite.get("attackActionSoundIdList"), ACTION_SOUND_IDS, true,
        "%s attackActionSoundIdList" % label, errors
    )
    var impact_frames := _validate_increasing_positive_array(
        sprite.get("attackImpactFrameNumberList"), false,
        "%s attackImpactFrameNumberList" % label, errors
    )
    var impact_sound_ids := _validate_sound_ids(
        sprite.get("attackImpactSoundIdList"), IMPACT_SOUND_IDS, false,
        "%s attackImpactSoundIdList" % label, errors
    )
    if action_sound_frames.size() != action_sound_ids.size():
        errors.append("%s 攻击动作声音帧和声音ID数量不一致." % label)
    if impact_frames.size() != impact_sound_ids.size():
        errors.append("%s 攻击命中帧和声音ID数量不一致." % label)

    if sprite.has("walkActionSoundFrameNumberList") != sprite.has("walkActionSoundIdList"):
        errors.append("%s Walk音效帧和ID必须成对配置." % label)
    var walk_frames := _validate_increasing_positive_array(
        sprite.get("walkActionSoundFrameNumberList", []), true,
        "%s walkActionSoundFrameNumberList" % label, errors
    )
    var walk_ids := _validate_sound_ids(
        sprite.get("walkActionSoundIdList", []), WALK_ACTION_SOUND_IDS, true,
        "%s walkActionSoundIdList" % label, errors
    )
    if walk_frames.size() != walk_ids.size():
        errors.append("%s Walk音效帧和ID数量不一致." % label)

    var shortest_attack_count := MAX_INT32
    var shortest_walk_count := MAX_INT32
    for direction in DIRECTIONS:
        var direction_value = sprite.get(direction)
        if direction_value is not Dictionary:
            errors.append("%s 缺少方向对象:%s." % [label, direction])
            continue
        var direction_data := direction_value as Dictionary
        _validate_keys(direction_data, ACTIONS, [], "%s %s" % [label, direction], errors)
        for action in ACTIONS:
            var frame_ids := _validate_frame_ids(
                direction_data.get(action), frame_table, require_frame_table,
                "%s %s.%s" % [label, direction, action], errors
            )
            if action == "attack" and not frame_ids.is_empty():
                shortest_attack_count = mini(shortest_attack_count, frame_ids.size())
            elif action == "walk" and not frame_ids.is_empty():
                shortest_walk_count = mini(shortest_walk_count, frame_ids.size())
    if shortest_attack_count != MAX_INT32:
        for frame_number in action_sound_frames:
            if frame_number > shortest_attack_count:
                errors.append("%s 攻击动作声音帧%d超过最短方向攻击帧数%d." % [label, frame_number, shortest_attack_count])
        for frame_number in impact_frames:
            if frame_number > shortest_attack_count:
                errors.append("%s 攻击命中帧%d超过最短方向攻击帧数%d." % [label, frame_number, shortest_attack_count])
    if shortest_walk_count != MAX_INT32:
        for frame_number in walk_frames:
            if frame_number > shortest_walk_count:
                errors.append("%s Walk音效帧%d超过最短方向帧数%d." % [label, frame_number, shortest_walk_count])
    if require_frame_table and frame_table == null:
        errors.append("%s 缺少对应PNG或tpsheet宠物资源." % label)

func _validate_fps(value, label: String, errors: Array[String]) -> void:
    if value is not Dictionary:
        errors.append("%s framesPerSecondByAction必须是对象." % label)
        return
    var fps_data := value as Dictionary
    _validate_keys(fps_data, ACTIONS, [], "%s framesPerSecondByAction" % label, errors)
    for action in ACTIONS:
        var fps = fps_data.get(action)
        if not _is_number(fps) or not is_finite(float(fps)) or float(fps) <= 0.0:
            errors.append("%s framesPerSecondByAction.%s必须是有限正数." % [label, action])

func _validate_frame_ids(
    value,
    frame_table,
    require_frame_table: bool,
    label: String,
    errors: Array[String]
) -> Array[int]:
    var result: Array[int] = []
    if value is not Array or (value as Array).is_empty():
        errors.append("%s必须是非空帧ID数组." % label)
        return result
    for raw_frame_id in value:
        if raw_frame_id is not int or int(raw_frame_id) <= 0:
            errors.append("%s包含非法帧ID:%s." % [label, str(raw_frame_id)])
            continue
        var frame_id := int(raw_frame_id)
        result.append(frame_id)
        if require_frame_table and frame_table != null:
            var frame_by_id = frame_table.get("frame_by_id")
            if frame_by_id is Dictionary and not (frame_by_id as Dictionary).has(frame_id):
                errors.append("%s引用了tpsheet中不存在的帧:%d." % [label, frame_id])
    return result

func _validate_increasing_positive_array(
    value,
    allow_empty: bool,
    label: String,
    errors: Array[String]
) -> Array[int]:
    var result: Array[int] = []
    if value is not Array:
        errors.append("%s必须是数组." % label)
        return result
    if not allow_empty and (value as Array).is_empty():
        errors.append("%s不能为空." % label)
    var previous := 0
    for raw_number in value:
        if raw_number is not int or int(raw_number) <= previous:
            errors.append("%s必须是严格递增的正整数数组." % label)
            return result
        previous = int(raw_number)
        result.append(previous)
    return result

func _validate_sound_ids(
    value,
    supported_ids: Array,
    allow_empty: bool,
    label: String,
    errors: Array[String]
) -> Array[int]:
    var result: Array[int] = []
    if value is not Array:
        errors.append("%s必须是数组." % label)
        return result
    if not allow_empty and (value as Array).is_empty():
        errors.append("%s不能为空." % label)
    for raw_sound_id in value:
        if raw_sound_id is not int or int(raw_sound_id) not in supported_ids:
            errors.append("%s包含未支持的音效ID:%s." % [label, str(raw_sound_id)])
            continue
        result.append(int(raw_sound_id))
    return result

func _validate_test_status(entry: Dictionary, label: String, errors: Array[String]) -> void:
    for legacy_key in ["tested", "isTest", "is_test"]:
        if entry.has(legacy_key):
            errors.append("%s 禁止继续使用已移除的%s字段." % [label, legacy_key])
    if not entry.has("testStatus"):
        return
    if (
        entry["testStatus"] is not int
        or int(entry["testStatus"]) < MakePetEditorDocument.TEST_STATUS_UNTESTED
        or int(entry["testStatus"]) > MakePetEditorDocument.TEST_STATUS_FAILED
    ):
        errors.append("%s testStatus必须是[0,2]范围内的整数." % label)

func _validate_keys(
    data: Dictionary,
    required_keys: Array,
    optional_keys: Array,
    label: String,
    errors: Array[String]
) -> void:
    for key in required_keys:
        if not data.has(key):
            errors.append("%s 缺少字段:%s." % [label, key])
    var allowed := required_keys.duplicate()
    allowed.append_array(optional_keys)
    for raw_key in data.keys():
        if str(raw_key) not in allowed:
            errors.append("%s 包含未知字段:%s." % [label, str(raw_key)])

func _require_non_empty_string(
    data: Dictionary,
    key: String,
    label: String,
    errors: Array[String]
) -> bool:
    if not data.has(key) or data[key] is not String or str(data[key]).strip_edges().is_empty():
        errors.append("%s %s必须是非空字符串." % [label, key])
        return false
    return true

func _require_integer(
    data: Dictionary,
    key: String,
    label: String,
    errors: Array[String]
) -> bool:
    if not data.has(key) or data[key] is not int:
        errors.append("%s %s必须是整数." % [label, key])
        return false
    return true

func _require_positive_integer(
    data: Dictionary,
    key: String,
    label: String,
    errors: Array[String]
) -> bool:
    if not _require_integer(data, key, label, errors):
        return false
    if int(data[key]) <= 0:
        errors.append("%s %s必须大于0." % [label, key])
        return false
    return true

func _growth_can_calculate(growth: Dictionary) -> bool:
    for key in ["initNum", "baseVital", "baseStr", "baseTough", "baseDex"]:
        if not growth.has(key) or not _is_number(growth[key]):
            return false
    return true

func _is_number(value) -> bool:
    return value is int or value is float
