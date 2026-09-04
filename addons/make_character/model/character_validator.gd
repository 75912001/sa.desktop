@tool
class_name MakeCharacterValidator
extends RefCounted

const DIRECTIONS := [
    "down", "downleft", "left", "upleft", "up", "upright", "right", "downright",
]
const ACTIONS := [
    "attack", "wave", "faint", "hurt", "defense", "sad", "angry",
    "sit", "stand", "throw", "nod", "walk", "happy",
]
const WEAPONS := ["unarmed", "axe", "stick", "spear", "bow"]
const CHARACTER_REQUIRED_KEYS := [
    "id", "name", "isRole", "description", "color", "sprite", "mounts",
]
const CHARACTER_OPTIONAL_KEYS := ["testStatus"]
const SPRITE_REQUIRED_KEYS := [
    "id",
    "framesPerSecondByAction",
    "attackImpactFrameNumberList",
    "attackImpactSoundIdList",
    "attackActionSoundFrameNumberList",
    "attackActionSoundIdList",
    "throwReleaseFrameNumber",
    "throwActionSoundFrameNumberList",
    "throwActionSoundIdList",
    "attackImpactFrameNumberListRaw",
    "attackImpactSoundIdListRaw",
    "attackActionSoundFrameNumberListRaw",
    "attackActionSoundIdListRaw",
]
const SPRITE_OPTIONAL_KEYS := ["testStatus"]
const ATTACK_ACTION_SOUND_IDS := [1, 2, 3, 9, 10, 60, 62, 63, 64, 71, 114, 250, 251]
const ATTACK_IMPACT_SOUND_IDS := [250, 251, 252, 253, 254]
const ATTACK_IMPACT_SOUND_IDS_RAW := [250, 251, 252, 253, 254, 255]
const THROW_ACTION_SOUND_IDS := [4]

func validate(
    document: MakeCharacterEditorDocument,
    asset_catalog: MakeCharacterAssetCatalog
) -> Dictionary:
    var errors: Array[String] = []
    var warnings: Array[String] = []
    if document == null or asset_catalog == null:
        errors.append("角色编辑器缺少文档或资源目录.")
        return {"errors": errors, "warnings": warnings}
    var character_entries := document.get_character_entries()
    var sprite_entries := document.get_sprite_entries()
    if character_entries.has("error"):
        errors.append(str(character_entries["error"]))
        return {"errors": errors, "warnings": warnings}
    if sprite_entries.has("error"):
        errors.append(str(sprite_entries["error"]))
        return {"errors": errors, "warnings": warnings}
    var character_by_id := character_entries["entry_by_id"] as Dictionary
    var sprite_by_id := sprite_entries["entry_by_id"] as Dictionary
    var reference_index := MakeCharacterReferenceIndex.new()
    if reference_index.build(document, asset_catalog) != OK:
        errors.append(reference_index.last_error)
        return {"errors": errors, "warnings": warnings}

    var untested_character_count := 0
    var failed_character_count := 0
    for raw_character_id in character_entries["ordered_ids"]:
        var character_id := int(raw_character_id)
        var character := character_by_id[character_id] as Dictionary
        _validate_character(character, sprite_by_id, asset_catalog, errors)
        var status := MakeCharacterEditorDocument.test_status_of(character)
        if status == MakeCharacterEditorDocument.TEST_STATUS_UNTESTED:
            untested_character_count += 1
        elif status == MakeCharacterEditorDocument.TEST_STATUS_FAILED:
            failed_character_count += 1

    var untested_sprite_count := 0
    var failed_sprite_count := 0
    for raw_sprite_id in sprite_entries["ordered_ids"]:
        var sprite_id := int(raw_sprite_id)
        var sprite := sprite_by_id[sprite_id] as Dictionary
        _validate_sprite(sprite, errors)
        var status := MakeCharacterEditorDocument.test_status_of(sprite)
        if status == MakeCharacterEditorDocument.TEST_STATUS_UNTESTED:
            untested_sprite_count += 1
        elif status == MakeCharacterEditorDocument.TEST_STATUS_FAILED:
            failed_sprite_count += 1

    var checked_contexts: Dictionary = {}
    var orphan_sprite_ids: Array[int] = []
    for raw_sprite_id in sprite_entries["ordered_ids"]:
        var sprite_id := int(raw_sprite_id)
        var contexts := reference_index.get_sprite_contexts(sprite_id)
        if contexts.is_empty():
            orphan_sprite_ids.append(sprite_id)
            continue
        var sprite := sprite_by_id[sprite_id] as Dictionary
        for context in contexts:
            var frame_table = context.get("frame_table") as AssetsConfig.FrameTable
            if frame_table == null:
                continue
            var context_key := "%d:%d" % [sprite_id, frame_table.get_instance_id()]
            if checked_contexts.has(context_key):
                continue
            checked_contexts[context_key] = true
            _validate_context_frames(sprite, frame_table, str(context["label"]), errors)

    if untested_character_count > 0:
        warnings.append("有%d个角色的测试状态为未测试." % untested_character_count)
    if untested_sprite_count > 0:
        warnings.append("有%d个角色精灵的测试状态为未测试." % untested_sprite_count)
    if failed_character_count > 0:
        warnings.append("有%d个角色标记为测试未通过." % failed_character_count)
    if failed_sprite_count > 0:
        warnings.append("有%d个角色精灵标记为测试未通过." % failed_sprite_count)
    if not orphan_sprite_ids.is_empty():
        warnings.append("有%d个未被角色引用的精灵: %s" % [
            orphan_sprite_ids.size(),
            ",".join(orphan_sprite_ids.map(func(value): return str(value))),
        ])
    return {"errors": errors, "warnings": warnings}

