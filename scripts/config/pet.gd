class_name ConfigPet
extends RefCounted

# 统一读取 config/pet.yaml 的宠物配置.
# 这个类使用 Godot YAML 插件解析 YAML, 只加载 pet.<系别>[] 中的宠物主体数据.
# 技能定义由 ConfigSkill 读取 config/技能.yaml, 本类只保存每个宠物的技能槽位 ID.
# pet.<系别>[] 中的条目会被转换为 Entry, 调用方通过 get_by_id(id) 取得结构化字段, 不需要再手动从 Dictionary 里猜 key.

# 宠物某个方向和动作组合下的播放缓存, 数据来自 config/pet.sprite.yaml.
# key 由 Entry.direction_action_frames 使用 Vector2i(direction, action) 直接定位.
class PlayInfo extends RefCounted:
    # Array[int] 中的 int 表示 pet.sprite.yaml 动作帧表里的 frame_id, ids 顺序就是播放顺序.
    var ids: Array[int] = []
    # 原版客户端逐动作播放帧率; 同一动作的八个方向共用该值.
    var frames_per_second: float
    # 攻击动作保存无条件动作声音和条件命中声音的 1-based 帧位置及原版音效 ID.
    # 非攻击动作的四个声音与命中数组都保持为空.
    var attack_action_sound_frame_numbers: Array[int] = []
    var attack_action_sound_ids: Array[int] = []
    var walk_action_sound_frame_numbers: Array[int] = []
    var walk_action_sound_ids: Array[int] = []
    var attack_impact_frame_numbers: Array[int] = []
    var attack_impact_sound_ids: Array[int] = []

# 宠物配置条目.
# 字段名称尽量贴近 config/pet.yaml 和服务端配置管理器, 这样迁移字段或对照配置时不用在多套命名之间转换.
class Entry extends RefCounted:
    var id: int
    var name: String
    var family_name: String
    var sprite_id: int
    var bestiary_frame_id: int
    var rarity: int
    var growth_attribute_id: int
    var growth_attribute: ConfigGrowthAttribute.Entry
    # Array[int] 固定按 Constants.ELEMENT_ORDER 的 proto 元素枚举顺序保存元素百分比, 方便运行期按下标直接读取.
    var elemental: Array[int] = []
    # 默认成长属性的只读兼容视图, 均在assemble阶段由growth_attribute挂接.
    var attribute: ConfigGrowthAttribute.AttributeEntry
    var panel_reference: ConfigGrowthAttribute.PanelReferenceEntry
    # Array[int] 中的 int 表示技能 ID, 0 表示空技能槽位.
    var skill_slots: Array[int] = []
    # Vector2i(direction, action) -> PlayInfo.
    # Vector2i.x 是 proto AssetDirection 枚举值, Vector2i.y 是 proto PetAction 枚举值.
    # 宠物资源要求每个方向和动作组合都存在, 因此播放缓存可直接定位帧号表.
    var direction_action_frames: Dictionary[Vector2i, PlayInfo] = {}
    # frame_id -> TexturePackerFrame.
    # Dictionary[int, TexturePackerFrame] 的 int 表示 YAML 动画帧表引用的 frame_id.
    # 这是 `.tpsheet` 的 region/margin/offset 合成后的帧索引.
    # Entry 直接持有这份索引引用, PlayInfo 保存帧号序列、攻击动作声音和命中表现配置, 不复制每帧 TexturePackerFrame.
    var frame_by_id: Dictionary[int, TexturePackerFrame] = {}
    # AssetsConfig 从复合宠物文件名读取的真实 PNG 路径, 避免再按业务宠物 ID 拼接文件名.
    var atlas_path: String
    var atlas: Texture2D
    var bestiary_texture: AtlasTexture

    func get_play_info(direction: int, action: int) -> PlayInfo:
        var play_key := Vector2i(direction, action)
        return direction_action_frames[play_key] as PlayInfo

