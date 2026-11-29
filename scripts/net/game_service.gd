class_name GameService
extends RefCounted
## Both native and Web clients use the existing server; credentials stay there.

static func base_url() -> String:
	if OS.has_feature("web"):
		var origin: Variant = JavaScriptBridge.eval("window.location.origin", true)
		return str(origin) if origin is String else ""
	var value: String = OS.get_environment("QIN_SERVICE_URL") if OS.has_environment("QIN_SERVICE_URL") else str(ProjectSettings.get_setting("network/services/base_url", ""))
	value = value.strip_edges().trim_suffix("/")
	if not value.begins_with("https://") and not value.begins_with("http://"):
		return ""
	return value

static func configure(request: HTTPRequest) -> void:
	if OS.has_feature("web"):
		return
	var proxy := OS.get_environment("QIN_SERVICE_PROXY").strip_edges()
	if proxy.is_empty():
		return
	var pattern := RegEx.new()
	pattern.compile("^(?:http://)?([^/:]+):([0-9]+)/?$")
	var matched := pattern.search(proxy)
	if matched != null:
		request.set_http_proxy(matched.get_string(1), int(matched.get_string(2)))
		request.set_https_proxy(matched.get_string(1), int(matched.get_string(2)))
