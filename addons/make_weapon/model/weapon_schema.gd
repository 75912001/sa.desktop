@tool
class_name MakeWeaponSchema
extends RefCounted

const CATALOG_FORMAT := "sa-weapon-catalog-v1"
const DEFAULT_CATALOG_PATH := "res://../server/docs/item.weapon.catalog.yaml"
const DEFAULT_RUNTIME_PATH := "res://../server/config/item.weapon.yaml"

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

const TEXT_FIELDS := ["name", "secretName", "effectString"]

# 目录使用领域化 camelCase 名称, runtime 保存现有 server 契约名称.
# 此顺序也是运行 YAML 中非零数值字段的固定输出顺序.
const RUNTIME_INTEGER_FIELDS := [
    ["cost", "cost"],
    ["level", "level"],
    ["profession", "neprof"],
    ["otherDamage", "otdmags"],
    ["otherDefense", "otdefcs"],
    ["suitCode", "nsuit"],
    ["attackCountMin", "attacknum_min"],
    ["attackCountMax", "attacknum_max"],
    ["attackMin", "attack_min"],
    ["attackMax", "attack_max"],
    ["defenceMin", "defence_min"],
    ["defenceMax", "defence_max"],
    ["quickMin", "quick_min"],
    ["quickMax", "quick_max"],
    ["hpMin", "hp_min"],
    ["hpMax", "hp_max"],
    ["mpMin", "mp_min"],
    ["mpMax", "mp_max"],
    ["luckMin", "luck_min"],
    ["luckMax", "luck_max"],
    ["charmMin", "charm_min"],
    ["charmMax", "charm_max"],
    ["avoidMin", "avoid_min"],
    ["avoidMax", "avoid_max"],
    ["elementType", "attrib"],
    ["elementValue", "attribvalue"],
    ["magicId", "magicid"],
    ["magicMp", "magicusemp"],
    ["poisonMin", "poison_min"],
    ["poisonMax", "poison_max"],
    ["paralysisMin", "paralysis_min"],
    ["paralysisMax", "paralysis_max"],
    ["sleepMin", "sleep_min"],
    ["sleepMax", "sleep_max"],
    ["stoneMin", "stone_min"],
    ["stoneMax", "stone_max"],
    ["drunkMin", "drunk_min"],
    ["drunkMax", "drunk_max"],
    ["confusionMin", "confusion_min"],
    ["confusionMax", "confusion_max"],
    ["criticalMin", "critical_min"],
    ["criticalMax", "critical_max"],
]

const INTEGER_FIELDS := [
    "cost",
    "level",
    "profession",
    "otherDamage",
    "otherDefense",
    "suitCode",
    "attackCountMin",
    "attackCountMax",
    "attackMin",
    "attackMax",
    "defenceMin",
    "defenceMax",
    "quickMin",
    "quickMax",
    "hpMin",
    "hpMax",
    "mpMin",
    "mpMax",
    "luckMin",
    "luckMax",
    "charmMin",
    "charmMax",
    "avoidMin",
    "avoidMax",
    "elementType",
    "elementValue",
    "magicId",
    "magicMp",
    "poisonMin",
    "poisonMax",
    "paralysisMin",
    "paralysisMax",
    "sleepMin",
    "sleepMax",
    "stoneMin",
    "stoneMax",
    "drunkMin",
    "drunkMax",
    "confusionMin",
    "confusionMax",
    "criticalMin",
    "criticalMax",
    "legacyHitRight",
    "legacyNeglectGuard",
]

const NON_NEGATIVE_FIELDS := [
    "cost",
    "level",
    "profession",
    "suitCode",
    "attackCountMin",
    "attackCountMax",
    "elementType",
    "elementValue",
    "magicId",
    "magicMp",
    "legacyHitRight",
    "legacyNeglectGuard",
]

const RANGE_FIELDS := [
    ["attackCountMin", "attackCountMax", "攻击次数"],
    ["attackMin", "attackMax", "攻击"],
    ["defenceMin", "defenceMax", "防御"],
    ["quickMin", "quickMax", "敏捷"],
    ["hpMin", "hpMax", "生命"],
    ["mpMin", "mpMax", "魔力"],
    ["luckMin", "luckMax", "运气"],
    ["charmMin", "charmMax", "魅力"],
    ["avoidMin", "avoidMax", "回避"],
    ["poisonMin", "poisonMax", "中毒抗性"],
    ["paralysisMin", "paralysisMax", "麻痹抗性"],
    ["sleepMin", "sleepMax", "睡眠抗性"],
    ["stoneMin", "stoneMax", "石化抗性"],
    ["drunkMin", "drunkMax", "酒醉抗性"],
    ["confusionMin", "confusionMax", "混乱抗性"],
    ["criticalMin", "criticalMax", "暴击"],
]

const RECORD_FIELDS := [
    "key",
    "status",
    "weaponType",
    "idTier",
    "originalId",
    "modernId",
    "frameId",
    "name",
    "secretName",
    "effectString",
    "cost",
    "level",
    "profession",
    "otherDamage",
    "otherDefense",
    "suitCode",
    "attackCountMin",
    "attackCountMax",
    "attackMin",
    "attackMax",
    "defenceMin",
    "defenceMax",
    "quickMin",
    "quickMax",
    "hpMin",
    "hpMax",
    "mpMin",
    "mpMax",
    "luckMin",
    "luckMax",
    "charmMin",
    "charmMax",
    "avoidMin",
    "avoidMax",
    "elementType",
    "elementValue",
    "magicId",
    "magicMp",
    "poisonMin",
    "poisonMax",
    "paralysisMin",
    "paralysisMax",
    "sleepMin",
    "sleepMax",
    "stoneMin",
    "stoneMax",
    "drunkMin",
    "drunkMax",
    "confusionMin",
    "confusionMax",
    "criticalMin",
    "criticalMax",
    "legacyHitRight",
    "legacyNeglectGuard",
]

static func new_record(key: String, weapon_type: String) -> Dictionary:
    var record := {
        "key": key,
        "status": "draft",
        "weaponType": weapon_type,
        "idTier": 0,
        "originalId": null,
        "modernId": null,
        "frameId": null,
    }
    for field in TEXT_FIELDS:
        record[field] = ""
    for field in INTEGER_FIELDS:
        record[field] = 0
    return record

static func type_definition(weapon_type: String) -> Dictionary:
    return WEAPON_TYPE_DEFINITIONS.get(weapon_type, {}) as Dictionary

static func type_label(weapon_type: String) -> String:
    return str(type_definition(weapon_type).get("label", weapon_type))

static func atlas_name(weapon_type: String) -> String:
    return str(type_definition(weapon_type).get("atlas", ""))

static func is_modern_id_in_type(modern_id: int, weapon_type: String) -> bool:
    var definition := type_definition(weapon_type)
    return (
        not definition.is_empty()
        and modern_id >= int(definition["idMin"])
        and modern_id <= int(definition["idMax"])
    )

static func type_index(weapon_type: String) -> int:
    return WEAPON_TYPE_ORDER.find(weapon_type)
