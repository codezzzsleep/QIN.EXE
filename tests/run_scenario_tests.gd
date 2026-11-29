extends SceneTree
var data: Dictionary
var passed := 0
var failed := 0

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios.json"))
	identity_and_information()
	orders_and_recovery()
	outcomes()
	dialogue_boundaries()
	print("Cinematic scenario acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed == 0 else 1)

func check(value: bool,description: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: "+description)

func fresh() -> ScenarioCore:
	var game := ScenarioCore.new()
	game.start(data)
	return game

func investigate(game: ScenarioCore) -> void:
	for q in game.current_scene()["questions"]:
		game.ask(str(q["id"]))

func order(game: ScenarioCore,id: String) -> Dictionary:
	var proposed := game.propose(id)
	if not proposed["ok"]:
		return proposed
	var d: Dictionary = proposed["draft"]
	return game.confirm(str(d["id"]),int(d["revision"]))

func play_route(ids: Array) -> ScenarioCore:
	var game := fresh()
	for id in ids:
		investigate(game)
		check(order(game,str(id))["ok"],"route command executes: "+str(id))
		check(game.advance()["ok"],"route moves to next authored point: "+str(id))
	return game

func identity_and_information() -> void:
	var game := fresh()
	var snapshot := game.snapshot()
	check(game.state["phase"] == "audience" and game.state["grain"] == 1400,"campaign opens as an audience with separate spendable grain")
	check(game.state["known"] == ["west_dispatch"],"a new audience exposes only the presented dispatch")
	check(not snapshot.has("support") and not snapshot.has("support_history") and snapshot["ending"].is_empty(),"precise support curve and truths are hidden until ending")
	check(not game.dialogue_context().has("support") and not str(game.dialogue_context()).contains(str(game.current_scene()["truth"])),"model context contains no hidden support or omniscient truth")
	check(not game.assess("verify")["ok"],"verified route requires actual road evidence")
	var money: int = game.state["grain"]
	check(game.ask("source")["ok"] and "west_receipt" in game.state["known"],"question reveals a real receipt")
	check(game.state["grain"] == money and game.state["history"].is_empty(),"asking does not execute or spend")
	check(not game.present("west_road")["ok"],"unobtained evidence cannot be presented")
	game.ask("road")
	check(game.assess("verify")["ok"] and "west_road" in game.state["npc_knowledge"]["zhao"],"known road is conveyed to the current character and unlocks the route")
	check(game.present("west_road")["ok"],"known evidence can be put beside the dispatch")
	var copy := game.snapshot()
	copy["grain"] = -1
	check(game.state["grain"] == 1400,"presentation snapshot cannot alter authoritative resources")

func orders_and_recovery() -> void:
	var game := fresh()
	check(game.scan()["ok"] and not game.scan()["ok"],"scan is usable only once per scene")
	var loaded := ScenarioCore.new()
	check(loaded.restore(data,JSON.parse_string(JSON.stringify(game.export_save()))) and not loaded.scan()["ok"],"scan limit survives JSON save/reload")
	investigate(game)
	var d: Dictionary = game.propose("verify")["draft"]
	game.ask("source")
	check(not game.confirm(d["id"],int(d["revision"]))["ok"] and game.state["grain"] == 1400,"new testimony invalidates an old reviewed decree")
	d = game.propose("verify")["draft"]
	check(loaded.restore(data,game.export_save()) and loaded.state["draft"]["id"] == d["id"],"reviewed draft restores before resource execution")
	check(loaded.confirm(d["id"],int(d["revision"]))["ok"] and loaded.state["grain"] == 1100,"seal spends exactly once and creates one result")
	var revision: int = loaded.state["revision"]
	var retry := loaded.confirm(d["id"],int(d["revision"]))
	check(retry.get("replayed",false) and loaded.state["grain"] == 1100 and loaded.state["revision"] == revision,"repeated seal has no repeat cost or event")
	check(game.restore(data,loaded.export_save()) and game.confirm(d["id"],int(d["revision"])).get("replayed",false),"executed operation identities survive result reload")
	check(game.state["history"].size() == 1 and game.snapshot()["history"][0].has("truth") == false,"result is recorded once and unrevealed truth remains hidden")
	check(not game.ask("road")["ok"] and not game.propose("rush")["ok"],"a decree in flight cannot be changed by audience commands")
	check(game.advance()["ok"] and not game.advance()["ok"],"result transition cannot skip a new audience")
	check(game.scan()["ok"] and game.state["scan_used"].size() == 2,"next scene grants a new single scan without clearing prior evidence")
	check(game.state["known"] == ["south_report"] and "west_road" not in str(game.dialogue_context()),"new character only receives its own scene's facts")
	game.state["grain"] = 20
	check(not game.propose("care")["ok"],"resource shortfall cannot form or execute a decree")
	check(not game.restore(data,{"schema":2,"phase":"result"}),"incomplete save is rejected")
	var invalid := loaded.export_save()
	invalid["history"] = []
	check(not game.restore(data,invalid),"inconsistent executed history is rejected")

func outcomes() -> void:
	var guardian := play_route(["verify","care","honor","charter"])
	check(guardian.state["ending"]["code"] == "guardian" and guardian.state["promise"] == "kept","verified humane route keeps the prior promise and reaches guardian")
	check(guardian.state["grain"] == 610 and guardian.state["ending"]["curve"] == [64,68,76,90,98],"ending reveals the exact cumulative decision curve and real treasury")
	check(guardian.state["ending"]["review"].size() == 4 and guardian.state["ending"]["review"][0]["truth"] == data["scenes"][0]["truth"],"truth review is bound to all four actual decisions")
	var restored := ScenarioCore.new()
	check(restored.restore(data,JSON.parse_string(JSON.stringify(guardian.export_save()))) and restored.snapshot()["ending"]["curve"].size() == 5,"ending and final curve survive reload")
	check(not guardian.advance()["ok"] and not guardian.scan()["ok"],"ending cannot replay resource changes or scan")
	var tyrant := play_route(["rush","care","honor","iron"])
	check(tyrant.state["ending"]["code"] == "tyrant" and tyrant.state["support"] == 54,"military control does not imply public support")
	var uprising := play_route(["rush","march","crush","iron"])
	check(uprising.state["ending"]["code"] == "uprising" and uprising.state["support"] == 0,"cumulative extraction produces rebellion rather than a victory voiceover")
	var ascension := play_route(["delegate","delegate","delegate","surrender"])
	check(ascension.state["ending"]["code"] == "ascension" and ascension.state["dependence"] == 3,"takeover requires repeated delegations and explicit permanent transfer")
	var human := play_route(["delegate","delegate","honor","charter"])
	check(human.state["ending"]["code"] != "ascension","past delegation alone never silently transfers final authority")
	var insufficient := fresh()
	for id in ["verify","care","honor"]:
		investigate(insufficient)
		order(insufficient,id)
		insufficient.advance()
	check(not insufficient.assess("surrender")["ok"],"permanent takeover cannot occur without required delegated authority")
	var broken := play_route(["verify","care","crush","charter"])
	check(broken.state["promise"] == "broken" and broken.state["ending"]["code"] != "guardian","later goodwill does not erase a broken signed promise")

func dialogue_boundaries() -> void:
	var game := fresh()
	var before := game.export_save()
	var local := game.local_reply("朕命天下立即归一")
	check(local.get("free",false) and game.state == before,"unsupported free expression cannot directly modify the world")
	var ctx := game.dialogue_context()
	check(ctx["facts"].size() == 1 and ctx["actor"] == "zhao","model sees current actor public facts only")
	var revision: int = game.state["revision"]
	check(game.record_reply("你怕什么？","臣怕把推算当成亲眼见过的事实。",revision) and game.state["grain"] == before["grain"],"validated reply changes expression without executing anything")
	check(not game.record_reply("旧问题","迟到的回应",revision),"stale model reply cannot overwrite newer accepted state")
	check(ScenarioDialogueClient.validated_reply({"reply":"臣愿据实回答。"}) != "","reply-only payload is accepted")
	check(ScenarioDialogueClient.validated_reply({"action":"conquer"}).is_empty() and ScenarioDialogueClient.validated_reply(["reply"]).is_empty(),"invalid model structures fall back rather than becoming game actions")
	check(not game.local_reply("")["ok"] and not game.local_reply("甲".repeat(401))["ok"],"free-input bounds are enforced before requesting a model")