# 宠物 ID -> Entry.
# Dictionary[int, Entry] 的 int 表示 config/pet.yaml 中 pet 段的宠物 ID.
# 这是主缓存, 调用方通过 get_by_id(id) 取得结构化宠物配置.
var _by_id: Dictionary[int, Entry] = {}

# 图鉴按 pet.yaml 声明顺序仅保存配置了 bestiary 的宠物, 允许多个宠物复用同一帧.
var _bestiary_pet_ids: Array[int] = []

# 配置管理流程的第一步.
# 读取 YAML 并建立宠物 ID 索引.
# 资源帧表已由 AssetsConfig 统一加载; 本函数只解析宠物基础字段和 sprite ID 引用.
func load() -> void:
    var config_data := ConfigManager.load_yaml(Constants.CONFIG_PET_PATH)

    # pet 段按系别保存宠物数组; 加载时保持配置中的系别和宠物声明顺序并展开为 ID 索引.
    # 每条记录会保存所属 family_name 并转换成 Entry, 供战斗单位和动画构建器按 ID 读取.
    assert(config_data.has("pet"), "宠物配置缺少 pet 段: %s" % Constants.CONFIG_PET_PATH)
    var raw_pet_families = config_data.get("pet", {})
    assert(raw_pet_families is Dictionary, "宠物配置 pet 段不是系别对象: %s" % Constants.CONFIG_PET_PATH)
    var pet_families := raw_pet_families as Dictionary
    assert(not pet_families.is_empty(), "宠物配置 pet 段为空: %s" % Constants.CONFIG_PET_PATH)

    var raw_pets: Array = []
    var raw_pet_family_names: Array[String] = []
    for raw_family_name in pet_families.keys():
        var family_name := str(raw_family_name)
        assert(not family_name.is_empty(), "宠物系别名称为空: %s" % Constants.CONFIG_PET_PATH)
        assert(family_name == family_name.strip_edges(), "宠物系别名称首尾不能包含空白: %s" % family_name)

        var raw_family_pets = pet_families[raw_family_name]
        assert(raw_family_pets is Array, "宠物系别配置不是数组: family:%s" % family_name)
        var family_pets := raw_family_pets as Array
        assert(not family_pets.is_empty(), "宠物系别没有配置宠物: family:%s" % family_name)
        for pet_item in family_pets:
            raw_pets.append(pet_item)
            raw_pet_family_names.append(family_name)

    for pet_index in range(raw_pets.size()):
        var pet_item = raw_pets[pet_index]
        assert(pet_item is Dictionary, "宠物配置条目须为对象: %s" % Constants.CONFIG_PET_PATH)
        var pet_data := pet_item as Dictionary

        var entry := Entry.new()
        entry.id = int(pet_data.get("id", 0))
        assert(Share.is_pet_id(entry.id), "宠物ID超出范围: %d" % entry.id)

        assert(not _by_id.has(entry.id), "宠物ID重复: %d" % entry.id)

        entry.name = str(pet_data.get("name", ""))
        assert(not entry.name.is_empty(), "宠物名称为空: ID:%d" % entry.id)
        entry.family_name = raw_pet_family_names[pet_index]
        entry.sprite_id = _parse_non_negative_int(pet_data.get("sprite", null), "宠物 sprite ID 非法: ID:%d" % entry.id)
        assert(entry.sprite_id > 0, "宠物 sprite ID 必须大于0: ID:%d sprite:%d" % [entry.id, entry.sprite_id])
        if pet_data.has("bestiary"):
            entry.bestiary_frame_id = _parse_non_negative_int(pet_data["bestiary"], "宠物 bestiary 帧 ID 非法: ID:%d" % entry.id)
            assert(entry.bestiary_frame_id > 0, "宠物 bestiary 帧 ID 必须大于0: ID:%d frame:%d" % [entry.id, entry.bestiary_frame_id])
            _bestiary_pet_ids.append(entry.id)

        entry.rarity = int(pet_data.get("rarity", 0))
        assert(entry.rarity >= GPB.PetRarity.PetRarity_Common and entry.rarity <= GPB.PetRarity.PetRarity_Mythic, "宠物稀有度非法: ID:%d rarity:%d" % [entry.id, entry.rarity])

        entry.growth_attribute_id = _parse_positive_int(
            pet_data.get("growthAttributeId", null),
            "宠物 growthAttributeId 非法: ID:%d" % entry.id
        )

        assert(pet_data.has("skill"), "宠物 skill 缺失: ID:%d" % entry.id)
        var skill_slots = pet_data.get("skill", [])
        assert(skill_slots is Array, "宠物 skill 须为数组: ID:%d" % entry.id)
        var skill_slot_values := skill_slots as Array
        assert(not skill_slot_values.is_empty(), "宠物 skill 须大于 0 个槽位: ID:%d" % entry.id)
        for skill_slot in skill_slot_values:
            entry.skill_slots.append(_parse_skill_slot(skill_slot, entry.id))

        _by_id[entry.id] = entry
    assert(not _by_id.is_empty(), "宠物配置中没有解析到 pet 数据: %s" % Constants.CONFIG_PET_PATH)

