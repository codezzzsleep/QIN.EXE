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
	var game=load("res://scenes/imperial_stage.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.start_game()
	var stage: ImperialStage=game.rain_audience
	check(stage is ImperialStage and stage.paper is ImperialDesk,"new scene instantiates a physical imperial desk")
	check(stage.auto_button.get_parent()==stage.menu,"automatic pacing no longer crowds story decisions")
	var voiced_results:=0
	for scene in game.data["scenes"].slice(1):
		for option in scene["choices"]:
			var key:=CharacterVoice.content_key(scene["actor"],option["result"])
			if stage.voice.manifest["clips"].has(key):
				var clip: AudioStream=load(stage.voice.manifest["clips"][key]["path"])
				if clip!=null and clip.get_length()>2:voiced_results+=1
	check(voiced_results==9,"all nine later fixed outcomes have real bundled speech instead of runtime generation")
	stage._process(0.5)
	stage.choose(0)
	# A cached imperial line cuts back to the visible ruler before the reply.
	stage.choose(0)
	check(stage.pending_index==0 and stage.art.ends_with("presence.jpg") and stage.emperor_shot,"selected imperial voice has a visible emperor shot")
	var rev: int=game.view["revision"]
	stage.choose(1)
	check(stage.pending_index==0 and game.view["revision"]==rev,"a second click cannot change an imperial response already being spoken")
	stage._process(stage.command_delay+0.1)
	check(game.view["rain_night"]["beat"]=="guarantee" and not stage.emperor_shot,"courtier answers only after the emperor's actual selected line")
	stage.voice_enabled=false
	stage.voice.set_enabled(false)
	stage.emperor.set_enabled(false)
	for i in range(20):
		var beat: String=game.view["rain_night"]["beat"]
		if beat=="decision":break
		if beat=="ledger" or beat=="route":stage.inspect_proof();stage.confirm_proof()
		elif beat=="caught":stage.choose(1)
		elif beat=="responsibility":stage.choose(1)
		else:stage.continue_story()
	check(game.view["rain_night"]["beat"]=="decision","physical desk uses the writer's original evidence path")
	stage.open_decree()
	check(stage.desk.routes.size()==3 and not stage.desk.routes[0].text.contains("○"),"three physical mandates replace radio-option controls")
	stage.select_route(1)
	check(stage.desk.selected_index==1 and stage.decree_facts.text.contains("45"),"selecting the rush mandate exposes its actual household cost")
	stage.seal()
	check(stage.reviewed() and stage.desk.inspected and game.view["grain"]==1400,"inspection marks a mandate without executing it")
	stage.begin_seal_hold()
	stage._process(0.3)
	stage.desk.seal.mouse_exited.emit()
	check(not stage.holding and not stage.desk.pressing and game.view["grain"]==1400,"moving off the seal cancels a partial press")
	stage.begin_seal_hold()
	stage._process(0.3)
	stage._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not stage.holding and game.view["grain"]==1400,"losing application focus cancels a partial seal")
	stage.begin_seal_hold()
	stage._process(0.3)
	stage.toggle_pause()
	stage._process(2)
	check(not stage.holding and game.view["phase"]=="audience","pausing never completes a pending seal")
	stage.toggle_pause()
	stage.select_route(0)
	check(not stage.reviewed(),"changing the mandate invalidates the visible reviewed state")
	stage.seal()
	game.show_title()
	game.resume_game()
	check(stage.paper.visible and stage.desk.inspected and game.view["grain"]==1400,"resumed draft keeps physical desk and requires deliberate sealing")
	stage.begin_seal_hold()
	stage._process(1)
	check(game.view["grain"]==1100 and game.view["history"].size()==1,"deliberate physical seal still executes exactly one decree")
	stage._process(3)
	stage.open_chronicle()
	check(stage.chronicle.events.size()==1,"staging preserves the actual command-to-consequence chronicle")
	stage.close_chronicle()
	for i in range(12):
		if game.view["scene_index"]>0:break
		if game.view["rain_night"]["beat"]=="closing":stage.choose(0)
		else:stage.continue_story()
	for scene_index in range(1,4):
		for i in range(3):game.ask_action(i)
		stage.open_decree()
		stage.select_route(0)
		stage.seal()
		check(stage.desk.inspected,"scene %d prepares its real mandate on the same desk" % scene_index)
		stage.begin_seal_hold()
		stage._process(1)
		stage.advance_requested.emit()
	check(game.view["phase"]=="ending" and game.view["history"].size()==4,"all four original scenes remain playable through the new desk")
	game.queue_free()
	await create_timer(0.6).timeout
	print("Imperial stage acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)
