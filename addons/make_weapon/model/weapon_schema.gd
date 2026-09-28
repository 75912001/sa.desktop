@tool
class_name MakeWeaponSchema
extends RefCounted

const CATALOG_FORMAT := "sa-weapon-catalog-v3"
## 8 类武器分别维护独立源文件, 每个文件保存本类 draft 和 published 记录.
const CATALOG_DIRECTORY := "res://config.raw"
## server 的 8 个运行输出目录.
const SERVER_RUNTIME_DIRECTORY := "res://../server/config"
## client 的 8 个运行输出目录.
const CLIENT_RUNTIME_DIRECTORY := "res://config"
## 装备、角色和宠物元素统一使用原版0至100整数百分比.
const ELEMENT_VALUE_MIN := 10
const ELEMENT_VALUE_MAX := 100
const ELEMENT_VALUE_STEP := 10

static func is_element_value_valid(element_type: int, element_value: int) -> bool:
    if element_type == 0:
        return element_value == 0
    return (
        element_value >= ELEMENT_VALUE_MIN
        and element_value <= ELEMENT_VALUE_MAX
        and element_value % ELEMENT_VALUE_STEP == 0
    )

## 用户明确指定的确定性导出字段, 不允许在编辑器或 RAW 中覆盖归属.
## both 双端都写 / server 仅服务端 / client 仅客户端.
const FIXED_FIELD_TARGETS := {
    "atlas": "client",
    "effectString": "client",
    "frameId": "client",
    "idTier": "both",
    "level": "both",
    "profession": "both",
    "setId": "both",
}

## 其余运行字段保留按武器类型文件设置C/S归属的能力; 此表同时提供默认值.
const FIELD_TARGETS := {
    "name": "client",
    "attackCount": "server",
    "attack": "server",
    "defence": "server",
    "quick": "server",
    "hp": "server",
    "mp": "server",
    "luck": "server",
    "charm": "server",
    "avoid": "server",
    "elementType": "both",
    "elementValue": "both",
    "magicId": "both",
    "magicMp": "both",
    "poison": "server",
    "paralysis": "server",
    "sleep": "server",
    "stone": "server",
    "drunk": "server",
    "confusion": "server",
    "critical": "server",
    "counterModifier": "server",
    "damageBonusPercent": "server",
    "critDamageBonusPercent": "server",
}

static func field_target(field: String) -> String:
    if FIXED_FIELD_TARGETS.has(field):
        return str(FIXED_FIELD_TARGETS[field])
    return str(FIELD_TARGETS.get(field, "both"))

static func is_field_target_configurable(field: String) -> bool:
    return FIELD_TARGETS.has(field)

static func field_export_tooltip(field: String) -> String:
    match field:
        "id":
            return "导出: C/S"
        "status":
            return "导出: 仅已发布状态"
        "idTier":
            return "导出: C/S"
        "originalId":
            return "导出: 不导出"
        "originalPrice":
            return "导出: 不导出(原版参考价格)"
    return "导出: %s" % {
        "client": "C",
        "server": "S",
        "both": "C/S",
    }.get(field_target(field), "C/S")

## 字段中文说明, 文案与编辑器列表表头保持一致.
const FIELD_LABELS := {
    "atlas": "图集",
    "name": "名称",
    "effectString": "说明",
    "frameId": "帧ID",
    "originalPrice": "价格",
    "level": "角色等级",
    "profession": "职业限制",
    "setId": "套装ID",
    "attackCount": "攻击次数",
    "attack": "攻击",
    "defence": "防御",
    "quick": "敏捷",
    "hp": "生命",
    "mp": "魔力",
    "luck": "运气",
    "charm": "魅力",
    "avoid": "回避",
    "elementType": "元素类型",
    "elementValue": "元素值",
    "magicId": "魔法ID",
    "magicMp": "魔法耗蓝",
    "poison": "中毒抗性",
    "paralysis": "麻痹抗性",
    "sleep": "睡眠抗性",
    "stone": "石化抗性",
    "drunk": "酒醉抗性",
    "confusion": "混乱抗性",
    "critical": "暴击",
    "counterModifier": "反击(万分比)",
    "damageBonusPercent": "伤害加成(万分比)",
    "critDamageBonusPercent": "暴击伤害加成(万分比)",
}

