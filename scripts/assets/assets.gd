class_name AssetsConfig
extends RefCounted

# 统一扫描 assets 目录中的动画资源.
# 这个类只负责读取 PNG 文件名和同基名 `.tpsheet`, 并合成 frame_id -> TexturePackerFrame 帧表.
# 配置类只消费这里准备好的帧表引用, 不再直接读取 assets 目录; Texture2D 保持首次使用时加载.

# 单个资源的帧表.
class FrameTable extends RefCounted:
    var resource_id: int
    var resource_name: String
    var atlas_path: String
    var frame_by_id: Dictionary[int, TexturePackerFrame] = {}
    var atlas: Texture2D

    func get_atlas() -> Texture2D:
        if atlas == null:
            atlas = ResourceLoader.load(atlas_path) as Texture2D
            assert(atlas != null, "图集资源不存在: %s" % atlas_path)
        return atlas

# sprite ID -> FrameTable.
# 文件名已经包含系别、宠物名称和 sprite ID, 配置装配阶段使用唯一 sprite ID 绑定宠物动画资源.
var pet_frame_table_by_sprite_id: Dictionary[int, FrameTable] = {}

# 角色 ID -> FrameTable.
# Dictionary[int, FrameTable] 的 int 表示角色 ID.
var character_frame_table_by_id: Dictionary[int, FrameTable] = {}

# 角色名称 -> pet ID -> 共用骑宠 FrameTable.
# 同名角色的颜色变体引用同一个 FrameTable, 帧表和 Texture2D 缓存不会重复创建.
var shared_character_mount_frame_table_by_character_name: Dictionary[String, Dictionary] = {}

# 角色 ID -> pet ID -> 颜色专属骑宠 FrameTable.
var specific_character_mount_frame_table_by_character_id: Dictionary[int, Dictionary] = {}

# 相对 assets 的无扩展名图集路径 -> FrameTable.
# common 和 item 都写入这个全局缓存, 避免配置加载器各自扫描资源目录.
var frame_table_by_atlas: Dictionary[String, FrameTable] = {}

# `common/...` 图集路径 -> FrameTable.
# assets/common 下每组同基名 PNG/.tpsheet 都是独立图集, common.sprite.yaml 按 atlas 字段选择.
var common_frame_table_by_name: Dictionary[String, FrameTable] = {}

# `item/...` 图集路径 -> FrameTable.
# 完整扫描结果用于 item.yaml, 8个 道具.武器.<类型>.yaml 和7个 item.equipment.<类型>.yaml 的引用校验与多余资源报告.
var item_frame_table_by_name: Dictionary[String, FrameTable] = {}

# `npc/...` 图集路径 -> FrameTable, 供任务等界面按 frame ID 使用独立静态 NPC 资源.
var npc_frame_table_by_name: Dictionary[String, FrameTable] = {}

# 通用 frame ID -> 所属 FrameTable.
# 业务只依赖原版 frame ID, 资源文件改名或帧迁移到其他图集时无需修改业务代码.
var _common_frame_table_by_frame_id: Dictionary[int, FrameTable] = {}

# 静态 NPC frame ID -> 所属 FrameTable. frame ID 在 assets/npc 全目录内必须唯一.
var _npc_frame_table_by_frame_id: Dictionary[int, FrameTable] = {}

# 宠物图鉴共用的单图集帧表, frame ID 由 pet.yaml 的 bestiary 字段引用.
var bestiary_pet_frame_table: FrameTable

# 统一加载当前 assets 下所有运行期动画资源.
# 当前包含宠物、角色、静态 NPC、通用精灵、宠物图鉴和道具图集; 每帧 offset 都内联在 `.tpsheet` sprite 中.
func load() -> void:
    pet_frame_table_by_sprite_id = _load_pet_resource_frames(Constants.ASSET_PET_DIR, "宠物")
    character_frame_table_by_id = _load_character_resource_frames(Constants.ASSET_CHARACTER_DIR, "角色")
    _load_character_mount_resource_frames(Constants.ASSET_CHARACTER_DIR, "角色骑宠")
    frame_table_by_atlas.clear()
    npc_frame_table_by_name = _load_named_resource_frame_tables(Constants.ASSET_NPC_DIR, "npc", "NPC静态精灵资源")
    common_frame_table_by_name = _load_named_resource_frame_tables(Constants.ASSET_COMMON_DIR, "common", "通用精灵资源")
    item_frame_table_by_name = _load_named_resource_frame_tables(Constants.ASSET_ITEM_DIR, "item", "道具精灵资源")
    _merge_named_frame_tables(common_frame_table_by_name)
    _merge_named_frame_tables(item_frame_table_by_name)
    _index_npc_frame_tables()
    _index_common_frame_tables()
    bestiary_pet_frame_table = common_frame_table_by_name.get(
        Constants.ASSET_BESTIARY_PET_RESOURCE_BASE,
        null
    ) as FrameTable
    assert(bestiary_pet_frame_table != null, "通用精灵资源缺少宠物图鉴: %s" % Constants.ASSET_BESTIARY_PET_RESOURCE_BASE)