# 配置管理流程的第二步.
# check() 只处理跨配置表, 跨管理器或配置到资源索引的关系.
# 宠物技能槽位和 sprite ID 属于跨配置文件引用, 在这里统一校验.
func check(skill: ConfigSkill, pet_sprite, growth_attribute: ConfigGrowthAttribute) -> void:
    assert(skill != null, "技能配置管理器不能为空.")
    assert(pet_sprite != null, "宠物动画配置管理器不能为空.")
    assert(growth_attribute != null, "成长属性配置管理器不能为空.")
    var bestiary_frame_table := ConfigManager.get_shared().assets.bestiary_pet_frame_table
    assert(bestiary_frame_table != null, "宠物图鉴帧表不能为空.")
    for pet_id in _by_id.keys():
        var entry := _by_id[pet_id] as Entry
        assert(entry != null, "宠物配置缓存类型非法: pet:%d" % int(pet_id))
        assert(growth_attribute.has_id(entry.growth_attribute_id), "宠物引用了不存在的成长属性: pet:%d growthAttribute:%d" % [entry.id, entry.growth_attribute_id])
        assert(pet_sprite.has_id(entry.sprite_id), "宠物引用了不存在的动画配置: pet:%d sprite:%d" % [entry.id, entry.sprite_id])
        # 只有声明了 bestiary 的条目才进入宠物图鉴, 并在 check 阶段校验共享静态图集引用.
        if entry.bestiary_frame_id > 0:
            assert(bestiary_frame_table.frame_by_id.has(entry.bestiary_frame_id), "宠物引用了不存在的图鉴帧: pet:%d frame:%d" % [entry.id, entry.bestiary_frame_id])
        # skill_slots 允许 0 表示空槽位.
        # 非 0 ID 必须能在 技能.yaml 找到, 否则后续 UI 或战斗逻辑会拿不到技能定义.
        for slot in entry.skill_slots:
            var skill_id := int(slot)
            if skill_id == 0:
                continue
            assert(skill.has_id(skill_id), "宠物引用了未定义技能: pet:%d skill:%d" % [entry.id, skill_id])
            var skill_entry := skill.get_by_id(skill_id)
            assert(skill_entry != null and skill_entry.usable_by_pet, "宠物引用了不可由宠物使用的技能: pet:%d skill:%d" % [entry.id, skill_id])

