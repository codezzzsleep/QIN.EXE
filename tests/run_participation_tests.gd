extends SceneTree
var passed:=0
var failed:=0
func _init() -> void:call_deferred("run")
func check(value: bool,label: String) -> void:
	if value:passed+=1
	else:failed+=1;printerr("FAIL: "+label)
func finish(game: ImperialParticipation) -> void:
	var remaining:=20
	while game.directing and remaining>0:
		game.next_beat();remaining-=1
func run() -> void:
	var game: ImperialParticipation=load("res://scenes/imperial_participation.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.get_node("/root/GameConnection").set_online(false)
	game.new_game();game.begin_chapter(0)
	check(game.directing and game.sequence.size()==3 and game.sequence[0]["actor"]=="historian","first scene establishes waiting people then visible emperor and Zhao")
	game._process(60)
	check(game.view["phase"]=="intro","opening cannot silently skip the player's directed scene")
	finish(game)
	check(game.view["phase"]=="audience","player deliberately enters first interrogation")
	game.initiated="question:grain";game.core.ask("grain")
	check(game.sequence.size()==2 and game.sequence[0]["actor"]=="emperor" and game.sequence[1]["actor"]=="meng","selected question actually starts with emperor then minister response")
	finish(game);game.open_proof("receipt")
	check(game.modal=="proof" and "receipt" not in game.view["known"],"physical proof does not grant knowledge until read")
	game.close_modal();game.core.inspect("receipt")
	check(game.event_kind=="proof" and game.sequence[-1]["actor"]=="meng","read receipt receives an authored witness response")
	finish(game);game.initiated="scan";game.core.scan();finish(game);game.core.inspect("scan");finish(game)
	game.open_confrontation()
	check(game.modal=="confrontation" and not game.view["reversal"],"choosing how to ask is deliberate and does not yet confront")
	game.close_modal();game.core.confront(int(game.view["revision"]),"private")
	check(game.current_approach()=="private" and game.view["court_memory"].size()==1,"actual private approach is recorded once")
	check(game.sequence.size()==3 and game.sequence[-1]["text"]==game.direction["west_responses"]["private"]["text"],"chosen treatment produces distinct personal reply")
	finish(game)
	var saved:=game.core.export_save();var restored:=SevenCampaignCore.new()
	check(restored.restore(game.data,saved) and restored.state["court_memory"][0]["approach"]=="private","chosen treatment survives campaign restore")
	var legacy:=saved.duplicate(true);legacy.erase("court_memory")
	check(restored.restore(game.data,legacy) and restored.state["court_memory"].is_empty(),"previous seven-campaign progress remains structurally loadable")
	game.addressed_actor="zhao"
	check(game.conversation_context()["actor"]=="zhao" and game.conversation_context()["encounters"][0]["approach"]=="private","free question targets the selected person with their actual remembered treatment")
	game.open_words();game.free_words.text="Tell me why";game.free_words.caret_column=11
	game.addressed_actor="meng";game.open_words();game.free_words.insert_text_at_caret(".")
	check(game.free_words.text=="Tell me why." and game.free_words.caret_column==12,"continuing words after changing recipient preserves text and insertion position")
	game.close_modal()
	game.core.ask("road");finish(game);game.core.inspect("road");finish(game);game.core.ask("trade");finish(game);game.core.inspect("trade");finish(game)
	game.core.propose("gold");var draft: Dictionary=game.view["draft"].duplicate(true)
	game.core.confirm(draft["id"],int(game.view["revision"]))
	var actual:=game.core.export_save()
	check(game.directing and game.sequence.size()==5 and actual["grain"]==2220,"one actual decree starts courier and field sequence after exactly one spend")
	game.next_beat();game.next_beat()
	var position:=game.sequence_index
	game.saved=JSON.parse_string(JSON.stringify(game.saved))
	game.show_title();game.resume_game()
	check(game.sequence_index==position and game.view["grain"]==2220,"resume returns to the same courier scene without another charge")
	finish(game)
	check(game.report_ready and game.view["history"].size()==1 and game.view["grain"]==2220,"watching every field and personal report cannot resettle")
	game.core.confirm(draft["id"],int(game.view["revision"]))
	check(game.view["grain"]==2220 and game.view["history"].size()==1,"replayed command stays idempotent through the new presentation")
	game.core.return_to_map()
	check(game.map_caption.text.contains("回书已入案") and game.view["history"][0]["approach"]=="private","map and history retain actual personal treatment")
	game.core.enter_recruit("zhangqian")
	check(game.view["phase"]=="recruit" and game.prompt.visible and not game.prompt.text.is_empty(),"recruitment keeps its own question visible outside the directed audience")
	game.core.leave_recruit()
	game.begin_chapter(1)
	check(game.sequence[0]["text"]==actual["history"][0]["result"],"next chapter begins with real consequences of the previous decree")
	game.show_title();game.queue_free();await create_timer(0.5).timeout
	print("Imperial participation acceptance: %d passed, %d failed" % [passed,failed]);quit(0 if failed==0 else 1)
