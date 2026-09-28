@tool
class_name MakeArmorPreviews
extends AssetsConfig

var last_error := ""
var _texture_by_path: Dictionary = {}
var _frame_table_by_name: Dictionary = {}

# 图片按原工作簿锚点迁移, 索引只按确实对应的帧 ID 查找.
# 同一路径的图片共享缓存; 不从相邻记录、分类或文件排序猜测图片.
func get_texture(catalog: MakeArmorCatalog, frame_id: String) -> Texture2D:
    var resource: Dictionary = catalog.data.get("frames", {}).get(frame_id, {})
    if resource.has("atlas"):
        return _get_atlas_texture(str(resource["atlas"]), int(frame_id))
    var path := str(resource.get("path", ""))
    if path.is_empty():
        last_error = "帧 %s 没有对应图片." % frame_id
        return null
    if _texture_by_path.has(path):
        last_error = ""
        return _texture_by_path[path] as Texture2D
    if not FileAccess.file_exists(path):
        last_error = "装备图片不存在: %s" % path
        return null
    var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
    if texture == null:
        last_error = "装备图片无法读取: %s" % path
        return null
    _texture_by_path[path] = texture
    last_error = ""
    return texture

func clear() -> void:
    _texture_by_path.clear()
    _frame_table_by_name.clear()
    last_error = ""

func validate_all(catalog: MakeArmorCatalog) -> Dictionary:
    if catalog == null or catalog.data.is_empty():
        return {"error": "装备目录尚未加载."}
    return _validate_frame_ids(catalog, catalog.data["frames"].keys())

# 保存RAW只校验已发布记录引用的图片, 草稿和删除后遗留的孤立帧索引不阻止保存.
func validate_published_references(catalog: MakeArmorCatalog) -> Dictionary:
    if catalog == null or catalog.data.is_empty():
        return {"error": "装备目录尚未加载."}
    var referenced_frame_ids: Dictionary = {}
    for record in catalog.get_records():
        if str((record as Dictionary).get("status", "draft")) != "published":
            continue
        var frame_id := MakeArmorCatalog.value_text((record as Dictionary).get("values", {}).get("帧ID"))
        if not frame_id.is_empty() and catalog.data["frames"].has(frame_id):
            referenced_frame_ids[frame_id] = true
    return _validate_frame_ids(catalog, referenced_frame_ids.keys())

func _validate_frame_ids(catalog: MakeArmorCatalog, frame_ids: Array) -> Dictionary:
    var checked: Dictionary = {}
    var atlas_frames := 0
    for frame_id in frame_ids:
        var resource: Dictionary = catalog.data["frames"][frame_id]
        if resource.has("atlas"):
            var atlas_texture := get_texture(catalog, str(frame_id))
            if atlas_texture == null or atlas_texture.get_image() == null:
                return {"error": last_error}
            atlas_frames += 1
            continue
        var path := str(resource["path"])
        if checked.has(path):
            continue
        if not FileAccess.file_exists(path):
            return {"error": "装备图片不存在: %s" % path}
        if FileAccess.get_sha256(path) != str(resource["sha256"]):
            return {"error": "装备图片与迁移哈希不一致: %s" % path}
        var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
        var source := texture.get_image() if texture != null else null
        if source == null or source.is_empty():
            return {"error": "装备图片无法解码: %s" % path}
        checked[path] = true
    return {
        "images": checked.size(), "frames": frame_ids.size(),
        "atlasFrames": atlas_frames, "atlases": _frame_table_by_name.size(),
    }

# 已打包帧复用运行时 AssetsConfig 的解析器, 与武器插件采用同一帧结构.
# 这里只按目录中声明的图集加载, 不触发整个游戏的配置或资源初始化.
func _get_atlas_texture(atlas_name: String, frame_id: int) -> AtlasTexture:
    var cache_key := "%s:%d" % [atlas_name, frame_id]
    if _texture_by_path.has(cache_key):
        last_error = ""
        return _texture_by_path[cache_key] as AtlasTexture
    var frame_table := _frame_table_by_name.get(atlas_name) as AssetsConfig.FrameTable
    if frame_table == null:
        var base_path := "res://assets/" + atlas_name
        if not FileAccess.file_exists(base_path + ".png") or not FileAccess.file_exists(base_path + ".tpsheet"):
            last_error = "装备图集资源不完整: %s" % atlas_name
            return null
        frame_table = _load_named_resource_frames(
            "res://assets/item", atlas_name, atlas_name.get_file(), "装备编辑器图集"
        )
        _frame_table_by_name[atlas_name] = frame_table
    var frame := frame_table.frame_by_id.get(frame_id) as TexturePackerFrame
    if frame == null:
        last_error = "图集 %s 缺少帧 %d." % [atlas_name, frame_id]
        return null
    var texture := AtlasTexture.new()
    texture.atlas = frame_table.get_atlas()
    texture.region = frame.region
    _texture_by_path[cache_key] = texture
    last_error = ""
    return texture
