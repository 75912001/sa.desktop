extends Node

const CombatDeveloperLogScript := preload("res://scripts/tray/combat.developer.log.gd")
const CharacterMapCatalog := preload("res://scripts/map/training.map.catalog.gd")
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
var character_team_by_uuid: Dictionary = {}
var _pending_team_join_target_name_by_uuid: Dictionary = {}
# 地图成员快照与进入等待态均为当前 gateway 会话数据, 以服务端响应和推送为唯一更新来源.
var character_map_by_uuid: Dictionary = {}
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
signal character_map_enter_completed(character_uuid: int, map_id: int, team_list: Array)
signal character_map_enter_failed(character_uuid: int, map_id: int, message: String)
signal character_map_changed(character_uuid: int)
signal character_attribute_add_completed(character_uuid: int, attribute_type: int)
signal character_attribute_add_failed(character_uuid: int, message: String)
signal character_attribute_add_session_reset()
signal character_attribute_reset_completed(character_uuid: int)
signal character_attribute_reset_failed(character_uuid: int, message: String)
signal character_attribute_reset_session_reset()
signal character_equipment_replace_completed(character_uuid: int)
signal character_equipment_replace_failed(character_uuid: int, message: String)
signal character_runtime_changed(character_uuid: int)
signal character_team_changed(character_uuid: int)
signal gm_command_message_received(character_uuid: int, message: String)
signal combat_developer_log_changed(character_uuid: int, text: String)
signal character_mailbox_changed(character_uuid: int)
signal character_mailbox_session_reset()
signal pet_skill_set_completed(character_uuid: int, pet_uuid: int, slot_index: int, skill_id: int, cost_text: String)
signal pet_skill_set_failed(character_uuid: int, pet_uuid: int, slot_index: int, message: String)
signal item_synthesis_completed(character_uuid: int, pet_uuid: int, response)
signal item_synthesis_failed(character_uuid: int, pet_uuid: int, message: String)
signal item_processing_completed(mode: int, character_uuid: int, pet_uuid: int, response)
signal item_processing_failed(mode: int, character_uuid: int, pet_uuid: int, message: String)
signal shop_purchase_completed(character_uuid: int, item_id: int, item_count: int, quantity: int, cost_text: String, equipment_name_text: String)
signal shop_purchase_failed(character_uuid: int, message: String)
signal shop_purchase_session_reset()
signal character_task_changed(character_uuid: int, task_id_list: Array)
signal character_task_operation_state_changed(character_uuid: int)
signal character_task_operation_completed(character_uuid: int, operation: String, task_id: int, step_id: int)
signal character_task_operation_failed(character_uuid: int, operation: String, task_id: int, step_id: int, message: String)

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
    if not GTrayConfig.display_mode_changed.is_connected(_on_display_mode_changed):
        GTrayConfig.display_mode_changed.connect(_on_display_mode_changed)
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
    character_map_by_uuid.clear()
    character_setting_by_uuid.clear()
    character_team_by_uuid.clear()
    _pending_team_join_target_name_by_uuid.clear()
    character_mailbox_by_uuid.clear()
    for character_record in GRecord.account_record.get_character_record_list():
        if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) > 0:
            character_setting_by_uuid[int(character_record.get_base().get_uuid())] = _new_character_setting()
            character_team_by_uuid[int(character_record.get_base().get_uuid())] = _new_character_team_state()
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
    window_controller.set_position(GTrayConfig.get_window_position())
    window_controller.set_click_through(GTrayConfig.get_effective_window_click_through())
    GMainWindow.main_window.apply_character_window_click_through(GTrayConfig.get_effective_window_click_through())
    GMainWindow.main_window.set_character_windows_hidden(GTrayConfig.is_hidden_display_mode())

# 设置页勾选或取消调试边框后, 只通知主场景重绘.
# 调试边框状态已经由 SettingDialogController 写入 tray.yaml, 这里不重复写配置.
func _on_debug_border_changed(_enabled: bool) -> void:
    assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法刷新调试边框.")

    GMainWindow.main_window.queue_redraw()
    GMainWindow.main_window.apply_character_window_debug_border(_enabled)

# 显示模式改变后统一应用全部独立角色窗口的鼠标穿透和显隐.
func _on_display_mode_changed(_mode: String) -> void:
    assert(GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window), "GTray 缺少有效 MainWindow, 无法应用显示模式.")
    var window_controller := GMainWindow.main_window.window_controller as WindowController
    assert(window_controller != null and is_instance_valid(window_controller), "GTray 缺少有效 WindowController, 无法应用显示模式.")
    var click_through := GTrayConfig.get_effective_window_click_through()
    window_controller.set_click_through(click_through)
    GMainWindow.main_window.apply_character_window_click_through(click_through)
    GMainWindow.main_window.set_character_windows_hidden(GTrayConfig.is_hidden_display_mode())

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
    _connect_gateway_signal(gateway_client.character_map_enter_completed, _on_character_map_enter_completed)
    _connect_gateway_signal(gateway_client.character_map_enter_failed, _on_character_map_enter_failed)
    _connect_gateway_signal(gateway_client.character_map_snapshot_received, _on_character_map_snapshot_received)
    _connect_gateway_signal(gateway_client.character_map_event_received, _on_character_map_event_received)
    _connect_gateway_signal(gateway_client.character_team_operation_completed, _on_character_team_operation_completed)
    _connect_gateway_signal(gateway_client.character_team_operation_failed, _on_character_team_operation_failed)
    _connect_gateway_signal(gateway_client.character_attribute_add_completed, _on_character_attribute_add_completed)
    _connect_gateway_signal(gateway_client.character_attribute_add_failed, _on_character_attribute_add_failed)
    _connect_gateway_signal(gateway_client.character_attribute_reset_completed, _on_character_attribute_reset_completed)
    _connect_gateway_signal(gateway_client.character_attribute_reset_failed, _on_character_attribute_reset_failed)
    _connect_gateway_signal(gateway_client.character_equipment_replace_completed, _on_character_equipment_replace_completed)
    _connect_gateway_signal(gateway_client.character_combat_equipment_changed, _on_character_combat_equipment_changed)
    _connect_gateway_signal(gateway_client.character_equipment_replace_failed, _on_character_equipment_replace_failed)
    _connect_gateway_signal(gateway_client.character_effective_attribute_received, _on_character_effective_attribute_received)
    _connect_gateway_signal(gateway_client.pet_carry_status_set_completed, _on_pet_carry_status_set_completed)
    _connect_gateway_signal(gateway_client.pet_warehouse_deposit_completed, _on_pet_warehouse_deposit_completed)
    _connect_gateway_signal(gateway_client.pet_warehouse_withdraw_completed, _on_pet_warehouse_withdraw_completed)
    _connect_gateway_signal(gateway_client.item_warehouse_deposit_completed, _on_item_warehouse_deposit_completed)
    _connect_gateway_signal(gateway_client.item_warehouse_withdraw_completed, _on_item_warehouse_withdraw_completed)
    _connect_gateway_signal(gateway_client.pet_nick_set_completed, _on_pet_nick_set_completed)
    _connect_gateway_signal(gateway_client.pet_skill_set_completed, _on_pet_skill_set_completed)
    _connect_gateway_signal(gateway_client.pet_skill_set_failed, _on_pet_skill_set_failed)
    _connect_gateway_signal(gateway_client.item_synthesis_completed, _on_item_synthesis_completed)
    _connect_gateway_signal(gateway_client.item_synthesis_failed, _on_item_synthesis_failed)
    _connect_gateway_signal(gateway_client.equipment_skill_attach_completed, _on_equipment_skill_attach_completed)
    _connect_gateway_signal(gateway_client.equipment_skill_attach_failed, _on_equipment_skill_attach_failed)
    _connect_gateway_signal(gateway_client.equipment_element_attach_completed, _on_equipment_element_attach_completed)
    _connect_gateway_signal(gateway_client.equipment_element_attach_failed, _on_equipment_element_attach_failed)
    _connect_gateway_signal(gateway_client.shop_purchase_completed, _on_shop_purchase_completed)
    _connect_gateway_signal(gateway_client.shop_purchase_failed, _on_shop_purchase_failed)
    _connect_gateway_signal(gateway_client.npc_interaction_completed, _on_npc_interaction_completed)
    _connect_gateway_signal(gateway_client.npc_interaction_failed, _on_npc_interaction_failed)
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
    _connect_gateway_signal(gateway_client.character_container_changed, _on_character_container_changed)
    _connect_gateway_signal(gateway_client.character_pet_changed, _on_character_pet_changed)
    _connect_gateway_signal(gateway_client.character_pet_removed, _on_character_pet_removed)
    _connect_gateway_signal(gateway_client.character_item_changed, _on_character_item_changed)
    _connect_gateway_signal(gateway_client.character_task_changed, _on_character_task_changed)
    _connect_gateway_signal(gateway_client.task_accept_completed, _on_task_accept_completed)
    _connect_gateway_signal(gateway_client.task_accept_failed, _on_task_accept_failed)
    _connect_gateway_signal(gateway_client.task_submit_completed, _on_task_submit_completed)
    _connect_gateway_signal(gateway_client.task_submit_failed, _on_task_submit_failed)
    _connect_gateway_signal(gateway_client.task_reward_claim_completed, _on_task_reward_claim_completed)
    _connect_gateway_signal(gateway_client.task_reward_claim_failed, _on_task_reward_claim_failed)
    _connect_gateway_signal(gateway_client.task_challenge_completed, _on_task_challenge_completed)
    _connect_gateway_signal(gateway_client.task_challenge_failed, _on_task_challenge_failed)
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

