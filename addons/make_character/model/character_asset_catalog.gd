@tool
class_name MakeCharacterAssetCatalog
extends AssetsConfig

# 角色编辑器只扫描角色本体和角色骑宠资源. PNG 仍由 FrameTable 按需加载,
# 打开编辑器时只解析 `.tpsheet` 并建立可用于严格校验的帧索引.
func load_character_assets() -> void:
    character_frame_table_by_id = _load_character_resource_frames(
        Constants.ASSET_CHARACTER_DIR,
        "角色编辑器本体资源"
    )
    _load_character_mount_resource_frames(
        Constants.ASSET_CHARACTER_DIR,
        "角色编辑器骑宠资源"
    )

func get_character_frame_table(character_id: int) -> AssetsConfig.FrameTable:
    return character_frame_table_by_id.get(character_id, null) as AssetsConfig.FrameTable

# 编辑中允许引用暂时不完整, 因此这里不用运行时带 assert 的解析入口.
# 只有共享和专属索引恰好命中一个时才返回可预览资源, 其余情况交给校验器集中报告.
func get_mount_frame_table(
    character_id: int,
    character_name: String,
    pet_id: int
) -> AssetsConfig.FrameTable:
    var shared := (
        shared_character_mount_frame_table_by_character_name.get(character_name, {}) as Dictionary
    ).get(pet_id, null) as AssetsConfig.FrameTable
    var specific := (
        specific_character_mount_frame_table_by_character_id.get(character_id, {}) as Dictionary
    ).get(pet_id, null) as AssetsConfig.FrameTable
    if (shared == null) == (specific == null):
        return null
    return specific if specific != null else shared

func get_mount_pet_ids(character_id: int, character_name: String) -> Array[int]:
    var ids: Dictionary = {}
    var shared := shared_character_mount_frame_table_by_character_name.get(
        character_name, {}
    ) as Dictionary
    var specific := specific_character_mount_frame_table_by_character_id.get(
        character_id, {}
    ) as Dictionary
    for raw_pet_id in shared.keys():
        if not specific.has(raw_pet_id):
            ids[int(raw_pet_id)] = true
    for raw_pet_id in specific.keys():
        if not shared.has(raw_pet_id):
            ids[int(raw_pet_id)] = true
    var result: Array[int] = []
    for raw_pet_id in ids.keys():
        result.append(int(raw_pet_id))
    result.sort()
    return result
