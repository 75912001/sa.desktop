class_name NetHttp
extends Node

# NetHttp 是项目通用 JSON HTTP 传输层.
# 它只负责 URL 基础校验、HTTPRequest 生命周期、JSON 编解码和网络错误文案;
# HTTP 状态码对应的业务语义交给上层客户端处理, 例如 LoginClient 处理 401/503.
signal request_succeeded(response_code: int, body: Dictionary)
signal request_failed(message: String)

const DEFAULT_TIMEOUT_SECONDS := 8.0

var http_request: HTTPRequest
var is_requesting := false

func _ready() -> void:
    _ensure_http_request()

# 发送 JSON POST 请求.
# url 必须是完整 http/https 地址; body 必须是可由 JSON.stringify() 编码的字典.
func post_json(url: String, body: Dictionary, timeout_seconds: float = DEFAULT_TIMEOUT_SECONDS) -> void:
    if is_requesting:
        request_failed.emit("HTTP 请求正在进行中.")
        return

    var normalized_url := url.strip_edges()
    if not _is_valid_http_url(normalized_url):
        request_failed.emit("HTTP 地址无效.")
        return

    _ensure_http_request()
    http_request.timeout = timeout_seconds

    var headers := ["Content-Type: application/json"]
    var request_body := JSON.stringify(body)

    is_requesting = true
    var err := http_request.request(normalized_url, headers, HTTPClient.METHOD_POST, request_body)
    if err != OK:
        is_requesting = false
        request_failed.emit("HTTP 请求发送失败: %s." % error_string(err))

func _ensure_http_request() -> void:
    if http_request != null and is_instance_valid(http_request):
        return

    http_request = HTTPRequest.new()
    http_request.name = "HTTPRequest"
    http_request.timeout = DEFAULT_TIMEOUT_SECONDS
    add_child(http_request)
    http_request.request_completed.connect(_on_request_completed)

func _is_valid_http_url(url: String) -> bool:
    return url.begins_with("http://") or url.begins_with("https://")

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    is_requesting = false

    if result != HTTPRequest.RESULT_SUCCESS:
        request_failed.emit("HTTP 请求失败: %s." % _request_result_text(result))
        return

    var response_text := body.get_string_from_utf8()
    var parsed = JSON.parse_string(response_text)
    if not (parsed is Dictionary):
        request_failed.emit("HTTP 响应不是有效 JSON.")
        return

    request_succeeded.emit(response_code, parsed as Dictionary)

func _request_result_text(result: int) -> String:
    match result:
        HTTPRequest.RESULT_CHUNKED_BODY_SIZE_MISMATCH:
            return "响应体分块长度不匹配"
        HTTPRequest.RESULT_CANT_CONNECT:
            return "无法连接服务器"
        HTTPRequest.RESULT_CANT_RESOLVE:
            return "无法解析服务器地址"
        HTTPRequest.RESULT_CONNECTION_ERROR:
            return "连接中断"
        HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
            return "TLS 握手失败"
        HTTPRequest.RESULT_NO_RESPONSE:
            return "服务器无响应"
        HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED:
            return "响应超过大小限制"
        HTTPRequest.RESULT_BODY_DECOMPRESS_FAILED:
            return "响应解压失败"
        HTTPRequest.RESULT_REQUEST_FAILED:
            return "请求失败"
        HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN:
            return "无法打开下载文件"
        HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
            return "下载文件写入失败"
        HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED:
            return "重定向次数过多"
        HTTPRequest.RESULT_TIMEOUT:
            return "请求超时"
        _:
            return "未知错误 %d" % result
