@tool
class_name MakeTaskEditorReferences
extends AssetsConfig

const PET_CATALOG_PATH := "res://config.raw/pet.yaml"
const PET_SPRITE_CATALOG_PATH := "res://config.raw/pet.sprite.yaml"
const ITEM_CATALOG_PATH := "res://config.raw/item.yaml"
const HELMET_CATALOG_PATH := "res://config.raw/道具.装备.头盔.yaml"
const ACCESSORY_CATALOG_PATH := "res://config.raw/道具.装备.首饰.yaml"
const BOW_CATALOG_PATH := "res://config.raw/道具.武器.弓.yaml"

var items: Dictionary = {}
var task_items: Dictionary = {}
var drop_items: Dictionary = {}
var enemies: Dictionary = {}
var pets: Dictionary = {}
var characters: Dictionary = {}
var last_error := ""

var _reference_dir := ""
var _sprites: Dictionary = {}
var _pet_resource_bases: Dictionary = {}
var _character_sprites: Dictionary = {}
var _character_resource_bases: Dictionary = {}
var _npc_frame_table_by_id: Dictionary = {}
var _item_frame_table_by_atlas: Dictionary = {}
var _preview_cache: Dictionary = {}

# 表单读取服务端敌群和角色运行引用表, 普通道具、宠物、宠物动作、头盔、首饰和弓读取RAW编辑源.
# 图集和动作帧在首次预览时加载, 不启动完整客户端配置管理器.
func load_files(reference_dir: String) -> Error:
    var item_root := _load_item_root()
    var helmet_root := _load_armor_root("helmet", HELMET_CATALOG_PATH)
    var accessory_root := _load_accessory_root()
    var bow_root := _load_weapon_root("weaponBow", BOW_CATALOG_PATH)
    var enemy_root := _read_yaml(reference_dir.path_join("enemy.group.yaml"))
    var pet_root := _read_yaml(PET_CATALOG_PATH)
    var character_root := _read_yaml(reference_dir.path_join("character.yaml"))
    var drop_item_root := _load_drop_item_names()
    for root in [item_root, helmet_root, accessory_root, bow_root, enemy_root, pet_root, character_root, drop_item_root]:
        if root.has("error"):
            return _fail(str(root["error"]))
    if item_root.get("items") is not Dictionary or item_root["items"].get("item") is not Dictionary:
        return _fail("普通道具配置缺少 items.item.")
    if enemy_root.get("enemyGroups") is not Array or pet_root.get("pet") is not Dictionary or character_root.get("character") is not Array:
        return _fail("敌群、宠物或角色配置格式无效.")
    var next_items: Dictionary = {}
    for raw_id in item_root["items"]["item"]:
        var item = item_root["items"]["item"][raw_id]
        if not str(raw_id).is_valid_int() or int(raw_id) <= 0 or item is not Dictionary or item.get("name") is not String:
            return _fail("普通道具配置包含无效 ID 或名称.")
        next_items[int(raw_id)] = item
    var next_task_items := next_items.duplicate()
    if helmet_root.get("items") is not Dictionary or helmet_root["items"].get("equipmentHelmet") is not Dictionary:
        return _fail("头盔配置缺少 items.equipmentHelmet.")
    for raw_id in helmet_root["items"]["equipmentHelmet"]:
        var item = helmet_root["items"]["equipmentHelmet"][raw_id]
        if not str(raw_id).is_valid_int() or int(raw_id) <= 0 or item is not Dictionary or item.get("name") is not String or next_items.has(int(raw_id)):
            return _fail("头盔配置包含无效、重复 ID 或名称.")
        next_items[int(raw_id)] = item
    if accessory_root.get("items") is not Dictionary or accessory_root["items"].get("equipmentAccessory") is not Dictionary:
        return _fail("首饰配置缺少 items.equipmentAccessory.")
    for raw_id in accessory_root["items"]["equipmentAccessory"]:
        var item = accessory_root["items"]["equipmentAccessory"][raw_id]
        if not str(raw_id).is_valid_int() or int(raw_id) <= 0 or item is not Dictionary or item.get("name") is not String or next_items.has(int(raw_id)):
            return _fail("首饰配置包含无效、重复 ID 或名称.")
        next_items[int(raw_id)] = item
    if bow_root.get("items") is not Dictionary or bow_root["items"].get("weaponBow") is not Dictionary:
        return _fail("弓配置缺少 items.weaponBow.")
    for raw_id in bow_root["items"]["weaponBow"]:
        var item = bow_root["items"]["weaponBow"][raw_id]
        if not str(raw_id).is_valid_int() or int(raw_id) <= 0 or item is not Dictionary or item.get("name") is not String or next_items.has(int(raw_id)):
            return _fail("弓配置包含无效、重复 ID 或名称.")
        next_items[int(raw_id)] = item
    var next_enemies: Dictionary = {}
    for enemy in enemy_root["enemyGroups"]:
        if enemy is not Dictionary or enemy.get("id") is not int or enemy.get("name") is not String or enemy.get("enemies") is not Array:
            return _fail("敌群配置包含无效条目.")
        if next_enemies.has(enemy["id"]):
            return _fail("敌群 ID 重复: %d" % enemy["id"])
        next_enemies[enemy["id"]] = enemy
    var next_drop_items := drop_item_root["items"] as Dictionary
    for enemy in next_enemies.values():
        for member in (enemy as Dictionary)["enemies"]:
            if member is not Dictionary:
                return _fail("敌群成员配置格式无效.")
            var raw_drops = (member as Dictionary).get("normalDrops", [])
            if raw_drops is not Array:
                return _fail("敌群成员normalDrops必须是数组.")
            for raw_drop in raw_drops:
                if raw_drop is not Dictionary or raw_drop.get("itemId") is not int or raw_drop.get("probability") is not int:
                    return _fail("敌群普通掉落缺少有效itemId或probability.")
                var item_id := int(raw_drop["itemId"])
                var probability := int(raw_drop["probability"])
                if not next_drop_items.has(item_id):
                    return _fail("敌群普通掉落道具缺少客户端展示配置: %d" % item_id)
                if probability <= 0 or probability > 10000:
                    return _fail("敌群普通掉落万分比无效: item:%d probability:%d" % [item_id, probability])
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
    var next_characters: Dictionary = {}
    for character in character_root["character"]:
        if character is not Dictionary or character.get("id") is not int or character.get("name") is not String or character.get("sprite") is not Dictionary:
            return _fail("角色配置包含无效条目.")
        if next_characters.has(character["id"]):
            return _fail("角色 ID 重复: %d" % character["id"])
        next_characters[character["id"]] = character
    items = next_items
    task_items = next_task_items
    drop_items = next_drop_items
    enemies = next_enemies
    pets = next_pets
    characters = next_characters
    _reference_dir = reference_dir
    _sprites.clear()
    _pet_resource_bases.clear()
    _character_sprites.clear()
    _character_resource_bases.clear()
    _npc_frame_table_by_id.clear()
    _item_frame_table_by_atlas.clear()
    _preview_cache.clear()
    last_error = ""
    return OK