# 顺序同时对应协议武器分组、编辑器筛选顺序和运行配置输出顺序.
const WEAPON_TYPE_ORDER := [
    "weaponClaw",
    "weaponAxe",
    "weaponStaff",
    "weaponSpear",
    "weaponBow",
    "weaponBoomerang",
    "weaponThrowingAxe",
    "weaponThrowingStone",
]

# 英文后缀仅用于保存事务的临时标签, 不再作为实际文件名.
const WEAPON_TYPE_FILE_SUFFIXES := {
    "weaponClaw": "claw",
    "weaponAxe": "axe",
    "weaponStaff": "staff",
    "weaponSpear": "spear",
    "weaponBow": "bow",
    "weaponBoomerang": "boomerang",
    "weaponThrowingAxe": "throwing_axe",
    "weaponThrowingStone": "throwing_stone",
}

# RAW 与C/S运行配置统一使用领域中文文件名.
const WEAPON_TYPE_FILE_NAMES := {
    "weaponClaw": "道具.武器.爪.yaml",
    "weaponAxe": "道具.武器.斧.yaml",
    "weaponStaff": "道具.武器.棍.yaml",
    "weaponSpear": "道具.武器.枪.yaml",
    "weaponBow": "道具.武器.弓.yaml",
    "weaponBoomerang": "道具.武器.回旋镖.yaml",
    "weaponThrowingAxe": "道具.武器.投掷斧.yaml",
    "weaponThrowingStone": "道具.武器.投掷石.yaml",
}

static func catalog_path(weapon_type: String) -> String:
    return CATALOG_DIRECTORY.path_join(str(WEAPON_TYPE_FILE_NAMES.get(weapon_type, "")))

static func runtime_path(weapon_type: String, target: String) -> String:
    var directory := SERVER_RUNTIME_DIRECTORY if target == "server" else CLIENT_RUNTIME_DIRECTORY
    return directory.path_join(_weapon_file_name(weapon_type))

static func catalog_paths() -> Dictionary:
    var paths: Dictionary = {}
    for weapon_type in WEAPON_TYPE_ORDER:
        paths[weapon_type] = ProjectSettings.globalize_path(catalog_path(weapon_type))
    return paths

static func runtime_paths(target: String) -> Dictionary:
    var paths: Dictionary = {}
    for weapon_type in WEAPON_TYPE_ORDER:
        paths[weapon_type] = ProjectSettings.globalize_path(runtime_path(weapon_type, target))
    return paths

static func _weapon_file_name(weapon_type: String) -> String:
    return str(WEAPON_TYPE_FILE_NAMES.get(weapon_type, ""))

const WEAPON_TYPE_DEFINITIONS := {
    "weaponClaw": {
        "label": "爪",
        "idMin": 3_900_000,
        "idMax": 3_909_999,
        "atlas": "item/武器.爪",
    },
    "weaponAxe": {
        "label": "斧",
        "idMin": 3_910_000,
        "idMax": 3_919_999,
        "atlas": "item/武器.斧",
    },
    "weaponStaff": {
        "label": "棍",
        "idMin": 3_920_000,
        "idMax": 3_929_999,
        "atlas": "item/武器.棍",
    },
    "weaponSpear": {
        "label": "枪",
        "idMin": 3_930_000,
        "idMax": 3_939_999,
        "atlas": "item/武器.枪",
    },
    "weaponBow": {
        "label": "弓",
        "idMin": 3_940_000,
        "idMax": 3_949_999,
        "atlas": "item/武器.弓",
    },
    "weaponBoomerang": {
        "label": "回旋镖",
        "idMin": 3_950_000,
        "idMax": 3_959_999,
        "atlas": "item/武器.回旋镖",
    },
    "weaponThrowingAxe": {
        "label": "投掷斧",
        "idMin": 3_960_000,
        "idMax": 3_969_999,
        "atlas": "item/武器.投掷斧",
    },
    "weaponThrowingStone": {
        "label": "投掷石",
        "idMin": 3_970_000,
        "idMax": 3_979_999,
        "atlas": "item/武器.投掷石",
    },
}

const TEXT_FIELDS := ["name", "effectString"]

