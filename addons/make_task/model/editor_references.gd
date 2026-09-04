@tool
class_name MakeTaskEditorReferences
extends AssetsConfig

var items: Dictionary = {}
var enemies: Dictionary = {}
var pets: Dictionary = {}
var last_error := ""

var _reference_dir := ""
var _sprites: Dictionary = {}
var _pet_resource_bases: Dictionary = {}
var _preview_cache: Dictionary = {}

# 表单只读取服务端引用表. 图集和站立帧在首次预览时加载, 不启动完整客户端配置管理器.
func load_files(reference_dir: String) -> Error:
    var item_root := _read_yaml(reference_dir.path_join("item.yaml"))
    var accessory_root := _read_yaml(reference_dir.path_join("item.accessory.yaml"))
    var enemy_root := _read_yaml(reference_dir.path_join("enemy.group.yaml"))
    var pet_root := _read_yaml(reference_dir.path_join("pet.yaml"))
    for root in [item_root, accessory_root, enemy_root, pet_root]:
        if root.has("error"):
            return _fail(str(root["error"]))
    if item_root.get("items") is not Dictionary or item_root["items"].get("item") is not Dictionary:
        return _fail("普通道具配置缺少 items.item.")
    if enemy_root.get("enemyGroups") is not Array or pet_root.get("pet") is not Dictionary:
        return _fail("敌群或宠物配置格式无效.")
    var next_items: Dictionary = {}
    for raw_id in item_root["items"]["item"]:
        var item = item_root["items"]["item"][raw_id]
        if not str(raw_id).is_valid_int() or int(raw_id) <= 0 or item is not Dictionary or item.get("name") is not String:
            return _fail("普通道具配置包含无效 ID 或名称.")
        next_items[int(raw_id)] = item
    if accessory_root.get("items") is not Dictionary or accessory_root["items"].get("accessory") is not Dictionary:
        return _fail("首饰配置缺少 items.accessory.")
    for raw_id in accessory_root["items"]["accessory"]:
        var item = accessory_root["items"]["accessory"][raw_id]
        if not str(raw_id).is_valid_int() or int(raw_id) <= 0 or item is not Dictionary or item.get("name") is not String or next_items.has(int(raw_id)):
            return _fail("首饰配置包含无效、重复 ID 或名称.")
        next_items[int(raw_id)] = item
    var next_enemies: Dictionary = {}
    for enemy in enemy_root["enemyGroups"]:
        if enemy is not Dictionary or enemy.get("id") is not int or enemy.get("name") is not String or enemy.get("enemies") is not Array:
            return _fail("敌群配置包含无效条目.")
        if next_enemies.has(enemy["id"]):
            return _fail("敌群 ID 重复: %d" % enemy["id"])
        next_enemies[enemy["id"]] = enemy
    var next_pets: Dictionary = {}
    for group in pet_root["pet"].values():
        if group is not Array:
            return _fail("宠物配置分组必须是数组.")
        for pet in group:
            if pet is not Dictionary or pet.get("id") is not int or pet.get("name") is not String or pet.get("sprite") is not int:
                return _fail("宠物配置包含无效条目.")
            if next_pets.has(pet["id"]):
                return _fail("宠物 ID 重复: %d" % pet["id"])
            next_pets[pet["id"]] = pet
    items = next_items
    enemies = next_enemies
    pets = next_pets
    _reference_dir = reference_dir
    _sprites.clear()
    _pet_resource_bases.clear()
    _preview_cache.clear()
    last_error = ""
    return OK

func get_options(kind: String) -> Array[Dictionary]:
    var source := items
    if kind == "enemies":
        source = enemies
    elif kind == "pets":
        source = pets
    var result: Array[Dictionary] = []
    for id in source:
        result.append({"id": int(id), "name": str(source[id]["name"])})
    result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] < b["id"])
    return result

func get_enemy_pet_ids(enemy_id: int) -> Array[int]:
    var result: Array[int] = []
    var enemy := enemies.get(enemy_id, {}) as Dictionary
    for member in enemy.get("enemies", []):
        if member is Dictionary and member.get("id") is int and not result.has(int(member["id"])):
            result.append(int(member["id"]))
    return result

func get_pet_name(pet_id: int) -> String:
    return str((pets.get(pet_id, {}) as Dictionary).get("name", "未知形象 %d" % pet_id))

