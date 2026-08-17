extends Node

const CombatDeveloperLogScript := preload("res://scripts/tray/combat.developer.log.gd")
const RESULT_NOT_FOUND := 0x0006

# GTray 是托盘流程的全局协调入口.
# 它负责托盘初始化、账号登录完成后的主窗口显隐、每角色运行态和 game/combat 场景路由.
# 这个脚本作为 Autoload 常驻, 生命周期早于 MainWindow; 因此它不能在 `_ready()` 里直接访问主场景节点.
# MainWindow 完成窗口控制器创建并注册到 GMainWindow 后, 才会显式调用 initialize() 接上真实窗口和托盘节点.
# 这样做可以让托盘流程成为全局能力, 同时避免把窗口 DisplayServer 操作散落到多个业务脚本中.
var tray_controller: TrayController = null
var gateway_client: GatewayClient = null
# 角色级开关只存在于当前 gateway 会话内, 不写入 GRecord 或 tray.yaml.
# key 是角色 UUID, value 保存 online、自动遇敌确认/等待状态和本地自动战斗开关.
var character_runtime_by_uuid: Dictionary = {}
var character_setting_by_uuid: Dictionary = {}
var combat_developer_log_by_character_uuid: Dictionary = {}
var character_mailbox_by_uuid: Dictionary = {}

signal character_create_completed(account_record)
signal character_create_failed(message: String)
signal character_online_completed(character_uuid: int)
signal character_online_failed(character_uuid: int, message: String)
signal character_offline_completed(character_uuid: int)
signal character_offline_failed(character_uuid: int, message: String)
signal character_setting_set_completed(character_uuid: int)
signal character_setting_set_failed(character_uuid: int, message: String)
signal character_setting_session_reset()
signal character_attribute_add_completed(character_uuid: int, attribute_type: int)
signal character_attribute_add_failed(character_uuid: int, message: String)
signal character_attribute_add_session_reset()
signal character_attribute_reset_completed(character_uuid: int)
signal character_attribute_reset_failed(character_uuid: int, message: String)
signal character_attribute_reset_session_reset()
signal character_equipment_replace_completed(character_uuid: int)
signal character_equipment_replace_failed(character_uuid: int, message: String)
signal character_runtime_changed(character_uuid: int)
signal gm_command_message_received(character_uuid: int, message: String)
signal combat_developer_log_changed(character_uuid: int, text: String)
signal character_mailbox_changed(character_uuid: int)
signal character_mailbox_session_reset()
signal shop_purchase_completed(character_uuid: int, item_id: int, quantity: int, total_cost: int, affected_item_id: int, affected_item_count: int)
signal shop_purchase_failed(character_uuid: int, message: String)
signal shop_purchase_session_reset()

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
	if not GTrayConfig.map_display_mode_changed.is_connected(_on_map_display_mode_changed):
		GTrayConfig.map_display_mode_changed.connect(_on_map_display_mode_changed)
	if not tray_controller.auto_encounter_changed.is_connected(_on_auto_encounter_changed):
		tray_controller.auto_encounter_changed.connect(_on_auto_encounter_changed)
	if not tray_controller.auto_combat_changed.is_connected(_on_auto_combat_changed):
		tray_controller.auto_combat_changed.connect(_on_auto_combat_changed)
	tray_controller.run_auto_login_if_enabled()

# 启动时把托盘配置应用到真实窗口, 然后保持主透明业务窗口隐藏.
# GTrayConfig 负责读取配置, WindowController 只负责执行窗口操作.
# 顺序上先缩放和移动, 再按“透明背景才允许用户穿透偏好生效”的规则设置实际穿透, 最后最小化窗口.
func _apply_window_config(window_controller: WindowController) -> void:
	window_controller.set_scale(GTrayConfig.get_window_scale())
	window_controller.set_position(GTrayConfig.get_window_position())
	window_controller.set_opacity(GTrayConfig.get_window_opacity())
	window_controller.set_click_through(GTrayConfig.get_effective_window_click_through())
	window_controller.hide_window()

# 设置全局页手动或自动登入完成 HTTP + gateway + AccountRecord 联网登录后只准备主窗口和 gateway.
# game 场景必须等角色上线成功后再按槽位创建, 避免登录后默认展示第一个角色.
func _on_account_login_completed(_session: Dictionary) -> void:
	assert(GRecord.account_record != null, "登录完成后缺少服务端账号档案.")
	assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法完成登录后窗口流程.")

	var active_slot_index := GMainWindow.main_window.get_active_character_slot_index()
	character_runtime_by_uuid.clear()
	character_setting_by_uuid.clear()
	character_mailbox_by_uuid.clear()
	for character_record in GRecord.account_record.get_character_record_list():
		if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) > 0:
			character_setting_by_uuid[int(character_record.get_base().get_uuid())] = _new_character_setting()
	character_setting_session_reset.emit()
	character_attribute_add_session_reset.emit()
	character_attribute_reset_session_reset.emit()
	character_mailbox_session_reset.emit()
	shop_purchase_session_reset.emit()
	combat_developer_log_by_character_uuid.clear()
	GMainWindow.main_window.clear_scene()
	if active_slot_index >= 0:
		GMainWindow.main_window.activate_game_scene_for_slot(active_slot_index)
	_adopt_gateway_client(tray_controller.release_gateway_client())
	_apply_logged_in_window_config()

func _apply_logged_in_window_config() -> void:
	assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法恢复登录后窗口.")
	assert(GMainWindow.main_window.window_controller != null and is_instance_valid(GMainWindow.main_window.window_controller), "GTray 缺少有效 WindowController, 无法恢复登录后窗口.")

	var window_controller := GMainWindow.main_window.window_controller
	var setting := GTrayConfig.get_setting_state()
	var login := setting["login"] as Dictionary
	if bool(login["hide_stoneage"]):
		window_controller.hide_window()
		return

	window_controller.show_window()
	window_controller.set_scale(GTrayConfig.get_window_scale())
	window_controller.set_position(GTrayConfig.get_window_position())
	window_controller.set_opacity(GTrayConfig.get_window_opacity())
	window_controller.set_click_through(GTrayConfig.get_effective_window_click_through())

