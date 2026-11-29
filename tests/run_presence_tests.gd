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
	game.start_game()
	var stage: CinematicPresence=game.rain_audience
	check(stage.visible and stage.automatic,"new game enters directed scene with authored automatic pacing")
	check(stage.art.ends_with("presence.jpg") and stage.options.get_child_count()==1,"opening establishes visible emperor and one tangible dispatch action")
	await process_frame
	check(stage.options.position.y+stage.options.size.y<=stage.auto_button.position.y and stage.auto_button.position.y+stage.auto_button.size.y<=810,"primary choices and automatic pacing control fit with separate hit areas")
	stage.age=100
	stage._process(0.1)
	check(game.view["rain_night"]["beat"]=="arrival" and game.view["grain"]==1400,"autoplay never makes the first player decision or spends grain")
	stage.voice_enabled=false
	stage.choose(0)
	check(game.view["rain_night"]["beat"]=="petition" and stage.options.get_child_count()==2,"real dispatch action presents two authored responses")
	stage.age=100
	stage._process(0.1)
	check(game.view["rain_night"]["beat"]=="petition","a two-response decision never chooses automatically")
	stage.continue_story()
	check(game.view["rain_night"]["beat"]=="petition","skipping speech cannot silently pick the first of two player responses")
	stage.toggle_words()
	check(stage.modal=="words" and stage.free_panel.visible,"player can interrupt directly with a visible Chinese input")
	stage.words.text="粮道谁作保？"
	stage.submit_words()
	check(game.view["rain_night"]["beat"]=="guarantee" and not stage.free_panel.visible,"Chinese free question goes through the actual authored action core")
	stage.age=stage.auto_delay+1
	stage.set_reply_pending(true)
	stage._process(0.1)
	check(game.view["rain_night"]["beat"]=="guarantee","automatic direction waits while the player is receiving a free reply")
	stage.set_reply_pending(false)
	stage.toggle_pause()
	stage._process(0.1)
	check(game.view["rain_night"]["beat"]=="guarantee","pause prevents scheduled dialogue progression")
	stage.toggle_pause()
	stage._process(0.1)
	check(game.view["rain_night"]["beat"]=="interruption","connective speech advances without an extra next-line click")
	stage.continue_story()
	check(game.view["rain_night"]["beat"]=="ledger" and not game.view["known"].has("west_receipt"),"hearing an accusation does not grant evidence until it is inspected")
	check(game.core.dialogue_context()["actor"]=="meng" and game.core.dialogue_context()["beat"]=="ledger","free replies use the actual person speaking in the authored scene")
	game.core.record_reply("为何冒雨来？","臣只求将军先核对签收簿。",int(game.view["revision"]))
	check(game.core.state["dialogue"][-1]["speaker"]=="蒙毅","saved free reply preserves the actual speaker identity")
	stage.inspect_proof()
	check(stage.proof.visible and stage.modal=="proof","receipt is an actual readable object interaction")
	stage.confirm_proof()
	check(game.view["known"].has("west_receipt") and game.view["rain_night"]["beat"]=="caught","presenting receipt records authoritative evidence and confrontation")
	stage.choose(1)
	check(game.view["rain_night"]["treatment"]=="private","treatment choice persists independently of the later decree")
	for i in range(20):
		if game.view["rain_night"]["beat"]=="decision":break
		if game.view["rain_night"]["beat"]=="route":stage.inspect_proof();stage.confirm_proof()
		elif game.view["rain_night"]["beat"]=="responsibility":stage.choose(1)
		else:stage.continue_story()
	check(game.view["rain_night"]["beat"]=="decision" and game.view["grain"]==1400,"player reaches the same authored decision without resource side effects")
	stage.open_decree()
	stage.seal()
	check(stage.reviewed() and game.view["grain"]==1400,"review creates a versioned draft without executing")
	stage.begin_seal_hold()
	stage._process(0.3)
	stage.end_seal_hold()
	check(game.view["grain"]==1400 and game.view["phase"]=="audience","a short or cancelled seal hold never executes")
	game.show_title()
	game.resume_game()
	check(stage.paper.visible and stage.reviewed() and game.view["grain"]==1400,"refresh/resume restores reviewed decree without execution")
	stage.begin_seal_hold()
	stage._process(1)
	check(game.view["phase"]=="result" and game.view["grain"]==1100 and game.view["history"].size()==1,"deliberate hold executes exactly one real decree")
	check(stage.art.ends_with("departure.jpg") and stage.moment.visible and not stage.paper.visible,"execution immediately shows order departure and actual outcome")
	stage.begin_seal_hold()
	stage._process(1)
	check(game.view["grain"]==1100 and game.view["history"].size()==1,"repeated holds after execution cannot settle again")
	stage._process(2)
	check(stage.art.ends_with("bridge.jpg"),"result art follows the actual repaired-road execution")
	stage.voice_enabled=false
	for i in range(5):
		if int(game.view["scene_index"])==1:break
		stage.continue_story()
	check(int(game.view["scene_index"])==1,"first reaction and report hand off to the existing second scene")
	for scene_index in range(1,4):
		check(stage.visible and stage.options.get_child_count()==4,"later audience %d has all questions and decree action" % scene_index)
		for i in range(3):game.ask_action(i)
		stage.open_decree()
		stage.seal()
		stage.begin_seal_hold()
		stage._process(1)
		check(game.view["history"].size()==scene_index+1,"later audience %d executes through the same authority" % scene_index)
		stage.advance_requested.emit()
	check(game.view["phase"]=="ending" and game.ending_group.visible,"all four existing scenes reach the actual ending")
	game.queue_free()
	await create_timer(0.4).timeout
	print("Cinematic presence acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)
