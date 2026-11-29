extends SceneTree
## Behavioral acceptance for the imperial chapter, independent of UI timing.

var data: Dictionary
var passed := 0
var failed := 0


func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/imperial_chapter.json"))
	_test_identity_and_information()
	_test_language_and_validation()
	_test_execution_and_recovery()
	_test_outcomes()
	_test_legacy_tactical()
	if passed + failed < 30:
		failed += 1
		printerr("FAIL: acceptance groups did not all execute")
	print("Imperial chapter acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)


func _check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: "+description)


func _new(stance: String = "inquiry") -> ImperialChapterCore:
	var chapter := ImperialChapterCore.new()
	chapter.start_chapter(data,stance)
	return chapter


func _investigate(chapter: ImperialChapterCore) -> void:
	chapter.ask("envoy","shortage")
	chapter.ask("envoy","road")
	chapter.ask("envoy","passage")
	chapter.ask("general","minimum")
	chapter.present("minister","convoy_log")


func _execute(chapter: ImperialChapterCore, options: Dictionary) -> Dictionary:
	var proposal := chapter.propose_order(options)
	if not proposal.get("ok",false):
		return proposal
	var draft: Dictionary = proposal["draft"]
	return chapter.confirm_order(str(draft["id"]),int(draft["revision"]))


func _finish_march(chapter: ImperialChapterCore) -> void:
	for i in range(3):
		chapter.advance_march()


func _test_identity_and_information() -> void:
	var chapter := _new("decisive")
	_check(chapter.world["player"]=="秦始皇" and chapter.world["stance"]=="decisive","player and opening stance are stored")
	_check(not chapter.world["memories"]["general"].is_empty(),"opening stance is remembered by a character")
	_check(chapter.world["known"]==["ledger"],"hidden evidence is not public at the start")
	var locked := chapter.ask("minister","accounts")
	_check(locked.get("locked",false) and "audit_note" not in chapter.world["known"],"minister cannot disclose audited facts without the receipt")
	chapter.ask("envoy","shortage")
	_check("convoy_log" in chapter.world["known"],"effective question grants a real evidence item")
	chapter.present("minister","convoy_log")
	_check("audit_note" in chapter.world["known"] and "village_petition" in chapter.world["known"],"presenting contradictory evidence changes testimony")
	_check(not chapter.world["memories"]["minister"].is_empty(),"character retains a specific evidence encounter")
	chapter.scan("general")
	chapter.scan("envoy")
	_check(not chapter.scan("minister")["ok"] and chapter.world["scans"]==0,"limited terminal scan cannot be used a third time")
	var copy := chapter.chapter_snapshot()
	copy["grain"] = -1
	_check(chapter.world["grain"]==1200,"snapshot mutations do not modify authoritative world")


func _test_language_and_validation() -> void:
	var chapter := _new()
	var question := chapter.interpret("修桥要多少粮？","minister")
	_check(question.get("kind","")=="reply" and "repair_estimate" in chapter.world["known"],"a natural question about repair cost does not become an order")
	var intent := chapter.interpret("拨一半军粮，由使者验账，核验通过后出兵，战后补偿百姓","envoy")
	var options: Dictionary = intent.get("options",{})
	_check(intent.get("kind","")=="draft" and options.get("amount",0)==600 and options.get("executor","")=="envoy" and options.get("condition","")=="verified","free expression composes amount, executor and condition")
	_check(chapter.world["grain"]==1200 and chapter.world["phase"]=="council","interpreting a decree never spends resources")
	_check(not chapter.propose_order(options)["ok"],"verification condition requires real evidence")
	chapter.ask("envoy","shortage")
	_check(chapter.propose_order(options)["ok"],"supported composed order becomes valid after evidence")
	var too_large := chapter.default_order()
	too_large["amount"] = 1800
	_check(not chapter.propose_order(too_large)["ok"] and chapter.world["grain"]==1200,"over-budget decree is blocked without spending")
	var unsupported := chapter.interpret("朕命天下立即归一","general")
	_check(unsupported.get("kind","")=="unsupported" and chapter.world["control"]=="未控制","unsupported absolute conquest cannot mutate control")
	_check(not chapter.present("minister","tribal_letter")["ok"],"unseen evidence cannot be presented")


func _test_execution_and_recovery() -> void:
	var chapter := _new()
	_investigate(chapter)
	var proposal := chapter.propose_order(chapter.default_order())
	var draft: Dictionary = proposal["draft"]
	chapter.ask("general","window")
	_check(not chapter.confirm_order(str(draft["id"]),int(draft["revision"]))["ok"] and chapter.world["grain"]==1200,"a stale draft cannot spend resources after new testimony")
	proposal = chapter.propose_order(chapter.default_order())
	draft = proposal["draft"]
	_check(chapter.confirm_order(str(draft["id"]),int(draft["revision"]))["ok"] and chapter.world["grain"]==600,"confirmed decree spends its exact cost once")
	var retry := chapter.confirm_order(str(draft["id"]),int(draft["revision"]))
	_check(retry.get("replayed",false) and chapter.world["grain"]==600,"retry does not execute or spend twice")
	var reloaded := ImperialChapterCore.new()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(chapter.export_chapter_save()))
	_check(reloaded.restore_chapter_save(data,saved) and reloaded.world["phase"]=="march","JSON save restores an in-flight decree")
	retry = reloaded.confirm_order(str(draft["id"]),int(draft["revision"]))
	_check(retry.get("replayed",false) and reloaded.world["grain"]==600,"idempotency survives save and reload")
	_finish_march(reloaded)
	_check(reloaded.world["phase"]=="aftermath" and reloaded.world["control"]=="军事控制","reports apply actual territory control before governance")
	_check("记得" in str(reloaded.world["dialogues"]["envoy"][-1]["text"]),"returning envoy explicitly recalls the old promise")
	_check(not reloaded.ask("general","motive")["ok"],"council cannot silently alter a decree in flight")
	reloaded.resolve_aftermath(true)
	var remaining: int = reloaded.world["grain"]
	_check(not reloaded.resolve_aftermath(true)["ok"] and reloaded.world["grain"]==remaining,"postwar settlement also rejects duplicate execution")
	_check(not reloaded.restore_chapter_save(data,{"schema":1,"phase":"march"}),"incomplete save is rejected")