# 设置页勾选或取消调试边框后, 只通知主场景重绘.
# 调试边框状态已经由 SettingDialogController 写入 tray.yaml, 这里不重复写配置.
func _on_debug_border_changed(_enabled: bool) -> void:
	assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法刷新调试边框.")

	GMainWindow.main_window.queue_redraw()

# 显示模式改变时只重新计算实际鼠标穿透, 不改写用户保存的透明背景偏好.
func _on_map_display_mode_changed(_mode: String) -> void:
	assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法应用地图模式鼠标穿透.")
	var window_controller := GMainWindow.main_window.window_controller as WindowController
	assert(window_controller != null and is_instance_valid(window_controller), "GTray 缺少有效 WindowController, 无法应用地图模式鼠标穿透.")
	window_controller.set_click_through(GTrayConfig.get_effective_window_click_through())

func _on_auto_encounter_changed(character_uuid: int, enabled: bool) -> void:
	_send_auto_encounter_set(character_uuid, enabled)

func _on_auto_combat_changed(character_uuid: int, enabled: bool) -> void:
	var runtime := _online_character_runtime(character_uuid)
	if runtime.is_empty():
		return
	runtime["auto_combat_enabled"] = enabled
	character_runtime_by_uuid[character_uuid] = runtime
	character_runtime_changed.emit(character_uuid)
	if not enabled:
		return

	var combat_scene := _combat_scene_for_character(character_uuid)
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

	_connect_gateway_signal(gateway_client.character_create_completed, _on_character_create_completed)
	_connect_gateway_signal(gateway_client.character_create_failed, _on_character_create_failed)
	_connect_gateway_signal(gateway_client.character_online_completed, _on_character_online_completed)
	_connect_gateway_signal(gateway_client.character_online_failed, _on_character_online_failed)
	_connect_gateway_signal(gateway_client.character_offline_completed, _on_character_offline_completed)
	_connect_gateway_signal(gateway_client.character_offline_failed, _on_character_offline_failed)
	_connect_gateway_signal(gateway_client.character_setting_set_completed, _on_character_setting_set_completed)
	_connect_gateway_signal(gateway_client.character_setting_set_failed, _on_character_setting_set_failed)
	_connect_gateway_signal(gateway_client.character_attribute_add_completed, _on_character_attribute_add_completed)
	_connect_gateway_signal(gateway_client.character_attribute_add_failed, _on_character_attribute_add_failed)
	_connect_gateway_signal(gateway_client.character_attribute_reset_completed, _on_character_attribute_reset_completed)
	_connect_gateway_signal(gateway_client.character_attribute_reset_failed, _on_character_attribute_reset_failed)
	_connect_gateway_signal(gateway_client.character_equipment_replace_completed, _on_character_equipment_replace_completed)
	_connect_gateway_signal(gateway_client.character_equipment_replace_failed, _on_character_equipment_replace_failed)
	_connect_gateway_signal(gateway_client.character_effective_attribute_received, _on_character_effective_attribute_received)
	_connect_gateway_signal(gateway_client.pet_carry_status_set_completed, _on_pet_carry_status_set_completed)
	_connect_gateway_signal(gateway_client.pet_warehouse_deposit_completed, _on_pet_warehouse_deposit_completed)
	_connect_gateway_signal(gateway_client.pet_warehouse_withdraw_completed, _on_pet_warehouse_withdraw_completed)
	_connect_gateway_signal(gateway_client.item_warehouse_deposit_completed, _on_item_warehouse_deposit_completed)
	_connect_gateway_signal(gateway_client.item_warehouse_withdraw_completed, _on_item_warehouse_withdraw_completed)
	_connect_gateway_signal(gateway_client.pet_nick_set_completed, _on_pet_nick_set_completed)
	_connect_gateway_signal(gateway_client.shop_purchase_completed, _on_shop_purchase_completed)
	_connect_gateway_signal(gateway_client.shop_purchase_failed, _on_shop_purchase_failed)
	_connect_gateway_signal(gateway_client.gm_command_completed, _on_gm_command_completed)
	_connect_gateway_signal(gateway_client.gm_command_failed, _on_gm_command_failed)
	_connect_gateway_signal(gateway_client.character_mailbox_get_completed, _on_character_mailbox_get_completed)
	_connect_gateway_signal(gateway_client.character_mailbox_get_failed, _on_character_mailbox_get_failed)
	_connect_gateway_signal(gateway_client.character_mail_read_completed, _on_character_mail_read_completed)
	_connect_gateway_signal(gateway_client.character_mail_read_failed, _on_character_mail_read_failed)
	_connect_gateway_signal(gateway_client.character_mail_delete_completed, _on_character_mail_delete_completed)
	_connect_gateway_signal(gateway_client.character_mail_delete_failed, _on_character_mail_delete_failed)
	_connect_gateway_signal(gateway_client.character_system_mail_received, _on_character_system_mail_received)
	_connect_gateway_signal(gateway_client.character_base_changed, _on_character_base_changed)
	_connect_gateway_signal(gateway_client.character_pet_changed, _on_character_pet_changed)
	_connect_gateway_signal(gateway_client.character_item_changed, _on_character_item_changed)
	_connect_gateway_signal(gateway_client.auto_encounter_set_failed, _on_auto_encounter_set_failed)
	_connect_gateway_signal(gateway_client.auto_encounter_state_changed, _on_auto_encounter_state_changed)
	_connect_gateway_signal(gateway_client.combat_started, _on_combat_started)
	_connect_gateway_signal(gateway_client.combat_round_action_accepted, _on_combat_round_action_accepted)
	_connect_gateway_signal(gateway_client.combat_round_result, _on_combat_round_result)
	_connect_gateway_signal(gateway_client.gateway_disconnected, _on_gateway_disconnected)

func _connect_gateway_signal(signal_object, callback: Callable) -> void:
	if not signal_object.is_connected(callback):
		signal_object.connect(callback)

