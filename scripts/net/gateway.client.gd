class_name GatewayClient
extends Node

# GatewayClient 负责桌面端和 gateway 的 TCP 协议会话.
# gateway 使用 xlib 24 字节小端包头: Length, MessageID, SessionID, ResultID, Key.
# 这里直接处理登录验证, 账号档案拉取/创建和心跳; 具体业务数据仍由 GPB 生成协议类承载.
signal auth_succeeded(session: Dictionary)
signal auth_failed(message: String)
signal gateway_disconnected(message: String)
signal character_create_completed(account_record)
signal character_create_failed(message: String)
signal character_online_completed(character_uuid: int)
signal character_online_failed(character_uuid: int, message: String)
signal character_offline_completed(character_uuid: int)
signal character_offline_failed(character_uuid: int, message: String)
signal auto_encounter_set(enabled: bool, server_timestamp_ms: int)
signal combat_started(battle_start)
signal combat_round_prepared(prepare)
signal combat_round_action_accepted(battle_id: int, round_number: int, unit_key)
signal combat_round_ready(ready)
signal combat_round_result(result)

const HEADER_SIZE := 24
const MAX_PACKET_SIZE := 65535
const CONNECT_TIMEOUT_SECONDS := 8.0
const REQUEST_TIMEOUT_SECONDS := 8.0
const HEARTBEAT_INTERVAL_SECONDS := 10.0

const MSG_ACCOUNT_VERIFY_REQ := 0x000001
const MSG_ACCOUNT_VERIFY_RES := 0x000002
const MSG_ACCOUNT_HEARTBEAT_REQ := 0x00000A
const MSG_ACCOUNT_HEARTBEAT_RES := 0x00000B
const MSG_ACCOUNT_RECORD_REQ := 0x00000C
const MSG_ACCOUNT_RECORD_RES := 0x00000D
const MSG_CHARACTER_CREATE_REQ := 0x00000E
const MSG_CHARACTER_CREATE_RES := 0x00000F
const MSG_AUTO_ENCOUNTER_SET_REQ := 0x000012
const MSG_AUTO_ENCOUNTER_SET_RES := 0x000013
const MSG_COMBAT_BATTLE_START_NOTIFY := 0x000014
const MSG_COMBAT_ROUND_ACTION_REQ := 0x000015
const MSG_COMBAT_ROUND_ACTION_RES := 0x000016
const MSG_COMBAT_ROUND_RESULT_NOTIFY := 0x000017
const MSG_COMBAT_ROUND_PREPARE_NOTIFY := 0x000018
const MSG_COMBAT_ROUND_READY_NOTIFY := 0x000019
const MSG_CHARACTER_ONLINE_REQ := 0x00001A
const MSG_CHARACTER_ONLINE_RES := 0x00001B
const MSG_CHARACTER_OFFLINE_REQ := 0x00001C
const MSG_CHARACTER_OFFLINE_RES := 0x00001D

const RESULT_SUCCESS := 0
const RESULT_ALREADY_EXISTS := 0x0007

var tcp := StreamPeerTCP.new()
var incoming := PackedByteArray()
var login_session: Dictionary = {}
var packet_session_id := 0
var pending_request_message_id := 0
var pending_since_msec := 0
var heartbeat_session := ""
var heartbeat_elapsed := 0.0
var connected := false
var verify_sent := false
var auth_completed := false
var online_character_uuid_set: Dictionary = {}
var pending_character_online_uuid := 0
var pending_character_offline_uuid := 0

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

    pending_since_msec = Time.get_ticks_msec()
    set_process(true)

func close() -> void:
    set_process(false)
    if tcp.get_status() != StreamPeerTCP.STATUS_NONE:
        tcp.disconnect_from_host()
    incoming.clear()
    login_session = {}
    packet_session_id = 0
    pending_request_message_id = 0
    pending_since_msec = 0
    heartbeat_session = ""
    heartbeat_elapsed = 0.0
    connected = false
    verify_sent = false
    auth_completed = false
    online_character_uuid_set.clear()
    pending_character_online_uuid = 0
    pending_character_offline_uuid = 0

