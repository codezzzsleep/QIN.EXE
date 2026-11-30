extends SceneTree

const Campaign = preload("res://tests/conquest_campaign_harness.gd")
const Rules = preload("res://tests/conquest_test_harness.gd")
var core: ConquestCore

func _initialize() -> void:
	core = Campaign.found_camp()
	var complete := Campaign.china(core)
	if complete:
		core.command("finish_unification")
		core.command("production_policy", {"target": 120})
		for id in ["E3", "E4", "L3", "MIII"]:
			if not Campaign.research(core, id):
				_complete(false, "研究 " + id)
				return
		complete = _world()
	_complete(complete, "世界 18 场、全部首胜、委派与试航")

func _world() -> bool:
	for zone in range(1, 7):
		var base := "W%d0" % zone
		var reversed: bool = zone in [1, 3, 5] and not (zone == 1 and OS.has_environment("QIN_CONQUEST_W1_FORWARD"))
		var first: Array = [2, 1, 3] if reversed else [1, 2, 3]
		for location in first:
			var node := base + str(location)
			if not Campaign.recover(core) or not Campaign.launch_node(core, node):
				print("FAIL world node ", node, " stock ", core.economy.onhand)
				return false
			if location == 3:
				var inventory := core.economy.onhand.duplicate()
				var retry := core.command("start_battle", {"battle_id": "campaign_" + node})
				core._finish_battle()
				if not retry.get("duplicate", false) or core.economy.onhand != inventory:
					print("FAIL duplicate world core reward ", node)
					return false
			if node == "W603":
				return core.map.first_wins.size() == 30
			core.command("acknowledge_result")
		if not _connect(base + "3"):
			return false
		match zone:
			1:
				if not Campaign.research(core, "G4") or not Campaign.research(core, "M5") or not _event("S07"):
					return false
				core.command("equip_module", {"unit_id": "u_arch_0", "module": "M5"})
				print("PASS S6 W1 node order ", first, "; both first nodes required for W103")
			2:
				for id in ["L4", "L5", "G5"]:
					if not Campaign.research(core, id):
						return false
				if not _facility("shipyard") or not _facility("overseas_warehouse") or not _dispatch():
					return false
			4:
				if not Campaign.research(core, "M6") or not _event("S10"):
					return false
				core.command("equip_module", {"unit_id": "engines", "module": "M6"})
			5:
				if not Campaign.research(core, "L6"):
					return false
				if core.node_block_reason("W601") != "先完成远洋试航":
					print("FAIL S6 W601 should be locked before the trial")
					return false
				var trial := core.command("trigger_event", {"event_id": "S12"})
				Rules.advance(core, 399)
				var blocked := not core.node_block_reason("W601").is_empty()
				Rules.advance(core, 1)
				if not trial.ok or not blocked or not core.node_block_reason("W601").is_empty():
					print("FAIL S6 trial activation, temp state ", core.event_jobs)
					return false
				print("PASS S6 exactly 400 ticks for S12 to open W6")
	return false

func _event(id: String) -> bool:
	var event: Dictionary = core.event_defs[id]
	if not Campaign.fund(core, event.cost):
		return false
	var activated := core.command("trigger_event", {"event_id": id})
	if not activated.ok:
		print("FAIL event ", id, " ", activated)
		return false
	Rules.advance(core, int(event.ticks) + 1)
	return core.completed_events.has(id)

func _connect(id: String) -> bool:
	core.command("go_to_world")
	var result := core.command("integrate", {"node_id": id, "method": "local"})
	core.command("go_to_camp")
	Rules.advance(core, 100)
	if not result.ok or not core.map.connected(id):
		print("FAIL connect ", id, " ", result)
		return false
	return true

func _facility(type: String) -> bool:
	var def: Dictionary = core.economy._defs[type]
	if not Campaign.fund(core, def.build_cost[0]):
		return false
	var build := Rules.build(core, type, int(def.build_ticks[0]))
	if not build.ok:
		print("FAIL build ", type, " ", build)
	return build.ok

func _dispatch() -> bool:
	for index in range(3):
		var result := core.command("train", {"type": "infantry", "unit_id": "reserve" + str(index)})
		if not result.ok:
			return false
		Rules.advance(core, 50)
	var data := {"id": "first_patrol", "node_id": "W103", "hero_id": "neishiteng",
		"template": "patrol", "unit_ids": ["reserve0", "reserve1", "reserve2"]}
	var before := core.economy.available("food")
	var started := core.command("dispatch_detachment", data)
	var duplicate := core.command("dispatch_detachment", data)
	if not started.ok or not duplicate.get("duplicate", false) or core.economy.available("food") != before - 20:
		print("FAIL S6 dispatch escrow ", started, " ", duplicate)
		return false
	var scout := core.army.get_unit("reserve0")
	var locked := scout.has("detachment")
	var out_of_formation: bool = not core.command("place_unit", {"slot": "FL", "unit_id": "reserve0"}).ok
	Rules.advance(core, 600)
	var success: bool = locked and out_of_formation and not scout.has("detachment") and int(scout.readiness) == 90 and core.detachments.is_empty()
	print("PASS S6 dispatch conserves escrow and releases troops once" if success else "FAIL S6 dispatch settlement")
	return success

func _complete(passed: bool, reason: String) -> void:
	print("PASS S6 " if passed else "FAIL S6 ", reason)
	var disposable := OS.get_environment("QIN_CONQUEST_TEST_SAVE")
	if passed and not disposable.is_empty() and disposable == OS.get_user_data_dir():
		passed = core.command("save").ok
	core.free()
	quit(0 if passed else 1)
