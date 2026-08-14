@tool
class_name MakeMapResourceProfile
extends RefCounted

const FORMAT := "sa-map-resource-profile-v1"
const SETTINGS_PATH := "user://make_map_resource_profile.json"

var ground_resource_root := "D:/石器资源/.资源/地面"
var npc_resource_root := "D:/石器资源/.资源/npc"
var adrn_path := "D:/csa_8.0/data/adrn_136.bin"
var offset_path := "D:/src/github.com/sa.project/server/docs/offset.yaml"
var mapset_path := "D:/csa_8.0/gmsv/data/map/mapset.txt"
var mapwarp_path := "D:/csa_8.0/gmsv/data/map/mapwarp.txt"
var legacy_map_root := "D:/csa_8.0/gmsv/data/map"
var legacy_npc_root := "D:/csa_8.0/gmsv/data/npc"
var character_sprite_path := "D:/src/github.com/sa.project/server/config/character.sprite.yaml"
var character_atlas_root := "res://assets/character"
var workspace_root := "D:/石器资源/.资源/map.workspace"

static func load_or_default() -> MakeMapResourceProfile:
    var result := MakeMapResourceProfile.new()
    if not FileAccess.file_exists(SETTINGS_PATH):
        return result
    var input := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if input == null:
        return result
    var parsed = JSON.parse_string(input.get_as_text())
    input.close()
    if parsed is Dictionary and str(parsed.get("format", "")) == FORMAT:
        result.apply_dictionary(parsed)
    return result

func save() -> Error:
    var output := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if output == null:
        return FileAccess.get_open_error()
    output.store_string(JSON.stringify(to_dictionary(), "  ", false) + "\n")
    output.close()
    return OK

func apply_dictionary(data: Dictionary) -> void:
    ground_resource_root = str(data.get("ground_resource_root", ground_resource_root))
    npc_resource_root = str(data.get("npc_resource_root", npc_resource_root))
    adrn_path = str(data.get("adrn_path", adrn_path))
    offset_path = str(data.get("offset_path", offset_path))
    mapset_path = str(data.get("mapset_path", mapset_path))
    mapwarp_path = str(data.get("mapwarp_path", mapwarp_path))
    legacy_map_root = str(data.get("legacy_map_root", legacy_map_root))
    legacy_npc_root = str(data.get("legacy_npc_root", legacy_npc_root))
    character_sprite_path = str(data.get("character_sprite_path", character_sprite_path))
    character_atlas_root = str(data.get("character_atlas_root", character_atlas_root))
    workspace_root = str(data.get("workspace_root", workspace_root))

func to_dictionary() -> Dictionary:
    return {
        "format": FORMAT,
        "ground_resource_root": ground_resource_root,
        "npc_resource_root": npc_resource_root,
        "adrn_path": adrn_path,
        "offset_path": offset_path,
        "mapset_path": mapset_path,
        "mapwarp_path": mapwarp_path,
        "legacy_map_root": legacy_map_root,
        "legacy_npc_root": legacy_npc_root,
        "character_sprite_path": character_sprite_path,
        "character_atlas_root": character_atlas_root,
        "workspace_root": workspace_root,
    }

func validate() -> PackedStringArray:
    var errors := PackedStringArray()
    _require_directory(ground_resource_root, "地面/建筑素材目录", errors)
    _require_directory(npc_resource_root, "NPC 素材目录", errors)
    _require_file(adrn_path, "ADRN 文件", errors)
    _require_file(offset_path, "offset.yaml", errors)
    _require_file(mapset_path, "mapset.txt", errors)
    _require_file(mapwarp_path, "mapwarp.txt", errors)
    _require_directory(legacy_map_root, "旧服务端地图目录", errors)
    _require_directory(legacy_npc_root, "旧服务端 NPC 目录", errors)
    return errors

func _require_file(path: String, label: String, errors: PackedStringArray) -> void:
    if not FileAccess.file_exists(path):
        errors.append("%s不存在: %s" % [label, path])

func _require_directory(path: String, label: String, errors: PackedStringArray) -> void:
    if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)):
        errors.append("%s不存在: %s" % [label, path])

