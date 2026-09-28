class_name GatewayClient
extends Node

const Proto := preload("res://proto/sa.pb.gd")

# GatewayClient 负责桌面端和 gateway 的 TCP 协议会话.
# gateway 使用 xlib 24 字节小端包头: Length, MessageID, SessionID, ResultID, Key.
# SessionID 是保留字段, 当前收发固定为 0, 客户端只按消息 ID 和包体业务标识处理消息.
# 这里统一处理账号、角色、资产、GM 命令和战斗协议收发; 具体业务数据仍由 GPB 生成协议类承载.
signal auth_succeeded(session: Dictionary)
signal auth_failed(message: String)
signal gateway_disconnected(message: String)
signal gateway_error(message_id: int, result_id: int, message: String)
signal character_create_completed(slot_index: int, character_record)
signal character_create_failed(message: String)
signal character_online_completed(character_uuid: int, luck_state)
signal character_online_failed(character_uuid: int, message: String)
signal character_offline_completed(character_uuid: int)
signal character_offline_failed(character_uuid: int, message: String)
signal character_setting_set_completed(character_uuid: int, action_case: int, enabled: bool)
signal character_setting_set_failed(character_uuid: int, message: String)
signal character_map_enter_completed(character_uuid: int, map_id: int, team_list: Array)
signal character_map_enter_failed(character_uuid: int, map_id: int, result_id: int, message: String)
signal character_map_snapshot_received(character_uuid: int, team_list: Array)
signal character_map_event_received(character_uuid: int, event)
signal map_movement_snapshot_received(character_uuid: int, map_id: int, movement)
signal move_path_accepted(character_uuid: int, movement)
signal move_path_rejected(character_uuid: int, movement)
signal entity_move_received(character_uuid: int, event)
signal move_sync_received(character_uuid: int, event)
signal entity_stop_received(character_uuid: int, event)
signal teleport_received(character_uuid: int, event)
signal character_team_operation_completed(character_uuid: int, operation_case: int)
signal character_team_operation_failed(character_uuid: int, operation_case: int, result_id: int, message: String)
signal character_attribute_add_completed(character_uuid: int, attribute_type: int)
signal character_attribute_add_failed(character_uuid: int, message: String)
signal character_attribute_reset_completed(character_uuid: int)
signal character_attribute_reset_failed(character_uuid: int, message: String)
signal character_equipment_replace_completed(response)
signal character_combat_equipment_changed(character_uuid: int, change)
signal character_equipment_replace_failed(character_uuid: int, message: String)
signal character_effective_attribute_received(effective_attribute)
signal pet_carry_status_set_completed(character_uuid: int, change_list: Array)
signal pet_warehouse_deposit_completed(character_uuid: int, pet_uuid: int)
signal pet_warehouse_withdraw_completed(character_uuid: int, pet_uuid: int)
signal item_warehouse_deposit_completed(character_uuid: int, item_id: int, count: int, equipment_uuid: int)
signal item_warehouse_withdraw_completed(character_uuid: int, item_id: int, count: int, equipment_uuid: int)
signal pet_nick_set_completed(character_uuid: int, pet_uuid: int, nick: String)
signal pet_skill_set_completed(response)
signal pet_skill_set_failed(character_uuid: int, pet_uuid: int, slot_index: int, message: String)
signal item_use_completed(character_uuid: int, item_id: int, target_pet_uuid: int)
signal item_synthesis_completed(response)
signal item_synthesis_failed(character_uuid: int, pet_uuid: int, message: String)
signal equipment_skill_attach_completed(response)
signal equipment_skill_attach_failed(character_uuid: int, pet_uuid: int, message: String)
signal equipment_element_attach_completed(response)
signal equipment_element_attach_failed(character_uuid: int, pet_uuid: int, message: String)
signal shop_purchase_completed(response)
signal shop_purchase_failed(character_uuid: int, message: String, protocol_error: bool)
signal npc_interaction_completed(response)
signal npc_interaction_failed(character_uuid: int, npc_entity_id: int, option_id: int, result_id: int, message: String)
signal gm_command_completed(character_uuid: int, result: Dictionary)
signal gm_command_failed(character_uuid: int, message: String)
signal character_mailbox_get_completed(character_uuid: int, mailbox_record)
signal character_mailbox_get_failed(character_uuid: int, message: String)
signal character_mail_read_completed(character_uuid: int, mail_uuid: int)
signal character_mail_read_failed(character_uuid: int, mail_uuid: int, result_id: int, message: String)
signal character_mail_delete_completed(character_uuid: int, mail_uuid: int)
signal character_mail_delete_failed(character_uuid: int, mail_uuid: int, result_id: int, message: String)
signal character_system_mail_received(character_uuid: int, mail_record)
signal character_container_changed(character_uuid: int, item_bag, used_uuid: int)
signal character_pet_removed(character_uuid: int, removed_pet_uuid_list: Array)
signal character_base_changed(character_base_record)
signal character_pet_changed(character_uuid: int, pet_record_list: Array)
signal character_item_changed(character_uuid: int, item_count_map: Dictionary)
signal character_task_changed(character_uuid: int, changed_task_record_map: Dictionary)
signal task_accept_completed(character_uuid: int, task_id: int)
signal task_accept_failed(character_uuid: int, task_id: int, result_id: int, message: String)
signal task_submit_completed(character_uuid: int, task_id: int, step_id: int)
signal task_submit_failed(character_uuid: int, task_id: int, step_id: int, result_id: int, message: String)
signal task_reward_claim_completed(character_uuid: int, task_id: int, step_id: int)
signal task_reward_claim_failed(character_uuid: int, task_id: int, step_id: int, result_id: int, message: String)
signal task_challenge_completed(character_uuid: int, task_id: int, step_id: int)
signal task_challenge_failed(character_uuid: int, task_id: int, step_id: int, result_id: int, message: String)
signal auto_encounter_set_failed(character_uuid: int, message: String)
signal auto_encounter_state_changed(character_uuid: int, enabled: bool, server_timestamp_ms: int)
signal combat_started(character_uuid: int, battle_start)
signal combat_round_action_accepted(character_uuid: int, battle_id: String, round_number: int, unit_key)
signal combat_round_result(character_uuid: int, result)

const HEADER_SIZE := 24
const MAX_PACKET_SIZE := 65535
const CONNECT_TIMEOUT_SECONDS := 8.0
const HEARTBEAT_INTERVAL_SECONDS := 10.0

const MSG_ACCOUNT_VERIFY_REQ := Proto.MsgID.AccountVerifyReq_CMD
const MSG_ACCOUNT_VERIFY_RES := Proto.MsgID.AccountVerifyRes_CMD
const MSG_ACCOUNT_HEARTBEAT_REQ := Proto.MsgID.AccountHeartbeatReq_CMD
const MSG_ACCOUNT_HEARTBEAT_RES := Proto.MsgID.AccountHeartbeatRes_CMD
const MSG_ACCOUNT_RECORD_REQ := Proto.MsgID.AccountRecordReq_CMD
const MSG_ACCOUNT_RECORD_RES := Proto.MsgID.AccountRecordRes_CMD
const MSG_CHARACTER_CREATE_REQ := Proto.MsgID.CharacterCreateReq_CMD
const MSG_CHARACTER_CREATE_RES := Proto.MsgID.CharacterCreateRes_CMD
const MSG_AUTO_ENCOUNTER_SET_REQ := Proto.MsgID.CombatAutoEncounterSetReq_CMD
const MSG_AUTO_ENCOUNTER_SET_RES := Proto.MsgID.CombatAutoEncounterSetRes_CMD
const MSG_COMBAT_BATTLE_START_NOTIFY := Proto.MsgID.CombatBattleStartNotify_CMD
const MSG_COMBAT_ROUND_ACTION_REQ := Proto.MsgID.CombatRoundActionReq_CMD
const MSG_COMBAT_ROUND_ACTION_RES := Proto.MsgID.CombatRoundActionRes_CMD
const MSG_COMBAT_ROUND_RESULT_NOTIFY := Proto.MsgID.CombatRoundResultNotify_CMD
const MSG_CHARACTER_ONLINE_REQ := Proto.MsgID.CharacterOnlineReq_CMD
const MSG_CHARACTER_ONLINE_RES := Proto.MsgID.CharacterOnlineRes_CMD
const MSG_CHARACTER_OFFLINE_REQ := Proto.MsgID.CharacterOfflineReq_CMD
const MSG_CHARACTER_OFFLINE_RES := Proto.MsgID.CharacterOfflineRes_CMD
const MSG_CHARACTER_SETTING_SET_REQ := Proto.MsgID.CharacterSettingSetReq_CMD
const MSG_CHARACTER_SETTING_SET_RES := Proto.MsgID.CharacterSettingSetRes_CMD
const MSG_CHARACTER_MAP_ENTER_REQ := Proto.MsgID.CharacterMapEnterReq_CMD
const MSG_CHARACTER_MAP_ENTER_RES := Proto.MsgID.CharacterMapEnterRes_CMD
const MSG_CHARACTER_MAP_EVENT_NOTIFY := Proto.MsgID.CharacterMapEventNotify_CMD
const MSG_MOVE_PATH_REQ := Proto.MsgID.MovePathReq_CMD
const MSG_MOVE_PATH_RES := Proto.MsgID.MovePathRes_CMD
const MSG_ENTITY_MOVE_NOTIFY := Proto.MsgID.EntityMoveNotify_CMD
const MSG_MOVE_SYNC_NOTIFY := Proto.MsgID.MoveSyncNotify_CMD
const MSG_ENTITY_STOP_NOTIFY := Proto.MsgID.EntityStopNotify_CMD
const MSG_TELEPORT_NOTIFY := Proto.MsgID.TeleportNotify_CMD
const MSG_CHARACTER_TEAM_OPERATION_REQ := Proto.MsgID.CharacterTeamOperationReq_CMD
const MSG_CHARACTER_TEAM_OPERATION_RES := Proto.MsgID.CharacterTeamOperationRes_CMD
const MSG_CHARACTER_ATTRIBUTE_ADD_REQ := Proto.MsgID.CharacterAttributeAddReq_CMD
const MSG_CHARACTER_ATTRIBUTE_ADD_RES := Proto.MsgID.CharacterAttributeAddRes_CMD
const MSG_CHARACTER_ATTRIBUTE_RESET_REQ := Proto.MsgID.CharacterAttributeResetReq_CMD
const MSG_CHARACTER_ATTRIBUTE_RESET_RES := Proto.MsgID.CharacterAttributeResetRes_CMD
const MSG_CHARACTER_EQUIPMENT_REPLACE_REQ := Proto.MsgID.CharacterEquipmentReplaceReq_CMD
const MSG_CHARACTER_EQUIPMENT_REPLACE_RES := Proto.MsgID.CharacterEquipmentReplaceRes_CMD
const MSG_PET_CARRY_STATUS_SET_REQ := Proto.MsgID.PetCarryStatusSetReq_CMD
const MSG_PET_CARRY_STATUS_SET_RES := Proto.MsgID.PetCarryStatusSetRes_CMD
const MSG_PET_WAREHOUSE_DEPOSIT_REQ := Proto.MsgID.PetWarehouseDepositReq_CMD
const MSG_PET_WAREHOUSE_DEPOSIT_RES := Proto.MsgID.PetWarehouseDepositRes_CMD
const MSG_PET_WAREHOUSE_WITHDRAW_REQ := Proto.MsgID.PetWarehouseWithdrawReq_CMD
const MSG_PET_WAREHOUSE_WITHDRAW_RES := Proto.MsgID.PetWarehouseWithdrawRes_CMD
const MSG_PET_NICK_SET_REQ := Proto.MsgID.PetNickSetReq_CMD
const MSG_PET_NICK_SET_RES := Proto.MsgID.PetNickSetRes_CMD
const MSG_PET_SKILL_SET_REQ := Proto.MsgID.PetSkillSetReq_CMD
const MSG_PET_SKILL_SET_RES := Proto.MsgID.PetSkillSetRes_CMD
const MSG_ITEM_WAREHOUSE_DEPOSIT_REQ := Proto.MsgID.ItemWarehouseDepositReq_CMD
const MSG_ITEM_WAREHOUSE_DEPOSIT_RES := Proto.MsgID.ItemWarehouseDepositRes_CMD
const MSG_ITEM_WAREHOUSE_WITHDRAW_REQ := Proto.MsgID.ItemWarehouseWithdrawReq_CMD
const MSG_ITEM_WAREHOUSE_WITHDRAW_RES := Proto.MsgID.ItemWarehouseWithdrawRes_CMD
const MSG_ITEM_USE_REQ := Proto.MsgID.ItemUseReq_CMD
const MSG_ITEM_USE_RES := Proto.MsgID.ItemUseRes_CMD
const MSG_ITEM_SYNTHESIS_REQ := Proto.MsgID.ItemSynthesisReq_CMD
const MSG_ITEM_SYNTHESIS_RES := Proto.MsgID.ItemSynthesisRes_CMD
const MSG_EQUIPMENT_SKILL_ATTACH_REQ := Proto.MsgID.EquipmentSkillAttachReq_CMD
const MSG_EQUIPMENT_SKILL_ATTACH_RES := Proto.MsgID.EquipmentSkillAttachRes_CMD
const MSG_EQUIPMENT_ELEMENT_ATTACH_REQ := Proto.MsgID.EquipmentElementAttachReq_CMD
const MSG_EQUIPMENT_ELEMENT_ATTACH_RES := Proto.MsgID.EquipmentElementAttachRes_CMD
const MSG_SHOP_PURCHASE_REQ := Proto.MsgID.ShopPurchaseReq_CMD
const MSG_SHOP_PURCHASE_RES := Proto.MsgID.ShopPurchaseRes_CMD
const MSG_NPC_INTERACTION_REQ := Proto.MsgID.NpcInteractionReq_CMD
const MSG_NPC_INTERACTION_RES := Proto.MsgID.NpcInteractionRes_CMD
const MSG_GM_COMMAND_REQ := Proto.MsgID.GMCommandReq_CMD
const MSG_GM_COMMAND_RES := Proto.MsgID.GMCommandRes_CMD
const MSG_CHARACTER_MAILBOX_GET_REQ := Proto.MsgID.CharacterMailboxGetReq_CMD
const MSG_CHARACTER_MAILBOX_GET_RES := Proto.MsgID.CharacterMailboxGetRes_CMD
const MSG_CHARACTER_MAIL_READ_REQ := Proto.MsgID.CharacterMailReadReq_CMD
const MSG_CHARACTER_MAIL_READ_RES := Proto.MsgID.CharacterMailReadRes_CMD
const MSG_CHARACTER_MAIL_DELETE_REQ := Proto.MsgID.CharacterMailDeleteReq_CMD
const MSG_CHARACTER_MAIL_DELETE_RES := Proto.MsgID.CharacterMailDeleteRes_CMD
const MSG_CHARACTER_NOTIFY := Proto.MsgID.CharacterNotify_CMD
const MSG_TASK_ACCEPT_REQ := Proto.MsgID.TaskAcceptReq_CMD
const MSG_TASK_ACCEPT_RES := Proto.MsgID.TaskAcceptRes_CMD
const MSG_TASK_SUBMIT_REQ := Proto.MsgID.TaskSubmitReq_CMD
const MSG_TASK_SUBMIT_RES := Proto.MsgID.TaskSubmitRes_CMD
const MSG_TASK_REWARD_CLAIM_REQ := Proto.MsgID.TaskStepRewardClaimReq_CMD
const MSG_TASK_REWARD_CLAIM_RES := Proto.MsgID.TaskStepRewardClaimRes_CMD
const MSG_TASK_CHALLENGE_REQ := Proto.MsgID.TaskBattleChallengeReq_CMD
const MSG_TASK_CHALLENGE_RES := Proto.MsgID.TaskBattleChallengeRes_CMD
const MSG_CHARACTER_TASK_CHANGED_NOTIFY := Proto.MsgID.CharacterTaskChangedNotify_CMD
const MSG_COMBAT_FLOW_COMPLETE_REQ := Proto.MsgID.CombatFlowCompleteReq_CMD
const MSG_COMBAT_FLOW_COMPLETE_RES := Proto.MsgID.CombatFlowCompleteRes_CMD

const RESULT_SUCCESS := 0
const RESULT_INVALID_ARGUMENT := 0x0004
const RESULT_NOT_FOUND := 0x0006
const RESULT_RESOURCE_EXHAUSTED := 0x0009
const RESULT_FAILED_PRECONDITION := 0x000A
const RESULT_INTERNAL := 0x000E
const RESULT_LOCAL_FAILURE := -1
const RESULT_UNCERTAIN := -2
const MAX_GM_COMMAND_TEXT_LENGTH := 550
const PROCESSING_MODE_SYNTHESIS := 0
const PROCESSING_MODE_SKILL_ATTACH := 1
const PROCESSING_MODE_ELEMENT_ATTACH := 2
var tcp := StreamPeerTCP.new()
var incoming := PackedByteArray()
var login_session: Dictionary = {}
var connect_started_msec := 0
var heartbeat_session := ""
var heartbeat_request_pending := false
var heartbeat_elapsed := 0.0
var verify_sent_ticks_ms := 0
var heartbeat_sent_ticks_ms := 0
var estimated_one_way_ms := 0.0
var battle_character_uuids: Dictionary = {}
var connected := false
var verify_sent := false
var auth_completed := false
var pending_character_create_slot_index := -1
var pending_character_setting_uuid_list: Array[int] = []
var pending_character_map_request_list: Array[Dictionary] = []
var pending_character_team_request_list: Array[Dictionary] = []
var pending_character_attribute_request_list: Array[Dictionary] = []
var pending_character_attribute_reset_uuid_list: Array[int] = []
var pending_character_equipment_replace_request_list: Array[Dictionary] = []
var pending_gm_character_uuid_list: Array[int] = []
var pending_character_mailbox_get_uuid_list: Array[int] = []
var pending_character_mail_read_request_list: Array[Dictionary] = []
var pending_character_mail_delete_request_list: Array[Dictionary] = []
var pending_shop_purchase_request: Dictionary = {}
var pending_pet_skill_set_request: Dictionary = {}
var pending_item_use_request_by_character: Dictionary = {}
var pending_item_processing_request: Dictionary = {}
var pending_move_character_uuid_list: Array[int] = []
var pending_npc_interaction_request_list: Array[Dictionary] = []
var pending_task_request_list: Array[Dictionary] = []

func verify_session(session: Dictionary) -> void:
    close()
    var error_message := _validate_login_session(session)
    if not error_message.is_empty():
        auth_failed.emit(error_message)
        return

    login_session = session.duplicate(true)
    var endpoint := _parse_gateway_addr(str(login_session["gatewayAddr"]))
    if endpoint.is_empty():
        auth_failed.emit("gateway 地址无效.")
        return

    var err := tcp.connect_to_host(str(endpoint["host"]), int(endpoint["port"]))
    if err != OK:
        auth_failed.emit("连接 gateway 失败: %s." % error_string(err))
        return

    connect_started_msec = Time.get_ticks_msec()
    set_process(true)

func close() -> void:
    var interrupted_processing_request := pending_item_processing_request.duplicate(true)
    set_process(false)
    if tcp.get_status() != StreamPeerTCP.STATUS_NONE:
        tcp.disconnect_from_host()
    incoming.clear()
    login_session = {}
    connect_started_msec = 0
    heartbeat_session = ""
    heartbeat_request_pending = false
    heartbeat_elapsed = 0.0
    verify_sent_ticks_ms = 0
    heartbeat_sent_ticks_ms = 0
    estimated_one_way_ms = 0.0
    battle_character_uuids.clear()
    pending_character_create_slot_index = -1
    pending_character_setting_uuid_list.clear()
    pending_character_map_request_list.clear()
    pending_character_team_request_list.clear()
    pending_character_attribute_request_list.clear()
    pending_character_attribute_reset_uuid_list.clear()
    pending_character_equipment_replace_request_list.clear()
    pending_gm_character_uuid_list.clear()
    pending_character_mailbox_get_uuid_list.clear()
    pending_character_mail_read_request_list.clear()
    pending_character_mail_delete_request_list.clear()
    pending_shop_purchase_request.clear()
    pending_pet_skill_set_request.clear()
    pending_item_use_request_by_character.clear()
    pending_item_processing_request.clear()
    pending_move_character_uuid_list.clear()
    pending_npc_interaction_request_list.clear()
    pending_task_request_list.clear()
    connected = false
    verify_sent = false
    auth_completed = false
    if not interrupted_processing_request.is_empty():
        _emit_item_processing_failed(interrupted_processing_request, "gateway 连接已断开, 加工结果未确认.")