func _index_npc_frame_tables() -> void:
    _npc_frame_table_by_frame_id.clear()
    for raw_frame_table in npc_frame_table_by_name.values():
        var frame_table := raw_frame_table as FrameTable
        for raw_frame_id in frame_table.frame_by_id.keys():
            var frame_id := int(raw_frame_id)
            var existing_frame_table := _npc_frame_table_by_frame_id.get(frame_id, null) as FrameTable
            assert(
                existing_frame_table == null,
                "NPC静态 frame ID 重复: frame=%d atlas=%s duplicate_atlas=%s" % [
                    frame_id,
                    existing_frame_table.resource_name if existing_frame_table != null else "",
                    frame_table.resource_name,
                ]
            )
            if existing_frame_table == null:
                _npc_frame_table_by_frame_id[frame_id] = frame_table

func _index_common_frame_tables() -> void:
    _common_frame_table_by_frame_id.clear()
    for raw_frame_table in common_frame_table_by_name.values():
        var frame_table := raw_frame_table as FrameTable
        for raw_frame_id in frame_table.frame_by_id.keys():
            var frame_id := int(raw_frame_id)
            var existing_frame_table := _common_frame_table_by_frame_id.get(frame_id, null) as FrameTable
            assert(
                existing_frame_table == null,
                "通用 frame ID 重复: frame=%d atlas=%s duplicate_atlas=%s" % [
                    frame_id,
                    existing_frame_table.resource_name if existing_frame_table != null else "",
                    frame_table.resource_name,
                ]
            )
            if existing_frame_table == null:
                _common_frame_table_by_frame_id[frame_id] = frame_table

func get_common_frame_table(frame_id: int) -> FrameTable:
    assert(frame_id > 0, "通用 frame ID 必须大于0: %d" % frame_id)
    return _common_frame_table_by_frame_id.get(frame_id, null) as FrameTable

func get_npc_frame_table(frame_id: int) -> FrameTable:
    assert(frame_id > 0, "NPC静态 frame ID 必须大于0: %d" % frame_id)
    return _npc_frame_table_by_frame_id.get(frame_id, null) as FrameTable

func get_frame_table(atlas_name: String) -> FrameTable:
    return frame_table_by_atlas.get(atlas_name, null) as FrameTable

func _merge_named_frame_tables(source: Dictionary[String, FrameTable]) -> void:
    for atlas_name in source.keys():
        assert(not frame_table_by_atlas.has(atlas_name), "图集路径重复: %s" % atlas_name)
        frame_table_by_atlas[atlas_name] = source[atlas_name]

# 扫描目录中的全部同基名 PNG/.tpsheet, 用于 combat 等包含多组资源分类的目录.
func _load_named_resource_frame_tables(asset_dir: String, relative_dir: String, label: String) -> Dictionary[String, FrameTable]:
    var frame_table_by_name: Dictionary[String, FrameTable] = {}
    var png_base_names: Dictionary[String, bool] = {}
    var file_names := _list_resource_file_names(asset_dir, label)
    file_names.sort()

    for file_name in file_names:
        if not file_name.ends_with(".png"):
            continue
        var resource_base := file_name.substr(0, file_name.length() - ".png".length())
        assert(not resource_base.is_empty(), "%s PNG 资源基名不能为空: %s" % [label, file_name])
        assert(not png_base_names.has(resource_base), "%s PNG 资源基名重复: %s" % [label, resource_base])
        png_base_names[resource_base] = true

    assert(not png_base_names.is_empty(), "%s目录没有加载到任何 PNG: %s" % [label, asset_dir])
    for resource_base in png_base_names.keys():
        var sheet_path := "%s/%s.tpsheet" % [asset_dir, resource_base]
        assert(FileAccess.file_exists(sheet_path), "%s资源不完整: base:%s missing:[tpsheet]" % [label, resource_base])
        if not FileAccess.file_exists(sheet_path):
            continue
        var atlas_name := "%s/%s" % [relative_dir, resource_base]
        frame_table_by_name[atlas_name] = _load_named_resource_frames(asset_dir, atlas_name, resource_base, label)

    for file_name in file_names:
        if not file_name.ends_with(".tpsheet"):
            continue
        var resource_base := file_name.substr(0, file_name.length() - ".tpsheet".length())
        assert(png_base_names.has(resource_base), "%s资源不完整: base:%s missing:[png]" % [label, resource_base])

    assert(frame_table_by_name.size() == png_base_names.size(), "%s资源组加载数量不一致: png:%d loaded:%d" % [label, png_base_names.size(), frame_table_by_name.size()])
    return frame_table_by_name

