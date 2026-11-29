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
	var connection=root.get_node("GameConnection")
	var original_online: bool=connection.online_enabled
	connection.set_online(false)
	check(connection.endpoint("dialogue").is_empty(),"native offline makes no dialogue request")
	check(connection.endpoint("speech").is_empty(),"native offline makes no dynamic speech request")
	connection.set_online(true)
	check(connection.endpoint("dialogue").ends_with("/api/dialogue") and connection.endpoint("speech").ends_with("/api/speech"),"desktop uses same key-free server routes as Web")
	check(connection.endpoint("anything").is_empty(),"transport does not expose arbitrary routes")
	connection.set_online(false)
	var game=load("res://scenes/imperial_words.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(is_instance_valid(game.desktop_options),"native options exist on the actual game")
	game.start_game()
	var before: Dictionary=game.core.export_save()
	game.open_desktop_options()
	check(game.desktop_options.visible and game.rain_audience.paused,"native settings pause the story")
	game.close_desktop_options()
	check(not game.rain_audience.paused and game.core.export_save()==before,"closing settings resumes exactly without changing progress")
	game.rain_audience.toggle_pause()
	game.open_desktop_options()
	game.close_desktop_options()
	check(game.rain_audience.paused,"native settings preserve a pre-existing pause")
	game.rain_audience.toggle_pause()
	var auto_original: bool=game.rain_audience.automatic
	game.rain_audience.toggle_auto()
	check(FileAccess.file_exists(game.rain_audience.director_preferences_path()),"native automatic pacing preference is saved to an independent file")
	game.rain_audience.read_preferences()
	check(game.rain_audience.automatic!=auto_original,"native automatic pacing survives reload")
	game.rain_audience.toggle_auto()
	var client:=ScenarioDialogueClient.new()
	root.add_child(client)
	var received: Array=[]
	client.reply_ready.connect(func(id: int,text: String,source: String):received.append({"id":id,"text":text,"source":source}))
	client.request_reply("你怕什么？",game.core.dialogue_context(),"原剧情仍可继续。")
	await process_frame
	await process_frame
	check(received.size()==1 and received[0]["source"]=="local","offline desktop query finishes locally without hanging")
	check(game.core.export_save()==before,"offline model transport never executes a game action")
	connection.set_online(original_online)
	client.queue_free()
	game.queue_free()
	await create_timer(0.6).timeout
	print("Desktop parity acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)
