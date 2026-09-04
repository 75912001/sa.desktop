@tool
class_name MakePetPanelReference
extends RefCounted

# 该计算器只供宠物编辑器生成 pet.yaml 的 panelReference.
# 公式必须与 server/common/gameconfig/pet.panel.reference.go 保持逐项一致,
# tests/test_make_pet_core.tscn 会用完整 pet.yaml 阻止两端算法漂移.

const MAX_LEVEL := 140
const COMMON_GRADE_OFFSET := -2
const MYTHIC_GRADE_OFFSET := 2
const BALANCED_DISTRIBUTIONS: Array[Array] = [
    [2, 3, 3, 2],
    [2, 2, 3, 3],
    [3, 2, 2, 3],
    [3, 3, 2, 2],
]
const RANK_GROWTH_RANGES: Array[Array] = [
    [4.5, 5.0],
    [4.7, 5.2],
    [4.9, 5.4],
    [5.1, 5.6],
    [5.3, 5.8],
    [5.5, 6.0],
]

static func calculate(growth: Dictionary) -> Dictionary:
    var base_values := [
        int(growth.get("baseVital", 0)),
        int(growth.get("baseStr", 0)),
        int(growth.get("baseTough", 0)),
        int(growth.get("baseDex", 0)),
    ]
    var init_num := float(growth.get("initNum", 0.0))
    var rank := rank_from_base_sum(
        base_values[0] + base_values[1] + base_values[2] + base_values[3]
    )
    var growth_range := RANK_GROWTH_RANGES[rank]
    # 不使用Vector2保存区间, 避免图形浮点精度低于服务端float64而改变向零截断结果.
    var rank_average := (float(growth_range[0]) + float(growth_range[1])) / 2.0
    var level1_common := _calculate_panel_average(
        base_values, init_num, rank_average, 1, COMMON_GRADE_OFFSET
    )
    var level1_mythic := _calculate_panel_average(
        base_values, init_num, rank_average, 1, MYTHIC_GRADE_OFFSET
    )
    var level140_common := _calculate_panel_average(
        base_values, init_num, rank_average, MAX_LEVEL, COMMON_GRADE_OFFSET
    )
    var level140_mythic := _calculate_panel_average(
        base_values, init_num, rank_average, MAX_LEVEL, MYTHIC_GRADE_OFFSET
    )
    return {
        "level1CommonAverage": level1_common,
        "level1MythicAverage": level1_mythic,
        "level140CommonAverage": level140_common,
        "level140MythicAverage": level140_mythic,
        "growthRateMin": _calculate_growth_rate(level1_common, level140_common),
        "growthRateMax": _calculate_growth_rate(level1_mythic, level140_mythic),
    }

static func rank_from_base_sum(base_sum: int) -> int:
    if base_sum >= 100:
        return 0
    if base_sum >= 95:
        return 1
    if base_sum >= 90:
        return 2
    if base_sum >= 85:
        return 3
    if base_sum >= 80:
        return 4
    return 5

static func equals(actual, expected) -> bool:
    if actual is not Dictionary or expected is not Dictionary:
        return false
    var actual_data := actual as Dictionary
    var expected_data := expected as Dictionary
    for key in [
        "level1CommonAverage",
        "level1MythicAverage",
        "level140CommonAverage",
        "level140MythicAverage",
    ]:
        if not _panel_attribute_equals(actual_data.get(key), expected_data.get(key)):
            return false
    return is_equal_approx(
        float(actual_data.get("growthRateMin", NAN)),
        float(expected_data.get("growthRateMin", NAN))
    ) and is_equal_approx(
        float(actual_data.get("growthRateMax", NAN)),
        float(expected_data.get("growthRateMax", NAN))
    )

static func _calculate_panel_average(
    base_values: Array,
    init_num: float,
    rank_average: float,
    level: int,
    grade_offset: int
) -> Dictionary:
    var saved_base := [
        int(base_values[0]) + grade_offset,
        int(base_values[1]) + grade_offset,
        int(base_values[2]) + grade_offset,
        int(base_values[3]) + grade_offset,
    ]
    var initial_raw := _average_raw(saved_base, init_num)
    var upgrade_raw := _average_raw(saved_base, rank_average)
    for index in range(4):
        initial_raw[index] += upgrade_raw[index] * (level - 1)
    return _panel_from_raw(initial_raw)

static func _average_raw(saved_base: Array, multiplier: float) -> Array[int]:
    var totals: Array[int] = [0, 0, 0, 0]
    for distribution in BALANCED_DISTRIBUTIONS:
        for index in range(4):
            # int() 对正数向零截断, 与 Go 的 uint32(float64(...)) 一致.
            totals[index] += int(
                float(int(saved_base[index]) + int(distribution[index])) * multiplier
            )
    var average: Array[int] = [0, 0, 0, 0]
    for index in range(4):
        average[index] = int(totals[index] / BALANCED_DISTRIBUTIONS.size())
    return average

static func _panel_from_raw(raw: Array[int]) -> Dictionary:
    var raw_vital := raw[0]
    var raw_str := raw[1]
    var raw_tough := raw[2]
    var raw_dex := raw[3]
    return {
        "hp": int(
            (float(raw_vital) * 4.0 + float(raw_str) + float(raw_tough) + float(raw_dex))
            * 0.01
        ),
        "attack": int(
            float(raw_str) * 0.01
            + float(raw_tough) * 0.001
            + float(raw_vital) * 0.001
            + float(raw_dex) * 0.0005
        ),
        "defense": int(
            float(raw_tough) * 0.01
            + float(raw_str) * 0.001
            + float(raw_vital) * 0.001
            + float(raw_dex) * 0.0005
        ),
        "agility": int(float(raw_dex) * 0.01),
    }

static func _calculate_growth_rate(level1: Dictionary, level140: Dictionary) -> float:
    var growth_total := (
        int(level140["attack"]) - int(level1["attack"])
        + int(level140["defense"]) - int(level1["defense"])
        + int(level140["agility"]) - int(level1["agility"])
    )
    return round(float(growth_total) / float(MAX_LEVEL - 1) * 1000.0) / 1000.0

static func _panel_attribute_equals(actual, expected) -> bool:
    if actual is not Dictionary or expected is not Dictionary:
        return false
    var actual_data := actual as Dictionary
    var expected_data := expected as Dictionary
    for key in ["hp", "attack", "defense", "agility"]:
        if not actual_data.has(key) or int(actual_data[key]) != int(expected_data.get(key, -1)):
            return false
    return true
