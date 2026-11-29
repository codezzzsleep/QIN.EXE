extends SceneTree
var passed:=0
var failed:=0

func _init() -> void:call_deferred("run")

func check(value: bool,description: String) -> void:
	if value:passed+=1
	else:
		failed+=1
		printerr("FAIL: "+description)

func set_beat(game: Control,id: String) -> void:
	game.core.state["rain_night"]["beat"]=id
	game.core._emit()

func run() -> void:
	var game=load("res://scenes/imperial_words.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.start_game()
	var stage: ImperialWords=game.rain_audience
	stage.voice_enabled=false
	stage.voice.set_enabled(false)
	stage.emperor.set_enabled(false)
	check(stage is ImperialWords,"dedicated experimental scene uses explicit player intent")
	set_beat(game,"petition")
	var before: Dictionary=game.core.export_save()
	var plan:=ImperialIntent.suggest("不要让他说完，我要先看军报。",game.core)
	check(plan.is_empty() and game.core.export_save()==before,"negative response cannot silently choose let-him-finish")
	game.on_rain_words("不要让他说完，我要先看军报。")
	await process_frame
	await process_frame
	check(game.view["rain_night"]["beat"]=="petition" and game.view["grain"]==1400,"unmatched negative words remain conversation and cannot advance the beat")
	stage.continue_story()
	set_beat(game,"caught")
	before=game.core.export_save()
	check(stage.offer_words("不要当众责问，给他一次重报机会。"),"private treatment has a concrete in-world proposal")
	check(stage.intent_plan.size()==1 and stage.intent_plan[0]["index"]==1,"negated public rebuke is excluded from the private proposal")
	check(stage.intent_quote.text.contains("不要当众责问") and stage.paused,"proposal preserves player's exact words and pauses the scene")
	check(game.core.export_save()==before,"reading interpreted treatment does not record it")
	stage.close_intent()
	check(game.core.export_save()==before and not stage.paused,"withdrawing words leaves treatment and pause state intact")
	stage.offer_words("不要当众责问，给他一次重报机会。")
	stage.confirm_intent(0)
	check(game.view["rain_night"]["treatment"]=="private" and game.view["rain_night"]["beat"]=="private_admission","player confirmation follows the real private-treatment branch")
	set_beat(game,"caught")
	stage.offer_words("当众说清楚，或者给他一次重报机会。")
	check(stage.intent_plan.size()==2,"ambiguous treatment offers alternatives instead of using first keyword")
	before=game.core.export_save()
	stage.continue_story()
	check(game.core.export_save()==before,"space cannot select an underlying treatment from the proposal")
	stage.close_intent()
	set_beat(game,"ledger")
	before=game.core.export_save()
	check(ImperialIntent.suggest("先别指出实收165石，我再看一遍。",game.core).is_empty(),"negated receipt does not create a proof proposal")
	check(game.core.export_save()==before and not game.view["known"].has("west_receipt"),"understanding receipt wording grants no evidence")
	stage.offer_words("把实收165石的签收簿拿给朕看。")
	stage.confirm_intent(0)
	check(stage.proof.visible and game.view["rain_night"]["beat"]=="ledger" and not game.view["known"].has("west_receipt"),"confirmed evidence request opens the actual object before revealing knowledge")
	stage.confirm_proof()
	check(game.view["known"].has("west_receipt") and game.view["rain_night"]["beat"]=="caught","only actual receipt inspection grants its evidence")
	set_beat(game,"petition")
	stage.offer_words("粮道，谁替你作保？")
	var stale_revision: int=game.view["revision"]
	game.core.state["revision"]+=1
	stage.state["revision"]=game.core.state["revision"]
	stage.confirm_intent(0)
	check(game.view["rain_night"]["beat"]=="petition" and int(game.core.state["revision"])>stale_revision,"stale confirmed intent cannot execute against a newer revision")
	set_beat(game,"decision")
	stage.offer_words("等两日先修桥，别抢谷口。")
	check(stage.intent_plan.size()==1 and stage.intent_plan[0]["kind"]=="decree" and stage.intent_plan[0]["index"]==0,"negated rush clause leaves only the authored repair mandate")
	stage.confirm_intent(0)
	check(stage.paper.visible and stage.selected=="verify" and game.view["grain"]==1400 and game.view["history"].is_empty(),"natural-language command opens a concrete mandate without spending grain")
	check(stage.seal_button.disabled,"missing route evidence still blocks the interpreted command")
	stage.close_decree()
	stage.offer_words("为什么不能先修桥？")
	check(not stage.intent_panel.visible,"a why-question about a mandate remains a question")
	stage.toggle_pause()
	stage.offer_words("粮道谁作保？")
	stage.close_intent()
	check(stage.paused,"opening and withdrawing a proposal preserves pre-existing pause")
	stage.toggle_pause()
	game.queue_free()
	await create_timer(0.6).timeout
	print("Imperial intent acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)