func is_authenticated() -> bool:
    return connected and auth_completed and not login_session.is_empty()

func get_estimated_one_way_ms() -> float:
    return estimated_one_way_ms

func is_move_path_pending(character_uuid: int) -> bool:
    return pending_move_character_uuid_list.has(character_uuid)

func send_auto_encounter_set(character_uuid: int, enabled: bool) -> void:
    character_uuid = int(character_uuid)
    if not is_authenticated():
        auto_encounter_set_failed.emit(character_uuid, "gateway 尚未登录, 无法同步自动遇敌开关.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        auto_encounter_set_failed.emit(character_uuid, "自动遇敌角色 UUID 无效.")
        return
    var req = GPB.CombatAutoEncounterSetReq.new()
    req.set_character_uuid(character_uuid)
    req.set_enabled(enabled)
    _send_request(MSG_AUTO_ENCOUNTER_SET_REQ, req.to_bytes())

func send_character_create(slot_index: int, character_id: int, character_nick: String, character_elemental: Dictionary, character_attribute: Dictionary) -> void:
    if not is_authenticated():
        character_create_failed.emit("gateway 尚未登录, 无法创建角色.")
        return
    if pending_character_create_slot_index >= 0:
        character_create_failed.emit("已有角色创建请求正在等待服务端响应.")
        return
    var account_record = _current_account_record()
    var character_record_list: Array = [] if account_record == null else account_record.get_character_record_list()
    if slot_index < 0 or slot_index >= character_record_list.size():
        character_create_failed.emit("角色创建槽位无效.")
        return
    var current_character = character_record_list[slot_index]
    if current_character == null or (current_character.get_base() != null and int(current_character.get_base().get_uuid()) != 0):
        character_create_failed.emit("角色创建槽位不是有效空槽.")
        return
    var elemental_error := _validate_character_elemental(character_elemental)
    if not elemental_error.is_empty():
        character_create_failed.emit(elemental_error)
        return
    var attribute_error := _validate_character_attribute(character_attribute)
    if not attribute_error.is_empty():
        character_create_failed.emit(attribute_error)
        return

    pending_character_create_slot_index = slot_index
    _send_character_create_req(slot_index, character_id, character_nick, character_elemental, character_attribute)

func send_character_online(character_uuid: int) -> void:
    character_uuid = int(character_uuid)
    if not is_authenticated():
        character_online_failed.emit(character_uuid, "gateway 尚未登录, 无法上线角色.")
        return
    if character_uuid <= 0:
        character_online_failed.emit(character_uuid, "角色 UUID 无效.")
        return
    if not _has_character_uuid(character_uuid):
        character_online_failed.emit(character_uuid, "角色不属于当前账号.")
        return
    _send_character_online_req(character_uuid)

func send_character_offline(character_uuid: int) -> void:
    character_uuid = int(character_uuid)
    if not is_authenticated():
        character_offline_failed.emit(character_uuid, "gateway 尚未登录, 无法下线角色.")
        return
    if character_uuid <= 0:
        character_offline_failed.emit(character_uuid, "角色 UUID 无效.")
        return
    if not _has_character_uuid(character_uuid):
        character_offline_failed.emit(character_uuid, "角色不属于当前账号.")
        return
    _send_character_offline_req(character_uuid)

func send_character_setting_team_enabled_set(character_uuid: int, enabled: bool) -> void:
    var req = GPB.CharacterSettingSetReq.new()
    req.set_character_uuid(character_uuid)
    req.set_team_enabled(enabled)
    _send_character_setting_set(character_uuid, req)

func send_character_setting_duel_enabled_set(character_uuid: int, enabled: bool) -> void:
    var req = GPB.CharacterSettingSetReq.new()
    req.set_character_uuid(character_uuid)
    req.set_duel_enabled(enabled)
    _send_character_setting_set(character_uuid, req)

func _send_character_setting_set(character_uuid: int, req) -> void:
    character_uuid = int(character_uuid)
    if not is_authenticated():
        character_setting_set_failed.emit(character_uuid, "gateway 尚未登录, 无法修改角色设置.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        character_setting_set_failed.emit(character_uuid, "角色设置对应的角色 UUID 无效.")
        return
    if pending_character_setting_uuid_list.has(character_uuid):
        character_setting_set_failed.emit(character_uuid, "该角色已有设置请求正在等待服务端响应.")
        return

    pending_character_setting_uuid_list.append(character_uuid)
    _send_request(MSG_CHARACTER_SETTING_SET_REQ, req.to_bytes())

func send_task_accept(character_uuid: int, task_id: int) -> void:
    var request := {
        "operation": "accept",
        "character_uuid": int(character_uuid),
        "task_id": int(task_id),
        "step_id": 0,
    }
    var validation_error := _validate_task_request(request)
    if not validation_error.is_empty():
        task_accept_failed.emit(int(character_uuid), int(task_id), RESULT_LOCAL_FAILURE, validation_error)
        return
    var req = GPB.TaskAcceptReq.new()
    req.set_character_uuid(int(character_uuid))
    req.set_task_id(int(task_id))
    pending_task_request_list.append(request)
    _send_request(MSG_TASK_ACCEPT_REQ, req.to_bytes())

func send_task_submit(character_uuid: int, task_id: int, step_id: int) -> void:
    var request := {
        "operation": "submit",
        "character_uuid": int(character_uuid),
        "task_id": int(task_id),
        "step_id": int(step_id),
    }
    var validation_error := _validate_task_request(request)
    if not validation_error.is_empty():
        task_submit_failed.emit(int(character_uuid), int(task_id), int(step_id), RESULT_LOCAL_FAILURE, validation_error)
        return
    var req = GPB.TaskSubmitReq.new()
    req.set_character_uuid(int(character_uuid))
    req.set_task_id(int(task_id))
    req.set_step_id(int(step_id))
    pending_task_request_list.append(request)
    _send_request(MSG_TASK_SUBMIT_REQ, req.to_bytes())

func send_task_reward_claim(character_uuid: int, task_id: int, step_id: int) -> void:
    var request := {
        "operation": "claim",
        "character_uuid": int(character_uuid),
        "task_id": int(task_id),
        "step_id": int(step_id),
    }
    var validation_error := _validate_task_request(request)
    if not validation_error.is_empty():
        task_reward_claim_failed.emit(int(character_uuid), int(task_id), int(step_id), RESULT_LOCAL_FAILURE, validation_error)
        return
    var req = GPB.TaskStepRewardClaimReq.new()
    req.set_character_uuid(int(character_uuid))
    req.set_task_id(int(task_id))
    req.set_step_id(int(step_id))
    pending_task_request_list.append(request)
    _send_request(MSG_TASK_REWARD_CLAIM_REQ, req.to_bytes())

func send_task_challenge(character_uuid: int, task_id: int, step_id: int) -> void:
    var request := {
        "operation": "challenge", "character_uuid": int(character_uuid),
        "task_id": int(task_id), "step_id": int(step_id),
    }
    var validation_error := _validate_task_request(request)
    if not validation_error.is_empty():
        task_challenge_failed.emit(character_uuid, task_id, step_id, RESULT_LOCAL_FAILURE, validation_error)
        return
    var req = GPB.TaskBattleChallengeReq.new()
    req.set_character_uuid(character_uuid)
    req.set_task_id(task_id)
    req.set_step_id(step_id)
    pending_task_request_list.append(request)
    _send_request(MSG_TASK_CHALLENGE_REQ, req.to_bytes())

func is_task_operation_pending(character_uuid: int) -> bool:
    for request in pending_task_request_list:
        if int(request.get("character_uuid", 0)) == int(character_uuid):
            return true
    return false

func send_character_map_enter(character_uuid: int, map_id: int, task_id: int = 0, step_id: int = 0) -> void:
    character_uuid = int(character_uuid)
    map_id = int(map_id)
    if not is_authenticated():
        character_map_enter_failed.emit(character_uuid, map_id, RESULT_LOCAL_FAILURE, "gateway 尚未登录, 无法进入地图.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        character_map_enter_failed.emit(character_uuid, map_id, RESULT_LOCAL_FAILURE, "进入地图请求对应的角色 UUID 无效.")
        return
    if map_id <= 0:
        character_map_enter_failed.emit(character_uuid, map_id, RESULT_LOCAL_FAILURE, "进入地图请求的地图 ID 无效.")
        return
    if is_character_map_enter_pending(character_uuid):
        character_map_enter_failed.emit(character_uuid, map_id, RESULT_LOCAL_FAILURE, "该角色已有进入地图请求正在等待服务端响应.")
        return

    var request = GPB.CharacterMapEnterReq.new()
    request.set_character_uuid(character_uuid)
    request.set_map_id(map_id)
    request.set_task_id(task_id)
    request.set_step_id(step_id)
    pending_character_map_request_list.append({
        "character_uuid": character_uuid,
        "map_id": map_id,
    })
    _send_request(MSG_CHARACTER_MAP_ENTER_REQ, request.to_bytes())

func is_character_map_enter_pending(character_uuid: int) -> bool:
    return _pending_character_map_request_index(character_uuid) >= 0

func send_move_path(character_uuid: int, path: Array) -> void:
    if not is_authenticated() or character_uuid <= 0 or not _has_character_uuid(character_uuid) or path.is_empty() or path.size() > 31:
        move_path_rejected.emit(character_uuid, null)
        return
    var request = GPB.MovePathReq.new()
    request.set_character_uuid(character_uuid)
    for point in path:
        var sent_point = request.add_path()
        sent_point.set_x(point.get_x())
        sent_point.set_y(point.get_y())
        sent_point.set_direction(point.get_direction())
    pending_move_character_uuid_list.append(character_uuid)
    _send_request(MSG_MOVE_PATH_REQ, request.to_bytes())

func send_character_team_join(character_uuid: int, target_aid: int, target_character_uuid: int) -> void:
    character_uuid = int(character_uuid)
    target_aid = int(target_aid)
    target_character_uuid = int(target_character_uuid)
    var operation_case := int(GPB.CharacterTeamOperationReq.OperationCase.JOIN)
    if target_aid <= 0 or target_character_uuid <= 0:
        character_team_operation_failed.emit(character_uuid, operation_case, RESULT_LOCAL_FAILURE, "队伍目标标识不完整.")
        return
    var request = GPB.CharacterTeamOperationReq.new()
    request.set_character_uuid(character_uuid)
    var target = request.new_join().new_target()
    target.set_aid(target_aid)
    target.set_character_uuid(target_character_uuid)
    _send_character_team_operation(request, operation_case)

func send_character_team_leave(character_uuid: int) -> void:
    var request = GPB.CharacterTeamOperationReq.new()
    request.set_character_uuid(character_uuid)
    request.new_leave()
    _send_character_team_operation(request, int(GPB.CharacterTeamOperationReq.OperationCase.LEAVE))

func send_character_team_disband(character_uuid: int) -> void:
    var request = GPB.CharacterTeamOperationReq.new()
    request.set_character_uuid(character_uuid)
    request.new_disband()
    _send_character_team_operation(request, int(GPB.CharacterTeamOperationReq.OperationCase.DISBAND))

func send_character_team_kick(character_uuid: int, target_aid: int, target_character_uuid: int) -> void:
    character_uuid = int(character_uuid)
    target_aid = int(target_aid)
    target_character_uuid = int(target_character_uuid)
    var operation_case := int(GPB.CharacterTeamOperationReq.OperationCase.KICK)
    if target_aid <= 0 or target_character_uuid <= 0:
        character_team_operation_failed.emit(character_uuid, operation_case, RESULT_LOCAL_FAILURE, "被踢成员标识不完整.")
        return
    var request = GPB.CharacterTeamOperationReq.new()
    request.set_character_uuid(character_uuid)
    var target = request.new_kick().new_target()
    target.set_aid(target_aid)
    target.set_character_uuid(target_character_uuid)
    _send_character_team_operation(request, operation_case)

func _send_character_team_operation(request, operation_case: int) -> void:
    var character_uuid := int(request.get_character_uuid())
    if not is_authenticated():
        character_team_operation_failed.emit(character_uuid, operation_case, RESULT_LOCAL_FAILURE, "gateway 尚未登录, 无法操作队伍.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        character_team_operation_failed.emit(character_uuid, operation_case, RESULT_LOCAL_FAILURE, "队伍操作对应的角色 UUID 无效.")
        return
    if is_character_team_operation_pending(character_uuid):
        character_team_operation_failed.emit(character_uuid, operation_case, RESULT_LOCAL_FAILURE, "该角色已有队伍操作正在等待服务端响应.")
        return

    pending_character_team_request_list.append({
        "character_uuid": character_uuid,
        "operation_case": operation_case,
    })
    _send_request(MSG_CHARACTER_TEAM_OPERATION_REQ, request.to_bytes())

func is_character_team_operation_pending(character_uuid: int) -> bool:
    for request in pending_character_team_request_list:
        if int(request.get("character_uuid", 0)) == int(character_uuid):
            return true
    return false

func send_character_attribute_add(character_uuid: int, attribute_type: int) -> void:
    character_uuid = int(character_uuid)
    attribute_type = int(attribute_type)
    if not is_authenticated():
        character_attribute_add_failed.emit(character_uuid, "gateway 尚未登录, 无法增加角色属性.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        character_attribute_add_failed.emit(character_uuid, "角色属性请求对应的角色 UUID 无效.")
        return
    if is_character_attribute_add_pending(character_uuid):
        character_attribute_add_failed.emit(character_uuid, "该角色已有属性请求正在等待服务端响应.")
        return
    if attribute_type not in [
        GPB.CharacterAttributeType.CharacterAttributeType_Vitality,
        GPB.CharacterAttributeType.CharacterAttributeType_Strength,
        GPB.CharacterAttributeType.CharacterAttributeType_Toughness,
        GPB.CharacterAttributeType.CharacterAttributeType_Dexterity,
    ]:
        character_attribute_add_failed.emit(character_uuid, "角色属性类型无效.")
        return

    var req = GPB.CharacterAttributeAddReq.new()
    req.set_character_uuid(character_uuid)
    req.set_attribute_type(attribute_type)
    pending_character_attribute_request_list.append({
        "character_uuid": character_uuid,
        "attribute_type": attribute_type,
    })
    _send_request(MSG_CHARACTER_ATTRIBUTE_ADD_REQ, req.to_bytes())

func is_character_attribute_add_pending(character_uuid: int) -> bool:
    for request in pending_character_attribute_request_list:
        if int(request.get("character_uuid", 0)) == int(character_uuid):
            return true
    return false

func send_character_attribute_reset(character_uuid: int, character_attribute: Dictionary) -> void:
    character_uuid = int(character_uuid)
    if not is_authenticated():
        character_attribute_reset_failed.emit(character_uuid, "gateway 尚未登录, 无法重置角色属性.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        character_attribute_reset_failed.emit(character_uuid, "角色属性重置对应的角色 UUID 无效.")
        return
    if is_character_attribute_reset_pending(character_uuid):
        character_attribute_reset_failed.emit(character_uuid, "该角色已有属性重置请求正在等待服务端响应.")
        return
    var vitality := int(character_attribute.get("vitality", -1))
    var strength := int(character_attribute.get("strength", -1))
    var toughness := int(character_attribute.get("toughness", -1))
    var dexterity := int(character_attribute.get("dexterity", -1))
    var allocated_point := vitality + strength + toughness + dexterity
    if vitality < 0 or strength < 0 or toughness < 0 or dexterity < 0:
        character_attribute_reset_failed.emit(character_uuid, "角色属性重置点数不能为负数.")
        return
    if allocated_point < 20 or allocated_point > 1000:
        character_attribute_reset_failed.emit(character_uuid, "角色属性重置点数不符合要求.")
        return

    var req = GPB.CharacterAttributeResetReq.new()
    req.set_character_uuid(character_uuid)
    var attribute = req.new_character_attribute()
    attribute.set_vitality(vitality)
    attribute.set_strength(strength)
    attribute.set_toughness(toughness)
    attribute.set_dexterity(dexterity)
    pending_character_attribute_reset_uuid_list.append(character_uuid)
    _send_request(MSG_CHARACTER_ATTRIBUTE_RESET_REQ, req.to_bytes())

func is_character_attribute_reset_pending(character_uuid: int) -> bool:
    return pending_character_attribute_reset_uuid_list.has(int(character_uuid))

func send_character_equipment_replace(character_uuid: int, equipment_type: int, equipment_uuid: int) -> void:
    character_uuid = int(character_uuid)
    equipment_type = int(equipment_type)
    equipment_uuid = int(equipment_uuid)
    if not is_authenticated():
        character_equipment_replace_failed.emit(character_uuid, "gateway 尚未登录, 无法更换角色装备.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        character_equipment_replace_failed.emit(character_uuid, "换装请求对应的角色 UUID 无效.")
        return
    if not Constants.CHARACTER_EQUIPMENT_SLOT_FIELDS.has(equipment_type) or equipment_uuid < 0:
        character_equipment_replace_failed.emit(character_uuid, "换装请求的装备位置或装备 UUID 无效.")
        return
    # GatewayClient 的登录会话不会随每次购买和换装维护第二份权威背包; 这里只校验请求结构, 成员关系交给服务端判断.

    var req = GPB.CharacterEquipmentReplaceReq.new()
    req.set_character_uuid(character_uuid)
    req.set_equipment_type(equipment_type)
    req.set_equipment_uuid(equipment_uuid)
    pending_character_equipment_replace_request_list.append({
        "character_uuid": character_uuid,
        "equipment_type": equipment_type,
        "equipment_uuid": equipment_uuid,
    })
    _send_request(MSG_CHARACTER_EQUIPMENT_REPLACE_REQ, req.to_bytes())

# 这里只发送请求并发布结果信号, 不直接修改 GRecord 或任何具体界面.
func send_pet_carry_status_set(character_uuid: int, pet_uuid: int, carry_status: int) -> void:
    character_uuid = int(character_uuid)
    pet_uuid = int(pet_uuid)
    if not is_authenticated():
        _show_gateway_error("gateway 尚未登录, 无法修改宠物状态.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("宠物所属角色 UUID 无效.")
        return
    if pet_uuid <= 0 or not _has_carried_pet_uuid(character_uuid, pet_uuid):
        _show_gateway_error("目标宠物不属于该角色的随身宠物.")
        return
    if not _is_pet_carry_status_valid(carry_status):
        _show_gateway_error("目标宠物状态无效.")
        return

    var req = GPB.PetCarryStatusSetReq.new()
    req.set_character_uuid(character_uuid)
    var change = req.new_change()
    change.set_pet_uuid(pet_uuid)
    change.set_carry_status(carry_status)
    _send_request(MSG_PET_CARRY_STATUS_SET_REQ, req.to_bytes())

func send_pet_warehouse_deposit(character_uuid: int, pet_uuid: int) -> void:
    character_uuid = int(character_uuid)
    pet_uuid = int(pet_uuid)
    if not is_authenticated():
        _show_gateway_error("gateway 尚未登录, 无法将宠物存入仓库.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("宠物所属角色 UUID 无效.")
        return
    if pet_uuid <= 0 or not _has_carried_pet_uuid(character_uuid, pet_uuid):
        _show_gateway_error("入库宠物不属于该角色的随身宠物.")
        return

    var req = GPB.PetWarehouseDepositReq.new()
    req.set_character_uuid(character_uuid)
    req.set_pet_uuid(pet_uuid)
    _send_request(MSG_PET_WAREHOUSE_DEPOSIT_REQ, req.to_bytes())

func send_pet_warehouse_withdraw(character_uuid: int, pet_uuid: int) -> void:
    character_uuid = int(character_uuid)
    pet_uuid = int(pet_uuid)
    if not is_authenticated():
        _show_gateway_error("gateway 尚未登录, 无法从仓库取出宠物.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("接收宠物的角色 UUID 无效.")
        return
    if pet_uuid <= 0 or not _has_warehouse_pet_uuid(pet_uuid):
        _show_gateway_error("取出宠物不在账号宠物仓库中.")
        return

    var req = GPB.PetWarehouseWithdrawReq.new()
    req.set_character_uuid(character_uuid)
    req.set_pet_uuid(pet_uuid)
    _send_request(MSG_PET_WAREHOUSE_WITHDRAW_REQ, req.to_bytes())

func send_pet_nick_set(character_uuid: int, pet_uuid: int, nick: String) -> void:
    character_uuid = int(character_uuid)
    pet_uuid = int(pet_uuid)
    nick = nick.strip_edges()
    if not is_authenticated():
        _show_gateway_error("gateway 尚未登录, 无法修改宠物昵称.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("宠物所属角色 UUID 无效.")
        return
    if pet_uuid <= 0 or not _has_carried_pet_uuid(character_uuid, pet_uuid):
        _show_gateway_error("改名宠物不属于该角色的随身宠物.")
        return
    if nick.length() > int(GPB.Constants.Constants_Character_Name_Max_Length):
        _show_gateway_error("宠物昵称长度超过协议上限.")
        return

    var req = GPB.PetNickSetReq.new()
    req.set_character_uuid(character_uuid)
    req.set_pet_uuid(pet_uuid)
    req.set_nick(nick)
    _send_request(MSG_PET_NICK_SET_REQ, req.to_bytes())

func send_pet_skill_set(character_uuid: int, pet_uuid: int, slot_index: int, skill_id: int) -> bool:
    character_uuid = int(character_uuid)
    pet_uuid = int(pet_uuid)
    slot_index = int(slot_index)
    skill_id = int(skill_id)
    if not is_authenticated():
        pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, "gateway 尚未登录, 无法管理宠物技能.")
        return false
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, "宠物所属角色 UUID 无效.")
        return false
    if pet_uuid <= 0 or not _has_carried_pet_uuid(character_uuid, pet_uuid):
        pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, "目标宠物不属于该角色的随身宠物.")
        return false
    if slot_index < 0 or slot_index >= int(GPB.PetSkillLimit.PetSkillLimit_MaxSlotCount):
        pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, "宠物技能槽下标无效.")
        return false
    if skill_id != 0:
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
        var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(skill_id)
        if skill_entry == null or not skill_entry.usable_by_pet or store_entry == null or store_entry.type != ConfigStore.STORE_TYPE_PET_SKILL or not store_entry.is_purchasable():
            pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, "目标技能不允许宠物学习.")
            return false
    if not pending_pet_skill_set_request.is_empty():
        pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, "已有宠物技能请求正在处理.")
        return false

    var req = GPB.PetSkillSetReq.new()
    req.set_character_uuid(character_uuid)
    req.set_pet_uuid(pet_uuid)
    req.set_slot_index(slot_index)
    req.set_skill_id(skill_id)
    pending_pet_skill_set_request = {
        "character_uuid": character_uuid,
        "pet_uuid": pet_uuid,
        "slot_index": slot_index,
        "skill_id": skill_id,
    }
    _send_request(MSG_PET_SKILL_SET_REQ, req.to_bytes())
    return true

func is_pet_skill_set_pending(character_uuid: int = 0) -> bool:
    if pending_pet_skill_set_request.is_empty():
        return false
    return character_uuid <= 0 or int(pending_pet_skill_set_request.get("character_uuid", 0)) == int(character_uuid)

func send_item_synthesis(character_uuid: int, pet_uuid: int, material_list: Array) -> bool:
    var request := _prepare_item_processing_request(
        PROCESSING_MODE_SYNTHESIS,
        character_uuid,
        pet_uuid,
        0,
        material_list,
    )
    if request.has("error"):
        item_synthesis_failed.emit(character_uuid, pet_uuid, str(request["error"]))
        return false
    var req = GPB.ItemSynthesisReq.new()
    req.set_character_uuid(character_uuid)
    req.set_pet_uuid(pet_uuid)
    _fill_processing_materials(req, request["material_list"])
    pending_item_processing_request = request
    _send_request(MSG_ITEM_SYNTHESIS_REQ, req.to_bytes())
    return true

func send_equipment_skill_attach(character_uuid: int, pet_uuid: int, equipment_uuid: int, material_list: Array) -> bool:
    return _send_equipment_attachment(
        PROCESSING_MODE_SKILL_ATTACH,
        character_uuid,
        pet_uuid,
        equipment_uuid,
        material_list,
    )

func send_equipment_element_attach(character_uuid: int, pet_uuid: int, equipment_uuid: int, material_list: Array) -> bool:
    return _send_equipment_attachment(
        PROCESSING_MODE_ELEMENT_ATTACH,
        character_uuid,
        pet_uuid,
        equipment_uuid,
        material_list,
    )

func _send_equipment_attachment(mode: int, character_uuid: int, pet_uuid: int, equipment_uuid: int, material_list: Array) -> bool:
    var request := _prepare_item_processing_request(mode, character_uuid, pet_uuid, equipment_uuid, material_list)
    if request.has("error"):
        _emit_item_processing_failed(request, str(request["error"]))
        return false
    var req = GPB.EquipmentSkillAttachReq.new() if mode == PROCESSING_MODE_SKILL_ATTACH else GPB.EquipmentElementAttachReq.new()
    req.set_character_uuid(character_uuid)
    req.set_pet_uuid(pet_uuid)
    req.set_equipment_uuid(equipment_uuid)
    _fill_processing_materials(req, request["material_list"])
    pending_item_processing_request = request
    _send_request(MSG_EQUIPMENT_SKILL_ATTACH_REQ if mode == PROCESSING_MODE_SKILL_ATTACH else MSG_EQUIPMENT_ELEMENT_ATTACH_REQ, req.to_bytes())
    return true

# 加工请求只接受界面已经归一化的素材字典. 网络层再次校验角色、宠物、
# 背包装备和素材持有量, 3种加工共用同一个pending事务.
func _prepare_item_processing_request(
    mode: int,
    character_uuid: int,
    pet_uuid: int,
    equipment_uuid: int,
    material_list: Array,
) -> Dictionary:
    character_uuid = int(character_uuid)
    pet_uuid = int(pet_uuid)
    equipment_uuid = int(equipment_uuid)
    var request := {
        "mode": mode,
        "character_uuid": character_uuid,
        "pet_uuid": pet_uuid,
        "equipment_uuid": equipment_uuid,
    }
    if not is_authenticated():
        request["error"] = "gateway 尚未登录, 无法加工."
        return request
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        request["error"] = "加工角色 UUID 无效."
        return request
    if pet_uuid <= 0 or not _has_carried_pet_uuid(character_uuid, pet_uuid):
        request["error"] = "加工宠物不属于该角色."
        return request
    if not _carried_pet_has_skill(character_uuid, pet_uuid, 8100200):
        request["error"] = "加工宠物未学习加工技能."
        return request
    if _character_item_bag_occupied_count(character_uuid) >= int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
        request["error"] = "背包至少需要一个空位."
        return request
    if mode != PROCESSING_MODE_SYNTHESIS and not _character_has_bag_equipment_uuid(character_uuid, equipment_uuid):
        request["error"] = "目标装备不在该角色背包中."
        return request
    if mode != PROCESSING_MODE_SYNTHESIS:
        request["equipment_asset_id"] = _character_bag_equipment_asset_id(character_uuid, equipment_uuid)
    if material_list.is_empty() or material_list.size() > 8:
        request["error"] = "加工素材必须为 1-8 种."
        return request
    if not pending_item_processing_request.is_empty():
        request["error"] = "已有加工请求正在处理."
        return request

    var normalized_material_list: Array[Dictionary] = []
    var seen_item_ids: Dictionary = {}
    for material_data in material_list:
        if material_data is not Dictionary:
            request["error"] = "加工素材结构无效."
            return request
        var item_id := int((material_data as Dictionary).get("id", 0))
        var count := int((material_data as Dictionary).get("count", 0))
        if (
            item_id < GPB.AssetID.AssetIDRange_Item_Material_Start
            or item_id > GPB.AssetID.AssetIDRange_Item_Material_End
            or count < 1
            or count > 999
            or count > _character_item_count(character_uuid, item_id)
            or seen_item_ids.has(item_id)
        ):
            request["error"] = "加工素材 ID、数量或唯一性无效."
            return request
        seen_item_ids[item_id] = true
        normalized_material_list.append({"id": item_id, "count": count})

    request["material_list"] = normalized_material_list
    return request

func _fill_processing_materials(req, material_list: Array) -> void:
    for material_data in material_list:
        var material = req.add_material_list()
        material.set_asset_id(int(material_data["id"]))
        material.set_count(int(material_data["count"]))

func is_item_synthesis_pending(character_uuid: int = 0) -> bool:
    return is_item_processing_pending(character_uuid)

func is_item_processing_pending(character_uuid: int = 0) -> bool:
    if pending_item_processing_request.is_empty():
        return false
    return character_uuid <= 0 or int(pending_item_processing_request.get("character_uuid", 0)) == int(character_uuid)

func send_item_use(character_uuid: int, item_id: int, target_pet_uuid: int = 0) -> void:
    character_uuid = int(character_uuid)
    item_id = int(item_id)
    target_pet_uuid = int(target_pet_uuid)
    if not is_authenticated():
        _show_gateway_error("gateway 尚未登录, 无法使用道具.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("道具所属角色 UUID 无效.")
        return
    if item_id < GPB.AssetID.AssetIDRange_Item_Start or item_id >= GPB.AssetID.AssetIDRange_Item_Equipment_Start:
        _show_gateway_error("道具资源 ID 无效.")
        return
    if target_pet_uuid < 0 or (target_pet_uuid > 0 and not _has_carried_pet_uuid(character_uuid, target_pet_uuid)):
        _show_gateway_error("道具目标宠物不属于该角色.")
        return
    if is_item_use_pending(character_uuid):
        return

    var req = GPB.ItemUseReq.new()
    req.set_character_uuid(character_uuid)
    req.set_item_id(item_id)
    req.set_target_pet_uuid(target_pet_uuid)
    pending_item_use_request_by_character[character_uuid] = {
        "item_id": item_id,
        "target_pet_uuid": target_pet_uuid,
    }
    _send_request(MSG_ITEM_USE_REQ, req.to_bytes())

func is_item_use_pending(character_uuid: int = 0) -> bool:
    return (
        not pending_item_use_request_by_character.is_empty()
        if character_uuid <= 0
        else pending_item_use_request_by_character.has(int(character_uuid))
    )

func send_shop_purchase(character_uuid: int, item_id: int, quantity: int) -> bool:
    character_uuid = int(character_uuid)
    item_id = int(item_id)
    quantity = int(quantity)
    if not is_authenticated():
        _reject_shop_purchase_locally(character_uuid, "gateway 尚未登录, 无法购买商品.", true)
        return false
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _reject_shop_purchase_locally(character_uuid, "购买商品的角色 UUID 无效.", true)
        return false
    var store_entry = GCfgMgr.store_config.get_entry(item_id)
    if store_entry == null or store_entry.type == ConfigStore.STORE_TYPE_PET_SKILL:
        _reject_shop_purchase_locally(character_uuid, "商店商品不存在.", true)
        return false
    if not store_entry.is_purchasable():
        _reject_shop_purchase_locally(character_uuid, "该商品敬请期待, 暂不可购买.", true)
        return false
    if quantity <= 0 or quantity > int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount):
        _reject_shop_purchase_locally(character_uuid, "购买数量无效.", true)
        return false
    if not pending_shop_purchase_request.is_empty():
        shop_purchase_failed.emit(character_uuid, "已有购买请求正在处理.", false)
        return false

    var req = GPB.ShopPurchaseReq.new()
    req.set_character_uuid(character_uuid)
    req.set_item_id(item_id)
    req.set_quantity(quantity)
    pending_shop_purchase_request = {
        "character_uuid": character_uuid,
        "item_id": item_id,
        "quantity": quantity,
    }
    _send_request(MSG_SHOP_PURCHASE_REQ, req.to_bytes())
    return true

func is_shop_purchase_pending(character_uuid: int = 0) -> bool:
    if pending_shop_purchase_request.is_empty():
        return false
    return character_uuid <= 0 or int(pending_shop_purchase_request.get("character_uuid", 0)) == int(character_uuid)

func send_npc_battle_challenge(character_uuid: int, npc_entity_id: int, option_id: int) -> bool:
    character_uuid = int(character_uuid)
    npc_entity_id = int(npc_entity_id)
    option_id = int(option_id)
    if not is_authenticated():
        npc_interaction_failed.emit(character_uuid, npc_entity_id, option_id, RESULT_LOCAL_FAILURE, "gateway 尚未登录, 无法挑战 NPC.")
        return false
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        npc_interaction_failed.emit(character_uuid, npc_entity_id, option_id, RESULT_LOCAL_FAILURE, "NPC 挑战角色 UUID 无效.")
        return false
    if npc_entity_id <= 0 or option_id <= 0:
        npc_interaction_failed.emit(character_uuid, npc_entity_id, option_id, RESULT_LOCAL_FAILURE, "NPC 挑战选项无效.")
        return false
    if _pending_npc_interaction_request_index(character_uuid) >= 0:
        npc_interaction_failed.emit(character_uuid, npc_entity_id, option_id, RESULT_LOCAL_FAILURE, "该角色已有 NPC 请求正在处理.")
        return false

    var request = GPB.NpcInteractionReq.new()
    request.set_character_uuid(character_uuid)
    request.set_npc_entity_id(npc_entity_id)
    request.set_option_id(option_id)
    request.new_battle_challenge().set_operation(
        GPB.NpcBattleChallengeOperation.NpcBattleChallengeOperation_Start
    )
    pending_npc_interaction_request_list.append({
        "character_uuid": character_uuid,
        "npc_entity_id": npc_entity_id,
        "option_id": option_id,
    })
    _send_request(MSG_NPC_INTERACTION_REQ, request.to_bytes())
    return true

func is_npc_interaction_pending(character_uuid: int) -> bool:
    return _pending_npc_interaction_request_index(int(character_uuid)) >= 0

func send_item_warehouse_deposit(character_uuid: int, item_id: int = 0, count: int = 0, equipment_uuid: int = 0) -> void:
    var req = GPB.ItemWarehouseDepositReq.new()
    if not _fill_item_warehouse_request(req, character_uuid, item_id, count, equipment_uuid):
        return
    _send_request(MSG_ITEM_WAREHOUSE_DEPOSIT_REQ, req.to_bytes())

func send_item_warehouse_withdraw(character_uuid: int, item_id: int = 0, count: int = 0, equipment_uuid: int = 0) -> void:
    var req = GPB.ItemWarehouseWithdrawReq.new()
    if not _fill_item_warehouse_request(req, character_uuid, item_id, count, equipment_uuid):
        return
    _send_request(MSG_ITEM_WAREHOUSE_WITHDRAW_REQ, req.to_bytes())

func _is_character_asset_item_id(item_id: int) -> bool:
    return (
        item_id == GPB.AssetID.AssetID_Currency_Stone
        or item_id == GPB.AssetID.AssetID_Currency_Silver
        or item_id == GPB.AssetID.AssetID_Currency_Gold
    )

func _fill_item_warehouse_request(req, character_uuid: int, item_id: int, count: int, equipment_uuid: int) -> bool:
    character_uuid = int(character_uuid)
    item_id = int(item_id)
    count = int(count)
    equipment_uuid = int(equipment_uuid)
    if not is_authenticated():
        _show_gateway_error("gateway 尚未登录, 无法访问物品仓库.")
        return false
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("物品仓库请求的角色 UUID 无效.")
        return false
    var has_stack := item_id > 0 or count > 0
    var has_equipment := equipment_uuid > 0
    if has_stack == has_equipment:
        _show_gateway_error("物品仓库请求必须且只能指定一种道具或一件装备.")
        return false
    req.set_character_uuid(character_uuid)
    if has_stack:
        if item_id < GPB.AssetID.AssetIDRange_Item_Start or item_id >= GPB.AssetID.AssetIDRange_Item_Equipment_Start or _is_character_asset_item_id(item_id) or count <= 0:
            _show_gateway_error("物品仓库请求的道具 ID 或数量无效.")
            return false
        var stack = req.new_stack()
        stack.set_asset_id(item_id)
        stack.set_count(count)
        return true
    if equipment_uuid <= 0:
        _show_gateway_error("物品仓库请求的装备 UUID 无效.")
        return false
    req.set_equipment_uuid(equipment_uuid)
    return true

func send_gm_command_text(character_uuid: int, command_text: String) -> void:
    character_uuid = int(character_uuid)
    if not is_authenticated():
        gm_command_failed.emit(character_uuid, "gateway 尚未登录, 无法发送 GM 命令.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        gm_command_failed.emit(character_uuid, "GM 命令角色 UUID 无效或不属于当前账号.")
        return

    var normalized_text := command_text.strip_edges()
    if normalized_text.is_empty():
        gm_command_failed.emit(character_uuid, "消息不能为空.")
        return
    if normalized_text.length() > MAX_GM_COMMAND_TEXT_LENGTH:
        gm_command_failed.emit(character_uuid, "GM 命令长度不能超过 %d 个字符." % MAX_GM_COMMAND_TEXT_LENGTH)
        return

    var mail_command_prefix := "gm mail add "
    if normalized_text.to_lower().begins_with(mail_command_prefix):
        var mail_payload := normalized_text.substr(mail_command_prefix.length())
        var separator_index := mail_payload.find("|")
        if separator_index < 0:
            gm_command_failed.emit(character_uuid, "GM 邮件命令格式错误, 正确格式: gm mail add <主题>|<正文>.")
            return
        var title := mail_payload.substr(0, separator_index).strip_edges()
        var content := mail_payload.substr(separator_index + 1).replace("\r\n", "\n").replace("\r", "\n")
        if title.is_empty():
            gm_command_failed.emit(character_uuid, "GM 邮件主题不能为空.")
            return
        if title.length() > int(GPB.Constants.Constants_Mail_Title_Max_Length):
            gm_command_failed.emit(character_uuid, "GM 邮件主题不能超过 %d 个字符." % int(GPB.Constants.Constants_Mail_Title_Max_Length))
            return
        if _contains_disallowed_mail_control(title, false):
            gm_command_failed.emit(character_uuid, "GM 邮件主题不能包含控制字符.")
            return
        if content.strip_edges().is_empty():
            gm_command_failed.emit(character_uuid, "GM 邮件正文不能为空.")
            return
        if content.length() > int(GPB.Constants.Constants_Mail_Content_Max_Length):
            gm_command_failed.emit(character_uuid, "GM 邮件正文不能超过 %d 个字符." % int(GPB.Constants.Constants_Mail_Content_Max_Length))
            return
        if _contains_disallowed_mail_control(content, true):
            gm_command_failed.emit(character_uuid, "GM 邮件正文包含不允许的控制字符.")
            return
        var mail_req = GPB.GMCommandReq.new()
        mail_req.set_character_uuid(character_uuid)
        var mail_add = mail_req.new_mail_add()
        mail_add.set_title(title)
        mail_add.set_content(content)
        pending_gm_character_uuid_list.append(character_uuid)
        _send_request(MSG_GM_COMMAND_REQ, mail_req.to_bytes())
        return

    normalized_text = normalized_text.replace("\t", " ")
    var tokens := normalized_text.split(" ", false)
    if tokens.size() < 2 or str(tokens[0]).to_lower() != "gm":
        gm_command_failed.emit(character_uuid, "当前聊天通道仅支持 GM 命令: gm item add <道具ID> <数量>、gm pet add <宠物ID> <品阶1-5> <等级1-140> 或 gm mail add <主题>|<正文>.")
        return

    var req = GPB.GMCommandReq.new()
    req.set_character_uuid(character_uuid)
    match str(tokens[1]).to_lower():
        "item":
            if tokens.size() != 5 or str(tokens[2]).to_lower() != "add":
                gm_command_failed.emit(character_uuid, "GM 道具命令格式必须是: gm item add <道具ID> <数量>.")
                return
            if not str(tokens[3]).is_valid_int():
                gm_command_failed.emit(character_uuid, "GM 道具资源 ID 必须是正整数.")
                return
            if not str(tokens[4]).is_valid_int():
                gm_command_failed.emit(character_uuid, "GM 道具数量必须是正整数.")
                return
            var item_id := int(tokens[3])
            var count := int(tokens[4])
            if item_id < GPB.AssetID.AssetIDRange_Item_Start or item_id >= GPB.AssetID.AssetIDRange_Item_Equipment_Start:
                gm_command_failed.emit(character_uuid, "GM 道具资源 ID 不在有效范围内.")
                return
            if count <= 0:
                gm_command_failed.emit(character_uuid, "GM 道具数量必须大于 0.")
                return
            var item_add = req.new_item_add()
            item_add.set_item_id(item_id)
            item_add.set_count(count)
        "pet":
            if tokens.size() != 6 or str(tokens[2]).to_lower() != "add":
                gm_command_failed.emit(character_uuid, "GM 宠物命令格式必须是: gm pet add <宠物ID> <品阶1-5> <等级1-140>.")
                return
            if not str(tokens[3]).is_valid_int():
                gm_command_failed.emit(character_uuid, "GM 宠物资源 ID 必须是正整数.")
                return
            if not str(tokens[4]).is_valid_int():
                gm_command_failed.emit(character_uuid, "GM 宠物品阶必须是 1-5 的整数.")
                return
            if not str(tokens[5]).is_valid_int():
                gm_command_failed.emit(character_uuid, "GM 宠物等级必须是 1-140 的整数.")
                return
            var pet_id := int(tokens[3])
            var pet_grade := int(tokens[4])
            var pet_level := int(tokens[5])
            if pet_id < GPB.AssetID.AssetIDRange_Pet_Start or pet_id > GPB.AssetID.AssetIDRange_Pet_End:
                gm_command_failed.emit(character_uuid, "GM 宠物资源 ID 不在有效范围内.")
                return
            if pet_grade <= GPB.PetGrade.PetGrade_Unspecified or pet_grade >= GPB.PetGrade.PetGrade_Max:
                gm_command_failed.emit(character_uuid, "GM 宠物品阶必须是 1-5 的整数.")
                return
            if pet_level < GPB.Constants.Constants_Level_Min or pet_level > GPB.Constants.Constants_Level_Max:
                gm_command_failed.emit(character_uuid, "GM 宠物等级必须是 1-140 的整数.")
                return
            var pet_add = req.new_pet_add()
            pet_add.set_pet_id(pet_id)
            pet_add.set_pet_grade(pet_grade)
            pet_add.set_level(pet_level)
        _:
            gm_command_failed.emit(character_uuid, "当前聊天通道仅支持 GM 命令: gm item add <道具ID> <数量>、gm pet add <宠物ID> <品阶1-5> <等级1-140> 或 gm mail add <主题>|<正文>.")
            return
    pending_gm_character_uuid_list.append(character_uuid)
    _send_request(MSG_GM_COMMAND_REQ, req.to_bytes())

func send_character_mailbox_get(character_uuid: int) -> void:
    character_uuid = int(character_uuid)
    if not is_authenticated():
        character_mailbox_get_failed.emit(character_uuid, "gateway 尚未登录, 无法获取邮箱.")
        return
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        character_mailbox_get_failed.emit(character_uuid, "邮箱角色 UUID 无效或不属于当前账号.")
        return
    if pending_character_mailbox_get_uuid_list.has(character_uuid):
        return
    var req = GPB.CharacterMailboxGetReq.new()
    req.set_character_uuid(character_uuid)
    pending_character_mailbox_get_uuid_list.append(character_uuid)
    _send_request(MSG_CHARACTER_MAILBOX_GET_REQ, req.to_bytes())

func send_character_mail_read(character_uuid: int, mail_uuid: int) -> void:
    var request := {"character_uuid": int(character_uuid), "mail_uuid": int(mail_uuid)}
    if not _validate_character_mail_request(request, "标记邮件已读"):
        character_mail_read_failed.emit(int(character_uuid), int(mail_uuid), 0, "邮件或角色 UUID 无效.")
        return
    if _pending_character_mail_request_index(pending_character_mail_read_request_list, int(character_uuid), int(mail_uuid)) >= 0:
        return
    var req = GPB.CharacterMailReadReq.new()
    req.set_character_uuid(int(character_uuid))
    req.set_mail_uuid(int(mail_uuid))
    pending_character_mail_read_request_list.append(request)
    _send_request(MSG_CHARACTER_MAIL_READ_REQ, req.to_bytes())

func send_character_mail_delete(character_uuid: int, mail_uuid: int) -> void:
    var request := {"character_uuid": int(character_uuid), "mail_uuid": int(mail_uuid)}
    if not _validate_character_mail_request(request, "删除邮件"):
        character_mail_delete_failed.emit(int(character_uuid), int(mail_uuid), 0, "邮件或角色 UUID 无效.")
        return
    if _pending_character_mail_request_index(pending_character_mail_delete_request_list, int(character_uuid), int(mail_uuid)) >= 0:
        return
    var req = GPB.CharacterMailDeleteReq.new()
    req.set_character_uuid(int(character_uuid))
    req.set_mail_uuid(int(mail_uuid))
    pending_character_mail_delete_request_list.append(request)
    _send_request(MSG_CHARACTER_MAIL_DELETE_REQ, req.to_bytes())

func send_combat_round_action(character_uuid: int, battle_id: String, round_number: int, unit_key, skill_id: int, target_unit = null, switch_pet_uuid: int = 0, item_id: int = 0, item_uuid: int = 0, item_count: int = 0, equipment_type: int = 0, equipment_uuid: int = 0) -> bool:
    if not is_authenticated():
        push_warning("gateway 尚未登录, 无法提交战斗出手.")
        return false
    character_uuid = int(character_uuid)
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        push_warning("战斗出手角色 UUID 无效: %d." % character_uuid)
        return false
    if unit_key == null or skill_id <= 0:
        push_warning("战斗技能缺少出手单位或技能 ID.")
        return false

    if switch_pet_uuid < 0:
        push_warning("换宠 UUID 不能为负数.")
        return false
    if item_id < 0 or item_uuid < 0 or item_count < 0:
        push_warning("战斗道具参数不能为负数.")
        return false
    if equipment_type < 0 or equipment_uuid < 0:
        push_warning("战斗换装参数不能为负数.")
        return false
    var req = _new_combat_round_action_req(battle_id, round_number, unit_key, skill_id, target_unit, switch_pet_uuid, item_id, item_uuid, item_count, equipment_type, equipment_uuid)
    _send_request(MSG_COMBAT_ROUND_ACTION_REQ, req.to_bytes())
    return true

func _new_combat_round_action_req(battle_id: String, round_number: int, unit_key, skill_id: int, target_unit = null, switch_pet_uuid: int = 0, item_id: int = 0, item_uuid: int = 0, item_count: int = 0, equipment_type: int = 0, equipment_uuid: int = 0):
    var req = GPB.CombatRoundActionReq.new()
    req.set_battle_id(battle_id)
    req.set_round(round_number)
    _copy_combat_unit_key(unit_key, req.new_unit_key())
    req.set_skill_id(skill_id)
    if target_unit != null:
        _copy_combat_unit_key(target_unit, req.new_arg_target_unit())
    if switch_pet_uuid > 0:
        req.set_arg_switch_pet_uuid(switch_pet_uuid)
    if item_id > 0:
        req.set_arg_item_id(item_id)
        req.set_arg_item_uuid(item_uuid)
        req.set_arg_item_count(item_count)
    if equipment_type > 0 and equipment_uuid > 0:
        req.set_arg_equipment_type(equipment_type)
        req.set_arg_equipment_uuid(equipment_uuid)
    return req

func send_combat_flow_complete(character_uuid: int) -> void:
    if not is_authenticated():
        push_warning("gateway 尚未登录, 无法确认战斗流程完成.")
        return
    character_uuid = int(character_uuid)
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        push_warning("战斗流程完成参数无效: character=%d." % character_uuid)
        return

    var req = GPB.CombatFlowCompleteReq.new()
    req.set_character_uuid(character_uuid)
    _send_request(MSG_COMBAT_FLOW_COMPLETE_REQ, req.to_bytes())

func _process(delta: float) -> void:
    tcp.poll()
    var status := tcp.get_status()
    match status:
        StreamPeerTCP.STATUS_CONNECTING:
            if _connect_timed_out(CONNECT_TIMEOUT_SECONDS):
                _fail("连接 gateway 超时.")
        StreamPeerTCP.STATUS_CONNECTED:
            if not connected:
                connected = true
                _send_account_verify_req()
            _read_available_packets()
            _tick_heartbeat(delta)
        StreamPeerTCP.STATUS_ERROR:
            _fail("gateway 连接错误.")
        StreamPeerTCP.STATUS_NONE:
            if connected:
                _disconnect("gateway 连接已断开.")

func _send_account_verify_req() -> void:
    if verify_sent:
        return
    verify_sent = true
    verify_sent_ticks_ms = Time.get_ticks_msec()

    var req = GPB.AccountVerifyReq.new()
    req.set_aid(int(login_session["aid"]))
    req.set_connect_ticket(str(login_session["connectTicket"]))
    _send_request(MSG_ACCOUNT_VERIFY_REQ, req.to_bytes())

func _send_account_record_req() -> void:
    var req = GPB.AccountRecordReq.new()
    _send_request(MSG_ACCOUNT_RECORD_REQ, req.to_bytes())

func _send_character_create_req(slot_index: int = 0, character_id: int = 0, character_nick: String = "", character_elemental: Dictionary = {}, character_attribute: Dictionary = {}) -> void:
    var req = GPB.CharacterCreateReq.new()
    req.set_character_slot_index(slot_index)
    req.set_character_id(character_id)
    req.set_character_nick(character_nick)
    var elemental = req.new_character_elemental()
    elemental.set_earth(_character_elemental_value(character_elemental, "earth"))
    elemental.set_water(_character_elemental_value(character_elemental, "water"))
    elemental.set_fire(_character_elemental_value(character_elemental, "fire"))
    elemental.set_wind(_character_elemental_value(character_elemental, "wind"))
    var attribute = req.new_character_attribute()
    attribute.set_vitality(_character_attribute_value(character_attribute, "vitality"))
    attribute.set_strength(_character_attribute_value(character_attribute, "strength"))
    attribute.set_toughness(_character_attribute_value(character_attribute, "toughness"))
    attribute.set_dexterity(_character_attribute_value(character_attribute, "dexterity"))
    _send_request(MSG_CHARACTER_CREATE_REQ, req.to_bytes())

func _validate_character_elemental(character_elemental: Dictionary) -> String:
    var total := 0
    var active_indexes: Array[int] = []
    for index in range(Constants.ELEMENT_KEYS.size()):
        var key := str(Constants.ELEMENT_KEYS[index])
        if not character_elemental.has(key):
            return "角色元素缺少%s属性." % _character_elemental_label(key)
        var raw_value = character_elemental[key]
        if not (raw_value is int or raw_value is float):
            return "角色元素%s必须是数字." % _character_elemental_label(key)
        var raw_number := float(raw_value)
        if raw_number != float(int(raw_number)):
            return "角色元素%s必须是整数." % _character_elemental_label(key)
        if raw_number < 0.0 or raw_number > float(GPB.Constants.Constants_Elemental_Total_Point):
            return "角色元素%s必须在 0-%d." % [_character_elemental_label(key), int(GPB.Constants.Constants_Elemental_Total_Point)]
        var value := int(raw_number)
        total += value
        if value > 0:
            active_indexes.append(index)
    if total != int(GPB.Constants.Constants_Elemental_Total_Point):
        return "地水火风总和需为 %d." % int(GPB.Constants.Constants_Elemental_Total_Point)
    if not _is_character_elemental_active_indexes_valid(active_indexes):
        return "地水火风只能选择单元素或两个相邻元素."
    return ""

func _is_character_elemental_active_indexes_valid(active_indexes: Array[int]) -> bool:
    if active_indexes.size() == 1:
        return true
    if active_indexes.size() != 2:
        return false

    var distance: int = absi(active_indexes[0] - active_indexes[1])
    return distance == 1 or distance == Constants.ELEMENT_KEYS.size() - 1

func _character_elemental_value(character_elemental: Dictionary, key: String) -> int:
    return int(character_elemental.get(key, 0))

func _character_elemental_label(key: String) -> String:
    return str(Constants.ELEMENT_LABEL_BY_ENUM.get(int(Constants.ELEMENT_ENUM_BY_KEY.get(key, GPB.AssetElemental.AssetElemental_Unspecified)), key))

func _validate_character_attribute(character_attribute: Dictionary) -> String:
    var total := 0
    for raw_key in Constants.CHARACTER_ATTRIBUTE_KEYS:
        var key := str(raw_key)
        if not character_attribute.has(key):
            return "角色状态缺少%s." % _character_attribute_label(key)
        var raw_value = character_attribute[key]
        if not (raw_value is int or raw_value is float):
            return "角色状态%s必须是数字." % _character_attribute_label(key)
        var raw_number := float(raw_value)
        if raw_number != float(int(raw_number)):
            return "角色状态%s必须是整数." % _character_attribute_label(key)
        if raw_number < 0.0 or raw_number > 20.0:
            return "角色状态%s必须在 0-20." % _character_attribute_label(key)
        total += int(raw_number)

    if total != 20:
        return "体力腕力耐力速度总和需为 20."
    return ""

func _character_attribute_value(character_attribute: Dictionary, key: String) -> int:
    return int(character_attribute.get(key, 0))

func _character_attribute_label(key: String) -> String:
    return str(Constants.CHARACTER_ATTRIBUTE_LABEL_BY_KEY.get(key, key))

func _send_heartbeat_req() -> void:
    if heartbeat_session.is_empty() or heartbeat_request_pending:
        return

    var req = GPB.AccountHeartbeatReq.new()
    req.set_last_heartbeat_session(heartbeat_session)
    heartbeat_request_pending = true
    heartbeat_sent_ticks_ms = Time.get_ticks_msec()
    _send_request(MSG_ACCOUNT_HEARTBEAT_REQ, req.to_bytes())

func _send_character_online_req(character_uuid: int) -> void:
    var req = GPB.CharacterOnlineReq.new()
    req.set_character_uuid(character_uuid)
    _send_request(MSG_CHARACTER_ONLINE_REQ, req.to_bytes())

func _send_character_offline_req(character_uuid: int) -> void:
    var req = GPB.CharacterOfflineReq.new()
    req.set_character_uuid(character_uuid)
    _send_request(MSG_CHARACTER_OFFLINE_REQ, req.to_bytes())

func _send_request(message_id: int, body: PackedByteArray) -> void:
    var packet := _pack_packet(message_id, 0, int(login_session["aid"]), body)
    var err := tcp.put_data(packet)
    if err != OK:
        _fail("发送 gateway 请求失败: %s." % error_string(err))
        return


func _read_available_packets() -> void:
    var available := tcp.get_available_bytes()
    if available <= 0:
        return

    var result := tcp.get_partial_data(available)
    var err := int(result[0])
    if err != OK:
        _fail("读取 gateway 数据失败: %s." % error_string(err))
        return

    incoming.append_array(result[1] as PackedByteArray)
    _consume_packets()

func _consume_packets() -> void:
    while incoming.size() >= HEADER_SIZE:
        var packet_length := _read_u32_le(incoming, 0)
        if packet_length < HEADER_SIZE or packet_length > MAX_PACKET_SIZE:
            _fail("gateway 包长度非法: %d." % packet_length)
            return
        if incoming.size() < packet_length:
            return

        var message_id := _read_u32_le(incoming, 4)
        var result_id := _read_u32_le(incoming, 12)
        var body := incoming.slice(HEADER_SIZE, packet_length)
        incoming = incoming.slice(packet_length)
        _handle_packet(message_id, result_id, body)

func _handle_packet(message_id: int, result_id: int, body: PackedByteArray) -> void:
    if result_id != RESULT_SUCCESS:
        var message := "请求失败, messageID=0x%X, resultID=%d." % [message_id, result_id]
        var show_error_popup := true
        if message_id == MSG_PET_CARRY_STATUS_SET_RES:
            message = "修改宠物状态失败, 服务端拒绝请求(resultID=%d)." % result_id
        elif message_id == MSG_PET_WAREHOUSE_DEPOSIT_RES:
            message = "宠物入库失败, 服务端拒绝请求(resultID=%d)." % result_id
        elif message_id == MSG_PET_WAREHOUSE_WITHDRAW_RES:
            message = "宠物取出失败, 服务端拒绝请求(resultID=%d)." % result_id
        elif message_id == MSG_PET_NICK_SET_RES:
            message = "修改宠物昵称失败, 服务端拒绝请求(resultID=%d)." % result_id
        elif message_id == MSG_PET_SKILL_SET_RES:
            var request := _take_pending_pet_skill_set_request()
            message = "管理宠物技能失败, 服务端拒绝请求(resultID=%d)." % result_id
            pet_skill_set_failed.emit(
                int(request.get("character_uuid", 0)),
                int(request.get("pet_uuid", 0)),
                int(request.get("slot_index", -1)),
                message
            )
            show_error_popup = false
        elif message_id == MSG_ITEM_USE_RES:
            pending_item_use_request_by_character.clear()
            message = "使用道具失败, 服务端拒绝请求(resultID=%d)." % result_id
        elif message_id in [MSG_ITEM_SYNTHESIS_RES, MSG_EQUIPMENT_SKILL_ATTACH_RES, MSG_EQUIPMENT_ELEMENT_ATTACH_RES]:
            var request := _take_pending_item_processing_request()
            if request.is_empty():
                request["mode"] = _processing_mode_for_response_message(message_id)
            message = "加工失败, 服务端拒绝请求(resultID=%d)." % result_id
            _emit_item_processing_failed(request, message)
            show_error_popup = false
        elif message_id == MSG_ITEM_WAREHOUSE_DEPOSIT_RES:
            message = "物品存入仓库失败, 服务端拒绝请求(resultID=%d)." % result_id
        elif message_id == MSG_ITEM_WAREHOUSE_WITHDRAW_RES:
            message = "物品从仓库取出失败, 服务端拒绝请求(resultID=%d)." % result_id
        elif message_id == MSG_SHOP_PURCHASE_RES:
            var request := _take_pending_shop_purchase_request()
            var character_uuid := int(request.get("character_uuid", 0))
            message = "购买失败, 服务端拒绝请求(resultID=%d)." % result_id
            shop_purchase_failed.emit(character_uuid, message, false)
            show_error_popup = false
        elif message_id == MSG_NPC_INTERACTION_RES:
            var request := _take_pending_npc_interaction_request()
            message = "NPC 挑战失败, 服务端拒绝请求(resultID=%d)." % result_id
            npc_interaction_failed.emit(
                int(request.get("character_uuid", 0)),
                int(request.get("npc_entity_id", 0)),
                int(request.get("option_id", 0)),
                result_id,
                message
            )
            show_error_popup = false
        elif message_id == MSG_CHARACTER_CREATE_RES:
            pending_character_create_slot_index = -1
            message = "创建角色失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_create_failed.emit(message)
        elif message_id == MSG_CHARACTER_SETTING_SET_RES:
            var character_uuid := _take_pending_character_setting_uuid()
            message = "修改角色设置失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_setting_set_failed.emit(character_uuid, message)
        elif message_id == MSG_CHARACTER_MAP_ENTER_RES:
            var request := _take_pending_character_map_request()
            message = "进入地图失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_map_enter_failed.emit(int(request.get("character_uuid", 0)), int(request.get("map_id", 0)), result_id, message)
            show_error_popup = false
        elif message_id == MSG_MOVE_PATH_RES:
            var failed_character_uuid := 0
            if not pending_move_character_uuid_list.is_empty():
                failed_character_uuid = pending_move_character_uuid_list.pop_front()
            var response = GPB.MovePathRes.new()
            var movement = null
            if not body.is_empty() and response.from_bytes(body) == GPB.PB_ERR.NO_ERRORS:
                failed_character_uuid = int(response.get_character_uuid())
                movement = response.get_movement()
            move_path_rejected.emit(failed_character_uuid, movement)
            show_error_popup = false
        elif message_id == MSG_CHARACTER_TEAM_OPERATION_RES:
            var request := _take_pending_character_team_request()
            message = "队伍操作失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_team_operation_failed.emit(int(request.get("character_uuid", 0)), int(request.get("operation_case", 0)), result_id, message)
            show_error_popup = false
        elif message_id == MSG_CHARACTER_ATTRIBUTE_ADD_RES:
            var request := _take_pending_character_attribute_request()
            message = "增加角色属性失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_attribute_add_failed.emit(int(request.get("character_uuid", 0)), message)
        elif message_id == MSG_CHARACTER_ATTRIBUTE_RESET_RES:
            var character_uuid := _take_pending_character_attribute_reset_uuid()
            message = "重置角色属性失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_attribute_reset_failed.emit(character_uuid, message)
        elif message_id == MSG_CHARACTER_EQUIPMENT_REPLACE_RES:
            var request := _take_pending_character_equipment_replace_request()
            message = "更换角色装备失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_equipment_replace_failed.emit(int(request.get("character_uuid", 0)), message)
            show_error_popup = false
        elif message_id == MSG_GM_COMMAND_RES:
            message = "GM 命令执行失败, 服务端拒绝请求(resultID=%d)." % result_id
            gm_command_failed.emit(_take_pending_gm_character_uuid(), message)
        elif message_id == MSG_CHARACTER_MAILBOX_GET_RES:
            var character_uuid := _take_pending_character_mailbox_get_uuid()
            message = "获取邮箱失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_mailbox_get_failed.emit(character_uuid, message)
        elif message_id == MSG_CHARACTER_MAIL_READ_RES:
            var request := _take_pending_character_mail_request(pending_character_mail_read_request_list)
            message = "邮件已不存在." if result_id == RESULT_NOT_FOUND else "标记邮件已读失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_mail_read_failed.emit(int(request.get("character_uuid", 0)), int(request.get("mail_uuid", 0)), result_id, message)
        elif message_id == MSG_CHARACTER_MAIL_DELETE_RES:
            var request := _take_pending_character_mail_request(pending_character_mail_delete_request_list)
            message = "邮件已不存在." if result_id == RESULT_NOT_FOUND else "删除邮件失败, 服务端拒绝请求(resultID=%d)." % result_id
            character_mail_delete_failed.emit(int(request.get("character_uuid", 0)), int(request.get("mail_uuid", 0)), result_id, message)
        elif message_id == MSG_TASK_ACCEPT_RES:
            var request := _take_pending_task_request("accept")
            message = "接取任务失败, 服务端拒绝请求(resultID=%d)." % result_id
            task_accept_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), result_id, message)
            show_error_popup = false
        elif message_id == MSG_TASK_SUBMIT_RES:
            var request := _take_pending_task_request("submit")
            message = "提交任务步骤失败, 服务端拒绝请求(resultID=%d)." % result_id
            task_submit_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), int(request.get("step_id", 0)), result_id, message)
            show_error_popup = false
        elif message_id == MSG_TASK_REWARD_CLAIM_RES:
            var request := _take_pending_task_request("claim")
            message = "领取任务奖励失败, 服务端拒绝请求(resultID=%d)." % result_id
            task_reward_claim_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), int(request.get("step_id", 0)), result_id, message)
            show_error_popup = false
        elif message_id == MSG_TASK_CHALLENGE_RES:
            var request := _take_pending_task_request("challenge")
            message = "挑战任务失败, 请确认角色与当前步骤状态(resultID=%d)." % result_id
            task_challenge_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), int(request.get("step_id", 0)), result_id, message)
            show_error_popup = false
        gateway_error.emit(message_id, result_id, message)
        if show_error_popup:
            _show_gateway_error(message)
        return
    match message_id:
        MSG_ACCOUNT_VERIFY_RES:
            _handle_account_verify_res(body)
        MSG_ACCOUNT_RECORD_RES:
            _handle_account_record_res(body)
        MSG_CHARACTER_CREATE_RES:
            _handle_character_create_res(body)
        MSG_ACCOUNT_HEARTBEAT_RES:
            _handle_account_heartbeat_res(body)
        MSG_AUTO_ENCOUNTER_SET_RES:
            _handle_auto_encounter_set_res(body)
        MSG_COMBAT_BATTLE_START_NOTIFY:
            _handle_combat_battle_start_notify(body)
        MSG_COMBAT_ROUND_ACTION_RES:
            _handle_combat_round_action_res(body)
        MSG_COMBAT_ROUND_RESULT_NOTIFY:
            _handle_combat_round_result_notify(body)
        MSG_COMBAT_FLOW_COMPLETE_RES:
            _handle_combat_flow_complete_res(body)
        MSG_CHARACTER_ONLINE_RES:
            _handle_character_online_res(body)
        MSG_CHARACTER_OFFLINE_RES:
            _handle_character_offline_res(body)
        MSG_CHARACTER_SETTING_SET_RES:
            _handle_character_setting_set_res(body)
        MSG_CHARACTER_MAP_ENTER_RES:
            _handle_character_map_enter_res(body)
        MSG_CHARACTER_MAP_EVENT_NOTIFY:
            _handle_character_map_event_notify(body)
        MSG_MOVE_PATH_RES:
            var response = GPB.MovePathRes.new()
            if response.from_bytes(body) == GPB.PB_ERR.NO_ERRORS:
                if not pending_move_character_uuid_list.is_empty():
                    pending_move_character_uuid_list.pop_front()
                move_path_accepted.emit(int(response.get_character_uuid()), response.get_movement())
        MSG_ENTITY_MOVE_NOTIFY:
            var event = GPB.EntityMoveNotify.new()
            if event.from_bytes(body) == GPB.PB_ERR.NO_ERRORS:
                entity_move_received.emit(int(event.get_target_character_uuid()), event)
        MSG_MOVE_SYNC_NOTIFY:
            var event = GPB.MoveSyncNotify.new()
            if event.from_bytes(body) == GPB.PB_ERR.NO_ERRORS:
                move_sync_received.emit(int(event.get_character_uuid()), event)
        MSG_ENTITY_STOP_NOTIFY:
            var event = GPB.EntityStopNotify.new()
            if event.from_bytes(body) == GPB.PB_ERR.NO_ERRORS:
                entity_stop_received.emit(int(event.get_target_character_uuid()), event)
        MSG_TELEPORT_NOTIFY:
            var event = GPB.TeleportNotify.new()
            if event.from_bytes(body) == GPB.PB_ERR.NO_ERRORS:
                var teleported_uuid := int(event.get_character_uuid())
                character_map_enter_completed.emit(teleported_uuid, int(event.get_map_id()), event.get_team_list())
                var movement = GPB.MapMovementState.new()
                movement.new_position().from_bytes(event.get_position().to_bytes())
                map_movement_snapshot_received.emit(teleported_uuid, int(event.get_map_id()), movement)
                teleport_received.emit(teleported_uuid, event)
        MSG_CHARACTER_TEAM_OPERATION_RES:
            _handle_character_team_operation_res(body)
        MSG_CHARACTER_ATTRIBUTE_ADD_RES:
            _handle_character_attribute_add_res(body)
        MSG_CHARACTER_ATTRIBUTE_RESET_RES:
            _handle_character_attribute_reset_res(body)
        MSG_CHARACTER_EQUIPMENT_REPLACE_RES:
            _handle_character_equipment_replace_res(body)
        MSG_PET_CARRY_STATUS_SET_RES:
            _handle_pet_carry_status_set_res(body)
        MSG_PET_WAREHOUSE_DEPOSIT_RES:
            _handle_pet_warehouse_deposit_res(body)
        MSG_PET_WAREHOUSE_WITHDRAW_RES:
            _handle_pet_warehouse_withdraw_res(body)
        MSG_PET_NICK_SET_RES:
            _handle_pet_nick_set_res(body)
        MSG_PET_SKILL_SET_RES:
            _handle_pet_skill_set_res(body)
        MSG_ITEM_WAREHOUSE_DEPOSIT_RES:
            _handle_item_warehouse_deposit_res(body)
        MSG_ITEM_WAREHOUSE_WITHDRAW_RES:
            _handle_item_warehouse_withdraw_res(body)
        MSG_ITEM_USE_RES:
            _handle_item_use_res(body)
        MSG_ITEM_SYNTHESIS_RES:
            _handle_item_synthesis_res(body)
        MSG_EQUIPMENT_SKILL_ATTACH_RES:
            _handle_equipment_skill_attach_res(body)
        MSG_EQUIPMENT_ELEMENT_ATTACH_RES:
            _handle_equipment_element_attach_res(body)
        MSG_SHOP_PURCHASE_RES:
            _handle_shop_purchase_res(body)
        MSG_NPC_INTERACTION_RES:
            _handle_npc_interaction_res(body)
        MSG_GM_COMMAND_RES:
            _handle_gm_command_res(body)
        MSG_CHARACTER_MAILBOX_GET_RES:
            _handle_character_mailbox_get_res(body)
        MSG_CHARACTER_MAIL_READ_RES:
            _handle_character_mail_read_res(body)
        MSG_CHARACTER_MAIL_DELETE_RES:
            _handle_character_mail_delete_res(body)
        MSG_CHARACTER_NOTIFY:
            _handle_character_notify(body)
        MSG_TASK_ACCEPT_RES:
            _handle_task_accept_res(body)
        MSG_TASK_SUBMIT_RES:
            _handle_task_submit_res(body)
        MSG_TASK_REWARD_CLAIM_RES:
            _handle_task_reward_claim_res(body)
        MSG_TASK_CHALLENGE_RES:
            _handle_task_challenge_res(body)
        MSG_CHARACTER_TASK_CHANGED_NOTIFY:
            _handle_character_task_changed_notify(body)
        _:
            push_warning("忽略未知 gateway 消息: 0x%X." % message_id)

