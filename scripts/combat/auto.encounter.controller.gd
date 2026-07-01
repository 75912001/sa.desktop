class_name AutoEncounterController
extends Node

# 迁移期本地自动遇敌兼容控制器.
# 当前 GameScene 不再启动它; 正式自动遇敌由 GTray 同步开关到 online, 再由服务端推送开战和回合状态.
# 保留该脚本是为了少量本地战斗展示调试仍可复用旧工厂, 不作为真实业务入口.
const BattleStartFactoryScript := preload("res://scripts/combat/combat.battle.start.factory.gd")

const ENCOUNTER_INTERVAL_SECONDS := 5.0

var elapsed_seconds := 0.0
var triggering := false
var battle_start_factory = BattleStartFactoryScript.new()

func _process(delta: float) -> void:
    if triggering:
        return

    if not _auto_encounter_enabled():
        elapsed_seconds = 0.0
        return

    elapsed_seconds += delta
    if elapsed_seconds < ENCOUNTER_INTERVAL_SECONDS:
        return

    _trigger_encounter()

func _auto_encounter_enabled() -> bool:
    var setting := GTrayConfig.get_setting_state()
    assert(setting.get("combat") is Dictionary, "自动遇敌读取设置失败: setting.combat 必须是字典.")

    var combat_setting := setting["combat"] as Dictionary
    return bool(combat_setting.get("auto_encounter", false))

func _trigger_encounter() -> void:
    triggering = true
    elapsed_seconds = 0.0

    var battle_start = battle_start_factory.create_for_current_record()
    assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "自动遇敌缺少有效 MainWindow, 无法进入战斗.")
    GMainWindow.main_window.switch_to_combat(battle_start)
