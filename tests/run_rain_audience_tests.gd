extends SceneTree
var passed := 0
var failed := 0
var data: Dictionary

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios.json"))
	call_deferred("run")

func check(value: bool, description: String) -> void:
	if value: passed += 1
	else:
		failed += 1
		printerr("FAIL: "+description)

func action(game: RainAudienceCore, index: int=0) -> void:
	check(game.act(index,int(game.state["revision"]))["ok"],"current dramatic action accepted: "+str(game.state["rain_night"]["beat"]))

func reach_decision(treatment: int) -> RainAudienceCore:
	var game := RainAudienceCore.new()
	game.start(data)
	for i in range(5): action(game)
	check(game.state["rain_night"]["beat"] == "caught" and "west_receipt" in game.state["known"],"actually examining receipt discovers contradictory signed grain")
	action(game,treatment)
	action(game)
	action(game)
	action(game)
	action(game)
	action(game,1)
	check(game.state["rain_night"]["beat"] == "decision" and game.state["grain"] == 1400 and game.state["history"].is_empty(),"character confrontation never spends grain or executes a decree")
	return game

func seal(game: RainAudienceCore, id: String) -> Dictionary:
	var result := game.propose(id)
	check(result["ok"],"proposal uses actual evidence and grain: "+id)
	var d: Dictionary = result["draft"]
	check(game.confirm(d["id"],int(d["revision"]))["ok"],"decree executed once: "+id)
	return d

func run() -> void:
	var public_game := reach_decision(0)
	var private_game := reach_decision(1)
	check(public_game.state["rain_night"]["treatment"] == "public" and private_game.state["rain_night"]["treatment"] == "private","two ways of treating Zhao Ming are real persisted decisions")
	check(public_game.state["known"] == private_game.state["known"],"truth can be established with public or private accountability")
	var revision: int = public_game.state["revision"]
	check(not public_game.act(0,revision-1)["ok"] and public_game.state["revision"] == revision,"double click or stale dramatic action cannot advance a new beat")
	var draft := seal(public_game,"verify")
	seal(private_game,"verify")
	var execution: Dictionary = public_game.state["history"][0]["execution"]
	check(int(execution["days"]) == 2 and int(execution["delivered"]) == 270 and int(execution["seed_taken"]) == 0 and not execution["pass_taken"] and execution["highland_post"],"repairing bridge actually sacrifices the early pass while protecting supply")
	check(public_game.state["history"][0]["memory"] != private_game.state["history"][0]["memory"],"same military order retains distinct personal memory")
	check(public_game.state["relationships"]["zhao"]["reporting"] != private_game.state["relationships"]["zhao"]["reporting"],"accountability changes the future reporting relationship")
	var saved := public_game.export_save()
	var restored := RainAudienceCore.new()
	check(restored.restore(data,JSON.parse_string(JSON.stringify(saved))),"result and relationship restore from real JSON")
	check(restored.confirm(draft["id"],int(draft["revision"])).get("replayed",false) and restored.state["grain"] == 1100,"recovered seal never charges again")
	for game in [public_game,private_game,restored]:
		action(game)
		action(game)
		check(game.current_beat()["text"].contains("臣"),"the commander reacts to the actual way he was treated")
		action(game)
		action(game)
	check(public_game.state["scene_index"] == 1 and public_game.state["dialogue"][0]["text"] != private_game.state["dialogue"][0]["text"],"next audience concretely recalls prior personal treatment")
	var rushed := reach_decision(0)
	seal(rushed,"rush")
	check(rushed.state["history"][0]["execution"]["seed_taken"] == 45 and rushed.state["history"][0]["execution"]["pass_taken"],"immediate attack records45seed grain and the gained pass")
	var delegated := reach_decision(1)
	seal(delegated,"delegate")
	check(delegated.state["history"][0]["execution"]["local_authority"] and delegated.state["dependence"] == 1,"terminal delegation records local authority transfer")
	var legacy := ScenarioCore.new()
	legacy.start(data)
	legacy.ask("road")
	var old := legacy.export_save()
	check(restored.restore(data,old) and restored.state["rain_night"]["beat"] == "decision" and restored.state["grain"] == 1400,"old evidence saves resume their actual progress")
	var bad := restored.export_save()
	bad["rain_night"]["beat"] = "verified_road"
	check(not restored.restore(data,bad),"audience cannot restore into an unexecuted outcome scene")
	print("Rain-night audience acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed == 0 else 1)
