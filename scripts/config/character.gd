class_name ConfigCharacter
extends RefCounted

# 统一读取 config/character.yaml 的角色配置.
# 这个类使用 Godot YAML 插件解析 YAML, 只消费 character: 段, 并转换成结构化角色条目.

# 角色某个方向, 武器类型和动作组合下的播放缓存.
# key 由 Entry.direction_weapon_action_frames 使用 Vector3i(direction, weapon, action) 直接定位.
class PlayInfo extends RefCounted:
    # Array[int] 中的 int 表示 YAML sprite 动作帧表里的 frame_id, ids 顺序就是播放顺序.
    var ids: Array[int] = []
    # 当前动作按原版时长换算后的播放FPS, 以及攻击动作到帧播放的声音元数据.
    var frames_per_second: float
    var attack_action_sound_frame_numbers: Array[int] = []
    var attack_action_sound_ids: Array[int] = []
    # 攻击动作产生表现命中的 1-based 播放帧位置; 非攻击动作保持为空.
    var attack_impact_frame_numbers: Array[int] = []
    var attack_impact_sound_ids: Array[int] = []
    var throw_release_frame_number := 0
    var throw_action_sound_frame_numbers: Array[int] = []
    var throw_action_sound_ids: Array[int] = []

# 单个角色可骑乘的一种宠物资源.
# 动作配置和帧表都保存共享对象引用, 不复制同名角色共用的骑宠数据.
class MountResource extends RefCounted:
    var pet_id: int
    var pet_name: String
    var sprite_id: int
    var sprite: ConfigCharacterSprite.Entry
    var frame_table: AssetsConfig.FrameTable

    func get_play_info(direction: int, action: int) -> ConfigCharacterSprite.PlayInfo:
        return sprite.get_play_info(direction, action)

    func get_frame(frame_id: int) -> TexturePackerFrame:
        return frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame

    func get_atlas() -> Texture2D:
        return frame_table.get_atlas()

# 单个角色配置条目.
class Entry extends RefCounted:
    var id: int
    var name: String
    var is_role: bool
    var description: String
    var color: String
    # CharacterWeaponType -> character.sprite.yaml 的 sprite ID.
    var sprite_id_by_weapon: Dictionary[int, int] = {}
    # Vector3i(direction, weapon, action) -> PlayInfo.
    # Vector3i.x 是 proto AssetDirection, y 是 proto CharacterWeaponType, z 是 proto CharacterAction.
    # 角色资源要求每个方向, 武器类型和动作组合都存在, 因此播放缓存可直接定位帧号表.
    var direction_weapon_action_frames: Dictionary[Vector3i, PlayInfo] = {}
    # frame_id -> TexturePackerFrame.
    # Dictionary[int, TexturePackerFrame] 的 int 表示 YAML 动画帧表引用的 frame_id.
    # 这是 `.tpsheet` 的 region, margin 和内联 offset 合成后的帧索引.
    # Entry 直接持有这份索引引用, PlayInfo 保存帧号序列和攻击表现命中帧位置, 不复制每帧 TexturePackerFrame.
    var frame_by_id: Dictionary[int, TexturePackerFrame] = {}
    var atlas_path: String
    var atlas: Texture2D
    # pet ID -> character.sprite.yaml 的骑宠动画 sprite ID.
    var mount_sprite_id_by_pet_id: Dictionary[int, int] = {}
    # pet ID -> 已完成配置与资源装配的骑宠资源; 运行时只执行一次字典索引.
    var mount_resource_by_pet_id: Dictionary[int, MountResource] = {}

    func get_play_info(direction: int, weapon: int, action: int) -> PlayInfo:
        var play_key := Vector3i(direction, weapon, action)
        return direction_weapon_action_frames[play_key] as PlayInfo

    func get_mount_resource(pet_id: int) -> MountResource:
        return mount_resource_by_pet_id.get(pet_id, null) as MountResource

# 按角色 ID 建立的主缓存.
# Dictionary[int, Entry] 的 int 表示 config/character.yaml 中 character 段的角色 ID.
# 配置加载后常驻内存只保留这一份 id -> Entry.
# 这个缓存由 ConfigManager.get_shared() 首次创建共享管理器时统一加载.
var _by_id: Dictionary[int, Entry] = {}

