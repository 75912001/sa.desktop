@tool
class_name MakePetEditorDocument
extends RefCounted

const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")

signal data_changed(document_kind: int, entry_id: int)
signal history_changed

const DEFAULT_PET_PATH := "res://../server/config/pet.yaml"
const DEFAULT_SPRITE_PATH := "res://../server/config/pet.sprite.yaml"
const MAX_HISTORY_SIZE := 200
const TEST_STATUS_UNTESTED := 0
const TEST_STATUS_PASSED := 1
const TEST_STATUS_FAILED := 2
const TEST_STATUS_LABELS := ["未测试", "通过", "未通过"]
const SPRITE_DIRECTIONS := [
    "down", "downleft", "left", "upleft", "up", "upright", "right", "downright",
]
const IMPACT_SOUND_IDS := OriginalAudioCatalog.PET_ATTACK_IMPACT_SOUND_IDS

var pet_yaml := MakePetLosslessYamlDocument.new()
var sprite_yaml := MakePetLosslessYamlDocument.new()
var last_error := ""

var _undo_stack: Array[Dictionary] = []
var _redo_stack: Array[Dictionary] = []

func load_default_files() -> Error:
    return load_files(
        ProjectSettings.globalize_path(DEFAULT_PET_PATH),
        ProjectSettings.globalize_path(DEFAULT_SPRITE_PATH)
    )

func load_files(pet_path: String, sprite_path: String) -> Error:
    var load_error := pet_yaml.load_file(pet_path, MakePetLosslessYamlDocument.Kind.PET)
    if load_error != OK:
        return _fail(pet_yaml.last_error, load_error)
    load_error = sprite_yaml.load_file(
        sprite_path, MakePetLosslessYamlDocument.Kind.SPRITE
    )
    if load_error != OK:
        return _fail(sprite_yaml.last_error, load_error)
    clear_history()
    last_error = ""
    return OK

func is_dirty() -> bool:
    return pet_yaml.is_dirty() or sprite_yaml.is_dirty()

func has_external_change() -> bool:
    return pet_yaml.has_external_change() or sprite_yaml.has_external_change()

func get_pet_entries() -> Dictionary:
    return pet_yaml.collect_entries(pet_yaml.data)

func get_sprite_entries() -> Dictionary:
    return sprite_yaml.collect_entries(sprite_yaml.data)

func get_pet(pet_id: int) -> Dictionary:
    return pet_yaml.get_entry(pet_id)

func get_sprite(sprite_id: int) -> Dictionary:
    return sprite_yaml.get_entry(sprite_id)

func apply_pet_edit(
    pet_id: int,
    path: Array[String],
    value,
    action_name := "编辑宠物"
) -> Error:
    if path.is_empty() or path[0] in ["id", "panelReference", "testStatus"]:
        return _fail("该宠物字段只读或必须使用专用操作: %s" % "/".join(path), ERR_UNAUTHORIZED)
    var entry := get_pet(pet_id)
    if entry.is_empty():
        return _fail("宠物不存在: %d" % pet_id, ERR_DOES_NOT_EXIST)
    if not _has_path(entry, path):
        return _fail("编辑器只允许修改已有字段: %s" % "/".join(path), ERR_DOES_NOT_EXIST)
    var before := entry.duplicate(true)
    _set_path(entry, path, value)
    if path[0] == "growth":
        var growth = entry.get("growth")
        if growth is Dictionary:
            entry["panelReference"] = MakePetPanelReference.calculate(growth)
    entry.erase("testStatus")
    return _record_edit(
        MakePetLosslessYamlDocument.Kind.PET,
        pet_id,
        before,
        entry.duplicate(true),
        action_name
    )

func apply_sprite_edit(
    sprite_id: int,
    path: Array[String],
    value,
    action_name := "编辑宠物精灵"
) -> Error:
    if path.is_empty() or path[0] in ["id", "testStatus"]:
        return _fail("该精灵字段只读或必须使用专用操作: %s" % "/".join(path), ERR_UNAUTHORIZED)
    var entry := get_sprite(sprite_id)
    if entry.is_empty():
        return _fail("宠物精灵不存在: %d" % sprite_id, ERR_DOES_NOT_EXIST)
    if not _has_path(entry, path):
        return _fail("编辑器只允许修改已有字段: %s" % "/".join(path), ERR_DOES_NOT_EXIST)
    var before := entry.duplicate(true)
    _set_path(entry, path, value)
    entry.erase("testStatus")
    return _record_edit(
        MakePetLosslessYamlDocument.Kind.SPRITE,
        sprite_id,
        before,
        entry.duplicate(true),
        action_name
    )