func _load_item_root() -> Dictionary:
    var catalog := MakeItemCatalog.new()
    var error := catalog.load_file(ITEM_CATALOG_PATH)
    if error != OK:
        return {"error": "道具RAW加载失败: %s" % catalog.last_error}
    var rendered := catalog.render_runtime()
    if rendered.has("error"):
        return {"error": "道具RAW渲染失败: %s" % str(rendered["error"])}
    return rendered["data"] as Dictionary

func _load_accessory_root() -> Dictionary:
    return _load_armor_root("accessory", ACCESSORY_CATALOG_PATH)

func _load_armor_root(armor_type: String, catalog_path: String) -> Dictionary:
    var paths := MakeArmorSchema.catalog_paths()
    paths[armor_type] = catalog_path
    var catalog := MakeArmorCatalog.new()
    var error := catalog.load_type_files(armor_type, paths)
    if error != OK:
        return {"error": "%s RAW加载失败: %s" % [MakeArmorSchema.type_label(armor_type), catalog.last_error]}
    var rendered := MakeArmorRuntime.new().render(catalog, armor_type, MakeArmorSchema.TARGET_CLIENT)
    if rendered.has("error"):
        return {"error": "%s RAW渲染失败: %s" % [MakeArmorSchema.type_label(armor_type), str(rendered["error"])]}
    return rendered["data"] as Dictionary