func send_combat_round_action(character_uuid: int, battle_id: String, round_number: int, unit_key, skill_id: int, target_unit = null, switch_pet_uuid: int = 0, item_id: int = 0, item_uuid: int = 0, item_count: int = 0, equipment_type: int = 0, equipment_uuid: int = 0) -> bool:
    assert(gateway_client != null and is_instance_valid(gateway_client), "缺少 GatewayClient, 无法提交战斗出手.")
    return gateway_client.send_combat_round_action(character_uuid, battle_id, round_number, unit_key, skill_id, target_unit, switch_pet_uuid, item_id, item_uuid, item_count, equipment_type, equipment_uuid)

func send_combat_flow_complete(character_uuid: int) -> void:
    character_runtime_changed.emit(character_uuid)
    if gateway_client == null or not is_instance_valid(gateway_client):
        push_warning("缺少 GatewayClient, 无法确认战斗流程完成.")
        return
    gateway_client.send_combat_flow_complete(character_uuid)

func request_npc_battle_challenge(character_uuid: int, npc_entity_id: int, option_id: int, battle_bgm_index: int) -> void:
    character_uuid = int(character_uuid)
    var slot_index := _character_slot_index_for_uuid(character_uuid)
    if slot_index < 0 or not is_character_online(character_uuid):
        _on_npc_interaction_failed(character_uuid, npc_entity_id, option_id, GatewayClient.RESULT_LOCAL_FAILURE, "角色尚未上线, 无法挑战 NPC.")
        return
    if is_character_in_combat(character_uuid):
        _on_npc_interaction_failed(character_uuid, npc_entity_id, option_id, GatewayClient.RESULT_LOCAL_FAILURE, "角色战斗中, 无法再次挑战 NPC.")
        return
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        _on_npc_interaction_failed(character_uuid, npc_entity_id, option_id, GatewayClient.RESULT_LOCAL_FAILURE, "gateway 尚未登录, 无法挑战 NPC.")
        return
    if GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
        _on_npc_interaction_failed(character_uuid, npc_entity_id, option_id, GatewayClient.RESULT_LOCAL_FAILURE, "缺少主窗口, 无法准备 NPC 挑战音乐.")
        return
    # 成功响应和开战通知来自不同actor, 预选BGM在开战通知消费前继续充当挑战锁,
    # 避免快速重复点击的失败响应清除第一场战斗仍在等待的音乐.
    if GMainWindow.main_window.has_next_battle_music_for_slot(slot_index):
        var pending_message := "该角色的 NPC 挑战正在等待开战."
        push_warning(pending_message)
        _show_character_floating_message(character_uuid, pending_message)
        return
    if gateway_client.is_npc_interaction_pending(character_uuid):
        _on_npc_interaction_failed(character_uuid, npc_entity_id, option_id, GatewayClient.RESULT_LOCAL_FAILURE, "该角色已有 NPC 请求正在处理.")
        return
    GMainWindow.main_window.set_next_battle_music_for_slot(slot_index, battle_bgm_index)
    gateway_client.send_npc_battle_challenge(character_uuid, npc_entity_id, option_id)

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

# 自有队伍列表由服务端按队长在首的顺序下发. 只有不在队首的本角色属于普通队员,
# 队长仍可独立控制自己的自动遇敌状态.
func is_character_team_ordinary_member(character_uuid: int) -> bool:
    if GRecord.account_record == null:
        return false
    var state := _character_map_state_or_default(character_uuid)
    var own_team_character_list := state.get("own_team_character_list", []) as Array
    if own_team_character_list.size() <= 1:
        return false
    var self_identity := _map_character_identity(int(GRecord.account_record.get_aid()), int(character_uuid))
    return (
        not self_identity.is_empty()
        and _map_character_info_identity(own_team_character_list[0]) != self_identity
    )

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

func set_character_team_enabled(character_uuid: int, enabled: bool) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        character_setting_set_failed.emit(character_uuid, "gateway 尚未登录, 无法修改角色设置.")
        return
    gateway_client.send_character_setting_team_enabled_set(character_uuid, enabled)

func set_character_duel_enabled(character_uuid: int, enabled: bool) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        character_setting_set_failed.emit(character_uuid, "gateway 尚未登录, 无法修改角色设置.")
        return
    gateway_client.send_character_setting_duel_enabled_set(character_uuid, enabled)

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

func reset_character_attribute(character_uuid: int, character_attribute: Dictionary) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        _on_character_attribute_reset_failed(character_uuid, "gateway 尚未登录, 无法重置角色属性.")
        return
    if not is_character_online(character_uuid):
        _on_character_attribute_reset_failed(character_uuid, "角色尚未上线, 无法重置角色属性.")
        return
    if is_character_in_combat(character_uuid):
        _on_character_attribute_reset_failed(character_uuid, "角色战斗中, 无法重置角色属性.")
        return
    gateway_client.send_character_attribute_reset(character_uuid, character_attribute)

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

func accept_character_task(character_uuid: int, task_id: int) -> void:
    var blocked_message := _character_task_operation_blocked_message(character_uuid)
    if not blocked_message.is_empty():
        _on_character_task_operation_failed(character_uuid, "accept", task_id, 0, blocked_message)
        return
    gateway_client.send_task_accept(character_uuid, task_id)
    character_task_operation_state_changed.emit(character_uuid)

func submit_character_task_step(character_uuid: int, task_id: int, step_id: int) -> void:
    var blocked_message := _character_task_operation_blocked_message(character_uuid)
    if not blocked_message.is_empty():
        _on_character_task_operation_failed(character_uuid, "submit", task_id, step_id, blocked_message)
        return
    gateway_client.send_task_submit(character_uuid, task_id, step_id)
    character_task_operation_state_changed.emit(character_uuid)

func claim_character_task_step_reward(character_uuid: int, task_id: int, step_id: int) -> void:
    var blocked_message := _character_task_operation_blocked_message(character_uuid)
    if not blocked_message.is_empty():
        _on_character_task_operation_failed(character_uuid, "claim", task_id, step_id, blocked_message)
        return
    gateway_client.send_task_reward_claim(character_uuid, task_id, step_id)
    character_task_operation_state_changed.emit(character_uuid)

