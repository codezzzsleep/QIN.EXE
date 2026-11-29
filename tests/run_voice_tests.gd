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
	var prologue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prologue.json"))
	check(voice.manifest["clips"].size() == 40+prologue["panels"].size(),"all campaign and prologue speech is available offline")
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
	voice.queue_free()
	await create_timer(0.15).timeout
	print("Character voice acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed == 0 else 1)