func _handle_account_verify_res(body: PackedByteArray) -> void:
    var res = GPB.AccountVerifyRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail("解析 gateway 登录响应失败.")
        return

    heartbeat_session = res.get_heartbeat_session()
    if heartbeat_session.is_empty():
        _fail("gateway 登录响应缺少 heartbeatSession.")
        return

    var server_timestamp_ms := int(res.get_server_timestamp_ms())
    if server_timestamp_ms <= 0:
        _fail("gateway 登录响应缺少 serverTimestampMs.")
        return

    if verify_sent_ticks_ms > 0:
        estimated_one_way_ms = float(Time.get_ticks_msec() - verify_sent_ticks_ms) * 0.5

    login_session["serverTimestampMs"] = server_timestamp_ms
    login_session["heartbeatSession"] = heartbeat_session
    _send_account_record_req()

func _handle_account_record_res(body: PackedByteArray) -> void:
    var res = GPB.AccountRecordRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail("解析账号档案失败.")
        return

    var account_record = res.get_account_record()
    if account_record == null:
        _fail("账号档案为空.")
        return

    var record_error := _validate_account_record(account_record)
    if not record_error.is_empty():
        _fail(record_error)
        return
    var effective_attribute_list: Array = res.get_character_effective_attribute_list()
    var effective_error := _validate_account_character_effective_attributes(account_record, effective_attribute_list)
    if not effective_error.is_empty():
        _fail(effective_error)
        return

    _complete_auth(account_record, effective_attribute_list)