# 配置管理流程的第一步.
# 读取 YAML 并按 character: 段的声明顺序写入 ID 索引.
# 资源帧表已由 AssetsConfig 统一加载; 本函数只解析角色基础字段和武器到 sprite ID 的引用.
func load() -> void:
    var config_data := ConfigManager.load_yaml(Constants.CONFIG_CHARACTER_PATH)
    assert(config_data.has("character"), "角色配置缺少 character 段: %s" % Constants.CONFIG_CHARACTER_PATH)
    var raw_characters = config_data.get("character", [])
    assert(raw_characters is Array, "角色配置 character 段不是数组: %s" % Constants.CONFIG_CHARACTER_PATH)
    assert(not (raw_characters as Array).is_empty(), "角色配置中没有解析到 character 数据: %s" % Constants.CONFIG_CHARACTER_PATH)

    # character.yaml 的每个元素都会被转换成 Entry.
    # 转换后业务代码只读结构体字段, 不再直接依赖 YAML 字典里的原始 key.
    for raw_character in raw_characters:
        assert(raw_character is Dictionary, "角色配置条目须为对象: %s" % Constants.CONFIG_CHARACTER_PATH)

        # 基础字段先按 Entry 目标类型收敛; 无默认值字段使用无效默认值, 通过后续断言暴露配置错误.
        # 字段之间的引用关系, 例如 frame 是否存在于资源中, 放到 assemble() 阶段统一处理.
        var raw_character_dict := raw_character as Dictionary
        # ID 是角色配置和 assets/character 资源文件名的连接点.
        # 非法或重复 ID 会让后续资源校验失去确定目标, 因此读取后立刻拦截.
        var character_id := int(raw_character_dict.get("id", 0))
        assert(Share.is_character_id(character_id), "角色ID超出范围: %d" % character_id)
        assert(not _by_id.has(character_id), "角色ID重复: %d" % character_id)

        var character_name := str(raw_character_dict.get("name", ""))
        assert(not character_name.is_empty(), "角色 name 不能为空: id:%d" % character_id)

        var character_is_role := _parse_bool(raw_character_dict.get("isRole", false), "角色 isRole 非法: id:%d" % character_id)

        var character_description := str(raw_character_dict.get("description", ""))
        assert(not character_description.is_empty(), "角色 description 不能为空: id:%d" % character_id)

        var character_color := str(raw_character_dict.get("color", ""))
        assert(not character_color.is_empty(), "角色 color 不能为空: id:%d" % character_id)

        var character := Entry.new()
        character.id = character_id
        character.name = character_name
        character.is_role = character_is_role
        character.description = character_description
        character.color = character_color

        var raw_sprite_refs = raw_character_dict.get("sprite", {})
        assert(raw_sprite_refs is Dictionary, "角色 sprite 引用须为对象: character:%d" % character.id)
        var sprite_refs := raw_sprite_refs as Dictionary
        var sprite_id_by_weapon: Dictionary[int, int] = {}
        for raw_weapon_key in sprite_refs.keys():
            var weapon_key := str(raw_weapon_key)
            var weapon := _weapon_type_from_key(weapon_key)
            assert(weapon != GPB.CharacterWeaponType.CharacterWeaponType_Unspecified, "角色 sprite 引用武器类型未知: character:%d weapon:%s" % [character.id, weapon_key])
            var sprite_id := int(sprite_refs[raw_weapon_key])
            assert(sprite_id >= 0, "角色 sprite ID 不能小于0: character:%d weapon:%s sprite:%d" % [character.id, weapon_key, sprite_id])
            assert(not sprite_id_by_weapon.has(weapon), "角色 sprite 引用武器类型重复: character:%d weapon:%s" % [character.id, weapon_key])
            sprite_id_by_weapon[weapon] = sprite_id

        for required_weapon in Constants.CHARACTER_WEAPON_TYPE_VALUES:
            assert(sprite_id_by_weapon.has(int(required_weapon)), "角色 sprite 引用缺少武器类型: character:%d weapon:%s" % [character.id, _weapon_type_to_key(int(required_weapon))])
        character.sprite_id_by_weapon = sprite_id_by_weapon

        assert(raw_character_dict.has("mounts"), "角色缺少 mounts 字段: character:%d" % character.id)
        var raw_mounts = raw_character_dict["mounts"]
        assert(raw_mounts is Array, "角色 mounts 须为数组: character:%d" % character.id)
        var mount_sprite_id_by_pet_id: Dictionary[int, int] = {}
        for raw_mount in raw_mounts as Array:
            assert(raw_mount is Dictionary, "角色 mounts 条目须为对象: character:%d" % character.id)
            var mount_data := raw_mount as Dictionary
            var pet_id := int(mount_data.get("petId", 0))
            var mount_sprite_id := int(mount_data.get("spriteId", -1))
            assert(Share.is_pet_id(pet_id), "角色骑宠 petId 超出范围: character:%d pet:%d" % [character.id, pet_id])
            assert(mount_sprite_id >= 0, "角色骑宠 spriteId 不能小于0: character:%d pet:%d sprite:%d" % [character.id, pet_id, mount_sprite_id])
            assert(not mount_sprite_id_by_pet_id.has(pet_id), "角色骑宠 petId 重复: character:%d pet:%d" % [character.id, pet_id])
            mount_sprite_id_by_pet_id[pet_id] = mount_sprite_id
        character.mount_sprite_id_by_pet_id = mount_sprite_id_by_pet_id

        _by_id[character_id] = character
    assert(not _by_id.is_empty(), "角色配置中没有解析到 character 数据: %s" % Constants.CONFIG_CHARACTER_PATH)

