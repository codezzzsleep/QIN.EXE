extends SceneTree

const Harness = preload("res://tests/conquest_test_harness.gd")

func _initialize() -> void:
	var core := Harness.army_ready()
	Harness.build(core, "lumber", 60)
	core.command("assign_workers", {"facility_id": "test_lumber", "count": 1})
	_play(core)

func _play(core: ConquestCore) -> void:
	for node in ["Q01", "Q02", "Q03", "Q04", "Q05"]:
		if node == "Q02":
			Harness.build(core, "workshop", 80)
			core.command("assign_workers", {"facility_id": "test_workshop", "count": 1})
			Harness.collect(core, "farm_0")
			core.command("toggle_auto_collect")
			core.command("start_production", {"facility_id": "test_workshop"})
			Harness.advance(core, 265)
		if node != "Q01":
			if not Harness.recover(core):
				_fail(core, node, "整备资源不足")
				return
			Harness.advance(core, 100)
		if node == "Q04":
			Harness.build(core, "waystation", 120)
		var preparation := Harness.prepare(core, node)
		if not preparation.ok:
			_fail(core, node, preparation.reason)
			return
		var cost: Dictionary = core.map.nodes[node].expedition_cost
		for batch in range(15):
			if core.economy.can_spend(cost):
				break
			Harness.advance(core, 250)
		var result := Harness.fight(core, node, "route_" + node)
		if not result.ok:
			_fail(core, node, str(result))
			return
		print("PASS S4 ", node, " won in ", result.tick, " ticks ", result.stock)
		core.command("acknowledge_result")
		if node == "Q02":
			Harness.advance(core, 1)
			var automatic := core.command("toggle_auto_produce")
			if not automatic.ok:
				_fail(core, node, automatic.reason)
				return
		if node == "Q04":
			core.command("toggle_auto_orders")
	var ok := core.map.first_wins.size() == 5 and core.economy.has_unlock("node_Q06_start")
	ok = ok and core.economy.has_unlock("G2") and core.map.open_formation_slots().size() == 5
	ok = ok and Harness.recover(core)
	print("PASS S4 five-battle progression and recovery" if ok else "FAIL S4 final progress")
	core.free()
	quit(0 if ok else 1)

func _fail(core: ConquestCore, node: String, reason: String) -> void:
	print("FAIL S4 ", node, ": ", reason)
	print("Stock: ", core.economy.onhand, " barracks: ", core.train_job)
	core.free()
	quit(1)
