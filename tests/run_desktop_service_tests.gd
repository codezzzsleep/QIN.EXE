extends SceneTree
## Exercise native HTTP against a local fixture; never call a model provider.

var passed := 0
var failed := 0
var server := TCPServer.new()
var connections: Array[Dictionary] = []
var requests: Array[Dictionary] = []
var replies: Array[Dictionary] = []
var speech := PackedByteArray()

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, description: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", description)

func wait_for(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 4000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await create_timer(0.01).timeout
	return condition.call()

func serve() -> void:
	while server.is_connection_available():
		connections.append({"peer": server.take_connection(), "bytes": PackedByteArray()})
	for index in range(connections.size() - 1, -1, -1):
		var item := connections[index]
		var peer: StreamPeerTCP = item["peer"]
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			connections.remove_at(index)
			continue
		var count := peer.get_available_bytes()
		if count > 0:
			item["bytes"].append_array(peer.get_data(count)[1])
		var raw: String = item["bytes"].get_string_from_utf8()
		var boundary := raw.find("\r\n\r\n")
		if boundary < 0:
			continue
		var headers := raw.substr(0, boundary)
		var length := 0
		for line in headers.split("\r\n"):
			if line.to_lower().begins_with("content-length:"):
				length = int(line.split(":", true, 1)[1].strip_edges())
		if item["bytes"].size() < boundary + 4 + length:
			continue
		var path: String = headers.split("\r\n")[0].split(" ")[1]
		var payload: Variant = JSON.parse_string(raw.substr(boundary + 4))
		requests.append({"path": path, "payload": payload})
		var body: PackedByteArray
		var mime := "application/json"
		if path == "/api/speech":
			body = speech
			mime = "audio/mpeg"
		else:
			var reply := {"reply": "陛下，臣已听清您的质询，仍候您亲自盖玺。", "source": "model"}
			if payload.get("text", "") == "invalid response":
				reply["command"] = "add_grain"
			body = JSON.stringify(reply).to_utf8_buffer()
		peer.put_data(("HTTP/1.1 200 OK\r\nContent-Type: %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [mime, body.size()]).to_utf8_buffer())
		peer.put_data(body)
		connections.remove_at(index)

func run() -> void:
	OS.set_environment("QIN_SERVICE_PROXY", "")
	OS.unset_environment("QIN_SERVICE_URL")
	var connection := root.get_node("GameConnection")
	var original_online: bool = connection.online_enabled
	var original_origin: String = connection.origin
	connection.online_enabled = true
	connection.origin = connection.DEFAULT_ORIGIN
	check(connection.endpoint("dialogue") == "https://qin-45-76-97-190.sslip.io/api/dialogue", "native launch uses the existing game service without an API key")
	var port := 18064
	while port < 18084 and server.listen(port, "127.0.0.1") != OK:
		port += 1
	if port == 18084:
		printerr("Could not start local HTTP fixture")
		quit(1)
		return
	process_frame.connect(serve)
	connection.origin = "http://127.0.0.1:%d/" % port
	check(connection.endpoint("dialogue") == "http://127.0.0.1:%d/api/dialogue" % port, "native service can use a local server")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios.json"))
	var opening: Dictionary = data["scenes"][0]
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/voices.json"))
	var key := CharacterVoice.content_key(opening["actor"], opening["opening"])
	speech = FileAccess.get_file_as_bytes(manifest["clips"][key]["path"])
	var client := ScenarioDialogueClient.new()
	root.add_child(client)
	client.reply_ready.connect(func(id: int, reply: String, source: String): replies.append({"id": id, "reply": reply, "source": source}))
	var id := client.request_reply("请说明粮道实情。", {"actor": "zhao"}, "本地回应")
	var ready := await wait_for(func(): return not replies.is_empty())
	check(ready and replies[0]["id"] == id and replies[0]["source"] == "model", "native dialogue receives a validated server response")
	check(not requests.is_empty() and requests[0]["path"] == "/api/dialogue" and requests[0]["payload"]["text"] == "请说明粮道实情。", "Chinese words and role context reach the dialogue endpoint")
	replies.clear()
	client.request_reply("invalid response", {}, "本地回应")
	ready = await wait_for(func(): return not replies.is_empty())
	check(ready and replies[0]["source"] == "local" and replies[0]["reply"] == "本地回应", "server output containing a gameplay command falls back locally")
	replies.clear()
	client.request_reply("cancel this request", {}, "本地回应")
	client.cancel()
	await create_timer(0.1).timeout
	check(replies.is_empty(), "cancelled dialogue cannot deliver a late reply")
	var voice := CharacterVoice.new()
	root.add_child(voice)
	voice.say("zhao", "这是一句没有预录的桌面测试回复。")
	ready = await wait_for(func(): return voice.status == "playing")
	check(ready and voice.player.stream is AudioStreamMP3 and voice.player.stream.get_length() > 0, "uncached native replies can play server speech")
	check(requests[-1]["path"] == "/api/speech" and requests[-1]["payload"]["actor"] == "zhao", "speech requests preserve the character identity")
	voice.stop()
	connection.online_enabled = false
	var before := requests.size()
	client.request_reply("离线问话", {}, "本地回应")
	ready = await wait_for(func(): return not replies.is_empty())
	check(ready and replies[0]["source"] == "local" and requests.size() == before, "offline mode makes no HTTP request and still answers")
	voice.say(opening["actor"], opening["opening"])
	check(voice.player.playing and requests.size() == before, "bundled story speech still plays offline")
	voice.stop()
	voice.say("zhao", "没有缓存的离线回复")
	check(voice.status == "unavailable" and requests.size() == before, "offline speech failure does not contact a provider")
	replies.clear()
	connection.online_enabled = true
	connection.origin = "http://127.0.0.1:1"
	client.http.timeout = 0.5
	client.request_reply("连接失败", {}, "本地回应")
	ready = await wait_for(func(): return not replies.is_empty())
	check(ready and replies[0]["source"] == "local", "unreachable native service returns the local reply")
	connection.online_enabled = original_online
	connection.origin = original_origin
	client.queue_free()
	voice.queue_free()
	process_frame.disconnect(serve)
	server.stop()
	await process_frame
	print("Desktop service acceptance: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
