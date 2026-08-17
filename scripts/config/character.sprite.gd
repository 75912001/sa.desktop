class_name ConfigCharacterSprite
extends RefCounted

# 统一读取 config/character.sprite.yaml 的角色动画配置.
# 每个 sprite ID 保存一套八方向动作和播放元数据, character.yaml 通过武器 sprite 字段及 mounts[].spriteId 引用这些 ID.

const ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY := "attackActionSoundFrameNumberList"
const ATTACK_ACTION_SOUND_ID_LIST_KEY := "attackActionSoundIdList"
const ATTACK_ACTION_SOUND_IDS := [1, 2, 3, 9, 10, 60, 62, 63, 64, 71, 114, 250, 251]
const ATTACK_IMPACT_FRAME_NUMBER_LIST_KEY := "attackImpactFrameNumberList"
const ATTACK_IMPACT_SOUND_ID_LIST_KEY := "attackImpactSoundIdList"
const ATTACK_IMPACT_SOUND_IDS := [250, 251, 252, 253, 254]
const ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_RAW_KEY := "attackActionSoundFrameNumberListRaw"
const ATTACK_ACTION_SOUND_ID_LIST_RAW_KEY := "attackActionSoundIdListRaw"
const ATTACK_IMPACT_FRAME_NUMBER_LIST_RAW_KEY := "attackImpactFrameNumberListRaw"
const ATTACK_IMPACT_SOUND_ID_LIST_RAW_KEY := "attackImpactSoundIdListRaw"
const ATTACK_IMPACT_SOUND_IDS_RAW := [250, 251, 252, 253, 254, 255]
const THROW_RELEASE_FRAME_NUMBER_KEY := "throwReleaseFrameNumber"
const THROW_ACTION_SOUND_FRAME_NUMBER_LIST_KEY := "throwActionSoundFrameNumberList"
const THROW_ACTION_SOUND_ID_LIST_KEY := "throwActionSoundIdList"
const THROW_ACTION_SOUND_IDS := [4]
const COMBAT_RADIUS_KEY := "combatRadius"
const FRAMES_PER_SECOND_BY_ACTION_KEY := "framesPerSecondByAction"
const FRAMES_PER_SECOND_ACTION_KEYS := [
    "attack", "wave", "faint", "hurt", "defense", "sad", "angry",
    "sit", "stand", "throw", "nod", "walk", "happy",
]

class PlayInfo extends RefCounted:
    # Array[int] 中的 int 表示 `.tpsheet` 中的 frame_id, 数组顺序就是播放顺序.
    var ids: Array[int] = []
    # 原版动作时长按当前YAML播放序列换算出的帧率; 同一动作的八个方向共用该值.
    var frames_per_second: float
    # 攻击动作保存请求播放声音的 1-based 帧位置及一一对应的原版音效 ID.
    var attack_action_sound_frame_numbers: Array[int] = []
    var attack_action_sound_ids: Array[int] = []
    # 攻击动作保存表现命中帧及可用的逐命中原版音效 ID; 非攻击动作保持为空.
    var attack_impact_frame_numbers: Array[int] = []
    var attack_impact_sound_ids: Array[int] = []
    # Throw动作保存原版投射物释放帧和动作音效; 没有原版释放事件时 release 保持0.
    var throw_release_frame_number := 0
    var throw_action_sound_frame_numbers: Array[int] = []
    var throw_action_sound_ids: Array[int] = []

class Entry extends RefCounted:
    var id: int
    # 当前显示资源以脚底锚点为圆心的战斗占位半径, 单位为像素.
    var combat_radius: int
    # Vector2i(direction, action) -> PlayInfo.
    var direction_action_frames: Dictionary[Vector2i, PlayInfo] = {}

    func get_play_info(direction: int, action: int) -> PlayInfo:
        return direction_action_frames.get(Vector2i(direction, action), null) as PlayInfo

# sprite ID -> Entry.
var _by_id: Dictionary[int, Entry] = {}