# 加载目录中固定基名的一组 PNG/.tpsheet, 用于单个通用精灵资源分类.
func _load_named_resource_frames(asset_dir: String, atlas_name: String, resource_base: String, label: String) -> FrameTable:
    var png_path := "%s/%s.png" % [asset_dir, resource_base]
    var sheet_path := "%s/%s.tpsheet" % [asset_dir, resource_base]
    assert(FileAccess.file_exists(png_path), "%s PNG 资源不存在: %s" % [label, png_path])
    assert(FileAccess.file_exists(sheet_path), "%s图集配置不存在: %s" % [label, sheet_path])

    var frame_table := FrameTable.new()
    frame_table.resource_id = 0
    frame_table.resource_name = atlas_name
    frame_table.atlas_path = png_path
    frame_table.frame_by_id = _load_texturepacker_frames(sheet_path, label)
    assert(not frame_table.frame_by_id.is_empty(), "%s图集没有可用帧: %s" % [label, sheet_path])
    return frame_table

# 扫描宠物资源目录, 文件名固定为 `{系别}.{宠物名}.{sprite_id}.png/.tpsheet`.
func _load_pet_resource_frames(asset_dir: String, label: String) -> Dictionary[int, FrameTable]:
    var frame_table_by_sprite_id: Dictionary[int, FrameTable] = {}
    var file_names := _list_resource_file_names(asset_dir, label)
    var png_data_by_base: Dictionary[String, Dictionary] = {}

    var sprite_ids: Dictionary[int, bool] = {}

    for current_file_name in file_names:
        if not current_file_name.ends_with(".png"):
            continue

        var resource_base := current_file_name.substr(0, current_file_name.length() - ".png".length())
        var resource_data := _parse_pet_resource_base(resource_base, label)
        if resource_data.is_empty():
            continue
        var pet_name := str(resource_data["pet_name"])
        var sprite_id := int(resource_data["sprite_id"])

        assert(not png_data_by_base.has(resource_base), "%s PNG 资源基名重复: %s" % [label, resource_base])

        assert(not sprite_ids.has(sprite_id), "%s PNG sprite ID 重复: %d" % [label, sprite_id])
        png_data_by_base[resource_base] = resource_data

        sprite_ids[sprite_id] = true

    for current_file_name in file_names:
        if not current_file_name.ends_with(".tpsheet"):
            continue

        var resource_base := current_file_name.substr(0, current_file_name.length() - ".tpsheet".length())
        assert(png_data_by_base.has(resource_base), "%s资源不完整: base:%s missing:[png]" % [label, resource_base])
        if not png_data_by_base.has(resource_base):
            continue

        var resource_data := png_data_by_base[resource_base] as Dictionary
        var pet_name := str(resource_data["pet_name"])
        var sprite_id := int(resource_data["sprite_id"])
        var frame_by_id := _load_texturepacker_frames("%s/%s" % [asset_dir, current_file_name], label)
        assert(not frame_by_id.is_empty(), "%s资源不完整: sprite:%d missing:[tpsheet]" % [label, sprite_id])

        var frame_table := FrameTable.new()
        frame_table.resource_id = sprite_id
        frame_table.resource_name = pet_name
        frame_table.atlas_path = "%s/%s.png" % [asset_dir, resource_base]
        frame_table.frame_by_id = frame_by_id
        frame_table_by_sprite_id[sprite_id] = frame_table

    assert(not png_data_by_base.is_empty(), "%s资源目录没有加载到任何 PNG: %s" % [label, asset_dir])
    for raw_resource_data in png_data_by_base.values():
        var resource_data := raw_resource_data as Dictionary
        var sprite_id := int(resource_data["sprite_id"])
        assert(frame_table_by_sprite_id.has(sprite_id), "%s资源不完整: sprite:%d missing:[tpsheet]" % [label, sprite_id])
    return frame_table_by_sprite_id