func _handle_character_create_res(body: PackedByteArray) -> void:
    var slot_index := pending_character_create_slot_index
    pending_character_create_slot_index = -1
    if slot_index < 0:
        character_create_failed.emit("收到没有对应请求的创建角色响应.")
        return
    var res = GPB.CharacterCreateRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        character_create_failed.emit("解析创建角色响应失败.")
        return

    if not auth_completed:
        _fail("未完成登录时收到创建角色响应.")
        return
    if _current_account_record() == null:
        character_create_failed.emit("创建角色响应与当前账号档案不一致.")
        return

    # 新角色交给 GRecord 合并到当前档案, 网关不再拼装或回写账号快照.
    character_create_completed.emit(slot_index, res.get_character_record())

func _handle_account_heartbeat_res(body: PackedByteArray) -> void:
    var res = GPB.AccountHeartbeatRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail("解析 gateway 心跳响应失败.")
        return

    heartbeat_session = res.get_next_heartbeat_session()
    heartbeat_request_pending = false
    if heartbeat_sent_ticks_ms > 0:
        estimated_one_way_ms = lerpf(estimated_one_way_ms, float(Time.get_ticks_msec() - heartbeat_sent_ticks_ms) * 0.5, 0.25)
    login_session["heartbeatSession"] = heartbeat_session
    login_session["serverTimestampMs"] = int(res.get_server_timestamp_ms())
    heartbeat_elapsed = 0.0