func _load_weapon_root(weapon_type: String, catalog_path: String) -> Dictionary:
    var catalog := MakeWeaponCatalogDocument.new()
    var error := catalog.load_file(catalog_path, weapon_type)
    if error != OK:
        return {"error": "%s RAW加载失败: %s" % [MakeWeaponSchema.type_label(weapon_type), catalog.last_error]}
    var rendered := MakeWeaponRuntimeRenderer.new().render(catalog, MakeWeaponRuntimeRenderer.TARGET_CLIENT)
    if rendered.has("error"):
        return {"error": "%s RAW渲染失败: %s" % [MakeWeaponSchema.type_label(weapon_type), str(rendered["error"])]}
    return rendered["data"] as Dictionary

# 掉落可引用所有道具和装备分类. 任务工坊只读取客户端运行配置的展示名,
# 不把这些分类扩大为任务奖励编辑候选.
func _load_drop_item_names() -> Dictionary:
    var paths: Array[String] = [Constants.CONFIG_ITEM_PATH, Constants.CONFIG_ITEM_MATERIAL_PATH, Constants.CONFIG_ITEM_CURRENCY_PATH]
    paths.append_array(Constants.CONFIG_ITEM_WEAPON_PATHS)
    paths.append_array(Constants.CONFIG_ITEM_EQUIPMENT_PATHS)
    var result: Dictionary = {}
    for path in paths:
        var root := _read_yaml(path)
        if root.has("error"):
            return root
        var groups = root.get("items")
        if groups is not Dictionary:
            return {"error": "道具展示配置缺少items段: %s" % path}
        for raw_entries in (groups as Dictionary).values():
            if raw_entries is not Dictionary:
                return {"error": "道具展示配置分组格式无效: %s" % path}
            for raw_id in (raw_entries as Dictionary).keys():
                var entry = raw_entries[raw_id]
                if not str(raw_id).is_valid_int() or int(raw_id) <= 0 or entry is not Dictionary:
                    return {"error": "道具展示配置包含无效条目: %s" % path}
                var item_id := int(raw_id)
                var name := str(entry.get("secretname", "")).strip_edges()
                if name.is_empty():
                    name = str(entry.get("name", "")).strip_edges()
                if name.is_empty() or result.has(item_id):
                    return {"error": "道具展示配置名称为空或ID重复: %d" % item_id}
                result[item_id] = {"name": name}
    return {"items": result}

func get_options(kind: String) -> Array[Dictionary]:
    var source := items
    if kind == "task_items":
        source = task_items
    elif kind == "enemies":
        source = enemies
    elif kind == "pets":
        source = pets
    elif kind == "characters":
        source = characters
    var result: Array[Dictionary] = []
    for id in source:
        result.append({"id": int(id), "name": str(source[id]["name"])})
    result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] < b["id"])
    return result

func get_enemy_pet_ids(enemy_id: int) -> Array[int]:
    var result: Array[int] = []
    for appearance in get_enemy_appearances(enemy_id):
        if appearance["type"] == "pet":
            result.append(int(appearance["petId"]))
    return result

func get_enemy_appearances(enemy_id: int) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    var seen: Dictionary = {}
    var enemy := enemies.get(enemy_id, {}) as Dictionary
    for raw_member in enemy.get("enemies", []):
        if raw_member is not Dictionary:
            continue
        var member := raw_member as Dictionary
        var appearance := _member_appearance(member)
        if appearance.is_empty() or seen.has(appearance["key"]):
            continue
        seen[appearance["key"]] = true
        result.append(appearance)
    return result

func enemy_has_appearance(enemy_id: int, visual: Dictionary) -> bool:
    var key := visual_key(visual)
    if key.is_empty():
        return false
    for appearance in get_enemy_appearances(enemy_id):
        if appearance["key"] == key:
            return true
    return false

