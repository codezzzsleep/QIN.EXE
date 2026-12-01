extends SceneTree

const Harness = preload("res://tests/conquest_test_harness.gd")
var failures := 0

func _initialize() -> void:
	if OS.get_environment("QIN_CONQUEST_TEST_SAVE") != OS.get_user_data_dir():
		push_error("Run with a disposable XDG_DATA_HOME and matching QIN_CONQUEST_TEST_SAVE directory.")
		quit(1)
		return
	_grain_warrant()
	_merit_and_policy()
	_domestic_orders()
	quit(failures)

func _grain_warrant() -> void:
	var core := Harness.fresh()
	var money := core.economy.available("money")
	var food := core.economy.available("food")
	var order := core.command("issue_grain_warrant", {"order": "express"})
	var duplicate := core.command("issue_grain_warrant", {"order": "routine"})
	_check("express warrant debits once and takes the quoted time", order.ok and not duplicate.ok
		and core.economy.available("money") == money - ConquestCore.EXPRESS_GRAIN_COST
		and core.economy.available("food") == food
		and core.logistics.shipments.size() == 1
		and order.shipment.total_ticks == ConquestCore.EXPRESS_GRAIN_TICKS)
	Harness.advance(core, ConquestCore.EXPRESS_GRAIN_TICKS - 1)
	_check("grain in transit remains unavailable", core.economy.available("food") == food)
	Harness.advance(core, 1)
	_check("warehouse recognizes the single delivery", core.economy.available("food") == food + 20
		and core.economy.has_unlock("first_collect"))
	core.free()

func _merit_and_policy() -> void:
	var core := Harness.army_ready()
	var battle := Harness.fight(core, "Q01", "first-win")
	var offer := core.merit_offer("u_inf_0")
	var money := core.economy.available("money")
	var readiness := int(core.army.get_unit("u_inf_0").readiness)
	var award := core.command("invest_merit", {"unit_id": "u_inf_0"})
	var duplicate := core.command("invest_merit", {"unit_id": "u_inf_0"})
	_check("victory earns merit, and the king can invest it once", battle.ok
		and award.ok and award.rank == "公士" and not duplicate.ok
		and core.economy.available("money") == money - int(offer.get("money", 0))
		and int(core.army.get_unit("u_inf_0").readiness) == mini(100, readiness + 12))
	core.command("acknowledge_result")
	var funded := core.command("ratify_policy", {"node_id": "Q02", "order": "fund"})
	var repeated := core.command("ratify_policy", {"node_id": "Q02", "order": "fund"})
	core.command("go_to_world")
	var selected := core.command("select_node", {"node_id": "Q02"})
	var plan := core.expedition_plan()
	_check("funded court preparation changes the real expedition cost", funded.ok and not repeated.ok and selected.ok
		and int(plan.cost.supplies) == 8 and core.economy.available("money") == money - int(offer.get("money", 0)) - 6)
	var written := core.command("save")
	var restored := Harness.fresh()
	var loaded := restored.command("load")
	_check("new records survive writing and loading",
		written.ok and loaded.ok and restored.merit_roll == core.merit_roll
		and restored.royal_orders == core.royal_orders and restored.expedition_plan() == plan)
	core.free()
	restored.free()

