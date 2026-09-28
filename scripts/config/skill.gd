class_name ConfigSkill
extends RefCounted

# 统一读取 config/技能.yaml 的角色与宠物共用技能配置.
# 业务模块只保存技能 ID, 名称和说明等共享定义由本类提供唯一查询入口.
# 宠物槽位引用是否合法由 ConfigPet.check() 在跨配置检查阶段验证.

class Entry extends RefCounted:
	var id: int
	var name: String
	var description: String
	var usable_by_character: bool
	var usable_by_pet: bool
	var mp_cost: int
	var target_scope: String
	# 五系精灵在YAML中各自使用独立参数块; 客户端只缓存当前技能已校验后的公共消费字段.
	var status_spirit_kind: String
	var status_id: int
	var status_duration_actions: int
	var status_base_success: int
	var status_level_difference_range: int
	var cast_effect_id: int
	var receive_effect_id: int
	var status_effect_id: int
	# 三种治疗精灵保留独立行为名和表现参数, 不依赖旧技能ID数组.
	var healing_spirit_kind: String
	var heal_power: int
	var heal_cast_effect_id: int
	var heal_effect_id: int
	# 五类净化精灵只缓存需要解除的状态和两段表现, 实际清除结果由服务端Remove delta决定.
	var status_recovery_kind: String
	var recovery_status_id: int
	var recovery_cast_effect_id: int
	var cleanse_effect_id: int
	# 非连续攻击为0, 连续攻击保存服务端权威段数1-10.
	var continuation_attack_segment_count: int
	# 非一击必杀倍率为0; 实际伤害和闪避结算由服务端执行.
	var mighty_attack_damage_multiplier: int
	var mighty_attack_target_dodge_bonus: int
	# 普通中毒的行动次数用于识别已接入技能; 实际附毒和扣血均读取服务端结果.
	var poison_attack_duration_actions: int
	var poison_attack_percent_modifier: int
	# 普通石化攻击复用既有Stone状态表现; 客户端只用时长识别技能, 结算由服务端权威下发.
	var stone_attack_duration_actions: int
	var stone_attack_percent_modifier: int
	# 普通混乱攻击复用既有Confusion状态表现; 实际改写目标和友伤由服务端Action权威下发.
	var confusion_attack_duration_actions: int
	var confusion_attack_percent_modifier: int
	# 普通泥醉攻击复用既有Drunk状态表现; 敏捷、闪避和持续次数由服务端权威下发.
	var drunk_attack_duration_actions: int
	var drunk_attack_percent_modifier: int
	# 普通催眠攻击复用既有Sleep状态表现; 实际唤醒、重施和行动取消由服务端权威下发.
	var sleep_attack_duration_actions: int
	var sleep_attack_percent_modifier: int
	# 剧毒攻击只由客户端识别选招; 扣血、倒计时和到期致死均由服务端权威下发.
	var deep_poison_attack_duration_actions: int
	var deep_poison_attack_percent_modifier: int
	# 蓄力回合数用于识别突击技能; 跨回合计数和释放时点只由服务端决定.
	var charge_attack_rounds: int
	var charge_attack_percent_modifier: int
	# 地球一周只在客户端标记选招与表现; 隐藏和最终伤害以服务端战报为准.
	var is_earth_round: bool
	var earth_round_damage_percent_modifier: int
	# 忠犬主动攻击和代受伤害共用本回合攻防修正; 防御字段允许缺省, 必须单独保存存在性.
	var is_guardian: bool
	var guardian_attack_percent_modifier: int
	var guardian_has_defense_percent_modifier: bool
	var guardian_defense_percent_modifier: int
	var is_no_guard: bool
	var no_guard_dodge_percent: int
	var no_guard_counter_percent: int
	var no_guard_critical_percent: int
	# 背水之战只由客户端识别为单体敌方目标技能, 攻防结算仍由服务端负责.
	var is_power_balance: bool
	var power_balance_attack_percent_modifier: int
	var power_balance_defense_percent_modifier: int
	# 手下留情只标记选招能力, 留1HP及0伤害命中结果由服务端结算.
	var show_mercy: bool
	# 旅程伙伴只在客户端标记单体敌方非角色目标; 成败和离场列表由服务端事件决定.
	var is_abduct: bool
	var abduct_has_loyalty_threshold: bool
	var abduct_loyalty_threshold: int
	# 加工只标记宠物在地图上可发起制造, 实际配方与结算由服务端权威处理.
	var processing: bool

	func show() -> String:
		return name