func challenge_character_task_step(character_uuid: int, task_id: int, step_id: int) -> void:
    var blocked_message := _character_task_operation_blocked_message(character_uuid)
    if not blocked_message.is_empty():
        _on_character_task_operation_failed(character_uuid, "challenge", task_id, step_id, blocked_message)
        return
    var step := GCfgMgr.task_config.get_step_by_id(task_id, step_id)
    if step == null or step.challenge == null:
        _on_character_task_operation_failed(character_uuid, "challenge", task_id, step_id, "当前步骤没有配置挑战.")
        return
    var slot_index := _character_slot_index_for_uuid(character_uuid)
    if slot_index < 0 or GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
        _on_character_task_operation_failed(character_uuid, "challenge", task_id, step_id, "缺少角色窗口, 无法准备任务挑战.")
        return
    if GMainWindow.main_window.has_next_battle_music_for_slot(slot_index) or gateway_client.is_npc_interaction_pending(character_uuid):
        _on_character_task_operation_failed(character_uuid, "challenge", task_id, step_id, "该角色正在等待挑战开战.")
        return
    # BGM只在客户端预选. 开战通知消费前保留预选状态, 成功响应不提前清除.
    GMainWindow.main_window.set_next_battle_music_for_slot(slot_index, step.challenge.battle_bgm_index)
    gateway_client.send_task_challenge(character_uuid, task_id, step_id)
    character_task_operation_state_changed.emit(character_uuid)

func get_character_task_operation_state(character_uuid: int) -> Dictionary:
    var slot_index := _character_slot_index_for_uuid(character_uuid)
    var waiting_for_battle := (
        slot_index >= 0 and GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window)
        and GMainWindow.main_window.has_next_battle_music_for_slot(slot_index)
    )
    return {
        "online": is_character_online(character_uuid),
        "in_combat": is_character_in_combat(character_uuid),
        "pending": waiting_for_battle or (
            gateway_client != null
            and is_instance_valid(gateway_client)
            and gateway_client.is_task_operation_pending(character_uuid)
        ),
    }

func _character_task_operation_blocked_message(character_uuid: int) -> String:
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        return "gateway 尚未登录, 无法操作任务."
    if not is_character_online(character_uuid):
        return "角色尚未上线, 无法操作任务."
    if is_character_in_combat(character_uuid):
        return "角色战斗中, 无法操作任务."
    if gateway_client.is_task_operation_pending(character_uuid):
        return "该角色已有任务操作正在等待服务端响应."
    return ""

func get_character_setting(character_uuid: int) -> Dictionary:
    var setting_data = character_setting_by_uuid.get(int(character_uuid))
    if setting_data is Dictionary:
        return (setting_data as Dictionary).duplicate()
    return _new_character_setting()

func get_character_team_state(character_uuid: int) -> Dictionary:
    var state_data = character_team_by_uuid.get(int(character_uuid))
    var state := _new_character_team_state() if not (state_data is Dictionary) else (state_data as Dictionary).duplicate()
    state["online"] = is_character_online(character_uuid)
    state["in_combat"] = is_character_in_combat(character_uuid)
    state["team_enabled"] = bool(get_character_setting(character_uuid).get("team_enabled", false))
    state["pending"] = (
        gateway_client != null
        and is_instance_valid(gateway_client)
        and gateway_client.is_character_team_operation_pending(character_uuid)
    )
    return state

func get_character_map_state(character_uuid: int) -> Dictionary:
    var state := _character_map_state_or_default(character_uuid)
    state["online"] = is_character_online(character_uuid)
    state["in_combat"] = is_character_in_combat(character_uuid)
    state["own_team_member"] = (state.get("own_team_character_list", []) as Array).size() > 1
    return state

func _character_map_state_or_default(character_uuid: int) -> Dictionary:
    var state_data = character_map_by_uuid.get(int(character_uuid))
    if state_data is Dictionary:
        var state := (state_data as Dictionary).duplicate()
        state["team_list"] = (state.get("team_list", []) as Array).duplicate()
        state["own_team_character_list"] = (state.get("own_team_character_list", []) as Array).duplicate()
        return state
    return _new_character_map_state()

func _new_character_map_state(map_id: int = 0, team_list: Array = []) -> Dictionary:
    return {
        "map_id": int(map_id),
        "team_list": team_list.duplicate(),
        "own_team_character_list": [],
        "pending_map_id": 0,
    }

func request_character_map_enter(character_uuid: int, map_id: int, task_id: int = 0, step_id: int = 0) -> void:
    character_uuid = int(character_uuid)
    map_id = int(map_id)
    if character_uuid <= 0:
        _on_character_map_enter_failed(character_uuid, map_id, GatewayClient.RESULT_LOCAL_FAILURE, "进入地图请求的角色 UUID 无效.")
        return
    if not CharacterMapCatalog.is_character_map(map_id):
        _on_character_map_enter_failed(character_uuid, map_id, GatewayClient.RESULT_LOCAL_FAILURE, "进入地图请求的地图无效.")
        return
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        _on_character_map_enter_failed(character_uuid, map_id, GatewayClient.RESULT_LOCAL_FAILURE, "gateway 尚未登录, 无法进入地图.")
        return
    if not is_character_online(character_uuid):
        _on_character_map_enter_failed(character_uuid, map_id, GatewayClient.RESULT_LOCAL_FAILURE, "角色尚未上线, 无法进入地图.")
        return
    if is_character_in_combat(character_uuid):
        _on_character_map_enter_failed(character_uuid, map_id, GatewayClient.RESULT_LOCAL_FAILURE, "角色战斗中, 无法进入地图.")
        return
    var state := _character_map_state_or_default(character_uuid)
    if int(state.get("pending_map_id", 0)) > 0:
        _on_character_map_enter_failed(character_uuid, map_id, GatewayClient.RESULT_LOCAL_FAILURE, "该角色已有进入地图请求正在等待服务端响应.")
        return
    state["pending_map_id"] = map_id
    character_map_by_uuid[character_uuid] = state
    gateway_client.send_character_map_enter(character_uuid, map_id, task_id, step_id)
    character_map_changed.emit(character_uuid)

func request_character_team_join(character_uuid: int, target_aid: int, target_character_uuid: int) -> void:
    var operation_case := int(GPB.CharacterTeamOperationReq.OperationCase.JOIN)
    if target_aid <= 0 or target_character_uuid <= 0:
        _on_character_team_operation_failed(character_uuid, operation_case, GatewayClient.RESULT_LOCAL_FAILURE, "队伍目标标识不完整.")
        return
    if _prepare_character_team_operation(character_uuid, operation_case):
        _pending_team_join_target_name_by_uuid[character_uuid] = _character_map_target_name(character_uuid, target_aid, target_character_uuid)
        gateway_client.send_character_team_join(character_uuid, target_aid, target_character_uuid)

func _character_map_target_name(character_uuid: int, target_aid: int, target_character_uuid: int) -> String:
    var state := _character_map_state_or_default(character_uuid)
    var identity := _map_character_identity(target_aid, target_character_uuid)
    var location := _find_map_character(state.get("team_list", []) as Array, identity)
    if location.x < 0:
        return ""
    var team = (state.get("team_list", []) as Array)[location.x]
    var info = (team.get_character_list() as Array)[location.y]
    var nick := str(info.get_nick()).strip_edges()
    return "未命名角色" if nick.is_empty() else nick

func request_character_team_leave(character_uuid: int) -> void:
    var operation_case := int(GPB.CharacterTeamOperationReq.OperationCase.LEAVE)
    if _prepare_character_team_operation(character_uuid, operation_case):
        gateway_client.send_character_team_leave(character_uuid)

func request_character_team_disband(character_uuid: int) -> void:
    var operation_case := int(GPB.CharacterTeamOperationReq.OperationCase.DISBAND)
    if _prepare_character_team_operation(character_uuid, operation_case):
        gateway_client.send_character_team_disband(character_uuid)

func request_character_team_kick(character_uuid: int, target_aid: int, target_character_uuid: int) -> void:
    var operation_case := int(GPB.CharacterTeamOperationReq.OperationCase.KICK)
    if target_aid <= 0 or target_character_uuid <= 0:
        _on_character_team_operation_failed(character_uuid, operation_case, GatewayClient.RESULT_LOCAL_FAILURE, "被踢成员标识不完整.")
        return
    if _prepare_character_team_operation(character_uuid, operation_case):
        gateway_client.send_character_team_kick(character_uuid, target_aid, target_character_uuid)