# 配置管理流程的第三步.
# 资源扫描和动画配置加载已经完成. 所有宠物按 sprite ID 绑定资源.
func assemble(pet_sprite, growth_attribute: ConfigGrowthAttribute) -> void:
    for pet_id in _by_id.keys():
        var pet := _by_id[pet_id] as Entry
        pet.growth_attribute = growth_attribute.get_by_id(pet.growth_attribute_id)
        assert(pet.growth_attribute != null, "宠物默认成长属性未组装: pet:%d growthAttribute:%d" % [pet.id, pet.growth_attribute_id])
        pet.elemental = pet.growth_attribute.elemental
        pet.attribute = pet.growth_attribute.attribute
        pet.panel_reference = pet.growth_attribute.panel_reference
        var frame_table := ConfigManager.get_shared().assets.pet_frame_table_by_sprite_id.get(pet.sprite_id, null) as AssetsConfig.FrameTable
        assert(frame_table != null, "宠物缺少可播放资源: pet:%d name:%s sprite:%d" % [int(pet_id), pet.name, pet.sprite_id])
        assert(frame_table.resource_id == pet.sprite_id, "宠物资源 sprite ID 与配置不一致: pet:%d config:%d asset:%d" % [pet.id, pet.sprite_id, frame_table.resource_id])
        pet.frame_by_id = frame_table.frame_by_id
        pet.atlas_path = frame_table.atlas_path

        var sprite_entry = pet_sprite.get_by_id(pet.sprite_id)
        assert(sprite_entry != null, "宠物动画配置不存在: pet:%d sprite:%d" % [pet.id, pet.sprite_id])
        var direction_action_frames: Dictionary[Vector2i, PlayInfo] = {}
        for direction in Constants.DIRECTION_VALUES:
            for action in Constants.PET_ACTION_VALUES:
                var sprite_play_info = sprite_entry.get_play_info(int(direction), int(action))
                assert(sprite_play_info != null, "宠物动画配置缺少播放信息: pet:%d sprite:%d direction:%s action:%s" % [pet.id, pet.sprite_id, _direction_to_key(int(direction)), _pet_action_to_key(int(action))])
                var play_info := PlayInfo.new()
                play_info.ids = sprite_play_info.ids
                play_info.frames_per_second = sprite_play_info.frames_per_second
                play_info.attack_action_sound_frame_numbers = sprite_play_info.attack_action_sound_frame_numbers
                play_info.attack_action_sound_ids = sprite_play_info.attack_action_sound_ids
                play_info.walk_action_sound_frame_numbers = sprite_play_info.walk_action_sound_frame_numbers
                play_info.walk_action_sound_ids = sprite_play_info.walk_action_sound_ids
                play_info.attack_impact_frame_numbers = sprite_play_info.attack_impact_frame_numbers
                play_info.attack_impact_sound_ids = sprite_play_info.attack_impact_sound_ids
                direction_action_frames[Vector2i(int(direction), int(action))] = play_info
        pet.direction_action_frames = direction_action_frames

        # 逐帧检查 YAML 动作帧表和 TexturePacker 帧表是否对齐.
        # 缺帧通常说明 pet.sprite.yaml 写错帧号, 或对应 .tpsheet 没有导出该 frame.
        for action_frame_key in pet.direction_action_frames.keys():
            var play_info := pet.direction_action_frames[action_frame_key] as PlayInfo
            assert(play_info != null, "宠物播放信息类型非法: pet:%d" % int(pet_id))
            var key := action_frame_key as Vector2i
            var direction_key := _direction_to_key(key.x)
            var action_key := _pet_action_to_key(key.y)
            for frame_id in play_info.ids:
                assert(pet.frame_by_id.has(int(frame_id)), "宠物动作帧表引用了不存在的可播放帧: pet:%d direction:%s action:%s frame:%d" % [int(pet_id), direction_key, action_key, int(frame_id)])

