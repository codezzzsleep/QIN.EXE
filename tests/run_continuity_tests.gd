extends SceneTree
var passed:=0
var failed:=0
func _init() -> void:call_deferred("run")
func check(value: bool,label: String) -> void:
	if value:passed+=1
	else:failed+=1;printerr("FAIL: "+label)
func finish(game: ContinuousExpedition) -> void:
	var n:=0
	while game.directing and n<20:game.next_beat();n+=1
func run() -> void:
	var game: ContinuousExpedition=load("res://scenes/continuous_expedition.tscn").instantiate()
	root.add_child(game);await process_frame
	game.get_node("/root/GameConnection").set_online(false)
	game.new_game();game.prologue.finish();game.begin_chapter(0);finish(game)
	game.journey["autoplay"]=false
	game.show_exploration("grain")
	var place_id: int=game.scene_back.get_instance_id()
	game.ask_at_scene("grain")
	check(game.in_world_dialogue and game.play_layer.visible and game.conversation.visible,"question is spoken over the actual persistent place")
	check(game.scene_back.get_instance_id()==place_id,"question does not replace the grain tent")
	game.next_beat()
	check(game.scene_back.get_instance_id()==place_id and game.spoken_actor.text=="蒙毅","the witness answers in the same scene")
	finish(game)
	check(game.scene_back.get_instance_id()==place_id and game.mode=="explore","the scene stays in place when conversation returns control")
	var before:=game.core.export_save()
	game.open_proof("receipt");game._process(.1)
	check(game.overlay.visible and game.play_layer.visible and game.canvas.get_child(game.canvas.get_child_count()-2)==game.overlay,"book overlays the same scene with mouse priority")
	check(not game.soundtrack.paused and not game.room.stream_paused,"reading keeps music and room playback running")
	check(game.core.export_save()==before and "receipt" not in game.view["known"],"opening book does not grant or execute anything")
	game.book_marks={"sent":true,"received":true,"needed":true};game.book_page=1;game.draw_book()
	check(game.core.export_save()==before,"marking actual ledger columns and turning a page does not invent canonical evidence")
	game.toggle_book_pause();game._process(.1)
	check(game.soundtrack.paused and game.room.stream_paused,"explicit pause in a book really pauses music and room")
	game.close_modal();game._process(.1)
	check(game.paused and game.soundtrack.paused,"closing book preserves an explicit pause")
	game.toggle_pause();game._process(.1)
	var track:=game.soundtrack.current
	var channel:=game.soundtrack.active_index
	game.open_proof("receipt");game._process(.1)
	check(not game.soundtrack.paused and game.soundtrack.current==track and game.soundtrack.active_index==channel,"reading does not restart or replace the music channel")
	game.close_modal();game.core.inspect("receipt")
	check(game.in_world_dialogue and game.spoken_actor.text=="秦始皇 · 你","accepting proof is followed by an in-place emperor response")
	finish(game)
	check(game.scene_back.get_instance_id()==place_id and "receipt" in game.view["known"],"witness response leaves the actual known proof in the same place")
	game.ask_at_scene("grain");game.journey["autoplay"]=true
	game.voice.stop();game.speech_length=0;game.sequence_age=100
	var index:=game.sequence_index
	game.paused=true;game._process(.01)
	check(game.sequence_index==index,"continuous conversation never advances while paused")
	game.paused=false;game._process(.01)
	check(game.sequence_index==index+1,"finished continuous speech moves to the answer without another click")
	finish(game);game.open_decree();game._process(.1)
	check(not game.soundtrack.paused,"decree reading also keeps the score alive")
	game.close_modal();game.core.propose("steady")
	var draft: Dictionary=game.view["draft"].duplicate(true)
	game.core.confirm(draft["id"],int(game.view["revision"]))
	game.voice.stop();game.speech_length=0;game.sequence_age=100;game._process(.01)
	check(game.sequence_index==1 and game.view["history"].size()==1,"courier presentation continues automatically without another settlement")
	finish(game);game._process(100)
	check(game.report_ready and game.view["phase"]=="result" and game.view["history"].size()==1,"automatic connective scenes stop at the real report and wait for the player")
	game.show_title();game.queue_free();await create_timer(1).timeout
	print("Scene continuity acceptance: %d passed, %d failed" % [passed,failed]);quit(0 if failed==0 else 1)