func _test_outcomes() -> void:
	var rush := _new()
	_investigate(rush)
	_execute(rush,rush.default_order())
	_finish_march(rush)
	rush.resolve_aftermath(true)
	_check(rush.world["ending"]["code"]=="rush_kept" and rush.world["control"]=="稳定整合","investigation plus limited expedition reaches a genuine successful integration")
	var secure := _new()
	var order := secure.default_order()
	order.merge({"route":"secure","executor":"minister"},true)
	_execute(secure,order)
	_check(secure.world["grain"]==480 and secure.world["days"]==1,"minister's repair route pays works and time cost")
	_finish_march(secure)
	secure.resolve_aftermath(true)
	_check(secure.world["ending"]["code"]=="secure_kept" and secure.world["control"]=="稳定整合","securing supply creates a distinct successful route")
	var accord := _new()
	accord.ask("envoy","passage")
	order = accord.default_order()
	order.merge({"route":"accord","executor":"envoy","amount":360},true)
	_execute(accord,order)
	_finish_march(accord)
	accord.resolve_aftermath(true)
	_check(accord.world["ending"]["code"]=="accord_kept" and accord.world["control"]=="稳定整合","negotiated submission also changes territory and integrates after keeping terms")
	var failed_order := _new()
	_execute(failed_order,failed_order.default_order())
	_finish_march(failed_order)
	failed_order.resolve_aftermath(true)
	_check(failed_order.world["ending"]["code"]=="supply_failure" and failed_order.world["control"]=="未控制","uninvestigated supply shortfall causes an explainable military failure")
	var broken := _new()
	broken.ask("envoy","passage")
	_execute(broken,order)
	_finish_march(broken)
	broken.resolve_aftermath(false)
	_check(broken.world["promise"]=="broken" and broken.world["control"]=="归附动摇","breaking a promise destabilizes actual negotiated control")
	_check(broken.world["ending"]["code"]=="unkept_conquest","victory does not erase an unkept promise")
	var squeezed := _new()
	order = squeezed.default_order()
	order.merge({"route":"secure","amount":900,"executor":"general"},true)
	_execute(squeezed,order)
	_finish_march(squeezed)
	_check(not squeezed.resolve_aftermath(true)["ok"] and squeezed.world["phase"]=="aftermath","an unaffordable postwar promise remains explicitly impossible")


func _test_legacy_tactical() -> void:
	var legacy := GameCore.new()
	var game_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_data.json"))
	legacy.init_game(game_data,{},false,42,true)
	var initial := legacy.get_snapshot()
	_check(initial["tactical_mode"] and int(initial["regions"][0]["max_hp"])==25,"legacy default tactical rules remain available")
	var attack := legacy.conventional_attack("steppe")
	var next := legacy.end_turn()
	_check(attack["ok"] and next["ok"] and legacy.turn==2,"legacy tactical opening attack and turn transition still execute")
