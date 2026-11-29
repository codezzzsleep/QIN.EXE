extends SceneTree
var passed:=0
var failed:=0
func _init() -> void:call_deferred("run")
func check(value: bool,label: String) -> void:
	if value:passed+=1
	else:failed+=1;printerr("FAIL: "+label)
func finish(game: ImperialExpedition) -> void:
	var n:=0
	while game.directing and n<15:game.next_beat();n+=1
func run() -> void:
	var definition: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/expedition_play.json"))
	var stage:=ExpeditionMission.new()
	check(not stage.start(definition["chapters"]["west"],"steady",["builders","builders"]),"loadout cannot duplicate a scarce crew")
	stage.start(definition["chapters"]["west"],"steady",["ropes","guard"])
	check(not stage.act("move","goal") and stage.state["turn"]==0,"cannot teleport or spend a turn on an invalid command")
	for id in ["fork","bridge","goal"]:stage.act("move",id)
	check(stage.state["status"]=="failed" and stage.state["cargo"]==200,"blind direct crossing really fails delivery conditions")
	check(not stage.act("wait"),"failed routes require a new attempt")
	for id in definition["chapters"]:
		var config: Dictionary=definition["chapters"][id]
		var crew: String="medicine" if id=="monsoon" else "guard" if id in ["paradox","steppe","europe","americas"] else "ropes"
		stage.start(config,"gold",[crew,"builders"])
		if id=="paradox":
			for edge in ["1","6","7","8"]:stage.act("toggle",edge)
			stage.act("submit")
		else:
			stage.act("move","fork");stage.act("prepare","ridge");stage.act("move","ridge");stage.act("move","market");stage.act("trade")
			if id=="monsoon":stage.act("move","goal")
			else:stage.act("wait");stage.act("move","watch");stage.act("move","goal")
		check(stage.state["status"]=="won" and stage.state["people"]==100,"gold route can be earned with preparation and watch timing in "+id)
		var restored:=ExpeditionMission.new()
		check(restored.restore(config,JSON.parse_string(JSON.stringify(stage.export_save()))) and restored.state==stage.state,"actual command replay restores exact mission in "+id)
	stage.start(definition["chapters"]["paradox"],"gold",["guard","builders"]);stage.act("submit")
	check(stage.state["status"]=="failed" and stage.state["reason"].contains("旁路"),"unrestricted default network really fails the human oversight objective")
	stage.start(definition["chapters"]["paradox"],"delegate",["guard","builders"])
	for edge in ["2","5","10"]:stage.act("toggle",edge)
	stage.act("submit")
	check(stage.state["status"]=="won" and "human" not in stage.reachable(),"permanent terminal path requires a different actual permission network")
	var long_trial:=ExpeditionMission.new();long_trial.start(definition["chapters"]["paradox"],"gold",["guard","builders"])
	for i in range(70):long_trial.act("toggle","0")
	for edge in ["1","6","7","8"]:long_trial.act("toggle",edge)
	long_trial.act("submit")
	var long_restore:=ExpeditionMission.new()
	check(long_restore.restore(definition["chapters"]["paradox"],long_trial.export_save()) and long_restore.state==long_trial.state and long_restore.state["status"]=="won","a long legitimate circuit experiment remains verifiable and resumable")
	var forged:=stage.export_save();forged["commands"].append({"kind":"toggle","target":"999"})
	check(not ExpeditionMission.new().restore(definition["chapters"]["paradox"],forged),"replay rejects invented commands and cannot manufacture a verified plan")
	var game: ImperialExpedition=load("res://scenes/imperial_expedition.tscn").instantiate()
	root.add_child(game);await process_frame
	game.get_node("/root/GameConnection").set_online(false)
	game.saved={};game.resume_game()
	check(game.prologue.visible and game.journey.get("intro_active",false),"continue without a save starts a recoverable new introduction")
	game.prologue.finish();game.show_title()
	var good_save: Dictionary=game.saved.duplicate(true)
	var stored_before:=FileAccess.get_file_as_string(ImperialExpedition.EXP_SAVE)
	game.saved["grain"]=-1;game.resume_game()
	check(game.title_group.visible and FileAccess.get_file_as_string(ImperialExpedition.EXP_SAVE)==stored_before,"invalid campaign is rejected without replacing the original file or leaving title")
	game.saved=good_save
	game.new_game()
	check(game.prologue.visible and game.prologue.panels[0]["text"].contains("六国") and game.view["grain"]==2400,"new game actually introduces unified Qin before any map or decree")
	game.prologue.show_panel(2);game.show_title()
	game.begin_prologue(true);game.prologue.show_panel(1);game.prologue.finish()
	game.resume_game()
	check(game.prologue.visible and game.prologue.index==2,"replaying history preserves the actual unfinished introduction page")
	game.prologue.finish();game.begin_chapter(0);finish(game)
	check(game.mode=="explore" and game.play_layer.visible and game.chapter_play()["scenes"].size()==3,"first chapter opens three explorable environments")
	game.show_exploration("grain");game.ask_at_scene("grain");finish(game)
	game.open_proof("receipt")
	check(not game.play_layer.visible and game.overlay.visible,"physical evidence panel cannot send clicks into world controls behind it")
	game.close_modal();game.core.inspect("receipt");finish(game)
	check("receipt" in game.view["known"] and game.mode=="explore","question and actual evidence reading return to the explorable scene")
	game.open_decree();game.draft_choice="steady";game.review_decree()
	check(game.mode=="loadout" and game.view["draft"].is_empty() and game.view["history"].is_empty(),"review cannot bypass the playable route or settle a decree")
	game.selected_kit=["builders","guard"];game.start_mission()
	game.dragging_convoy=true;game.pause_mission()
	check(not game.dragging_convoy and game.mission.state["turn"]==0,"pausing cancels an unfinished convoy drag without moving or spending a turn")
	game.close_modal()
	game.selected_node="goal";game.draw_mission();await process_frame
	var note: Label
	for item in game.play_layer.get_children():
		if item is Control and item.position==Vector2(1120,236):note=item.get_child(0)
	check(is_instance_valid(note) and note.size.x<=270 and note.get_line_count()>1,"long destination conditions wrap inside the mission sidebar")
	game.mission_action("move","fork");game.mission_action("prepare","bridge");game.mission_action("move","bridge")
	var mid_mission: Dictionary=game.mission.state.duplicate(true)
	game.show_title();game.resume_game()
	check(game.mode=="mission" and game.mission.state==mid_mission,"title and resume recover exact mission commands without another turn")
	game.mission_action("move","water");game.mission_action("move","goal")
	check(game.mission.state["status"]=="won" and game.view["grain"]==2400,"successful rehearsal spends its own reserves, never campaign grain")
	game.accept_plan()
	check(game.plan_valid("steady") and not game.plan_valid("iron") and not game.view["draft"].is_empty(),"verified route is bound to its own decree before review")
	var draft: Dictionary=game.view["draft"].duplicate(true)
	game.close_modal();game.core.confirm(draft["id"],int(game.view["revision"]))
	check(game.view["history"].size()==1,"only actual core confirmation settles the prepared decree")
	finish(game);game.core.confirm(draft["id"],int(game.view["revision"]))
	check(game.view["history"].size()==1,"route and report cannot duplicate settlement")
	game.show_title();game.queue_free();await create_timer(1.0).timeout
	print("Playable expedition acceptance: %d passed, %d failed" % [passed,failed]);quit(0 if failed==0 else 1)