func _handle_character_online_res(body: PackedByteArray) -> void:
    var res = GPB.CharacterOnlineRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析角色上线响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var luck_state = res.get_luck_state()
    var effective_attribute = res.get_effective_attribute()
    if (
        character_uuid <= 0
        or luck_state == null
        or effective_attribute == null
        or int(effective_attribute.get_character_uuid()) != character_uuid
    ):
        push_warning("角色上线响应缺少角色 UUID、权威运气、有效属性.")
        return
    character_effective_attribute_received.emit(effective_attribute)
    character_online_completed.emit(character_uuid, luck_state)
    character_map_snapshot_received.emit(character_uuid, [])

func _handle_character_offline_res(body: PackedByteArray) -> void:
    var res = GPB.CharacterOfflineRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析角色下线响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    if character_uuid <= 0:
        push_warning("角色下线响应缺少角色 UUID.")
        return
    _remove_character_from_battle_routes(character_uuid)
    character_offline_completed.emit(character_uuid)

func _handle_character_setting_set_res(body: PackedByteArray) -> void:
    var res = GPB.CharacterSettingSetRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        character_setting_set_failed.emit(_take_pending_character_setting_uuid(), "解析角色设置响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var pending_index := pending_character_setting_uuid_list.find(character_uuid)
    if character_uuid <= 0 or not _has_character_uuid(character_uuid) or pending_index < 0:
        character_setting_set_failed.emit(_take_pending_character_setting_uuid(), "角色设置响应缺少有效角色或对应请求.")
        return
    pending_character_setting_uuid_list.remove_at(pending_index)
    # Godobuf 解码 oneof 时会填充字段状态, 但不会恢复 get_action_case() 的运行态值.
    var has_team_enabled := res.has_team_enabled()
    var has_duel_enabled := res.has_duel_enabled()
    if has_team_enabled == has_duel_enabled:
        character_setting_set_failed.emit(character_uuid, "角色设置响应缺少有效的设置动作.")
        return
    var action_case := int(GPB.CharacterSettingSetRes.ActionCase.TEAM_ENABLED) if has_team_enabled else int(GPB.CharacterSettingSetRes.ActionCase.DUEL_ENABLED)
    var enabled := false
    if has_team_enabled:
        enabled = bool(res.get_team_enabled())
    else:
        enabled = bool(res.get_duel_enabled())
    character_setting_set_completed.emit(character_uuid, action_case, enabled)

func _handle_character_map_enter_res(body: PackedByteArray) -> void:
    var response = GPB.CharacterMapEnterRes.new()
    if response.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        var request := _take_pending_character_map_request()
        character_map_enter_failed.emit(int(request.get("character_uuid", 0)), int(request.get("map_id", 0)), RESULT_UNCERTAIN, "解析进入地图响应失败.")
        return
    var character_uuid := int(response.get_character_uuid())
    var map_id := int(response.get_map_id())
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        var request := _take_pending_character_map_request()
        character_map_enter_failed.emit(int(request.get("character_uuid", 0)), int(request.get("map_id", 0)), RESULT_UNCERTAIN, "进入地图响应缺少当前账号中的有效角色.")
        return

    var pending_index := _pending_character_map_request_index(character_uuid)
    if pending_index >= 0:
        var request := pending_character_map_request_list[pending_index]
        var expected_map_id := int(request.get("map_id", 0))
        pending_character_map_request_list.remove_at(pending_index)
        if map_id != expected_map_id:
            character_map_enter_failed.emit(character_uuid, expected_map_id, RESULT_UNCERTAIN, "进入地图响应的地图 ID 与请求不一致.")
            return

    # 队长进入练级地图时, 服务端也会向没有发起请求的队员发送独立响应.
    # 因此有效响应不强制要求本地存在等待请求, 但发起者的等待状态必须在匹配后清除.
    character_map_enter_completed.emit(character_uuid, map_id, response.get_team_list())
    map_movement_snapshot_received.emit(character_uuid, map_id, response.get_self_movement())

func _handle_character_map_event_notify(body: PackedByteArray) -> void:
    var event = GPB.CharacterMapEventNotify.new()
    if event.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析地图角色事件失败.")
        return
    var character_uuid := int(event.get_target_character_uuid())
    if (
        character_uuid <= 0
        or not _has_character_uuid(character_uuid)
        or int(event.get_event_case()) == int(GPB.CharacterMapEventNotify.EventCase.EVENT_NOT_SET)
    ):
        push_warning("地图角色事件缺少当前账号中的有效角色或事件内容.")
        return
    character_map_event_received.emit(character_uuid, event)

func _handle_character_team_operation_res(body: PackedByteArray) -> void:
    var res = GPB.CharacterTeamOperationRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        var request := _take_pending_character_team_request()
        character_team_operation_failed.emit(int(request.get("character_uuid", 0)), int(request.get("operation_case", 0)), RESULT_UNCERTAIN, "解析队伍操作响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var pending_index := _pending_character_team_request_index(character_uuid)
    if character_uuid <= 0 or pending_index < 0:
        var request := _take_pending_character_team_request()
        character_team_operation_failed.emit(int(request.get("character_uuid", 0)), int(request.get("operation_case", 0)), RESULT_UNCERTAIN, "队伍操作响应缺少对应请求.")
        return
    var request := pending_character_team_request_list[pending_index]
    var expected_operation_case := int(request.get("operation_case", 0))
    var operation_case := int(res.get_operation_case())
    if operation_case != expected_operation_case or not _is_character_team_operation_response_valid(res, operation_case):
        pending_character_team_request_list.remove_at(pending_index)
        character_team_operation_failed.emit(character_uuid, expected_operation_case, RESULT_UNCERTAIN, "队伍操作响应结构与请求不一致.")
        return
    pending_character_team_request_list.remove_at(pending_index)
    character_team_operation_completed.emit(character_uuid, operation_case)

func _is_character_team_operation_response_valid(response, operation_case: int) -> bool:
    match operation_case:
        int(GPB.CharacterTeamOperationRes.OperationCase.JOIN):
            return response.has_join() and response.get_join() != null
        int(GPB.CharacterTeamOperationRes.OperationCase.LEAVE):
            return response.has_leave() and response.get_leave() != null
        int(GPB.CharacterTeamOperationRes.OperationCase.DISBAND):
            return response.has_disband() and response.get_disband() != null
        int(GPB.CharacterTeamOperationRes.OperationCase.KICK):
            return response.has_kick() and response.get_kick() != null
    return false

func _handle_character_attribute_add_res(body: PackedByteArray) -> void:
    var res = GPB.CharacterAttributeAddRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        var request := _take_pending_character_attribute_request()
        character_attribute_add_failed.emit(int(request.get("character_uuid", 0)), "解析角色属性响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var attribute_type := int(res.get_attribute_type())
    var pending_index := _pending_character_attribute_request_index(character_uuid, attribute_type)
    if character_uuid <= 0 or not _has_character_uuid(character_uuid) or pending_index < 0:
        var request := _take_pending_character_attribute_request()
        character_attribute_add_failed.emit(int(request.get("character_uuid", 0)), "角色属性响应缺少有效角色或对应请求.")
        return
    pending_character_attribute_request_list.remove_at(pending_index)
    character_attribute_add_completed.emit(character_uuid, attribute_type)

func _handle_character_attribute_reset_res(body: PackedByteArray) -> void:
    var res = GPB.CharacterAttributeResetRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        character_attribute_reset_failed.emit(_take_pending_character_attribute_reset_uuid(), "解析角色属性重置响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var pending_index := pending_character_attribute_reset_uuid_list.find(character_uuid)
    if character_uuid <= 0 or not _has_character_uuid(character_uuid) or pending_index < 0:
        character_attribute_reset_failed.emit(_take_pending_character_attribute_reset_uuid(), "角色属性重置响应缺少有效角色或对应请求.")
        return
    pending_character_attribute_reset_uuid_list.remove_at(pending_index)
    character_attribute_reset_completed.emit(character_uuid)

func _handle_character_equipment_replace_res(body: PackedByteArray) -> void:
    var res = GPB.CharacterEquipmentReplaceRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        var request := _take_pending_character_equipment_replace_request()
        character_equipment_replace_failed.emit(int(request.get("character_uuid", 0)), "解析角色换装响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var equipment_type := int(res.get_equipment_type())
    var pending_index := _pending_character_equipment_replace_request_index(character_uuid, equipment_type)
    var requested_equipment_uuid := -1
    if pending_index >= 0:
        requested_equipment_uuid = int(pending_character_equipment_replace_request_list[pending_index].get("equipment_uuid", -1))
    var replaced_equipment = res.get_equipment()
    if (
        character_uuid <= 0
        or not _has_character_uuid(character_uuid)
        or not Constants.CHARACTER_EQUIPMENT_SLOT_FIELDS.has(equipment_type)
        or pending_index < 0
        or requested_equipment_uuid < 0
        or res.get_item_bag() == null
        or res.get_effective_attribute() == null
        or int(res.get_effective_attribute().get_character_uuid()) != character_uuid
        or (requested_equipment_uuid == 0 and replaced_equipment != null)
        or (
            requested_equipment_uuid > 0
            and (replaced_equipment == null or int(replaced_equipment.get_uuid()) != requested_equipment_uuid)
        )
    ):
        var request := _take_pending_character_equipment_replace_request()
        character_equipment_replace_failed.emit(int(request.get("character_uuid", 0)), "角色换装响应缺少有效状态或对应请求.")
        return
    pending_character_equipment_replace_request_list.remove_at(pending_index)
    character_equipment_replace_completed.emit(res)


func _handle_pet_carry_status_set_res(body: PackedByteArray) -> void:
    var res = GPB.PetCarryStatusSetRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _show_gateway_error("解析宠物状态修改响应失败.")
        return

    var character_uuid := int(res.get_character_uuid())
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("宠物状态修改响应的角色 UUID 无效.")
        return

    var change_list: Array = []
    var seen_pet_uuids: Dictionary = {}
    for change in res.get_change_list():
        if change == null:
            _show_gateway_error("宠物状态修改响应包含空变更.")
            return
        var pet_uuid := int(change.get_pet_uuid())
        var carry_status := int(change.get_carry_status())
        if pet_uuid <= 0 or seen_pet_uuids.has(pet_uuid) or not _is_pet_carry_status_valid(carry_status):
            _show_gateway_error("宠物状态修改响应包含非法或重复的状态变更.")
            return
        seen_pet_uuids[pet_uuid] = true
        change_list.append({
            "pet_uuid": pet_uuid,
            "carry_status": carry_status,
        })

    pet_carry_status_set_completed.emit(character_uuid, change_list)

func _handle_pet_warehouse_deposit_res(body: PackedByteArray) -> void:
    var res = GPB.PetWarehouseDepositRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _show_gateway_error("解析宠物入库响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var pet_uuid := int(res.get_pet_uuid())
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("宠物入库响应的角色 UUID 无效.")
        return
    if pet_uuid <= 0 or not _has_carried_pet_uuid(character_uuid, pet_uuid):
        _show_gateway_error("宠物入库响应的宠物 UUID 无效.")
        return
    pet_warehouse_deposit_completed.emit(character_uuid, pet_uuid)

func _handle_pet_warehouse_withdraw_res(body: PackedByteArray) -> void:
    var res = GPB.PetWarehouseWithdrawRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _show_gateway_error("解析宠物取出响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var pet_uuid := int(res.get_pet_uuid())
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("宠物取出响应的角色 UUID 无效.")
        return
    if pet_uuid <= 0 or not _has_warehouse_pet_uuid(pet_uuid):
        _show_gateway_error("宠物取出响应的宠物 UUID 无效.")
        return
    pet_warehouse_withdraw_completed.emit(character_uuid, pet_uuid)

func _handle_pet_nick_set_res(body: PackedByteArray) -> void:
    var res = GPB.PetNickSetRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _show_gateway_error("解析宠物昵称修改响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var pet_uuid := int(res.get_pet_uuid())
    var nick := str(res.get_nick())
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("宠物昵称修改响应的角色 UUID 无效.")
        return
    if pet_uuid <= 0 or not _has_carried_pet_uuid(character_uuid, pet_uuid):
        _show_gateway_error("宠物昵称修改响应的随身宠物 UUID 无效.")
        return
    if nick != nick.strip_edges() or nick.length() > int(GPB.Constants.Constants_Character_Name_Max_Length):
        _show_gateway_error("宠物昵称修改响应包含非法昵称.")
        return
    pet_nick_set_completed.emit(character_uuid, pet_uuid, nick)

func _handle_pet_skill_set_res(body: PackedByteArray) -> void:
    var request := _take_pending_pet_skill_set_request()
    if request.is_empty():
        pet_skill_set_failed.emit(0, 0, -1, "收到没有对应请求的宠物技能响应.")
        return
    var res = GPB.PetSkillSetRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        pet_skill_set_failed.emit(
            int(request.get("character_uuid", 0)),
            int(request.get("pet_uuid", 0)),
            int(request.get("slot_index", -1)),
			"解析宠物技能响应失败."
        )
        return

    var character_uuid := int(res.get_character_uuid())
    var pet_uuid := int(res.get_pet_uuid())
    var slot_index := int(res.get_slot_index())
    var skill_id := int(res.get_skill_id())
    if (
        character_uuid != int(request.get("character_uuid", 0))
        or pet_uuid != int(request.get("pet_uuid", 0))
        or slot_index != int(request.get("slot_index", -1))
        or skill_id != int(request.get("skill_id", -1))
        or not _has_carried_pet_uuid(character_uuid, pet_uuid)
    ):
        pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, "宠物技能响应与请求不一致.")
        return
    var expected_costs: Dictionary = {}
    if skill_id != 0:
        var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
        var store_entry: ConfigStore.Entry = GCfgMgr.store_config.get_entry(skill_id)
        if skill_entry == null or not skill_entry.usable_by_pet or store_entry == null or store_entry.type != ConfigStore.STORE_TYPE_PET_SKILL or not store_entry.is_purchasable():
            pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, "宠物技能响应引用了不可学习技能.")
            return
        expected_costs = store_entry.total_costs(1)
    if not _cost_results_match(expected_costs, res.get_cost_result_list()):
        pet_skill_set_failed.emit(character_uuid, pet_uuid, slot_index, "宠物技能响应包含非法支付资源结果.")
        return
    pet_skill_set_completed.emit(res)

func _handle_item_warehouse_deposit_res(body: PackedByteArray) -> void:
    var res = GPB.ItemWarehouseDepositRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _show_gateway_error("解析物品入库响应失败.")
        return
    var change := _item_warehouse_response_change(res)
    if change.is_empty():
        return
    item_warehouse_deposit_completed.emit(
        int(res.get_character_uuid()),
        int(change["item_id"]),
        int(change["count"]),
        int(change["equipment_uuid"])
    )

func _handle_item_warehouse_withdraw_res(body: PackedByteArray) -> void:
    var res = GPB.ItemWarehouseWithdrawRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _show_gateway_error("解析物品取出响应失败.")
        return
    var change := _item_warehouse_response_change(res)
    if change.is_empty():
        return
    item_warehouse_withdraw_completed.emit(
        int(res.get_character_uuid()),
        int(change["item_id"]),
        int(change["count"]),
        int(change["equipment_uuid"])
    )

func _item_warehouse_response_change(res) -> Dictionary:
    var character_uuid := int(res.get_character_uuid())
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("物品仓库响应的角色 UUID 无效.")
        return {}
    if res.has_stack():
        var stack = res.get_stack()
        if stack == null:
            _show_gateway_error("物品仓库响应缺少道具变化.")
            return {}
        var item_id := int(stack.get_asset_id())
        var count := int(stack.get_count())
        if item_id < GPB.AssetID.AssetIDRange_Item_Start or item_id >= GPB.AssetID.AssetIDRange_Item_Equipment_Start or count <= 0:
            _show_gateway_error("物品仓库响应包含非法道具变化.")
            return {}
        return {"item_id": item_id, "count": count, "equipment_uuid": 0}
    if res.has_equipment_uuid():
        var equipment_uuid := int(res.get_equipment_uuid())
        if equipment_uuid <= 0:
            _show_gateway_error("物品仓库响应包含非法装备 UUID.")
            return {}
        return {"item_id": 0, "count": 0, "equipment_uuid": equipment_uuid}
    _show_gateway_error("物品仓库响应缺少变化内容.")
    return {}

func _handle_item_use_res(body: PackedByteArray) -> void:
    var res = GPB.ItemUseRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        pending_item_use_request_by_character.clear()
        _show_gateway_error("解析道具使用响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var item_id := int(res.get_item_id())
    var target_pet_uuid := int(res.get_target_pet_uuid())
    pending_item_use_request_by_character.erase(character_uuid)
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("道具使用响应的角色 UUID 无效.")
        return
    if item_id < GPB.AssetID.AssetIDRange_Item_Start or item_id >= GPB.AssetID.AssetIDRange_Item_Equipment_Start:
        _show_gateway_error("道具使用响应的道具 ID 无效.")
        return
    item_use_completed.emit(character_uuid, item_id, target_pet_uuid)

func _handle_item_synthesis_res(body: PackedByteArray) -> void:
    var request := _take_pending_item_processing_request()
    if request.is_empty() or int(request.get("mode", -1)) != PROCESSING_MODE_SYNTHESIS:
        _emit_item_processing_failed(request, "收到没有对应请求的合成响应.")
        return
    var res = GPB.ItemSynthesisRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _emit_item_processing_failed(request, "解析加工响应失败.")
        return

    var character_uuid := int(res.get_character_uuid())
    var pet_uuid := int(res.get_pet_uuid())
    if (
        character_uuid != int(request.get("character_uuid", 0))
        or pet_uuid != int(request.get("pet_uuid", 0))
        or not _has_carried_pet_uuid(character_uuid, pet_uuid)
    ):
        _emit_item_processing_failed(request, "加工响应与请求不一致.")
        return

    var expected_costs: Dictionary = {}
    for material_data in request.get("material_list", []):
        expected_costs[int(material_data["id"])] = int(material_data["count"])
    if not _cost_results_match(expected_costs, res.get_material_cost_result_list()):
        _emit_item_processing_failed(request, "加工响应包含非法素材消耗结果.")
        return

    if bool(res.get_matched()):
        var equipment = res.get_result_equipment() if res.has_result_equipment() else null
        var item_entry: ConfigItem.Entry = null if equipment == null else GCfgMgr.item_config.get_by_id(int(equipment.get_asset_id()))
        if (
            equipment == null
            or int(equipment.get_uuid()) <= 0
            or int(res.get_used_uuid()) != int(equipment.get_uuid())
            or item_entry == null
            or not item_entry.is_equipment()
            or res.has_returned_material()
        ):
            _emit_item_processing_failed(request, "加工成功响应包含非法装备结果.")
            return
    else:
        var returned_material = res.get_returned_material() if res.has_returned_material() else null
        if (
            returned_material == null
            or not expected_costs.has(int(returned_material.get_asset_id()))
            or int(returned_material.get_count()) != 1
            or int(res.get_used_uuid()) != 0
            or res.has_result_equipment()
        ):
            _emit_item_processing_failed(request, "加工未匹配响应包含非法返还素材.")
            return
    item_synthesis_completed.emit(res)

func _handle_equipment_skill_attach_res(body: PackedByteArray) -> void:
    var request := _take_pending_item_processing_request()
    if request.is_empty() or int(request.get("mode", -1)) != PROCESSING_MODE_SKILL_ATTACH:
        if request.is_empty():
            request["mode"] = PROCESSING_MODE_SKILL_ATTACH
        _emit_item_processing_failed(request, "收到没有对应请求的附技能响应.")
        return
    var res = GPB.EquipmentSkillAttachRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _emit_item_processing_failed(request, "解析附技能响应失败.")
        return
    if not _validate_equipment_attachment_response(request, res):
        _emit_item_processing_failed(request, "附技能响应与请求或素材消耗不一致.")
        return
    equipment_skill_attach_completed.emit(res)

func _handle_equipment_element_attach_res(body: PackedByteArray) -> void:
    var request := _take_pending_item_processing_request()
    if request.is_empty() or int(request.get("mode", -1)) != PROCESSING_MODE_ELEMENT_ATTACH:
        if request.is_empty():
            request["mode"] = PROCESSING_MODE_ELEMENT_ATTACH
        _emit_item_processing_failed(request, "收到没有对应请求的附元素响应.")
        return
    var res = GPB.EquipmentElementAttachRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _emit_item_processing_failed(request, "解析附元素响应失败.")
        return
    if not _validate_equipment_attachment_response(request, res):
        _emit_item_processing_failed(request, "附元素响应与请求或素材消耗不一致.")
        return
    equipment_element_attach_completed.emit(res)

func _validate_equipment_attachment_response(request: Dictionary, res) -> bool:
    var character_uuid := int(res.get_character_uuid())
    var pet_uuid := int(res.get_pet_uuid())
    var equipment_uuid := int(res.get_equipment_uuid())
    if (
        character_uuid != int(request.get("character_uuid", 0))
        or pet_uuid != int(request.get("pet_uuid", 0))
        or equipment_uuid != int(request.get("equipment_uuid", 0))
        or not _has_carried_pet_uuid(character_uuid, pet_uuid)
    ):
        return false
    var expected_costs: Dictionary = {}
    for material_data in request.get("material_list", []):
        expected_costs[int(material_data["id"])] = int(material_data["count"])
    if not _cost_results_match(expected_costs, res.get_material_cost_result_list()):
        return false
    var equipment = res.get_result_equipment() if res.has_result_equipment() else null
    var item_entry: ConfigItem.Entry = null if equipment == null else GCfgMgr.item_config.get_by_id(int(equipment.get_asset_id()))
    return (
        equipment != null
        and int(equipment.get_uuid()) == equipment_uuid
        and int(equipment.get_asset_id()) == int(request.get("equipment_asset_id", 0))
        and item_entry != null
        and item_entry.is_equipment()
    )

func _handle_shop_purchase_res(body: PackedByteArray) -> void:
    var request := _take_pending_shop_purchase_request()
    if request.is_empty():
        _fail_shop_purchase_response({}, "收到没有对应请求的商店购买响应.")
        return
    var res = GPB.ShopPurchaseRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail_shop_purchase_response(request, "解析商店购买响应失败.")
        return

    var character_uuid := int(res.get_character_uuid())
    var item_id := int(res.get_item_id())
    var item_count := int(res.get_item_count())
    var quantity := int(res.get_quantity())
    var used_uuid := int(res.get_used_uuid())
    if (
        character_uuid != int(request.get("character_uuid", 0))
        or item_id != int(request.get("item_id", 0))
        or quantity != int(request.get("quantity", 0))
        or not _has_character_uuid(character_uuid)
    ):
        _fail_shop_purchase_response(request, "商店购买响应与请求不一致.")
        return
    var expected_entry = GCfgMgr.store_config.get_entry(item_id)
    if (
        expected_entry == null
        or expected_entry.type == ConfigStore.STORE_TYPE_PET_SKILL
        or item_count != expected_entry.item_count
        or not _cost_results_match(expected_entry.total_costs(quantity), res.get_cost_result_list())
    ):
        _fail_shop_purchase_response(request, "商店购买响应与商店配置不一致.")
        return
    if used_uuid <= 0:
        _fail_shop_purchase_response(request, "商店购买响应包含非法价格或账号状态.")
        return
    var item_entry = GCfgMgr.item_config.get_by_id(item_id)
    if item_entry == null:
        _fail_shop_purchase_response(request, "商店购买响应引用了不存在的商品道具.")
        return
    var total_equipment := item_count * quantity if item_entry.is_equipment() else 0
    var equipment_record_list: Array = res.get_equipment_record_list()
    if equipment_record_list.size() != total_equipment:
        _fail_shop_purchase_response(request, "商店购买响应的装备数量不一致.")
        return
    var first_equipment_uuid := used_uuid - total_equipment + 1
    if first_equipment_uuid <= 0:
        _fail_shop_purchase_response(request, "商店购买响应的装备 UUID 范围无效.")
        return
    for index in range(equipment_record_list.size()):
        var equipment_record = equipment_record_list[index]
        if (
            equipment_record == null
            or int(equipment_record.get_uuid()) != first_equipment_uuid + index
            or int(equipment_record.get_asset_id()) != item_id
        ):
            _fail_shop_purchase_response(request, "商店购买响应包含非法装备实例.")
            return
    var item_remaining_count := int(res.get_item_remaining_count())
    if (item_entry.is_equipment() and item_remaining_count != 0) or (not item_entry.is_equipment() and item_remaining_count <= 0):
        _fail_shop_purchase_response(request, "商店购买响应包含非法可堆叠商品数量.")
        return
    shop_purchase_completed.emit(res)

func _cost_results_match(expected_costs: Dictionary, cost_result_list: Array) -> bool:
    if cost_result_list.size() != expected_costs.size():
        return false
    var seen_item_ids: Dictionary = {}
    for result in cost_result_list:
        if result == null:
            return false
        var item_id := int(result.get_item_id())
        if not expected_costs.has(item_id) or seen_item_ids.has(item_id) or int(result.get_consumed_count()) != int(expected_costs[item_id]) or int(result.get_remaining_count()) < 0:
            return false
        seen_item_ids[item_id] = true
    return true

func _handle_npc_interaction_res(body: PackedByteArray) -> void:
    var response = GPB.NpcInteractionRes.new()
    if response.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail_npc_interaction_response(_take_pending_npc_interaction_request(), "解析 NPC 交互响应失败.")
        return
    var character_uuid := int(response.get_character_uuid())
    var pending_index := _pending_npc_interaction_request_index(character_uuid)
    if pending_index < 0:
        _fail_npc_interaction_response({}, "收到没有对应请求的 NPC 交互响应.")
        return
    var request := pending_npc_interaction_request_list[pending_index] as Dictionary
    pending_npc_interaction_request_list.remove_at(pending_index)
    if (
        character_uuid != int(request.get("character_uuid", 0))
        or int(response.get_npc_entity_id()) != int(request.get("npc_entity_id", 0))
        or int(response.get_option_id()) != int(request.get("option_id", 0))
        or int(response.get_function_id()) != int(GPB.NpcFunctionID.NpcFunctionID_BattleChallenge)
        or not _has_character_uuid(character_uuid)
    ):
        _fail_npc_interaction_response(request, "NPC 交互响应与挑战请求不一致.")
        return
    npc_interaction_completed.emit(response)

func _fail_npc_interaction_response(request: Dictionary, message: String) -> void:
    npc_interaction_failed.emit(
        int(request.get("character_uuid", 0)),
        int(request.get("npc_entity_id", 0)),
        int(request.get("option_id", 0)),
        RESULT_UNCERTAIN,
        message
    )
    _show_gateway_error(message)

func _reject_shop_purchase_locally(character_uuid: int, message: String, protocol_error: bool) -> void:
    shop_purchase_failed.emit(character_uuid, message, protocol_error)
    if protocol_error:
        _show_gateway_error(message)

func _fail_shop_purchase_response(request: Dictionary, message: String) -> void:
    shop_purchase_failed.emit(int(request.get("character_uuid", 0)), message, true)
    _show_gateway_error(message)

func _handle_gm_command_res(body: PackedByteArray) -> void:
    var pending_character_uuid := _take_pending_gm_character_uuid()
    var res = GPB.GMCommandRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        gm_command_failed.emit(pending_character_uuid, "解析 GM 命令响应失败.")
        return

    var character_uuid := int(res.get_character_uuid())
    if pending_character_uuid <= 0:
        gm_command_failed.emit(character_uuid, "收到没有对应请求的 GM 命令响应.")
        return
    if character_uuid != pending_character_uuid or not _has_character_uuid(character_uuid):
        gm_command_failed.emit(pending_character_uuid, "GM 命令响应的角色 UUID 与请求不一致.")
        return
    match int(res.get_result_case()):
        int(GPB.GMCommandRes.ResultCase.ITEM_ADD):
            if not res.has_item_add():
                gm_command_failed.emit(character_uuid, "GM 道具增加响应缺少执行结果.")
                return
            var item_add = res.get_item_add()
            var item_id := int(item_add.get_item_id())
            var added_count := int(item_add.get_added_count())
            if (
                item_id < GPB.AssetID.AssetIDRange_Item_Start
                or item_id >= GPB.AssetID.AssetIDRange_Item_Equipment_Start
                or added_count <= 0
            ):
                gm_command_failed.emit(character_uuid, "GM 道具增加响应包含非法结果.")
                return
            gm_command_completed.emit(character_uuid, {
                "command": "item_add",
                "item_id": item_id,
                "added_count": added_count,
            })
        int(GPB.GMCommandRes.ResultCase.PET_ADD):
            if not res.has_pet_add():
                gm_command_failed.emit(character_uuid, "GM 宠物增加响应缺少执行结果.")
                return
            var pet_add = res.get_pet_add()
            var pet_uuid := int(pet_add.get_pet_uuid())
            var pet_id := int(pet_add.get_pet_id())
            var pet_grade := int(pet_add.get_pet_grade())
            if (
                pet_uuid <= 0
                or pet_id < GPB.AssetID.AssetIDRange_Pet_Start
                or pet_id > GPB.AssetID.AssetIDRange_Pet_End
                or pet_grade <= GPB.PetGrade.PetGrade_Unspecified
                or pet_grade >= GPB.PetGrade.PetGrade_Max
            ):
                gm_command_failed.emit(character_uuid, "GM 宠物增加响应包含非法结果.")
                return
            gm_command_completed.emit(character_uuid, {
                "command": "pet_add",
                "pet_uuid": pet_uuid,
                "pet_id": pet_id,
                "pet_grade": pet_grade,
            })
        int(GPB.GMCommandRes.ResultCase.MAIL_ADD):
            if not res.has_mail_add():
                gm_command_failed.emit(character_uuid, "GM 系统邮件响应缺少执行结果.")
                return
            var mail_uuid := int(res.get_mail_add().get_mail_uuid())
            if mail_uuid <= 0:
                gm_command_failed.emit(character_uuid, "GM 系统邮件响应包含非法邮件 UUID.")
                return
            gm_command_completed.emit(character_uuid, {
                "command": "mail_add",
                "mail_uuid": mail_uuid,
            })
        _:
            gm_command_failed.emit(character_uuid, "GM 命令响应缺少支持的执行结果.")

func _handle_character_mailbox_get_res(body: PackedByteArray) -> void:
    var pending_character_uuid := _take_pending_character_mailbox_get_uuid()
    var res = GPB.CharacterMailboxGetRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        character_mailbox_get_failed.emit(pending_character_uuid, "解析邮箱响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    if pending_character_uuid <= 0 or character_uuid != pending_character_uuid or not _has_character_uuid(character_uuid):
        character_mailbox_get_failed.emit(pending_character_uuid, "邮箱响应的角色 UUID 与请求不一致.")
        return
    var mailbox_record = res.get_mailbox_record()
    if mailbox_record == null or not _is_mailbox_record_valid(mailbox_record):
        character_mailbox_get_failed.emit(character_uuid, "邮箱响应包含非法邮件数据.")
        return
    character_mailbox_get_completed.emit(character_uuid, mailbox_record)

func _handle_character_mail_read_res(body: PackedByteArray) -> void:
    var request := _take_pending_character_mail_request(pending_character_mail_read_request_list)
    var res = GPB.CharacterMailReadRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        character_mail_read_failed.emit(int(request.get("character_uuid", 0)), int(request.get("mail_uuid", 0)), 0, "解析邮件已读响应失败.")
        return
    if not _is_character_mail_response_matching(res, request):
        character_mail_read_failed.emit(int(request.get("character_uuid", 0)), int(request.get("mail_uuid", 0)), 0, "邮件已读响应与请求不一致.")
        return
    character_mail_read_completed.emit(int(res.get_character_uuid()), int(res.get_mail_uuid()))

func _handle_character_mail_delete_res(body: PackedByteArray) -> void:
    var request := _take_pending_character_mail_request(pending_character_mail_delete_request_list)
    var res = GPB.CharacterMailDeleteRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        character_mail_delete_failed.emit(int(request.get("character_uuid", 0)), int(request.get("mail_uuid", 0)), 0, "解析邮件删除响应失败.")
        return
    if not _is_character_mail_response_matching(res, request):
        character_mail_delete_failed.emit(int(request.get("character_uuid", 0)), int(request.get("mail_uuid", 0)), 0, "邮件删除响应与请求不一致.")
        return
    character_mail_delete_completed.emit(int(res.get_character_uuid()), int(res.get_mail_uuid()))

func _handle_character_notify(body: PackedByteArray) -> void:
    var notify = GPB.CharacterNotify.new()
    if notify.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _show_gateway_error("解析角色数据变化通知失败.")
        return
    var character_uuid := int(notify.get_character_uuid())
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        _show_gateway_error("角色数据变化通知的角色 UUID 无效.")
        return
    match notify.get_change_case():
        GPB.CharacterNotify.ChangeCase.BASE_CHANGED:
            _handle_character_notify_base_changed(character_uuid, notify.get_base_changed())
        GPB.CharacterNotify.ChangeCase.ITEM_CHANGED:
            _handle_character_notify_item_changed(character_uuid, notify.get_item_changed())
        GPB.CharacterNotify.ChangeCase.CONTAINER_CHANGED:
            _handle_character_notify_container_changed(character_uuid, notify.get_container_changed())
        GPB.CharacterNotify.ChangeCase.SYSTEM_MAIL_CHANGED:
            _handle_character_notify_system_mail_changed(character_uuid, notify.get_system_mail_changed())
        GPB.CharacterNotify.ChangeCase.PET_CHANGED:
            _handle_character_notify_pet_changed(character_uuid, notify.get_pet_changed())
        GPB.CharacterNotify.ChangeCase.EQUIPMENT_CHANGED:
            var change = notify.get_equipment_changed()
            if change == null or change.get_item_bag() == null or change.get_equipment() == null or change.get_effective_attribute() == null:
                _show_gateway_error("战斗换装通知缺少完整状态.")
                return
            character_combat_equipment_changed.emit(character_uuid, change)
        _:
            _show_gateway_error("角色数据变化通知包含未知分支.")

func _handle_character_notify_base_changed(character_uuid: int, base_changed) -> void:
    if base_changed == null:
        _show_gateway_error("角色基础变化缺少数据.")
        return
    var character_base_record = base_changed.get_character_base_record()
    var effective_attribute = base_changed.get_effective_attribute()
    if (
        character_base_record == null
        or int(character_base_record.get_uuid()) != character_uuid
        or effective_attribute == null
        or int(effective_attribute.get_character_uuid()) != character_uuid
    ):
        _show_gateway_error("角色基础变化缺少有效角色或有效属性.")
        return
    character_base_changed.emit(character_base_record)
    character_effective_attribute_received.emit(effective_attribute)

func _handle_character_notify_item_changed(character_uuid: int, item_changed) -> void:
    if item_changed == null:
        _show_gateway_error("角色道具变化缺少数据.")
        return
    var item_count_map: Dictionary = item_changed.get_item_count_map()
    if item_count_map.is_empty():
        _show_gateway_error("角色道具变化通知缺少道具变化.")
        return
    character_item_changed.emit(character_uuid, item_count_map)

func _handle_character_notify_container_changed(character_uuid: int, container_changed) -> void:
    if container_changed == null or container_changed.get_item_bag() == null:
        _show_gateway_error("角色背包变化缺少背包数据.")
        return
    character_container_changed.emit(character_uuid, container_changed.get_item_bag(), int(container_changed.get_used_uuid()))

func _handle_character_notify_system_mail_changed(character_uuid: int, system_mail_changed) -> void:
    if system_mail_changed == null:
        _show_gateway_error("角色系统邮件通知缺少数据.")
        return
    var mail_record = system_mail_changed.get_mail_record()
    if mail_record == null or not _is_mail_record_valid(mail_record):
        _show_gateway_error("系统邮件通知包含非法邮件数据.")
        return
    character_system_mail_received.emit(character_uuid, mail_record)

func _handle_character_notify_pet_changed(character_uuid: int, pet_changed) -> void:
    if pet_changed == null:
        _show_gateway_error("角色宠物变化缺少数据.")
        return
    var pet_record_list := Array(pet_changed.get_pet_record_list())
    var removed_pet_uuid_list: Array = Array(pet_changed.get_removed_pet_uuid_list())
    if pet_record_list.is_empty() and removed_pet_uuid_list.is_empty():
        _show_gateway_error("角色宠物变化通知缺少宠物变化.")
        return
    if not pet_record_list.is_empty():
        character_pet_changed.emit(character_uuid, pet_record_list)
    if not removed_pet_uuid_list.is_empty():
        character_pet_removed.emit(character_uuid, removed_pet_uuid_list)

func _handle_task_accept_res(body: PackedByteArray) -> void:
    var res = GPB.TaskAcceptRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        var request := _take_pending_task_request("accept")
        task_accept_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), RESULT_UNCERTAIN, "解析接取任务响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var task_id := int(res.get_task_id())
    var pending_index := _pending_task_request_index("accept", character_uuid, task_id, 0)
    if character_uuid <= 0 or task_id <= 0 or not _has_character_uuid(character_uuid) or pending_index < 0:
        var request := _take_pending_task_request("accept")
        task_accept_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), RESULT_UNCERTAIN, "接取任务响应与请求不一致.")
        return
    pending_task_request_list.remove_at(pending_index)
    task_accept_completed.emit(character_uuid, task_id)

func _handle_task_submit_res(body: PackedByteArray) -> void:
    var res = GPB.TaskSubmitRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        var request := _take_pending_task_request("submit")
        task_submit_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), int(request.get("step_id", 0)), RESULT_UNCERTAIN, "解析提交任务步骤响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var task_id := int(res.get_task_id())
    var step_id := int(res.get_step_id())
    var pending_index := _pending_task_request_index("submit", character_uuid, task_id, step_id)
    if character_uuid <= 0 or task_id <= 0 or step_id <= 0 or not _has_character_uuid(character_uuid) or pending_index < 0:
        var request := _take_pending_task_request("submit")
        task_submit_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), int(request.get("step_id", 0)), RESULT_UNCERTAIN, "提交任务步骤响应与请求不一致.")
        return
    pending_task_request_list.remove_at(pending_index)
    task_submit_completed.emit(character_uuid, task_id, step_id)

func _handle_task_reward_claim_res(body: PackedByteArray) -> void:
    var res = GPB.TaskStepRewardClaimRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        var request := _take_pending_task_request("claim")
        task_reward_claim_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), int(request.get("step_id", 0)), RESULT_UNCERTAIN, "解析领取任务奖励响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var task_id := int(res.get_task_id())
    var step_id := int(res.get_step_id())
    var pending_index := _pending_task_request_index("claim", character_uuid, task_id, step_id)
    if character_uuid <= 0 or task_id <= 0 or step_id <= 0 or not _has_character_uuid(character_uuid) or pending_index < 0:
        var request := _take_pending_task_request("claim")
        task_reward_claim_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), int(request.get("step_id", 0)), RESULT_UNCERTAIN, "领取任务奖励响应与请求不一致.")
        return
    pending_task_request_list.remove_at(pending_index)
    task_reward_claim_completed.emit(character_uuid, task_id, step_id)