func _prepare_character_team_operation(character_uuid: int, operation_case: int) -> bool:
    character_uuid = int(character_uuid)
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        _on_character_team_operation_failed(character_uuid, operation_case, GatewayClient.RESULT_LOCAL_FAILURE, "gateway 尚未登录, 无法操作队伍.")
        return false
    if not is_character_online(character_uuid):
        _on_character_team_operation_failed(character_uuid, operation_case, GatewayClient.RESULT_LOCAL_FAILURE, "角色尚未上线, 无法操作队伍.")
        return false
    if is_character_in_combat(character_uuid) \
        and operation_case != int(GPB.CharacterTeamOperationReq.OperationCase.LEAVE):
        _on_character_team_operation_failed(character_uuid, operation_case, GatewayClient.RESULT_LOCAL_FAILURE, "角色战斗中, 无法操作队伍.")
        return false
    var state := get_character_team_state(character_uuid)
    state["error_message"] = ""
    character_team_by_uuid[character_uuid] = state
    character_team_changed.emit(character_uuid)
    return true

func set_pet_carry_status(character_uuid: int, pet_uuid: int, carry_status: int) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client):
        _show_pet_carry_status_failure(character_uuid, "缺少 GatewayClient, 无法修改宠物状态.")
        return
    gateway_client.send_pet_carry_status_set(character_uuid, pet_uuid, carry_status)

func deposit_pet_to_warehouse(character_uuid: int, pet_uuid: int) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client):
        _show_pet_warehouse_message(character_uuid, "缺少 GatewayClient, 无法将宠物存入仓库.", true)
        return
    gateway_client.send_pet_warehouse_deposit(character_uuid, pet_uuid)

func withdraw_pet_from_warehouse(character_uuid: int, pet_uuid: int) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client):
        _show_pet_warehouse_message(character_uuid, "缺少 GatewayClient, 无法从仓库取出宠物.", true)
        return
    gateway_client.send_pet_warehouse_withdraw(character_uuid, pet_uuid)

func set_pet_nick(character_uuid: int, pet_uuid: int, nick: String) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client):
        _show_pet_nick_message(character_uuid, "缺少 GatewayClient, 无法修改宠物昵称.", true)
        return
    gateway_client.send_pet_nick_set(character_uuid, pet_uuid, nick)

func set_pet_skill(character_uuid: int, pet_uuid: int, slot_index: int, skill_id: int) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        _on_pet_skill_set_failed(character_uuid, pet_uuid, slot_index, "gateway 尚未登录, 无法管理宠物技能.")
        return
    if not is_character_online(character_uuid):
        _on_pet_skill_set_failed(character_uuid, pet_uuid, slot_index, "角色尚未上线, 无法管理宠物技能.")
        return
    if is_character_in_combat(character_uuid):
        _on_pet_skill_set_failed(character_uuid, pet_uuid, slot_index, "角色战斗中, 无法管理宠物技能.")
        return
    if gateway_client.is_pet_skill_set_pending():
        _on_pet_skill_set_failed(character_uuid, pet_uuid, slot_index, "已有宠物技能请求正在处理.")
        return
    gateway_client.send_pet_skill_set(character_uuid, pet_uuid, slot_index, skill_id)

func is_pet_skill_set_pending(character_uuid: int = 0) -> bool:
    return (
        gateway_client != null
        and is_instance_valid(gateway_client)
        and gateway_client.is_pet_skill_set_pending(character_uuid)
    )

func synthesize_item(character_uuid: int, pet_uuid: int, material_list: Array) -> void:
    process_item(GatewayClient.PROCESSING_MODE_SYNTHESIS, character_uuid, pet_uuid, 0, material_list)

func process_item(mode: int, character_uuid: int, pet_uuid: int, equipment_uuid: int, material_list: Array) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client) or not gateway_client.is_authenticated():
        _on_item_processing_failed(mode, character_uuid, pet_uuid, "gateway 尚未登录, 无法加工.")
        return
    if not is_character_online(character_uuid):
        _on_item_processing_failed(mode, character_uuid, pet_uuid, "角色尚未上线, 无法加工.")
        return
    if is_character_in_combat(character_uuid):
        _on_item_processing_failed(mode, character_uuid, pet_uuid, "角色战斗中, 无法加工.")
        return
    if gateway_client.is_item_processing_pending():
        _on_item_processing_failed(mode, character_uuid, pet_uuid, "已有加工请求正在处理.")
        return
    match mode:
        GatewayClient.PROCESSING_MODE_SYNTHESIS:
            gateway_client.send_item_synthesis(character_uuid, pet_uuid, material_list)
        GatewayClient.PROCESSING_MODE_SKILL_ATTACH:
            gateway_client.send_equipment_skill_attach(character_uuid, pet_uuid, equipment_uuid, material_list)
        GatewayClient.PROCESSING_MODE_ELEMENT_ATTACH:
            gateway_client.send_equipment_element_attach(character_uuid, pet_uuid, equipment_uuid, material_list)
        _:
            _on_item_processing_failed(mode, character_uuid, pet_uuid, "加工模式无效.")

func is_item_synthesis_pending(character_uuid: int = 0) -> bool:
    return is_item_processing_pending(character_uuid)

func is_item_processing_pending(character_uuid: int = 0) -> bool:
    return (
        gateway_client != null
        and is_instance_valid(gateway_client)
        and gateway_client.is_item_processing_pending(character_uuid)
    )

func use_item(character_uuid: int, item_id: int, target_pet_uuid: int = 0) -> void:
    if gateway_client == null or not is_instance_valid(gateway_client):
        push_warning("缺少 GatewayClient, 无法使用道具.")
        return
    gateway_client.send_item_use(character_uuid, item_id, target_pet_uuid)

func purchase_shop_item(character_uuid: int, item_id: int, quantity: int) -> void:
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
    gateway_client.send_shop_purchase(character_uuid, item_id, quantity)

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

func _on_character_create_completed(slot_index: int, character_record) -> void:
    var apply_error := GRecord.apply_character_create(slot_index, character_record)
    if not apply_error.is_empty():
        push_warning(apply_error)
        character_create_failed.emit(apply_error)
        return
    var character_uuid := int(character_record.get_base().get_uuid())
    if not character_setting_by_uuid.has(character_uuid):
        character_setting_by_uuid[character_uuid] = _new_character_setting()
    character_create_completed.emit(GRecord.account_record)

func _on_character_create_failed(message: String) -> void:
    character_create_failed.emit(message)

func _on_character_online_completed(character_uuid: int, luck_state) -> void:
    var apply_error := GRecord.apply_character_online_luck_state(character_uuid, luck_state)
    if not apply_error.is_empty():
        push_warning(apply_error)
    var slot_index := _character_slot_index_for_uuid(character_uuid)
    var character_record = _character_record_at_slot(slot_index)
    character_runtime_by_uuid[character_uuid] = _new_character_runtime()
    character_map_by_uuid[character_uuid] = _new_character_map_state()
    character_team_by_uuid[character_uuid] = _new_character_team_state()
    character_mailbox_by_uuid[character_uuid] = _new_character_mailbox_state()
    if slot_index >= 0 and GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window):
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
    character_map_by_uuid.erase(character_uuid)
    character_team_by_uuid.erase(character_uuid)
    character_mailbox_by_uuid.erase(character_uuid)
    combat_developer_log_by_character_uuid.erase(character_uuid)
    combat_developer_log_changed.emit(character_uuid, "")
    character_runtime_changed.emit(character_uuid)
    _pending_team_join_target_name_by_uuid.erase(character_uuid)
    character_map_changed.emit(character_uuid)
    character_team_changed.emit(character_uuid)
    character_mailbox_changed.emit(character_uuid)
    character_offline_completed.emit(character_uuid)

func _on_character_offline_failed(character_uuid: int, message: String) -> void:
    character_offline_failed.emit(character_uuid, message)

