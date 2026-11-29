extends SceneTree
var passed := 0
var failed := 0
func _init() -> void:
	call_deferred("run")
func check(value: bool,description: String) -> void:
	if value: passed += 1
	else:
		failed += 1
		printerr("FAIL: "+description)
func run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/voices.json"))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios.json"))
	var voice := CharacterVoice.new()
	root.add_child(voice)
	await process_frame
	for scene in data["scenes"]:
		var actor_id: String = scene["actor"]
		var key := CharacterVoice.content_key(actor_id,scene["opening"])
		check(manifest["clips"].has(key),"opening voiced: "+actor_id)
		voice.say(actor_id,scene["opening"])
		check(voice.player.playing and voice.player.stream.get_length() > 4 and voice.last_actor == actor_id,"actual independent player starts correct actor clip: "+actor_id)
		await create_timer(0.05).timeout
	var prologue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prologue.json"))
	var drama: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rain_audience.json"))
	var authored: Array = []
	for beat in drama["beats"].values():
		if not str(beat["text"]).is_empty(): authored.append({"actor":beat["actor"],"text":beat["text"]})
	for treatment in drama["treatments"].values(): authored.append({"actor":"zhao","text":treatment["reaction"]})
	for text in drama["next_scene_replies"].values(): authored.append({"actor":"meng","text":text})
	for line in authored:
		check(voice.manifest["clips"].has(CharacterVoice.content_key(line["actor"],line["text"])),"rain scene and remembered response have offline authored voice")
	check(voice.manifest["clips"].size() >= 40+prologue["panels"].size(),"prior campaign and prologue speech retained")
	voice.mute(true)
	check(voice.player.stream_paused,"global mute pauses character speech")
	voice.mute(false)
	check(not voice.player.stream_paused,"unmute restores independent speech playback")
	voice.set_enabled(false)
	check(not voice.player.playing,"disabling voice stops current utterance")
	voice.say("zhao",data["scenes"][0]["opening"])
	check(not voice.player.playing,"disabled voice cannot start another utterance")
	voice.set_enabled(true)
	voice.say("zhao",data["scenes"][0]["opening"])
	check(voice.player.playing,"re-enabling voice can replay the current clip")
	voice.stop()
	check(not voice.player.playing and voice.status == "idle","explicit stop ends speech without changing game state")
	var game := ScenarioCore.new()
	game.start(data)
	var before := game.export_save()
	voice.say("zhao",data["scenes"][0]["opening"])
	voice.stop()
	check(game.export_save() == before,"speech start/stop never executes a game decision")
	game = null
	voice.player.stream = null
	voice.queue_free()
	await create_timer(0.3).timeout
	print("Character voice acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed == 0 else 1)