func _handle_character_task_changed_notify(body: PackedByteArray) -> void:
    var notify = GPB.CharacterTaskChangedNotify.new()
    if notify.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _show_gateway_error("解析角色任务变化通知失败.")
        return
    var character_uuid := int(notify.get_character_uuid())
    var changed_task_record_map: Dictionary = notify.get_changed_task_record_map()
    if character_uuid <= 0 or not _has_character_uuid(character_uuid) or changed_task_record_map.is_empty():
        _show_gateway_error("角色任务变化通知缺少有效角色或变化任务.")
        return
    character_task_changed.emit(character_uuid, changed_task_record_map)

func _handle_auto_encounter_set_res(body: PackedByteArray) -> void:
    var res = GPB.CombatAutoEncounterSetRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析自动遇敌状态响应失败.")
        return

    var character_uuid := int(res.get_character_uuid())
    if character_uuid <= 0:
        push_warning("自动遇敌状态响应缺少角色 UUID.")
        return
    auto_encounter_state_changed.emit(
        character_uuid,
        bool(res.get_enabled()),
        int(res.get_server_timestamp_ms())
    )

func _handle_combat_battle_start_notify(body: PackedByteArray) -> void:
    var notify = GPB.CombatBattleStartNotify.new()
    if notify.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗开始通知失败.")
        return

    var battle_start = notify
    if battle_start.get_battle_id().is_empty():
        push_warning("战斗开始通知缺少战斗 ID.")
        return
    var battle_id := str(battle_start.get_battle_id())
    var local_character_uuids := _local_battle_character_uuids(battle_start)
    if local_character_uuids.is_empty():
        push_warning("战斗开始通知不包含当前账号角色: battle=%s." % battle_id)
        return
    var known_character_uuids: Array = battle_character_uuids.get(battle_id, [])
    for character_uuid in local_character_uuids:
        if known_character_uuids.has(character_uuid):
            continue
        known_character_uuids.append(character_uuid)
        combat_started.emit(int(character_uuid), battle_start)
    battle_character_uuids[battle_id] = known_character_uuids