func get_level_text(enemy_id: int, pet_id: int) -> String:
    var enemy := enemies.get(enemy_id, {}) as Dictionary
    var levels: Array[int] = []
    var follows_group := false
    for member in enemy.get("enemies", []):
        if int(member.get("id", 0)) != pet_id:
            continue
        if member.has("level"):
            levels.append(int(member["level"]))
        elif member.get("levelRange") is Array:
            for level in member["levelRange"]:
                levels.append(int(level))
        else:
            follows_group = true
    if follows_group and enemy.get("levelRange") is Array:
        for level in enemy["levelRange"]:
            levels.append(int(level))
    if follows_group and enemy.has("roleLevelOffset"):
        return "随角色等级变化"
    if levels.is_empty():
        return "等级未配置"
    var minimum := int(levels.min())
    var maximum := int(levels.max())
    return "%d 级" % minimum if minimum == maximum else "%d-%d 级" % [minimum, maximum]

func get_preview(pet_id: int) -> Dictionary:
    if not pets.has(pet_id):
        return {"error": "宠物形象不存在: %d" % pet_id}
    var sprite_id := int(pets[pet_id]["sprite"])
    if _preview_cache.has(sprite_id):
        return _preview_cache[sprite_id]
    if _sprites.is_empty():
        var root := _read_yaml(_reference_dir.path_join("pet.sprite.yaml"))
        if root.has("error"):
            return root
        if root.get("sprite") is not Array:
            return {"error": "宠物动画配置缺少 sprite 数组."}
        var next_sprites: Dictionary = {}
        for sprite in root["sprite"]:
            if sprite is not Dictionary or sprite.get("id") is not int:
                return {"error": "宠物动画配置包含无效条目."}
            if next_sprites.has(sprite["id"]):
                return {"error": "宠物动画 ID 重复: %d" % sprite["id"]}
            next_sprites[sprite["id"]] = sprite
        var next_resource_bases: Dictionary = {}
        for file_name in DirAccess.get_files_at(Constants.ASSET_PET_DIR):
            if not file_name.ends_with(".tpsheet"):
                continue
            var base := file_name.get_basename()
            var id_text := base.get_slice(".", base.get_slice_count(".") - 1)
            if id_text.is_valid_int():
                if next_resource_bases.has(int(id_text)):
                    return {"error": "宠物图集 ID 重复: %s" % id_text}
                next_resource_bases[int(id_text)] = base
        # 完整索引通过后再发布, 加载失败时不留下可被后续预览误用的半份缓存.
        _sprites = next_sprites
        _pet_resource_bases = next_resource_bases
    if not _sprites.has(sprite_id) or not _pet_resource_bases.has(sprite_id):
        return {"error": "缺少形象 %d 的动画或图集资源." % sprite_id}
    var sprite := _sprites[sprite_id] as Dictionary
    var down = sprite.get("down")
    var speeds = sprite.get("framesPerSecondByAction")
    if down is not Dictionary or down.get("stand") is not Array or speeds is not Dictionary or float(speeds.get("stand", 0)) <= 0.0:
        return {"error": "形象 %d 缺少朝下站立帧或播放速度." % sprite_id}
    var resource_base := str(_pet_resource_bases[sprite_id])
    if not FileAccess.file_exists(Constants.ASSET_PET_DIR.path_join(resource_base + ".png")):
        return {"error": "形象 %d 缺少 PNG 图集." % sprite_id}
    var table := _load_named_resource_frames(Constants.ASSET_PET_DIR, resource_base, resource_base, "任务 NPC 预览")
    var frames: Array[int] = []
    for frame_id in down["stand"]:
        if frame_id is not int or not table.frame_by_id.has(frame_id):
            return {"error": "形象 %d 的站立帧 %s 不在图集中." % [sprite_id, str(frame_id)]}
        frames.append(frame_id)
    if frames.is_empty():
        return {"error": "形象 %d 的站立帧为空." % sprite_id}
    var result := {"table": table, "frames": frames, "fps": float(speeds["stand"])}
    _preview_cache[sprite_id] = result
    return result

func _read_yaml(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {"error": "引用配置不存在: %s" % path}
    var parsed = YAML.parse(FileAccess.get_file_as_string(path))
    if parsed.has_error() or parsed.get_data() is not Dictionary:
        return {"error": "引用配置无法解析: %s" % path}
    return parsed.get_data() as Dictionary

func _fail(message: String) -> Error:
    last_error = message
    return ERR_INVALID_DATA