# 扫描角色资源目录, 文件名固定为 `{角色名}.{角色ID}.png/.tpsheet`.
func _load_character_resource_frames(asset_dir: String, label: String) -> Dictionary[int, FrameTable]:
    var frame_table_by_resource_id: Dictionary[int, FrameTable] = {}
    var file_names := _list_resource_file_names(asset_dir, label)

    var png_data_by_base: Dictionary[String, Dictionary] = {}
    var character_ids: Dictionary[int, bool] = {}
    for current_file_name in file_names:
        if not current_file_name.ends_with(".png"):
            continue

        var resource_base := current_file_name.substr(0, current_file_name.length() - ".png".length())
        if resource_base.split(".", false).size() != 2:
            continue
        var resource_data := _parse_character_resource_base(resource_base, label)
        if resource_data.is_empty():
            continue
        var character_id := int(resource_data["character_id"])

        assert(not png_data_by_base.has(resource_base), "%s PNG 资源基名重复: %s" % [label, resource_base])
        assert(not character_ids.has(character_id), "%s PNG 角色 ID 重复: %d" % [label, character_id])
        png_data_by_base[resource_base] = resource_data
        character_ids[character_id] = true

    for current_file_name in file_names:
        if not current_file_name.ends_with(".tpsheet"):
            continue

        var resource_base := current_file_name.substr(0, current_file_name.length() - ".tpsheet".length())
        if resource_base.split(".", false).size() != 2:
            continue
        assert(png_data_by_base.has(resource_base), "%s资源不完整: base:%s missing:[png]" % [label, resource_base])
        if not png_data_by_base.has(resource_base):
            continue
        var resource_data := png_data_by_base[resource_base] as Dictionary
        var character_name := str(resource_data["character_name"])
        var character_id := int(resource_data["character_id"])

        var frame_by_id := _load_texturepacker_frames("%s/%s" % [asset_dir, current_file_name], label)
        assert(not frame_by_id.is_empty(), "%s资源不完整: character:%d missing:[tpsheet]" % [label, character_id])
        var frame_table := FrameTable.new()
        frame_table.resource_id = character_id
        frame_table.resource_name = character_name
        frame_table.atlas_path = "%s/%s.png" % [asset_dir, resource_base]
        frame_table.frame_by_id = frame_by_id
        frame_table_by_resource_id[character_id] = frame_table

    assert(not png_data_by_base.is_empty(), "%s资源目录没有加载到任何 PNG: %s" % [label, asset_dir])
    for raw_resource_data in png_data_by_base.values():
        var resource_data := raw_resource_data as Dictionary
        var character_id := int(resource_data["character_id"])
        assert(frame_table_by_resource_id.has(character_id), "%s资源不完整: character:%d missing:[tpsheet]" % [label, character_id])
    return frame_table_by_resource_id