# 第一阶段只读取并校验单表结构.
func load() -> void:
    var config_data := ConfigManager.load_yaml(Constants.CONFIG_CHARACTER_SPRITE_PATH)
    assert(config_data.has("sprite"), "角色动画配置缺少 sprite 段: %s" % Constants.CONFIG_CHARACTER_SPRITE_PATH)
    var raw_sprites = config_data.get("sprite", [])
    assert(raw_sprites is Array, "角色动画配置 sprite 段不是数组: %s" % Constants.CONFIG_CHARACTER_SPRITE_PATH)
    assert(not (raw_sprites as Array).is_empty(), "角色动画配置中没有解析到 sprite 数据: %s" % Constants.CONFIG_CHARACTER_SPRITE_PATH)

    for raw_sprite in raw_sprites:
        assert(raw_sprite is Dictionary, "角色动画配置条目须为对象: %s" % Constants.CONFIG_CHARACTER_SPRITE_PATH)
        var raw_sprite_dict := raw_sprite as Dictionary
        assert(raw_sprite_dict.has("id"), "角色动画配置缺少 id: %s" % Constants.CONFIG_CHARACTER_SPRITE_PATH)
        var sprite_id := int(raw_sprite_dict.get("id", -1))
        assert(sprite_id >= 0, "角色动画配置 ID 不能小于0: %d" % sprite_id)
        assert(not _by_id.has(sprite_id), "角色动画配置 ID 重复: %d" % sprite_id)
        var combat_radius := _parse_combat_radius(raw_sprite_dict, sprite_id)
        var configured_frames_per_second_by_action := _parse_frames_per_second_by_action(raw_sprite_dict, sprite_id)
        var configured_throw_release_frame_number := _parse_non_negative_frame_number(
            raw_sprite_dict,
            THROW_RELEASE_FRAME_NUMBER_KEY,
            sprite_id,
            "Throw释放帧"
        )
        var configured_throw_action_sound_frame_numbers := _parse_frame_number_list(
            raw_sprite_dict,
            THROW_ACTION_SOUND_FRAME_NUMBER_LIST_KEY,
            sprite_id,
            true,
            "Throw动作声音帧"
        )
        var configured_throw_action_sound_ids := _parse_sound_id_list(
            raw_sprite_dict,
            THROW_ACTION_SOUND_ID_LIST_KEY,
            THROW_ACTION_SOUND_IDS,
            sprite_id,
            "Throw动作音效"
        )
        assert(
            configured_throw_action_sound_ids.size() == configured_throw_action_sound_frame_numbers.size(),
            "角色动画配置Throw动作音效数量必须与动作音效帧数量一致: sprite:%d frameCount:%d soundCount:%d" % [
                sprite_id,
                configured_throw_action_sound_frame_numbers.size(),
                configured_throw_action_sound_ids.size(),
            ]
        )
        var configured_attack_action_sound_frame_numbers := _parse_frame_number_list(
            raw_sprite_dict,
            ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY,
            sprite_id,
            true,
            "攻击动作声音帧"
        )
        var configured_attack_action_sound_ids := _parse_sound_id_list(
            raw_sprite_dict,
            ATTACK_ACTION_SOUND_ID_LIST_KEY,
            ATTACK_ACTION_SOUND_IDS,
            sprite_id,
            "攻击动作音效"
        )
        assert(
            configured_attack_action_sound_ids.size() == configured_attack_action_sound_frame_numbers.size(),
            "角色动画配置动作音效数量必须与动作音效帧数量一致: sprite:%d frameCount:%d soundCount:%d" % [
                sprite_id,
                configured_attack_action_sound_frame_numbers.size(),
                configured_attack_action_sound_ids.size(),
            ]
        )
        var configured_attack_impact_frame_numbers := _parse_frame_number_list(
            raw_sprite_dict,
            ATTACK_IMPACT_FRAME_NUMBER_LIST_KEY,
            sprite_id,
            false,
            "攻击表现命中帧"
        )
        var configured_attack_impact_sound_ids := _parse_sound_id_list(
            raw_sprite_dict,
            ATTACK_IMPACT_SOUND_ID_LIST_KEY,
            ATTACK_IMPACT_SOUND_IDS,
            sprite_id,
            "攻击表现命中音效"
        )
        assert(
            configured_attack_impact_sound_ids.is_empty() \
                or configured_attack_impact_sound_ids.size() == configured_attack_impact_frame_numbers.size(),
            "角色动画配置非空命中音效数量必须与命中帧数量一致: sprite:%d frameCount:%d soundCount:%d" % [
                sprite_id,
                configured_attack_impact_frame_numbers.size(),
                configured_attack_impact_sound_ids.size(),
            ]
        )

        # Raw列表只校验原版参考数据能否可靠查阅, 不写入Entry或PlayInfo, 因此运行时无法误用.
        var raw_attack_action_sound_frame_numbers := _parse_frame_number_list(
            raw_sprite_dict,
            ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_RAW_KEY,
            sprite_id,
            true,
            "Raw攻击动作声音帧"
        )
        var raw_attack_action_sound_ids := _parse_sound_id_list(
            raw_sprite_dict,
            ATTACK_ACTION_SOUND_ID_LIST_RAW_KEY,
            ATTACK_ACTION_SOUND_IDS,
            sprite_id,
            "Raw攻击动作音效"
        )
        assert(
            raw_attack_action_sound_ids.size() == raw_attack_action_sound_frame_numbers.size(),
            "角色动画配置Raw动作音效数量必须与Raw动作音效帧数量一致: sprite:%d frameCount:%d soundCount:%d" % [
                sprite_id,
                raw_attack_action_sound_frame_numbers.size(),
                raw_attack_action_sound_ids.size(),
            ]
        )
        var raw_attack_impact_frame_numbers := _parse_frame_number_list(
            raw_sprite_dict,
            ATTACK_IMPACT_FRAME_NUMBER_LIST_RAW_KEY,
            sprite_id,
            true,
            "Raw攻击命中帧"
        )
        var raw_attack_impact_sound_ids := _parse_sound_id_list(
            raw_sprite_dict,
            ATTACK_IMPACT_SOUND_ID_LIST_RAW_KEY,
            ATTACK_IMPACT_SOUND_IDS_RAW,
            sprite_id,
            "Raw攻击命中音效"
        )
        assert(
            raw_attack_impact_sound_ids.size() == raw_attack_impact_frame_numbers.size(),
            "角色动画配置Raw命中音效数量必须与Raw命中帧数量一致: sprite:%d frameCount:%d soundCount:%d" % [
                sprite_id,
                raw_attack_impact_frame_numbers.size(),
                raw_attack_impact_sound_ids.size(),
            ]
        )

        var direction_action_frames: Dictionary[Vector2i, PlayInfo] = {}
        for raw_direction_key in raw_sprite_dict.keys():
            var direction_key := str(raw_direction_key)
            if direction_key == "id" \
                or direction_key == COMBAT_RADIUS_KEY \
                or direction_key == FRAMES_PER_SECOND_BY_ACTION_KEY \
                or direction_key == ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_KEY \
                or direction_key == ATTACK_ACTION_SOUND_ID_LIST_KEY \
                or direction_key == ATTACK_IMPACT_FRAME_NUMBER_LIST_KEY \
                or direction_key == ATTACK_IMPACT_SOUND_ID_LIST_KEY \
                or direction_key == THROW_RELEASE_FRAME_NUMBER_KEY \
                or direction_key == THROW_ACTION_SOUND_FRAME_NUMBER_LIST_KEY \
                or direction_key == THROW_ACTION_SOUND_ID_LIST_KEY \
                or direction_key == ATTACK_ACTION_SOUND_FRAME_NUMBER_LIST_RAW_KEY \
                or direction_key == ATTACK_ACTION_SOUND_ID_LIST_RAW_KEY \
                or direction_key == ATTACK_IMPACT_FRAME_NUMBER_LIST_RAW_KEY \
                or direction_key == ATTACK_IMPACT_SOUND_ID_LIST_RAW_KEY:
                continue

            var direction := int(Constants.DIRECTION_BY_KEY.get(direction_key, GPB.AssetDirection.AssetDirection_Unknow))
            assert(direction != GPB.AssetDirection.AssetDirection_Unknow, "角色动画配置方向未知: sprite:%d direction:%s" % [sprite_id, direction_key])
            var raw_direction_data = raw_sprite_dict[raw_direction_key]
            assert(raw_direction_data is Dictionary, "角色动画配置方向须为对象: sprite:%d direction:%s" % [sprite_id, direction_key])

            var direction_data := raw_direction_data as Dictionary
            for raw_action_key in direction_data.keys():
                var action_key := str(raw_action_key)
                if action_key.ends_with("Raw"):
                    var active_action_key := action_key.trim_suffix("Raw")
                    assert(FRAMES_PER_SECOND_ACTION_KEYS.has(active_action_key), "角色动画配置Raw动作未知: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                    assert(direction_data.has(active_action_key), "角色动画配置Raw动作缺少对应生效动作: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                    var raw_reference_frame_ids = direction_data[raw_action_key]
                    assert(raw_reference_frame_ids is Array, "角色动画配置Raw动作须为帧号数组: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                    var reference_frame_ids: Array[int] = []
                    for raw_reference_frame_id in raw_reference_frame_ids:
                        assert(raw_reference_frame_id is int, "角色动画配置Raw动作帧号须为整数: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                        var reference_frame_id := int(raw_reference_frame_id)
                        assert(reference_frame_id > 0, "角色动画配置Raw动作帧号必须大于0: sprite:%d direction:%s action:%s frame:%d" % [sprite_id, direction_key, action_key, reference_frame_id])
                        reference_frame_ids.append(reference_frame_id)
                    assert(not reference_frame_ids.is_empty(), "角色动画配置Raw动作帧号数组不能为空: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                    assert(reference_frame_ids != direction_data[active_action_key], "角色动画配置Raw动作与生效动作完全相同, 不应重复保留: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                    # Raw动作只证明原版序列可查阅, 不创建PlayInfo, 不检查当前图集是否包含其全部帧.
                    continue
                var action := int(Constants.CHARACTER_ACTION_BY_KEY.get(action_key, GPB.CharacterAction.CharacterAction_Unknow))
                assert(action != GPB.CharacterAction.CharacterAction_Unknow, "角色动画配置动作未知: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                var raw_frame_ids = direction_data[raw_action_key]
                assert(raw_frame_ids is Array, "角色动画配置动作须为帧号数组: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])

                var frame_ids: Array[int] = []
                for raw_frame_id in raw_frame_ids:
                    var frame_id := int(raw_frame_id)
                    assert(frame_id > 0, "角色动画配置帧号必须大于0: sprite:%d direction:%s action:%s frame:%d" % [sprite_id, direction_key, action_key, frame_id])
                    frame_ids.append(frame_id)
                assert(not frame_ids.is_empty(), "角色动画配置帧号数组不能为空: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])

                var play_key := Vector2i(direction, action)
                assert(not direction_action_frames.has(play_key), "角色动画配置方向动作重复: sprite:%d direction:%s action:%s" % [sprite_id, direction_key, action_key])
                var play_info := PlayInfo.new()
                play_info.ids = frame_ids
                play_info.frames_per_second = float(configured_frames_per_second_by_action[action_key])
                if action == GPB.CharacterAction.CharacterAction_Attack:
                    for sound_index in range(configured_attack_action_sound_frame_numbers.size()):
                        var sound_frame_number := configured_attack_action_sound_frame_numbers[sound_index]
                        assert(sound_frame_number <= frame_ids.size(), "角色动画配置攻击动作声音帧超出动作长度: sprite:%d direction:%s frameNumber:%d frameCount:%d" % [sprite_id, direction_key, sound_frame_number, frame_ids.size()])
                        play_info.attack_action_sound_frame_numbers.append(sound_frame_number)
                        play_info.attack_action_sound_ids.append(configured_attack_action_sound_ids[sound_index])
                    for impact_index in range(configured_attack_impact_frame_numbers.size()):
                        var impact_frame_number := configured_attack_impact_frame_numbers[impact_index]
                        assert(impact_frame_number <= frame_ids.size(), "角色动画配置攻击表现命中帧超出动作长度: sprite:%d direction:%s frameNumber:%d frameCount:%d" % [sprite_id, direction_key, impact_frame_number, frame_ids.size()])
                        play_info.attack_impact_frame_numbers.append(impact_frame_number)
                        if not configured_attack_impact_sound_ids.is_empty():
                            play_info.attack_impact_sound_ids.append(configured_attack_impact_sound_ids[impact_index])
                elif action == GPB.CharacterAction.CharacterAction_Throw:
                    assert(
                        configured_throw_release_frame_number <= frame_ids.size(),
                        "角色动画配置Throw释放帧超出动作长度: sprite:%d direction:%s frameNumber:%d frameCount:%d" % [
                            sprite_id,
                            direction_key,
                            configured_throw_release_frame_number,
                            frame_ids.size(),
                        ]
                    )
                    play_info.throw_release_frame_number = configured_throw_release_frame_number
                    for sound_index in range(configured_throw_action_sound_frame_numbers.size()):
                        var sound_frame_number := configured_throw_action_sound_frame_numbers[sound_index]
                        assert(
                            sound_frame_number <= frame_ids.size(),
                            "角色动画配置Throw动作声音帧超出动作长度: sprite:%d direction:%s frameNumber:%d frameCount:%d" % [
                                sprite_id,
                                direction_key,
                                sound_frame_number,
                                frame_ids.size(),
                            ]
                        )
                        play_info.throw_action_sound_frame_numbers.append(sound_frame_number)
                        play_info.throw_action_sound_ids.append(configured_throw_action_sound_ids[sound_index])
                direction_action_frames[play_key] = play_info

        for required_direction in Constants.DIRECTION_VALUES:
            for required_action in Constants.CHARACTER_ACTION_VALUES:
                var play_key := Vector2i(int(required_direction), int(required_action))
                assert(direction_action_frames.has(play_key), "角色动画配置缺少方向动作: sprite:%d direction:%s action:%s" % [sprite_id, _direction_to_key(int(required_direction)), _action_to_key(int(required_action))])

        var sprite := Entry.new()
        sprite.id = sprite_id
        sprite.combat_radius = combat_radius
        sprite.direction_action_frames = direction_action_frames
        _by_id[sprite_id] = sprite

    assert(not _by_id.is_empty(), "角色动画配置中没有解析到 sprite 数据: %s" % Constants.CONFIG_CHARACTER_SPRITE_PATH)

# 当前动画表没有跨配置引用, 第二阶段由 ConfigCharacter.check() 校验角色引用.
func check() -> void:
    pass

# 动画表本身没有派生缓存, 第三阶段由 ConfigCharacter.assemble() 合成武器播放缓存.
func assemble() -> void:
    pass

func has_id(sprite_id: int) -> bool:
    return _by_id.has(sprite_id)

func get_by_id(sprite_id: int) -> Entry:
    return _by_id.get(sprite_id, null) as Entry

func _parse_combat_radius(raw_sprite_dict: Dictionary, sprite_id: int) -> int:
    assert(raw_sprite_dict.has(COMBAT_RADIUS_KEY), "角色动画配置缺少 combatRadius: sprite:%d" % sprite_id)
    var raw_combat_radius = raw_sprite_dict[COMBAT_RADIUS_KEY]
    assert(raw_combat_radius is int, "角色动画配置 combatRadius 必须为整数: sprite:%d value:%s" % [sprite_id, str(raw_combat_radius)])
    var combat_radius := int(raw_combat_radius)
    assert(combat_radius > 0, "角色动画配置 combatRadius 必须大于0: sprite:%d value:%d" % [sprite_id, combat_radius])
    return combat_radius

func _parse_frames_per_second_by_action(raw_sprite_dict: Dictionary, sprite_id: int) -> Dictionary:
    assert(raw_sprite_dict.has(FRAMES_PER_SECOND_BY_ACTION_KEY), "角色动画配置缺少 framesPerSecondByAction: sprite:%d" % sprite_id)
    var raw_frames_per_second_by_action = raw_sprite_dict[FRAMES_PER_SECOND_BY_ACTION_KEY]
    assert(raw_frames_per_second_by_action is Dictionary, "角色动画配置 framesPerSecondByAction 须为对象: sprite:%d" % sprite_id)
    var raw_action_frames_per_second := raw_frames_per_second_by_action as Dictionary
    assert(raw_action_frames_per_second.size() == FRAMES_PER_SECOND_ACTION_KEYS.size(), "角色动画配置 framesPerSecondByAction 必须恰好包含13个动作: sprite:%d count:%d" % [sprite_id, raw_action_frames_per_second.size()])

    for raw_action_key in raw_action_frames_per_second.keys():
        var action_key := str(raw_action_key)
        assert(FRAMES_PER_SECOND_ACTION_KEYS.has(action_key), "角色动画配置 framesPerSecondByAction 动作未知: sprite:%d action:%s" % [sprite_id, action_key])

    var result := {}
    for action_key in FRAMES_PER_SECOND_ACTION_KEYS:
        assert(raw_action_frames_per_second.has(action_key), "角色动画配置 framesPerSecondByAction 缺少动作: sprite:%d action:%s" % [sprite_id, action_key])
        var raw_frames_per_second = raw_action_frames_per_second[action_key]
        assert(raw_frames_per_second is int or raw_frames_per_second is float, "角色动画配置动作帧率必须为数值: sprite:%d action:%s value:%s" % [sprite_id, action_key, str(raw_frames_per_second)])
        var frames_per_second := float(raw_frames_per_second)
        assert(is_finite(frames_per_second) and frames_per_second > 0.0, "角色动画配置动作帧率必须为有限正数: sprite:%d action:%s value:%s" % [sprite_id, action_key, str(raw_frames_per_second)])
        result[action_key] = frames_per_second
    return result

func _parse_non_negative_frame_number(
    raw_sprite_dict: Dictionary,
    key: String,
    sprite_id: int,
    description: String
) -> int:
    assert(raw_sprite_dict.has(key), "角色动画配置缺少 %s: sprite:%d" % [key, sprite_id])
    var raw_frame_number = raw_sprite_dict[key]
    assert(raw_frame_number is int, "角色动画配置%s须为整数: sprite:%d" % [description, sprite_id])
    var frame_number := int(raw_frame_number)
    assert(frame_number >= 0, "角色动画配置%s不能小于0: sprite:%d frameNumber:%d" % [description, sprite_id, frame_number])
    return frame_number

func _parse_frame_number_list(
    raw_sprite_dict: Dictionary,
    key: String,
    sprite_id: int,
    allow_empty: bool,
    description: String
) -> Array[int]:
    assert(raw_sprite_dict.has(key), "角色动画配置缺少 %s: sprite:%d" % [key, sprite_id])
    var result: Array[int] = []
    var raw_frame_numbers = raw_sprite_dict[key]
    assert(raw_frame_numbers is Array, "角色动画配置 %s 须为数组: sprite:%d" % [key, sprite_id])
    assert(allow_empty or not (raw_frame_numbers as Array).is_empty(), "角色动画配置 %s 不能为空: sprite:%d" % [key, sprite_id])

    var previous_frame_number := 0
    for raw_frame_number in raw_frame_numbers:
        assert(raw_frame_number is int, "角色动画配置%s须为整数: sprite:%d" % [description, sprite_id])
        var frame_number := int(raw_frame_number)
        assert(frame_number > previous_frame_number, "角色动画配置%s须为严格递增的正整数: sprite:%d frameNumber:%d" % [description, sprite_id, frame_number])
        result.append(frame_number)
        previous_frame_number = frame_number
    return result

func _parse_sound_id_list(
    raw_sprite_dict: Dictionary,
    key: String,
    allowed_sound_ids: Array,
    sprite_id: int,
    description: String
) -> Array[int]:
    assert(raw_sprite_dict.has(key), "角色动画配置缺少 %s: sprite:%d" % [key, sprite_id])
    var result: Array[int] = []
    var raw_sound_ids = raw_sprite_dict[key]
    assert(raw_sound_ids is Array, "角色动画配置 %s 须为数组: sprite:%d" % [key, sprite_id])
    for raw_sound_id in raw_sound_ids:
        assert(raw_sound_id is int, "角色动画配置%sID须为整数: sprite:%d" % [description, sprite_id])
        var sound_id := int(raw_sound_id)
        assert(allowed_sound_ids.has(sound_id), "角色动画配置%sID未支持: sprite:%d soundId:%d" % [description, sprite_id, sound_id])
        result.append(sound_id)
    return result

func _direction_to_key(direction: int) -> String:
    for key in Constants.DIRECTION_BY_KEY.keys():
        if int(Constants.DIRECTION_BY_KEY[key]) == direction:
            return str(key)
    return str(direction)

func _action_to_key(action: int) -> String:
    for key in Constants.CHARACTER_ACTION_BY_KEY.keys():
        if int(Constants.CHARACTER_ACTION_BY_KEY[key]) == action:
            return str(key)
    return str(action)