func visual_key(visual: Dictionary) -> String:
    if str(visual.get("type", "")) == "pet":
        var pet_id := int(visual.get("petId", 0))
        return "pet:%d" % pet_id if pet_id > 0 else ""
    if str(visual.get("type", "")) == "character":
        var character_id := int(visual.get("characterId", 0))
        var weapon := str(visual.get("weapon", "unarmed"))
        return "character:%d:%s" % [character_id, weapon] if character_id > 0 else ""
    return ""

func _member_appearance(member: Dictionary) -> Dictionary:
    var display_name := str(member.get("displayName", "")).strip_edges()
    if member.get("petId") is int:
        var pet_id := int(member["petId"])
        return {
            "type": "pet", "petId": pet_id, "key": "pet:%d" % pet_id,
            "name": display_name if not display_name.is_empty() else get_pet_name(pet_id),
        }
    if member.get("characterId") is int:
        var character_id := int(member["characterId"])
        var weapon := str(member.get("weapon", "unarmed"))
        return {
            "type": "character", "characterId": character_id, "key": "character:%d:%s" % [character_id, weapon],
            "name": display_name if not display_name.is_empty() else get_character_name(character_id),
            "weapon": weapon,
        }
    return {}

# 相同道具按首次出现顺序合并, 但保留每个成员的每个独立掉落槽.
func get_possible_drops(enemy_id: int) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    var index_by_item_id: Dictionary[int, int] = {}
    var enemy := enemies.get(enemy_id, {}) as Dictionary
    for raw_member in enemy.get("enemies", []):
        var member := raw_member as Dictionary
        var appearance := _member_appearance(member)
        if appearance.is_empty():
            continue
        for drop in member.get("normalDrops", []):
            var item_id := int((drop as Dictionary)["itemId"])
            var result_index := int(index_by_item_id.get(item_id, -1))
            if result_index < 0:
                result_index = result.size()
                index_by_item_id[item_id] = result_index
                result.append({
                    "itemId": item_id,
                    "name": str((drop_items[item_id] as Dictionary)["name"]),
                    "sources": [],
                })
            var source := appearance.duplicate()
            source["displayName"] = appearance["name"]
            source["probability"] = int((drop as Dictionary)["probability"])
            (result[result_index]["sources"] as Array).append(source)
    return result

func get_pet_name(pet_id: int) -> String:
    return str((pets.get(pet_id, {}) as Dictionary).get("name", "未知形象 %d" % pet_id))

func get_character_name(character_id: int) -> String:
    return str((characters.get(character_id, {}) as Dictionary).get("name", "未知角色 %d" % character_id))

func get_level_text(enemy_id: int, pet_id: int) -> String:
    return get_appearance_level_text(enemy_id, {"type": "pet", "petId": pet_id})

func get_appearance_level_text(enemy_id: int, visual: Dictionary) -> String:
    var enemy := enemies.get(enemy_id, {}) as Dictionary
    var levels: Array[int] = []
    var follows_group := false
    var target_key := visual_key(visual)
    for member in enemy.get("enemies", []):
        if visual_key(_member_appearance(member as Dictionary)) != target_key:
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
    return get_visual_preview({"type": "pet", "petId": pet_id, "action": "stand", "direction": "downleft"})

