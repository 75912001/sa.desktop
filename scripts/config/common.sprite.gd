class_name ConfigCommonSprite
extends RefCounted

# 读取 common.sprite.yaml 中的通用精灵播放序列.
# load() 校验 ID、atlas 和帧序列结构, check() 再确认每个帧号存在于指定资源分类.

class Entry extends RefCounted:
    var id: int
    # atlas 是相对 assets 的 `common/...` 无扩展名路径.
    var atlas_name: String
    # Array[int] 中的 int 是所选 .tpsheet 的 frameid. 动画通用精灵默认按8 FPS播放,
    # 受击火花和暴击星星由表现控制器按60Hz逐项消费, 中毒序列同样以60Hz播放;
    # 战斗数值等静态帧组由业务按索引取帧.
    var frame_ids: Array[int] = []
    # assemble() 挂载已校验的资源表, 播放器由条目取得正确 atlas 和帧索引.
    var frame_table: AssetsConfig.FrameTable
    # 静态界面图片按需构造一次 AtlasTexture, 避免设置窗口重建时重复分配.
    var static_texture: AtlasTexture

    func get_atlas() -> Texture2D:
        assert(frame_table != null, "通用精灵资源尚未装配: sprite=%d atlas=%s" % [id, atlas_name])
        return frame_table.get_atlas() if frame_table != null else null

# 特效 ID -> 播放序列.
var _by_id: Dictionary[int, Entry] = {}

func load() -> void:
    _by_id.clear()
    var config_data := ConfigManager.load_yaml(Constants.CONFIG_COMMON_SPRITE_PATH)
    assert(config_data.has("sprite"), "通用精灵配置缺少 sprite 段: %s" % Constants.CONFIG_COMMON_SPRITE_PATH)
    var raw_entries = config_data.get("sprite", [])
    assert(raw_entries is Array, "通用精灵配置 sprite 段不是数组: %s" % Constants.CONFIG_COMMON_SPRITE_PATH)
    assert(not (raw_entries as Array).is_empty(), "通用精灵配置没有可用条目: %s" % Constants.CONFIG_COMMON_SPRITE_PATH)

    for raw_entry in raw_entries:
        assert(raw_entry is Dictionary, "通用精灵配置条目须为对象: %s" % Constants.CONFIG_COMMON_SPRITE_PATH)
        if not (raw_entry is Dictionary):
            continue
        var entry_data := raw_entry as Dictionary
        assert(entry_data.has("id"), "通用精灵配置条目缺少 id: %s" % Constants.CONFIG_COMMON_SPRITE_PATH)
        assert(entry_data.has("value"), "通用精灵配置条目缺少 value: %s" % Constants.CONFIG_COMMON_SPRITE_PATH)

        var sprite_id := int(entry_data.get("id", 0))
        assert(sprite_id > 0, "通用精灵 ID 必须大于0: %d" % sprite_id)
        assert(not _by_id.has(sprite_id), "通用精灵 ID 重复: %d" % sprite_id)
        assert(entry_data.has("atlas"), "通用精灵配置条目缺少 atlas: sprite=%d" % sprite_id)
        var raw_atlas_name = entry_data.get("atlas", null)
        assert(raw_atlas_name is String, "通用精灵 atlas 必须是字符串: sprite=%d atlas=%s" % [sprite_id, str(raw_atlas_name)])
        if not (raw_atlas_name is String):
            continue
        var atlas_name := str(raw_atlas_name)
        assert(_is_valid_atlas_path(atlas_name), "通用精灵 atlas 路径无效: sprite=%d atlas=%s" % [sprite_id, atlas_name])
        if not _is_valid_atlas_path(atlas_name):
            continue
        var raw_frame_ids = entry_data.get("value", [])
        assert(raw_frame_ids is Array, "通用精灵 value 必须是数组: sprite=%d" % sprite_id)
        if not (raw_frame_ids is Array):
            continue
        assert(not (raw_frame_ids as Array).is_empty(), "通用精灵帧序列不能为空: sprite=%d" % sprite_id)

        var entry := Entry.new()
        entry.id = sprite_id
        entry.atlas_name = atlas_name
        for raw_frame_id in raw_frame_ids:
            assert(raw_frame_id is int, "通用精灵帧号必须是整数: sprite=%d value=%s" % [sprite_id, str(raw_frame_id)])
            var frame_id := int(raw_frame_id)
            assert(frame_id > 0, "通用精灵帧号必须大于0: sprite=%d frame=%d" % [sprite_id, frame_id])
            entry.frame_ids.append(frame_id)
        _by_id[sprite_id] = entry

    assert(not _by_id.is_empty(), "通用精灵配置没有解析到任何条目: %s" % Constants.CONFIG_COMMON_SPRITE_PATH)

