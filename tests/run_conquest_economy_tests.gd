extends SceneTree

const Harness = preload("res://tests/conquest_test_harness.gd")

var failures := 0
var data: Dictionary

func _initialize() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/conquest/conquest_data.json"))
	_duplicate_and_arrival()
	_capacity_and_conservation()
	_manual_and_auto()
	_worker_limits()
	_han_workshop()
	_han_protection()
	quit(failures)

func _fresh() -> ConquestCore:
	var core := ConquestCore.new()
	core.load_data(data)
	core.start_new_game()
	return core

func _advance(core: ConquestCore, ticks: int) -> void:
	for index in range(ticks):
		core.clock.advance(0.1)

func _check(id: String, outcome: bool) -> void:
	print(("PASS " if outcome else "FAIL ") + id)
	if not outcome:
		failures += 1

func _collect(core: ConquestCore, id: String, shipment: String = "") -> Dictionary:
	return core.command("manual_collect", {"facility_id": id, "shipment_id": shipment})

func _duplicate_and_arrival() -> void:
	var core := _fresh()
	var first := _collect(core, "farm_0", "first")
	var retry := _collect(core, "farm_0", "first")
	var early := core.economy.available("food") == 120 and not core.economy.has_unlock("first_collect")
	_advance(core, 40)
	var later_retry := _collect(core, "farm_0", "first")
	_check("T-ECO-01 duplicate shipment, exactly one 20-grain arrival",
		first.ok and retry.duplicate and later_retry.duplicate and core.logistics.shipments.is_empty()
		and core.economy.available("food") == 140 and core.logistics.manual_arrivals == 1)
	_check("T-ECO-06 shipment only unlocks construction on arrival", early and core.economy.has_unlock("first_collect"))
	core.free()

func _capacity_and_conservation() -> void:
	var core := _fresh()
	var used_partial := false
	for index in range(3600):
		var farm := core.economy.get_facility("farm_0")
		var held := int(farm.local_buffer)
		if held > 0 and core.logistics.shipments.is_empty() and core.economy.warehouse_space("food") > 0:
			var receipt := _collect(core, "farm_0")
			if receipt.ok and held > int(receipt.shipment.amount):
				used_partial = int(farm.local_buffer) == held - int(receipt.shipment.amount)
		_advance(core, 1)
	var balance := int(core.economy.get_facility("farm_0").local_buffer)
	var rejected := _collect(core, "farm_0")
	_check("T-ECO-02 full warehouse rejects without consuming local stock",
		balance > 0 and not rejected.ok and "仓库" in rejected.reason
		and core.economy.available("food") == 300 and balance == int(core.economy.get_facility("farm_0").local_buffer))
	_check("T-ECO-07 a partial shipment preserves the unshipped stock", used_partial)
	core.free()

func _manual_and_auto() -> void:
	var core := _fresh()
	var receipt := _collect(core, "farm_0", "manual")
	# Exercise the shared dispatcher at the moment auto dispatch becomes eligible.
	core.logistics.auto_collect = true
	core.logistics.auto_tick(core.economy, 0)
	_check("T-ECO-03 manual and auto compete for one stock and one wagon",
		receipt.ok and core.logistics.shipments.size() == 1
		and int(core.logistics.shipments[0].amount) == 20
		and int(core.economy.get_facility("farm_0").local_buffer) == 0
		and int(core.economy.incoming.food) == 20)
	core.free()

func _worker_limits() -> void:
	var core := _fresh()
	var rejected := core.command("assign_workers", {"facility_id": "farm_0", "count": 2})
	_check("T-ECO-04 workers over facility capacity are rejected", not rejected.ok
		and int(core.economy.get_facility("farm_0").workers) == 1)
	_collect(core, "farm_0")
	_advance(core, 40)
	core.command("build", {"type": "lumber", "id": "lumber"})
	_advance(core, 60)
	for index in range(4):
		var id := "farm_%d" % (index + 1)
		core.economy.grant_facility("farm", id)
		core.command("assign_workers", {"facility_id": id, "count": 1})
	var build := core.command("build", {"type": "barracks", "id": "barracks"})
	var work := core.command("assign_workers", {"facility_id": "lumber", "count": 1})
	_check("T-ECO-05 construction and production cannot occupy the same worker", build.ok and not work.ok
		and core.economy.workers_free() == 0 and int(core.economy.get_facility("lumber").workers) == 0)
	core.free()

