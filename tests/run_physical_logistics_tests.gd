extends SceneTree
var passed:=0
var failed:=0
func _init() -> void:call_deferred("run")
func check(value: bool,label: String) -> void:
 if value:passed+=1
 else:failed+=1;printerr("FAIL: "+label)
func finish(game) -> void:
 while game.directing:game.next_beat()
func settle(game) -> void:
 game.field.actors.animate(10,false)
func run() -> void:
 var game: PhysicalExpedition=load("res://scenes/physical_expedition.tscn").instantiate()
 root.add_child(game);await process_frame
 game.get_node("/root/GameConnection").set_online(false)
 game.new_game();game.prologue.finish();game.begin_chapter(0);finish(game)
 game.open_decree();game.draft_choice="steady";game.review_decree();game.selected_kit=["builders","guard"];game.start_mission()
 game.set_process(false);game.field.set_process(false)
 var b:=game.field;var a:=b.actors
 check(is_instance_valid(b.camera) and b.terrain.mesh.get_surface_count()==1,"actual lit 3D scene is attached to the playable mission")
 var ground: Array=b.terrain.mesh.surface_get_arrays(0)
 check(ground[Mesh.ARRAY_NORMAL][(10*84+10)*6].y>.5 and b.height_at(-.6,-3.4)>2.5,"ground faces the camera and the mountain pass has real relief")
 check(a.wagon_bodies.multimesh.visible_instance_count==3 and a.sacks.multimesh.visible_instance_count==12 and a.escort["bodies"].multimesh.visible_instance_count==12,"visible carts, sacks and formation start from actual supplies and strength")
 var escort_root: Node3D=a.escort["root"]
 var all_grounded:=true
 for index in range(12):
  var local: Vector3=a.escort["bodies"].multimesh.get_instance_transform(index).origin
  var at: Vector3=escort_root.to_global(local)
  if absf(at.x)>11.8 or absf(at.z)>7.2:all_grounded=false
 check(all_grounded,"all initial formation feet remain on the terrain slab")
 var first: Transform3D=a.wagon_bodies.multimesh.get_instance_transform(0)
 var last: Transform3D=a.wagon_bodies.multimesh.get_instance_transform(2)
 check(b.pick_unit(b.camera.unproject_position(first*Vector3(0,.7,0)))=="convoy" and b.pick_unit(b.camera.unproject_position(last*Vector3(0,.7,0)))=="convoy","every visible grain wagon can be selected, including the rear of the column")
 var node_button: Button
 for c in game.controls:
  if is_instance_valid(c) and c.get_meta("action_id","")=="node:watch":node_button=c
 check(game.over_field_button(node_button.position+node_button.size*.5),"destination labels take input priority over models beneath them")
 game.mission_action("move","goal")
 check(game.mission.state["turn"]==0 and not a.moving(),"invalid direct movement neither animates nor spends a turn")
 game.mission_action("move","fork")
 var start:=a.convoy.position
 game.mission_action("move","bridge")
 check(game.mission.state["turn"]==1 and a.travel==0,"rapid consecutive orders cannot skip physical travel or spend a second turn")
 a.animate(.4,false)
 check(a.convoy.position.distance_to(start)>.01 and a.convoy.position.distance_to(b.node_position("fork"))>.01,"accepted order moves the actual convoy between endpoints")
 var frozen:=a.convoy.position;var wheel:=a.wheel_phase
 a.animate(5,true)
 check(a.convoy.position==frozen and a.wheel_phase==wheel,"pause freezes position and wheels without cancelling the accepted order")
 settle(game)
 game.project_labels()
 var crew_at:=game.canvas_point(b.camera.unproject_position(a.crews["builders"]["root"].position+Vector3(0,.65,.3)))
 check(not game.over_field_button(crew_at),"destination labels move clear of the actual builder formation after arrival")
 check(a.convoy.position.distance_to(b.node_position("fork"))<.08,"convoy finishes on the actual destination terrain")
 game.select_unit("guard");game.mission_action("prepare","bridge")
 check(game.mission.state["turn"]==1,"wrong crew cannot silently use another crew's tools")
 game.select_unit("builders");game.mission_action("prepare","bridge")
 check(game.mission.state["prepared"].has("bridge") and not b.visible_preparations.has("bridge"),"rules commit once, while the broken bridge waits for the dispatched builders")
 a.animate(1.4,false)
 check(a.crews["builders"]["root"].position.distance_to(a.dispatch_from)>.5 and not b.visible_preparations.has("bridge"),"builders physically arrive before their work repairs the deck")
 a.animate(1.0,false)
 check(b.visible_preparations.has("bridge") and a.dispatch_age<1,"bridge repairs after work, before the crew finishes returning")
 settle(game)
 check(a.crews["builders"]["root"].position.distance_to(a.dispatch_from)<.08 and game.mission.state["tools"]["builders"]==1,"prepared crew returns and spends exactly one tool use")
 game.select_unit("convoy");game.mission_action("move","bridge");settle(game)
 var middle:=game.mission.export_save();var restored:=ExpeditionMission.new()
 check(restored.restore(game.chapter_play(),middle) and restored.state==game.mission.state,"accepted route remains exactly replayable without visual animation in the save")
 var view:=SubViewport.new();view.own_world_3d=true;root.add_child(view);var restored_board:=TerrainBoard.new();view.add_child(restored_board);restored_board.build(game.chapter_play(),restored.state);restored_board.set_process(false)
 check(restored_board.visible_preparations.has("bridge") and not restored_board.actors.moving(),"fresh scene restores the repaired bridge and final position without replaying the order")
 game.toggle_quality()
 check(game.field_view.size==Vector2i(786,420) and not b.sunlight.shadow_enabled and game.journey["fluid_terrain"],"fluid mode actually reduces the render target and shadow cost and persists")
 check(game.field_point(Vector2(100,80))==Vector2(75,60) and game.canvas_point(Vector2(75,60))==game.BOARD_RECT.position+Vector2(100,80),"quality change preserves the input and projected label coordinate mapping")
 game.toggle_follow()
 check(b.follow_convoy and b.zoom<17.5,"close view follows the actual convoy rather than creating another scenario")
 game.toggle_follow()
 game.mission_action("move","water");settle(game);game.mission_action("move","goal")
 check(game.mission.state["status"]=="won" and not game.result_shown and a.moving(),"final report waits until the physical convoy reaches the goal")
 settle(game);game._process(.01)
 check(game.result_shown and game.view["grain"]==2400 and game.view["history"].is_empty(),"arrival opens the actual result and rehearsal never charges the campaign")
 game.accept_plan();var draft: Dictionary=game.view["draft"].duplicate(true)
 game.close_modal();game.core.confirm(draft["id"],int(game.view["revision"]));finish(game)
 game.core.confirm(draft["id"],int(game.view["revision"]))
 check(game.view["history"].size()==1,"physical rehearsal and actual decree still settle the campaign only once")
 # A costly crossing has different model quantities, and restoring it preserves those costs.
 var bad:=ExpeditionMission.new();bad.start(game.play_data["chapters"]["west"],"steady",["ropes","guard"])
 bad.act("move","fork");bad.act("move","bridge")
 restored_board.queue_free();await process_frame
 var loss_board:=TerrainBoard.new();view.add_child(loss_board);loss_board.build(bad.definition,bad.state);loss_board.set_process(false)
 check(loss_board.actors.wagon_bodies.multimesh.visible_instance_count==2 and loss_board.actors.sacks.multimesh.visible_instance_count==8 and loss_board.actors.escort["bodies"].multimesh.visible_instance_count==8,"unprotected crossing visibly loses one cart, four sacks and formation strength")
 # All six regional definitions build their own terrain; overseas transport uses ships.
 for id in ["steppe","markets","monsoon","europe","americas"]:
  var m:=ExpeditionMission.new();m.start(game.play_data["chapters"][id],"gold",["builders","guard"])
  var region:=TerrainBoard.new();view.add_child(region);region.build(m.definition,m.state);region.set_process(false)
  check(region.definition["id"]==id and region.actors.seafaring()==(id=="americas") and (id!="americas" or region.actors.wheels.multimesh.visible_instance_count==0),"region retains its own terrain and transport model: "+id)
  if id=="americas":
   var dock:=region.node_position("start")
   check(region.height_at(dock.x,dock.z)<-.1 and absf(region.actors.convoy.position.y+.2)<.01,"overseas convoy docks at sea level beside its island, with buildings left ashore")
  region.queue_free();await process_frame
 view.queue_free();game.show_title();game.queue_free();await create_timer(1.0).timeout
 print("Physical logistics acceptance: %d passed, %d failed" % [passed,failed]);quit(0 if failed==0 else 1)