func _send_auto_encounter_set(character_uuid: int, enabled: bool) -> void:
	var runtime := _online_character_runtime(character_uuid)
	if runtime.is_empty():
		print("[DEBUG-auto-encounter] blocked missing online runtime character_uuid=%d enabled=%s" % [character_uuid, str(enabled)])
		return
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		print("[DEBUG-auto-encounter] blocked unauthenticated gateway character_uuid=%d enabled=%s" % [character_uuid, str(enabled)])
		return

	print("[DEBUG-auto-encounter] send character_uuid=%d enabled=%s" % [character_uuid, str(enabled)])
	gateway_client.send_auto_encounter_set(character_uuid, enabled)

func send_combat_round_action(character_uuid: int, battle_id: String, round_number: int, unit_key, skill_id: int, target_unit = null) -> bool:
	assert(gateway_client != null and is_instance_valid(gateway_client), "缺少 GatewayClient, 无法提交战斗出手.")
	return gateway_client.send_combat_round_action(character_uuid, battle_id, round_number, unit_key, skill_id, target_unit)

func send_combat_flow_complete(character_uuid: int) -> void:
	character_runtime_changed.emit(character_uuid)
	if gateway_client == null or not is_instance_valid(gateway_client):
		push_warning("缺少 GatewayClient, 无法确认战斗流程完成.")
		return
	gateway_client.send_combat_flow_complete(character_uuid)

func create_character(slot_index: int, character_id: int, character_nick: String, character_elemental: Dictionary, character_attribute: Dictionary) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		character_create_failed.emit("gateway 尚未登录, 无法创建角色.")
		return

	gateway_client.send_character_create(slot_index, character_id, character_nick, character_elemental, character_attribute)

func is_character_online(character_uuid: int) -> bool:
	var runtime_data = character_runtime_by_uuid.get(int(character_uuid))
	return runtime_data is Dictionary and bool((runtime_data as Dictionary).get("online", false))

func is_auto_encounter_enabled(character_uuid: int) -> bool:
	var runtime_data = character_runtime_by_uuid.get(int(character_uuid))
	return runtime_data is Dictionary and bool((runtime_data as Dictionary).get("auto_encounter_enabled", false))

func is_auto_encounter_pending(_character_uuid: int) -> bool:
	return false

func is_auto_combat_enabled(character_uuid: int) -> bool:
	var runtime_data = character_runtime_by_uuid.get(int(character_uuid))
	return runtime_data is Dictionary and bool((runtime_data as Dictionary).get("auto_combat_enabled", false))

func is_character_transition_pending(_character_uuid: int) -> bool:
	return false

func is_character_in_combat(character_uuid: int) -> bool:
	return _combat_scene_for_character(character_uuid) != null

func can_add_character_attribute(character_uuid: int) -> bool:
	return is_character_online(character_uuid) and not is_character_in_combat(character_uuid)

func is_character_attribute_add_pending(character_uuid: int) -> bool:
	return (
		gateway_client != null
		and is_instance_valid(gateway_client)
		and gateway_client.is_character_attribute_add_pending(character_uuid)
	)

func can_reset_character_attribute(character_uuid: int) -> bool:
	return is_character_online(character_uuid) and not is_character_in_combat(character_uuid)

func is_character_attribute_reset_pending(character_uuid: int) -> bool:
	return (
		gateway_client != null
		and is_instance_valid(gateway_client)
		and gateway_client.is_character_attribute_reset_pending(character_uuid)
	)

func activate_character_slot(slot_index: int) -> void:
	if GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
		return

	var character_record = _character_record_at_slot(slot_index)
	if character_record != null and character_record.get_base() != null and is_character_online(int(character_record.get_base().get_uuid())):
		GMainWindow.main_window.ensure_game_scene_for_slot(slot_index, character_record)

	GMainWindow.main_window.activate_game_scene_for_slot(slot_index)

func set_character_online(character_uuid: int) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		character_online_failed.emit(character_uuid, "gateway 尚未登录, 无法上线角色.")
		return
	if is_character_online(character_uuid):
		character_online_failed.emit(character_uuid, "角色已在线.")
		return

	gateway_client.send_character_online(character_uuid)

func set_character_offline(character_uuid: int) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		character_offline_failed.emit(character_uuid, "gateway 尚未登录, 无法下线角色.")
		return
	if not is_character_online(character_uuid):
		character_offline_failed.emit(character_uuid, "角色未在线.")
		return

	gateway_client.send_character_offline(character_uuid)

func set_character_setting(character_uuid: int, team_enabled: bool, duel_enabled: bool) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		character_setting_set_failed.emit(character_uuid, "gateway 尚未登录, 无法修改角色设置.")
		return
	gateway_client.send_character_setting_set(character_uuid, team_enabled, duel_enabled)

func add_character_attribute(character_uuid: int, attribute_type: int) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		_on_character_attribute_add_failed(character_uuid, "gateway 尚未登录, 无法增加角色属性.")
		return
	if not is_character_online(character_uuid):
		_on_character_attribute_add_failed(character_uuid, "角色尚未上线, 无法增加角色属性.")
		return
	if is_character_in_combat(character_uuid):
		_on_character_attribute_add_failed(character_uuid, "角色战斗中, 无法增加角色属性.")
		return
	gateway_client.send_character_attribute_add(character_uuid, attribute_type)

func reset_character_attribute(character_uuid: int, character_attribute: Dictionary, available_point: int) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		_on_character_attribute_reset_failed(character_uuid, "gateway 尚未登录, 无法重置角色属性.")
		return
	if not is_character_online(character_uuid):
		_on_character_attribute_reset_failed(character_uuid, "角色尚未上线, 无法重置角色属性.")
		return
	if is_character_in_combat(character_uuid):
		_on_character_attribute_reset_failed(character_uuid, "角色战斗中, 无法重置角色属性.")
		return
	gateway_client.send_character_attribute_reset(character_uuid, character_attribute, available_point)

func replace_character_equipment(character_uuid: int, equipment_type: int, equipment_uuid: int) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		_on_character_equipment_replace_failed(character_uuid, "gateway 尚未登录, 无法更换角色装备.")
		return
	if not is_character_online(character_uuid):
		_on_character_equipment_replace_failed(character_uuid, "角色尚未上线, 无法更换装备.")
		return
	if is_character_in_combat(character_uuid):
		_on_character_equipment_replace_failed(character_uuid, "角色战斗中, 无法更换装备.")
		return
	gateway_client.send_character_equipment_replace(character_uuid, equipment_type, equipment_uuid)