func set_attack_action_sound(sprite_id: int, frame_number: int, sound_id: int) -> Error:
    if sound_id <= 0:
        return _fail("攻击动作音效ID必须大于0: %d" % sound_id, ERR_INVALID_PARAMETER)
    return _apply_action_sound_edit(sprite_id, frame_number, sound_id, false)

func remove_attack_action_sound(sprite_id: int, frame_number: int) -> Error:
    return _apply_action_sound_edit(sprite_id, frame_number, 0, true)

func set_walk_action_sound(sprite_id: int, frame_number: int, sound_id: int) -> Error:
    if sound_id not in OriginalAudioCatalog.PET_WALK_ACTION_SOUND_IDS:
        return _fail("不支持的Walk动作音效ID: %d" % sound_id, ERR_INVALID_PARAMETER)
    return _apply_action_sound_edit(sprite_id, frame_number, sound_id, false, "walk")

func remove_walk_action_sound(sprite_id: int, frame_number: int) -> Error:
    return _apply_action_sound_edit(sprite_id, frame_number, 0, true, "walk")

func set_attack_impact_sound(sprite_id: int, frame_number: int, sound_id: int) -> Error:
    if sound_id not in IMPACT_SOUND_IDS:
        return _fail("不支持的攻击命中音效ID: %d" % sound_id, ERR_INVALID_PARAMETER)
    return _apply_attack_impact_sound_edit(sprite_id, frame_number, sound_id, false)

func remove_attack_impact_sound(sprite_id: int, frame_number: int) -> Error:
    return _apply_attack_impact_sound_edit(sprite_id, frame_number, 0, true)

func set_test_status(document_kind: int, entry_id: int, test_status: int) -> Error:
    if test_status < TEST_STATUS_UNTESTED or test_status > TEST_STATUS_FAILED:
        return _fail("测试状态必须在[0,2]: %d" % test_status, ERR_INVALID_PARAMETER)
    var entry := get_pet(entry_id) if document_kind == MakePetLosslessYamlDocument.Kind.PET else get_sprite(entry_id)
    if entry.is_empty():
        return _fail("待标记条目不存在: %d" % entry_id, ERR_DOES_NOT_EXIST)
    var before := entry.duplicate(true)
    if test_status == TEST_STATUS_UNTESTED:
        # 状态0不落盘, 缺省即表示尚未测试.
        entry.erase("testStatus")
    else:
        entry["testStatus"] = test_status
    return _record_edit(
        document_kind,
        entry_id,
        before,
        entry.duplicate(true),
        "测试状态: %s" % TEST_STATUS_LABELS[test_status]
    )

static func test_status_of(entry: Dictionary) -> int:
    var value = entry.get("testStatus", TEST_STATUS_UNTESTED)
    if value is not int:
        return TEST_STATUS_UNTESTED
    return clampi(int(value), TEST_STATUS_UNTESTED, TEST_STATUS_FAILED)

func can_undo() -> bool:
    return not _undo_stack.is_empty()

func can_redo() -> bool:
    return not _redo_stack.is_empty()

func get_undo_name() -> String:
    return "" if _undo_stack.is_empty() else str(_undo_stack[-1]["name"])

func get_redo_name() -> String:
    return "" if _redo_stack.is_empty() else str(_redo_stack[-1]["name"])

func undo() -> bool:
    if _undo_stack.is_empty():
        return false
    var action := _undo_stack.pop_back()
    if not _restore_action_snapshot(action, "before"):
        _undo_stack.append(action)
        return false
    _redo_stack.append(action)
    history_changed.emit()
    return true

func redo() -> bool:
    if _redo_stack.is_empty():
        return false
    var action := _redo_stack.pop_back()
    if not _restore_action_snapshot(action, "after"):
        _redo_stack.append(action)
        return false
    _undo_stack.append(action)
    history_changed.emit()
    return true

func clear_history() -> void:
    _undo_stack.clear()
    _redo_stack.clear()
    history_changed.emit()

func accept_saved(pet_text: String, sprite_text: String) -> Error:
    var accept_error := pet_yaml.accept_saved(pet_text)
    if accept_error != OK:
        return _fail(pet_yaml.last_error, accept_error)
    accept_error = sprite_yaml.accept_saved(sprite_text)
    if accept_error != OK:
        return _fail(sprite_yaml.last_error, accept_error)
    clear_history()
    last_error = ""
    return OK

