class_name LoginClient
extends Node

# LoginClient 只负责 login 服务 emailSession 接口语义.
# 通用 HTTP JSON 传输由 NetHttp 处理; 这里保留登录参数校验和 session 字段校验.
signal login_succeeded(session: Dictionary)
signal login_failed(message: String)

const NetHttpScript := preload("res://scripts/net/net.http.gd")
const EMAIL_SESSION_PATH := "/api/login/emailSession"
const REQUEST_TIMEOUT_SECONDS := 8.0

var net_http

func _ready() -> void:
    _ensure_net_http()

# 使用 email/password 向 login 服务换取 uid, connectTicket 和 gateway 入口信息.
# server_url 是 HTTP base URL, 例如 http://127.0.0.1:30401, 不包含 emailSession 路径.
func login_with_email(server_url: String, email: String, password: String) -> void:
    var normalized_server_url := _normalize_server_url(server_url)
    if normalized_server_url.is_empty():
        login_failed.emit("登录服务器地址无效.")
        return

    var normalized_email := email.strip_edges()
    if normalized_email.is_empty():
        login_failed.emit("登录邮箱不能为空.")
        return

    if password.is_empty():
        login_failed.emit("登录密码不能为空.")
        return

    _ensure_net_http()
    net_http.post_json(
        normalized_server_url + EMAIL_SESSION_PATH,
        {
            "email": normalized_email,
            "password": password,
        },
        REQUEST_TIMEOUT_SECONDS
    )

func _ensure_net_http() -> void:
    if net_http != null and is_instance_valid(net_http):
        return

    net_http = NetHttpScript.new()
    net_http.name = "NetHttp"
    add_child(net_http)
    net_http.request_succeeded.connect(_on_http_request_succeeded)
    net_http.request_failed.connect(_on_http_request_failed)

func _normalize_server_url(server_url: String) -> String:
    var normalized := server_url.strip_edges()
    while normalized.ends_with("/"):
        normalized = normalized.substr(0, normalized.length() - 1)

    if not (normalized.begins_with("http://") or normalized.begins_with("https://")):
        return ""

    return normalized

func _on_http_request_succeeded(response_code: int, body: Dictionary) -> void:
    if response_code != HTTPClient.RESPONSE_OK:
        login_failed.emit(_error_message_from_response(body, response_code))
        return

    var session := _session_from_response(body)
    if session.is_empty():
        login_failed.emit("登录响应缺少必要字段.")
        return

    login_succeeded.emit(session)

func _on_http_request_failed(message: String) -> void:
    login_failed.emit("登录请求失败: %s" % message)

func _error_message_from_response(response: Dictionary, response_code: int) -> String:
    var server_error = response.get("error")
    if server_error is String and not str(server_error).is_empty():
        return str(server_error)

    return "登录失败, HTTP 状态码: %d." % response_code

func _session_from_response(response: Dictionary) -> Dictionary:
    var required_string_keys := [
        "account",
        "connectTicket",
        "gatewayKey",
        "gatewayAddr",
    ]
    for key in required_string_keys:
        var value = response.get(key)
        if not (value is String) or str(value).is_empty():
            return {}

    if not (response.has("uid") and (response["uid"] is int or response["uid"] is float)):
        return {}
    if not (response.has("ticketExpireTimestampMs") and (response["ticketExpireTimestampMs"] is int or response["ticketExpireTimestampMs"] is float)):
        return {}

    var uid := int(response["uid"])
    var ticket_expire_timestamp_ms := int(response["ticketExpireTimestampMs"])
    if uid <= 0 or ticket_expire_timestamp_ms <= 0:
        return {}

    return {
        "account": str(response["account"]),
        "uid": uid,
        "connectTicket": str(response["connectTicket"]),
        "ticketExpireTimestampMs": ticket_expire_timestamp_ms,
        "gatewayKey": str(response["gatewayKey"]),
        "gatewayAddr": str(response["gatewayAddr"]),
    }