func is_authenticated() -> bool:
    return connected and auth_completed and not login_session.is_empty()

func is_character_online(character_uuid: int) -> bool:
    return online_character_uuid_set.has(int(character_uuid))

func send_auto_encounter_set(enabled: bool) -> void:
    if not is_authenticated():
        push_warning("gateway 尚未登录, 无法同步自动遇敌开关.")
        return

    var req = GPB.AutoEncounterSetReq.new()
    req.set_enabled(enabled)
    _send_request(MSG_AUTO_ENCOUNTER_SET_REQ, req.to_bytes())

func send_character_create(slot_index: int, character_id: int, character_nick: String, character_elemental: Dictionary, character_attribute: Dictionary) -> void:
    if not is_authenticated():
        character_create_failed.emit("gateway 尚未登录, 无法创建角色.")
        return
    if pending_request_message_id != 0:
        character_create_failed.emit("gateway 正在处理其他请求, 请稍后再创建角色.")
        return
    var elemental_error := _validate_character_elemental(character_elemental)
    if not elemental_error.is_empty():
        character_create_failed.emit(elemental_error)
        return
    var attribute_error := _validate_character_attribute(character_attribute)
    if not attribute_error.is_empty():
        character_create_failed.emit(attribute_error)
        return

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
    if is_character_online(character_uuid):
        character_online_failed.emit(character_uuid, "角色已在线.")
        return
    if pending_request_message_id != 0:
        character_online_failed.emit(character_uuid, "gateway 正在处理其他请求, 请稍后再上线角色.")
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
    if not is_character_online(character_uuid):
        character_offline_failed.emit(character_uuid, "角色未在线.")
        return
    if pending_request_message_id != 0:
        character_offline_failed.emit(character_uuid, "gateway 正在处理其他请求, 请稍后再下线角色.")
        return

    _send_character_offline_req(character_uuid)

func send_combat_round_action(battle_id: int, round_number: int, unit_key, action_type: int, action_id: int, target_key) -> void:
    if not is_authenticated():
        push_warning("gateway 尚未登录, 无法提交战斗出手.")
        return

    var req = GPB.CombatRoundActionReq.new()
    req.set_battle_id(battle_id)
    req.set_round(round_number)
    _copy_combat_unit_key(unit_key, req.new_unit_key())
    req.set_action_type(action_type)
    req.set_action_id(action_id)
    _copy_combat_unit_key(target_key, req.new_target_key())
    _send_request(MSG_COMBAT_ROUND_ACTION_REQ, req.to_bytes())

func _process(delta: float) -> void:
    tcp.poll()
    var status := tcp.get_status()
    match status:
        StreamPeerTCP.STATUS_CONNECTING:
            if _timed_out(CONNECT_TIMEOUT_SECONDS):
                _fail("连接 gateway 超时.")
        StreamPeerTCP.STATUS_CONNECTED:
            if not connected:
                connected = true
                _send_account_verify_req()
            _read_available_packets()
            _check_request_timeout()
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
        if raw_number < 0.0 or raw_number > 10.0:
            return "角色元素%s必须在 0-10." % _character_elemental_label(key)
        var value := int(raw_number)
        total += value
        if value > 0:
            active_indexes.append(index)
    if total != 10:
        return "地水火风总和需为 10."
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
    return str(Constants.ELEMENT_LABEL_BY_ENUM.get(int(Constants.ELEMENT_ENUM_BY_KEY.get(key, GPB.AssetElemental.AssetElemental_Unknow)), key))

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
    if heartbeat_session.is_empty() or pending_request_message_id != 0:
        return

    var req = GPB.AccountHeartbeatReq.new()
    req.set_last_heartbeat_session(heartbeat_session)
    _send_request(MSG_ACCOUNT_HEARTBEAT_REQ, req.to_bytes())

