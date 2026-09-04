class_name ConfigSkill
extends RefCounted

# 统一读取 config/skill.yaml 的角色与宠物共用技能配置.
# 业务模块只保存技能 ID, 名称和说明等共享定义由本类提供唯一查询入口.
# 宠物槽位引用是否合法由 ConfigPet.check() 在跨配置检查阶段验证.

class Entry extends RefCounted:
	var id: int
	var name: String
	var description: String
	# cost字段是否存在决定宠物能否学习; cost=0仍是明确配置的免费技能.
	var pet_learnable: bool
	var cost: int
	# 非连续攻击为0, 连续攻击保存服务端权威段数1-10.
	var continuation_attack_segment_count: int
	# 非一击必杀倍率为0; 实际伤害和闪避结算由服务端执行.
	var mighty_attack_damage_multiplier: int
	var mighty_attack_target_dodge_bonus: int
	# 普通中毒的行动次数用于识别已接入技能; 实际附毒和扣血均读取服务端结果.
	var poison_attack_duration_actions: int
	var poison_attack_percent_modifier: int
	# 蓄力回合数用于识别突击技能; 跨回合计数和释放时点只由服务端决定.
	var charge_attack_rounds: int
	var charge_attack_percent_modifier: int
	# 手下留情只标记选招能力, 留1HP及0伤害命中结果由服务端结算.
	var show_mercy: bool

	func show() -> String:
		return name

# 技能 ID -> Entry.
# Dictionary[int, Entry] 的 int 表示 config/skill.yaml 中 skill 段的技能 ID.
# ConfigManager.get_shared() 首次创建共享管理器时统一加载, 后续查询复用这份内存缓存.
var _by_id: Dictionary[int, Entry] = {}

