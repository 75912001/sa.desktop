@tool
class_name MakeWeaponAssetCatalog
extends AssetsConfig

var last_error := ""
var _texture_by_key: Dictionary = {}

# 武器编辑器只扫描 assets/item, 不触发宠物、角色和地图资源的全量加载.
# atlas 名称仍复用运行时 AssetsConfig 的 TexturePacker 解析与帧结构.
func load_weapon_assets() -> Error:
    item_frame_table_by_name = _load_named_resource_frame_tables(
        Constants.ASSET_ITEM_DIR,
        "item",
        "武器编辑器道具资源"
    )
    _texture_by_key.clear()
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        var atlas_name := MakeWeaponSchema.atlas_name(weapon_type)
        if not item_frame_table_by_name.has(atlas_name):
            last_error = "缺少武器图集: %s" % atlas_name
            return ERR_FILE_NOT_FOUND
    last_error = ""
    return OK

func has_frame(weapon_type: String, frame_id: int) -> bool:
    var frame_table := get_weapon_frame_table(weapon_type)
    return frame_table != null and frame_table.frame_by_id.has(frame_id)

func get_weapon_frame_table(weapon_type: String) -> AssetsConfig.FrameTable:
    return item_frame_table_by_name.get(
        MakeWeaponSchema.atlas_name(weapon_type),
        null
    ) as AssetsConfig.FrameTable

func get_texture(weapon_type: String, frame_id: int) -> AtlasTexture:
    var cache_key := "%s:%d" % [weapon_type, frame_id]
    var cached := _texture_by_key.get(cache_key, null) as AtlasTexture
    if cached != null:
        return cached
    var frame_table := get_weapon_frame_table(weapon_type)
    if frame_table == null:
        return null
    var frame := frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame
    if frame == null:
        return null
    var texture := AtlasTexture.new()
    texture.atlas = frame_table.get_atlas()
    texture.region = frame.region
    _texture_by_key[cache_key] = texture
    return texture
