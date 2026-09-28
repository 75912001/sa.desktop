@tool
class_name CombatFormation
extends Node

# CombatFormation 由 project.godot 注册为 GCombatFormation Autoload.
# 它只负责战斗展示的站位纯计算, 不读取配置, 不创建战斗单位节点, 也不访问窗口状态.
# CombatScene 会通过全局 GCombatFormation 读取锚点并交给具体 FramePlayer.

# 战斗初始站位固定为窗口坐标. position_index 仍使用协议中的 0-9,
# 这里按数组顺序映射到配置注释里的 1-10 号点位. 原版14ms、32方向和speed code计算
# 用于投射物与注视转向等原版行为换算; 单位位移由CombatScene使用60Hz物理Tween并以整数坐标绘制.
const ORIGINAL_BATTLE_UPDATE_SECONDS := 0.014
const ORIGINAL_MOVEMENT_DIRECTION_COUNT := 32
const ORIGINAL_MOVEMENT_ANIMATION_DIRECTION_CHANGE_THRESHOLD := 2
const ORIGINAL_MOVEMENT_FIXED_SCALE := 256.0
const ORIGINAL_MOVEMENT_FIXED_UNITS_PER_SPEED_CODE := 64
const ORIGINAL_MOVEMENT_SECTOR_RADIANS := TAU / float(ORIGINAL_MOVEMENT_DIRECTION_COUNT)
const CAMP_ENTRANCE_OFFSET := Vector2(300.0, 300.0)
const CAMP_ENTRANCE_SPEED_CODE := 0x0c
const CAMP_ENTRANCE_STOP_DISTANCE := CAMP_ENTRANCE_SPEED_CODE >> 2
const MELEE_ATTACK_STOP_DISTANCE := 64
const MELEE_MOVEMENT_SPEED_CODE := 0x20
const MELEE_RETURN_STOP_DISTANCE := MELEE_MOVEMENT_SPEED_CODE >> 2

const INITIATOR_POSITIONS: Array[Vector2] = [
    Vector2(517.0, 384.0),
    Vector2(485.0, 408.0),
    Vector2(549.0, 360.0),
    Vector2(453.0, 432.0),
    Vector2(581.0, 336.0),
    Vector2(421.0, 312.0),
    Vector2(357.0, 360.0),
    Vector2(485.0, 264.0),
    Vector2(293.0, 408.0),
    Vector2(549.0, 216.0),
]

const DEFENDER_POSITIONS: Array[Vector2] = [
    Vector2(101.0, 150.0),
    Vector2(69.0, 174.0),
    Vector2(133.0, 126.0),
    Vector2(37.0, 198.0),
    Vector2(165.0, 102.0),
    Vector2(197.0, 202.0),
    Vector2(133.0, 250.0),
    Vector2(261.0, 154.0),
    Vector2(69.0, 298.0),
    Vector2(325.0, 106.0),
]

func position_for(camp: int, position_index: int) -> Vector2:
    assert(camp == PB.CombatCamp.CombatCamp_Initiator or camp == PB.CombatCamp.CombatCamp_Defender, "未知战斗阵营: %d" % camp)
    assert(position_index >= 0 and position_index < PB.CombatCampPosition.CombatCampPosition_Count, "战斗站位索引越界: %d" % position_index)

    if camp == PB.CombatCamp.CombatCamp_Defender:
        return DEFENDER_POSITIONS[position_index]

    return INITIATOR_POSITIONS[position_index]


func movement_distance(from_anchor: Vector2, target_anchor: Vector2) -> int:
    # 原版方向和距离只读取整数坐标; 小数部分单独作为0-255余数参与下一次位移.
    # floori可以在单位尚处于屏幕负坐标时保持与原版有符号高位完全一致.
    var delta_x := absi(floori(target_anchor.x) - floori(from_anchor.x))
    var delta_y := absi(floori(target_anchor.y) - floori(from_anchor.y))
    var distance_scale := maxi(delta_x >> 6, delta_y >> 6) + 1
    var normalized_x := floori(float(delta_x) / float(distance_scale))
    var normalized_y := floori(float(delta_y) / float(distance_scale))
    var normalized_distance := floori(sqrt(float(normalized_x * normalized_x + normalized_y * normalized_y)))
    return normalized_distance * distance_scale


func melee_attack_distance(from_anchor: Vector2, target_anchor: Vector2) -> int:
    return movement_distance(from_anchor, target_anchor)


func movement_direction_index(from_anchor: Vector2, target_anchor: Vector2) -> int:
    var offset := Vector2(
        floori(target_anchor.x) - floori(from_anchor.x),
        floori(target_anchor.y) - floori(from_anchor.y)
    )
    assert(offset.length_squared() > 0.0, "战斗移动方向不能使用重合锚点.")
    var clockwise_radians := fposmod(atan2(offset.x, -offset.y), TAU)
    return posmod(
        floori((clockwise_radians + ORIGINAL_MOVEMENT_SECTOR_RADIANS * 0.5) / ORIGINAL_MOVEMENT_SECTOR_RADIANS),
        ORIGINAL_MOVEMENT_DIRECTION_COUNT
    )


func melee_attack_direction_index(from_anchor: Vector2, target_anchor: Vector2) -> int:
    return movement_direction_index(from_anchor, target_anchor)