func _han_workshop() -> void:
	var core := _fresh()
	var too_early := core.command("train", {"type": "infantry", "unit_id": "third"})
	_collect(core, "farm_0")
	_advance(core, 40)
	core.command("build", {"type": "barracks", "id": "barracks"})
	_advance(core, 50)
	var train := core.command("train", {"type": "infantry", "unit_id": "third"})
	_advance(core, 50)
	_check("T-ECO-08 third company starts only after a barracks exists",
		not too_early.ok and train.ok and core.army.units.size() == 3)
	core.command("go_to_world")
	core.command("select_node", {"node_id": "Q01"})
	core.command("place_unit", {"slot": "FC", "unit_id": "third"})
	var battle := core.command("start_battle", {"battle_id": "frontier"})
	_advance(core, 400)
	var won: bool = battle.ok and core.battle.status == "won"
	core.command("acknowledge_result")
	var build := core.command("build", {"type": "workshop", "id": "workshop"})
	_advance(core, 80)
	var worker := core.command("assign_workers", {"facility_id": "workshop", "count": 1})
	var old_material := core.economy.available("material")
	var production := core.command("start_production", {"facility_id": "workshop"})
	var no_output: bool = int(core.economy.get_facility("workshop").get("local_buffer", -1)) == 0
	_advance(core, 200)
	_check("T-ECO-09 actual Q01 unlocks one paid workshop batch with local output",
		won and build.ok and worker.ok and production.ok and no_output
		and core.economy.available("material") == old_material - 3
		and int(core.economy.get_facility("workshop").get("local_buffer", 0)) == 4)
	core.free()

func _han_protection() -> void:
	var core := Harness.army_ready()
	for index in range(4):
		if index > 0:
			core = _prepare_attempt(core, index)
		var id := "loss_%d" % index
		var old_food := core.economy.available("food")
		var old_supply := core.economy.available("supplies")
		var launched := Harness.launch(core, "Q01", id)
		# Settle a controlled loss of every deployed unit at the transaction boundary.
		for unit in core.battle.attacker:
			unit.hp = 0
		if index == 3:
			core.command("retreat")
			_check("T-HAN-04 retreat never consumes protection or returns expenses",
				launched.ok and core.han_failures.size() == 2 and core.economy.available("food") == old_food - 20)
			break
		core.battle.status = "lost"
		core._finish_battle()
		var protected := index < 2
		_check("T-HAN-%02d refunds and protection readiness on attempted loss" % (index + 1),
			launched.ok and core.battle_result.han_protected == protected
			and core.han_failures.size() == mini(index + 1, 2)
			and core.economy.available("food") == old_food - (0 if protected else 20)
			and core.economy.available("supplies") == old_supply - (0 if protected else 8)
			and (not protected or core.army.units_in_formation().all(func(unit): return unit.readiness == 100)))
		if index == 0:
			core._finish_battle()
			_check("T-HAN-05 same battle cannot refund twice", core.han_failures.size() == 1
				and core.economy.available("food") == old_food)
	core.free()

func _prepare_attempt(core: ConquestCore, index: int) -> ConquestCore:
	core.command("acknowledge_result")
	if index == 3:
		for unit in core.army.units:
			core.command("restore_readiness", {"unit_id": unit.id})
			Harness.advance(core, 200)
		core.command("emergency")
		Harness.advance(core, 200)
		Harness.collect(core, "test_barracks")
	return core
