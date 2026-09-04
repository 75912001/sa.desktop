@tool
class_name MakeCharacterEditorDocument
extends RefCounted

signal data_changed(document_kind: int, entry_id: int)
signal history_changed

const DEFAULT_CHARACTER_PATH := "res://../server/config/character.yaml"
const DEFAULT_SPRITE_PATH := "res://../server/config/character.sprite.yaml"
const MAX_HISTORY_SIZE := 200
const TEST_STATUS_UNTESTED := 0
const TEST_STATUS_PASSED := 1
const TEST_STATUS_FAILED := 2
const TEST_STATUS_LABELS := ["未测试", "通过", "未通过"]
const CHARACTER_SCALAR_FIELDS := ["isRole", "description", "color"]
const WEAPON_KEYS := ["unarmed", "axe", "stick", "spear", "bow"]
const SPRITE_EVENT_FIELDS := [
    "attackImpactFrameNumberList",
    "attackImpactSoundIdList",
    "attackActionSoundFrameNumberList",
    "attackActionSoundIdList",
    "throwReleaseFrameNumber",
    "throwActionSoundFrameNumberList",
    "throwActionSoundIdList",
]
const ACTION_KEYS := [
    "attack", "wave", "faint", "hurt", "defense", "sad", "angry",
    "sit", "stand", "throw", "nod", "walk", "happy",
]
const DIRECTION_KEYS := [
    "down", "downleft", "left", "upleft", "up", "upright", "right", "downright",
]

var character_yaml := MakeCharacterLosslessYamlDocument.new()
var sprite_yaml := MakeCharacterLosslessYamlDocument.new()
var last_error := ""

var _undo_stack: Array[Dictionary] = []
var _redo_stack: Array[Dictionary] = []

func load_default_files() -> Error:
    return load_files(
        ProjectSettings.globalize_path(DEFAULT_CHARACTER_PATH),
        ProjectSettings.globalize_path(DEFAULT_SPRITE_PATH)
    )

func load_files(character_path: String, sprite_path: String) -> Error:
    if character_path.is_empty() or sprite_path.is_empty():
        return _fail("角色配置路径不能为空.", ERR_INVALID_PARAMETER)
    var load_error := character_yaml.load_file(
        character_path,
        MakeCharacterLosslessYamlDocument.Kind.CHARACTER
    )
    if load_error != OK:
        return _fail(character_yaml.last_error, load_error)
    load_error = sprite_yaml.load_file(
        sprite_path,
        MakeCharacterLosslessYamlDocument.Kind.SPRITE
    )
    if load_error != OK:
        return _fail(sprite_yaml.last_error, load_error)
    clear_history()
    last_error = ""
    return OK

func is_dirty() -> bool:
    return character_yaml.is_dirty() or sprite_yaml.is_dirty()

func has_external_change() -> bool:
    return character_yaml.has_external_change() or sprite_yaml.has_external_change()

func get_character_entries() -> Dictionary:
    return character_yaml.collect_entries(character_yaml.data)

func get_sprite_entries() -> Dictionary:
    return sprite_yaml.collect_entries(sprite_yaml.data)

func get_character(character_id: int) -> Dictionary:
    return character_yaml.get_entry(character_id)

func get_sprite(sprite_id: int) -> Dictionary:
    return sprite_yaml.get_entry(sprite_id)

func apply_character_edit(
    character_id: int,
    path: Array,
    value,
    action_name := "编辑角色"
) -> Error:
    if not _is_editable_character_path(path):
        return _fail(
            "该角色字段只读或必须使用专用操作: %s" % _path_text(path),
            ERR_UNAUTHORIZED
        )
    var entry := get_character(character_id)
    if entry.is_empty():
        return _fail("角色不存在: %d" % character_id, ERR_DOES_NOT_EXIST)
    if not _has_path(entry, path):
        return _fail(
            "编辑器只允许修改已有字段: %s" % _path_text(path),
            ERR_DOES_NOT_EXIST
        )
    var original_value = _get_path(entry, path)
    if not _value_matches_type(original_value, value):
        return _fail(
            "字段类型不匹配: %s" % _path_text(path),
            ERR_INVALID_PARAMETER
        )
    if original_value == value:
        return OK
    var before := entry.duplicate(true)
    _set_path(entry, path, value)
    entry.erase("testStatus")
    return _record_edit(
        MakeCharacterLosslessYamlDocument.Kind.CHARACTER,
        character_id,
        before,
        entry.duplicate(true),
        action_name
    )