# 校验宠物元素配置.
# Entry.elemental 是固定长度数组, 下标顺序对应 Constants.ELEMENT_ORDER 中的 proto AssetElemental 枚举.
# 有效配置必须满足: 每个元素是[0,100]的整数百分比, 总和为100, 且正值元素只能是1个或2个相邻元素.
func _check_elemental(entry: Entry) -> void:
    assert(entry.elemental.size() == Constants.ELEMENT_ORDER.size(), "宠物 elemental 数组长度非法: ID:%d size:%d" % [entry.id, entry.elemental.size()])

    var elemental_sum := 0
    var active_indexes: Array[int] = []

    for elemental_index in range(Constants.ELEMENT_ORDER.size()):
        var elemental_key := get_elemental_key(int(Constants.ELEMENT_ORDER[elemental_index]))
        var raw_value = entry.elemental[elemental_index]
        assert(raw_value is int, "宠物 elemental 值必须为整数: ID:%d key:%s value:%s" % [entry.id, elemental_key, str(raw_value)])

        var elemental_value := int(raw_value)
        assert(elemental_value >= 0 and elemental_value <= int(GPB.Constants.Constants_Elemental_Total_Point), "宠物 elemental 值必须在[0,%d]: ID:%d key:%s value:%d" % [int(GPB.Constants.Constants_Elemental_Total_Point), entry.id, elemental_key, elemental_value])

        elemental_sum += elemental_value
        if elemental_value > 0:
            active_indexes.append(elemental_index)

    assert(elemental_sum == int(GPB.Constants.Constants_Elemental_Total_Point), "宠物元素分配总和须为%d: ID:%d sum:%d" % [int(GPB.Constants.Constants_Elemental_Total_Point), entry.id, elemental_sum])

    var active_keys: Array[String] = []
    for active_index in active_indexes:
        active_keys.append(get_elemental_key(int(Constants.ELEMENT_ORDER[int(active_index)])))

    var active_count := active_indexes.size()
    assert(active_count == 1 or active_count == 2, "宠物 elemental 只能是单元素或两个相邻元素: ID:%d active:%s" % [entry.id, str(active_keys)])
    if active_count == 2:
        var distance: int = absi(int(active_indexes[0]) - int(active_indexes[1]))
        var wrap_distance: int = Constants.ELEMENT_ORDER.size() - 1
        var is_adjacent: bool = distance == 1 or distance == wrap_distance
        assert(is_adjacent, "宠物 elemental 两个元素必须相邻: ID:%d active:%s" % [entry.id, str(active_keys)])

static func elemental_from_key(key: String) -> int:
    return int(Constants.ELEMENT_ENUM_BY_KEY.get(key, GPB.AssetElemental.AssetElemental_Unspecified))

static func get_elemental_key(elemental: int) -> String:
    return str(Constants.ELEMENT_KEY_BY_ENUM.get(elemental, str(elemental)))

static func get_elemental_label(elemental: int) -> String:
    return str(Constants.ELEMENT_LABEL_BY_ENUM.get(elemental, get_elemental_key(elemental)))

func _direction_to_key(direction: int) -> String:
    for key in Constants.DIRECTION_BY_KEY.keys():
        if int(Constants.DIRECTION_BY_KEY[key]) == direction:
            return str(key)
    return str(direction)

func _pet_action_to_key(action: int) -> String:
    for key in Constants.PET_ACTION_BY_KEY.keys():
        if int(Constants.PET_ACTION_BY_KEY[key]) == action:
            return str(key)
    return str(action)

# 解析非负整数配置.
func _parse_non_negative_int(value, err_msg: String) -> int:
    assert(value is int or value is float, "%s value:%s" % [err_msg, str(value)])
    var numeric_value := float(value)
    var parsed_value := int(numeric_value)
    assert(numeric_value == float(parsed_value), "%s value:%s" % [err_msg, str(value)])
    assert(parsed_value >= 0, "%s value:%d" % [err_msg, parsed_value])
    return parsed_value

func _parse_positive_int(value, err_msg: String) -> int:
    var parsed_value := _parse_non_negative_int(value, err_msg)
    assert(parsed_value > 0, "%s value:%d" % [err_msg, parsed_value])
    return parsed_value

# 解析原始整数配置.
# 抗性字段可能为负数, 所以这里只要求数值是整数形态.
func _parse_int(value, err_msg: String) -> int:
    assert(value is int or value is float, "%s value:%s" % [err_msg, str(value)])
    var numeric_value := float(value)
    var parsed_value := int(numeric_value)
    assert(numeric_value == float(parsed_value), "%s value:%s" % [err_msg, str(value)])
    return parsed_value

# 解析宠物技能槽位. 0 表示空槽位; 非 0 值只在 load() 校验 ID 段, 是否已定义交给 check(skill) 做跨表校验.
func _parse_skill_slot(value, pet_id: int) -> int:
    var skill_id := _parse_int(value, "宠物 skill 槽位非法: ID:%d" % pet_id)
    assert(skill_id == 0 or Share.is_skill_id(skill_id), "宠物 skill 槽位ID超出范围: ID:%d skill:%d" % [pet_id, skill_id])
    return skill_id

