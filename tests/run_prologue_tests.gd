extends SceneTree
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("run")

func check(value: bool, description: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: "+description)

func run() -> void:
	var scene := load("res://scenes/cinematic_campaign.tscn") as PackedScene
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	var intro: ComicPrologue = game.prologue
	check(not intro.visible and game.title_group.visible,"new player starts at a title with a story entry")
	check(intro.image.size == Vector2(1250,430) and intro.portrait.size == Vector2(340,450),"imported texture sizes never override safe illustration and portrait bounds")
	var campaign: Dictionary = game.saved.duplicate(true)
	game.begin_prologue()
	check(intro.visible and not game.audience.visible and game.saved == campaign,"opening intro preserves existing campaign without executing it")
	for i in range(5):
		intro.show_panel(i)
		await process_frame
		check(intro.narration.player.playing and intro.narration.player.stream.get_length() > 4,"actual local narration starts on panel %d" % i)
		check(intro.caption.visible_characters == -1 and intro.caption.get_line_count() <= 3,"full story caption is visible and fits on panel %d" % i)
		check(int(game.presentation["intro_page"]) == i and game.saved == campaign,"panel progress saved separately from campaign %d" % i)
	intro.show_panel(2)
	intro.toggle_pause()
	var age := intro.age
	await create_timer(0.1).timeout
	check(is_equal_approx(intro.age,age) and intro.narration.player.stream_paused,"pause stops panel clock and voice together")
	intro.advance()
	check(intro.index == 3 and intro.paused and intro.narration.player.stream_paused,"manual paging while paused does not resume voice")
	check(intro.caption.visible_characters == -1,"paging while paused keeps complete story text readable")
	intro.back()
	check(intro.index == 2,"previous page returns to the requested story panel")
	game.show_title()
	check(not intro.narration.player.playing and game.presentation["intro_active"],"return to title stops speech and keeps unfinished story")
	game.begin_prologue()
	check(intro.index == 2,"unfinished intro resumes at its saved page")
	intro.finish()
	check(game.view["phase"] == "audience" and int(game.view["grain"]) == 1400 and game.view["history"].is_empty(),"skip enters first audience with no decree or grain spent")
	check(game.rain_audience.visible and game.core.state["rain_night"]["beat"] == "arrival","prologue hands directly to the living rain-night scene")
	game.on_rain_action(0,int(game.view["revision"]))
	check(game.core.state["rain_night"]["beat"] == "petition" and int(game.view["grain"]) == 1400,"taking the dispatch introduces Zhao Ming without spending grain")
	game.on_rain_action(0,int(game.view["revision"]))
	check(game.core.state["rain_night"]["beat"] == "guarantee" and int(game.view["grain"]) == 1400,"questioning leads to confrontation without executing a decision")
	campaign = game.core.export_save()
	game.show_title()
	game.replay_prologue()
	intro.show_panel(4)
	intro.finish()
	check(game.title_group.visible and game.core.export_save() == campaign,"replaying intro returns to title and never resets progress")
	game.resume_game()
	var restored: Dictionary = game.core.export_save()
	check(not intro.visible and restored["known"] == campaign["known"] and restored["grain"] == campaign["grain"] and restored["history"] == campaign["history"],"existing campaign resumes without replaying intro or losing actual progress")
	game.dismiss_guide()
	check(not game.guide.get_parent().visible and game.core.export_save() == restored,"dismissing guide does not alter game state")
	game.queue_free()
	await create_timer(0.2).timeout
	print("Comic prologue acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed == 0 else 1)