func get_character_setting(character_uuid: int) -> Dictionary:
	var setting_data = character_setting_by_uuid.get(int(character_uuid))
	if setting_data is Dictionary:
		return (setting_data as Dictionary).duplicate()
	return _new_character_setting()

func set_pet_carry_status(character_uuid: int, pet_uuid: int, carry_status: int) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client):
		_show_pet_carry_status_failure("缺少 GatewayClient, 无法修改宠物状态.")
		return
	gateway_client.send_pet_carry_status_set(character_uuid, pet_uuid, carry_status)

func deposit_pet_to_warehouse(character_uuid: int, pet_uuid: int) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client):
		_show_pet_warehouse_message("缺少 GatewayClient, 无法将宠物存入仓库.", true)
		return
	gateway_client.send_pet_warehouse_deposit(character_uuid, pet_uuid)

func withdraw_pet_from_warehouse(character_uuid: int, pet_uuid: int) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client):
		_show_pet_warehouse_message("缺少 GatewayClient, 无法从仓库取出宠物.", true)
		return
	gateway_client.send_pet_warehouse_withdraw(character_uuid, pet_uuid)

func set_pet_nick(character_uuid: int, pet_uuid: int, nick: String) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client):
		_show_pet_nick_message("缺少 GatewayClient, 无法修改宠物昵称.", true)
		return
	gateway_client.send_pet_nick_set(character_uuid, pet_uuid, nick)

func use_item(character_uuid: int, item_id: int, target_pet_uuid: int = 0) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client):
		push_warning("缺少 GatewayClient, 无法使用道具.")
		return
	gateway_client.send_item_use(character_uuid, item_id, target_pet_uuid)

func purchase_shop_item(character_uuid: int, item_id: int, quantity: int, expected_unit_cost: int) -> void:
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		shop_purchase_failed.emit(character_uuid, "gateway 尚未登录, 无法购买商品.")
		return
	if not is_character_online(character_uuid):
		shop_purchase_failed.emit(character_uuid, "角色尚未上线, 无法购买商品.")
		return
	if is_character_in_combat(character_uuid):
		shop_purchase_failed.emit(character_uuid, "角色战斗中, 无法购买商品.")
		return
	if gateway_client.is_shop_purchase_pending():
		shop_purchase_failed.emit(character_uuid, "已有购买请求正在处理.")
		return
	gateway_client.send_shop_purchase(character_uuid, item_id, quantity, expected_unit_cost)

func is_shop_purchase_pending(character_uuid: int = 0) -> bool:
	return (
		gateway_client != null
		and is_instance_valid(gateway_client)
		and gateway_client.is_shop_purchase_pending(character_uuid)
	)

func send_gm_command_text(character_uuid: int, command_text: String) -> void:
	character_uuid = int(character_uuid)
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		gm_command_message_received.emit(character_uuid, "gateway 尚未登录, 无法发送 GM 命令.")
		return
	if not is_character_online(character_uuid):
		gm_command_message_received.emit(character_uuid, "角色尚未上线, 无法执行 GM 命令.")
		return
	gateway_client.send_gm_command_text(character_uuid, command_text)

func get_character_mailbox_state(character_uuid: int) -> Dictionary:
	var state_data = character_mailbox_by_uuid.get(int(character_uuid))
	var state := _new_character_mailbox_state() if not (state_data is Dictionary) else (state_data as Dictionary).duplicate()
	state["mail_record_by_uuid"] = (state.get("mail_record_by_uuid", {}) as Dictionary).duplicate()
	state["online"] = is_character_online(character_uuid)
	return state

func load_character_mailbox(character_uuid: int) -> void:
	character_uuid = int(character_uuid)
	if not is_character_online(character_uuid):
		return
	if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
		return
	var state := _character_mailbox_state(character_uuid)
	if bool(state.get("loading", false)) or bool(state.get("loaded", false)):
		return
	state["loading"] = true
	state["error_message"] = ""
	character_mailbox_by_uuid[character_uuid] = state
	character_mailbox_changed.emit(character_uuid)
	gateway_client.send_character_mailbox_get(character_uuid)

func set_character_mailbox_page(character_uuid: int, page_index: int) -> void:
	if not character_mailbox_by_uuid.has(character_uuid):
		return
	var state := _character_mailbox_state(character_uuid)
	state["current_page"] = maxi(0, int(page_index))
	_sanitize_character_mailbox_state(state)
	character_mailbox_by_uuid[character_uuid] = state
	character_mailbox_changed.emit(character_uuid)

func set_character_mailbox_selection(character_uuid: int, mail_uuid: int) -> void:
	if not character_mailbox_by_uuid.has(character_uuid):
		return
	var state := _character_mailbox_state(character_uuid)
	var mail_record_by_uuid := state["mail_record_by_uuid"] as Dictionary
	state["selected_mail_uuid"] = int(mail_uuid) if int(mail_uuid) > 0 and mail_record_by_uuid.has(int(mail_uuid)) else 0
	character_mailbox_by_uuid[character_uuid] = state
	character_mailbox_changed.emit(character_uuid)

func mark_character_mail_read(character_uuid: int, mail_uuid: int) -> void:
	if not is_character_online(character_uuid) or gateway_client == null or not is_instance_valid(gateway_client):
		return
	var state := _character_mailbox_state(character_uuid)
	var mail_record = (state["mail_record_by_uuid"] as Dictionary).get(int(mail_uuid))
	if mail_record == null or bool(mail_record.get_is_read()):
		return
	gateway_client.send_character_mail_read(character_uuid, mail_uuid)

func delete_character_mail(character_uuid: int, mail_uuid: int) -> void:
	if not is_character_online(character_uuid) or gateway_client == null or not is_instance_valid(gateway_client):
		return
	var state := _character_mailbox_state(character_uuid)
	if not (state["mail_record_by_uuid"] as Dictionary).has(int(mail_uuid)):
		return
	gateway_client.send_character_mail_delete(character_uuid, mail_uuid)