# 扫描角色骑宠资源目录.
# 三段名称 `{角色名}.{骑宠名}.{petID}` 是同名角色共用资源, 四段名称 `{角色名}.{角色ID}.{骑宠名}.{petID}` 是颜色专属资源.
func _load_character_mount_resource_frames(asset_dir: String, label: String) -> void:
    shared_character_mount_frame_table_by_character_name.clear()
    specific_character_mount_frame_table_by_character_id.clear()
    var file_names := _list_resource_file_names(asset_dir, label)
    var png_data_by_base: Dictionary[String, Dictionary] = {}

    for current_file_name in file_names:
        if not current_file_name.ends_with(".png"):
            continue
        var resource_base := current_file_name.substr(0, current_file_name.length() - ".png".length())
        var part_count := resource_base.split(".", false).size()
        if part_count != 3 and part_count != 4:
            continue
        var resource_data := _parse_character_mount_resource_base(resource_base, label)
        if resource_data.is_empty():
            continue
        assert(not png_data_by_base.has(resource_base), "%s PNG 资源基名重复: %s" % [label, resource_base])
        png_data_by_base[resource_base] = resource_data

    for current_file_name in file_names:
        if not current_file_name.ends_with(".tpsheet"):
            continue
        var resource_base := current_file_name.substr(0, current_file_name.length() - ".tpsheet".length())
        var part_count := resource_base.split(".", false).size()
        if part_count != 3 and part_count != 4:
            continue
        assert(png_data_by_base.has(resource_base), "%s资源不完整: base:%s missing:[png]" % [label, resource_base])
        if not png_data_by_base.has(resource_base):
            continue

        var resource_data := png_data_by_base[resource_base] as Dictionary
        var pet_id := int(resource_data["pet_id"])
        var mount_name := str(resource_data["mount_name"])
        var frame_by_id := _load_texturepacker_frames("%s/%s" % [asset_dir, current_file_name], label)
        assert(not frame_by_id.is_empty(), "%s资源没有可用帧: base:%s" % [label, resource_base])

        var frame_table := FrameTable.new()
        frame_table.resource_id = pet_id
        frame_table.resource_name = mount_name
        frame_table.atlas_path = "%s/%s.png" % [asset_dir, resource_base]
        frame_table.frame_by_id = frame_by_id
        if bool(resource_data["shared"]):
            _add_shared_character_mount_frame_table(
                str(resource_data["character_name"]),
                pet_id,
                frame_table
            )
        else:
            _add_specific_character_mount_frame_table(
                int(resource_data["character_id"]),
                pet_id,
                frame_table
            )

    assert(not png_data_by_base.is_empty(), "%s目录没有加载到任何 PNG: %s" % [label, asset_dir])
    var loaded_frame_table_count := 0
    for frame_table_by_pet_id in shared_character_mount_frame_table_by_character_name.values():
        loaded_frame_table_count += (frame_table_by_pet_id as Dictionary).size()
    for frame_table_by_pet_id in specific_character_mount_frame_table_by_character_id.values():
        loaded_frame_table_count += (frame_table_by_pet_id as Dictionary).size()
    assert(loaded_frame_table_count == png_data_by_base.size(), "%s存在缺少 tpsheet 的 PNG: png:%d sheet:%d" % [label, png_data_by_base.size(), loaded_frame_table_count])

func _add_shared_character_mount_frame_table(
    character_name: String,
    pet_id: int,
    frame_table: FrameTable
) -> void:
    var frame_table_by_pet_id := shared_character_mount_frame_table_by_character_name.get(character_name, {}) as Dictionary
    assert(not frame_table_by_pet_id.has(pet_id), "角色共用骑宠资源重复: character:%s pet:%d" % [character_name, pet_id])
    frame_table_by_pet_id[pet_id] = frame_table
    shared_character_mount_frame_table_by_character_name[character_name] = frame_table_by_pet_id

func _add_specific_character_mount_frame_table(
    character_id: int,
    pet_id: int,
    frame_table: FrameTable
) -> void:
    var frame_table_by_pet_id := specific_character_mount_frame_table_by_character_id.get(character_id, {}) as Dictionary
    assert(not frame_table_by_pet_id.has(pet_id), "角色专属骑宠资源重复: character:%d pet:%d" % [character_id, pet_id])
    frame_table_by_pet_id[pet_id] = frame_table
    specific_character_mount_frame_table_by_character_id[character_id] = frame_table_by_pet_id

# 初始化装配阶段把共用或专属资源解析成唯一 FrameTable; 运行时骑宠切换不再执行双索引查询.
func resolve_character_mount_frame_table(
    character_id: int,
    character_name: String,
    pet_id: int
) -> FrameTable:
    var shared_by_pet_id := shared_character_mount_frame_table_by_character_name.get(character_name, {}) as Dictionary
    var specific_by_pet_id := specific_character_mount_frame_table_by_character_id.get(character_id, {}) as Dictionary
    var shared_frame_table := shared_by_pet_id.get(pet_id, null) as FrameTable
    var specific_frame_table := specific_by_pet_id.get(pet_id, null) as FrameTable
    assert((shared_frame_table == null) != (specific_frame_table == null), "角色骑宠资源必须且只能匹配一份: character:%d name:%s pet:%d shared:%s specific:%s" % [character_id, character_name, pet_id, str(shared_frame_table != null), str(specific_frame_table != null)])
    if specific_frame_table != null:
        return specific_frame_table
    return shared_frame_table

