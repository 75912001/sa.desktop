class_name ConfigPetSprite
extends RefCounted

const OriginalAudioCatalog := preload("res://scripts/audio/original.audio.catalog.gd")

# 统一读取 config/pet.sprite.yaml 的宠物动画配置.
# 每个 sprite ID 保存一套八方向动作帧, pet.yaml 只通过 sprite 字段引用这些 ID.

const ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY := "attackActionSoundFrameNumberList"
const ATTACK_ACTION_SOUND_ID_LIST_KEY := "attackActionSoundIdList"
const ATTACK_ACTION_SOUND_IDS := OriginalAudioCatalog.PET_ATTACK_ACTION_SOUND_IDS
const ATTACK_IMPACT_FRAME_NUMBER_LIST_KEY := "attackImpactFrameNumberList"
const ATTACK_IMPACT_SOUND_ID_LIST_KEY := "attackImpactSoundIdList"
const ATTACK_IMPACT_SOUND_IDS := OriginalAudioCatalog.PET_ATTACK_IMPACT_SOUND_IDS
const WALK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY := "walkActionSoundFrameNumberList"
const WALK_ACTION_SOUND_ID_LIST_KEY := "walkActionSoundIdList"
const FRAMES_PER_SECOND_BY_ACTION_KEY := "framesPerSecondByAction"
const FRAMES_PER_SECOND_ACTION_KEYS := ["attack", "faint", "hurt", "defense", "stand", "walk"]

class PlayInfo extends RefCounted:
    # Array[int] 中的 int 表示 `.tpsheet` 中的 frame_id, 数组顺序就是播放顺序.
    var ids: Array[int] = []
    # 原版客户端逐动作播放帧率; 同一动作的八个方向共用该值.
    var frames_per_second: float
    # 攻击动作保存请求播放声音的 1-based 帧位置及一一对应的原版音效 ID.
    var attack_action_sound_frame_numbers: Array[int] = []
    var attack_action_sound_ids: Array[int] = []
    # 攻击动作同时保存表现命中帧及逐命中原版音效 ID; 非攻击动作的四个数组都保持为空.
    var attack_impact_frame_numbers: Array[int] = []
    var attack_impact_sound_ids: Array[int] = []
    # Walk 动作自身的声音事件, 八方向共享, 不依赖是否正在捕获.
    var walk_action_sound_frame_numbers: Array[int] = []
    var walk_action_sound_ids: Array[int] = []

class Entry extends RefCounted:
    var id: int
    # Vector2i(direction, action) -> PlayInfo.
    var direction_action_frames: Dictionary[Vector2i, PlayInfo] = {}

    func get_play_info(direction: int, action: int) -> PlayInfo:
        return direction_action_frames.get(Vector2i(direction, action), null) as PlayInfo

# sprite ID -> Entry.
var _by_id: Dictionary[int, Entry] = {}

