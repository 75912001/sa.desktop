class_name CombatStatusBar
extends Node2D

# 原版战场状态条由一张空框图片和客户端即时绘制的数值填充组成.
# 本节点只负责单个单位的HUD绘制, 不读取协议、不判断阵营, 也不拥有战斗数值状态.

const LOCAL_CHARACTER_FRAME_ID := 8806
const LOCAL_PET_FRAME_ID := 8807
const ALLY_FRAME_ID := 8805
const SUPPORTED_FRAME_IDS := [LOCAL_CHARACTER_FRAME_ID, LOCAL_PET_FRAME_ID, ALLY_FRAME_ID]

const UNIT_ANCHOR_OFFSET := Vector2(0.0, -80.0)
const FILL_WIDTH_PIXELS := 40
const FILL_HEIGHT_PIXELS := 2.0
const LOCAL_CHARACTER_HP_POSITION := Vector2(-21.0, -3.0)
const LOCAL_CHARACTER_MP_POSITION := Vector2(-21.0, 1.0)
const SINGLE_HP_POSITION := Vector2(-21.0, -1.0)
const HP_COLOR := Color8(0, 255, 0)
const MP_COLOR := Color8(255, 255, 0)

var frame_id := 0
var current_hp := 0
var maximum_hp := 0
var current_mp := 0
var maximum_mp := 0
var shows_mp := false
var phase_visible := true

var _frame_table: AssetsConfig.FrameTable
var _atlas: Texture2D
var _values_valid := false

func configure(source_frame_table: AssetsConfig.FrameTable, source_frame_id: int, should_show_mp: bool) -> bool:
    var mp_mode_valid := should_show_mp == (source_frame_id == LOCAL_CHARACTER_FRAME_ID)
    assert(source_frame_table != null, "战场状态条缺少通用帧表.")
    assert(SUPPORTED_FRAME_IDS.has(source_frame_id), "战场状态条帧ID不受支持: %d." % source_frame_id)
    assert(mp_mode_valid, "只有8806本地角色状态条允许显示MP: frame=%d." % source_frame_id)
    assert(
        source_frame_table != null and source_frame_table.frame_by_id.has(source_frame_id),
        "通用图集缺少战场状态条帧: %d." % source_frame_id
    )
    if source_frame_table == null \
        or not SUPPORTED_FRAME_IDS.has(source_frame_id) \
        or not mp_mode_valid \
        or not source_frame_table.frame_by_id.has(source_frame_id):
        return false

    _frame_table = source_frame_table
    _atlas = source_frame_table.get_atlas()
    assert(_atlas != null, "战场状态条图集加载失败.")
    if _atlas == null:
        return false

    frame_id = source_frame_id
    shows_mp = should_show_mp
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    queue_redraw()
    return true

func set_values(next_hp: int, next_maximum_hp: int, next_mp: int = 0, next_maximum_mp: int = 0) -> bool:
    var hp_valid := next_maximum_hp > 0 and next_hp >= 0 and next_hp <= next_maximum_hp
    var mp_valid := not shows_mp \
        or (next_maximum_mp > 0 and next_mp >= 0 and next_mp <= next_maximum_mp)
    assert(
        hp_valid,
        "战场HP状态非法: current=%d max=%d." % [next_hp, next_maximum_hp]
    )
    assert(
        mp_valid,
        "战场MP状态非法: current=%d max=%d." % [next_mp, next_maximum_mp]
    )
    if not hp_valid or not mp_valid:
        _values_valid = false
        _refresh_visibility()
        return false

    current_hp = next_hp
    maximum_hp = next_maximum_hp
    current_mp = next_mp
    maximum_mp = next_maximum_mp
    _values_valid = true
    # 原版HP为0时连空框也不绘制. 复活或治疗后再次写入正值会立即恢复显示.
    _refresh_visibility()
    queue_redraw()
    return true

func set_phase_visible(should_be_visible: bool) -> void:
    phase_visible = should_be_visible
    _refresh_visibility()
    queue_redraw()

func _refresh_visibility() -> void:
    # 数值更新和战斗阶段是两条独立状态链. 正式攻击动作期间即使收到HP变化,
    # 也必须保持隐藏, 直到下一回合重新进入原版允许绘制状态条的阶段.
    visible = phase_visible and _values_valid and current_hp > 0

static func calculate_fill_width(current_value: int, maximum_value: int) -> int:
    assert(maximum_value > 0, "状态条最大值必须大于0: %d." % maximum_value)
    assert(
        current_value >= 0 and current_value <= maximum_value,
        "状态条当前值越界: current=%d max=%d." % [current_value, maximum_value]
    )
    if maximum_value <= 0 or current_value < 0 or current_value > maximum_value:
        return 0
    # 原版直接截断小数, 不四舍五入, 也不为非零数值强制保留1px.
    return floori(float(current_value) / float(maximum_value) * float(FILL_WIDTH_PIXELS))

func _draw() -> void:
    if _frame_table == null or _atlas == null or frame_id == 0 or current_hp <= 0:
        return

    var frame := _frame_table.frame_by_id.get(frame_id, null) as TexturePackerFrame
    if frame == null:
        return
    draw_texture_rect_region(
        _atlas,
        Rect2(-frame.anchor_position, frame.region.size),
        frame.region
    )

    var hp_position := LOCAL_CHARACTER_HP_POSITION if shows_mp else SINGLE_HP_POSITION
    var hp_width := calculate_fill_width(current_hp, maximum_hp)
    if hp_width > 0:
        draw_rect(
            Rect2(hp_position, Vector2(float(hp_width), FILL_HEIGHT_PIXELS)),
            HP_COLOR
        )

    if not shows_mp:
        return
    var mp_width := calculate_fill_width(current_mp, maximum_mp)
    if mp_width > 0:
        draw_rect(
            Rect2(LOCAL_CHARACTER_MP_POSITION, Vector2(float(mp_width), FILL_HEIGHT_PIXELS)),
            MP_COLOR
        )