# 源目录与 runtime 都使用二元素数组保存范围, 仅攻击次数在 runtime 映射为 attacknum.
# 此顺序也是运行 YAML 中非零数值字段的固定输出顺序.
const RUNTIME_INTEGER_FIELDS := [
    ["idTier", "idTier"],
    ["level", "level"],
    ["profession", "neprof"],
    ["setId", "setId"],
    ["elementType", "attrib"],
    ["elementValue", "attribvalue"],
    ["magicId", "magicid"],
    ["magicMp", "magicusemp"],
]

const RUNTIME_RANGE_FIELDS := [
    ["attackCount", "attacknum", "攻击次数"],
    ["attack", "attack", "攻击"],
    ["defence", "defence", "防御"],
    ["quick", "quick", "敏捷"],
    ["hp", "hp", "生命"],
    ["mp", "mp", "魔力"],
    ["luck", "luck", "运气"],
    ["charm", "charm", "魅力"],
    ["avoid", "avoid", "回避"],
    ["poison", "poison", "中毒抗性"],
    ["paralysis", "paralysis", "麻痹抗性"],
    ["sleep", "sleep", "睡眠抗性"],
    ["stone", "stone", "石化抗性"],
    ["drunk", "drunk", "酒醉抗性"],
    ["confusion", "confusion", "混乱抗性"],
    ["critical", "critical", "暴击"],
    ["counterModifier", "counter_modifier", "反击(万分比)"],
    ["damageBonusPercent", "damage_bonus_percent", "伤害加成(万分比)"],
    ["critDamageBonusPercent", "crit_damage_bonus_percent", "暴击伤害加成(万分比)"],
]

const INTEGER_FIELDS := [
    "level",
    "profession",
    "setId",
    "elementType",
    "elementValue",
    "magicId",
    "magicMp",
    "legacyHitRight",
    "legacyNeglectGuard",
]

const NON_NEGATIVE_FIELDS := [
    "level",
    "profession",
    "setId",
    "elementType",
    "elementValue",
    "magicId",
    "magicMp",
    "legacyHitRight",
    "legacyNeglectGuard",
]

const RANGE_FIELDS := [
    "attackCount",
    "attack",
    "defence",
    "quick",
    "hp",
    "mp",
    "luck",
    "charm",
    "avoid",
    "poison",
    "paralysis",
    "sleep",
    "stone",
    "drunk",
    "confusion",
    "critical",
    "counterModifier",
    "damageBonusPercent",
    "critDamageBonusPercent",
]

const NON_NEGATIVE_RANGE_FIELDS := ["attackCount"]

const RECORD_FIELDS := [
    "status",
    "weaponType",
    "idTier",
    "originalId",
    "originalPrice",
    "id",
    "frameId",
    "name",
    "effectString",
    "level",
    "profession",
    "setId",
    "attackCount",
    "attack",
    "defence",
    "quick",
    "hp",
    "mp",
    "luck",
    "charm",
    "avoid",
    "elementType",
    "elementValue",
    "magicId",
    "magicMp",
    "poison",
    "paralysis",
    "sleep",
    "stone",
    "drunk",
    "confusion",
    "critical",
    "counterModifier",
    "damageBonusPercent",
    "critDamageBonusPercent",
    "legacyHitRight",
    "legacyNeglectGuard",
]

static func new_record(weapon_type: String, id) -> Dictionary:
    var record := {
        "status": "draft",
        "weaponType": weapon_type,
        "idTier": 0,
        "originalId": null,
        "originalPrice": null,
        "id": id,
        "frameId": null,
    }
    for field in TEXT_FIELDS:
        record[field] = ""
    for field in INTEGER_FIELDS:
        record[field] = 0
    for field in RANGE_FIELDS:
        record[field] = [0, 0]
    return record

static func type_definition(weapon_type: String) -> Dictionary:
    return WEAPON_TYPE_DEFINITIONS.get(weapon_type, {}) as Dictionary

static func type_label(weapon_type: String) -> String:
    return str(type_definition(weapon_type).get("label", weapon_type))

static func atlas_name(weapon_type: String) -> String:
    return str(type_definition(weapon_type).get("atlas", ""))

static func is_id_in_type(id: int, weapon_type: String) -> bool:
    var definition := type_definition(weapon_type)
    return (
        not definition.is_empty()
        and id >= int(definition["idMin"])
        and id <= int(definition["idMax"])
    )

static func type_index(weapon_type: String) -> int:
    return WEAPON_TYPE_ORDER.find(weapon_type)
