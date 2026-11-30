extends SceneTree
var game: ImperialTransformation
var passed:=0
var failed:=0
func _init() -> void:call_deferred("run")
func check(value: bool,label: String) -> void:
 if value:passed+=1
 else:failed+=1;printerr("FAIL: "+label)
func button(id: String) -> Button:
 for b in game.controls:
  if is_instance_valid(b) and b.is_visible_in_tree() and b.get_meta("action_id","")==id:return b
 return null
func run() -> void:
 game=load("res://scenes/imperial_transformation.tscn").instantiate();root.add_child(game);await process_frame
 game.get_node("/root/GameConnection").set_online(false)
 var untouched:=game.saved.duplicate(true);game.show_demo();await process_frame
 check(game.core.state.is_empty() and game.saved==untouched,"opening demonstration does not replace a retained campaign with a fresh one")
 game.show_title();game.new_game();await process_frame
 check(game.mode=="opening" and game.core.state["grain"]==2400,"new campaign introduces identity before spending any resource")
 button("opening_enter").pressed.emit();button("opening_enter").pressed.emit();await process_frame
 check(game.opening_page==2 and game.saved["presentation"]["opening_page"]==2,"background progress is saved separately from actual army orders")
 button("opening_enter").pressed.emit();await process_frame
 check(game.mode=="court" and game.saved["presentation"]["mode"]=="court","entering actual court does not resume stale opening presentation")
 button("continue_court").pressed.emit();game.open_decree();await process_frame
 check(button("seal")!=null and game.modal=="decree","new shell exposes the real authored decree review")
 game.review_decree();await process_frame
 check(game.decree_reviewed() and button("seal").text.contains("按住"),"reviewed decree redraws into actual hold-to-seal rather than a stale review button")
 var draft: Dictionary=game.view["draft"].duplicate(true);game.close_modal();game.core.confirm(draft["id"],draft["revision"]);await process_frame
 check(game.mode=="operation" and game.core.state["grain"]==2100,"new shell reaches unresolved actual operation after once-only seal")
 game.select_site("bridge");game.deploy_tool("builders","bridge");game.deploy_tool("guard","camp");await process_frame
 check(game.board.current.state["escort"] and game.board.items.has("dynamic_escort"),"physical deployment appears as actual guard models")
 game.open_plan_details();await process_frame
 check(button("configure:route:ridge")!=null and not game.score_is_paused(),"deployment modal is readable without pausing the score")
 game.close_modal();game.core.act("launch");game.core.act("advance");await process_frame
 check(game.board.items["bridge_deck0"].visible and not game.board.items["bridge_deck1"].visible,"first construction turn visibly repairs only the first bridge span")
 var paused_turn: int=game.core.operation().state["turn"];game.paused=true;button("advance").pressed.emit()
 check(game.core.operation().state["turn"]==paused_turn,"paused shell blocks real time-advance inputs")
 game.paused=false
 var before:=game.core.export_save();game.show_demo();await process_frame;button("demo_back").pressed.emit();await process_frame
 check(game.core.export_save()==before and game.mode=="operation" and game.board.current.state["bridge"]==1,"replaying the demo returns to the exact in-progress real bridge")
 game.show_title();game.resume_game();await process_frame
 check(game.mode=="operation" and game.core.state["grain"]==2100,"returning to title and resuming does not duplicate order costs")
 for i in range(4):game.core.act("advance")
 game.core.return_to_map();await process_frame
 check(game.mode=="world" and button("camp")!=null,"world retains an always-reachable entry to every recruit")
 game.open_camp();await process_frame
 check(button("camp:zhangqian")!=null or button("adviser:zhangqian")!=null,"authored first recruit is exposed in the shared camp adapter")
 game.close_modal();game.show_title();game.queue_free();await create_timer(1).timeout
 print("Transformation UI acceptance: %d passed, %d failed"%[passed,failed]);quit(0 if failed==0 else 1)
