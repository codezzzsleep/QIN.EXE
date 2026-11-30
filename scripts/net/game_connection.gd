extends Node
## Shared, key-free transport settings. Fixed scenes and voices never require a server.
signal settings_changed
const DEFAULT_ORIGIN := "https://qin-45-76-97-190.sslip.io"
const SETTINGS_PATH := "user://agency_connection_v1.json"
var online_enabled := false
var origin := ""
var last_source := ""
var settings_namespace := ""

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
	if not online_enabled or origin.is_empty() or route not in ["dialogue","speech","seven-dialogue","seven-speech"]:return ""
	return origin.trim_suffix("/")+"/api/"+route

func configure_seven(campaign_namespace: String="seven") -> void:
	settings_namespace=campaign_namespace
	online_enabled=OS.has_feature("web")
	var raw: String=""
	if OS.has_feature("web"):
		var browser: Variant=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem(%s)||''}catch(e){return ''}})()" % JSON.stringify(connection_key()),true)
		if browser is String:raw=browser
	elif FileAccess.file_exists(settings_path()):raw=FileAccess.get_file_as_string(settings_path())
	var settings: Variant=JSON.parse_string(raw) if not raw.is_empty() else null
	if settings is Dictionary and settings.get("online_enabled") is bool:online_enabled=settings["online_enabled"]
	if not OS.has_feature("web"):
		var override:=OS.get_environment("QIN_API_ORIGIN") if OS.has_environment("QIN_API_ORIGIN") else OS.get_environment("QIN_SERVICE_URL")
		if override.strip_edges().to_lower()=="offline":online_enabled=false

func settings_path() -> String:
	if settings_namespace in ["participation","expedition","transformation"]:return "user://%s_connection_v1.json" % settings_namespace
	return "user://seven_connection_v1.json" if settings_namespace=="seven" else SETTINGS_PATH

func connection_key() -> String:
	return "qin.%s.connection.v1" % settings_namespace if settings_namespace in ["participation","expedition","transformation"] else "qin.seven.connection.v1"

func set_online(value: bool) -> void:
	online_enabled=value
	var raw:=JSON.stringify({"schema":1,"online_enabled":value})
	if OS.has_feature("web") and settings_namespace in ["seven","participation","expedition","transformation"]:
		JavaScriptBridge.eval("try{localStorage.setItem(%s,%s)}catch(e){}" % [JSON.stringify(connection_key()),JSON.stringify(raw)],true)
	if not OS.has_feature("web"):
		var file:=FileAccess.open(settings_path(),FileAccess.WRITE)
		if file:file.store_string(raw)
	settings_changed.emit()

func report_source(value: String) -> void:
	last_source=value
