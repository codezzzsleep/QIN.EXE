extends Node
## Shared, key-free transport settings. Fixed scenes and voices never require a server.
signal settings_changed
const DEFAULT_ORIGIN := "https://qin-45-76-97-190.sslip.io"
const SETTINGS_PATH := "user://agency_connection_v1.json"
var online_enabled := false
var origin := ""
var last_source := ""

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):
		var browser_origin: Variant=JavaScriptBridge.eval("window.location.origin",true)
		origin=str(browser_origin) if browser_origin is String else ""
		online_enabled=true
	else:
		origin=DEFAULT_ORIGIN
		var override:=OS.get_environment("QIN_API_ORIGIN") if OS.has_environment("QIN_API_ORIGIN") else OS.get_environment("QIN_SERVICE_URL")
		if not override.is_empty() and valid_origin(override):origin=override.trim_suffix("/")
		if FileAccess.file_exists(SETTINGS_PATH):
			var settings: Variant=JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
			if settings is Dictionary and settings.get("online_enabled") is bool:online_enabled=settings["online_enabled"]
		if override.strip_edges().to_lower()=="offline":online_enabled=false

static func valid_origin(value: String) -> bool:
	# Development HTTP fixtures stay on loopback. Production transport uses HTTPS.
	if value.begins_with("https://") and value.length()>8 and not "@" in value:return true
	return value.begins_with("http://127.0.0.1:") or value.begins_with("http://localhost:")

func endpoint(route: String) -> String:
	if not online_enabled or origin.is_empty() or route not in ["dialogue","speech"]:return ""
	return origin.trim_suffix("/")+"/api/"+route

func set_online(value: bool) -> void:
	online_enabled=value
	if not OS.has_feature("web"):
		var file:=FileAccess.open(SETTINGS_PATH,FileAccess.WRITE)
		if file:file.store_string(JSON.stringify({"schema":1,"online_enabled":value}))
	settings_changed.emit()

func report_source(value: String) -> void:
	last_source=value