static func sprite_is_compatible(
    sprite: Dictionary,
    frame_table: AssetsConfig.FrameTable
) -> bool:
    if sprite.is_empty() or frame_table == null:
        return false
    for direction in DIRECTIONS:
        var raw_direction = sprite.get(direction)
        if raw_direction is not Dictionary:
            return false
        for action in ACTIONS:
            var raw_frames = (raw_direction as Dictionary).get(action)
            if raw_frames is not Array or (raw_frames as Array).is_empty():
                return false
            for raw_frame_id in raw_frames:
                if raw_frame_id is not int \
                    or not frame_table.frame_by_id.has(int(raw_frame_id)):
                    return false
    return true

static func compatible_sprite_ids(
    sprite_entries: Dictionary,
    frame_table: AssetsConfig.FrameTable
) -> Array[int]:
    var result: Array[int] = []
    if frame_table == null or sprite_entries.has("error"):
        return result
    var by_id := sprite_entries["entry_by_id"] as Dictionary
    for raw_sprite_id in sprite_entries["ordered_ids"]:
        var sprite_id := int(raw_sprite_id)
        if sprite_is_compatible(by_id[sprite_id] as Dictionary, frame_table):
            result.append(sprite_id)
    return result

func _validate_character(
    character: Dictionary,
    sprite_by_id: Dictionary,
    asset_catalog: MakeCharacterAssetCatalog,
    errors: Array[String]
) -> void:
    var character_id := int(character.get("id", 0))
    var label := "character:%d" % character_id
    _validate_keys(
        character, CHARACTER_REQUIRED_KEYS, CHARACTER_OPTIONAL_KEYS, label, errors
    )
    if character_id < 1000000 or character_id > 1999999:
        errors.append("%s id超出角色资源范围." % label)
    _validate_test_status(character, label, errors)
    _require_non_empty_string(character, "name", label, errors)
    if character.get("isRole") is not bool:
        errors.append("%s isRole必须是布尔值." % label)
    _require_non_empty_string(character, "description", label, errors)
    _require_non_empty_string(character, "color", label, errors)

    var frame_table := asset_catalog.get_character_frame_table(character_id)
    if frame_table == null:
        errors.append("%s 缺少角色本体PNG或tpsheet资源." % label)
    elif frame_table.resource_name != str(character.get("name", "")):
        errors.append("%s 角色资源名称与配置不一致: config=%s asset=%s." % [
            label, str(character.get("name", "")), frame_table.resource_name,
        ])

    var raw_sprite_refs = character.get("sprite")
    if raw_sprite_refs is not Dictionary:
        errors.append("%s sprite必须是对象." % label)
    else:
        var sprite_refs := raw_sprite_refs as Dictionary
        _validate_keys(sprite_refs, WEAPONS, [], "%s sprite" % label, errors)
        for weapon in WEAPONS:
            if not sprite_refs.has(weapon) or sprite_refs[weapon] is not int:
                errors.append("%s sprite.%s必须是整数." % [label, weapon])
                continue
            var sprite_id := int(sprite_refs[weapon])
            if sprite_id < 0:
                errors.append("%s sprite.%s不能小于0." % [label, weapon])
            elif not sprite_by_id.has(sprite_id):
                errors.append("%s sprite.%s引用不存在的精灵:%d." % [
                    label, weapon, sprite_id,
                ])

    var raw_mounts = character.get("mounts")
    if raw_mounts is not Array:
        errors.append("%s mounts必须是数组." % label)
        return
    if (raw_mounts as Array).size() != 12:
        errors.append("%s mounts必须固定包含12行, 当前为%d行." % [
            label, (raw_mounts as Array).size(),
        ])
    var pet_ids: Dictionary = {}
    for mount_index in range((raw_mounts as Array).size()):
        var raw_mount = (raw_mounts as Array)[mount_index]
        var mount_label := "%s mounts[%d]" % [label, mount_index]
        if raw_mount is not Dictionary:
            errors.append("%s必须是对象." % mount_label)
            continue
        var mount := raw_mount as Dictionary
        _validate_keys(mount, ["petId", "spriteId"], [], mount_label, errors)
        if mount.get("petId") is not int:
            errors.append("%s petId必须是整数." % mount_label)
            continue
        var pet_id := int(mount["petId"])
        if pet_id < 4000000 or pet_id > 4999999:
            errors.append("%s petId超出宠物资源范围:%d." % [mount_label, pet_id])
        if pet_ids.has(pet_id):
            errors.append("%s petId重复:%d." % [label, pet_id])
        pet_ids[pet_id] = true
        var mount_table := asset_catalog.get_mount_frame_table(
            character_id, str(character.get("name", "")), pet_id
        )
        if mount_table == null:
            errors.append("%s 缺少唯一匹配的骑宠PNG或tpsheet资源." % mount_label)
        if mount.get("spriteId") is not int:
            errors.append("%s spriteId必须是整数." % mount_label)
            continue
        var sprite_id := int(mount["spriteId"])
        if sprite_id < 0:
            errors.append("%s spriteId不能小于0." % mount_label)
        elif not sprite_by_id.has(sprite_id):
            errors.append("%s 引用了不存在的精灵:%d." % [mount_label, sprite_id])