func _on_character_setting_set_completed(character_uuid: int, action_case: int, enabled: bool) -> void:
    if character_uuid <= 0 or not character_setting_by_uuid.has(character_uuid):
        character_setting_set_failed.emit(character_uuid, "角色设置响应缺少当前登录会话中的有效角色.")
        return
    var setting: Dictionary = character_setting_by_uuid[character_uuid]
    if action_case == int(GPB.CharacterSettingSetRes.ActionCase.TEAM_ENABLED):
        setting["team_enabled"] = enabled
    elif action_case == int(GPB.CharacterSettingSetRes.ActionCase.DUEL_ENABLED):
        setting["duel_enabled"] = enabled
    character_setting_set_completed.emit(character_uuid)

func _on_character_setting_set_failed(character_uuid: int, message: String) -> void:
    character_setting_set_failed.emit(character_uuid, message)

func _on_character_map_snapshot_received(character_uuid: int, team_list: Array) -> void:
    if not is_character_online(character_uuid):
        return
    var state := _character_map_state_or_default(character_uuid)
    var list_error := _map_team_list_error(team_list)
    if not list_error.is_empty():
        push_warning("角色上线地图列表非法: %s" % list_error)
        state["map_id"] = 0
        state["team_list"] = []
        _show_character_floating_message(character_uuid, "地图角色列表数据异常.", MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
    else:
        state["team_list"] = team_list.duplicate()
    character_map_by_uuid[character_uuid] = state
    character_map_changed.emit(character_uuid)

func _on_character_map_enter_completed(character_uuid: int, map_id: int, team_list: Array) -> void:
    var state := _character_map_state_or_default(character_uuid)
    state["pending_map_id"] = 0
    var list_error := _map_team_list_error(team_list)
    if map_id == 0 and not team_list.is_empty():
        list_error = "0号地图不能包含地图角色列表."
    if not list_error.is_empty():
        push_warning("进入地图响应角色列表非法: %s" % list_error)
        state["map_id"] = 0
        state["team_list"] = []
        character_map_by_uuid[character_uuid] = state
        character_map_changed.emit(character_uuid)
        var message := "进入地图响应的角色列表数据异常."
        _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
        character_map_enter_failed.emit(character_uuid, map_id, message)
        return
    state["map_id"] = map_id
    state["team_list"] = team_list.duplicate()
    character_map_by_uuid[character_uuid] = state
    character_map_changed.emit(character_uuid)
    var success_message := "已离开当前地图."
    if map_id != 0:
        var display_name := CharacterMapCatalog.get_display_name(map_id)
        success_message = "已进入地图." if display_name.is_empty() else "已进入%s." % display_name
    _show_character_floating_message(character_uuid, success_message, MainWindow.FLOATING_MESSAGE_ITEM_ACQUIRED_COLOR)
    character_map_enter_completed.emit(character_uuid, map_id, team_list)

func _on_character_map_enter_failed(character_uuid: int, map_id: int, result_id: int, message: String) -> void:
    var state := _character_map_state_or_default(character_uuid)
    var request_still_pending := (
        gateway_client != null
        and is_instance_valid(gateway_client)
        and gateway_client.is_character_map_enter_pending(character_uuid)
    )
    if not request_still_pending:
        state["pending_map_id"] = 0
    if result_id in [GatewayClient.RESULT_INTERNAL, GatewayClient.RESULT_UNCERTAIN]:
        state["map_id"] = 0
        state["team_list"] = []
    if character_uuid > 0 and (character_map_by_uuid.has(character_uuid) or is_character_online(character_uuid)):
        character_map_by_uuid[character_uuid] = state
        character_map_changed.emit(character_uuid)
    push_warning(message)
    _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
    character_map_enter_failed.emit(character_uuid, map_id, message)

func _on_character_map_event_received(character_uuid: int, event) -> void:
    if not is_character_online(character_uuid):
        return
    var state := _character_map_state_or_default(character_uuid)
    if not CharacterMapCatalog.is_character_map(int(state.get("map_id", 0))):
        push_warning("忽略不在可进入地图中的角色事件: character:%d." % character_uuid)
        return
    var viewer_aid := 0 if GRecord.account_record == null else int(GRecord.account_record.get_aid())
    var apply_error := _apply_character_map_event(state, event, viewer_aid, character_uuid)
    if not apply_error.is_empty():
        push_warning("应用地图角色事件失败: character:%d %s" % [character_uuid, apply_error])
        return
    character_map_by_uuid[character_uuid] = state
    character_map_changed.emit(character_uuid)

func _apply_character_map_event(
    state: Dictionary,
    event,
    viewer_aid: int = 0,
    viewer_character_uuid: int = 0,
) -> String:
    if event == null:
        return "事件为空."
    var team_list := state.get("team_list", []) as Array
    var own_team_character_list := (state.get("own_team_character_list", []) as Array).duplicate()
    var viewer_identity := _map_character_identity(viewer_aid, viewer_character_uuid)
    var own_team_changed := false
    match int(event.get_event_case()):
        GPB.CharacterMapEventNotify.EventCase.MAP_JOIN:
            var joined_team = event.get_map_join()
            var team_error := _map_team_error(joined_team)
            if not team_error.is_empty():
                return team_error
            for info in joined_team.get_character_list():
                var identity := _map_character_info_identity(info)
                if _find_map_character(team_list, identity).x >= 0:
                    return "加入事件包含已存在角色."
            team_list.append(joined_team)
        GPB.CharacterMapEventNotify.EventCase.MAP_LEAVE:
            var leave_identity := _map_character_key_identity(event.get_map_leave())
            var leave_location := _find_map_character(team_list, leave_identity)
            if leave_location.x < 0 or leave_location.y != 0:
                return "离开事件未命中第一层角色."
            team_list.remove_at(leave_location.x)
        GPB.CharacterMapEventNotify.EventCase.TEAM_JOIN:
            var joined_team = event.get_team_join()
            var joined_team_error := _map_team_error(joined_team)
            if not joined_team_error.is_empty():
                return joined_team_error
            var joined_character_list := joined_team.get_character_list() as Array
            if joined_character_list.size() <= 1:
                return "队伍加入事件没有完整队伍."
            var joined_identity_set := _map_character_list_identity_set(joined_character_list)
            _remove_map_teams_with_identities(team_list, joined_identity_set)
            if not viewer_identity.is_empty() and joined_identity_set.has(viewer_identity):
                own_team_character_list = joined_character_list.duplicate()
                own_team_changed = true
            else:
                team_list.append(joined_team)
        GPB.CharacterMapEventNotify.EventCase.TEAM_LEAVE:
            var member_identity := _map_character_key_identity(event.get_team_leave())
            var own_member_index := _find_map_character_info_index(own_team_character_list, member_identity)
            if own_member_index >= 0:
                own_team_changed = true
                var leaving_member_info = own_team_character_list[own_member_index]
                own_team_character_list.remove_at(own_member_index)
                if member_identity == viewer_identity:
                    var remaining_identity_set := _map_character_list_identity_set(own_team_character_list)
                    _remove_map_teams_with_identities(team_list, remaining_identity_set)
                    if not own_team_character_list.is_empty():
                        team_list.append(_map_team_from_character_list(own_team_character_list))
                    own_team_character_list = []
                else:
                    _remove_map_teams_with_identities(team_list, {member_identity: true})
                    team_list.append(_map_team_from_character_list([leaving_member_info]))
                    if own_team_character_list.size() <= 1:
                        own_team_character_list = []
            else:
                var member_location := _find_map_character(team_list, member_identity)
                if member_location.x < 0 or member_location.y <= 0:
                    return "离队事件未命中队员."
                var member_team = team_list[member_location.x]
                var member_list := member_team.get_character_list() as Array
                var member_info = member_list[member_location.y]
                member_list.remove_at(member_location.y)
                team_list.append(_map_team_from_character_list([member_info]))
        GPB.CharacterMapEventNotify.EventCase.TEAM_DISBAND:
            var leader_identity := _map_character_key_identity(event.get_team_disband())
            var own_leader_identity := "" if own_team_character_list.is_empty() else _map_character_info_identity(own_team_character_list[0])
            if not leader_identity.is_empty() and leader_identity == own_leader_identity:
                own_team_changed = true
                var disbanded_identity_set := _map_character_list_identity_set(own_team_character_list)
                _remove_map_teams_with_identities(team_list, disbanded_identity_set)
                for member_info in own_team_character_list:
                    if _map_character_info_identity(member_info) != viewer_identity:
                        team_list.append(_map_team_from_character_list([member_info]))
                own_team_character_list = []
            else:
                var leader_location := _find_map_character(team_list, leader_identity)
                if leader_location.x < 0 or leader_location.y != 0:
                    return "解散事件未命中队长."
                var disbanded_team = team_list[leader_location.x]
                var disbanded_members := (disbanded_team.get_character_list() as Array).duplicate()
                if disbanded_members.size() <= 1:
                    return "解散事件命中的分组不是队伍."
                team_list.remove_at(leader_location.x)
                for member_info in disbanded_members:
                    team_list.append(_map_team_from_character_list([member_info]))
        GPB.CharacterMapEventNotify.EventCase.CHARACTER_UPDATE:
            var updated_info = event.get_character_update()
            var updated_identity := _map_character_info_identity(updated_info)
            if updated_identity.is_empty():
                return "角色更新事件身份无效."
            var own_update_index := _find_map_character_info_index(own_team_character_list, updated_identity)
            if own_update_index >= 0:
                own_team_character_list[own_update_index] = updated_info
            else:
                var update_location := _find_map_character(team_list, updated_identity)
                if update_location.x < 0:
                    return "角色更新事件未命中现有角色."
                var updated_team = team_list[update_location.x]
                (updated_team.get_character_list() as Array)[update_location.y] = updated_info
        _:
            return "事件类型无效."
    state["team_list"] = team_list
    state["own_team_character_list"] = own_team_character_list
    if own_team_changed and viewer_character_uuid > 0:
        _on_character_team_changed(viewer_character_uuid)
    return ""

func _map_team_list_error(team_list: Array) -> String:
    var identity_set: Dictionary = {}
    for team in team_list:
        var team_error := _map_team_error(team)
        if not team_error.is_empty():
            return team_error
        for info in team.get_character_list():
            var identity := _map_character_info_identity(info)
            if identity_set.has(identity):
                return "角色在地图列表中重复."
            identity_set[identity] = true
    return ""

func _map_team_error(team) -> String:
    if team == null:
        return "地图分组为空."
    var character_list := team.get_character_list() as Array
    if character_list.is_empty():
        return "地图分组没有角色."
    if character_list.size() > 5:
        return "地图分组角色数量超过队伍上限."
    var identity_set: Dictionary = {}
    for info in character_list:
        var identity := _map_character_info_identity(info)
        if identity.is_empty():
            return "地图角色身份无效."
        if identity_set.has(identity):
            return "地图分组内角色重复."
        identity_set[identity] = true
    return ""

func _map_character_list_identity_set(character_list: Array) -> Dictionary:
    var identity_set: Dictionary = {}
    for info in character_list:
        var identity := _map_character_info_identity(info)
        if not identity.is_empty():
            identity_set[identity] = true
    return identity_set

func _remove_map_teams_with_identities(team_list: Array, identity_set: Dictionary) -> void:
    if identity_set.is_empty():
        return
    for team_index in range(team_list.size() - 1, -1, -1):
        var team = team_list[team_index]
        if team == null:
            continue
        for info in team.get_character_list():
            if identity_set.has(_map_character_info_identity(info)):
                team_list.remove_at(team_index)
                break

func _map_team_from_character_list(character_list: Array):
    var team = GPB.CharacterMapTeam.new()
    for info in character_list:
        team.get_character_list().append(info)
    return team

func _find_map_character_info_index(character_list: Array, identity: String) -> int:
    if identity.is_empty():
        return -1
    for index in range(character_list.size()):
        if _map_character_info_identity(character_list[index]) == identity:
            return index
    return -1

func _find_map_character(team_list: Array, identity: String) -> Vector2i:
    if identity.is_empty():
        return Vector2i(-1, -1)
    for team_index in range(team_list.size()):
        var team = team_list[team_index]
        if team == null:
            continue
        var character_list := team.get_character_list() as Array
        for member_index in range(character_list.size()):
            if _map_character_info_identity(character_list[member_index]) == identity:
                return Vector2i(team_index, member_index)
    return Vector2i(-1, -1)

func _map_character_info_identity(info) -> String:
    if info == null:
        return ""
    return _map_character_key_identity(info.get_character())

func _map_character_key_identity(key) -> String:
    if key == null:
        return ""
    return _map_character_identity(int(key.get_aid()), int(key.get_character_uuid()))

func _map_character_identity(aid: int, character_uuid: int) -> String:
    if aid <= 0 or character_uuid <= 0:
        return ""
    return "%d:%d" % [aid, character_uuid]

func _on_character_team_operation_completed(character_uuid: int, operation: int) -> void:
    var target_name := str(_pending_team_join_target_name_by_uuid.get(character_uuid, "")).strip_edges()
    _pending_team_join_target_name_by_uuid.erase(character_uuid)
    var state := get_character_team_state(character_uuid)
    state["error_message"] = ""
    character_team_by_uuid[character_uuid] = state
    character_team_changed.emit(character_uuid)
    if operation == int(GPB.CharacterTeamOperationReq.OperationCase.JOIN):
        var success_message := "已加入目标队伍." if target_name.is_empty() else "已加入%s的队伍." % target_name
        _show_character_floating_message(character_uuid, success_message, MainWindow.FLOATING_MESSAGE_ITEM_ACQUIRED_COLOR)

func _on_character_team_operation_failed(character_uuid: int, operation: int, result_id: int, message: String) -> void:
    _pending_team_join_target_name_by_uuid.erase(character_uuid)
    var display_message := _character_team_operation_failure_message(operation, result_id, message)
    var state := get_character_team_state(character_uuid)
    state["error_message"] = display_message
    character_team_by_uuid[character_uuid] = state
    character_team_changed.emit(character_uuid)
    push_warning(display_message)
    if operation == int(GPB.CharacterTeamOperationReq.OperationCase.JOIN):
        _show_character_floating_message(character_uuid, display_message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)

func _character_team_operation_failure_message(operation: int, result_id: int, message: String) -> String:
    if operation != int(GPB.CharacterTeamOperationReq.OperationCase.JOIN):
        return message
    match result_id:
        GatewayClient.RESULT_INVALID_ARGUMENT:
            return "加入队伍失败, 目标角色无效."
        GatewayClient.RESULT_NOT_FOUND:
            return "加入队伍失败, 目标角色当前不可用."
        GatewayClient.RESULT_RESOURCE_EXHAUSTED:
            return "加入队伍失败, 目标队伍已满."
        GatewayClient.RESULT_FAILED_PRECONDITION:
            return "加入队伍失败, 当前角色已在队伍中或当前状态不允许加入."
        GatewayClient.RESULT_INTERNAL:
            return "加入队伍失败, 服务器内部错误."
        GatewayClient.RESULT_UNCERTAIN:
            return "加入队伍结果无法确认, 请等待地图和队伍状态同步."
        GatewayClient.RESULT_LOCAL_FAILURE:
            return message
        _:
            return "加入队伍失败, 服务端拒绝请求."

func _on_character_team_changed(character_uuid: int) -> void:
    if character_uuid <= 0 or not character_team_by_uuid.has(character_uuid):
        return
    var state := get_character_team_state(character_uuid)
    state["change_serial"] = int(state.get("change_serial", 0)) + 1
    state["error_message"] = ""
    character_team_by_uuid[character_uuid] = state
    character_team_changed.emit(character_uuid)

func _on_character_attribute_add_completed(character_uuid: int, attribute_type: int) -> void:
    character_attribute_add_completed.emit(character_uuid, attribute_type)

func _on_character_attribute_add_failed(character_uuid: int, message: String) -> void:
    push_warning(message)
    _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
    character_attribute_add_failed.emit(character_uuid, message)

func _on_character_attribute_reset_completed(character_uuid: int) -> void:
    character_attribute_reset_completed.emit(character_uuid)

func _on_character_attribute_reset_failed(character_uuid: int, message: String) -> void:
    push_warning(message)
    _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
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

func _on_character_combat_equipment_changed(character_uuid: int, change) -> void:
    var apply_error := GRecord.apply_character_combat_equipment_changed(character_uuid, change)
    if not apply_error.is_empty():
        push_error("应用战斗换装通知失败: %s" % apply_error)

func _on_character_equipment_replace_failed(character_uuid: int, message: String) -> void:
    push_warning(message)
    _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
    character_equipment_replace_failed.emit(character_uuid, message)


# GTray 只负责把网络成功增量交给权威档案入口, GRecord 应用成功后会单独发出跨模块信号.
func _on_pet_carry_status_set_completed(character_uuid: int, change_list: Array) -> void:
    # 成功响应携带本次原子状态增量, 统一交由GRecord校验并应用.
    var apply_error := GRecord.apply_pet_carry_status_changes(character_uuid, change_list)
    if not apply_error.is_empty():
        _show_pet_carry_status_failure(character_uuid, apply_error)

func _on_pet_warehouse_deposit_completed(character_uuid: int, pet_uuid: int) -> void:
    var apply_error := GRecord.apply_pet_warehouse_deposit(character_uuid, pet_uuid)
    if not apply_error.is_empty():
        _show_pet_warehouse_message(character_uuid, apply_error, true)
        return
    _show_pet_warehouse_message(character_uuid, "宠物已存入仓库.")

func _on_pet_warehouse_withdraw_completed(character_uuid: int, pet_uuid: int) -> void:
    var apply_error := GRecord.apply_pet_warehouse_withdraw(character_uuid, pet_uuid)
    if not apply_error.is_empty():
        _show_pet_warehouse_message(character_uuid, apply_error, true)
        return
    _show_pet_warehouse_message(character_uuid, "宠物已从仓库取出.")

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
        _show_pet_nick_message(character_uuid, apply_error, true)
        return
    var message := "宠物昵称已清除." if nick.is_empty() else "宠物昵称修改成功."
    _show_pet_nick_message(character_uuid, message)

func _on_pet_skill_set_completed(response) -> void:
    if response == null:
        _on_pet_skill_set_failed(0, 0, -1, "宠物技能成功响应为空.")
        return
    var character_uuid := int(response.get_character_uuid())
    var pet_uuid := int(response.get_pet_uuid())
    var slot_index := int(response.get_slot_index())
    var skill_id := int(response.get_skill_id())
    var apply_error := GRecord.apply_pet_skill_set(response)
    if not apply_error.is_empty():
        _on_pet_skill_set_failed(character_uuid, pet_uuid, slot_index, apply_error)
        return
    var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(skill_id)
    var cost_text := "免费" if skill_id == 0 else GCfgMgr.store_config.format_costs(store_entry)
    var message := "宠物技能已遗忘." if skill_id == 0 else "宠物已学习技能“%s”, 消耗 %s." % [GCfgMgr.skill.get_by_id(skill_id).name, cost_text]
    _show_character_floating_message(character_uuid, message)
    pet_skill_set_completed.emit(character_uuid, pet_uuid, slot_index, skill_id, cost_text)

func _on_pet_skill_set_failed(character_uuid: int, pet_uuid: int, slot_index: int, message: String) -> void:
    push_warning(message)
    _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
    pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, message)