func get_item_preview(item_id: int) -> Dictionary:
    if not items.has(item_id):
        return {"error": "物品不存在: %d" % item_id}
    var item := items[item_id] as Dictionary
    var frame_id := int(item.get("sprite", 0))
    if frame_id <= 0:
        return {"empty": true}
    var atlas_name := str(item.get("atlas", ""))
    if not atlas_name.begins_with("item/") or atlas_name.trim_prefix("item/").is_empty():
        return {"error": "物品 %d 的静态图集无效: %s" % [item_id, atlas_name]}
    if not _item_frame_table_by_atlas.has(atlas_name):
        var resource_base := atlas_name.trim_prefix("item/")
        var png_path := Constants.ASSET_ITEM_DIR.path_join(resource_base + ".png")
        var sheet_path := Constants.ASSET_ITEM_DIR.path_join(resource_base + ".tpsheet")
        if not FileAccess.file_exists(png_path) or not FileAccess.file_exists(sheet_path):
            return {"error": "物品 %d 缺少静态图集资源: %s" % [item_id, atlas_name]}
        _item_frame_table_by_atlas[atlas_name] = _load_named_resource_frames(
            Constants.ASSET_ITEM_DIR,
            atlas_name,
            resource_base,
            "任务奖励物品预览"
        )
    var table := _item_frame_table_by_atlas[atlas_name] as AssetsConfig.FrameTable
    var frame := table.frame_by_id.get(frame_id, null) as TexturePackerFrame
    if frame == null:
        return {"error": "物品 %d 的静态帧不存在: %d" % [item_id, frame_id]}
    var texture := AtlasTexture.new()
    texture.atlas = table.get_atlas()
    texture.region = frame.region
    return {"texture": texture}

func get_visual_preview(visual: Dictionary) -> Dictionary:
    var visual_type := str(visual.get("type", ""))
    if visual_type == "static":
        return _get_static_preview(int(visual.get("frameId", 0)))
    if visual_type == "character":
        return _get_character_preview(visual)
    if visual_type == "characterMount":
        return _get_character_mount_preview(visual)
    if visual_type != "pet":
        return {"error": "未知NPC形象类型: %s" % visual_type}
    var pet_id := int(visual.get("petId", 0))
    if not pets.has(pet_id):
        return {"error": "宠物形象不存在: %d" % pet_id}
    var sprite_id := int(pets[pet_id]["sprite"])
    var action := str(visual.get("action", ""))
    var direction := str(visual.get("direction", ""))
    var cache_key := "pet:%d:%s:%s" % [sprite_id, direction, action]
    if _preview_cache.has(cache_key):
        return _preview_cache[cache_key]
    if _sprites.is_empty():
        var root := _read_yaml(PET_SPRITE_CATALOG_PATH)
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
    var preview_direction = sprite.get(direction)
    var speeds = sprite.get("framesPerSecondByAction")
    if preview_direction is not Dictionary or preview_direction.get(action) is not Array or speeds is not Dictionary or float(speeds.get(action, 0)) <= 0.0:
        return {"error": "宠物形象 %d 缺少%s/%s动作或播放速度." % [sprite_id, direction, action]}
    var resource_base := str(_pet_resource_bases[sprite_id])
    if not FileAccess.file_exists(Constants.ASSET_PET_DIR.path_join(resource_base + ".png")):
        return {"error": "形象 %d 缺少 PNG 图集." % sprite_id}
    var table := _load_named_resource_frames(Constants.ASSET_PET_DIR, resource_base, resource_base, "任务 NPC 预览")
    var frames: Array[int] = []
    for frame_id in preview_direction[action]:
        if frame_id is not int or not table.frame_by_id.has(frame_id):
            return {"error": "宠物形象 %d 的动作帧 %s 不在图集中." % [sprite_id, str(frame_id)]}
        frames.append(frame_id)
    if frames.is_empty():
        return {"error": "宠物形象 %d 的动作帧为空." % sprite_id}
    var result := {"table": table, "frames": frames, "fps": float(speeds[action])}
    _preview_cache[cache_key] = result
    return result