# 配置管理流程的第二步.
# check() 只处理跨配置表, 跨管理器或配置到资源索引的关系.
# 当前角色配置的表内结构已在 load() 阶段校验, 这里校验所有武器引用的动画 ID.
func check(character_sprite, pet: ConfigPet) -> void:
    assert(pet != null, "宠物配置管理器不能为空.")
    for character_id in _by_id:
        var character: Entry = _by_id[character_id]
        for weapon in character.sprite_id_by_weapon:
            var sprite_id := int(character.sprite_id_by_weapon[weapon])
            assert(character_sprite.has_id(sprite_id), "角色引用了不存在的动画配置: character:%d weapon:%s sprite:%d" % [character.id, _weapon_type_to_key(int(weapon)), sprite_id])
        for pet_id in character.mount_sprite_id_by_pet_id:
            var mount_sprite_id := int(character.mount_sprite_id_by_pet_id[pet_id])
            assert(pet.has_id(int(pet_id)), "角色引用了不存在的骑宠: character:%d pet:%d" % [character.id, int(pet_id)])
            assert(character_sprite.has_id(mount_sprite_id), "角色骑宠引用了不存在的动画配置: character:%d pet:%d sprite:%d" % [character.id, int(pet_id), mount_sprite_id])

# 配置管理流程的第三步.
# 资源扫描和动画配置加载已经完成, assemble() 负责合成武器播放缓存并挂载同 ID 资源.
func assemble(character_sprite, pet: ConfigPet, assets: AssetsConfig) -> void:
    assert(pet != null, "宠物配置管理器不能为空.")
    assert(assets != null, "资源配置管理器不能为空.")
    for character_id in _by_id:
        var character: Entry = _by_id[character_id]
        var frame_table := assets.character_frame_table_by_id.get(int(character_id), null) as AssetsConfig.FrameTable
        assert(frame_table != null, "角色缺少同 ID 可播放资源: character:%d" % int(character_id))
        assert(frame_table.resource_name == character.name, "角色资源名称与配置不一致: character:%d config:%s asset:%s" % [character.id, character.name, frame_table.resource_name])
        character.frame_by_id = frame_table.frame_by_id
        character.atlas_path = frame_table.atlas_path

        var direction_weapon_action_frames: Dictionary[Vector3i, PlayInfo] = {}
        for weapon in character.sprite_id_by_weapon:
            var sprite_id := int(character.sprite_id_by_weapon[weapon])
            var sprite_entry = character_sprite.get_by_id(sprite_id)
            assert(sprite_entry != null, "角色动画配置不存在: character:%d weapon:%s sprite:%d" % [character.id, _weapon_type_to_key(int(weapon)), sprite_id])
            for direction in Constants.DIRECTION_VALUES:
                for action in Constants.CHARACTER_ACTION_VALUES:
                    var sprite_play_info = sprite_entry.get_play_info(int(direction), int(action))
                    assert(sprite_play_info != null, "角色动画配置缺少播放信息: character:%d weapon:%s sprite:%d direction:%s action:%s" % [character.id, _weapon_type_to_key(int(weapon)), sprite_id, _direction_to_key(int(direction)), _character_action_to_key(int(action))])
                    var play_info := PlayInfo.new()
                    play_info.ids = sprite_play_info.ids
                    play_info.frames_per_second = sprite_play_info.frames_per_second
                    play_info.attack_action_sound_frame_numbers = sprite_play_info.attack_action_sound_frame_numbers
                    play_info.attack_action_sound_ids = sprite_play_info.attack_action_sound_ids
                    play_info.attack_impact_frame_numbers = sprite_play_info.attack_impact_frame_numbers
                    play_info.attack_impact_sound_ids = sprite_play_info.attack_impact_sound_ids
                    play_info.throw_release_frame_number = sprite_play_info.throw_release_frame_number
                    play_info.throw_action_sound_frame_numbers = sprite_play_info.throw_action_sound_frame_numbers
                    play_info.throw_action_sound_ids = sprite_play_info.throw_action_sound_ids
                    direction_weapon_action_frames[Vector3i(int(direction), int(weapon), int(action))] = play_info
        character.direction_weapon_action_frames = direction_weapon_action_frames

        # 逐帧检查 YAML 动作帧表和 TexturePacker 帧表是否对齐.
        # 缺帧通常说明 character.sprite.yaml 写错帧号, 或对应 .tpsheet 没有导出该 frame.
        for action_frame_key in character.direction_weapon_action_frames.keys():
            var play_info := character.direction_weapon_action_frames[action_frame_key] as PlayInfo
            assert(play_info != null, "角色播放信息类型非法: character:%d" % int(character_id))
            var key := action_frame_key as Vector3i
            var direction_key := _direction_to_key(key.x)
            var weapon_key := _weapon_type_to_key(key.y)
            var action_key := _character_action_to_key(key.z)
            for frame_id in play_info.ids:
                assert(character.frame_by_id.has(int(frame_id)), "角色动作帧表引用了不存在的可播放帧: character:%d weapon:%s direction:%s action:%s frame:%d" % [int(character_id), weapon_key, direction_key, action_key, int(frame_id)])

        var mount_resource_by_pet_id: Dictionary[int, MountResource] = {}
        for pet_id in character.mount_sprite_id_by_pet_id:
            var mount_sprite_id := int(character.mount_sprite_id_by_pet_id[pet_id])
            var mount_sprite := character_sprite.get_by_id(mount_sprite_id) as ConfigCharacterSprite.Entry
            assert(mount_sprite != null, "角色骑宠动画配置不存在: character:%d pet:%d sprite:%d" % [character.id, int(pet_id), mount_sprite_id])
            var mount_frame_table := assets.resolve_character_mount_frame_table(character.id, character.name, int(pet_id))
            var pet_name := pet.get_name(int(pet_id))
            assert(not pet_name.is_empty(), "角色骑宠名称不存在: character:%d pet:%d" % [character.id, int(pet_id)])
            assert(mount_frame_table.resource_name == pet_name, "角色骑宠资源名称与宠物配置不一致: character:%d pet:%d config:%s asset:%s" % [character.id, int(pet_id), pet_name, mount_frame_table.resource_name])

            for direction in Constants.DIRECTION_VALUES:
                for action in Constants.CHARACTER_ACTION_VALUES:
                    var mount_play_info := mount_sprite.get_play_info(int(direction), int(action))
                    assert(mount_play_info != null, "角色骑宠动画配置缺少播放信息: character:%d pet:%d sprite:%d direction:%s action:%s" % [character.id, int(pet_id), mount_sprite_id, _direction_to_key(int(direction)), _character_action_to_key(int(action))])
                    for frame_id in mount_play_info.ids:
                        assert(mount_frame_table.frame_by_id.has(int(frame_id)), "角色骑宠动作引用了不存在的可播放帧: character:%d pet:%d sprite:%d direction:%s action:%s frame:%d" % [character.id, int(pet_id), mount_sprite_id, _direction_to_key(int(direction)), _character_action_to_key(int(action)), int(frame_id)])

            var mount_resource := MountResource.new()
            mount_resource.pet_id = int(pet_id)
            mount_resource.pet_name = pet_name
            mount_resource.sprite_id = mount_sprite_id
            mount_resource.sprite = mount_sprite
            mount_resource.frame_table = mount_frame_table
            mount_resource_by_pet_id[int(pet_id)] = mount_resource
        character.mount_resource_by_pet_id = mount_resource_by_pet_id