func _validate_sprite(sprite: Dictionary, errors: Array[String]) -> void:
    var sprite_id := int(sprite.get("id", -1))
    var label := "sprite:%d" % sprite_id
    var optional_keys := SPRITE_OPTIONAL_KEYS.duplicate()
    optional_keys.append_array(DIRECTIONS)
    _validate_keys(sprite, SPRITE_REQUIRED_KEYS, optional_keys, label, errors)
    if sprite_id < 0:
        errors.append("%s id不能小于0." % label)
    _validate_test_status(sprite, label, errors)
    _validate_fps(sprite.get("framesPerSecondByAction"), label, errors)

    var attack_action_frames := _validate_increasing_positive_array(
        sprite.get("attackActionSoundFrameNumberList"),
        true,
        "%s attackActionSoundFrameNumberList" % label,
        errors
    )
    var attack_action_ids := _validate_sound_ids(
        sprite.get("attackActionSoundIdList"),
        ATTACK_ACTION_SOUND_IDS,
        true,
        "%s attackActionSoundIdList" % label,
        errors
    )
    var impact_frames := _validate_increasing_positive_array(
        sprite.get("attackImpactFrameNumberList"),
        false,
        "%s attackImpactFrameNumberList" % label,
        errors
    )
    var impact_ids := _validate_sound_ids(
        sprite.get("attackImpactSoundIdList"),
        ATTACK_IMPACT_SOUND_IDS,
        true,
        "%s attackImpactSoundIdList" % label,
        errors
    )
    var throw_sound_frames := _validate_increasing_positive_array(
        sprite.get("throwActionSoundFrameNumberList"),
        true,
        "%s throwActionSoundFrameNumberList" % label,
        errors
    )
    var throw_sound_ids := _validate_sound_ids(
        sprite.get("throwActionSoundIdList"),
        THROW_ACTION_SOUND_IDS,
        true,
        "%s throwActionSoundIdList" % label,
        errors
    )
    if attack_action_frames.size() != attack_action_ids.size():
        errors.append("%s 攻击动作声音帧和声音ID数量不一致." % label)
    if not impact_ids.is_empty() and impact_frames.size() != impact_ids.size():
        errors.append("%s 非空命中声音ID必须与命中帧数量一致." % label)
    if throw_sound_frames.size() != throw_sound_ids.size():
        errors.append("%s Throw动作声音帧和声音ID数量不一致." % label)
    var throw_release := sprite.get("throwReleaseFrameNumber")
    if throw_release is not int or int(throw_release) < 0:
        errors.append("%s throwReleaseFrameNumber必须是非负整数." % label)

    var raw_attack_action_frames := _validate_increasing_positive_array(
        sprite.get("attackActionSoundFrameNumberListRaw"),
        true,
        "%s attackActionSoundFrameNumberListRaw" % label,
        errors
    )
    var raw_attack_action_ids := _validate_sound_ids(
        sprite.get("attackActionSoundIdListRaw"),
        ATTACK_ACTION_SOUND_IDS,
        true,
        "%s attackActionSoundIdListRaw" % label,
        errors
    )
    var raw_impact_frames := _validate_increasing_positive_array(
        sprite.get("attackImpactFrameNumberListRaw"),
        true,
        "%s attackImpactFrameNumberListRaw" % label,
        errors
    )
    var raw_impact_ids := _validate_sound_ids(
        sprite.get("attackImpactSoundIdListRaw"),
        ATTACK_IMPACT_SOUND_IDS_RAW,
        true,
        "%s attackImpactSoundIdListRaw" % label,
        errors
    )
    if raw_attack_action_frames.size() != raw_attack_action_ids.size():
        errors.append("%s Raw攻击动作声音帧和声音ID数量不一致." % label)
    if raw_impact_frames.size() != raw_impact_ids.size():
        errors.append("%s Raw命中帧和声音ID数量不一致." % label)

    var shortest_attack := 2147483647
    var shortest_throw := 2147483647
    for direction in DIRECTIONS:
        var raw_direction = sprite.get(direction)
        if raw_direction is not Dictionary:
            errors.append("%s 缺少方向对象:%s." % [label, direction])
            continue
        var direction_data := raw_direction as Dictionary
        var allowed_actions := ACTIONS.duplicate()
        for action in ACTIONS:
            allowed_actions.append("%sRaw" % action)
        _validate_keys(direction_data, ACTIONS, allowed_actions, "%s %s" % [label, direction], errors)
        for action in ACTIONS:
            var frame_ids := _validate_frame_ids(
                direction_data.get(action),
                "%s %s.%s" % [label, direction, action],
                errors
            )
            if action == "attack" and not frame_ids.is_empty():
                shortest_attack = mini(shortest_attack, frame_ids.size())
            elif action == "throw" and not frame_ids.is_empty():
                shortest_throw = mini(shortest_throw, frame_ids.size())
            var raw_key := "%sRaw" % action
            if not direction_data.has(raw_key):
                continue
            var raw_ids := _validate_frame_ids(
                direction_data[raw_key],
                "%s %s.%s" % [label, direction, raw_key],
                errors
            )
            if not raw_ids.is_empty() and raw_ids == frame_ids:
                errors.append("%s %s.%s与生效动作完全相同, 不应重复保留." % [
                    label, direction, raw_key,
                ])
    if shortest_attack != 2147483647:
        _validate_event_bounds(attack_action_frames, shortest_attack, "%s 攻击动作声音" % label, errors)
        _validate_event_bounds(impact_frames, shortest_attack, "%s 攻击命中" % label, errors)
    if shortest_throw != 2147483647:
        _validate_event_bounds(throw_sound_frames, shortest_throw, "%s Throw动作声音" % label, errors)
        if throw_release is int and int(throw_release) > shortest_throw:
            errors.append("%s Throw释放帧%d超过最短方向帧数%d." % [
                label, int(throw_release), shortest_throw,
            ])

