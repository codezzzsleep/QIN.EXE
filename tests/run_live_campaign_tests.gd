extends SceneTree
var passed:=0
var failed:=0
func _init():call_deferred("run")
func check(ok: bool,label: String):
 if ok:passed+=1
 else:failed+=1;printerr("FAIL: "+label)
func run():
 var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/seven_campaign.json"))
 var c:=LiveCampaignCore.new();c.start(data);c.enter_chapter(0);c.finish_intro()
 check(not c.field_act("move","fork")["ok"],"no field troops can move before an actual sealed order")
 c.propose("steady");var draft: Dictionary=c.state["draft"].duplicate(true);var original:=int(c.state["grain"]);var cost:=int(c.choice("steady")["cost"])
 c.confirm(draft["id"],draft["revision"])
 check(c.state["phase"]=="result" and c.state["grain"]==original-cost and c.field_pending(),"sealing pays the authored cost once and creates a real pending field order")
 c.confirm(draft["id"],draft["revision"])
 check(c.state["history"].size()==1 and c.state["field_orders"].size()==1,"repeated seal cannot create another live army or charge")
 check(not c.return_to_map()["ok"],"campaign cannot skip to another continent while its order is still in the field")
 check(not c.field_act("move","goal")["ok"] and c.field_mission().state["turn"]==0,"invalid route does not advance an actual order")
 for command in [["move","fork"],["move","bridge"],["move","goal"]]:c.field_act(command[0],command[1])
 check(c.field_mission().state["status"]=="failed" and c.state["grain"]==original-cost,"blind crossing fails the live transport, with sealed cost retained")
 var replay:=LiveCampaignCore.new()
 check(replay.restore(data,c.export_save()) and replay.field_pending(),"failed field route restores as an unresolved campaign obligation")
 c.reinforce(["builders","guard"])
 check(c.state["grain"]==original-cost-75 and c.state["history"].size()==1 and c.field_mission().state["turn"]==0,"reinforcements cost another 75 real grain without resealing the decree")
 check(not c.reinforce(["builders","guard"])["ok"],"an active convoy cannot charge another reinforcement")
 for command in [["move","fork"],["prepare","bridge"],["move","bridge"],["move","water"],["move","goal"]]:c.field_act(command[0],command[1])
 check(not c.field_pending() and c.field_mission().state["status"]=="won","prepared live transport arrives before campaign can advance")
 var saved:=c.export_save();check(replay.restore(data,saved) and replay.state==saved,"validated live command and expense history restores exact campaign resources")
 var forged:=saved.duplicate(true);forged["grain"]+=75
 check(not LiveCampaignCore.new().restore(data,forged),"save cannot refund spent reinforcement grain")
 forged=saved.duplicate(true);forged["field_orders"]={}
 check(not LiveCampaignCore.new().restore(data,forged),"save cannot erase live field obligations from sealed history")
 forged=saved.duplicate(true);forged["field_orders"][draft["id"]]["replay"]["commands"].append({"kind":"move","target":"madeup"})
 check(not LiveCampaignCore.new().restore(data,forged),"save cannot invent a successful route")
 c.return_to_map();check(c.state["phase"]=="map" and c.state["completed"]==["west"] and c.state["grain"]==original-cost-75,"resolved order returns to the authored chapter sequence with real extra costs")
 # A complete fresh seven-chapter rules run uses real sealed orders and field commands.
 var whole:=LiveCampaignCore.new();whole.start(data)
 for i in range(7):
  whole.enter_chapter(i);whole.finish_intro()
  var chapter_id: String=whole.chapter()["id"]
  whole.next_crew=["guard","ropes"] if chapter_id in ["steppe","markets","americas"] else ["builders","guard"]
  whole.propose("steady");var sealed: Dictionary=whole.state["draft"].duplicate(true);whole.confirm(sealed["id"],sealed["revision"])
  if i==6:
   for edge in ["1","6","7","8"]:whole.field_act("toggle",edge)
   whole.field_act("submit","")
  else:
   for move in [["move","fork"],["prepare","bridge"],["move","bridge"],["move","water"]]:whole.field_act(move[0],move[1])
   if chapter_id=="markets":whole.field_act("move","watch")
   whole.field_act("move","goal")
  check(whole.field_mission().state["status"]=="won","sealed field order actually resolves authored region "+chapter_id)
  var recovered:=LiveCampaignCore.new()
  check(recovered.restore(data,whole.export_save()),"final operation restores with exact authored and field histories: "+chapter_id)
  whole.return_to_map()
 check(whole.state["phase"]=="ending" and whole.state["completed"].size()==7,"seven sealed operations retain the original ordered story and ending")
 var g: LivingChronicle=load("res://scenes/living_chronicle.tscn").instantiate();root.add_child(g);await process_frame
 g.get_node("/root/GameConnection").set_online(false);g.new_game()
 check(g.cinema_kind=="opening" and g.cinema_page==0,"new game begins with identity and six-kingdom background")
 g.advance_cinema();g.advance_cinema();g.advance_cinema()
 check(g.cinema_kind=="demo" and g.demo.active,"background leads into an actual moving operation demonstration")
 g.advance_cinema();check(g.cinema_kind=="briefing" and g.cinema_next==0,"first chapter is introduced automatically after the demo")
 g.advance_cinema()
 while g.directing:g.next_beat()
 check(g.mode=="explore" and g.guide_task()["kind"]=="question","in-world next-action guidance leads to real questions, not invisible menus")
 var task:=g.guide_task();g.guide_action();while g.directing:g.next_beat()
 check(task["id"] in g.view["asked"] and g.guide_task()["kind"]=="proof","guide invokes actual core inquiry and waits for the player to read offered proof")
 g.open_decree();g.draft_choice="steady";g.review_decree()
 check(g.mode=="loadout" and g.view["history"].is_empty(),"crew selection occurs before committing any campaign expense")
 g.selected_kit=["builders","guard"];g.start_mission()
 check(g.decree_reviewed() and g.mission.state.is_empty(),"review prepares the real decree without an unrelated rehearsal")
 var d: Dictionary=g.view["draft"].duplicate(true);g.close_modal();g.core.confirm(d["id"],g.view["revision"]);g.show_dispatch_once()
 check(g.cinema_kind=="dispatch" and g.view["grain"]==2400-int(g.core.choice("steady")["cost"]),"actual seal flows into departing courier and committed campaign grain")
 g.advance_cinema();g.set_process(false);g.field.set_process(false)
 check(g.mode=="mission" and g.stage_group.visible and g.play_layer.visible,"courier flows into an operable live 3D field")
 g.mission_action("move","fork");g.field.actors.animate(10,false)
 g.select_unit("builders");g.mission_action("prepare","bridge");g.field.actors.animate(10,false)
 g.select_unit("convoy");g.mission_action("move","bridge");g.field.actors.animate(10,false)
 var partial:=g.core.export_save();g.show_title();g.resume_game();g.set_process(false);g.field.set_process(false)
 check(g.mode=="mission" and g.mission.state["node"]=="bridge" and g.view["grain"]==partial["grain"],"title and resume retain the committed live route without paying again")
 g.mission_action("move","water");g.field.actors.animate(10,false);g.mission_action("move","goal");g.field.actors.animate(10,false);g._process(.01)
 check(g.mission.state["status"]=="won" and g.result_shown,"actual arrival produces a field report")
 g.accept_plan()
 check(g.view["phase"]=="result" and g.directing and g.view["history"].size()==1,"live arrival flows into original consequence dialogue without another settlement")
 g.show_title();g.queue_free();await create_timer(1).timeout
 print("Living campaign acceptance: %d passed, %d failed" % [passed,failed]);quit(0 if failed==0 else 1)