func _on_item_synthesis_completed(response) -> void:
    if response == null:
        _on_item_synthesis_failed(0, 0, "加工成功响应为空.")
        return
    var character_uuid := int(response.get_character_uuid())
    var pet_uuid := int(response.get_pet_uuid())
    item_synthesis_completed.emit(character_uuid, pet_uuid, response)
    item_processing_completed.emit(GatewayClient.PROCESSING_MODE_SYNTHESIS, character_uuid, pet_uuid, response)

func _on_item_synthesis_failed(character_uuid: int, pet_uuid: int, message: String) -> void:
    push_warning(message)
    _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
    item_synthesis_failed.emit(character_uuid, pet_uuid, message)
    item_processing_failed.emit(GatewayClient.PROCESSING_MODE_SYNTHESIS, character_uuid, pet_uuid, message)

func _on_equipment_skill_attach_completed(response) -> void:
    _emit_equipment_attachment_completed(GatewayClient.PROCESSING_MODE_SKILL_ATTACH, response)

func _on_equipment_element_attach_completed(response) -> void:
    _emit_equipment_attachment_completed(GatewayClient.PROCESSING_MODE_ELEMENT_ATTACH, response)

func _emit_equipment_attachment_completed(mode: int, response) -> void:
    if response == null:
        _on_item_processing_failed(mode, 0, 0, "装备附加成功响应为空.")
        return
    item_processing_completed.emit(mode, int(response.get_character_uuid()), int(response.get_pet_uuid()), response)

