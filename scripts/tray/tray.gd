extends Node

# GTray 是托盘流程的全局协调入口.
# 它不创建业务页面, 只处理托盘初始化、账号登录完成后的页面跳转和设置项变化.
# 这个脚本作为 Autoload 常驻, 生命周期早于 MainWindow; 因此它不能在 `_ready()` 里直接访问主场景节点.
# MainWindow 完成窗口控制器创建并注册到 GMainWindow 后, 才会显式调用 initialize() 接上真实窗口和托盘节点.
# 这样做可以让托盘流程成为全局能力, 同时避免把窗口 DisplayServer 操作散落到多个业务脚本中.
var tray_controller: TrayController = null
var gateway_client: GatewayClient = null

signal character_create_completed(account_record)
signal character_create_failed(message: String)

# `_ready()` 当前不做初始化.
# 此时主场景可能还没有进入树, 所以这里不初始化托盘图标、不读取 MainWindow 子节点.
func _ready() -> void:
    pass

# 初始化托盘系统.
# initialize() 不接收主窗口参数, 只从 GMainWindow.main_window 读取真实主窗口实例.
# TrayController 仍然是 main.window.tscn 的节点, WindowController 仍由 MainWindow 持有.
# 调用顺序必须在 MainWindow._ready() 创建 WindowController 之后, 否则托盘按钮无法控制真实 OS 窗口.
func initialize() -> void:
    assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法初始化托盘.")
    assert(GMainWindow.main_window.window_controller != null and is_instance_valid(GMainWindow.main_window.window_controller), "GTray 缺少有效 WindowController, 无法初始化托盘.")

    tray_controller = GMainWindow.main_window.get_node_or_null("TrayController") as TrayController
    assert(tray_controller != null, "GTray 未找到 MainWindow/TrayController, 无法初始化托盘.")

    _apply_window_config(GMainWindow.main_window.window_controller)
    tray_controller.initialize(GMainWindow.main_window.window_controller)
    if not tray_controller.account_login_completed.is_connected(_on_account_login_completed):
        tray_controller.account_login_completed.connect(_on_account_login_completed)
    if not tray_controller.debug_border_changed.is_connected(_on_debug_border_changed):
        tray_controller.debug_border_changed.connect(_on_debug_border_changed)
    if not tray_controller.auto_encounter_changed.is_connected(_on_auto_encounter_changed):
        tray_controller.auto_encounter_changed.connect(_on_auto_encounter_changed)
    if not tray_controller.auto_combat_changed.is_connected(_on_auto_combat_changed):
        tray_controller.auto_combat_changed.connect(_on_auto_combat_changed)
    tray_controller.run_auto_login_if_enabled()

# 启动时把托盘配置应用到真实窗口.
# GTrayConfig 负责读取配置, WindowController 只负责执行窗口操作.
# 顺序上先缩放和移动, 再设置透明度和穿透; 如果 `设置... -> 隐藏石器` 已勾选, 最后再隐藏窗口.
# 这样可以保证用户从设置窗口取消隐藏时, 看到的是已经恢复到上次配置的窗口状态.
func _apply_window_config(window_controller: WindowController) -> void:
    window_controller.set_scale(GTrayConfig.get_window_scale())
    window_controller.set_position(GTrayConfig.get_window_position())
    window_controller.set_opacity(GTrayConfig.get_window_opacity())
    window_controller.set_click_through(GTrayConfig.get_window_click_through())

    var setting := GTrayConfig.get_setting_state()
    var login := setting["login"] as Dictionary
    if bool(login["hide_stoneage"]):
        window_controller.hide_window()

# 托盘设置页自动登入或选项页手动登入完成 HTTP + gateway + AccountRecord 联网登录后进入游戏页面.
# GRecord 已经在对应窗口控制器里保存服务端 AccountRecord 和本次 session, 因此这里直接进入游戏页.
# GTray 负责“登录完成后切哪个页面”这个流程决策, 窗口控制器只负责发出登录完成信号.
func _on_account_login_completed(_session: Dictionary) -> void:
    assert(GRecord.account_record != null, "登录完成后缺少服务端账号档案.")
    assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法进入游戏页面.")

    _adopt_gateway_client(tray_controller.release_gateway_client())
    GMainWindow.main_window.switch_scene(Constants.GAME_SCENE)
    _sync_auto_encounter_setting()

# 设置页勾选或取消调试边框后, 只通知主场景重绘.
# 调试边框状态已经由 SettingDialogController 写入 tray.yaml, 这里不重复写配置.
func _on_debug_border_changed(_enabled: bool) -> void:
    assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法刷新调试边框.")

    GMainWindow.main_window.queue_redraw()

func _on_auto_encounter_changed(enabled: bool) -> void:
    _send_auto_encounter_set(enabled)