func apply_sprite_edit(
    sprite_id: int,
    path: Array,
    value,
    action_name := "编辑角色精灵"
) -> Error:
    if not _is_editable_sprite_path(path) or _is_raw_path(path):
        return _fail(
            "该精灵字段只读或必须使用专用操作: %s" % _path_text(path),
            ERR_UNAUTHORIZED
        )
    var entry := get_sprite(sprite_id)
    if entry.is_empty():
        return _fail("角色精灵不存在: %d" % sprite_id, ERR_DOES_NOT_EXIST)
    if not _has_path(entry, path):
        return _fail(
            "编辑器只允许修改已有字段: %s" % _path_text(path),
            ERR_DOES_NOT_EXIST
        )
    var original_value = _get_path(entry, path)
    if not _value_matches_type(original_value, value):
        return _fail(
            "字段类型不匹配: %s" % _path_text(path),
            ERR_INVALID_PARAMETER
        )
    if original_value == value:
        return OK
    var before := entry.duplicate(true)
    _set_path(entry, path, value)
    entry.erase("testStatus")
    return _record_edit(
        MakeCharacterLosslessYamlDocument.Kind.SPRITE,
        sprite_id,
        before,
        entry.duplicate(true),
        action_name
    )

func set_test_status(document_kind: int, entry_id: int, test_status: int) -> Error:
    if document_kind not in [
        MakeCharacterLosslessYamlDocument.Kind.CHARACTER,
        MakeCharacterLosslessYamlDocument.Kind.SPRITE,
    ]:
        return _fail("测试状态的文档类型非法: %d" % document_kind, ERR_INVALID_PARAMETER)
    if test_status < TEST_STATUS_UNTESTED or test_status > TEST_STATUS_FAILED:
        return _fail("测试状态必须在[0,2]: %d" % test_status, ERR_INVALID_PARAMETER)
    var entry := get_character(entry_id) \
        if document_kind == MakeCharacterLosslessYamlDocument.Kind.CHARACTER \
        else get_sprite(entry_id)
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

func accept_saved(character_text: String, sprite_text: String) -> Error:
    var accept_error := character_yaml.accept_saved(character_text)
    if accept_error != OK:
        return _fail(character_yaml.last_error, accept_error)
    accept_error = sprite_yaml.accept_saved(sprite_text)
    if accept_error != OK:
        return _fail(sprite_yaml.last_error, accept_error)
    clear_history()
    last_error = ""
    return OK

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
    var entry := get_character(entry_id) \
        if document_kind == MakeCharacterLosslessYamlDocument.Kind.CHARACTER \
        else get_sprite(entry_id)
    if entry.is_empty():
        last_error = "撤销或重做时找不到条目: %d" % entry_id
        return false
    entry.clear()
    entry.merge((action[snapshot_key] as Dictionary).duplicate(true))
    data_changed.emit(document_kind, entry_id)
    return true

func _has_path(root: Dictionary, path: Array) -> bool:
    var current = root
    for component in path:
        if current is Dictionary:
            if not (current as Dictionary).has(component):
                return false
            current = (current as Dictionary)[component]
        elif current is Array and component is int:
            var index := int(component)
            if index < 0 or index >= (current as Array).size():
                return false
            current = (current as Array)[index]
        else:
            return false
    return true

func _get_path(root: Dictionary, path: Array):
    var current = root
    for component in path:
        current = (current as Dictionary)[component] \
            if current is Dictionary else (current as Array)[int(component)]
    return current

func _set_path(root: Dictionary, path: Array, value) -> void:
    var current = root
    for index in range(path.size() - 1):
        var component = path[index]
        current = (current as Dictionary)[component] \
            if current is Dictionary else (current as Array)[int(component)]
    var leaf = path[-1]
    if current is Dictionary:
        (current as Dictionary)[leaf] = value
    else:
        (current as Array)[int(leaf)] = value

func _is_raw_path(path: Array) -> bool:
    for component in path:
        if component is String or component is StringName:
            if str(component).ends_with("Raw"):
                return true
    return false

func _is_editable_character_path(path: Array) -> bool:
    if path.size() == 1:
        return str(path[0]) in CHARACTER_SCALAR_FIELDS
    if path.size() == 2:
        return str(path[0]) == "sprite" and str(path[1]) in WEAPON_KEYS
    return (
        path.size() == 3
        and str(path[0]) == "mounts"
        and path[1] is int
        and str(path[2]) in ["petId", "spriteId"]
    )

func _is_editable_sprite_path(path: Array) -> bool:
    if path.size() == 1:
        return str(path[0]) in SPRITE_EVENT_FIELDS
    if path.size() != 2:
        return false
    var root := str(path[0])
    var leaf := str(path[1])
    if root == "framesPerSecondByAction":
        return leaf in ACTION_KEYS
    return root in DIRECTION_KEYS and leaf in ACTION_KEYS

func _value_matches_type(original_value, value) -> bool:
    if original_value is int:
        return value is int
    if original_value is float:
        return value is int or value is float
    if original_value is bool:
        return value is bool
    if original_value is String or original_value is StringName:
        return value is String or value is StringName
    if original_value is Array:
        return value is Array
    if original_value is Dictionary:
        return value is Dictionary
    return typeof(original_value) == typeof(value)

func _path_text(path: Array) -> String:
    var parts: Array[String] = []
    for component in path:
        parts.append(str(component))
    return "/".join(parts)

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