func _on_auto_encounter_set_failed(character_uuid: int, message: String) -> void:
	print("[DEBUG-auto-encounter] response failed character_uuid=%d message=%s" % [character_uuid, message])
	push_warning(message)

func _on_auto_encounter_state_changed(character_uuid: int, enabled: bool, _server_timestamp_ms: int) -> void:
	print("[DEBUG-auto-encounter] state push character_uuid=%d enabled=%s" % [character_uuid, str(enabled)])
	var runtime := _online_character_runtime(character_uuid)
	if runtime.is_empty():
		return
	runtime["auto_encounter_enabled"] = enabled
	if not enabled:
		runtime["auto_combat_enabled"] = false
	character_runtime_by_uuid[character_uuid] = runtime
	character_runtime_changed.emit(character_uuid)

func _on_character_create_completed(account_record) -> void:
	GRecord.update_account_record(account_record)
	for character_record in account_record.get_character_record_list():
		if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) > 0:
			var character_uuid := int(character_record.get_base().get_uuid())
			if not character_setting_by_uuid.has(character_uuid):
				character_setting_by_uuid[character_uuid] = _new_character_setting()
	character_create_completed.emit(account_record)

func _on_character_create_failed(message: String) -> void:
	character_create_failed.emit(message)

func _on_character_online_completed(character_uuid: int) -> void:
	character_runtime_by_uuid[character_uuid] = _new_character_runtime()
	character_mailbox_by_uuid[character_uuid] = _new_character_mailbox_state()
	var slot_index := _character_slot_index_for_uuid(character_uuid)
	if slot_index >= 0 and GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window):
		var character_record = _character_record_at_slot(slot_index)
		if character_record != null:
			GMainWindow.main_window.ensure_game_scene_for_slot(slot_index, character_record)
			var active_slot_index := GMainWindow.main_window.get_active_character_slot_index()
			if active_slot_index < 0 or active_slot_index == slot_index:
				GMainWindow.main_window.activate_game_scene_for_slot(slot_index)
	elif slot_index < 0:
		push_warning("角色上线成功但本地账号档案找不到角色 UUID: %d." % character_uuid)

	load_character_mailbox(character_uuid)
	character_online_completed.emit(character_uuid)

func _on_character_online_failed(character_uuid: int, message: String) -> void:
	character_online_failed.emit(character_uuid, message)

func _on_character_offline_completed(character_uuid: int) -> void:
	var slot_index := _character_slot_index_for_uuid(character_uuid)
	if slot_index >= 0 and GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window):
		GMainWindow.main_window.remove_character_scenes_for_slot(slot_index)
	elif slot_index < 0:
		push_warning("角色下线成功但本地账号档案找不到角色 UUID: %d." % character_uuid)

	character_runtime_by_uuid.erase(character_uuid)
	character_mailbox_by_uuid.erase(character_uuid)
	combat_developer_log_by_character_uuid.erase(character_uuid)
	combat_developer_log_changed.emit(character_uuid, "")
	character_runtime_changed.emit(character_uuid)
	character_mailbox_changed.emit(character_uuid)
	character_offline_completed.emit(character_uuid)

func _on_character_offline_failed(character_uuid: int, message: String) -> void:
	character_offline_failed.emit(character_uuid, message)

func _on_character_setting_set_completed(character_uuid: int, team_enabled: bool, duel_enabled: bool) -> void:
	if character_uuid <= 0 or not character_setting_by_uuid.has(character_uuid):
		character_setting_set_failed.emit(character_uuid, "角色设置响应缺少当前登录会话中的有效角色.")
		return
	character_setting_by_uuid[character_uuid] = {
		"team_enabled": team_enabled,
		"duel_enabled": duel_enabled,
	}
	character_setting_set_completed.emit(character_uuid)

func _on_character_setting_set_failed(character_uuid: int, message: String) -> void:
	character_setting_set_failed.emit(character_uuid, message)

func _on_character_attribute_add_completed(character_uuid: int, attribute_type: int) -> void:
	character_attribute_add_completed.emit(character_uuid, attribute_type)

