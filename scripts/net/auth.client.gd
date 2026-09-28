class_name AuthClient
extends Node

# AuthClient 编排完整联网登录:
# 1. login HTTP emailSession 获取 aid/connectTicket/gatewayAddr.
# 2. 使用 connectTicket 连接 gateway TCP 并完成 AccountVerifyReq.
# 3. 从 online 拉取服务端 AccountRecord.
signal auth_succeeded(session: Dictionary)
signal auth_failed(message: String)

const LoginClientScript := preload("res://scripts/net/login.client.gd")
const GatewayClientScript := preload("res://scripts/net/gateway.client.gd")

var login_client
var gateway_client

func _ready() -> void:
    _ensure_clients()

func login_with_email(server_url: String, email: String, password: String) -> void:
    _ensure_clients()
    login_client.login_with_email(server_url, email, password)

func release_gateway_client():
    var client = gateway_client
    if client == null or not is_instance_valid(client):
        gateway_client = null
        return null

    if client.auth_succeeded.is_connected(_on_gateway_auth_succeeded):
        client.auth_succeeded.disconnect(_on_gateway_auth_succeeded)
    if client.auth_failed.is_connected(_on_gateway_auth_failed):
        client.auth_failed.disconnect(_on_gateway_auth_failed)
    if client.gateway_disconnected.is_connected(_on_gateway_disconnected):
        client.gateway_disconnected.disconnect(_on_gateway_disconnected)
    if client.get_parent() == self:
        remove_child(client)

    gateway_client = null
    return client

func _ensure_clients() -> void:
    if login_client == null or not is_instance_valid(login_client):
        login_client = LoginClientScript.new()
        login_client.name = "LoginClient"
        add_child(login_client)
        login_client.login_succeeded.connect(_on_login_succeeded)
        login_client.login_failed.connect(_on_login_failed)

    if gateway_client == null or not is_instance_valid(gateway_client):
        gateway_client = GatewayClientScript.new()
        gateway_client.name = "GatewayClient"
        add_child(gateway_client)
        gateway_client.auth_succeeded.connect(_on_gateway_auth_succeeded)
        gateway_client.auth_failed.connect(_on_gateway_auth_failed)
        gateway_client.gateway_disconnected.connect(_on_gateway_disconnected)

func _on_login_succeeded(session: Dictionary) -> void:
    gateway_client.verify_session(session)

func _on_login_failed(message: String) -> void:
    auth_failed.emit(message)

func _on_gateway_auth_succeeded(session: Dictionary) -> void:
    auth_succeeded.emit(session)

func _on_gateway_auth_failed(message: String) -> void:
    auth_failed.emit(message)

func _on_gateway_disconnected(message: String) -> void:
    push_warning(message)
