class_name GatewayClient
extends Node

# GatewayClient 负责桌面端和 gateway 的 TCP 协议会话.
# gateway 使用 xlib 24 字节小端包头: Length, MessageID, SessionID, ResultID, Key.
# 这里直接处理登录验证, 账号档案拉取/创建和心跳; 具体业务数据仍由 GPB 生成协议类承载.
signal auth_succeeded(session: Dictionary)
signal auth_failed(message: String)
signal gateway_disconnected(message: String)
signal account_create_completed(account_record)
signal account_create_failed(message: String)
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

const MSG_USER_VERIFY_REQ := 0x000001
const MSG_USER_VERIFY_RES := 0x000002
const MSG_USER_HEARTBEAT_REQ := 0x00000A
const MSG_USER_HEARTBEAT_RES := 0x00000B
const MSG_ACCOUNT_RECORD_REQ := 0x00000C
const MSG_ACCOUNT_RECORD_RES := 0x00000D
const MSG_ACCOUNT_CREATE_REQ := 0x00000E
const MSG_ACCOUNT_CREATE_RES := 0x00000F
const MSG_AUTO_ENCOUNTER_SET_REQ := 0x000012
const MSG_AUTO_ENCOUNTER_SET_RES := 0x000013
const MSG_COMBAT_BATTLE_START_NOTIFY := 0x000014
const MSG_COMBAT_ROUND_ACTION_REQ := 0x000015
const MSG_COMBAT_ROUND_ACTION_RES := 0x000016
const MSG_COMBAT_ROUND_RESULT_NOTIFY := 0x000017
const MSG_COMBAT_ROUND_PREPARE_NOTIFY := 0x000018
const MSG_COMBAT_ROUND_READY_NOTIFY := 0x000019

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

func is_authenticated() -> bool:
    return connected and auth_completed and not login_session.is_empty()

func send_auto_encounter_set(enabled: bool) -> void:
    if not is_authenticated():
        push_warning("gateway 尚未登录, 无法同步自动遇敌开关.")
        return

    var req := GPB.AutoEncounterSetReq.new()
    req.set_enabled(enabled)
    _send_request(MSG_AUTO_ENCOUNTER_SET_REQ, req.to_bytes())

func send_account_create(slot_index: int, character_id: int, character_nick: String) -> void:
    if not is_authenticated():
        account_create_failed.emit("gateway 尚未登录, 无法创建角色.")
        return
    if pending_request_message_id != 0:
        account_create_failed.emit("gateway 正在处理其他请求, 请稍后再创建角色.")
        return

    _send_account_create_req(slot_index, character_id, character_nick)

func send_combat_round_action(battle_id: int, round_number: int, unit_key, action_type: int, action_id: int, target_key) -> void:
    if not is_authenticated():
        push_warning("gateway 尚未登录, 无法提交战斗出手.")
        return

    var req := GPB.CombatRoundActionReq.new()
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
                _send_user_verify_req()
            _read_available_packets()
            _check_request_timeout()
            _tick_heartbeat(delta)
        StreamPeerTCP.STATUS_ERROR:
            _fail("gateway 连接错误.")
        StreamPeerTCP.STATUS_NONE:
            if connected:
                _disconnect("gateway 连接已断开.")

func _send_user_verify_req() -> void:
    if verify_sent:
        return
    verify_sent = true

    var req := GPB.UserVerifyReq.new()
    req.set_uid(int(login_session["uid"]))
    req.set_connect_ticket(str(login_session["connectTicket"]))
    _send_request(MSG_USER_VERIFY_REQ, req.to_bytes())

func _send_account_record_req() -> void:
    var req := GPB.AccountRecordReq.new()
    _send_request(MSG_ACCOUNT_RECORD_REQ, req.to_bytes())

func _send_account_create_req(slot_index: int = 0, character_id: int = 0, character_nick: String = "") -> void:
    var req := GPB.AccountCreateReq.new()
    req.set_character_slot_index(slot_index)
    req.set_character_id(character_id)
    req.set_character_nick(character_nick)
    _send_request(MSG_ACCOUNT_CREATE_REQ, req.to_bytes())

func _send_heartbeat_req() -> void:
    if heartbeat_session.is_empty() or pending_request_message_id != 0:
        return

    var req := GPB.UserHeartbeatReq.new()
    req.set_last_heartbeat_session(heartbeat_session)
    _send_request(MSG_USER_HEARTBEAT_REQ, req.to_bytes())

func _send_request(message_id: int, body: PackedByteArray) -> void:
    var session_id := _next_packet_session_id()
    var packet := _pack_packet(message_id, session_id, 0, int(login_session["uid"]), body)
    var err := tcp.put_data(packet)
    if err != OK:
        _fail("发送 gateway 请求失败: %s." % error_string(err))
        return

    if message_id != MSG_USER_HEARTBEAT_REQ:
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
        MSG_USER_VERIFY_RES:
            _handle_user_verify_res(result_id, body)
        MSG_ACCOUNT_RECORD_RES:
            _handle_account_record_res(result_id, body)
        MSG_ACCOUNT_CREATE_RES:
            _handle_account_create_res(result_id, body)
        MSG_USER_HEARTBEAT_RES:
            _handle_user_heartbeat_res(result_id, body)
        MSG_AUTO_ENCOUNTER_SET_RES:
            _handle_auto_encounter_set_res(result_id, body)
        MSG_COMBAT_ROUND_ACTION_RES:
            _handle_combat_round_action_res(result_id, body)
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

