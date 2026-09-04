@tool
class_name MakePetAssetCatalog
extends AssetsConfig

var _bestiary_icon_by_frame_id: Dictionary[int, Texture2D] = {}
var _bestiary_atlas_image: Image

# 动画预览只扫描宠物PNG和tpsheet; 图鉴下拉另行加载固定宠物图鉴, 仍不扫描角色、道具和其他通用图集.
func load_pet_assets() -> void:
    pet_frame_table_by_sprite_id = _load_pet_resource_frames(
        Constants.ASSET_PET_DIR,
        "宠物编辑器资源"
    )

# 图鉴下拉只加载固定的宠物图鉴图集, 不扫描其他通用资源.
func load_bestiary_assets() -> void:
    var resource_base := Constants.ASSET_BESTIARY_PET_RESOURCE_BASE.get_file()
    bestiary_pet_frame_table = _load_named_resource_frames(
        Constants.ASSET_COMMON_DIR,
        Constants.ASSET_BESTIARY_PET_RESOURCE_BASE,
        resource_base,
        "宠物编辑器图鉴资源"
    )
    _bestiary_icon_by_frame_id.clear()
    _bestiary_atlas_image = bestiary_pet_frame_table.get_atlas().get_image()

func get_pet_frame_table(sprite_id: int) -> AssetsConfig.FrameTable:
    return pet_frame_table_by_sprite_id.get(sprite_id, null) as AssetsConfig.FrameTable

func get_bestiary_frame_ids() -> Array[int]:
    var result: Array[int] = []
    if bestiary_pet_frame_table == null:
        return result
    for raw_frame_id in bestiary_pet_frame_table.frame_by_id.keys():
        result.append(int(raw_frame_id))
    result.sort()
    return result

func get_bestiary_icon(frame_id: int) -> Texture2D:
    if bestiary_pet_frame_table == null:
        return null
    var cached := _bestiary_icon_by_frame_id.get(frame_id, null) as Texture2D
    if cached != null:
        return cached
    var frame := bestiary_pet_frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame
    if frame == null:
        return null
    if _bestiary_atlas_image == null:
        return null
    var frame_image := _bestiary_atlas_image.get_region(Rect2i(frame.region))
    var target_width := 48
    var target_height := maxi(1, roundi(
        float(frame_image.get_height()) * target_width / frame_image.get_width()
    ))
    frame_image.resize(target_width, target_height, Image.INTERPOLATE_NEAREST)
    var texture := ImageTexture.create_from_image(frame_image)
    _bestiary_icon_by_frame_id[frame_id] = texture
    return texture