func _handle_combat_round_action_res(body: PackedByteArray) -> void:
    var res = GPB.CombatRoundActionRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗出手响应失败.")
        return

    var character_uuids: Array = battle_character_uuids.get(str(res.get_battle_id()), [])
    if character_uuids.is_empty():
        push_warning("战斗出手响应无法定位本地战斗: battle=%s." % str(res.get_battle_id()))
        return
    for character_uuid in character_uuids:
        combat_round_action_accepted.emit(int(character_uuid), res.get_battle_id(), int(res.get_round()), res.get_unit_key())

func _handle_combat_flow_complete_res(body: PackedByteArray) -> void:
    var res = GPB.CombatFlowCompleteRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗流程完成响应失败.")
        return
    if int(res.get_character_uuid()) <= 0:
        push_warning("战斗流程完成响应缺少角色 UUID.")

func _handle_combat_round_result_notify(body: PackedByteArray) -> void:
    var result = GPB.CombatRoundResultNotify.new()
    if result.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗回合结果失败.")
        return

    var battle_id := str(result.get_battle_id())
    var character_uuids: Array = battle_character_uuids.get(battle_id, [])
    if character_uuids.is_empty():
        push_warning("战斗回合结果无法定位本地战斗: battle=%s." % battle_id)
        return
    var recipient_character_uuid := int(result.get_recipient_character_uuid())
    if recipient_character_uuid <= 0 or not character_uuids.has(recipient_character_uuid):
        push_warning("战斗回合结果接收角色不属于本地战斗: battle=%s character=%d." % [battle_id, recipient_character_uuid])
        return
    combat_round_result.emit(recipient_character_uuid, result)
    if result.has_settlement() or _combat_result_contains_participant_leave(result, recipient_character_uuid):
        _remove_character_from_battle_routes(recipient_character_uuid)

func _remove_character_from_battle_routes(character_uuid: int) -> void:
    if character_uuid <= 0:
        return
    for battle_id_value in battle_character_uuids.keys():
        var battle_id := str(battle_id_value)
        var character_uuids: Array = battle_character_uuids.get(battle_id, [])
        if not character_uuids.has(character_uuid):
            continue
        character_uuids.erase(character_uuid)
        if character_uuids.is_empty():
            battle_character_uuids.erase(battle_id)
        else:
            battle_character_uuids[battle_id] = character_uuids

func _combat_result_contains_participant_leave(result, character_uuid: int) -> bool:
    if result == null or character_uuid <= 0:
        return false
    var aid := int(login_session.get("aid", 0))
    for event in result.get_event_list():
        if event == null:
            continue
        for step in event.get_action_step_list():
            if step == null:
                continue
            for effect in step.get_effect_list():
                if effect == null or int(effect.get_detail_case()) != GPB.CombatEffect.DetailCase.UNIT_LEAVE:
                    continue
                var unit_leave = effect.get_unit_leave()
                if unit_leave == null or int(unit_leave.get_reason()) not in [
                    GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Escape,
                    GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Defeated,
                    GPB.CombatUnitLeaveReason.CombatUnitLeaveReason_Detached,
                ]:
                    continue
                for key in effect.get_affected_unit_key_list():
                    if key != null \
                        and int(key.get_character_uuid()) == character_uuid \
                        and int(key.get_pet_uuid()) == 0 \
                        and (aid <= 0 or int(key.get_aid()) == aid):
                        return true
    return false

func _local_battle_character_uuids(battle_start) -> Array:
    var character_uuids: Array = []
    var aid := int(login_session.get("aid", 0))
    for unit in battle_start.get_unit_list():
        if unit == null or unit.get_key() == null:
            continue
        var key = unit.get_key()
        var character_uuid := int(key.get_character_uuid())
        if int(key.get_aid()) != aid or character_uuid <= 0 or int(key.get_pet_uuid()) != 0:
            continue
        if not character_uuids.has(character_uuid):
            character_uuids.append(character_uuid)
    return character_uuids

func _complete_auth(account_record, effective_attribute_list: Array) -> void:
    auth_completed = true
    login_session["gatewayVerified"] = true
    # 档案只随登录结果交付给 GRecord, TCP 会话仅保留连接和认证元数据.
    var completed_session := login_session.duplicate(true)
    completed_session["accountRecord"] = account_record
    completed_session["characterEffectiveAttributeList"] = effective_attribute_list
    auth_succeeded.emit(completed_session)

func _tick_heartbeat(delta: float) -> void:
    if not auth_completed:
        return

    heartbeat_elapsed += delta
    if heartbeat_elapsed < HEARTBEAT_INTERVAL_SECONDS:
        return

    heartbeat_elapsed = 0.0
    _send_heartbeat_req()

func _connect_timed_out(timeout_seconds: float) -> bool:
    return float(Time.get_ticks_msec() - connect_started_msec) / 1000.0 >= timeout_seconds

func _show_gateway_error(message: String) -> void:
    push_warning(message)
    if GMainWindow.main_window != null and is_instance_valid(GMainWindow.main_window) and GMainWindow.main_window.has_method("show_floating_message"):
        GMainWindow.main_window.call("show_floating_message", message)

func _fail(message: String) -> void:
    var was_authenticated := auth_completed
    close()
    if was_authenticated:
        gateway_disconnected.emit(message)
    else:
        auth_failed.emit(message)

func _disconnect(message: String) -> void:
    var was_authenticated := auth_completed
    close()
    if was_authenticated:
        gateway_disconnected.emit(message)
    else:
        auth_failed.emit(message)

func _validate_login_session(session: Dictionary) -> String:
    for key in ["connectTicket", "gatewayAddr"]:
        if not session.has(key) or not (session[key] is String) or str(session[key]).is_empty():
            return "登录 session 缺少字段: %s." % key
    if not session.has("aid") or not (session["aid"] is int or session["aid"] is float) or int(session["aid"]) <= 0:
        return "登录 session aid 无效."
    return ""