func _direction_to_key(direction: int) -> String:
    for key in Constants.DIRECTION_BY_KEY.keys():
        if int(Constants.DIRECTION_BY_KEY[key]) == direction:
            return str(key)
    return str(direction)

func _character_action_to_key(action: int) -> String:
    for key in Constants.CHARACTER_ACTION_BY_KEY.keys():
        if int(Constants.CHARACTER_ACTION_BY_KEY[key]) == action:
            return str(key)
    return str(action)

func _weapon_type_from_key(key: String) -> int:
    return int(Constants.WEAPON_TYPE_BY_KEY.get(key, GPB.CharacterWeaponType.CharacterWeaponType_Unspecified))

func _weapon_type_to_key(weapon: int) -> String:
    for key in Constants.WEAPON_TYPE_BY_KEY.keys():
        if int(Constants.WEAPON_TYPE_BY_KEY[key]) == weapon:
            return str(key)
    return str(weapon)

func _parse_bool(value, err_msg: String) -> bool:
    assert(value is bool, "%s value:%s" % [err_msg, str(value)])
    return bool(value)

# 返回 config/character.yaml 中声明过的角色 ID.
# Godot 4 Dictionary 会保留插入顺序, 这里的 keys() 顺序与 YAML 中 character: 段的声明顺序一致.
# 调用方应通过 ConfigManager.get_shared().character 取得已经加载好的实例.
func get_ids() -> Array[int]:
    # Array[int] 中的 int 表示角色 ID.
    var ids: Array[int] = []
    for character_id in _by_id.keys():
        ids.append(int(character_id))
    return ids