func _on_equipment_skill_attach_failed(character_uuid: int, pet_uuid: int, message: String) -> void:
    _on_item_processing_failed(GatewayClient.PROCESSING_MODE_SKILL_ATTACH, character_uuid, pet_uuid, message)

func _on_equipment_element_attach_failed(character_uuid: int, pet_uuid: int, message: String) -> void:
    _on_item_processing_failed(GatewayClient.PROCESSING_MODE_ELEMENT_ATTACH, character_uuid, pet_uuid, message)

func _on_item_processing_failed(mode: int, character_uuid: int, pet_uuid: int, message: String) -> void:
    push_warning(message)
    _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
    item_processing_failed.emit(mode, character_uuid, pet_uuid, message)

func _on_shop_purchase_completed(response) -> void:
    if response == null:
        _on_shop_purchase_protocol_error(0, "商店购买成功响应为空.")
        return
    var character_uuid := int(response.get_character_uuid())
    var apply_error: String = GRecord.apply_shop_purchase(response)
    if not apply_error.is_empty():
        _on_shop_purchase_protocol_error(character_uuid, apply_error)
        return
    var item_id := int(response.get_item_id())
    var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(item_id)
    shop_purchase_completed.emit(
        character_uuid,
        item_id,
        int(response.get_item_count()),
        int(response.get_quantity()),
        GCfgMgr.store_config.format_costs(store_entry, int(response.get_quantity())),
        _format_equipment_name_counts(_equipment_name_count_map(response.get_equipment_record_list())),
    )

func _on_shop_purchase_failed(character_uuid: int, message: String, _protocol_error: bool) -> void:
    shop_purchase_failed.emit(character_uuid, message)

func _on_npc_interaction_completed(_response) -> void:
    pass

func _on_npc_interaction_failed(character_uuid: int, _npc_entity_id: int, _option_id: int, _result_id: int, message: String) -> void:
    var slot_index := _character_slot_index_for_uuid(character_uuid)
    if slot_index >= 0 and GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window):
        GMainWindow.main_window.clear_next_battle_music_for_slot(slot_index)
    push_warning(message)
    _show_character_floating_message(character_uuid, message)

func _on_shop_purchase_protocol_error(character_uuid: int, message: String) -> void:
    push_warning(message)
    _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)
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
    _show_pet_acquired_message(character_uuid, acquired_pet_name_list)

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

func _show_pet_acquired_message(character_uuid: int, acquired_pet_name_list: Array[String]) -> void:
    if acquired_pet_name_list.is_empty():
        return
    _show_character_floating_message(
        character_uuid,
        "获得宠物: %s" % ", ".join(acquired_pet_name_list),
        MainWindow.FLOATING_MESSAGE_ITEM_ACQUIRED_COLOR
    )

func _on_character_item_changed(character_uuid: int, item_count_map: Dictionary) -> void:
    var acquired_item_count_map := _character_item_acquired_count_map(character_uuid, item_count_map)
    var apply_error := GRecord.apply_character_item_changed(character_uuid, item_count_map)
    if not apply_error.is_empty():
        push_warning(apply_error)
        return
    _show_item_acquired_message(character_uuid, acquired_item_count_map)