# 第一阶段只读取并校验单表结构.
func load() -> void:
    var config_data := ConfigManager.load_yaml(Constants.CONFIG_PET_SPRITE_PATH)
    assert(config_data.has("sprite"), "宠物动画配置缺少 sprite 段: %s" % Constants.CONFIG_PET_SPRITE_PATH)
    var raw_sprites = config_data.get("sprite", [])
    assert(raw_sprites is Array, "宠物动画配置 sprite 段不是数组: %s" % Constants.CONFIG_PET_SPRITE_PATH)
    assert(not (raw_sprites as Array).is_empty(), "宠物动画配置中没有解析到 sprite 数据: %s" % Constants.CONFIG_PET_SPRITE_PATH)

    for raw_sprite in raw_sprites:
        assert(raw_sprite is Dictionary, "宠物动画配置条目须为对象: %s" % Constants.CONFIG_PET_SPRITE_PATH)
        var raw_sprite_dict := raw_sprite as Dictionary
        assert(raw_sprite_dict.has("id"), "宠物动画配置缺少 id: %s" % Constants.CONFIG_PET_SPRITE_PATH)
        var sprite_id := int(raw_sprite_dict.get("id", 0))
        assert(sprite_id > 0, "宠物动画配置 ID 必须大于0: %d" % sprite_id)
        assert(not _by_id.has(sprite_id), "宠物动画配置 ID 重复: %d" % sprite_id)
        var configured_frames_per_second_by_action := _parse_frames_per_second_by_action(raw_sprite_dict, sprite_id)
        var walk_sounds := _parse_walk_action_sounds(raw_sprite_dict, sprite_id)
        var configured_attack_action_sound_frame_numbers := _parse_attack_action_sound_frame_numbers(raw_sprite_dict, sprite_id)
        var configured_attack_action_sound_ids := _parse_attack_action_sound_ids(raw_sprite_dict, sprite_id)
        assert(
            configured_attack_action_sound_ids.size() == configured_attack_action_sound_frame_numbers.size(),
            "宠物动画配置动作音效数量必须与动作音效帧数量一致: sprite:%d frameCount:%d soundCount:%d" % [
                sprite_id,
                configured_attack_action_sound_frame_numbers.size(),
                configured_attack_action_sound_ids.size(),
            ]
        )
        var configured_attack_impact_frame_numbers := _parse_attack_impact_frame_numbers(raw_sprite_dict, sprite_id)
        var configured_attack_impact_sound_ids := _parse_attack_impact_sound_ids(raw_sprite_dict, sprite_id)
        assert(
            configured_attack_impact_sound_ids.size() == configured_attack_impact_frame_numbers.size(),
            "宠物动画配置命中音效数量必须与命中帧数量一致: sprite:%d frameCount:%d soundCount:%d" % [
                sprite_id,
                configured_attack_impact_frame_numbers.size(),
                configured_attack_impact_sound_ids.size(),
            ]
        )

        var direction_action_frames: Dictionary[Vector2i, PlayInfo] = {}
        for raw_direction_key in raw_sprite_dict.keys():
            var direction_key := str(raw_direction_key)
            if direction_key == "id" \
                or direction_key == "testStatus" \
                or direction_key == FRAMES_PER_SECOND_BY_ACTION_KEY \
                or direction_key == ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY \
                or direction_key == ATTACK_ACTION_SOUND_ID_LIST_KEY \
                or direction_key == WALK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY \
                or direction_key == WALK_ACTION_SOUND_ID_LIST_KEY \
                or direction_key == ATTACK_IMPACT_FRAME_NUMBER_LIST_KEY \
                or direction_key == ATTACK_IMPACT_SOUND_ID_LIST_KEY:
                continue

            var direction := int(Constants.DIRECTION_BY_KEY.get(direction_key, GPB.AssetDirection.AssetDirection_Unspecified))
            assert(direction != GPB.AssetDirection.AssetDirection_Unspecified, "宠物动画配置方向未知: sprite:%d direction:%s" % [sprite_id, direction_key])
            var raw_direction_data = raw_sprite_dict[raw_direction_key]
            assert(raw_direction_data is Dictionary, "宠物动画配置方向须为对象: sprite:%d direction:%s" % [sprite_id, direction_key])

            var direction_data := raw_direction_data as Dictionary
            for raw_action_key in direction_data.keys():
                var action_key := str(raw_action_key)
                var action := int(Constants.PET_ACTION_BY_KEY.get(action_key, GPB.PetAction.PetAction_Unspecified))
                assert(action != GPB.PetAction.PetAction_Unspecified, "宠物动画配置动作未知: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                var raw_frame_ids = direction_data[raw_action_key]
                assert(raw_frame_ids is Array, "宠物动画配置动作须为帧号数组: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])

                var frame_ids: Array[int] = []
                for raw_frame_id in raw_frame_ids:
                    var frame_id := int(raw_frame_id)
                    assert(frame_id > 0, "宠物动画配置帧号必须大于0: sprite:%d direction:%s action:%s frame:%d" % [sprite_id, direction_key, action_key, frame_id])
                    frame_ids.append(frame_id)
                assert(not frame_ids.is_empty(), "宠物动画配置帧号数组不能为空: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])

                var play_key := Vector2i(direction, action)
                assert(not direction_action_frames.has(play_key), "宠物动画配置方向动作重复: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                var play_info := PlayInfo.new()
                play_info.ids = frame_ids
                play_info.frames_per_second = float(configured_frames_per_second_by_action[action_key])
                if action == GPB.PetAction.PetAction_Attack:
                    for action_sound_index in range(configured_attack_action_sound_frame_numbers.size()):
                        var action_sound_frame_number := configured_attack_action_sound_frame_numbers[action_sound_index]
                        assert(action_sound_frame_number <= frame_ids.size(), "宠物动画配置攻击动作声音帧超出动作长度: sprite:%d direction:%s frameNumber:%d frameCount:%d" % [sprite_id, direction_key, action_sound_frame_number, frame_ids.size()])
                        play_info.attack_action_sound_frame_numbers.append(action_sound_frame_number)
                        play_info.attack_action_sound_ids.append(configured_attack_action_sound_ids[action_sound_index])
                    for impact_index in range(configured_attack_impact_frame_numbers.size()):
                        var impact_frame_number := configured_attack_impact_frame_numbers[impact_index]
                        assert(impact_frame_number <= frame_ids.size(), "宠物动画配置攻击表现命中帧超出动作长度: sprite:%d direction:%s frameNumber:%d frameCount:%d" % [sprite_id, direction_key, impact_frame_number, frame_ids.size()])
                        play_info.attack_impact_frame_numbers.append(impact_frame_number)
                        play_info.attack_impact_sound_ids.append(configured_attack_impact_sound_ids[impact_index])
                elif action == GPB.PetAction.PetAction_Walk:
                    for sound_index in range(walk_sounds["frames"].size()):
                        var frame_number := int(walk_sounds["frames"][sound_index])
                        assert(frame_number <= frame_ids.size(), "宠物Walk音效帧超出动作长度: sprite:%d direction:%s frame:%d" % [sprite_id, direction_key, frame_number])
                        play_info.walk_action_sound_frame_numbers.append(frame_number)
                        play_info.walk_action_sound_ids.append(int(walk_sounds["ids"][sound_index]))
                direction_action_frames[play_key] = play_info

        for required_direction in Constants.DIRECTION_VALUES:
            for required_action in Constants.PET_ACTION_VALUES:
                var play_key := Vector2i(int(required_direction), int(required_action))
                assert(direction_action_frames.has(play_key), "宠物动画配置缺少方向动作: sprite:%d direction:%s action:%s" % [sprite_id, _direction_to_key(int(required_direction)), _action_to_key(int(required_action))])

        var sprite := Entry.new()
        sprite.id = sprite_id
        sprite.direction_action_frames = direction_action_frames
        _by_id[sprite_id] = sprite

    assert(not _by_id.is_empty(), "宠物动画配置中没有解析到 sprite 数据: %s" % Constants.CONFIG_PET_SPRITE_PATH)

# 当前动画表没有跨配置引用, 第二阶段由 ConfigPet.check() 校验宠物引用.
func check() -> void:
    pass

# 动画表本身没有派生缓存, 第三阶段由 ConfigPet.assemble() 合成宠物播放缓存.
func assemble() -> void:
    pass

func has_id(sprite_id: int) -> bool:
    return _by_id.has(sprite_id)

func get_by_id(sprite_id: int) -> Entry:
    return _by_id.get(sprite_id, null) as Entry

func _parse_frames_per_second_by_action(raw_sprite_dict: Dictionary, sprite_id: int) -> Dictionary:
    assert(raw_sprite_dict.has(FRAMES_PER_SECOND_BY_ACTION_KEY), "宠物动画配置缺少 framesPerSecondByAction: sprite:%d" % sprite_id)
    var raw_frames_per_second_by_action = raw_sprite_dict[FRAMES_PER_SECOND_BY_ACTION_KEY]
    assert(raw_frames_per_second_by_action is Dictionary, "宠物动画配置 framesPerSecondByAction 须为对象: sprite:%d" % sprite_id)
    var raw_action_frames_per_second := raw_frames_per_second_by_action as Dictionary
    assert(raw_action_frames_per_second.size() == FRAMES_PER_SECOND_ACTION_KEYS.size(), "宠物动画配置 framesPerSecondByAction 必须恰好包含六个动作: sprite:%d count:%d" % [sprite_id, raw_action_frames_per_second.size()])

    for raw_action_key in raw_action_frames_per_second.keys():
        var action_key := str(raw_action_key)
        assert(FRAMES_PER_SECOND_ACTION_KEYS.has(action_key), "宠物动画配置 framesPerSecondByAction 动作未知: sprite:%d action:%s" % [sprite_id, action_key])

    var result := {}
    for action_key in FRAMES_PER_SECOND_ACTION_KEYS:
        assert(raw_action_frames_per_second.has(action_key), "宠物动画配置 framesPerSecondByAction 缺少动作: sprite:%d action:%s" % [sprite_id, action_key])
        var raw_frames_per_second = raw_action_frames_per_second[action_key]
        assert(raw_frames_per_second is int or raw_frames_per_second is float, "宠物动画配置动作帧率必须为数值: sprite:%d action:%s value:%s" % [sprite_id, action_key, str(raw_frames_per_second)])
        var frames_per_second := float(raw_frames_per_second)
        assert(is_finite(frames_per_second) and frames_per_second > 0.0, "宠物动画配置动作帧率必须为有限正数: sprite:%d action:%s value:%s" % [sprite_id, action_key, str(raw_frames_per_second)])
        result[action_key] = frames_per_second
    return result

func _parse_walk_action_sounds(sprite: Dictionary, sprite_id: int) -> Dictionary:
    assert(sprite.has(WALK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY) == sprite.has(WALK_ACTION_SOUND_ID_LIST_KEY), "宠物Walk音效帧和ID必须成对配置: sprite:%d" % sprite_id)
    var frames = sprite.get(WALK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY, [])
    var ids = sprite.get(WALK_ACTION_SOUND_ID_LIST_KEY, [])
    assert(frames is Array and ids is Array, "宠物Walk音效帧和ID必须是数组: sprite:%d" % sprite_id)
    assert(frames.size() == ids.size(), "宠物Walk音效帧和ID数量不一致: sprite:%d" % sprite_id)
    var previous := 0
    for index in range(frames.size()):
        assert(frames[index] is int and int(frames[index]) > previous, "宠物Walk音效帧必须是严格递增的正整数: sprite:%d" % sprite_id)
        assert(ids[index] is int and OriginalAudioCatalog.PET_WALK_ACTION_SOUND_IDS.has(int(ids[index])), "宠物Walk音效ID未支持: sprite:%d" % sprite_id)
        previous = int(frames[index])
    return {"frames": frames, "ids": ids}

func _parse_attack_action_sound_frame_numbers(raw_sprite_dict: Dictionary, sprite_id: int) -> Array[int]:
    var result: Array[int] = []
    assert(raw_sprite_dict.has(ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY), "宠物动画配置缺少 attackActionSoundFrameNumberList: sprite:%d" % sprite_id)
    var raw_frame_numbers = raw_sprite_dict[ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY]
    assert(raw_frame_numbers is Array, "宠物动画配置 attackActionSoundFrameNumberList 须为数组: sprite:%d" % sprite_id)

    var previous_frame_number := 0
    for raw_frame_number in raw_frame_numbers:
        assert(raw_frame_number is int, "宠物动画配置攻击动作声音帧须为整数: sprite:%d" % sprite_id)
        var frame_number := int(raw_frame_number)
        assert(frame_number > previous_frame_number, "宠物动画配置攻击动作声音帧须为严格递增的正整数: sprite:%d frameNumber:%d" % [sprite_id, frame_number])
        result.append(frame_number)
        previous_frame_number = frame_number
    return result

func _parse_attack_action_sound_ids(
    raw_sprite_dict: Dictionary,
    sprite_id: int
) -> Array[int]:
    var result: Array[int] = []
    assert(raw_sprite_dict.has(ATTACK_ACTION_SOUND_ID_LIST_KEY), "宠物动画配置缺少 attackActionSoundIdList: sprite:%d" % sprite_id)
    var raw_sound_ids = raw_sprite_dict[ATTACK_ACTION_SOUND_ID_LIST_KEY]
    assert(raw_sound_ids is Array, "宠物动画配置 attackActionSoundIdList 须为数组: sprite:%d" % sprite_id)

    for raw_sound_id in raw_sound_ids:
        assert(raw_sound_id is int, "宠物动画配置攻击动作音效 ID 须为整数: sprite:%d" % sprite_id)
        var sound_id := int(raw_sound_id)
        assert(ATTACK_ACTION_SOUND_IDS.has(sound_id), "宠物动画配置攻击动作音效 ID 未支持: sprite:%d soundId:%d" % [sprite_id, sound_id])
        result.append(sound_id)
    return result

func _parse_attack_impact_frame_numbers(raw_sprite_dict: Dictionary, sprite_id: int) -> Array[int]:
    var result: Array[int] = []
    assert(raw_sprite_dict.has(ATTACK_IMPACT_FRAME_NUMBER_LIST_KEY), "宠物动画配置缺少 attackImpactFrameNumberList: sprite:%d" % sprite_id)
    var raw_frame_numbers = raw_sprite_dict[ATTACK_IMPACT_FRAME_NUMBER_LIST_KEY]
    assert(raw_frame_numbers is Array, "宠物动画配置 attackImpactFrameNumberList 须为数组: sprite:%d" % sprite_id)
    assert(not (raw_frame_numbers as Array).is_empty(), "宠物动画配置 attackImpactFrameNumberList 不能为空: sprite:%d" % sprite_id)

    var previous_frame_number := 0
    for raw_frame_number in raw_frame_numbers:
        assert(raw_frame_number is int, "宠物动画配置攻击表现命中帧须为整数: sprite:%d" % sprite_id)
        var frame_number := int(raw_frame_number)
        assert(frame_number > previous_frame_number, "宠物动画配置攻击表现命中帧须为严格递增的正整数: sprite:%d frameNumber:%d" % [sprite_id, frame_number])
        result.append(frame_number)
        previous_frame_number = frame_number
    return result

func _parse_attack_impact_sound_ids(raw_sprite_dict: Dictionary, sprite_id: int) -> Array[int]:
    var result: Array[int] = []
    assert(raw_sprite_dict.has(ATTACK_IMPACT_SOUND_ID_LIST_KEY), "宠物动画配置缺少 attackImpactSoundIdList: sprite:%d" % sprite_id)
    var raw_sound_ids = raw_sprite_dict[ATTACK_IMPACT_SOUND_ID_LIST_KEY]
    assert(raw_sound_ids is Array, "宠物动画配置 attackImpactSoundIdList 须为数组: sprite:%d" % sprite_id)
    assert(not (raw_sound_ids as Array).is_empty(), "宠物动画配置 attackImpactSoundIdList 不能为空: sprite:%d" % sprite_id)

    for raw_sound_id in raw_sound_ids:
        assert(raw_sound_id is int, "宠物动画配置攻击表现命中音效 ID 须为整数: sprite:%d" % sprite_id)
        var sound_id := int(raw_sound_id)
        assert(ATTACK_IMPACT_SOUND_IDS.has(sound_id), "宠物动画配置攻击表现命中音效 ID 未支持: sprite:%d soundId:%d" % [sprite_id, sound_id])
        result.append(sound_id)
    return result

func _direction_to_key(direction: int) -> String:
    for key in Constants.DIRECTION_BY_KEY.keys():
        if int(Constants.DIRECTION_BY_KEY[key]) == direction:
            return str(key)
    return str(direction)

func _action_to_key(action: int) -> String:
    for key in Constants.PET_ACTION_BY_KEY.keys():
        if int(Constants.PET_ACTION_BY_KEY[key]) == action:
            return str(key)
    return str(action)