func _send_character_online_req(character_uuid: int) -> void:
    pending_character_online_uuid = int(character_uuid)
    var req = GPB.CharacterOnlineReq.new()
    req.set_character_uuid(character_uuid)
    _send_request(MSG_CHARACTER_ONLINE_REQ, req.to_bytes())

func _send_character_offline_req(character_uuid: int) -> void:
    pending_character_offline_uuid = int(character_uuid)
    var req = GPB.CharacterOfflineReq.new()
    req.set_character_uuid(character_uuid)
    _send_request(MSG_CHARACTER_OFFLINE_REQ, req.to_bytes())

func _send_request(message_id: int, body: PackedByteArray) -> void:
    var session_id := _next_packet_session_id()
    var packet := _pack_packet(message_id, session_id, 0, int(login_session["aid"]), body)
    var err := tcp.put_data(packet)
    if err != OK:
        _fail("发送 gateway 请求失败: %s." % error_string(err))
        return

    if message_id != MSG_ACCOUNT_HEARTBEAT_REQ:
        pending_request_message_id = message_id
        pending_since_msec = Time.get_ticks_msec()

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
        var session_id := _read_u32_le(incoming, 8)
        var result_id := _read_u32_le(incoming, 12)
        var key := _read_u64_le(incoming, 16)
        var body := incoming.slice(HEADER_SIZE, packet_length)
        incoming = incoming.slice(packet_length)
        _handle_packet(message_id, session_id, result_id, key, body)

func _handle_packet(message_id: int, session_id: int, result_id: int, _key: int, body: PackedByteArray) -> void:
    if session_id == 0:
        _handle_server_push(message_id, result_id, body)
        return

    match message_id:
        MSG_ACCOUNT_VERIFY_RES:
            _handle_account_verify_res(result_id, body)
        MSG_ACCOUNT_RECORD_RES:
            _handle_account_record_res(result_id, body)
        MSG_CHARACTER_CREATE_RES:
            _handle_character_create_res(result_id, body)
        MSG_ACCOUNT_HEARTBEAT_RES:
            _handle_account_heartbeat_res(result_id, body)
        MSG_AUTO_ENCOUNTER_SET_RES:
            _handle_auto_encounter_set_res(result_id, body)
        MSG_COMBAT_ROUND_ACTION_RES:
            _handle_combat_round_action_res(result_id, body)
        MSG_CHARACTER_ONLINE_RES:
            _handle_character_online_res(result_id)
        MSG_CHARACTER_OFFLINE_RES:
            _handle_character_offline_res(result_id)
        _:
            push_warning("忽略未知 gateway 消息: 0x%X." % message_id)

func _handle_server_push(message_id: int, result_id: int, body: PackedByteArray) -> void:
    if result_id != RESULT_SUCCESS:
        push_warning("gateway 推送失败消息: 0x%X, resultID=%d." % [message_id, result_id])
        return

    match message_id:
        MSG_COMBAT_BATTLE_START_NOTIFY:
            _handle_combat_battle_start_notify(body)
        MSG_COMBAT_ROUND_PREPARE_NOTIFY:
            _handle_combat_round_prepare_notify(body)
        MSG_COMBAT_ROUND_READY_NOTIFY:
            _handle_combat_round_ready_notify(body)
        MSG_COMBAT_ROUND_RESULT_NOTIFY:
            _handle_combat_round_result_notify(body)
        _:
            push_warning("忽略未知 gateway 推送: 0x%X." % message_id)

func _handle_account_verify_res(result_id: int, body: PackedByteArray) -> void:
    pending_request_message_id = 0
    if result_id != RESULT_SUCCESS:
        _fail("gateway 登录验证失败, resultID=%d." % result_id)
        return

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

    login_session["serverTimestampMs"] = server_timestamp_ms
    login_session["heartbeatSession"] = heartbeat_session
    _send_account_record_req()

