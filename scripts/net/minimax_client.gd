class_name ScenarioDialogueClient
extends Node
signal reply_ready(request_id: int, reply: String, source: String)
var http: HTTPRequest
var sequence := 0
var pending_id := 0
var fallback_reply := ""
var campaign := ""

func _ready() -> void:
	http = HTTPRequest.new()
	http.timeout = 14.0
	GameService.configure(http)
	add_child(http)
	http.request_completed.connect(_completed)

func cancel() -> void:
	sequence += 1
	pending_id = 0
	if is_instance_valid(http):
		http.cancel_request()

func request_reply(text: String, context: Dictionary, fallback: String) -> int:
	cancel()
	pending_id = sequence
	fallback_reply = fallback
	var endpoint: String = get_node("/root/GameConnection").endpoint("seven-dialogue" if campaign=="seven" else "dialogue")
	if endpoint.is_empty():
		finish_local.call_deferred(pending_id)
	else:
		var error := http.request(endpoint,["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify({"text":text,"context":context}))
		if error != OK:
			finish_local.call_deferred(pending_id)
	return pending_id

func finish_local(id: int) -> void:
	if pending_id == id:
		pending_id = 0
		get_node("/root/GameConnection").report_source("local")
		reply_ready.emit(id,fallback_reply,"local")

static func validated_reply(payload: Variant) -> String:
	if not payload is Dictionary or not payload.get("reply") is String:
		return ""
	for key in payload:
		if key not in ["reply","source"]:
			return ""
	var value: String = payload["reply"].strip_edges()
	if value.is_empty() or value.length() > 600:
		return ""
	return value

func _completed(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if pending_id == 0:
		return
	var id := pending_id
	pending_id = 0
	var reply := ""
	if result == HTTPRequest.RESULT_SUCCESS and status == 200 and body.size() <= 8192:
		reply = validated_reply(JSON.parse_string(body.get_string_from_utf8()))
	var source: String="model" if not reply.is_empty() else "local"
	get_node("/root/GameConnection").report_source(source)
	reply_ready.emit(id,reply if not reply.is_empty() else fallback_reply,source)