func _domestic_orders() -> void:
	var core := Harness.fresh()
	Harness.collect(core, "farm_0")
	Harness.build(core, "barracks", 50)
	var food := core.economy.available("food")
	var relief := core.command("domestic_order", {"order": "relief"})
	var cooldown := core.command("domestic_order", {"order": "levy"})
	_check("relief spends 24 grain, raises support from 65 to 77 and starts a shared cooldown",
		relief.ok and relief.support_delta == 12 and not cooldown.ok
		and core.economy.available("food") == food - 24 and core.public_support == 77)
	var before := core.military_power()
	var initial_train_ticks := int(core._data.unit_defs.infantry.train_ticks)
	var order := core.command("train", {"type": "infantry", "unit_id": "third"})
	var ticks := ceili(initial_train_ticks * 0.8)
	Harness.advance(core, ticks - 1)
	var in_training := core.army.get_unit("third").is_empty()
	Harness.advance(core, 1)
	var recruit := core.army.get_unit("third")
	_check("support cuts real recruitment time and the recruit increases national military power",
		order.ok and order.train_ticks == ticks and in_training and not recruit.is_empty()
		and core.military_power() == before + core.company_power(recruit))

	core.map.record_win("Q02", core.economy, core.army)
	core.command("go_to_world")
	var connected := core.command("integrate", {"node_id": "Q02", "method": "local"})
	var repeated := core.command("integrate", {"node_id": "Q02", "method": "local"})
	var region: Dictionary = core.map.integrated.Q02
	food = core.economy.available("food")
	var incoming := roundi(int(region.amount) * 1.2)
	Harness.advance(core, int(region.setup_ticks) + ConquestMap.INCOME_PERIOD_TICKS)
	_check("local administration adds support once, and high support delivers the boosted food",
		connected.ok and not repeated.ok and core.public_support == 81
		and core.logistics.shipments.any(func(load): return load.amount == incoming))
	var travel := int(core.logistics.shipments[0].ticks_left) if not core.logistics.shipments.is_empty() else 0
	Harness.advance(core, travel)
	_check("boosted regional food actually arrives in the warehouse",
		core.economy.available("food") == food + incoming)

	core.command("go_to_camp")
	var money := core.economy.available("money")
	var service := core.command("domestic_order", {"order": "service"})
	_check("reduced service costs money and raises support", service.ok and service.support_delta == 8
		and core.economy.available("money") == money - 18 and core.public_support == 89)
	var written := core.command("save")
	var restored := Harness.fresh()
	var loaded := restored.command("load")
	_check("support, last policy and cooldown survive a save round trip", written.ok and loaded.ok
		and restored.public_support == 89 and restored.last_domestic_order == "service"
		and restored.next_domestic_order_tick == core.next_domestic_order_tick)

	var policy_start := core.clock.tick
	core.public_support = 52
	Harness.advance(core, ConquestCore.GOVERNANCE_DELAY - 1)
	var last_locked: bool = not core.command("domestic_order", {"order": "levy"}).ok
	Harness.advance(core, 1)
	var supply := core.economy.available("supplies")
	food = core.economy.available("food")
	var levy := core.command("domestic_order", {"order": "levy"})
	_check("levy can run on the exact next tick and lowers support while adding stock",
		last_locked and core.clock.tick == policy_start + ConquestCore.GOVERNANCE_DELAY
		and levy.ok and core.public_support == 38 and core.economy.available("food") == food + 12
		and core.economy.available("supplies") == supply + 6)
	var slow := core.command("train", {"type": "infantry", "unit_id": "fourth"})
	_check("low support slows real recruitment and regional output", slow.ok
		and slow.train_ticks == ceili(initial_train_ticks * 1.2) and core.support_income_percent() == 80)
	Harness.advance(core, ConquestCore.GOVERNANCE_DELAY)
	core.economy.onhand.food = core.economy.warehouse_cap().food
	supply = core.economy.available("supplies")
	var full := core.command("domestic_order", {"order": "levy"})
	_check("full storage rejects the entire levy", not full.ok and core.public_support == 38
		and core.economy.available("supplies") == supply and core.clock.tick >= core.next_domestic_order_tick)
	core.economy.onhand.food = 12
	var short := core.command("domestic_order", {"order": "relief"})
	_check("unaffordable relief leaves grain, support and cooldown intact", not short.ok
		and core.economy.available("food") == 12 and core.public_support == 38
		and core.clock.tick >= core.next_domestic_order_tick)
	core.free()
	restored.free()

func _check(label: String, passed: bool) -> void:
	print(("PASS " if passed else "FAIL ") + label)
	if not passed:
		failures += 1
