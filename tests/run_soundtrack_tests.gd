extends SceneTree
var passed:=0
var failed:=0

func _init() -> void:call_deferred("run")

func check(value: bool,description: String) -> void:
	if value:passed+=1
	else:
		failed+=1
		printerr("FAIL: "+description)

func run() -> void:
	var game=load("res://scenes/cinematic_campaign.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var music: ImperialSoundtrack=game.soundtrack
	music.set_process(false)
	game.set_process(false)
	check(not music.unlocked and not music.players[0].playing and not music.players[1].playing,"browser title does not start audio before a user interaction")
	check(music.tracks["court"].get_length()>200 and music.tracks["command"].get_length()>170,"both generated tracks load as real full-length Godot Vorbis streams")
	game.begin_prologue()
	game.sync_soundtrack()
	music._process(2.1)
	check(music.unlocked and music.current=="court" and music.players[music.active_index].playing,"opening the story starts the actual new court score")
	check(music.speaking and music.duck_amount>0.99,"actual prologue narration automatically reduces music")
	game.prologue.toggle_pause()
	game.sync_soundtrack()
	var position:=music.players[music.active_index].get_playback_position()
	await create_timer(0.15).timeout
	check(music.paused and music.players[music.active_index].stream_paused and absf(music.players[music.active_index].get_playback_position()-position)<0.1,"pause freezes the music decoder position together with narration")
	game.prologue.toggle_pause()
	game.start_game()
	var state_before: Dictionary=game.core.export_save()
	game.sync_soundtrack()
	music._process(1)
	check(music.speaking and music.duck_amount>0.99,"courtier speech also controls music priority")
	game.rain_audience.voice.stop()
	game.sync_soundtrack()
	music._process(3)
	check(not music.speaking and music.duck_amount<0.02,"music rises smoothly when real speech stops")
	game.rain_audience.emperor.say("emperor","粮道，谁替你作保？")
	game.sync_soundtrack()
	music._process(1)
	check(music.speaking and music.duck_amount>0.99,"the emperor voice receives the same music priority")
	game.rain_audience.emperor.stop()
	game.rain_audience.open_decree()
	game.sync_soundtrack()
	music._process(0.5)
	check(music.current=="command" and music.outgoing_index>=0 and music.players[0].playing and music.players[1].playing,"opening the imperial desk crossfades both real tracks")
	game.toggle_audio()
	check(music.muted and music.players[0].stream_paused and music.players[1].stream_paused,"global mute silences both sides of an ongoing crossfade")
	game.toggle_audio()
	game.rain_audience.toggle_pause()
	game.sync_soundtrack()
	var fade:=music.crossfade_age
	music._process(1)
	check(music.paused and music.crossfade_age==fade and music.players[0].stream_paused and music.players[1].stream_paused,"pause freezes both music channels and fade progress")
	game.rain_audience.toggle_pause()
	game.sync_soundtrack()
	music._process(2)
	check(music.outgoing_index==-1 and music.players[music.active_index].playing,"only the selected score remains after the transition")
	game.rain_audience.close_decree()
	game.sync_soundtrack()
	music._process(2.1)
	check(music.current=="court" and music.outgoing_index==-1,"returning to the audience restores its score without keeping a duplicate channel")
	var active:=music.players[music.active_index]
	active.seek(active.stream.get_length()-0.6)
	await process_frame
	music._process(0.01)
	check(music.outgoing_index>=0 and music.players[music.active_index].get_playback_position()<0.5,"the end of a real track overlaps its next loop without a gap")
	check(game.core.export_save()==state_before,"music, narration priority, mute, pause and desk preview never alter game state")
	game.show_title()
	game.sync_soundtrack()
	music._process(3)
	check(not music.speaking and not music.paused and music.current=="court","return to title clears stale speaking and pause states")
	game.queue_free()
	await create_timer(0.4).timeout
	print("Imperial soundtrack acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)