# 返回 config/pet.yaml 中声明过的宠物 ID.
# Godot 4 Dictionary 会保留插入顺序, 这里的 keys() 顺序与 YAML 中 pet 段的声明顺序一致.
# 调用方应通过 ConfigManager.get_shared().pet 取得已经加载好的实例.
func get_ids() -> Array[int]:
    # Array[int] 中的 int 表示宠物 ID.
    var ids: Array[int] = []
    for pet_id in _by_id.keys():
        ids.append(int(pet_id))
    return ids

# 返回应显示在图鉴中的全部宠物 ID.
func get_bestiary_ids() -> Array[int]:
    var ids: Array[int] = []
    ids.assign(_bestiary_pet_ids)
    return ids

# 返回指定宠物在 config/pet.yaml 中所属的系别名称, 不触发图集加载.
func get_family_name(pet_id: int) -> String:
    var entry := _by_id.get(pet_id, null) as Entry
    if entry == null:
        return ""
    return entry.family_name

# 返回宠物名称, 仅查询内存中的配置索引, 不触发宠物图集加载.
func get_name(pet_id: int) -> String:
    var entry := _by_id.get(pet_id, null) as Entry
    if entry == null:
        return ""
    return entry.name

# 返回不触发战斗动画图集加载的宠物配置元数据, 供图鉴等只读界面使用.
func get_metadata_by_id(pet_id: int) -> Entry:
    return _by_id.get(pet_id, null) as Entry

# 按 pet.yaml 的 bestiary frameid 从共享图集中构造静态图鉴纹理.
# AtlasTexture 保持 `.tpsheet` region 的原始像素尺寸, 调用方不需要再次裁剪整张 宠物.图鉴.png.
func get_bestiary_texture(pet_id: int) -> AtlasTexture:
    var entry := _by_id.get(pet_id, null) as Entry
    if entry == null or entry.bestiary_frame_id <= 0:
        return null
    if entry.bestiary_texture != null:
        return entry.bestiary_texture
    var frame_table := ConfigManager.get_shared().assets.bestiary_pet_frame_table
    var frame := frame_table.frame_by_id.get(entry.bestiary_frame_id, null) as TexturePackerFrame
    assert(frame != null, "宠物图鉴帧不存在: pet:%d frame:%d" % [pet_id, entry.bestiary_frame_id])
    var texture := AtlasTexture.new()
    texture.atlas = frame_table.get_atlas()
    texture.region = frame.region
    entry.bestiary_texture = texture
    return entry.bestiary_texture

# 判断 config/pet.yaml 是否声明了指定宠物 ID.
# 这个函数只查 ID 索引, 不会触发 get_by_id() 的图集懒加载.
func has_id(pet_id: int) -> bool:
    return _by_id.has(pet_id)

# 根据宠物 ID 返回结构化宠物配置.
# 例如 get_by_id(4000101).name, get_by_id(4000101).panel_reference, get_by_id(4000101).skill_slots.
func get_by_id(pet_id: int) -> Entry:
    var entry := _by_id.get(pet_id, null) as Entry
    if entry == null:
        return null
    if entry.atlas == null:
        assert(not entry.atlas_path.is_empty(), "宠物图集路径为空: pet:%d name:%s" % [int(pet_id), entry.name])
        var atlas_path := entry.atlas_path
        var atlas_load_started_at := Time.get_ticks_msec()
        entry.atlas = ResourceLoader.load(atlas_path) as Texture2D
        var atlas_load_elapsed_ms := Time.get_ticks_msec() - atlas_load_started_at
        print("宠物图集加载完成: pet:%d path:%s elapsed_ms:%d" % [int(pet_id), atlas_path, atlas_load_elapsed_ms])
        assert(entry.atlas != null, "宠物图集不存在: %s" % atlas_path)
    return entry
