extends SceneTree
var passed:=0
var failed:=0
func _init():call_deferred("run")
func check(ok: bool,label: String):
	if ok:passed+=1
	else:failed+=1;printerr("FAIL: "+label)
func finish(game: LivingChronicle):
	while game.directing:game.next_beat()
func run():
	var game: LivingChronicle=load("res://scenes/living_chronicle.tscn").instantiate()
	root.add_child(game);await process_frame
	game.get_node("/root/GameConnection").set_online(false);game.new_game()
	for i in range(5):game.advance_cinema()
	check(game.directing and game.audience.visible and game.conversation.visible,"chapter opens in the layered audience with the real dialogue")
	game.journey["autoplay"]=false;finish(game)
	var stage_id:=game.audience.get_instance_id()
	check(game.audience.actors.has("emperor") and game.audience.actors.has("zhao") and game.audience.actors.size()==2,"emperor and the addressed witness are independent visible layers")
	game.guide_action();check(game.audience.get_instance_id()==stage_id and game.conversation.visible,"guided inquiry retains the same stage and real dialogue")
	finish(game);var before:=game.core.export_save()
	game.open_proof("receipt")
	check(game.audience.visible and game.core.export_save()==before,"reading overlays the same space and does not grant evidence")
	game.close_modal();game.core.inspect("receipt");finish(game)
	check("receipt" in game.audience.known and game.audience.get_instance_id()==stage_id,"accepted original is reflected on the persistent desk")
	game.show_exploration("road");check(not game.audience.visible and game.scene_back.visible,"inspecting the actual road leaves the palace for the bridge scene")
	game.show_exploration("command");game.audience._process(.5);var t:=game.audience.time
	game.paused=true;game._process(.1);game.audience._process(.5)
	check(game.audience.time==t,"explicit pause freezes breathing and parallax time")
	game.paused=false;game.audience.motion=false;game.audience.suspended=false;game.audience._process(.5)
	check(game.audience.time==t,"reduced motion stops decorative motion without changing decisions")
	game.open_decree();game.draft_choice="steady";game.review_decree();game.selected_kit=["builders","guard"];game.start_mission()
	var draft: Dictionary=game.view["draft"].duplicate(true);game.close_modal();game.core.confirm(draft["id"],game.view["revision"])
	var result: Array[Dictionary]=game.build_sequence("result","")
	check(not result.is_empty() and result[0]["actor"]=="historian" and not result.any(func(beat):return beat["actor"]=="courier"),"arrival opens the actual frontline outcome without replaying departure")
	game.show_title();check(not game.audience.visible,"returning to title removes the audience from the screen")
	game.queue_free();await create_timer(1).timeout
	print("Layered audience acceptance: %d passed, %d failed" % [passed,failed]);quit(0 if failed==0 else 1)
