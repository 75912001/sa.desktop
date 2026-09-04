@tool
class_name MakeCharacterReferenceIndex
extends RefCounted

const CONTEXT_CHARACTER := 0
const CONTEXT_MOUNT := 1
const WEAPONS := ["unarmed", "axe", "stick", "spear", "bow"]

var contexts_by_sprite_id: Dictionary = {}
var contexts_by_character_id: Dictionary = {}
var last_error := ""

func build(
    document: MakeCharacterEditorDocument,
    asset_catalog: MakeCharacterAssetCatalog
) -> Error:
    contexts_by_sprite_id.clear()
    contexts_by_character_id.clear()
    if document == null or asset_catalog == null:
        last_error = "角色引用索引缺少文档或资源目录."
        return ERR_UNCONFIGURED
    var entries := document.get_character_entries()
    if entries.has("error"):
        last_error = str(entries["error"])
        return ERR_INVALID_DATA
    var by_id := entries["entry_by_id"] as Dictionary
    for raw_character_id in entries["ordered_ids"]:
        var character_id := int(raw_character_id)
        var character := by_id[character_id] as Dictionary
        var character_name := str(character.get("name", ""))
        var character_contexts: Array[Dictionary] = []
        var frame_table := asset_catalog.get_character_frame_table(character_id)
        var sprite_refs = character.get("sprite", {})
        if sprite_refs is Dictionary:
            for weapon in WEAPONS:
                if not (sprite_refs as Dictionary).has(weapon):
                    continue
                var sprite_id := int((sprite_refs as Dictionary)[weapon])
                var context := {
                    "kind": CONTEXT_CHARACTER,
                    "character_id": character_id,
                    "character_name": character_name,
                    "weapon": weapon,
                    "pet_id": 0,
                    "sprite_id": sprite_id,
                    "frame_table": frame_table,
                    "label": "%s %d / 本体 / %s" % [character_name, character_id, weapon],
                }
                _add_context(sprite_id, character_id, context, character_contexts)
        var mounts = character.get("mounts", [])
        if mounts is Array:
            for mount_index in range((mounts as Array).size()):
                var raw_mount = (mounts as Array)[mount_index]
                if raw_mount is not Dictionary:
                    continue
                var mount := raw_mount as Dictionary
                var pet_id := int(mount.get("petId", 0))
                var sprite_id := int(mount.get("spriteId", -1))
                var mount_table := asset_catalog.get_mount_frame_table(
                    character_id, character_name, pet_id
                )
                var mount_name := "未知骑宠"
                if mount_table != null:
                    mount_name = mount_table.resource_name
                var context := {
                    "kind": CONTEXT_MOUNT,
                    "character_id": character_id,
                    "character_name": character_name,
                    "weapon": "",
                    "pet_id": pet_id,
                    "mount_index": mount_index,
                    "sprite_id": sprite_id,
                    "frame_table": mount_table,
                    "label": "%s %d / 骑宠 %s %d" % [
                        character_name, character_id, mount_name, pet_id
                    ],
                }
                _add_context(sprite_id, character_id, context, character_contexts)
        contexts_by_character_id[character_id] = character_contexts
    last_error = ""
    return OK

func get_sprite_contexts(sprite_id: int) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for raw_context in contexts_by_sprite_id.get(sprite_id, []):
        result.append((raw_context as Dictionary).duplicate())
    return result

func get_character_contexts(character_id: int) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for raw_context in contexts_by_character_id.get(character_id, []):
        result.append((raw_context as Dictionary).duplicate())
    return result

func get_referenced_sprite_ids(character_id: int) -> Array[int]:
    var seen: Dictionary = {}
    for context in get_character_contexts(character_id):
        seen[int(context["sprite_id"])] = true
    var result: Array[int] = []
    for raw_sprite_id in seen.keys():
        result.append(int(raw_sprite_id))
    result.sort()
    return result

func _add_context(
    sprite_id: int,
    character_id: int,
    context: Dictionary,
    character_contexts: Array[Dictionary]
) -> void:
    var sprite_contexts := contexts_by_sprite_id.get(sprite_id, []) as Array
    sprite_contexts.append(context)
    contexts_by_sprite_id[sprite_id] = sprite_contexts
    character_contexts.append(context)