func _handle_account_record_res(result_id: int, body: PackedByteArray) -> void:
    pending_request_message_id = 0
    if result_id != RESULT_SUCCESS:
        _fail("拉取账号档案失败, resultID=%d." % result_id)
        return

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

    _complete_auth(account_record)

func _handle_character_create_res(result_id: int, body: PackedByteArray) -> void:
    pending_request_message_id = 0
    if result_id == RESULT_ALREADY_EXISTS:
        if auth_completed:
            character_create_failed.emit("角色槽位已被占用.")
            return
        _send_account_record_req()
        return
    if result_id != RESULT_SUCCESS:
        if auth_completed:
            character_create_failed.emit("创建角色失败, resultID=%d." % result_id)
            return
        _fail("创建账号档案失败, resultID=%d." % result_id)
        return

    var res = GPB.CharacterCreateRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail("解析创建角色响应失败.")
        return

    var account_record = res.get_account_record()
    if account_record == null or int(account_record.get_account_record_create_timestamp_ms()) <= 0:
        if auth_completed:
            character_create_failed.emit("创建后的账号档案无效.")
            return
        _fail("创建后的账号档案无效.")
        return

    var record_error := _validate_account_record(account_record)
    if not record_error.is_empty():
        if auth_completed:
            character_create_failed.emit(record_error)
            return
        _fail(record_error)
        return

    if auth_completed:
        login_session["accountRecord"] = account_record
        character_create_completed.emit(account_record)
        return

    _complete_auth(account_record)

func _handle_account_heartbeat_res(result_id: int, body: PackedByteArray) -> void:
    if result_id != RESULT_SUCCESS:
        _fail("gateway 心跳失败, resultID=%d." % result_id)
        return

    var res = GPB.AccountHeartbeatRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail("解析 gateway 心跳响应失败.")
        return

    heartbeat_session = res.get_next_heartbeat_session()
    login_session["heartbeatSession"] = heartbeat_session
    login_session["serverTimestampMs"] = int(res.get_server_timestamp_ms())
    heartbeat_elapsed = 0.0

func _handle_character_online_res(result_id: int) -> void:
    pending_request_message_id = 0
    var character_uuid := pending_character_online_uuid
    pending_character_online_uuid = 0
    if result_id != RESULT_SUCCESS:
        character_online_failed.emit(character_uuid, "角色上线失败, resultID=%d." % result_id)
        return

    online_character_uuid_set[character_uuid] = true
    character_online_completed.emit(character_uuid)

func _handle_character_offline_res(result_id: int) -> void:
    pending_request_message_id = 0
    var character_uuid := pending_character_offline_uuid
    pending_character_offline_uuid = 0
    if result_id != RESULT_SUCCESS:
        character_offline_failed.emit(character_uuid, "角色下线失败, resultID=%d." % result_id)
        return

    online_character_uuid_set.erase(character_uuid)
    character_offline_completed.emit(character_uuid)

func _handle_auto_encounter_set_res(result_id: int, body: PackedByteArray) -> void:
    pending_request_message_id = 0
    if result_id != RESULT_SUCCESS:
        push_warning("设置自动遇敌失败, resultID=%d." % result_id)
        return

    var res = GPB.AutoEncounterSetRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析自动遇敌响应失败.")
        return

    auto_encounter_set.emit(bool(res.get_enabled()), int(res.get_server_timestamp_ms()))

func _handle_combat_battle_start_notify(body: PackedByteArray) -> void:
    var notify = GPB.CombatBattleStartNotify.new()
    if notify.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗开始通知失败.")
        return

    var battle_start = notify.get_battle_start()
    if battle_start == null:
        push_warning("战斗开始通知缺少开战快照.")
        return

    combat_started.emit(battle_start)

