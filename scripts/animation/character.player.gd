class_name CharacterFramePlayer
extends FramePlayer

# CharacterFramePlayer 是角色专用播放器.
# 它只处理角色配置, 武器动作参数和角色显示入口, 逐帧播放和绘制复用 FramePlayer.
# 角色和宠物的配置维度不同: 角色播放 key 包含 direction, weapon, action.
# 因此角色入口单独放在这里, 避免底层 FramePlayer 继续知道武器类型或角色动作枚举.

# 当前动作配置的 1-based 攻击表现命中帧; 非攻击动作为空.
var attack_impact_frame_numbers: Array[int] = []
var attack_impact_sound_ids: Array[int] = []
# 当前动作配置的 1-based 攻击动作声音帧及对应音效ID; 非攻击动作为空.
var attack_action_sound_frame_numbers: Array[int] = []
var attack_action_sound_ids: Array[int] = []
# 当前Throw动作的原版投射物释放帧和动作音效元数据; 非Throw动作为0和空数组.
var throw_release_frame_number := 0
var throw_action_sound_frame_numbers: Array[int] = []
var throw_action_sound_ids: Array[int] = []

# 按角色 ID 直接播放一个动作.
# target_anchor_position 使用父节点或窗口内容坐标系, 表示角色锚点要落到的位置.
func play_character(character_id: int, weapon: int, direction: int, action: int, target_anchor_position: Vector2) -> bool:
    weapon = Constants.character_animation_weapon_type(weapon)
    # 角色显示必须同时具备方向, 武器和动作. 任意 Unknown 都表示调用方边界转换失败.
    assert(direction != GPB.AssetDirection.AssetDirection_Unspecified, "角色动画显示方向未知: character=%d direction=%d" % [character_id, direction])
    assert(weapon != GPB.CharacterWeaponType.CharacterWeaponType_Unspecified, "角色武器类型未知: character=%d weapon=%d" % [character_id, weapon])
    assert(action != GPB.CharacterAction.CharacterAction_Unspecified, "角色动画动作未知: character=%d action=%d" % [character_id, action])

    # ConfigCharacter.Entry 保存角色级共享 atlas/frame_by_id 和结构化动作帧表.
    # get_by_id() 负责按需懒加载图集, 播放器只消费已经组装好的 Entry.
    var entry := GCfgMgr.character.get_by_id(character_id)
    assert(entry != null, "角色配置不存在: character=%d" % character_id)
    var sprite_id := int(entry.sprite_id_by_weapon.get(weapon, -1))
    var sprite_entry := GCfgMgr.character_sprite.get_by_id(sprite_id)
    assert(sprite_entry != null, "角色动画配置不存在: character=%d weapon=%d sprite=%d" % [character_id, weapon, sprite_id])

    # 配置加载阶段已经保证合法角色具备完整动作帧表; 角色帧表 key 是 direction + weapon + action.
    var play_info := entry.get_play_info(direction, weapon, action)
    # 所有角色动作直接使用配置 FPS, 保证普通展示和战斗共享同一动作速度.
    attack_action_sound_frame_numbers = play_info.attack_action_sound_frame_numbers.duplicate()
    attack_action_sound_ids = play_info.attack_action_sound_ids.duplicate()
    attack_impact_frame_numbers = play_info.attack_impact_frame_numbers.duplicate()
    attack_impact_sound_ids = play_info.attack_impact_sound_ids.duplicate()
    throw_release_frame_number = play_info.throw_release_frame_number
    throw_action_sound_frame_numbers = play_info.throw_action_sound_frame_numbers.duplicate()
    throw_action_sound_ids = play_info.throw_action_sound_ids.duplicate()

    # FramePlayer 的局部原点就是动画锚点, 战斗站位可以直接写到节点 position.
    play(
        entry.atlas,
        entry.frame_by_id,
        play_info.ids,
        play_info.frames_per_second,
        Constants.ANIMATION_DEFAULT_LOOP
    )
    position = target_anchor_position
    # 角色资源同样是像素图集, 最近邻过滤能保持边缘清晰.
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    disable_guides()
    return true

# 按角色和骑宠 ID 播放已经装配的组合动画. 任务 NPC 等只读展示入口复用这条路径,
# 不把 character.sprite ID 或资源文件名泄漏到业务配置中.
func play_character_mount(character_id: int, pet_id: int, direction: int, action: int, target_anchor_position: Vector2) -> bool:
    assert(direction != GPB.AssetDirection.AssetDirection_Unspecified, "角色骑乘动画显示方向未知: character=%d pet=%d direction=%d" % [character_id, pet_id, direction])
    assert(action != GPB.CharacterAction.CharacterAction_Unspecified, "角色骑乘动画动作未知: character=%d pet=%d action=%d" % [character_id, pet_id, action])
    var entry := GCfgMgr.character.get_by_id(character_id)
    assert(entry != null, "角色配置不存在: character=%d" % character_id)
    var mount_resource := entry.get_mount_resource(pet_id)
    assert(mount_resource != null, "角色骑宠配置不存在: character=%d pet=%d" % [character_id, pet_id])
    var play_info := mount_resource.get_play_info(direction, action)
    assert(play_info != null, "角色骑宠播放信息不存在: character=%d pet=%d" % [character_id, pet_id])

    attack_action_sound_frame_numbers = play_info.attack_action_sound_frame_numbers.duplicate()
    attack_action_sound_ids = play_info.attack_action_sound_ids.duplicate()
    attack_impact_frame_numbers = play_info.attack_impact_frame_numbers.duplicate()
    attack_impact_sound_ids = play_info.attack_impact_sound_ids.duplicate()
    throw_release_frame_number = play_info.throw_release_frame_number
    throw_action_sound_frame_numbers = play_info.throw_action_sound_frame_numbers.duplicate()
    throw_action_sound_ids = play_info.throw_action_sound_ids.duplicate()
    play(
        mount_resource.get_atlas(),
        mount_resource.frame_table.frame_by_id,
        play_info.ids,
        play_info.frames_per_second,
        Constants.ANIMATION_DEFAULT_LOOP
    )
    position = target_anchor_position
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    disable_guides()
    return true
