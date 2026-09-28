extends Node

# GPetCalculator 只负责把服务端记录中的 Raw 四维换算为客户端面板值,
# 并计算实际成长、总成长和预测值. 宠物和敌人均由服务端生成,
# 客户端不保存模板成长基础四维, 不实现随机生成或升级算法.

# 根据宠物 Raw 四维分别计算战斗面板属性.
# 面板公式来自 config/pet.yaml 顶部注释; 这里拆成四个 int 返回函数, 让调用方按需要写入 CombatUnitAttribute.
func calculate_pet_hp(raw_vital: int, raw_str: int, raw_tough: int, raw_dex: int) -> int:
	return int((float(raw_vital) * 4.0 + float(raw_str) + float(raw_tough) + float(raw_dex)) * 0.01)

func calculate_pet_attack(raw_vital: int, raw_str: int, raw_tough: int, raw_dex: int) -> int:
	return int(float(raw_str) * 0.01 + float(raw_tough) * 0.001 + float(raw_vital) * 0.001 + float(raw_dex) * 0.0005)

func calculate_pet_defense(raw_vital: int, raw_str: int, raw_tough: int, raw_dex: int) -> int:
	return int(float(raw_tough) * 0.01 + float(raw_str) * 0.001 + float(raw_vital) * 0.001 + float(raw_dex) * 0.0005)

func calculate_pet_agility(_raw_vital: int, _raw_str: int, _raw_tough: int, raw_dex: int) -> int:
	return int(float(raw_dex) * 0.01)

# 根据同一只宠物的成长基准和当前快照计算每级实际成长.
# 调用方只在当前等级高于基准等级时调用, 避免没有升级样本时伪造成长数据.
func calculate_pet_observed_growth(
	baseline_value: int,
	current_value: int,
	baseline_level: int,
	current_level: int
) -> float:
	assert(baseline_level >= int(GPB.Constants.Constants_Level_Min), "宠物成长基准等级非法: %d" % baseline_level)
	assert(current_level > baseline_level, "宠物当前等级必须高于成长基准等级: baseline:%d current:%d" % [baseline_level, current_level])
	assert(current_value >= baseline_value, "宠物当前属性不能低于成长基准: baseline:%d current:%d" % [baseline_value, current_value])
	return float(current_value - baseline_value) / float(current_level - baseline_level)

# 总成长沿用宠物资料的传统展示口径, 只合计攻击、防御和敏捷成长, 不把耐久成长计入总值.
func calculate_pet_total_growth(attack_growth: float, defense_growth: float, agility_growth: float) -> float:
	assert(attack_growth >= 0.0 and defense_growth >= 0.0 and agility_growth >= 0.0, "宠物总成长不能包含负数成长")
	return attack_growth + defense_growth + agility_growth

# 使用实际成长线性外推目标等级属性. 成长保留完整精度参与计算, 仅最终面板值四舍五入为整数.
func predict_pet_attribute(baseline_value: int, growth: float, baseline_level: int, target_level: int) -> int:
	assert(baseline_level >= int(GPB.Constants.Constants_Level_Min), "宠物成长基准等级非法: %d" % baseline_level)
	assert(target_level >= baseline_level, "宠物预测等级不能低于成长基准等级: baseline:%d target:%d" % [baseline_level, target_level])
	assert(growth >= 0.0, "宠物预测成长不能为负数: %f" % growth)
	return roundi(float(baseline_value) + growth * float(target_level - baseline_level))