func _validate_context_frames(
    sprite: Dictionary,
    frame_table: AssetsConfig.FrameTable,
    context_label: String,
    errors: Array[String]
) -> void:
    var sprite_id := int(sprite.get("id", -1))
    for direction in DIRECTIONS:
        var raw_direction = sprite.get(direction)
        if raw_direction is not Dictionary:
            continue
        for action in ACTIONS:
            var raw_frames = (raw_direction as Dictionary).get(action)
            if raw_frames is not Array:
                continue
            for raw_frame_id in raw_frames:
                if raw_frame_id is int \
                    and not frame_table.frame_by_id.has(int(raw_frame_id)):
                    errors.append("sprite:%d在%s的%s.%s引用图集中不存在的帧:%d." % [
                        sprite_id, context_label, direction, action, int(raw_frame_id),
                    ])

func _validate_fps(value, label: String, errors: Array[String]) -> void:
    if value is not Dictionary:
        errors.append("%s framesPerSecondByAction必须是对象." % label)
        return
    var fps_data := value as Dictionary
    _validate_keys(fps_data, ACTIONS, [], "%s framesPerSecondByAction" % label, errors)
    for action in ACTIONS:
        var fps = fps_data.get(action)
        if not _is_number(fps) or not is_finite(float(fps)) or float(fps) <= 0.0:
            errors.append("%s framesPerSecondByAction.%s必须是有限正数." % [
                label, action,
            ])