func _list_resource_file_names(asset_dir: String, label: String) -> Array[String]:
    var file_names: Array[String] = []
    var dir := DirAccess.open(asset_dir)
    if dir == null:
        assert(false, "%s资源目录不存在或无法打开: %s" % [label, asset_dir])
        return file_names

    dir.list_dir_begin()
    var file_name := dir.get_next()
    while not file_name.is_empty():
        if not dir.current_is_dir():
            file_names.append(file_name)
        file_name = dir.get_next()
    dir.list_dir_end()
    return file_names

func _parse_pet_resource_base(resource_base: String, label: String) -> Dictionary:
    var name_parts := resource_base.split(".", false)
    assert(name_parts.size() == 3, "%s资源名称格式非法, 应为 {系别}.{宠物名}.{sprite_id}: %s" % [label, resource_base])
    if name_parts.size() != 3:
        return {}

    var family_name := str(name_parts[0])
    var pet_name := str(name_parts[1])
    var sprite_id_text := str(name_parts[2])
    assert(not family_name.is_empty(), "%s资源系别为空: %s" % [label, resource_base])
    assert(not pet_name.is_empty(), "%s资源宠物名称为空: %s" % [label, resource_base])
    assert(sprite_id_text.is_valid_int() and int(sprite_id_text) > 0, "%s资源 sprite ID 非法: %s" % [label, resource_base])
    if family_name.is_empty() or pet_name.is_empty() or not sprite_id_text.is_valid_int() or int(sprite_id_text) <= 0:
        return {}

    return {
        "family_name": family_name,
        "pet_name": pet_name,
        "sprite_id": int(sprite_id_text),
    }

func _parse_character_resource_base(resource_base: String, label: String) -> Dictionary:
    var name_parts := resource_base.split(".", false)
    assert(name_parts.size() == 2, "%s资源名称格式非法, 应为 {角色名}.{角色ID}: %s" % [label, resource_base])
    if name_parts.size() != 2:
        return {}

    var character_name := str(name_parts[0])
    var character_id_text := str(name_parts[1])
    assert(not character_name.is_empty(), "%s资源角色名为空: %s" % [label, resource_base])
    assert(character_id_text.is_valid_int() and Share.is_character_id(int(character_id_text)), "%s资源角色 ID 非法: %s" % [label, resource_base])
    if character_name.is_empty() or not character_id_text.is_valid_int() or not Share.is_character_id(int(character_id_text)):
        return {}

    return {
        "character_name": character_name,
        "character_id": int(character_id_text),
    }

func _parse_character_mount_resource_base(resource_base: String, label: String) -> Dictionary:
    var name_parts := resource_base.split(".", false)
    assert(name_parts.size() == 3 or name_parts.size() == 4, "%s资源名称格式非法, 应为 {角色名}.{骑宠名}.{petID} 或 {角色名}.{角色ID}.{骑宠名}.{petID}: %s" % [label, resource_base])
    if name_parts.size() != 3 and name_parts.size() != 4:
        return {}

    var character_name := str(name_parts[0])
    var shared := name_parts.size() == 3
    var character_id_text := "0" if shared else str(name_parts[1])
    var mount_name := str(name_parts[1] if shared else name_parts[2])
    var pet_id_text := str(name_parts[2] if shared else name_parts[3])
    assert(not character_name.is_empty(), "%s资源角色名称为空: %s" % [label, resource_base])
    assert(not mount_name.is_empty(), "%s资源骑宠名称为空: %s" % [label, resource_base])
    assert(shared or (character_id_text.is_valid_int() and Share.is_character_id(int(character_id_text))), "%s资源角色 ID 非法: %s" % [label, resource_base])
    assert(pet_id_text.is_valid_int() and Share.is_pet_id(int(pet_id_text)), "%s资源骑宠 ID 非法: %s" % [label, resource_base])
    if character_name.is_empty() or mount_name.is_empty():
        return {}
    if not shared and (not character_id_text.is_valid_int() or not Share.is_character_id(int(character_id_text))):
        return {}
    if not pet_id_text.is_valid_int() or not Share.is_pet_id(int(pet_id_text)):
        return {}
    return {
        "character_name": character_name,
        "character_id": int(character_id_text),
        "mount_name": mount_name,
        "pet_id": int(pet_id_text),
        "shared": shared,
    }

