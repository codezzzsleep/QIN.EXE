extends SceneTree
var passed:=0
var failed:=0

func _init() -> void:call_deferred("run")

func check(value: bool,description: String) -> void:
	if value:passed+=1
	else:
		failed+=1
		printerr("FAIL: "+description)

func go_to_decision(game: Control,stage: ImperialAgency,treatment: int) -> void:
	stage.voice_enabled=false
	stage.voice.set_enabled(false)
	stage.emperor.set_enabled(false)
	stage.choose(0)
	stage.choose(0)
	stage.continue_story()
	stage.continue_story()
	stage.inspect_proof()
	stage.confirm_proof()
	stage.choose(treatment)
	for i in range(15):
		if game.view["rain_night"]["beat"]=="decision":return
		if game.view["rain_night"]["beat"]=="route":stage.inspect_proof();stage.confirm_proof()
		elif game.view["rain_night"]["beat"]=="responsibility":stage.choose(1)
		else:stage.continue_story()

func run() -> void:
	var game=load("res://scenes/imperial_agency.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var stage: ImperialAgency=game.rain_audience
	check(game.experimental_experience and stage is ImperialAgency,"separate scene selects the experimental presentation")
	check(game.campaign_storage()=="qin.agency.campaign.v2" and game.campaign_path().contains("agency_"),"experimental campaign does not read or write stable progress")
	check(game.presentation_storage()=="qin.agency.presentation.v1" and stage.preferences_storage=="qin.agency.director.auto","comic and director preferences are isolated")
	check(game.soundtrack.settings_storage()=="qin.agency.audio.v1" and game.soundtrack.settings_path().contains("agency_"),"experimental music preferences do not overwrite V1")
	game.start_game()
	stage.open_chronicle()
	check(stage.chronicle.visible and stage.paused and stage.chronicle.events.is_empty(),"empty chronicle pauses the scene and invents no history")
	stage.continue_story()
	check(game.view["rain_night"]["beat"]=="arrival","chronicle blocks background narrative actions")
	stage.close_chronicle()
	check(not stage.paused and not stage.chronicle.visible,"closing chronicle restores an initially running scene")
	for route_index in range(3):
		if route_index>0:game.start_game()
		go_to_decision(game,stage,route_index%2)
		check(game.view["rain_night"]["beat"]=="decision","route %d reaches writer's actual decision" % route_index)
		stage.open_decree()
		stage.select_route(route_index)
		stage.seal()
		stage.begin_seal_hold()
		stage._process(1)
		var grain_after: int=game.view["grain"]
		check(game.view["phase"]=="result" and game.view["history"].size()==1,"route %d executes once through original authority" % route_index)
		check(stage.art.ends_with("departure.jpg") and stage.moment.text=="你的军令，已出殿" and not stage.outcome.text.contains("石"),"handover shows the chosen order before disclosing its result")
		var beat: String=game.view["rain_night"]["beat"]
		stage.continue_story()
		check(game.view["rain_night"]["beat"]==beat,"space and continue cannot skip into a cost while order is departing")
		stage._process(3)
		check(stage.world_key==beat and stage.location_label.visible and stage.caption.visible,"actual chosen route reveals its location before report")
		check(stage.order_thread.text.contains(game.view["history"][0]["choice"]),"scene retains the player's actual causal command")
		var before: Dictionary=game.core.export_save()
		stage.open_chronicle()
		check(stage.chronicle.visible and stage.chronicle.events.size()==1 and stage.chronicle.command.text==before["history"][0]["choice"],"chronicle shows only the real committed order")
		check(not stage.chronicle.events[0].has("before") and not stage.chronicle.events[0].has("after"),"chronicle does not reveal hidden support values")
		stage.chronicle.select_record(0)
		stage._process(10)
		stage.close_chronicle()
		check(game.core.export_save()==before,"viewing and reselecting a record cannot settle or mutate history")
		stage.toggle_pause()
		stage.open_chronicle()
		stage.close_chronicle()
		check(stage.paused,"chronicle preserves an already paused scene")
		stage.toggle_pause()
		game.show_title()
		game.resume_game()
		check(game.view["grain"]==grain_after and game.view["history"].size()==1 and stage.departure_age<0,"restoring a result keeps one execution and does not replay dispatch")
		for i in range(12):
			if game.view["scene_index"]>0:break
			stage.voice_enabled=false
			if game.view["rain_night"]["beat"]=="closing":stage.choose(0)
			else:stage.continue_story()
		check(game.view["scene_index"]==1,"actual cost and human memory hand off to authored next scene")
	for scene_index in range(1,4):
		stage.voice_enabled=false
		for i in range(3):game.ask_action(i)
		stage.open_decree()
		stage.select_route(0)
		stage.seal()
		stage.begin_seal_hold()
		stage._process(1)
		stage._process(3)
		stage.open_chronicle()
		check(stage.chronicle.events.size()==scene_index+1,"later scene %d joins the same committed chronicle" % scene_index)
		stage.chronicle.select_record(0)
		check(stage.chronicle.body.text.contains(game.view["history"][0]["result"]),"earlier real result remains readable across scene changes")
		stage.close_chronicle()
		stage.advance_requested.emit()
	check(game.view["phase"]=="ending" and game.view["history"].size()==4,"four authored scenes reach their original ending without new narrative facts")
	game.queue_free()
	await create_timer(0.6).timeout
	print("Imperial agency acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)
