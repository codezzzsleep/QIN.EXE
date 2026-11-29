extends SceneTree
var passed:=0
var failed:=0

func _init() -> void:call_deferred("run")
func check(value: bool,label: String) -> void:
	if value:passed+=1
	else:
		failed+=1
		printerr("FAIL: "+label)

func run() -> void:
	var game=load("res://scenes/court_presence.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.start_game()
	var stage: CourtPresence=game.rain_audience
	check(stage is CourtPresence and stage.room_sound.playing,"actual cross-platform scene includes a local environment stream")
	stage.toggle_words()
	stage._process(0.1)
	check(stage.room_sound.stream_paused,"typing a direct question freezes the environmental sound with the performance")
	stage.toggle_words()
	stage.voice_enabled=false
	stage.emperor.set_enabled(false)
	for treatment in ["public","private"]:
		game.core.state["rain_night"]["beat"]="caught"
		game.core._emit()
		check(stage.reaction_remaining>0 and stage.voice.player.stream_paused,"accusation leaves a human pause before answering")
		var before: Dictionary=game.core.export_save()
		stage.choose(0)
		check(game.core.export_save()==before,"reaction pause never makes an action on the player's behalf")
		stage.toggle_pause()
		var reaction:=stage.reaction_remaining
		var lens:=stage.lens_age
		stage._process(1)
		check(stage.reaction_remaining==reaction and stage.lens_age==lens and stage.room_sound.stream_paused,"pause freezes reaction, camera and environmental sound together")
		stage.toggle_pause()
		stage.continue_story()
		check(stage.reaction_remaining==0 and game.core.export_save()==before,"skip ends only the silence, without selecting treatment")
		stage.choose(0 if treatment=="public" else 1)
		check(stage.art.ends_with("zhao_"+treatment+".jpg") and game.view["rain_night"]["treatment"]==treatment,"actual treatment selects its distinct character response")
		check(stage.reaction_remaining>0,"treatment reaction registers before the unchanged authored reply")
		stage._process(0.9)
		check(stage.reaction_remaining==0,"reaction releases into the original reply")
	stage.open_preferences()
	before_preferences(game,stage)
	stage.preferences.reduced_motion=true
	stage.preferences.large_subtitles=true
	stage.preferences.environment_enabled=false
	stage.preferences.save()
	stage.preferences.refresh()
	stage.close_preferences()
	stage._process(0.2)
	check(stage.shot.scale==Vector2.ONE and stage.frame.position==Vector2.ZERO,"reduced motion yields a stable untrembling camera")
	check(stage.caption.get_theme_font_size("font_size")==32,"larger subtitle preference is applied to actual dialogue")
	check(stage.room_sound.stream_paused,"environment-only switch actually stops its stream")
	var settings:=PresencePreferences.new()
	root.add_child(settings)
	check(settings.reduced_motion and settings.large_subtitles and not settings.environment_enabled,"presentation preferences survive native reload")
	settings.queue_free()
	stage.preferences.reduced_motion=false
	stage.preferences.large_subtitles=false
	stage.preferences.environment_enabled=true
	stage.preferences.save()
	stage.preferences.refresh()
	stage.set_muted(true)
	check(stage.room_sound.stream_paused,"global mute also mutes the environment")
	stage.set_muted(false)
	stage._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(stage.paused and stage.room_sound.stream_paused,"loss of window focus pauses the performance")
	stage.toggle_pause()
	game.show_title()
	check(not stage.room_sound.playing,"leaving the court stops its environment")
	game.queue_free()
	await create_timer(0.6).timeout
	print("Court presence acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)

func before_preferences(game: Control,stage: CourtPresence) -> void:
	var before: Dictionary=game.core.export_save()
	check(stage.preferences.visible and stage.paused,"presentation settings pause without altering the story")
	stage.close_preferences()
	check(not stage.paused and game.core.export_save()==before,"closing preferences restores the previous performance state")
	stage.open_preferences()