func _on_auto_combat_changed(enabled: bool) -> void:
    if not enabled:
        return

    var combat_scene := _current_combat_scene()
    if combat_scene != null and combat_scene.has_method("try_submit_auto_battle_actions_now"):
        combat_scene.call("try_submit_auto_battle_actions_now")

func _adopt_gateway_client(client) -> void:
    assert(client != null and is_instance_valid(client), "登录完成后缺少有效 GatewayClient.")

    if gateway_client != null and is_instance_valid(gateway_client) and gateway_client != client:
        gateway_client.close()
        gateway_client.queue_free()

    gateway_client = client as GatewayClient
    assert(gateway_client != null, "登录完成后接管 GatewayClient 失败.")
    if gateway_client.get_parent() != self:
        add_child(gateway_client)

    _connect_gateway_signal(gateway_client.account_create_completed, _on_account_create_completed)
    _connect_gateway_signal(gateway_client.account_create_failed, _on_account_create_failed)
    _connect_gateway_signal(gateway_client.auto_encounter_set, _on_auto_encounter_set)
    _connect_gateway_signal(gateway_client.combat_started, _on_combat_started)
    _connect_gateway_signal(gateway_client.combat_round_prepared, _on_combat_round_prepared)
    _connect_gateway_signal(gateway_client.combat_round_action_accepted, _on_combat_round_action_accepted)
    _connect_gateway_signal(gateway_client.combat_round_ready, _on_combat_round_ready)
    _connect_gateway_signal(gateway_client.combat_round_result, _on_combat_round_result)
    _connect_gateway_signal(gateway_client.gateway_disconnected, _on_gateway_disconnected)

func _connect_gateway_signal(signal_object, callback: Callable) -> void:
    if not signal_object.is_connected(callback):
        signal_object.connect(callback)

func _sync_auto_encounter_setting() -> void:
    var setting := GTrayConfig.get_setting_state()
    assert(setting.get("combat") is Dictionary, "同步自动遇敌失败: setting.combat 必须是字典.")

    var combat := setting["combat"] as Dictionary
    if bool(combat.get("auto_encounter", false)):
        _send_auto_encounter_set(true)

func _send_auto_encounter_set(enabled: bool) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        return

    gateway_client.send_auto_encounter_set(enabled)

func send_combat_round_action(battle_id: int, round_number: int, unit_key, action_type: int, action_id: int, target_key) -> void:
    assert(gateway_client != null and is_instance_valid(gateway_client), "缺少 GatewayClient, 无法提交战斗出手.")
    gateway_client.send_combat_round_action(battle_id, round_number, unit_key, action_type, action_id, target_key)

func create_character(slot_index: int, character_id: int, character_nick: String) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        character_create_failed.emit("gateway 尚未登录, 无法创建角色.")
        return

    gateway_client.send_account_create(slot_index, character_id, character_nick)

func _on_auto_encounter_set(enabled: bool, _server_timestamp_ms: int) -> void:
    print("自动遇敌状态已同步: %s." % ("开启" if enabled else "关闭"))

func _on_account_create_completed(account_record) -> void:
    GRecord.update_account_record(account_record)
    character_create_completed.emit(account_record)

func _on_account_create_failed(message: String) -> void:
    character_create_failed.emit(message)

func _on_combat_started(battle_start) -> void:
    assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法进入战斗页面.")
    GMainWindow.main_window.switch_to_combat(battle_start)

func _on_combat_round_prepared(prepare) -> void:
    var combat_scene := _current_combat_scene()
    if combat_scene != null and combat_scene.has_method("apply_round_prepare"):
        combat_scene.call("apply_round_prepare", prepare)

func _on_combat_round_action_accepted(battle_id: int, round_number: int, unit_key) -> void:
    var combat_scene := _current_combat_scene()
    if combat_scene != null and combat_scene.has_method("on_combat_round_action_accepted"):
        combat_scene.call("on_combat_round_action_accepted", battle_id, round_number, unit_key)

func _on_combat_round_ready(ready) -> void:
    var combat_scene := _current_combat_scene()
    if combat_scene != null and combat_scene.has_method("apply_round_ready"):
        combat_scene.call("apply_round_ready", ready)

func _on_combat_round_result(result) -> void:
    var combat_scene := _current_combat_scene()
    if combat_scene != null and combat_scene.has_method("apply_round_result"):
        combat_scene.call("apply_round_result", result)

func _on_gateway_disconnected(message: String) -> void:
    push_warning(message)

func _current_combat_scene() -> Node:
    if GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
        return null
    if GMainWindow.main_window.current_scene_path != Constants.COMBAT_SCENE:
        return null
    if GMainWindow.main_window.current_scene == null or not is_instance_valid(GMainWindow.main_window.current_scene):
        return null
    return GMainWindow.main_window.current_scene