func should_update_movement_animation_direction(previous_direction_index: int, next_direction_index: int) -> bool:
    assert(previous_direction_index >= 0 and previous_direction_index < ORIGINAL_MOVEMENT_DIRECTION_COUNT, "战斗移动上次显示方向越界: %d" % previous_direction_index)
    assert(next_direction_index >= 0 and next_direction_index < ORIGINAL_MOVEMENT_DIRECTION_COUNT, "战斗移动下次显示方向越界: %d" % next_direction_index)
    var direction_difference := absi(next_direction_index - previous_direction_index)
    var circular_distance := mini(
        direction_difference,
        ORIGINAL_MOVEMENT_DIRECTION_COUNT - direction_difference
    )
    return circular_distance >= ORIGINAL_MOVEMENT_ANIMATION_DIRECTION_CHANGE_THRESHOLD


func movement_direction_index_from_animation(animation_direction: int) -> int:
    match animation_direction:
        PB.AssetDirection.AssetDirection_Up:
            return 0
        PB.AssetDirection.AssetDirection_UpRight:
            return 4
        PB.AssetDirection.AssetDirection_Right:
            return 8
        PB.AssetDirection.AssetDirection_DownRight:
            return 12
        PB.AssetDirection.AssetDirection_Down:
            return 16
        PB.AssetDirection.AssetDirection_DownLeft:
            return 20
        PB.AssetDirection.AssetDirection_Left:
            return 24
        PB.AssetDirection.AssetDirection_UpLeft:
            return 28
    assert(false, "战斗动画方向无法映射到原版32方向: %d" % animation_direction)
    return 0


func turn_movement_direction_towards(current_direction: int, target_direction: int) -> int:
    assert(current_direction >= 0 and current_direction < ORIGINAL_MOVEMENT_DIRECTION_COUNT, "战斗当前方向越界: %d" % current_direction)
    assert(target_direction >= 0 and target_direction < ORIGINAL_MOVEMENT_DIRECTION_COUNT, "战斗目标方向越界: %d" % target_direction)
    var direction_delta := target_direction - current_direction
    if direction_delta > ORIGINAL_MOVEMENT_DIRECTION_COUNT / 2:
        direction_delta -= ORIGINAL_MOVEMENT_DIRECTION_COUNT
    elif direction_delta < -ORIGINAL_MOVEMENT_DIRECTION_COUNT / 2:
        direction_delta += ORIGINAL_MOVEMENT_DIRECTION_COUNT
    if direction_delta > 0:
        return posmod(current_direction + 1, ORIGINAL_MOVEMENT_DIRECTION_COUNT)
    if direction_delta < 0:
        return posmod(current_direction - 1, ORIGINAL_MOVEMENT_DIRECTION_COUNT)
    return current_direction


func movement_animation_direction(direction_index: int) -> int:
    assert(direction_index >= 0 and direction_index < ORIGINAL_MOVEMENT_DIRECTION_COUNT, "战斗移动动画方向越界: %d" % direction_index)
    var original_direction := ((((direction_index + 2) >> 2) + 4) & 7)
    match original_direction:
        0:
            return PB.AssetDirection.AssetDirection_Down
        1:
            return PB.AssetDirection.AssetDirection_DownLeft
        2:
            return PB.AssetDirection.AssetDirection_Left
        3:
            return PB.AssetDirection.AssetDirection_UpLeft
        4:
            return PB.AssetDirection.AssetDirection_Up
        5:
            return PB.AssetDirection.AssetDirection_UpRight
        6:
            return PB.AssetDirection.AssetDirection_Right
        7:
            return PB.AssetDirection.AssetDirection_DownRight
    assert(false, "战斗移动动画方向映射失败: %d" % direction_index)
    return PB.AssetDirection.AssetDirection_Unspecified


func melee_animation_direction(direction_index: int) -> int:
    return movement_animation_direction(direction_index)


func movement_step(direction_index: int, speed_code: int) -> Vector2:
    assert(direction_index >= 0 and direction_index < ORIGINAL_MOVEMENT_DIRECTION_COUNT, "战斗移动方向越界: %d" % direction_index)
    assert(speed_code > 0, "战斗移动speed code必须为正数: %d" % speed_code)
    var radians := float(direction_index) * ORIGINAL_MOVEMENT_SECTOR_RADIANS
    var fixed_length := speed_code * ORIGINAL_MOVEMENT_FIXED_UNITS_PER_SPEED_CODE
    var fixed_x := int(sin(radians) * float(fixed_length))
    var fixed_y := int(-cos(radians) * float(fixed_length))
    return Vector2(float(fixed_x), float(fixed_y)) / ORIGINAL_MOVEMENT_FIXED_SCALE


func movement_step_towards(from_anchor: Vector2, target_anchor: Vector2, speed_code: int) -> Vector2:
    return movement_step(movement_direction_index(from_anchor, target_anchor), speed_code)


func melee_movement_step(direction_index: int) -> Vector2:
    return movement_step(direction_index, MELEE_MOVEMENT_SPEED_CODE)


func melee_movement_step_towards(from_anchor: Vector2, target_anchor: Vector2) -> Vector2:
    return movement_step_towards(from_anchor, target_anchor, MELEE_MOVEMENT_SPEED_CODE)


func z_index_for(camp: int, position_index: int) -> int:
    # Godot 2D 中 z_index 越大越后绘制. 直接按锚点 y 排序, 可以让屏幕下方单位覆盖上方单位.
    return int(position_for(camp, position_index).y)