func _handle_user_verify_res(result_id: int, body: PackedByteArray) -> void:
    pending_request_message_id = 0
    if result_id != RESULT_SUCCESS:
        _fail("gateway 登录验证失败, resultID=%d." % result_id)
        return

    var res := GPB.UserVerifyRes.new()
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

    var res := GPB.AccountRecordRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail("解析账号档案失败.")
        return

    var account_record = res.get_account_record()
    if account_record == null:
        _fail("账号档案为空.")
        return

    if int(account_record.get_account_record_create_timestamp_ms()) <= 0:
        _send_account_create_req()
        return

    var record_error := _validate_account_record(account_record)
    if not record_error.is_empty():
        _fail(record_error)
        return

    _complete_auth(account_record)

func _handle_account_create_res(result_id: int, body: PackedByteArray) -> void:
    pending_request_message_id = 0
    if result_id == RESULT_ALREADY_EXISTS:
        if auth_completed:
            account_create_failed.emit("角色槽位已被占用.")
            return
        _send_account_record_req()
        return
    if result_id != RESULT_SUCCESS:
        if auth_completed:
            account_create_failed.emit("创建角色失败, resultID=%d." % result_id)
            return
        _fail("创建账号档案失败, resultID=%d." % result_id)
        return

    var res := GPB.AccountCreateRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail("解析账号档案创建响应失败.")
        return

    var account_record = res.get_account_record()
    if account_record == null or int(account_record.get_account_record_create_timestamp_ms()) <= 0:
        if auth_completed:
            account_create_failed.emit("创建后的账号档案无效.")
            return
        _fail("创建后的账号档案无效.")
        return

    var record_error := _validate_account_record(account_record)
    if not record_error.is_empty():
        if auth_completed:
            account_create_failed.emit(record_error)
            return
        _fail(record_error)
        return

    if auth_completed:
        login_session["accountRecord"] = account_record
        account_create_completed.emit(account_record)
        return

    _complete_auth(account_record)

func _handle_user_heartbeat_res(result_id: int, body: PackedByteArray) -> void:
    if result_id != RESULT_SUCCESS:
        _fail("gateway 心跳失败, resultID=%d." % result_id)
        return

    var res := GPB.UserHeartbeatRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        _fail("解析 gateway 心跳响应失败.")
        return

    heartbeat_session = res.get_next_heartbeat_session()
    login_session["heartbeatSession"] = heartbeat_session
    login_session["serverTimestampMs"] = int(res.get_server_timestamp_ms())
    heartbeat_elapsed = 0.0

func _handle_auto_encounter_set_res(result_id: int, body: PackedByteArray) -> void:
    pending_request_message_id = 0
    if result_id != RESULT_SUCCESS:
        push_warning("设置自动遇敌失败, resultID=%d." % result_id)
        return

    var res := GPB.AutoEncounterSetRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析自动遇敌响应失败.")
        return

    auto_encounter_set.emit(bool(res.get_enabled()), int(res.get_server_timestamp_ms()))

func _handle_combat_battle_start_notify(body: PackedByteArray) -> void:
    var notify := GPB.CombatBattleStartNotify.new()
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

    var res := GPB.CombatRoundActionRes.new()
    if res.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗出手响应失败.")
        return

    combat_round_action_accepted.emit(int(res.get_battle_id()), int(res.get_round()), res.get_unit_key())

func _handle_combat_round_prepare_notify(body: PackedByteArray) -> void:
    var prepare := GPB.CombatRoundPrepareNotify.new()
    if prepare.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗回合准备失败.")
        return

    combat_round_prepared.emit(prepare)

func _handle_combat_round_ready_notify(body: PackedByteArray) -> void:
    var ready := GPB.CombatRoundReadyNotify.new()
    if ready.from_bytes(body) != GPB.PB_ERR.NO_ERRORS:
        push_warning("解析战斗回合就绪失败.")
        return

    combat_round_ready.emit(ready)

func _handle_combat_round_result_notify(body: PackedByteArray) -> void:
    var result := GPB.CombatRoundResultNotify.new()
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
    if not session.has("uid") or not (session["uid"] is int or session["uid"] is float) or int(session["uid"]) <= 0:
        return "登录 session uid 无效."
    return ""

func _validate_account_record(account_record) -> String:
    if account_record == null:
        return "账号档案为空."
    if int(account_record.get_uid()) != int(login_session["uid"]):
        return "账号档案 uid 与登录 session 不一致."
    if int(account_record.get_account_record_create_timestamp_ms()) <= 0:
        return "账号档案尚未完成创建."
    var character_list: Array = account_record.get_character_record_list()
    if character_list.is_empty():
        return "账号档案缺少角色记录."
    var has_active_character := false
    for slot in range(character_list.size()):
        var character_record = character_list[slot]
        if character_record == null:
            return "账号档案包含空角色槽位."
        if int(character_record.get_uuid()) == 0:
            continue
        has_active_character = true
        if not Share.is_character_id(int(character_record.get_asset_id())):
            return "账号档案角色资源 ID 无效, 请清理旧 cache 后重新创建账号."
    if not has_active_character:
        return "账号档案缺少有效角色记录."
    return ""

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
    target.set_account_uid(int(source.get_account_uid()))
    target.set_character_uuid(int(source.get_character_uuid()))
    target.set_pet_uuid(int(source.get_pet_uuid()))
