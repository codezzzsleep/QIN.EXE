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
	var game: Control=(load("res://scenes/cinematic_campaign.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.start_game()
	var stage: ThirdPersonPalace=game.rain_audience
	var world: PalaceWorld=stage.world
	check(stage.visible and world.active and world.camera.current,"game opens an actual3Dpalace with an active third-person camera")
	check(world.player is CharacterBody3D and world.avatar.get_node("Robe") is MeshInstance3D,"visible emperor is controlled by a real collision body")
	check(world.camera.position.distance_to(world.player.position)>4,"camera sees the emperor from outside his body")
	check(stage.mode=="walk" and not stage.dialog_open,"first task begins with player control rather than an automatic dialogue wall")
	stage.toggle_words()
	check(stage.free_panel.visible and stage.free_panel.position.y>stage.task_panel.position.y+stage.task_panel.size.y,"free input stays visible below the task panel")
	stage.toggle_words()
	var before: Dictionary=game.core.export_save()
	world.interact()
	check(game.core.export_save()==before,"distantEinteraction cannot grant evidence or advance dialogue")
	var path:=world.navigation_grid.get_id_path(Vector2i(0,14),Vector2i(10,-9))
	check(not path.is_empty(),"walk-to-target has a route around people and furniture to accounting desk")
	var first_position:=world.player.position
	world.player.position=Vector3(-3,0.05,1.2)
	world.update_camera(1)
	world.interact()
	check(game.core.state["rain_night"]["beat"]=="petition" and stage.mode=="talk","reachingZhaoandEopens the real authored conversation")
	check(world.blocked and game.view["grain"]==1400,"dialogue blocks walking while resources stay authoritative")
	stage.leave_conversation()
	check(stage.mode=="walk" and not world.blocked,"player can leave dialogue and walk without selecting an answer")
	stage.write_navigation()
	var stored: Dictionary=stage.navigation.duplicate(true)
	game.show_title()
	game.resume_game()
	check(world.player.position.distance_to(Vector3(-3,0.05,1.2))<0.1,"same campaign resumes physical navigation without reset")
	check(game.view["history"].is_empty() and game.view["grain"]==1400,"navigation and conversation recovery never spend grain")
	stage.leave_conversation()
	world.player.position=Vector3(0,0.05,7)
	stage.open_decree()
	check(not stage.paper.visible and world.target_id=="desk","decree requires approaching the actual imperial desk")
	for i in range(25):
		var id: String=game.core.state["rain_night"]["beat"]
		if id=="decision":break
		game.on_rain_action(1 if id=="responsibility" else 0,int(game.view["revision"]))
		await process_frame
	await create_timer(1.6).timeout
	stage.leave_conversation()
	world.player.position=Vector3(3.584,0.05,-4.251)
	world.walk_to_target()
	for i in range(600):
		await physics_frame
		if stage.paper.visible:break
	check(stage.paper.visible,"actual walking reaches imperial desk around courtiers after they gather at the accounts")
	world.player.position=Vector3(0,0.05,-8.2)
	stage.set_conversation(false)
	world.interact()
	check(stage.paper.visible and stage.mode=="decree","standing at the imperial desk opens a real decree")
	check(not stage.task_panel.visible,"objective strip never covers the decree title or seal panel")
	stage.seal()
	check(game.view["grain"]==1400 and not game.view["draft"].is_empty(),"reviewing a decree never spends grain")
	stage.seal()
	check(game.view["phase"]=="result" and game.view["grain"]==1100,"second confirmation executes the real resource cost once")
	check(not stage.paper.visible and stage.mode=="walk","executed draft stays in the receipt but never reopens a seal overlay over results")
	stage.set_conversation(false)
	world.interact()
	check(stage.result_report.visible and stage.mode=="report","execution is presented as a field report inside the walkable world")
	stage.finish_report()
	check(game.view["grain"]==1100 and game.view["history"].size()==1,"reading a report never repeats settlement")
	while int(game.view["scene_index"])==0:
		game.on_rain_action(0,int(game.view["revision"]))
		await process_frame
	for scene_index in range(1,4):
		check(stage.visible and world.active and int(game.view["scene_index"])==scene_index,"later audience %d keeps the third-person world" % scene_index)
		stage.leave_conversation()
		world.walk_to_target()
		for i in range(600):
			await physics_frame
			if stage.dialog_open:break
		check(stage.dialog_open,"actual walking approaches the correct speaker in audience %d without targeting their collision body" % scene_index)
		check(not stage.direction.visible and not stage.examine_button.visible,"later audience %d has no old direction text or dispatch button over its dialogue" % scene_index)
		for question_index in range(3):game.ask_action(question_index)
		await process_frame
		check(stage.options.position.y+stage.options.size.y<=806,"all four later-audience actions fit inside the design canvas")
		check(stage.target_action==game.core.current_scene()["actor"],"later audience %d points to its own speaker" % scene_index)
		stage.leave_conversation()
		stage.set_goal("desk","御案","回御案")
		world.player.position=Vector3(0,0.05,-8.2)
		world.interact()
		check(stage.paper.visible and stage.selected==game.core.current_scene()["choices"][0]["id"],"later decree %d selects a valid choice for its own scene" % scene_index)
		stage.seal()
		if scene_index==1:
			var grain_before: int=game.view["grain"]
			game.show_title()
			game.resume_game()
			check(stage.paper.visible and not game.edict_modal.visible and game.view["grain"]==grain_before,"later reviewed decree resumes in one palace overlay without executing")
		stage.seal()
		check(game.view["phase"]=="result" and game.view["history"].size()==scene_index+1,"later decree %d settles exactly once" % scene_index)
		stage.finish_report()
	check(game.view["phase"]=="ending" and game.ending_group.visible and not world.active,"four audiences reach the real ending and stop world control")
	game.start_game()
	check(world.player.position.distance_to(first_position)<0.2 and game.view["grain"]==1400,"new campaign resets navigation instead of inheriting an old location")
	game.queue_free()
	await create_timer(0.3).timeout
	print("Third-person palace acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)
