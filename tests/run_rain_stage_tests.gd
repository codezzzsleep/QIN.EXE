extends SceneTree
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("run")

func check(value: bool, description: String) -> void:
	if value: passed += 1
	else:
		failed += 1
		printerr("FAIL: "+description)

func run() -> void:
	var game := (load("res://scenes/cinematic_campaign.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.start_game()
	var stage: RainAudience = game.rain_audience
	check(stage.visible and not game.audience.visible,"new first audience uses the complete scene rather than the legacy information panel")
	check(not stage.tools_menu.visible and stage.examine_button.visible,"tools are optional and the dispatch is the first physical action")
	await create_timer(0.7).timeout
	stage.toggle_pause()
	check(stage.paused and stage.voice.player.stream_paused,"pause after finished camera fade still pauses voice safely")
	stage.toggle_pause()
	check(not stage.paused and not stage.voice.player.stream_paused,"resuming after finished fade does not restart an invalid tween")
	for i in range(20):
		var id: String = game.core.state["rain_night"]["beat"]
		if id == "decision": break
		game.on_rain_action(1 if id == "responsibility" else 0,int(game.view["revision"]))
		await process_frame
	stage.open_decree()
	await process_frame
	check(stage.paper.visible and not stage.caption.visible and not stage.options.visible,"decree focuses attention by hiding underlying dialogue and actions")
	check(stage.paper_detail.position.y+stage.paper_detail.size.y <= stage.paper_budget.position.y,"decree description leaves a separate readable budget line")
	check(stage.paper_budget.position.y+stage.paper_budget.size.y <= stage.paper_warning.position.y,"budget and caution never overlap")
	stage.seal()
	check(stage.seal_button.text.contains("盖玺") and game.view["grain"] == 1400,"first confirmation only reviews a real draft")
	stage.seal()
	check(game.view["phase"] == "result" and stage.caption.visible and not stage.paper.visible and game.view["grain"] == 1100,"second confirmation shows actual consequence and spends once")
	game.show_title()
	check(not stage.voice.player.playing and not stage.visible,"returning to title stops scene voice")
	game.resume_game()
	check(game.view["phase"] == "result" and game.view["grain"] == 1100 and stage.visible,"resuming result keeps the same consequence without resettling")
	game.queue_free()
	await create_timer(0.3).timeout
	print("Rain-night stage acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed == 0 else 1)