# 返回角色名称, 仅查询内存中的配置索引, 不触发角色图集加载.
func get_name(character_id: int) -> String:
    var entry := _by_id.get(character_id, null) as Entry
    if entry == null:
        return ""
    return entry.name

# 返回角色在初始化阶段已经装配的全部骑宠 pet ID, 不触发任何图集加载.
func get_mount_pet_ids(character_id: int) -> Array[int]:
    var result: Array[int] = []
    var entry := _by_id.get(character_id, null) as Entry
    if entry == null:
        return result
    for pet_id in entry.mount_resource_by_pet_id:
        result.append(int(pet_id))
    return result

# 仅检查角色配置中声明的骑宠关系, 不触发图集加载, 也不依赖 assemble 阶段生成的资源对象.
func has_mount_pet_id(character_id: int, pet_id: int) -> bool:
    var entry := _by_id.get(character_id, null) as Entry
    return entry != null and entry.mount_sprite_id_by_pet_id.has(pet_id)

# 判断 character.yaml 是否声明了指定角色 ID, 不触发尚未装配的图集加载.
func has_id(character_id: int) -> bool:
    return _by_id.has(character_id)

# 根据角色 ID 返回单个结构化角色配置.
func get_by_id(character_id: int) -> Entry:
    var entry := _by_id.get(character_id, null) as Entry
    if entry == null:
        return null
    if entry.atlas == null: # 懒加载-角色图集
        var atlas_load_started_at := Time.get_ticks_msec()
        entry.atlas = ResourceLoader.load(entry.atlas_path) as Texture2D
        var atlas_load_elapsed_ms := Time.get_ticks_msec() - atlas_load_started_at
        print("角色图集加载完成: character:%d path:%s elapsed_ms:%d" % [int(character_id), entry.atlas_path, atlas_load_elapsed_ms])
        assert(entry.atlas != null, "角色图集不存在: %s" % entry.atlas_path)
    return entry

# 运行时按角色 ID 和骑宠 pet ID 直接取得初始化阶段已经装配好的资源.
func get_mount_resource(character_id: int, pet_id: int) -> MountResource:
    var entry := _by_id.get(character_id, null) as Entry
    if entry == null:
        return null
    return entry.get_mount_resource(pet_id)