func check(assets_config: AssetsConfig) -> void:
    assert(assets_config != null, "通用精灵资源管理器不能为空.")
    assert(not assets_config.common_frame_table_by_name.is_empty(), "通用精灵资源分类未加载.")
    if assets_config.common_frame_table_by_name.is_empty():
        return
    for sprite_id in _by_id.keys():
        var entry := _by_id[sprite_id] as Entry
        var frame_table := assets_config.get_frame_table(entry.atlas_name)
        assert(frame_table != null, "通用精灵引用了不存在的资源分类: sprite=%d atlas=%s" % [entry.id, entry.atlas_name])
        if frame_table == null:
            continue
        for frame_id in entry.frame_ids:
            assert(frame_table.frame_by_id.has(frame_id), "通用精灵引用了图集中不存在的帧: sprite=%d atlas=%s frame=%d" % [entry.id, entry.atlas_name, frame_id])

func assemble(assets_config: AssetsConfig) -> void:
    assert(assets_config != null and not assets_config.common_frame_table_by_name.is_empty(), "通用精灵资源未通过校验.")
    for sprite_id in _by_id.keys():
        var entry := _by_id[sprite_id] as Entry
        entry.frame_table = assets_config.get_frame_table(entry.atlas_name)
        assert(entry.frame_table != null, "通用精灵资源装配失败: sprite=%d atlas=%s" % [entry.id, entry.atlas_name])

func has_id(sprite_id: int) -> bool:
    return _by_id.has(sprite_id)

func get_by_id(sprite_id: int) -> Entry:
    return _by_id.get(sprite_id, null) as Entry

func _is_valid_atlas_path(atlas_name: String) -> bool:
    if atlas_name.is_empty() or atlas_name != atlas_name.strip_edges() or not atlas_name.begins_with("common/"):
        return false
    if atlas_name.contains("\\") or atlas_name.contains(":") or atlas_name.ends_with("/"):
        return false
    var lower_name := atlas_name.to_lower()
    if lower_name.ends_with(".png") or lower_name.ends_with(".tpsheet"):
        return false
    for segment in atlas_name.split("/", true):
        if segment.is_empty() or segment == "." or segment == "..":
            return false
    return true

# 返回只包含一帧的通用精灵纹理, 供按钮等静态界面控件直接使用.
func get_static_texture_by_id(sprite_id: int) -> AtlasTexture:
    var entry := get_by_id(sprite_id)
    assert(entry != null, "静态通用精灵配置不存在: sprite=%d" % sprite_id)
    if entry == null:
        return null
    assert(entry.frame_ids.size() == 1, "静态通用精灵必须只包含一帧: sprite=%d frames=%d" % [sprite_id, entry.frame_ids.size()])
    if entry.frame_ids.size() != 1:
        return null
    if entry.static_texture != null:
        return entry.static_texture

    var frame_id := entry.frame_ids[0]
    var frame := entry.frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame
    assert(frame != null, "静态通用精灵帧不存在: sprite=%d frame=%d" % [sprite_id, frame_id])
    if frame == null:
        return null
    var texture := AtlasTexture.new()
    texture.atlas = entry.get_atlas()
    texture.region = frame.region
    entry.static_texture = texture
    return entry.static_texture