func _validate_account_record(account_record) -> String:
    if account_record == null:
        return "账号档案为空."
    if int(account_record.get_aid()) != int(login_session["aid"]):
        return "账号档案 aid 与登录 session 不一致."
    if int(account_record.get_create_timestamp_ms()) <= 0:
        return "账号档案创建时间无效."
    var character_list: Array = account_record.get_character_record_list()
    if character_list.size() != int(GPB.AccountRecordLimit.AccountRecordLimit_MaxCharacterSlotCount):
        return "账号档案角色槽位数量无效, 请清理旧 cache 后重新创建账号."
    for slot in range(character_list.size()):
        var character_record = character_list[slot]
        if character_record == null:
            return "账号档案包含空角色槽位."
        var base_record = character_record.get_base()
        if base_record == null:
            continue
        if int(base_record.get_uuid()) <= 0:
            return "账号档案角色 UUID 无效, 请清理旧 cache 后重新创建账号."
        if not Share.is_character_id(int(base_record.get_asset_id())):
            return "账号档案角色资源 ID 无效, 请清理旧 cache 后重新创建账号."
        for pet_record in character_record.get_pet_record_list():
            if pet_record == null or not _is_pet_skill_id_list_valid(pet_record.get_skill_id_list()):
                return "账号档案随身宠物技能槽无效, 请清理旧 cache 后重新创建账号."
    for pet_record in account_record.get_pet_warehouse_record_map().values():
        if pet_record == null or not _is_pet_skill_id_list_valid(pet_record.get_skill_id_list()):
            return "账号档案仓库宠物技能槽无效, 请清理旧 cache 后重新创建账号."
    return ""

func _is_pet_skill_id_list_valid(skill_id_list: Array) -> bool:
    if skill_id_list.size() != int(GPB.PetSkillLimit.PetSkillLimit_MaxSlotCount):
        return false
    for raw_skill_id in skill_id_list:
        var skill_id := int(raw_skill_id)
        if skill_id != 0:
            var skill_entry: ConfigSkill.Entry = GCfgMgr.skill.get_by_id(skill_id)
            if not Share.is_skill_id(skill_id) or skill_entry == null or not skill_entry.usable_by_pet:
                return false
    return true

func _validate_account_character_effective_attributes(account_record, effective_attribute_list: Array) -> String:
    var expected_character_uuid_set: Dictionary = {}
    for character_record in account_record.get_character_record_list():
        if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) > 0:
            expected_character_uuid_set[int(character_record.get_base().get_uuid())] = true
    if effective_attribute_list.size() != expected_character_uuid_set.size():
        return "账号档案的角色有效属性数量不一致."
    var seen_character_uuid_set: Dictionary = {}
    for effective_attribute in effective_attribute_list:
        var character_uuid := 0 if effective_attribute == null else int(effective_attribute.get_character_uuid())
        if character_uuid <= 0 or not expected_character_uuid_set.has(character_uuid) or seen_character_uuid_set.has(character_uuid):
            return "账号档案包含未知、空白或重复的角色有效属性."
        seen_character_uuid_set[character_uuid] = true
    return ""

# 购买和换装可以替换 GRecord 的当前账号快照. 每次校验都读取最新引用,
# 并核对登录 aid, 防止旧连接误用其他账号已经接管的运行期档案.
func _current_account_record():
    var account_record = GRecord.account_record
    if account_record == null or int(account_record.get_aid()) != int(login_session.get("aid", 0)):
        return null
    return account_record

func _has_character_uuid(character_uuid: int) -> bool:
    var account_record = _current_account_record()
    if account_record == null:
        return false
    var character_list: Array = account_record.get_character_record_list()
    for character_record in character_list:
        if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) == int(character_uuid):
            return true
    return false

func _has_carried_pet_uuid(character_uuid: int, pet_uuid: int) -> bool:
    var account_record = _current_account_record()
    if account_record == null:
        return false
    for character_record in account_record.get_character_record_list():
        if character_record == null or character_record.get_base() == null or int(character_record.get_base().get_uuid()) != character_uuid:
            continue
        for pet_record in character_record.get_pet_record_list():
            if pet_record != null and int(pet_record.get_uuid()) == pet_uuid:
                return true
        return false
    return false

func _carried_pet_has_skill(character_uuid: int, pet_uuid: int, skill_id: int) -> bool:
    var account_record = _current_account_record()
    if account_record == null:
        return false
    for character_record in account_record.get_character_record_list():
        if character_record == null or character_record.get_base() == null or int(character_record.get_base().get_uuid()) != character_uuid:
            continue
        for pet_record in character_record.get_pet_record_list():
            if pet_record != null and int(pet_record.get_uuid()) == pet_uuid:
                return pet_record.get_skill_id_list().has(skill_id)
        return false
    return false

func _character_item_count(character_uuid: int, item_id: int) -> int:
    var account_record = _current_account_record()
    if account_record == null:
        return 0
    for character_record in account_record.get_character_record_list():
        if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) == character_uuid:
            var item_bag = character_record.get_item_bag()
            return 0 if item_bag == null else int(item_bag.get_item_count_map().get(item_id, 0))
    return 0

func _character_item_bag_occupied_count(character_uuid: int) -> int:
    var account_record = _current_account_record()
    if account_record == null:
        return int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount)
    for character_record in account_record.get_character_record_list():
        if character_record != null and character_record.get_base() != null and int(character_record.get_base().get_uuid()) == character_uuid:
            var item_bag = character_record.get_item_bag()
            if item_bag == null:
                return 0
            return item_bag.get_item_count_map().size() + item_bag.get_equipment_record_map().size()
    return int(GPB.CharacterLimit.CharacterLimit_MaxItemBagCount)

func _character_has_bag_equipment_uuid(character_uuid: int, equipment_uuid: int) -> bool:
    return _character_bag_equipment_asset_id(character_uuid, equipment_uuid) > 0

func _character_bag_equipment_asset_id(character_uuid: int, equipment_uuid: int) -> int:
    if equipment_uuid <= 0:
        return 0
    var account_record = _current_account_record()
    if account_record == null:
        return 0
    for character_record in account_record.get_character_record_list():
        if character_record == null or character_record.get_base() == null or int(character_record.get_base().get_uuid()) != character_uuid:
            continue
        var item_bag = character_record.get_item_bag()
        if item_bag == null or not item_bag.get_equipment_record_map().has(equipment_uuid):
            return 0
        var equipment = item_bag.get_equipment_record_map()[equipment_uuid]
        return 0 if equipment == null else int(equipment.get_asset_id())
    return 0

func _has_warehouse_pet_uuid(pet_uuid: int) -> bool:
    var account_record = _current_account_record()
    if account_record == null or pet_uuid <= 0:
        return false
    return account_record.get_pet_warehouse_record_map().has(pet_uuid)

func _is_pet_carry_status_valid(carry_status: int) -> bool:
    return carry_status in [
        GPB.PetCarryStatus.PetCarryStatus_Rest,
        GPB.PetCarryStatus.PetCarryStatus_Battle,
        GPB.PetCarryStatus.PetCarryStatus_Wait,
        GPB.PetCarryStatus.PetCarryStatus_Mount,
    ]

func _take_pending_gm_character_uuid() -> int:
    if pending_gm_character_uuid_list.is_empty():
        return 0
    return int(pending_gm_character_uuid_list.pop_front())

func _take_pending_character_mailbox_get_uuid() -> int:
    if pending_character_mailbox_get_uuid_list.is_empty():
        return 0
    return int(pending_character_mailbox_get_uuid_list.pop_front())

func _take_pending_character_mail_request(request_list: Array[Dictionary]) -> Dictionary:
    if request_list.is_empty():
        return {}
    return request_list.pop_front()

func _handle_task_challenge_res(body: PackedByteArray) -> void:
    var res = GPB.TaskBattleChallengeRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        var request := _take_pending_task_request("challenge")
        task_challenge_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), int(request.get("step_id", 0)), RESULT_UNCERTAIN, "解析任务挑战响应失败.")
        return
    var character_uuid := int(res.get_character_uuid())
    var task_id := int(res.get_task_id())
    var step_id := int(res.get_step_id())
    var pending_index := _pending_task_request_index("challenge", character_uuid, task_id, step_id)
    if character_uuid <= 0 or task_id <= 0 or step_id <= 0 or not _has_character_uuid(character_uuid) or pending_index < 0:
        var request := _take_pending_task_request("challenge")
        task_challenge_failed.emit(int(request.get("character_uuid", 0)), int(request.get("task_id", 0)), int(request.get("step_id", 0)), RESULT_UNCERTAIN, "任务挑战响应与请求不一致.")
        return
    pending_task_request_list.remove_at(pending_index)
    task_challenge_completed.emit(character_uuid, task_id, step_id)

func _validate_task_request(request: Dictionary) -> String:
    if not is_authenticated():
        return "gateway 尚未登录, 无法操作任务."
    var character_uuid := int(request.get("character_uuid", 0))
    var task_id := int(request.get("task_id", 0))
    var step_id := int(request.get("step_id", 0))
    var operation := str(request.get("operation", ""))
    if character_uuid <= 0 or not _has_character_uuid(character_uuid):
        return "任务操作对应的角色 UUID 无效."
    if GCfgMgr.task_config.get_by_id(task_id) == null:
        return "任务操作引用了不存在的任务配置."
    if operation not in ["accept", "submit", "claim", "challenge"]:
        return "任务操作类型无效."
    if operation == "accept" and step_id != 0:
        return "接取任务请求不能包含步骤 ID."
    if operation != "accept" and GCfgMgr.task_config.get_step_by_id(task_id, step_id) == null:
        return "任务操作引用了不存在的步骤配置."
    if is_task_operation_pending(character_uuid):
        return "该角色已有任务操作正在等待服务端响应."
    return ""

func _pending_task_request_index(operation: String, character_uuid: int, task_id: int, step_id: int) -> int:
    for index in range(pending_task_request_list.size()):
        var request := pending_task_request_list[index]
        if (
            str(request.get("operation", "")) == operation
            and int(request.get("character_uuid", 0)) == character_uuid
            and int(request.get("task_id", 0)) == task_id
            and int(request.get("step_id", 0)) == step_id
        ):
            return index
    return -1

func _take_pending_task_request(operation: String) -> Dictionary:
    for index in range(pending_task_request_list.size()):
        if str(pending_task_request_list[index].get("operation", "")) == operation:
            var request := pending_task_request_list[index]
            pending_task_request_list.remove_at(index)
            return request
    return {}

func _pending_character_mail_request_index(request_list: Array[Dictionary], character_uuid: int, mail_uuid: int) -> int:
    for index in range(request_list.size()):
        var request := request_list[index]
        if int(request.get("character_uuid", 0)) == character_uuid and int(request.get("mail_uuid", 0)) == mail_uuid:
            return index
    return -1

func _validate_character_mail_request(request: Dictionary, operation: String) -> bool:
    if not is_authenticated():
        _show_gateway_error("gateway 尚未登录, 无法%s." % operation)
        return false
    var character_uuid := int(request.get("character_uuid", 0))
    var mail_uuid := int(request.get("mail_uuid", 0))
    if character_uuid <= 0 or not _has_character_uuid(character_uuid) or mail_uuid <= 0:
        _show_gateway_error("%s请求的角色或邮件 UUID 无效." % operation)
        return false
    return true

func _is_character_mail_response_matching(res, request: Dictionary) -> bool:
    if request.is_empty():
        return false
    var character_uuid := int(res.get_character_uuid())
    var mail_uuid := int(res.get_mail_uuid())
    return (
        character_uuid > 0
        and mail_uuid > 0
        and character_uuid == int(request.get("character_uuid", 0))
        and mail_uuid == int(request.get("mail_uuid", 0))
        and _has_character_uuid(character_uuid)
    )

func _is_mailbox_record_valid(mailbox_record) -> bool:
    var used_uuid := int(mailbox_record.get_used_uuid())
    if used_uuid < 0:
        return false
    var mail_record_map: Dictionary = mailbox_record.get_mail_record_map()
    if mail_record_map.size() > int(GPB.Constants.Constants_Mail_System_Inbox_Max_Count):
        return false
    var largest_mail_uuid := 0
    for raw_mail_uuid in mail_record_map.keys():
        var mail_uuid := int(raw_mail_uuid)
        var mail_record = mail_record_map.get(raw_mail_uuid)
        if mail_uuid <= 0 or not _is_mail_record_valid(mail_record, mail_uuid):
            return false
        largest_mail_uuid = maxi(largest_mail_uuid, mail_uuid)
    return used_uuid >= largest_mail_uuid

func _is_mail_record_valid(mail_record, expected_mail_uuid: int = 0) -> bool:
    if mail_record == null:
        return false
    var mail_uuid := int(mail_record.get_uuid())
    var title := str(mail_record.get_title())
    var content := str(mail_record.get_content())
    var create_timestamp_ms := int(mail_record.get_create_timestamp_ms())
    var expire_timestamp_ms := int(mail_record.get_expire_timestamp_ms())
    if mail_uuid <= 0 or (expected_mail_uuid > 0 and mail_uuid != expected_mail_uuid):
        return false
    if title.is_empty() or title != title.strip_edges() or title.length() > int(GPB.Constants.Constants_Mail_Title_Max_Length):
        return false
    if content.strip_edges().is_empty() or content.length() > int(GPB.Constants.Constants_Mail_Content_Max_Length):
        return false
    if create_timestamp_ms <= 0 or expire_timestamp_ms <= create_timestamp_ms:
        return false
    return not _contains_disallowed_mail_control(title, false) and not _contains_disallowed_mail_control(content, true)

func _contains_disallowed_mail_control(text: String, allow_line_breaks_and_tabs: bool) -> bool:
    for index in range(text.length()):
        var codepoint := text.unicode_at(index)
        var is_control := codepoint < 0x20 or (codepoint >= 0x7F and codepoint <= 0x9F)
        if not is_control:
            continue
        if allow_line_breaks_and_tabs and codepoint in [0x09, 0x0A]:
            continue
        return true
    return false

func _take_pending_character_setting_uuid() -> int:
    if pending_character_setting_uuid_list.is_empty():
        return 0
    return int(pending_character_setting_uuid_list.pop_front())

func _pending_character_map_request_index(character_uuid: int) -> int:
    for index in range(pending_character_map_request_list.size()):
        var request := pending_character_map_request_list[index]
        if int(request.get("character_uuid", 0)) == int(character_uuid):
            return index
    return -1

func _take_pending_character_map_request() -> Dictionary:
    if pending_character_map_request_list.is_empty():
        return {}
    return pending_character_map_request_list.pop_front()

func _pending_character_team_request_index(character_uuid: int) -> int:
    for index in range(pending_character_team_request_list.size()):
        var request := pending_character_team_request_list[index]
        if int(request.get("character_uuid", 0)) == character_uuid:
            return index
    return -1

func _take_pending_character_team_request() -> Dictionary:
    if pending_character_team_request_list.is_empty():
        return {}
    return pending_character_team_request_list.pop_front()

func _take_pending_character_attribute_request() -> Dictionary:
    if pending_character_attribute_request_list.is_empty():
        return {}
    return pending_character_attribute_request_list.pop_front()

func _take_pending_character_attribute_reset_uuid() -> int:
    if pending_character_attribute_reset_uuid_list.is_empty():
        return 0
    return int(pending_character_attribute_reset_uuid_list.pop_front())

func _take_pending_character_equipment_replace_request() -> Dictionary:
    if pending_character_equipment_replace_request_list.is_empty():
        return {}
    return pending_character_equipment_replace_request_list.pop_front()

func _pending_character_equipment_replace_request_index(character_uuid: int, equipment_type: int) -> int:
    for index in range(pending_character_equipment_replace_request_list.size()):
        var request := pending_character_equipment_replace_request_list[index]
        if int(request.get("character_uuid", 0)) == character_uuid and int(request.get("equipment_type", 0)) == equipment_type:
            return index
    return -1

func _take_pending_shop_purchase_request() -> Dictionary:
    var request := pending_shop_purchase_request
    pending_shop_purchase_request = {}
    return request

func _take_pending_pet_skill_set_request() -> Dictionary:
    var request := pending_pet_skill_set_request
    pending_pet_skill_set_request = {}
    return request

func _take_pending_item_processing_request() -> Dictionary:
    var request := pending_item_processing_request
    pending_item_processing_request = {}
    return request

func _emit_item_processing_failed(request: Dictionary, message: String) -> void:
    var character_uuid := int(request.get("character_uuid", 0))
    var pet_uuid := int(request.get("pet_uuid", 0))
    match int(request.get("mode", PROCESSING_MODE_SYNTHESIS)):
        PROCESSING_MODE_SKILL_ATTACH:
            equipment_skill_attach_failed.emit(character_uuid, pet_uuid, message)
        PROCESSING_MODE_ELEMENT_ATTACH:
            equipment_element_attach_failed.emit(character_uuid, pet_uuid, message)
        _:
            item_synthesis_failed.emit(character_uuid, pet_uuid, message)

func _processing_mode_for_response_message(message_id: int) -> int:
    if message_id == MSG_EQUIPMENT_SKILL_ATTACH_RES:
        return PROCESSING_MODE_SKILL_ATTACH
    if message_id == MSG_EQUIPMENT_ELEMENT_ATTACH_RES:
        return PROCESSING_MODE_ELEMENT_ATTACH
    return PROCESSING_MODE_SYNTHESIS

func _pending_npc_interaction_request_index(character_uuid: int) -> int:
    for index in range(pending_npc_interaction_request_list.size()):
        var request := pending_npc_interaction_request_list[index] as Dictionary
        if int(request.get("character_uuid", 0)) == character_uuid:
            return index
    return -1

func _take_pending_npc_interaction_request() -> Dictionary:
    if pending_npc_interaction_request_list.is_empty():
        return {}
    return pending_npc_interaction_request_list.pop_front()

func _pending_character_attribute_request_index(character_uuid: int, attribute_type: int) -> int:
    for index in range(pending_character_attribute_request_list.size()):
        var request := pending_character_attribute_request_list[index]
        if int(request.get("character_uuid", 0)) == character_uuid and int(request.get("attribute_type", 0)) == attribute_type:
            return index
    return -1

func _parse_gateway_addr(gateway_addr: String) -> Dictionary:
    var value := gateway_addr.strip_edges()
    if value.begins_with("tcp://"):
        value = value.substr(6)

    var separator_index := value.rfind(":")
    if separator_index <= 0 or separator_index >= value.length() - 1:
        return {}

    var host := value.substr(0, separator_index)
    var port := int(value.substr(separator_index + 1))
    if port <= 0 or port > 65535:
        return {}

    return {
        "host": host,
        "port": port,
    }

func _pack_packet(message_id: int, result_id: int, key: int, body: PackedByteArray) -> PackedByteArray:
    var packet := PackedByteArray()
    packet.resize(HEADER_SIZE + body.size())
    _write_u32_le(packet, 0, packet.size())
    _write_u32_le(packet, 4, message_id)
    _write_u32_le(packet, 8, 0)
    _write_u32_le(packet, 12, result_id)
    _write_u64_le(packet, 16, key)
    for index in range(body.size()):
        packet[HEADER_SIZE + index] = body[index]
    return packet

func _write_u32_le(buffer: PackedByteArray, offset: int, value: int) -> void:
    for index in range(4):
        buffer[offset + index] = (value >> (index * 8)) & 0xFF

func _write_u64_le(buffer: PackedByteArray, offset: int, value: int) -> void:
    for index in range(8):
        buffer[offset + index] = (value >> (index * 8)) & 0xFF

func _read_u32_le(buffer: PackedByteArray, offset: int) -> int:
    var value := 0
    for index in range(4):
        value |= int(buffer[offset + index]) << (index * 8)
    return value

func _copy_combat_unit_key(source, target) -> void:
    assert(source != null, "战斗单位 key 不能为空.")
    assert(target != null, "战斗单位目标 key 不能为空.")
    target.set_aid(int(source.get_aid()))
    target.set_character_uuid(int(source.get_character_uuid()))
    target.set_pet_uuid(int(source.get_pet_uuid()))