func _on_character_task_changed(character_uuid: int, changed_task_record_map: Dictionary) -> void:
    var apply_error := GRecord.apply_character_task_changed(character_uuid, changed_task_record_map)
    if not apply_error.is_empty():
        push_warning(apply_error)
        return
    var changed_task_id_list: Array[int] = []
    changed_task_id_list.assign(changed_task_record_map.keys())
    changed_task_id_list.sort()
    character_task_changed.emit(character_uuid, changed_task_id_list)

func _on_character_container_changed(character_uuid: int, item_bag, used_uuid: int) -> void:
    var acquired_equipment_count_map := _character_equipment_acquired_count_map(character_uuid, item_bag)
    var apply_error := GRecord.apply_character_container_changed(character_uuid, item_bag, used_uuid)
    if not apply_error.is_empty():
        push_warning(apply_error)
        return
    _show_equipment_acquired_message(character_uuid, acquired_equipment_count_map)

func _on_character_pet_removed(character_uuid: int, removed_pet_uuid_list: Array) -> void:
    var apply_error := GRecord.apply_character_pet_removed(character_uuid, removed_pet_uuid_list)
    if not apply_error.is_empty():
        push_warning(apply_error)

func _on_task_accept_completed(character_uuid: int, task_id: int) -> void:
    character_task_operation_state_changed.emit(character_uuid)
    character_task_operation_completed.emit(character_uuid, "accept", task_id, 0)

func _on_task_accept_failed(character_uuid: int, task_id: int, _result_id: int, message: String) -> void:
    _on_character_task_operation_failed(character_uuid, "accept", task_id, 0, message)

func _on_task_submit_completed(character_uuid: int, task_id: int, step_id: int) -> void:
    character_task_operation_state_changed.emit(character_uuid)
    character_task_operation_completed.emit(character_uuid, "submit", task_id, step_id)

func _on_task_submit_failed(character_uuid: int, task_id: int, step_id: int, _result_id: int, message: String) -> void:
    _on_character_task_operation_failed(character_uuid, "submit", task_id, step_id, message)

func _on_task_reward_claim_completed(character_uuid: int, task_id: int, step_id: int) -> void:
    character_task_operation_state_changed.emit(character_uuid)
    character_task_operation_completed.emit(character_uuid, "claim", task_id, step_id)

func _on_task_reward_claim_failed(character_uuid: int, task_id: int, step_id: int, _result_id: int, message: String) -> void:
    _on_character_task_operation_failed(character_uuid, "claim", task_id, step_id, message)

func _on_task_challenge_completed(character_uuid: int, task_id: int, step_id: int) -> void:
    character_task_operation_state_changed.emit(character_uuid)
    character_task_operation_completed.emit(character_uuid, "challenge", task_id, step_id)

func _on_task_challenge_failed(character_uuid: int, task_id: int, step_id: int, _result_id: int, message: String) -> void:
    var slot_index := _character_slot_index_for_uuid(character_uuid)
    if slot_index >= 0 and GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window):
        GMainWindow.main_window.clear_next_battle_music_for_slot(slot_index)
    _on_character_task_operation_failed(character_uuid, "challenge", task_id, step_id, message)

func _on_character_task_operation_failed(character_uuid: int, operation: String, task_id: int, step_id: int, message: String) -> void:
    character_task_operation_state_changed.emit(character_uuid)
    character_task_operation_failed.emit(character_uuid, operation, task_id, step_id, message)
    _show_character_floating_message(character_uuid, message, MainWindow.FLOATING_MESSAGE_ERROR_COLOR)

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

func _show_item_acquired_message(character_uuid: int, acquired_item_count_map: Dictionary) -> void:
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

    _show_character_floating_message(
        character_uuid,
        "获得道具: %s" % ", ".join(item_text_list),
        MainWindow.FLOATING_MESSAGE_ITEM_ACQUIRED_COLOR
    )

# 完整背包通知携带全部装备实例, 以新增UUID为准统计本次获得的装备, 避免仓库移动或已有实例重复飘字.
func _character_equipment_acquired_count_map(character_uuid: int, item_bag) -> Dictionary:
    var slot_index := _character_slot_index_for_uuid(character_uuid)
    var character_record = _character_record_at_slot(slot_index)
    if character_record == null or character_record.get_item_bag() == null or item_bag == null:
        return {}
    var current_equipment_map: Dictionary = character_record.get_item_bag().get_equipment_record_map()
    var acquired_records: Array = []
    for raw_equipment_uuid in item_bag.get_equipment_record_map():
        var equipment_uuid := int(raw_equipment_uuid)
        if current_equipment_map.has(equipment_uuid):
            continue
        var equipment_record = item_bag.get_equipment_record_map()[raw_equipment_uuid]
        if equipment_record == null:
            continue
        acquired_records.append(equipment_record)
    return _equipment_name_count_map(acquired_records)

func _equipment_name_count_map(equipment_records: Array) -> Dictionary:
    var name_count_map: Dictionary = {}
    for equipment_record in equipment_records:
        if equipment_record == null:
            continue
        var item_id := int(equipment_record.get_asset_id())
        var item_entry: ConfigItem.Entry = GCfgMgr.item_config.get_by_id(item_id)
        var display_name := (
            "装备 %d" % item_id
            if item_entry == null
            else item_entry.get_instance_display_name(equipment_record)
        )
        name_count_map[display_name] = int(name_count_map.get(display_name, 0)) + 1
    return name_count_map

func _format_equipment_name_counts(name_count_map: Dictionary) -> String:
    var display_names: Array[String] = []
    display_names.assign(name_count_map.keys())
    display_names.sort()
    var equipment_text_list: Array[String] = []
    for display_name in display_names:
        var count := int(name_count_map[display_name])
        equipment_text_list.append(display_name if count == 1 else "%s x%d" % [display_name, count])
    return ", ".join(equipment_text_list)

func _show_equipment_acquired_message(character_uuid: int, acquired_equipment_count_map: Dictionary) -> void:
    if acquired_equipment_count_map.is_empty():
        return
    _show_character_floating_message(
        character_uuid,
        "获得装备: %s" % _format_equipment_name_counts(acquired_equipment_count_map),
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

func _show_character_floating_message(character_uuid: int, message: String, color: Color = MainWindow.FLOATING_MESSAGE_ERROR_COLOR) -> void:
    if GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
        return
    var slot_index := _character_slot_index_for_uuid(character_uuid)
    if GMainWindow.main_window.has_method("show_floating_message_for_slot"):
        GMainWindow.main_window.call("show_floating_message_for_slot", slot_index, message, color)
        return
    GMainWindow.main_window.call("show_floating_message", message, color)

func _show_pet_carry_status_failure(character_uuid: int, message: String) -> void:
    push_warning(message)
    _show_character_floating_message(character_uuid, message)

func _show_pet_warehouse_message(character_uuid: int, message: String, warning: bool = false) -> void:
    if warning:
        push_warning(message)
    _show_character_floating_message(character_uuid, message)

func _show_pet_nick_message(character_uuid: int, message: String, warning: bool = false) -> void:
    if warning:
        push_warning(message)
    _show_character_floating_message(character_uuid, message)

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
    character_map_by_uuid.clear()
    character_setting_by_uuid.clear()
    character_team_by_uuid.clear()
    character_mailbox_by_uuid.clear()
    character_setting_session_reset.emit()
    character_team_changed.emit(0)
    character_map_changed.emit(0)
    character_attribute_add_session_reset.emit()
    _pending_team_join_target_name_by_uuid.clear()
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

func _game_scene_for_character(character_uuid: int) -> Node:
    if GMainWindow.main_window == null or not is_instance_valid(GMainWindow.main_window):
        return null
    var slot_index := _character_slot_index_for_uuid(character_uuid)
    if slot_index < 0:
        return null
    return GMainWindow.main_window.game_scene_for_slot(slot_index)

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

func _new_character_team_state() -> Dictionary:
    return {
        "change_serial": 0,
        "error_message": "",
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