func _load_texturepacker_frames(sheet_path: String, label: String) -> Dictionary[int, TexturePackerFrame]:
    var sheet_file := FileAccess.open(sheet_path, FileAccess.READ)
    if sheet_file == null:
        assert(false, "无法读取%s图集配置: %s" % [label, sheet_path])
        return {} as Dictionary[int, TexturePackerFrame]

    var parsed_sheet = JSON.parse_string(sheet_file.get_as_text())
    sheet_file.close()
    if not (parsed_sheet is Dictionary):
        assert(false, "%s图集配置不是有效 JSON: %s" % [label, sheet_path])
        return {} as Dictionary[int, TexturePackerFrame]

    var frame_by_id: Dictionary[int, TexturePackerFrame] = {}
    var parsed_sheet_data := parsed_sheet as Dictionary
    var raw_textures = parsed_sheet_data.get("textures", [])
    assert(raw_textures is Array and raw_textures.size() == 1, "%s图集配置必须只有一个 texture: %s" % [label, sheet_path])
    if not (raw_textures is Array) or raw_textures.size() != 1:
        return frame_by_id
    for sheet in raw_textures as Array:
        if not (sheet is Dictionary):
            continue
        var sheet_data := sheet as Dictionary
        var expected_image_name := sheet_path.get_file().trim_suffix(".tpsheet") + ".png"
        var actual_image_name := str(sheet_data.get("image", "")).get_file()
        assert(actual_image_name == expected_image_name, "%s图集 image 引用错误: path=%s expected=%s actual=%s" % [label, sheet_path, expected_image_name, actual_image_name])

        for raw_frame in sheet_data.get("sprites", []):
            if not (raw_frame is Dictionary):
                continue
            var raw_frame_data := raw_frame as Dictionary

            # `.tpsheet` sprite 统一使用 `frameid` JSON 数字, Godot 解析后必须是整数值.
            var raw_frame_id = raw_frame_data.get("frameid", null)
            assert(raw_frame_id is float, "%s图集 frameid 必须是 JSON 数字: path=%s value=%s" % [label, sheet_path, str(raw_frame_id)])
            if not (raw_frame_id is float):
                continue
            var numeric_frame_id := raw_frame_id as float
            var frame_id := int(numeric_frame_id)
            assert(numeric_frame_id == float(frame_id), "%s图集 frameid 必须是整数值: path=%s value=%s" % [label, sheet_path, str(raw_frame_id)])
            if numeric_frame_id != float(frame_id):
                continue
            assert(frame_id > 0, "%s图集帧 ID 必须大于0: path=%s value=%d" % [label, sheet_path, frame_id])
            if frame_id <= 0:
                continue
            assert(not frame_by_id.has(frame_id), "%s图集帧 ID 重复: path=%s frame=%d" % [label, sheet_path, frame_id])
            var region_data = raw_frame_data.get("region", {})
            var margin_data = raw_frame_data.get("margin", {})
            assert(region_data is Dictionary, "%s图集帧 region 非法: path=%s frame=%d" % [label, sheet_path, frame_id])
            assert(margin_data is Dictionary, "%s图集帧 margin 非法: path=%s frame=%d" % [label, sheet_path, frame_id])

            var margin_rect := _rect_from_texturepacker_data(margin_data as Dictionary)
            var offset := Vector2i.ZERO
            if raw_frame_data.has("offset"):
                var offset_data = raw_frame_data.get("offset")
                assert(offset_data is Array and offset_data.size() == 2, "%s图集内联 offset 格式非法, 必须是 [x, y] 两项数组: path=%s frame=%d" % [label, sheet_path, frame_id])
                offset = Vector2i(int(offset_data[0]), int(offset_data[1]))
            var frame := TexturePackerFrame.new()
            frame.region = _rect_from_texturepacker_data(region_data as Dictionary)
            # `.tpsheet` 的 offset 表示裁剪帧左上角相对锚点的偏移, margin 是 TexturePacker 对裁剪透明边缘的补偿.
            # 运行期改用更直观的 anchor_position: 锚点在当前裁剪帧内部的位置.
            var frame_top_left_from_anchor := Vector2(offset.x, offset.y) + margin_rect.position
            frame.anchor_position = -frame_top_left_from_anchor
            frame_by_id[frame_id] = frame

    return frame_by_id

func _rect_from_texturepacker_data(data: Dictionary) -> Rect2:
    return Rect2(
        float(data.get("x", 0)),
        float(data.get("y", 0)),
        float(data.get("w", 0)),
        float(data.get("h", 0))
    )