# 配置管理流程的第一步.
# 读取 skill 段并建立技能 ID 索引; 同一配置文件内的结构, 字段和重复 ID 在这里校验.
func load() -> void:
	var config_data := ConfigManager.load_yaml(Constants.CONFIG_SKILL_PATH)
	assert(config_data.has("skill"), "技能配置缺少 skill 段: %s" % Constants.CONFIG_SKILL_PATH)
	var raw_skills = config_data.get("skill", [])
	assert(raw_skills is Array, "技能配置 skill 段不是数组: %s" % Constants.CONFIG_SKILL_PATH)
	assert(not (raw_skills as Array).is_empty(), "技能配置中没有解析到 skill 数据: %s" % Constants.CONFIG_SKILL_PATH)

	for skill_item in raw_skills:
		assert(skill_item is Dictionary, "技能条目须为对象: %s" % Constants.CONFIG_SKILL_PATH)
		var skill_data := skill_item as Dictionary

		var entry := Entry.new()
		entry.id = int(skill_data.get("id", 0))
		assert(Share.is_skill_id(entry.id), "技能ID超出范围: %d" % entry.id)
		assert(not _by_id.has(entry.id), "技能ID重复: %d" % entry.id)

		entry.name = str(skill_data.get("name", ""))
		assert(not entry.name.is_empty(), "技能名称为空: ID:%d" % entry.id)
		entry.description = str(skill_data.get("description", ""))
		assert(not entry.description.is_empty(), "技能描述为空: ID:%d" % entry.id)

		entry.pet_learnable = skill_data.has("cost")
		entry.cost = 0
		if entry.pet_learnable:
			var raw_cost = skill_data["cost"]
			assert(raw_cost is int, "技能 cost 必须为非负整数: ID:%d" % entry.id)
			entry.cost = int(raw_cost)
			assert(entry.cost >= 0, "技能 cost 不能为负数: ID:%d" % entry.id)

		entry.continuation_attack_segment_count = 0
		assert(
			int(skill_data.has("continuationAttack")) + int(skill_data.has("mightyAttack")) \
				+ int(skill_data.has("poisonAttack")) + int(skill_data.has("chargeAttack")) + int(skill_data.has("showMercy")) <= 1,
			"技能 continuationAttack, mightyAttack, poisonAttack, chargeAttack 和 showMercy 互斥: ID:%d" % entry.id
		)
		if skill_data.has("continuationAttack"):
			var continuation_attack = skill_data["continuationAttack"]
			assert(continuation_attack is Dictionary, "技能 continuationAttack 必须为对象: ID:%d" % entry.id)
			var continuation_attack_data := continuation_attack as Dictionary
			assert(continuation_attack_data.has("segmentCount"), "连续攻击缺少 segmentCount: ID:%d" % entry.id)
			var raw_segment_count = continuation_attack_data["segmentCount"]
			assert(raw_segment_count is int, "连续攻击 segmentCount 必须为整数: ID:%d" % entry.id)
			entry.continuation_attack_segment_count = int(raw_segment_count)
			assert(
				entry.continuation_attack_segment_count >= 1 and entry.continuation_attack_segment_count <= 10,
				"连续攻击 segmentCount 超出1至10范围: ID:%d" % entry.id
			)

		entry.mighty_attack_damage_multiplier = 0
		entry.mighty_attack_target_dodge_bonus = 0
		if skill_data.has("mightyAttack"):
			var mighty_attack = skill_data["mightyAttack"]
			assert(mighty_attack is Dictionary, "技能 mightyAttack 必须为对象: ID:%d" % entry.id)
			var mighty_attack_data := mighty_attack as Dictionary
			var raw_multiplier = mighty_attack_data.get("damageMultiplier")
			var raw_dodge_bonus = mighty_attack_data.get("targetDodgeBonus")
			assert(raw_multiplier is int, "一击必杀 damageMultiplier 必须为整数: ID:%d" % entry.id)
			assert(raw_dodge_bonus is int, "一击必杀 targetDodgeBonus 必须为整数: ID:%d" % entry.id)
			entry.mighty_attack_damage_multiplier = int(raw_multiplier)
			entry.mighty_attack_target_dodge_bonus = int(raw_dodge_bonus)
			assert(
				entry.mighty_attack_damage_multiplier >= 1 and entry.mighty_attack_damage_multiplier <= 655,
				"一击必杀 damageMultiplier 超出1至655范围: ID:%d" % entry.id
			)
			assert(
				entry.mighty_attack_target_dodge_bonus >= 0 and entry.mighty_attack_target_dodge_bonus <= 32767,
				"一击必杀 targetDodgeBonus 超出0至32767范围: ID:%d" % entry.id
			)

		entry.poison_attack_duration_actions = 0
		entry.poison_attack_percent_modifier = 0
		if skill_data.has("poisonAttack"):
			var poison_attack = skill_data["poisonAttack"]
			assert(poison_attack is Dictionary, "技能 poisonAttack 必须为对象: ID:%d" % entry.id)
			var poison_attack_data := poison_attack as Dictionary
			var raw_duration = poison_attack_data.get("durationActions")
			var raw_attack_modifier = poison_attack_data.get("attackPercentModifier")
			assert(raw_duration is int, "猛毒攻击 durationActions 必须为整数: ID:%d" % entry.id)
			assert(raw_attack_modifier is int, "猛毒攻击 attackPercentModifier 必须为整数: ID:%d" % entry.id)
			entry.poison_attack_duration_actions = int(raw_duration)
			entry.poison_attack_percent_modifier = int(raw_attack_modifier)
			assert(
				entry.poison_attack_duration_actions >= 1 and entry.poison_attack_duration_actions <= 32767,
				"猛毒攻击 durationActions 超出1至32767范围: ID:%d" % entry.id
			)
			assert(
				entry.poison_attack_percent_modifier >= -100 and entry.poison_attack_percent_modifier <= 0,
				"猛毒攻击 attackPercentModifier 超出-100至0范围: ID:%d" % entry.id
			)

		entry.charge_attack_rounds = 0
		entry.charge_attack_percent_modifier = 0
		if skill_data.has("chargeAttack"):
			var charge_attack = skill_data["chargeAttack"]
			assert(charge_attack is Dictionary, "技能 chargeAttack 必须为对象: ID:%d" % entry.id)
			var charge_attack_data := charge_attack as Dictionary
			var raw_rounds = charge_attack_data.get("chargeRounds")
			var raw_attack_modifier = charge_attack_data.get("attackPercentModifier")
			assert(raw_rounds is int, "突击 chargeRounds 必须为整数: ID:%d" % entry.id)
			assert(raw_attack_modifier is int, "突击 attackPercentModifier 必须为整数: ID:%d" % entry.id)
			entry.charge_attack_rounds = int(raw_rounds)
			entry.charge_attack_percent_modifier = int(raw_attack_modifier)
			assert(
				entry.charge_attack_rounds >= 1 and entry.charge_attack_rounds <= 10,
				"突击 chargeRounds 超出1至10范围: ID:%d" % entry.id
			)
			assert(
				entry.charge_attack_percent_modifier >= 0 and entry.charge_attack_percent_modifier <= 32767,
				"突击 attackPercentModifier 超出0至32767范围: ID:%d" % entry.id
			)

		entry.show_mercy = skill_data.has("showMercy")
		if entry.show_mercy:
			var show_mercy = skill_data["showMercy"]
			assert(show_mercy is Dictionary, "技能 showMercy 必须为空对象: ID:%d" % entry.id)
			assert((show_mercy as Dictionary).is_empty(), "手下留情 showMercy 不接受参数: ID:%d" % entry.id)

		_by_id[entry.id] = entry

# 配置管理流程的第二步.
# 技能配置没有跨表引用, 单表结构已在 load() 阶段完成.
func check() -> void:
	pass

# 配置管理流程的第三步.
# 技能配置没有额外派生缓存, 保留空实现以匹配配置管理生命周期.
func assemble() -> void:
	pass

# 返回 config/skill.yaml 中声明过的技能 ID.
# Godot 4 Dictionary 会保留插入顺序, 这里的 keys() 顺序与 YAML 中 skill 段的声明顺序一致.
func get_ids() -> Array[int]:
	var ids: Array[int] = []
	for skill_id in _by_id.keys():
		ids.append(int(skill_id))
	return ids

# 判断 config/skill.yaml 是否声明了指定技能 ID.
func has_id(skill_id: int) -> bool:
	return _by_id.has(skill_id)

# 根据技能 ID 返回结构化共享技能配置.
func get_by_id(skill_id: int) -> Entry:
	return _by_id.get(skill_id, null) as Entry