func _get_static_preview(frame_id: int) -> Dictionary:
    var cache_key := "static:%d" % frame_id
    if _preview_cache.has(cache_key):
        return _preview_cache[cache_key]
    if _npc_frame_table_by_id.is_empty():
        var frame_tables := _load_named_resource_frame_tables(Constants.ASSET_NPC_DIR, "npc", "任务NPC静态精灵资源")
        var next_frame_table_by_id: Dictionary = {}
        for raw_table in frame_tables.values():
            var table := raw_table as AssetsConfig.FrameTable
            for raw_frame_id in table.frame_by_id:
                var current_frame_id := int(raw_frame_id)
                if next_frame_table_by_id.has(current_frame_id):
                    return {"error": "静态NPC帧重复: %d" % current_frame_id}
                next_frame_table_by_id[current_frame_id] = table
        _npc_frame_table_by_id = next_frame_table_by_id
    var table := _npc_frame_table_by_id.get(frame_id, null) as AssetsConfig.FrameTable
    if table == null:
        return {"error": "静态NPC帧不存在: %d" % frame_id}
    var frame := table.frame_by_id.get(frame_id, null) as TexturePackerFrame
    if frame == null:
        return {"error": "静态NPC图集缺少帧: %d" % frame_id}
    var texture := AtlasTexture.new()
    texture.atlas = table.get_atlas()
    texture.region = frame.region
    var result := {"texture": texture}
    _preview_cache[cache_key] = result
    return result

func _get_character_preview(visual: Dictionary) -> Dictionary:
    var character_id := int(visual.get("characterId", 0))
    if not characters.has(character_id):
        return {"error": "角色形象不存在: %d" % character_id}
    if _character_sprites.is_empty():
        var root := _read_yaml(_reference_dir.path_join("character.sprite.yaml"))
        if root.has("error") or root.get("sprite") is not Array:
            return {"error": str(root.get("error", "角色动画配置缺少 sprite 数组."))}
        var next_sprites: Dictionary = {}
        for sprite in root["sprite"]:
            if sprite is not Dictionary or sprite.get("id") is not int or next_sprites.has(sprite["id"]):
                return {"error": "角色动画配置包含无效或重复条目."}
            next_sprites[sprite["id"]] = sprite
        var next_resource_bases: Dictionary = {}
        for file_name in DirAccess.get_files_at(Constants.ASSET_CHARACTER_DIR):
            if not file_name.ends_with(".tpsheet"):
                continue
            var base := file_name.get_basename()
            var id_text := base.get_slice(".", base.get_slice_count(".") - 1)
            if id_text.is_valid_int() and characters.has(int(id_text)):
                if next_resource_bases.has(int(id_text)):
                    return {"error": "角色图集 ID 重复: %s" % id_text}
                next_resource_bases[int(id_text)] = base
        # 完整索引通过后再发布, 避免一次失败留下可被后续预览误用的半份缓存.
        _character_sprites = next_sprites
        _character_resource_bases = next_resource_bases
    var character := characters[character_id] as Dictionary
    var weapon := str(visual.get("weapon", ""))
    var sprite_refs := character["sprite"] as Dictionary
    if not sprite_refs.has(weapon):
        return {"error": "角色 %d 缺少武器动作: %s" % [character_id, weapon]}
    var sprite_id := int(sprite_refs[weapon])
    if not _character_sprites.has(sprite_id) or not _character_resource_bases.has(character_id):
        return {"error": "角色 %d 缺少动画配置或图集资源." % character_id}
    var action := str(visual.get("action", ""))
    var direction := str(visual.get("direction", ""))
    var cache_key := "character:%d:%s:%s:%s" % [character_id, weapon, direction, action]
    if _preview_cache.has(cache_key):
        return _preview_cache[cache_key]
    var sprite := _character_sprites[sprite_id] as Dictionary
    var direction_data = sprite.get(direction)
    var speeds = sprite.get("framesPerSecondByAction")
    if direction_data is not Dictionary or direction_data.get(action) is not Array or speeds is not Dictionary or float(speeds.get(action, 0)) <= 0.0:
        return {"error": "角色 %d 缺少%s/%s/%s动作或播放速度." % [character_id, weapon, direction, action]}
    var resource_base := str(_character_resource_bases[character_id])
    if not FileAccess.file_exists(Constants.ASSET_CHARACTER_DIR.path_join(resource_base + ".png")):
        return {"error": "角色 %d 缺少 PNG 图集." % character_id}
    var table := _load_named_resource_frames(Constants.ASSET_CHARACTER_DIR, resource_base, resource_base, "任务角色NPC预览")
    var frames: Array[int] = []
    for frame_id in direction_data[action]:
        if frame_id is not int or not table.frame_by_id.has(frame_id):
            return {"error": "角色 %d 的动作帧 %s 不在图集中." % [character_id, str(frame_id)]}
        frames.append(frame_id)
    if frames.is_empty():
        return {"error": "角色 %d 的动作帧为空." % character_id}
    var result := {"table": table, "frames": frames, "fps": float(speeds[action])}
    _preview_cache[cache_key] = result
    return result