func _apply_action_sound_edit(
    sprite_id: int,
    frame_number: int,
    sound_id: int,
    remove_sound: bool,
    action: String = "attack"
) -> Error:
    if frame_number <= 0:
        return _fail("%s动作音效帧必须大于0: %d" % [action, frame_number], ERR_INVALID_PARAMETER)
    var entry := get_sprite(sprite_id)
    if entry.is_empty():
        return _fail("宠物精灵不存在: %d" % sprite_id, ERR_DOES_NOT_EXIST)
    var shortest_frame_count := _shortest_action_frame_count(entry, action)
    if shortest_frame_count <= 0:
        return _fail(
            "宠物精灵缺少可编辑的八方向%s帧: %d" % [action, sprite_id],
            ERR_INVALID_DATA
        )
    if frame_number > shortest_frame_count:
        return _fail(
            "%s动作音效帧%d超过最短方向帧数%d." % [
                action, frame_number, shortest_frame_count,
            ],
            ERR_INVALID_PARAMETER
        )
    var pair_result := _sound_event_arrays(
        entry,
        action + "ActionSoundFrameNumberList",
        action + "ActionSoundIdList",
        action + "动作音效",
        action == "walk"
    )
    if pair_result.has("error"):
        return _fail(str(pair_result["error"]), ERR_INVALID_DATA)
    var frame_numbers := (pair_result["frame_numbers"] as Array).duplicate()
    var sound_ids := (pair_result["sound_ids"] as Array).duplicate()
    var event_index := frame_numbers.find(frame_number)
    if remove_sound:
        if event_index < 0:
            return _fail(
                "%s第%d帧没有动作音效." % [action, frame_number],
                ERR_DOES_NOT_EXIST
            )
        frame_numbers.remove_at(event_index)
        sound_ids.remove_at(event_index)
    elif event_index >= 0:
        sound_ids[event_index] = sound_id
    else:
        var insert_index := 0
        while (
            insert_index < frame_numbers.size()
            and int(frame_numbers[insert_index]) < frame_number
        ):
            insert_index += 1
        frame_numbers.insert(insert_index, frame_number)
        sound_ids.insert(insert_index, sound_id)

    # 两个数组按同一索引描述一个声音事件, 必须在同一个历史动作中一起提交,
    # 避免刷新、撤销或保存观察到数量不一致的中间状态.
    var before := entry.duplicate(true)
    entry[action + "ActionSoundFrameNumberList"] = frame_numbers
    entry[action + "ActionSoundIdList"] = sound_ids
    entry.erase("testStatus")
    return _record_edit(
        MakePetLosslessYamlDocument.Kind.SPRITE,
        sprite_id,
        before,
        entry.duplicate(true),
        ("移除%s动作音效" if remove_sound else "设置%s动作音效") % action
    )

func _apply_attack_impact_sound_edit(
    sprite_id: int,
    frame_number: int,
    sound_id: int,
    remove_sound: bool
) -> Error:
    if frame_number <= 0:
        return _fail("攻击命中帧必须大于0: %d" % frame_number, ERR_INVALID_PARAMETER)
    var entry := get_sprite(sprite_id)
    if entry.is_empty():
        return _fail("宠物精灵不存在: %d" % sprite_id, ERR_DOES_NOT_EXIST)
    var shortest_attack_frame_count := _shortest_action_frame_count(entry)
    if shortest_attack_frame_count <= 0:
        return _fail(
            "宠物精灵缺少可编辑的八方向攻击帧: %d" % sprite_id,
            ERR_INVALID_DATA
        )
    if frame_number > shortest_attack_frame_count:
        return _fail(
            "攻击命中帧%d超过最短方向攻击帧数%d." % [
                frame_number, shortest_attack_frame_count,
            ],
            ERR_INVALID_PARAMETER
        )
    var pair_result := _sound_event_arrays(
        entry,
        "attackImpactFrameNumberList",
        "attackImpactSoundIdList",
        "攻击命中音效"
    )
    if pair_result.has("error"):
        return _fail(str(pair_result["error"]), ERR_INVALID_DATA)
    var frame_numbers := (pair_result["frame_numbers"] as Array).duplicate()
    var sound_ids := (pair_result["sound_ids"] as Array).duplicate()
    var event_index := frame_numbers.find(frame_number)
    if remove_sound:
        if event_index < 0:
            return _fail(
                "攻击第%d帧没有命中事件." % frame_number,
                ERR_DOES_NOT_EXIST
            )
        if frame_numbers.size() <= 1:
            return _fail("每个宠物精灵至少保留一个攻击命中事件.", ERR_UNAUTHORIZED)
        frame_numbers.remove_at(event_index)
        sound_ids.remove_at(event_index)
    elif event_index >= 0:
        sound_ids[event_index] = sound_id
    else:
        var insert_index := 0
        while (
            insert_index < frame_numbers.size()
            and int(frame_numbers[insert_index]) < frame_number
        ):
            insert_index += 1
        frame_numbers.insert(insert_index, frame_number)
        sound_ids.insert(insert_index, sound_id)

    # 命中帧同时驱动受击表现、伤害时序和命中音效. 两个数组必须作为一个
    # 历史动作一起提交, 移除时也必须保留配置要求的最后一个命中事件.
    var before := entry.duplicate(true)
    entry["attackImpactFrameNumberList"] = frame_numbers
    entry["attackImpactSoundIdList"] = sound_ids
    entry.erase("testStatus")
    return _record_edit(
        MakePetLosslessYamlDocument.Kind.SPRITE,
        sprite_id,
        before,
        entry.duplicate(true),
        "移除攻击命中事件" if remove_sound else "设置攻击命中事件"
    )