func _handle_combat_round_action_res(result_id: int, body: PackedByteArray) -> void:
    pending_request_message_id = 0
    if result_id != RESULT_SUCCESS:
        push_warning("提交战斗出手失败, resultID=%d." % result_id)
        return

    var res = GPB.CombatRoundActionRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗出手响应失败.")
        return

    combat_round_action_accepted.emit(int(res.get_battle_id()), int(res.get_round()), res.get_unit_key())

func _handle_combat_round_prepare_notify(body: PackedByteArray) -> void:
    var prepare = GPB.CombatRoundPrepareNotify.new()
    if prepare.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗回合准备失败.")
        return

    combat_round_prepared.emit(prepare)

func _handle_combat_round_ready_notify(body: PackedByteArray) -> void:
    var ready = GPB.CombatRoundReadyNotify.new()
    if ready.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗回合就绪失败.")
        return

    combat_round_ready.emit(ready)

func _handle_combat_round_result_notify(body: PackedByteArray) -> void:
    var result = GPB.CombatRoundResultNotify.new()
    if result.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗回合结果失败.")
        return

    combat_round_result.emit(result)

func _complete_auth(account_record) -> void:
    auth_completed = true
    pending_request_message_id = 0
    login_session["gatewayVerified"] = true
    login_session["accountRecord"] = account_record
    auth_succeeded.emit(login_session.duplicate(true))

func _tick_heartbeat(delta: float) -> void:
    if not auth_completed:
        return

    heartbeat_elapsed += delta
    if heartbeat_elapsed < HEARTBEAT_INTERVAL_SECONDS:
        return

    heartbeat_elapsed = 0.0
    _send_heartbeat_req()

func _check_request_timeout() -> void:
    if pending_request_message_id == 0:
        return
    if _timed_out(REQUEST_TIMEOUT_SECONDS):
        _fail("gateway 请求超时.")

func _timed_out(timeout_seconds: float) -> bool:
    return float(Time.get_ticks_msec() - pending_since_msec) / 1000.0 >= timeout_seconds

func _fail(message: String) -> void:
    close()
    auth_failed.emit(message)

func _disconnect(message: String) -> void:
    close()
    gateway_disconnected.emit(message)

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
    var character_list: Array = account_record.get_character_record_list()
    for slot in range(character_list.size()):
        var character_record = character_list[slot]
        if character_record == null:
            return "账号档案包含空角色槽位."
        if int(character_record.get_uuid()) == 0:
            continue
        if not Share.is_character_id(int(character_record.get_asset_id())):
            return "账号档案角色资源 ID 无效, 请清理旧 cache 后重新创建账号."
    return ""

func _has_character_uuid(character_uuid: int) -> bool:
    var account_record = login_session.get("accountRecord")
    if account_record == null:
        return false
    var character_list: Array = account_record.get_character_record_list()
    for character_record in character_list:
        if character_record != null and int(character_record.get_uuid()) == int(character_uuid):
            return true
    return false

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

func _next_packet_session_id() -> int:
    packet_session_id += 1
    if packet_session_id <= 0:
        packet_session_id = 1
    return packet_session_id

func _pack_packet(message_id: int, session_id: int, result_id: int, key: int, body: PackedByteArray) -> PackedByteArray:
    var packet := PackedByteArray()
    packet.resize(HEADER_SIZE + body.size())
    _write_u32_le(packet, 0, packet.size())
    _write_u32_le(packet, 4, message_id)
    _write_u32_le(packet, 8, session_id)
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

func _read_u64_le(buffer: PackedByteArray, offset: int) -> int:
    var value := 0
    for index in range(8):
        value |= int(buffer[offset + index]) << (index * 8)
    return value

func _copy_combat_unit_key(source, target) -> void:
    assert(source != null, "战斗单位 key 不能为空.")
    assert(target != null, "战斗单位目标 key 不能为空.")
    target.set_aid(int(source.get_aid()))
    target.set_character_uuid(int(source.get_character_uuid()))
    target.set_pet_uuid(int(source.get_pet_uuid()))
