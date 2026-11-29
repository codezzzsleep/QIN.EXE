class_name GameService
extends RefCounted
## Optional native proxy; GameConnection owns endpoints and online preferences.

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