func _shortest_action_frame_count(entry: Dictionary, action: String = "attack") -> int:
    var shortest_frame_count := 2147483647
    for direction in SPRITE_DIRECTIONS:
        var direction_data = entry.get(direction)
        if direction_data is not Dictionary:
            return 0
        var frames = (direction_data as Dictionary).get(action)
        if frames is not Array or (frames as Array).is_empty():
            return 0
        shortest_frame_count = mini(
            shortest_frame_count,
            (frames as Array).size()
        )
    return shortest_frame_count

func _sound_event_arrays(
    entry: Dictionary,
    frame_number_key: String,
    sound_id_key: String,
    event_label: String,
    allow_missing: bool = false
) -> Dictionary:
    if allow_missing and not entry.has(frame_number_key) and not entry.has(sound_id_key):
        return {"frame_numbers": [], "sound_ids": []}
    var raw_frame_numbers = entry.get(frame_number_key)
    var raw_sound_ids = entry.get(sound_id_key)
    if raw_frame_numbers is not Array or raw_sound_ids is not Array:
        return {"error": "%s帧和音效ID必须是数组." % event_label}
    var frame_numbers := raw_frame_numbers as Array
    var sound_ids := raw_sound_ids as Array
    if frame_numbers.size() != sound_ids.size():
        return {"error": "%s帧和音效ID数量不一致." % event_label}
    var previous_frame_number := 0
    for index in range(frame_numbers.size()):
        var raw_frame_number = frame_numbers[index]
        var raw_sound_id = sound_ids[index]
        if raw_frame_number is not int or int(raw_frame_number) <= previous_frame_number:
            return {"error": "%s帧必须是严格递增的正整数数组." % event_label}
        if raw_sound_id is not int or int(raw_sound_id) <= 0:
            return {"error": "%sID必须是正整数数组." % event_label}
        previous_frame_number = int(raw_frame_number)
    return {"frame_numbers": frame_numbers, "sound_ids": sound_ids}

func _record_edit(
    document_kind: int,
    entry_id: int,
    before: Dictionary,
    after: Dictionary,
    action_name: String
) -> Error:
    if before == after:
        return OK
    _undo_stack.append({
        "kind": document_kind,
        "id": entry_id,
        "before": before,
        "after": after,
        "name": action_name,
    })
    if _undo_stack.size() > MAX_HISTORY_SIZE:
        _undo_stack.pop_front()
    _redo_stack.clear()
    data_changed.emit(document_kind, entry_id)
    history_changed.emit()
    last_error = ""
    return OK

func _restore_action_snapshot(action: Dictionary, snapshot_key: String) -> bool:
    var document_kind := int(action["kind"])
    var entry_id := int(action["id"])
    var entry := get_pet(entry_id) if document_kind == MakePetLosslessYamlDocument.Kind.PET else get_sprite(entry_id)
    if entry.is_empty():
        last_error = "撤销或重做时找不到条目: %d" % entry_id
        return false
    entry.clear()
    entry.merge((action[snapshot_key] as Dictionary).duplicate(true))
    data_changed.emit(document_kind, entry_id)
    return true

func _has_path(root: Dictionary, path: Array[String]) -> bool:
    var current = root
    for key in path:
        if current is not Dictionary or not (current as Dictionary).has(key):
            return false
        current = (current as Dictionary)[key]
    return true

func _set_path(root: Dictionary, path: Array[String], value) -> void:
    var current := root
    for index in range(path.size() - 1):
        current = current[path[index]] as Dictionary
    current[path[-1]] = value

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