# 技能 ID -> Entry.
# Dictionary[int, Entry] 的 int 表示 config/技能.yaml 中 skill 段的技能 ID.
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
		assert(not skill_data.has("cost"), "技能 cost 已迁移到 商店.yaml: ID:%d" % entry.id)
		var usable_by = skill_data.get("usableBy", [])
		assert(usable_by is Array and not (usable_by as Array).is_empty(), "技能usableBy至少需要character或pet: ID:%d" % entry.id)
		entry.usable_by_character = false
		entry.usable_by_pet = false
		for raw_subject in usable_by:
			var subject := str(raw_subject)
			assert(subject in ["character", "pet"], "技能usableBy包含未知单位类型: ID:%d value:%s" % [entry.id, subject])
			if subject == "character":
				assert(not entry.usable_by_character, "技能usableBy重复: ID:%d value:character" % entry.id)
				entry.usable_by_character = true
			else:
				assert(not entry.usable_by_pet, "技能usableBy重复: ID:%d value:pet" % entry.id)
				entry.usable_by_pet = true

		entry.mp_cost = int(skill_data.get("mpCost", 0))
		assert(entry.mp_cost >= 0, "技能mpCost不能为负数: ID:%d" % entry.id)
		entry.target_scope = str(skill_data.get("targetScope", ""))
		entry.continuation_attack_segment_count = 0
		assert(
			int(skill_data.has("continuationAttack")) + int(skill_data.has("mightyAttack")) \
				+ int(skill_data.has("poisonAttack")) + int(skill_data.has("stoneAttack")) + int(skill_data.has("confusionAttack")) + int(skill_data.has("drunkAttack")) + int(skill_data.has("sleepAttack")) + int(skill_data.has("deepPoisonAttack")) + int(skill_data.has("chargeAttack")) + int(skill_data.has("earthRound")) + int(skill_data.has("guardian")) + int(skill_data.has("noGuard")) + int(skill_data.has("powerBalance")) + int(skill_data.has("showMercy")) + int(skill_data.has("abduct")) + int(skill_data.has("processing")) \
				+ int(skill_data.has("poisonSpirit")) + int(skill_data.has("stoneSpirit")) \
				+ int(skill_data.has("confusionSpirit")) + int(skill_data.has("drunkSpirit")) + int(skill_data.has("sleepSpirit")) \
				+ int(skill_data.has("healingSpirit")) + int(skill_data.has("moistureSpirit")) + int(skill_data.has("graceSpirit")) \
				+ int(skill_data.has("poisonRecovery")) + int(skill_data.has("stoneRecovery")) \
				+ int(skill_data.has("confusionRecovery")) + int(skill_data.has("drunkRecovery")) + int(skill_data.has("sleepRecovery")) <= 1,
			"技能行为参数块必须互斥: ID:%d" % entry.id
		)
		entry.status_spirit_kind = ""
		for definition in [
			["poisonSpirit", 1], ["stoneSpirit", 4], ["confusionSpirit", 6],
			["drunkSpirit", 5], ["sleepSpirit", 3],
		]:
			var behavior := str(definition[0])
			if not skill_data.has(behavior):
				continue
			var parameters = skill_data[behavior]
			assert(parameters is Dictionary, "异常精灵参数必须为对象: ID:%d behavior:%s" % [entry.id, behavior])
			var status_data := parameters as Dictionary
			for field_name in ["statusId", "durationActions", "baseSuccess", "levelDifferenceRange", "castEffectId", "receiveEffectId", "statusEffectId"]:
				assert(status_data.get(field_name) is int, "异常精灵参数必须为整数: ID:%d field:%s" % [entry.id, field_name])
			entry.status_spirit_kind = behavior
			entry.status_id = int(status_data["statusId"])
			entry.status_duration_actions = int(status_data["durationActions"])
			entry.status_base_success = int(status_data["baseSuccess"])
			entry.status_level_difference_range = int(status_data["levelDifferenceRange"])
			entry.cast_effect_id = int(status_data["castEffectId"])
			entry.receive_effect_id = int(status_data["receiveEffectId"])
			entry.status_effect_id = int(status_data["statusEffectId"])
			assert(entry.status_id == int(definition[1]), "异常精灵statusId与类型不匹配: ID:%d" % entry.id)
			assert(entry.status_duration_actions >= 1 and entry.status_duration_actions <= 32767, "异常精灵durationActions超出范围: ID:%d" % entry.id)
			assert(entry.status_base_success >= 0 and entry.status_base_success <= 100, "异常精灵baseSuccess超出范围: ID:%d" % entry.id)
			assert(entry.status_level_difference_range >= 0 and entry.status_level_difference_range <= 100, "异常精灵levelDifferenceRange超出范围: ID:%d" % entry.id)
			assert(entry.cast_effect_id > 0 and entry.receive_effect_id > 0 and entry.status_effect_id > 0, "异常精灵表现资源ID不能为0: ID:%d" % entry.id)
			assert(entry.target_scope in ["singleOpponent", "opponentCamp"], "异常精灵targetScope无效: ID:%d" % entry.id)
		entry.healing_spirit_kind = ""
		entry.heal_power = 0
		entry.heal_cast_effect_id = 0
		entry.heal_effect_id = 0
		for definition in [
			["healingSpirit", "self"], ["moistureSpirit", "singleAlly"], ["graceSpirit", "allyCamp"],
		]:
			var behavior := str(definition[0])
			if not skill_data.has(behavior):
				continue
			assert(skill_data.get("mpCost") is int and entry.mp_cost >= 0, "治疗精灵必须配置非负整数mpCost: ID:%d" % entry.id)
			assert(entry.target_scope == str(definition[1]), "治疗精灵targetScope与类型不匹配: ID:%d" % entry.id)
			var parameters = skill_data[behavior]
			assert(parameters is Dictionary, "治疗精灵参数必须为对象: ID:%d behavior:%s" % [entry.id, behavior])
			var healing_data := parameters as Dictionary
			for field_name in ["healPower", "castEffectId", "healEffectId"]:
				assert(healing_data.get(field_name) is int, "治疗精灵参数必须为整数: ID:%d field:%s" % [entry.id, field_name])
			entry.healing_spirit_kind = behavior
			entry.heal_power = int(healing_data["healPower"])
			entry.heal_cast_effect_id = int(healing_data["castEffectId"])
			entry.heal_effect_id = int(healing_data["healEffectId"])
			assert(entry.heal_power > 0, "治疗精灵healPower必须大于0: ID:%d" % entry.id)
			assert(entry.heal_cast_effect_id > 0 and entry.heal_effect_id > 0, "治疗精灵表现资源ID不能为0: ID:%d" % entry.id)
		entry.status_recovery_kind = ""
		entry.recovery_status_id = 0
		entry.recovery_cast_effect_id = 0
		entry.cleanse_effect_id = 0
		for definition in [
			["poisonRecovery", 1], ["stoneRecovery", 4], ["confusionRecovery", 6],
			["drunkRecovery", 5], ["sleepRecovery", 3],
		]:
			var behavior := str(definition[0])
			if not skill_data.has(behavior):
				continue
			assert(skill_data.get("mpCost") is int and entry.mp_cost >= 0, "净化精灵必须配置非负整数mpCost: ID:%d" % entry.id)
			assert(entry.target_scope in ["singleAlly", "allyCamp"], "净化精灵targetScope无效: ID:%d" % entry.id)
			assert(entry.usable_by_character and not entry.usable_by_pet, "净化精灵只允许character使用: ID:%d" % entry.id)
			var parameters = skill_data[behavior]
			assert(parameters is Dictionary, "净化精灵参数必须为对象: ID:%d behavior:%s" % [entry.id, behavior])
			var recovery_data := parameters as Dictionary
			for field_name in recovery_data:
				assert(str(field_name) in ["statusId", "castEffectId", "cleanseEffectId"], "净化精灵不接受未知参数: ID:%d field:%s" % [entry.id, str(field_name)])
			for field_name in ["statusId", "castEffectId", "cleanseEffectId"]:
				assert(recovery_data.get(field_name) is int, "净化精灵参数必须为整数: ID:%d field:%s" % [entry.id, field_name])
			entry.status_recovery_kind = behavior
			entry.recovery_status_id = int(recovery_data["statusId"])
			entry.recovery_cast_effect_id = int(recovery_data["castEffectId"])
			entry.cleanse_effect_id = int(recovery_data["cleanseEffectId"])
			assert(entry.recovery_status_id == int(definition[1]), "净化精灵statusId与类型不匹配: ID:%d" % entry.id)
			assert(entry.recovery_cast_effect_id > 0 and entry.cleanse_effect_id > 0, "净化精灵表现资源ID不能为0: ID:%d" % entry.id)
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
			assert(raw_duration is int, "中毒攻击 durationActions 必须为整数: ID:%d" % entry.id)
			assert(raw_attack_modifier is int, "中毒攻击 attackPercentModifier 必须为整数: ID:%d" % entry.id)
			entry.poison_attack_duration_actions = int(raw_duration)
			entry.poison_attack_percent_modifier = int(raw_attack_modifier)
			assert(
				entry.poison_attack_duration_actions >= 1 and entry.poison_attack_duration_actions <= 32767,
				"中毒攻击 durationActions 超出1至32767范围: ID:%d" % entry.id
			)
			assert(
				entry.poison_attack_percent_modifier >= -100 and entry.poison_attack_percent_modifier <= 0,
				"中毒攻击 attackPercentModifier 超出-100至0范围: ID:%d" % entry.id
			)

		entry.stone_attack_duration_actions = 0
		entry.stone_attack_percent_modifier = 0
		if skill_data.has("stoneAttack"):
			var stone_attack = skill_data["stoneAttack"]
			assert(stone_attack is Dictionary, "技能 stoneAttack 必须为对象: ID:%d" % entry.id)
			var stone_attack_data := stone_attack as Dictionary
			var raw_duration = stone_attack_data.get("durationActions")
			var raw_attack_modifier = stone_attack_data.get("attackPercentModifier")
			assert(raw_duration is int, "石化攻击 durationActions 必须为整数: ID:%d" % entry.id)
			assert(raw_attack_modifier is int, "石化攻击 attackPercentModifier 必须为整数: ID:%d" % entry.id)
			entry.stone_attack_duration_actions = int(raw_duration)
			entry.stone_attack_percent_modifier = int(raw_attack_modifier)
			assert(entry.stone_attack_duration_actions >= 1 and entry.stone_attack_duration_actions <= 32767, "石化攻击 durationActions 超出1至32767范围: ID:%d" % entry.id)
			assert(entry.stone_attack_percent_modifier >= -100 and entry.stone_attack_percent_modifier <= 0, "石化攻击 attackPercentModifier 超出-100至0范围: ID:%d" % entry.id)
			assert(entry.usable_by_pet and not entry.usable_by_character, "石化攻击只允许pet使用: ID:%d" % entry.id)
			assert(not skill_data.has("mpCost") and entry.target_scope.is_empty(), "石化攻击不接受mpCost或targetScope: ID:%d" % entry.id)

		entry.confusion_attack_duration_actions = 0
		entry.confusion_attack_percent_modifier = 0
		if skill_data.has("confusionAttack"):
			var confusion_attack = skill_data["confusionAttack"]
			assert(confusion_attack is Dictionary, "技能 confusionAttack 必须为对象: ID:%d" % entry.id)
			var confusion_attack_data := confusion_attack as Dictionary
			for field_name in confusion_attack_data:
				assert(str(field_name) in ["durationActions", "attackPercentModifier"], "技能 confusionAttack 不接受未知参数: ID:%d field:%s" % [entry.id, str(field_name)])
			var raw_duration = confusion_attack_data.get("durationActions")
			var raw_attack_modifier = confusion_attack_data.get("attackPercentModifier")
			assert(raw_duration is int, "混乱攻击 durationActions 必须为整数: ID:%d" % entry.id)
			assert(raw_attack_modifier is int, "混乱攻击 attackPercentModifier 必须为整数: ID:%d" % entry.id)
			entry.confusion_attack_duration_actions = int(raw_duration)
			entry.confusion_attack_percent_modifier = int(raw_attack_modifier)
			assert(entry.confusion_attack_duration_actions >= 1 and entry.confusion_attack_duration_actions <= 32767, "混乱攻击 durationActions 超出1至32767范围: ID:%d" % entry.id)
			assert(entry.confusion_attack_percent_modifier >= -100 and entry.confusion_attack_percent_modifier <= 0, "混乱攻击 attackPercentModifier 超出-100至0范围: ID:%d" % entry.id)
			assert(entry.usable_by_pet and not entry.usable_by_character, "混乱攻击只允许pet使用: ID:%d" % entry.id)
			assert(not skill_data.has("mpCost") and entry.target_scope.is_empty(), "混乱攻击不接受mpCost或targetScope: ID:%d" % entry.id)

		entry.drunk_attack_duration_actions = 0
		entry.drunk_attack_percent_modifier = 0
		if skill_data.has("drunkAttack"):
			var drunk_attack = skill_data["drunkAttack"]
			assert(drunk_attack is Dictionary, "技能 drunkAttack 必须为对象: ID:%d" % entry.id)
			var drunk_attack_data := drunk_attack as Dictionary
			for field_name in drunk_attack_data:
				assert(str(field_name) in ["durationActions", "attackPercentModifier"], "技能 drunkAttack 不接受未知参数: ID:%d field:%s" % [entry.id, str(field_name)])
			var raw_duration = drunk_attack_data.get("durationActions")
			var raw_attack_modifier = drunk_attack_data.get("attackPercentModifier")
			assert(raw_duration is int, "泥醉攻击 durationActions 必须为整数: ID:%d" % entry.id)
			assert(raw_attack_modifier is int, "泥醉攻击 attackPercentModifier 必须为整数: ID:%d" % entry.id)
			entry.drunk_attack_duration_actions = int(raw_duration)
			entry.drunk_attack_percent_modifier = int(raw_attack_modifier)
			assert(entry.drunk_attack_duration_actions >= 1 and entry.drunk_attack_duration_actions <= 32767, "泥醉攻击 durationActions 超出1至32767范围: ID:%d" % entry.id)
			assert(entry.drunk_attack_percent_modifier >= -100 and entry.drunk_attack_percent_modifier <= 0, "泥醉攻击 attackPercentModifier 超出-100至0范围: ID:%d" % entry.id)
			assert(entry.usable_by_pet and not entry.usable_by_character, "泥醉攻击只允许pet使用: ID:%d" % entry.id)
			assert(not skill_data.has("mpCost") and entry.target_scope.is_empty(), "泥醉攻击不接受mpCost或targetScope: ID:%d" % entry.id)

		entry.sleep_attack_duration_actions = 0
		entry.sleep_attack_percent_modifier = 0
		if skill_data.has("sleepAttack"):
			var sleep_attack = skill_data["sleepAttack"]
			assert(sleep_attack is Dictionary, "技能 sleepAttack 必须为对象: ID:%d" % entry.id)
			var sleep_attack_data := sleep_attack as Dictionary
			for field_name in sleep_attack_data:
				assert(str(field_name) in ["durationActions", "attackPercentModifier"], "技能 sleepAttack 不接受未知参数: ID:%d field:%s" % [entry.id, str(field_name)])
			var raw_duration = sleep_attack_data.get("durationActions")
			var raw_attack_modifier = sleep_attack_data.get("attackPercentModifier")
			assert(raw_duration is int, "催眠攻击 durationActions 必须为整数: ID:%d" % entry.id)
			assert(raw_attack_modifier is int, "催眠攻击 attackPercentModifier 必须为整数: ID:%d" % entry.id)
			entry.sleep_attack_duration_actions = int(raw_duration)
			entry.sleep_attack_percent_modifier = int(raw_attack_modifier)
			assert(entry.sleep_attack_duration_actions >= 1 and entry.sleep_attack_duration_actions <= 32767, "催眠攻击 durationActions 超出1至32767范围: ID:%d" % entry.id)
			assert(entry.sleep_attack_percent_modifier >= -100 and entry.sleep_attack_percent_modifier <= 0, "催眠攻击 attackPercentModifier 超出-100至0范围: ID:%d" % entry.id)
			assert(entry.usable_by_pet and not entry.usable_by_character, "催眠攻击只允许pet使用: ID:%d" % entry.id)
			assert(not skill_data.has("mpCost") and entry.target_scope.is_empty(), "催眠攻击不接受mpCost或targetScope: ID:%d" % entry.id)

		entry.deep_poison_attack_duration_actions = 0
		entry.deep_poison_attack_percent_modifier = 0
		if skill_data.has("deepPoisonAttack"):
			var deep_poison_attack = skill_data["deepPoisonAttack"]
			assert(deep_poison_attack is Dictionary, "技能 deepPoisonAttack 必须为对象: ID:%d" % entry.id)
			var deep_poison_attack_data := deep_poison_attack as Dictionary
			for field_name in deep_poison_attack_data:
				assert(str(field_name) in ["durationActions", "attackPercentModifier"], "技能 deepPoisonAttack 不接受未知参数: ID:%d field:%s" % [entry.id, str(field_name)])
			var raw_duration = deep_poison_attack_data.get("durationActions")
			var raw_attack_modifier = deep_poison_attack_data.get("attackPercentModifier")
			assert(raw_duration is int, "剧毒攻击 durationActions 必须为整数: ID:%d" % entry.id)
			assert(raw_attack_modifier is int, "剧毒攻击 attackPercentModifier 必须为整数: ID:%d" % entry.id)
			entry.deep_poison_attack_duration_actions = int(raw_duration)
			entry.deep_poison_attack_percent_modifier = int(raw_attack_modifier)
			assert(entry.deep_poison_attack_duration_actions >= 1 and entry.deep_poison_attack_duration_actions <= 32767, "剧毒攻击 durationActions 超出1至32767范围: ID:%d" % entry.id)
			assert(entry.deep_poison_attack_percent_modifier >= -100 and entry.deep_poison_attack_percent_modifier <= 32767, "剧毒攻击 attackPercentModifier 超出-100至32767范围: ID:%d" % entry.id)
			assert(entry.usable_by_pet and not entry.usable_by_character, "剧毒攻击只允许pet使用: ID:%d" % entry.id)
			assert(not skill_data.has("mpCost") and entry.target_scope.is_empty(), "剧毒攻击不接受mpCost或targetScope: ID:%d" % entry.id)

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

		entry.is_earth_round = skill_data.has("earthRound")
		entry.earth_round_damage_percent_modifier = 0
		if entry.is_earth_round:
			var earth_round = skill_data["earthRound"]
			assert(earth_round is Dictionary, "技能 earthRound 必须为对象: ID:%d" % entry.id)
			var earth_round_data := earth_round as Dictionary
			assert(earth_round_data.get("damagePercentModifier") is int, "地球一周 damagePercentModifier 必须为整数: ID:%d" % entry.id)
			entry.earth_round_damage_percent_modifier = int(earth_round_data["damagePercentModifier"])
			assert(entry.earth_round_damage_percent_modifier >= 0 and entry.earth_round_damage_percent_modifier <= 32767, "地球一周 damagePercentModifier 超出0至32767范围: ID:%d" % entry.id)
			assert(entry.usable_by_pet and not entry.usable_by_character, "地球一周只允许pet使用: ID:%d" % entry.id)
			assert(not skill_data.has("mpCost") and entry.target_scope.is_empty(), "地球一周不接受mpCost或targetScope: ID:%d" % entry.id)

		entry.is_guardian = skill_data.has("guardian")
		entry.guardian_attack_percent_modifier = 0
		entry.guardian_has_defense_percent_modifier = false
		entry.guardian_defense_percent_modifier = 0
		if entry.is_guardian:
			var guardian = skill_data["guardian"]
			assert(guardian is Dictionary, "技能 guardian 必须为对象: ID:%d" % entry.id)
			var guardian_data := guardian as Dictionary
			assert(guardian_data.get("attackPercentModifier") is int, "忠犬 attackPercentModifier 必须为整数: ID:%d" % entry.id)
			entry.guardian_attack_percent_modifier = int(guardian_data["attackPercentModifier"])
			assert(
				entry.guardian_attack_percent_modifier >= -2147483648 and entry.guardian_attack_percent_modifier <= 2147483647,
				"忠犬 attackPercentModifier 超出int32范围: ID:%d" % entry.id
			)
			entry.guardian_has_defense_percent_modifier = guardian_data.has("defensePercentModifier")
			if entry.guardian_has_defense_percent_modifier:
				assert(guardian_data.get("defensePercentModifier") is int, "忠犬 defensePercentModifier 必须为整数: ID:%d" % entry.id)
				entry.guardian_defense_percent_modifier = int(guardian_data["defensePercentModifier"])
				assert(
					entry.guardian_defense_percent_modifier >= -2147483648 and entry.guardian_defense_percent_modifier <= 2147483647,
					"忠犬 defensePercentModifier 超出int32范围: ID:%d" % entry.id
				)

		entry.is_no_guard = skill_data.has("noGuard")
		entry.no_guard_dodge_percent = 0
		entry.no_guard_counter_percent = 0
		entry.no_guard_critical_percent = 0
		if entry.is_no_guard:
			var no_guard = skill_data["noGuard"]
			assert(no_guard is Dictionary, "技能 noGuard 必须为对象: ID:%d" % entry.id)
			var no_guard_data := no_guard as Dictionary
			for field_name in ["dodgePercent", "counterPercent", "criticalPercent"]:
				assert(no_guard_data.get(field_name) is int, "不防守战法参数必须为整数: ID:%d field:%s" % [entry.id, field_name])
			entry.no_guard_dodge_percent = int(no_guard_data["dodgePercent"])
			entry.no_guard_counter_percent = int(no_guard_data["counterPercent"])
			entry.no_guard_critical_percent = int(no_guard_data["criticalPercent"])
			assert(entry.no_guard_dodge_percent >= 0 and entry.no_guard_dodge_percent <= 32767, "不防守战法 dodgePercent 超出范围: ID:%d" % entry.id)
			assert(entry.no_guard_counter_percent >= 0 and entry.no_guard_counter_percent <= 255, "不防守战法 counterPercent 超出范围: ID:%d" % entry.id)
			assert(entry.no_guard_critical_percent >= 0 and entry.no_guard_critical_percent <= 255, "不防守战法 criticalPercent 超出范围: ID:%d" % entry.id)

		entry.is_power_balance = skill_data.has("powerBalance")
		entry.power_balance_attack_percent_modifier = 0
		entry.power_balance_defense_percent_modifier = 0
		if entry.is_power_balance:
			var power_balance = skill_data["powerBalance"]
			assert(power_balance is Dictionary, "技能 powerBalance 必须为对象: ID:%d" % entry.id)
			var power_balance_data := power_balance as Dictionary
			for field_name in ["attackPercentModifier", "defensePercentModifier"]:
				assert(power_balance_data.get(field_name) is int, "背水之战参数必须为整数: ID:%d field:%s" % [entry.id, field_name])
			entry.power_balance_attack_percent_modifier = int(power_balance_data["attackPercentModifier"])
			entry.power_balance_defense_percent_modifier = int(power_balance_data["defensePercentModifier"])
			assert(entry.power_balance_attack_percent_modifier >= -2147483648 and entry.power_balance_attack_percent_modifier <= 2147483647, "背水之战 attackPercentModifier 超出int32范围: ID:%d" % entry.id)
			assert(entry.power_balance_defense_percent_modifier >= -2147483648 and entry.power_balance_defense_percent_modifier <= 2147483647, "背水之战 defensePercentModifier 超出int32范围: ID:%d" % entry.id)

		entry.show_mercy = skill_data.has("showMercy")
		if entry.show_mercy:
			var show_mercy = skill_data["showMercy"]
			assert(show_mercy is Dictionary, "技能 showMercy 必须为空对象: ID:%d" % entry.id)
			assert((show_mercy as Dictionary).is_empty(), "手下留情 showMercy 不接受参数: ID:%d" % entry.id)

		entry.is_abduct = skill_data.has("abduct")
		entry.abduct_has_loyalty_threshold = false
		entry.abduct_loyalty_threshold = 0
		if entry.is_abduct:
			var abduct = skill_data["abduct"]
			assert(abduct is Dictionary, "旅程伙伴 abduct 必须为对象: ID:%d" % entry.id)
			var abduct_data := abduct as Dictionary
			for field_name in abduct_data:
				assert(str(field_name) == "loyaltyThreshold", "旅程伙伴 abduct 不接受未知参数: ID:%d field:%s" % [entry.id, str(field_name)])
			entry.abduct_has_loyalty_threshold = abduct_data.has("loyaltyThreshold")
			if entry.abduct_has_loyalty_threshold:
				assert(abduct_data.get("loyaltyThreshold") is int, "旅程伙伴 loyaltyThreshold 必须为整数: ID:%d" % entry.id)
				entry.abduct_loyalty_threshold = int(abduct_data["loyaltyThreshold"])
				assert(entry.abduct_loyalty_threshold >= 1 and entry.abduct_loyalty_threshold <= 100, "旅程伙伴 loyaltyThreshold 超出1至100范围: ID:%d" % entry.id)
			assert(entry.usable_by_pet and not entry.usable_by_character, "旅程伙伴只允许pet使用: ID:%d" % entry.id)
			assert(not skill_data.has("mpCost") and entry.target_scope.is_empty(), "旅程伙伴不接受mpCost或targetScope: ID:%d" % entry.id)

		entry.processing = skill_data.has("processing")
		if entry.processing:
			var processing = skill_data["processing"]
			assert(processing is Dictionary, "加工 processing 必须为空对象: ID:%d" % entry.id)
			assert((processing as Dictionary).is_empty(), "加工 processing 不接受参数: ID:%d" % entry.id)
			assert(entry.usable_by_pet and not entry.usable_by_character, "加工技能只允许pet使用: ID:%d" % entry.id)
			assert(not skill_data.has("mpCost") and entry.target_scope.is_empty(), "加工技能不接受mpCost或targetScope: ID:%d" % entry.id)

		_by_id[entry.id] = entry

# 配置管理流程的第二步.
# 技能配置没有跨表引用, 单表结构已在 load() 阶段完成.
func check() -> void:
	pass

# 配置管理流程的第三步.
# 技能配置没有额外派生缓存, 保留空实现以匹配配置管理生命周期.
func assemble() -> void:
	pass

# 返回 config/技能.yaml 中声明过的技能 ID.
# Godot 4 Dictionary 会保留插入顺序, 这里的 keys() 顺序与 YAML 中 skill 段的声明顺序一致.
func get_ids() -> Array[int]:
	var ids: Array[int] = []
	for skill_id in _by_id.keys():
		ids.append(int(skill_id))
	return ids

# 判断 config/技能.yaml 是否声明了指定技能 ID.
func has_id(skill_id: int) -> bool:
	return _by_id.has(skill_id)

# 根据技能 ID 返回结构化共享技能配置.
func get_by_id(skill_id: int) -> Entry:
	return _by_id.get(skill_id, null) as Entry
