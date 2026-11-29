class_name CharacterVoice
extends Node
## Separate voice channel: authored clips offline; server-side cached speech optional.
signal state_changed(status: String)
signal playback_started(actor_id: String, content_key: String)
signal playback_stopped()
var player: AudioStreamPlayer
var http: HTTPRequest
var manifest: Dictionary = {}
var sequence := 0
var pending_key := ""
var pending_actor := ""
var enabled := true
var paused_for_mute := false
var status := "idle"
var last_actor := ""
var last_key := ""
var campaign := ""

func _ready() -> void:
	if FileAccess.file_exists("res://data/voices.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/voices.json"))
		if parsed is Dictionary:
			manifest = parsed
	if campaign == "seven" and FileAccess.file_exists("res://data/seven_voice_clips.json"):
		var seven: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/seven_voice_clips.json"))
		if seven is Dictionary:
			manifest.get_or_add("clips",{}).merge(seven.get("clips",{}),true)
			manifest["unavailable"] = seven.get("unavailable",{})
	player = AudioStreamPlayer.new()
	player.name = "CharacterSpeech"
	if OS.has_feature("web"):player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.volume_db = -1.0
	add_child(player)
	player.finished.connect(_finished)
	http = HTTPRequest.new()
	http.timeout = 28.0
	http.body_size_limit = 2 * 1024 * 1024
	GameService.configure(http)
	add_child(http)
	http.request_completed.connect(_response)

static func content_key(actor_id: String, text: String) -> String:
	return (actor_id+"\n"+text).sha256_text()

func say(actor_id: String, text: String) -> void:
	stop()
	if not enabled or text.strip_edges().is_empty():
		return
	var key := content_key(actor_id,text)
	last_actor = actor_id
	last_key = key
	var path: String = manifest.get("clips",{}).get(key,{}).get("path","")
	if not path.is_empty() and ResourceLoader.exists(path):
		play_stream(load(path) as AudioStream,actor_id,key)
		return
	# A fixed line with an unresolved paid request must not cause another synthesis.
	if manifest.get("unavailable",{}).has(key):
		_set_status("unavailable")
		return
	if paused_for_mute:
		_set_status("muted")
		return
	var endpoint: String=get_node("/root/GameConnection").endpoint("seven-speech" if campaign=="seven" else "speech")
	if endpoint.is_empty():
		_set_status("unavailable")
		return
	pending_key = key
	pending_actor = actor_id
	_set_status("loading")
	var error := http.request(endpoint,["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify({"actor":actor_id,"text":text}))
	if error != OK:
		pending_key = ""
		_set_status("unavailable")

func stop() -> void:
	if is_instance_valid(player) and player.playing:
		trace("stop",last_actor,last_key,0)
	sequence += 1
	pending_key = ""
	pending_actor = ""
	if is_instance_valid(http):
		http.cancel_request()
	if is_instance_valid(player):
		player.stop()
	_set_status("idle")
	playback_stopped.emit()

func mute(value: bool) -> void:
	paused_for_mute = value
	if is_instance_valid(player):
		player.stream_paused = value
	_set_status("muted" if value else "playing" if player.playing else "idle")
	trace("mute" if value else "unmute",last_actor,last_key,0)

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		stop()

func play_stream(stream: AudioStream, actor_id: String, key: String) -> void:
	if stream == null or stream.get_length() <= 0 or stream.get_length() > 180:
		_set_status("unavailable")
		return
	player.stream = stream
	player.stream_paused = paused_for_mute
	player.play()
	last_actor = actor_id
	last_key = key
	_set_status("muted" if paused_for_mute else "playing")
	playback_started.emit(actor_id,key)
	trace("start",actor_id,key,stream.get_length())

func _response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if pending_key.is_empty():
		return
	var key := pending_key
	var actor_id := pending_actor
	pending_key = ""
	pending_actor = ""
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.is_empty() or body.size() > 2 * 1024 * 1024:
		_set_status("unavailable")
		return
	if body.size() < 3 or not ((body[0] == 73 and body[1] == 68 and body[2] == 51) or (body[0] == 255 and (body[1] & 224) == 224)):
		_set_status("unavailable")
		return
	var stream := AudioStreamMP3.new()
	stream.data = body
	play_stream(stream,actor_id,key)

func _finished() -> void:
	trace("finish",last_actor,last_key,0)
	_set_status("idle")
	playback_stopped.emit()

func _set_status(value: String) -> void:
	status = value
	state_changed.emit(value)

func trace(event: String, actor_id: String, key: String, duration: float) -> void:
	# Read-only playback diagnostics; no audio or game state is exposed.
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.qinVoiceEvents=window.qinVoiceEvents||[];window.qinVoiceEvents.push(%s);if(window.qinVoiceEvents.length>120)window.qinVoiceEvents.shift();" % JSON.stringify({"event":event,"actor":actor_id,"key":key,"duration":duration}),true)