func _get_character_mount_preview(visual: Dictionary) -> Dictionary:
    var character_id := int(visual.get("characterId", 0))
    var pet_id := int(visual.get("petId", 0))
    if not characters.has(character_id):
        return {"error": "骑乘角色不存在: %d" % character_id}
    if not pets.has(pet_id):
        return {"error": "骑乘宠物不存在: %d" % pet_id}
    var character := characters[character_id] as Dictionary
    var sprite_id := 0
    for raw_mount in character.get("mounts", []):
        if raw_mount is Dictionary and int(raw_mount.get("petId", 0)) == pet_id:
            sprite_id = int(raw_mount.get("spriteId", 0))
            break
    if sprite_id <= 0:
        return {"error": "角色 %d 没有配置骑宠 %d." % [character_id, pet_id]}
    if _character_sprites.is_empty():
        var root := _read_yaml(_reference_dir.path_join("character.sprite.yaml"))
        if root.has("error") or root.get("sprite") is not Array:
            return {"error": str(root.get("error", "角色动画配置缺少 sprite 数组."))}
        for sprite in root["sprite"]:
            if sprite is not Dictionary or sprite.get("id") is not int or _character_sprites.has(sprite["id"]):
                _character_sprites.clear()
                return {"error": "角色动画配置包含无效或重复条目."}
            _character_sprites[sprite["id"]] = sprite
    if not _character_sprites.has(sprite_id):
        return {"error": "骑乘组合缺少动画配置: %d" % sprite_id}
    var resource_base := ""
    var suffix := ".%d" % pet_id
    for file_name in DirAccess.get_files_at(Constants.ASSET_CHARACTER_DIR):
        if not file_name.ends_with(".tpsheet"):
            continue
        var base := file_name.get_basename()
        if base.ends_with(suffix) and base.begins_with(str(character["name"]) + "."):
            if not resource_base.is_empty():
                return {"error": "骑乘组合图集重复: %d/%d" % [character_id, pet_id]}
            resource_base = base
    if resource_base.is_empty() or not FileAccess.file_exists(Constants.ASSET_CHARACTER_DIR.path_join(resource_base + ".png")):
        return {"error": "骑乘组合缺少图集资源: %d/%d" % [character_id, pet_id]}
    var action := str(visual.get("action", ""))
    var direction := str(visual.get("direction", ""))
    var cache_key := "characterMount:%d:%d:%s:%s" % [character_id, pet_id, direction, action]
    if _preview_cache.has(cache_key):
        return _preview_cache[cache_key]
    var sprite := _character_sprites[sprite_id] as Dictionary
    var direction_data = sprite.get(direction)
    var speeds = sprite.get("framesPerSecondByAction")
    if direction_data is not Dictionary or direction_data.get(action) is not Array or speeds is not Dictionary or float(speeds.get(action, 0)) <= 0.0:
        return {"error": "骑乘组合 %d/%d 缺少%s/%s动作或播放速度." % [character_id, pet_id, direction, action]}
    var table := _load_named_resource_frames(Constants.ASSET_CHARACTER_DIR, resource_base, resource_base, "任务骑乘NPC预览")
    var frames: Array[int] = []
    for frame_id in direction_data[action]:
        if frame_id is not int or not table.frame_by_id.has(frame_id):
            return {"error": "骑乘组合 %d/%d 的动作帧 %s 不在图集中." % [character_id, pet_id, str(frame_id)]}
        frames.append(frame_id)
    if frames.is_empty():
        return {"error": "骑乘组合 %d/%d 的动作帧为空." % [character_id, pet_id]}
    var result := {"table": table, "frames": frames, "fps": float(speeds[action]), "spriteId": sprite_id}
    _preview_cache[cache_key] = result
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
