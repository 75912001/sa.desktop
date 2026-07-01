extends Node

# GRecord 保存当前登录会话和服务端权威 AccountRecord.
# 桌面端不再创建本地默认账号记录; 登录必须完成 HTTP, gateway TCP verify,
# 以及 AccountRecordReq/AccountCreateReq 服务端档案流程后才能进入游戏页.

var account_record = null
var login_session: Dictionary = {}

func create_record_with_login_session(session: Dictionary) -> void:
    _validate_login_session(session)
    login_session = session.duplicate(true)
    account_record = session["accountRecord"]

func update_account_record(updated_account_record) -> void:
    assert(not login_session.is_empty(), "尚未登录, 无法更新 AccountRecord.")
    assert(updated_account_record != null, "更新 AccountRecord 不能为空.")
    assert(int(updated_account_record.get_uid()) == int(login_session["uid"]), "更新 AccountRecord.uid 与当前登录 session.uid 不一致.")
    account_record = updated_account_record
    login_session["accountRecord"] = updated_account_record

func _validate_login_session(session: Dictionary) -> void:
    var required_string_keys := [
        "account",
        "connectTicket",
        "gatewayKey",
        "gatewayAddr",
        "heartbeatSession",
    ]
    for key in required_string_keys:
        assert(session.has(key), "登录 session 缺少字段: %s" % key)
        assert(session[key] is String and not str(session[key]).is_empty(), "登录 session 字段必须是非空字符串: %s" % key)

    for key in ["uid", "ticketExpireTimestampMs", "serverTimestampMs"]:
        assert(session.has(key), "登录 session 缺少字段: %s" % key)
        assert(session[key] is int or session[key] is float, "登录 session 字段必须是数字: %s" % key)
        assert(int(session[key]) > 0, "登录 session 数字字段必须大于 0: %s" % key)

    assert(bool(session.get("gatewayVerified", false)), "登录 session 尚未完成 gateway 验证.")
    assert(session.has("accountRecord") and session["accountRecord"] != null, "登录 session 缺少服务端 AccountRecord.")
    var session_account_record = session["accountRecord"]
    assert(int(session_account_record.get_uid()) == int(session["uid"]), "AccountRecord.uid 与登录 session.uid 不一致.")
    assert(int(session_account_record.get_account_record_create_timestamp_ms()) > 0, "AccountRecord 尚未完成账号档案创建.")
    var character_list: Array = session_account_record.get_character_record_list()
    assert(not character_list.is_empty(), "AccountRecord 缺少角色记录.")
    var has_active_character := false
    for slot in range(character_list.size()):
        var character_record = character_list[slot]
        assert(character_record != null, "AccountRecord 包含空角色槽位.")
        if int(character_record.get_uuid()) == 0:
            continue
        has_active_character = true
        assert(Share.is_character_id(int(character_record.get_asset_id())), "AccountRecord 角色资源 ID 无效, 请清理旧 cache 后重新创建账号.")
    assert(has_active_character, "AccountRecord 缺少有效角色记录.")