func _validate_frame_ids(value, label: String, errors: Array[String]) -> Array[int]:
    var result: Array[int] = []
    if value is not Array or (value as Array).is_empty():
        errors.append("%s必须是非空帧ID数组." % label)
        return result
    for raw_frame_id in value:
        if raw_frame_id is not int or int(raw_frame_id) <= 0:
            errors.append("%s包含非法帧ID:%s." % [label, str(raw_frame_id)])
            continue
        result.append(int(raw_frame_id))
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

func _validate_event_bounds(
    frame_numbers: Array[int],
    shortest_count: int,
    label: String,
    errors: Array[String]
) -> void:
    for frame_number in frame_numbers:
        if frame_number > shortest_count:
            errors.append("%s帧%d超过最短方向帧数%d." % [
                label, frame_number, shortest_count,
            ])

func _validate_test_status(entry: Dictionary, label: String, errors: Array[String]) -> void:
    for legacy_key in ["tested", "isTest", "is_test"]:
        if entry.has(legacy_key):
            errors.append("%s 禁止使用旧测试字段:%s." % [label, legacy_key])
    if not entry.has("testStatus"):
        return
    if entry["testStatus"] is not int \
        or int(entry["testStatus"]) < MakeCharacterEditorDocument.TEST_STATUS_UNTESTED \
        or int(entry["testStatus"]) > MakeCharacterEditorDocument.TEST_STATUS_FAILED:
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
    if not data.has(key) or data[key] is not String \
        or str(data[key]).strip_edges().is_empty():
        errors.append("%s %s必须是非空字符串." % [label, key])
        return false
    return true

func _is_number(value) -> bool:
    return value is int or value is float