func _on_character_attribute_add_failed(character_uuid: int, message: String) -> void:
	push_warning(message)
	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
		GMainWindow.main_window.call("show_floating_message", message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
	character_attribute_add_failed.emit(character_uuid, message)

func _on_character_attribute_reset_completed(character_uuid: int) -> void:
	character_attribute_reset_completed.emit(character_uuid)

func _on_character_attribute_reset_failed(character_uuid: int, message: String) -> void:
	push_warning(message)
	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
		GMainWindow.main_window.call("show_floating_message", message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
	character_attribute_reset_failed.emit(character_uuid, message)

func _on_character_effective_attribute_received(effective_attribute) -> void:
	var apply_error := GRecord.apply_character_effective_attribute(effective_attribute)
	if not apply_error.is_empty():
		push_warning(apply_error)

func _on_character_equipment_replace_completed(response) -> void:
	var character_uuid := 0 if response == null else int(response.get_character_uuid())
	var apply_error := GRecord.apply_character_equipment_replace(response)
	if not apply_error.is_empty():
		_on_character_equipment_replace_failed(character_uuid, apply_error)
		return
	character_equipment_replace_completed.emit(character_uuid)

func _on_character_equipment_replace_failed(character_uuid: int, message: String) -> void:
	push_warning(message)
	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
		GMainWindow.main_window.call("show_floating_message", message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
	character_equipment_replace_failed.emit(character_uuid, message)

# GTray 只负责把网络成功增量交给权威档案入口, GRecord 应用成功后会单独发出跨模块信号.
func _on_pet_carry_status_set_completed(character_uuid: int, change_list: Array) -> void:
	# 状态已由先到达的权威角色快照原子替换; 响应只用于确认请求成功.
	if character_uuid <= 0 or change_list.is_empty():
		_show_pet_carry_status_failure("宠物状态成功响应缺少变化内容.")

func _on_pet_warehouse_deposit_completed(character_uuid: int, pet_uuid: int) -> void:
	var apply_error := GRecord.apply_pet_warehouse_deposit(character_uuid, pet_uuid)
	if not apply_error.is_empty():
		_show_pet_warehouse_message(apply_error, true)
		return
	_show_pet_warehouse_message("宠物已存入仓库.")

func _on_pet_warehouse_withdraw_completed(character_uuid: int, pet_uuid: int) -> void:
	var apply_error := GRecord.apply_pet_warehouse_withdraw(character_uuid, pet_uuid)
	if not apply_error.is_empty():
		_show_pet_warehouse_message(apply_error, true)
		return
	_show_pet_warehouse_message("宠物已从仓库取出.")

func _on_item_warehouse_deposit_completed(character_uuid: int, item_id: int, count: int, equipment_uuid: int) -> void:
	var apply_error := GRecord.apply_item_warehouse_deposit(character_uuid, item_id, count, equipment_uuid)
	if not apply_error.is_empty():
		push_warning(apply_error)

func _on_item_warehouse_withdraw_completed(character_uuid: int, item_id: int, count: int, equipment_uuid: int) -> void:
	var apply_error := GRecord.apply_item_warehouse_withdraw(character_uuid, item_id, count, equipment_uuid)
	if not apply_error.is_empty():
		push_warning(apply_error)

func _on_pet_nick_set_completed(character_uuid: int, pet_uuid: int, nick: String) -> void:
	var apply_error := GRecord.apply_pet_nick_set(character_uuid, pet_uuid, nick)
	if not apply_error.is_empty():
		_show_pet_nick_message(apply_error, true)
		return
	var message := "宠物昵称已清除." if nick.is_empty() else "宠物昵称修改成功."
	_show_pet_nick_message(message)

func _on_shop_purchase_completed(response) -> void:
	if response == null:
		_on_shop_purchase_protocol_error(0, "商店购买成功响应为空.")
		return
	var character_uuid := int(response.get_character_uuid())
	var apply_error: String = GRecord.apply_shop_purchase(response)
	if not apply_error.is_empty():
		_on_shop_purchase_protocol_error(character_uuid, apply_error)
		return
	shop_purchase_completed.emit(
		character_uuid,
		int(response.get_item_id()),
		int(response.get_quantity()),
		int(response.get_total_cost()),
		int(response.get_affected_item().get_asset_id()),
		int(response.get_affected_item().get_count()),
	)

func _on_shop_purchase_failed(character_uuid: int, message: String, _protocol_error: bool) -> void:
	shop_purchase_failed.emit(character_uuid, message)

func _on_shop_purchase_protocol_error(character_uuid: int, message: String) -> void:
	push_warning(message)
	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
		GMainWindow.main_window.call("show_floating_message", message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
	shop_purchase_failed.emit(character_uuid, message)

func _on_character_base_changed(character_base_record) -> void:
	var apply_error := GRecord.apply_character_base_changed(character_base_record)
	if not apply_error.is_empty():
		push_warning(apply_error)

func _on_character_pet_changed(character_uuid: int, pet_record_list: Array) -> void:
	var acquired_pet_name_list := _character_pet_acquired_name_list(character_uuid, pet_record_list)
	var apply_error := GRecord.apply_character_pet_changed(character_uuid, pet_record_list)
	if not apply_error.is_empty():
		push_warning(apply_error)
		return
	_show_pet_acquired_message(acquired_pet_name_list)

func _character_pet_acquired_name_list(character_uuid: int, changed_pet_record_list: Array) -> Array[String]:
	var slot_index := _character_slot_index_for_uuid(character_uuid)
	var character_record = _character_record_at_slot(slot_index)
	if character_record == null:
		return []
	var current_pet_uuid_set: Dictionary = {}
	for pet_record in character_record.get_pet_record_list():
		if pet_record != null:
			current_pet_uuid_set[int(pet_record.get_uuid())] = true
	var acquired_pet_name_list: Array[String] = []
	for pet_record in changed_pet_record_list:
		if pet_record == null or current_pet_uuid_set.has(int(pet_record.get_uuid())):
			continue
		var pet_id := int(pet_record.get_asset_id())
		var pet_entry = GCfgMgr.pet_config.get_by_id(pet_id)
		acquired_pet_name_list.append("宠物 %d" % pet_id if pet_entry == null else str(pet_entry.name))
	return acquired_pet_name_list

func _show_pet_acquired_message(acquired_pet_name_list: Array[String]) -> void:
	if acquired_pet_name_list.is_empty():
		return
	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
		GMainWindow.main_window.call(
			"show_floating_message",
			"获得宠物: %s" % ", ".join(acquired_pet_name_list),
			MainWindow.FLOATING_MESSAGE_ITEM_ACQUIRED_COLOR
		)

func _on_character_item_changed(character_uuid: int, item_count_map: Dictionary) -> void:
	var acquired_item_count_map := _character_item_acquired_count_map(character_uuid, item_count_map)
	var apply_error := GRecord.apply_character_item_changed(character_uuid, item_count_map)
	if not apply_error.is_empty():
		push_warning(apply_error)
		return
	_show_item_acquired_message(acquired_item_count_map)

# 道具变化通知携带最终数量, 因此必须在 GRecord 应用前与当前权威档案比较, 正差值才表示本次获得数量.
func _character_item_acquired_count_map(character_uuid: int, final_item_count_map: Dictionary) -> Dictionary:
	var slot_index := _character_slot_index_for_uuid(character_uuid)
	var character_record = _character_record_at_slot(slot_index)
	if character_record == null:
		return {}

	var acquired_item_count_map: Dictionary = {}
	for raw_item_id in final_item_count_map.keys():
		var item_id := int(raw_item_id)
		var final_count := int(final_item_count_map[raw_item_id])
		var current_count := GRecord.get_character_item_count(character_record, item_id)
		if final_count > current_count:
			acquired_item_count_map[item_id] = final_count - current_count
	return acquired_item_count_map

func _show_item_acquired_message(acquired_item_count_map: Dictionary) -> void:
	if acquired_item_count_map.is_empty():
		return

	var item_id_list: Array[int] = []
	for raw_item_id in acquired_item_count_map.keys():
		item_id_list.append(int(raw_item_id))
	item_id_list.sort()

	var item_text_list: Array[String] = []
	for item_id in item_id_list:
		var item_entry = GCfgMgr.item_config.get_by_id(item_id)
		var item_name := "道具 %d" % item_id if item_entry == null else str(item_entry.name)
		item_text_list.append("%s x%d" % [item_name, int(acquired_item_count_map[item_id])])

	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
		GMainWindow.main_window.call(
			"show_floating_message",
			"获得道具: %s" % ", ".join(item_text_list),
			MainWindow.FLOATING_MESSAGE_ITEM_ACQUIRED_COLOR
		)

func _on_gm_command_completed(character_uuid: int, result: Dictionary) -> void:
	match str(result.get("command", "")):
		"item_add":
			gm_command_message_received.emit(
				character_uuid,
				"GM 道具增加成功: ID %d, 增加 %d."
				% [int(result.get("item_id", 0)), int(result.get("added_count", 0))]
			)
		"pet_add":
			gm_command_message_received.emit(
				character_uuid,
                "GM 宠物增加成功: ID %d, 品阶 %d, UUID %d."
				% [int(result.get("pet_id", 0)), int(result.get("pet_grade", 0)), int(result.get("pet_uuid", 0))]
			)
		"mail_add":
			gm_command_message_received.emit(
				character_uuid,
				"GM 系统邮件发送成功: UUID %d." % int(result.get("mail_uuid", 0))
			)
		_:
			gm_command_message_received.emit(character_uuid, "收到不支持的 GM 命令结果.")

func _on_gm_command_failed(character_uuid: int, message: String) -> void:
	gm_command_message_received.emit(character_uuid, message)

func _on_character_mailbox_get_completed(character_uuid: int, mailbox_record) -> void:
	if not is_character_online(character_uuid):
		return
	var state := _character_mailbox_state(character_uuid)
	var mail_record_by_uuid: Dictionary = {}
	for raw_mail_uuid in mailbox_record.get_mail_record_map().keys():
		var mail_uuid := int(raw_mail_uuid)
		var copied_mail_record = _copy_mail_record(mailbox_record.get_mail_record_map().get(raw_mail_uuid))
		if mail_uuid > 0 and copied_mail_record != null:
			mail_record_by_uuid[mail_uuid] = copied_mail_record
	state["loaded"] = true
	state["loading"] = false
	state["error_message"] = ""
	state["mail_record_by_uuid"] = mail_record_by_uuid
	_sanitize_character_mailbox_state(state)
	character_mailbox_by_uuid[character_uuid] = state
	character_mailbox_changed.emit(character_uuid)

func _on_character_mailbox_get_failed(character_uuid: int, message: String) -> void:
	if not character_mailbox_by_uuid.has(character_uuid):
		return
	var state := _character_mailbox_state(character_uuid)
	state["loaded"] = false
	state["loading"] = false
	state["error_message"] = message
	character_mailbox_by_uuid[character_uuid] = state
	character_mailbox_changed.emit(character_uuid)

func _on_character_mail_read_completed(character_uuid: int, mail_uuid: int) -> void:
	if not character_mailbox_by_uuid.has(character_uuid):
		return
	var state := _character_mailbox_state(character_uuid)
	var mail_record_by_uuid := (state["mail_record_by_uuid"] as Dictionary).duplicate()
	var mail_record = mail_record_by_uuid.get(mail_uuid)
	if mail_record == null:
		return
	var copied_mail_record = _copy_mail_record(mail_record)
	if copied_mail_record == null:
		return
	copied_mail_record.set_is_read(true)
	mail_record_by_uuid[mail_uuid] = copied_mail_record
	state["mail_record_by_uuid"] = mail_record_by_uuid
	character_mailbox_by_uuid[character_uuid] = state
	character_mailbox_changed.emit(character_uuid)

func _on_character_mail_read_failed(character_uuid: int, mail_uuid: int, result_id: int, message: String) -> void:
	_handle_character_mail_operation_failed(character_uuid, mail_uuid, result_id, message)

func _on_character_mail_delete_completed(character_uuid: int, mail_uuid: int) -> void:
	_remove_character_mail(character_uuid, mail_uuid)

func _on_character_mail_delete_failed(character_uuid: int, mail_uuid: int, result_id: int, message: String) -> void:
	_handle_character_mail_operation_failed(character_uuid, mail_uuid, result_id, message)

func _on_character_system_mail_received(character_uuid: int, mail_record) -> void:
	if not character_mailbox_by_uuid.has(character_uuid):
		return
	var copied_mail_record = _copy_mail_record(mail_record)
	if copied_mail_record == null:
		return
	var state := _character_mailbox_state(character_uuid)
	var mail_record_by_uuid := (state["mail_record_by_uuid"] as Dictionary).duplicate()
	mail_record_by_uuid[int(copied_mail_record.get_uuid())] = copied_mail_record
	state["mail_record_by_uuid"] = mail_record_by_uuid
	state["error_message"] = ""
	_sanitize_character_mailbox_state(state)
	character_mailbox_by_uuid[character_uuid] = state
	character_mailbox_changed.emit(character_uuid)

func _handle_character_mail_operation_failed(character_uuid: int, mail_uuid: int, result_id: int, _message: String) -> void:
	if result_id == RESULT_NOT_FOUND:
		_remove_character_mail(character_uuid, mail_uuid)

func _remove_character_mail(character_uuid: int, mail_uuid: int) -> void:
	if not character_mailbox_by_uuid.has(character_uuid):
		return
	var state := _character_mailbox_state(character_uuid)
	var mail_record_by_uuid := (state["mail_record_by_uuid"] as Dictionary).duplicate()
	mail_record_by_uuid.erase(mail_uuid)
	state["mail_record_by_uuid"] = mail_record_by_uuid
	state["selected_mail_uuid"] = 0
	_sanitize_character_mailbox_state(state)
	character_mailbox_by_uuid[character_uuid] = state
	character_mailbox_changed.emit(character_uuid)

func _show_pet_carry_status_failure(message: String) -> void:
	push_warning(message)
	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
		GMainWindow.main_window.call("show_floating_message", message)

func _show_pet_warehouse_message(message: String, warning: bool = false) -> void:
	if warning:
		push_warning(message)
	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
		GMainWindow.main_window.call("show_floating_message", message)

func _show_pet_nick_message(message: String, warning: bool = false) -> void:
	if warning:
		push_warning(message)
	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
		GMainWindow.main_window.call("show_floating_message", message)

func _on_combat_started(character_uuid: int, battle_start) -> void:
	assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法进入战斗页面.")
	var slot_index := _character_slot_index_for_uuid(character_uuid)
	if slot_index < 0 or not is_character_online(character_uuid):
		push_warning("忽略无法路由的战斗开始通知, character_uuid=%d." % character_uuid)
		return
	var developer_log = CombatDeveloperLogScript.new()
	developer_log.begin(battle_start, 1)
	combat_developer_log_by_character_uuid[character_uuid] = developer_log
	combat_developer_log_changed.emit(character_uuid, developer_log.text)
	GMainWindow.main_window.ensure_combat_scene_for_slot(slot_index, character_uuid, battle_start)
	character_runtime_changed.emit(character_uuid)

func _on_combat_round_action_accepted(character_uuid: int, battle_id: String, round_number: int, unit_key) -> void:
	var combat_scene := _combat_scene_for_character(character_uuid)
	if combat_scene != null and combat_scene.has_method("on_combat_round_action_accepted"):
		combat_scene.call("on_combat_round_action_accepted", battle_id, round_number, unit_key)

func _on_combat_round_result(character_uuid: int, result) -> void:
	var developer_log = combat_developer_log_by_character_uuid.get(character_uuid)
	if developer_log != null:
		developer_log.append_round(result)
		combat_developer_log_changed.emit(character_uuid, developer_log.text)
	var combat_scene := _combat_scene_for_character(character_uuid)
	if combat_scene != null and combat_scene.has_method("apply_round_result"):
		combat_scene.call("apply_round_result", result)

func _on_gateway_disconnected(message: String) -> void:
	var logged_character_uuids := combat_developer_log_by_character_uuid.keys()
	character_runtime_by_uuid.clear()
	character_setting_by_uuid.clear()
	character_mailbox_by_uuid.clear()
	character_setting_session_reset.emit()
	character_attribute_add_session_reset.emit()
	character_attribute_reset_session_reset.emit()
	character_mailbox_session_reset.emit()
	shop_purchase_session_reset.emit()
	combat_developer_log_by_character_uuid.clear()
	for character_uuid in logged_character_uuids:
		combat_developer_log_changed.emit(int(character_uuid), "")
	if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window):
		GMainWindow.main_window.clear_scene()
	push_warning(message)

func get_combat_developer_log(character_uuid: int) -> String:
	var developer_log = combat_developer_log_by_character_uuid.get(character_uuid)
	return "" if developer_log == null else str(developer_log.text)

func _combat_scene_for_character(character_uuid: int) -> Node:
	if GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
		return null
	var slot_index := _character_slot_index_for_uuid(character_uuid)
	if slot_index < 0:
		return null
	return GMainWindow.main_window.combat_scene_for_slot(slot_index)

func _new_character_runtime() -> Dictionary:
	return {
		"online": true,
		"auto_encounter_enabled": false,
		"auto_combat_enabled": false,
	}

func _new_character_setting() -> Dictionary:
	return {
		"team_enabled": false,
		"duel_enabled": false,
	}

func _new_character_mailbox_state() -> Dictionary:
	return {
		"loaded": false,
		"loading": false,
		"error_message": "",
		"mail_record_by_uuid": {},
		"current_page": 0,
		"selected_mail_uuid": 0,
	}

func _character_mailbox_state(character_uuid: int) -> Dictionary:
	var state_data = character_mailbox_by_uuid.get(int(character_uuid))
	if state_data is Dictionary:
		var state := (state_data as Dictionary).duplicate()
		state["mail_record_by_uuid"] = (state.get("mail_record_by_uuid", {}) as Dictionary).duplicate()
		return state
	return _new_character_mailbox_state()

func _sanitize_character_mailbox_state(state: Dictionary) -> void:
	var mail_record_by_uuid := state.get("mail_record_by_uuid", {}) as Dictionary
	state["current_page"] = maxi(0, int(state.get("current_page", 0)))
	if not mail_record_by_uuid.has(int(state.get("selected_mail_uuid", 0))):
		state["selected_mail_uuid"] = 0

func _copy_mail_record(mail_record):
	if mail_record == null:
		return null
	var copied_mail_record = GPB.MailRecord.new()
	if copied_mail_record.from_bytes(mail_record.to_bytes()) != GPB.PB_ERR.NO_ERRORS:
		return null
	return copied_mail_record

func _character_runtime_or_default(character_uuid: int) -> Dictionary:
	var runtime_data = character_runtime_by_uuid.get(int(character_uuid))
	if runtime_data is Dictionary:
		return runtime_data as Dictionary
	return {
		"online": false,
		"auto_encounter_enabled": false,
		"auto_combat_enabled": false,
	}

func _online_character_runtime(character_uuid: int) -> Dictionary:
	var runtime_data = character_runtime_by_uuid.get(int(character_uuid))
	if not (runtime_data is Dictionary):
		return {}
	var runtime := runtime_data as Dictionary
	if not bool(runtime.get("online", false)):
		return {}
	return runtime

func _character_slot_index_for_uuid(character_uuid: int) -> int:
	if GRecord.account_record == null:
		return -1

	var character_list: Array = GRecord.account_record.get_character_record_list()
	for slot_index in range(character_list.size()):
		var character_record = character_list[slot_index]
		if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) == int(character_uuid):
			return slot_index
	return -1

func _character_record_at_slot(slot_index: int):
	if GRecord.account_record == null:
		return null

	var character_list: Array = GRecord.account_record.get_character_record_list()
	if slot_index < 0 or slot_index >= character_list.size():
		return null

	var character_record = character_list[slot_index]
	if character_record == null or character_record.get_base() == null or int(character_record.get_base().get_uuid()) == 0:
		return null

	return character_record
