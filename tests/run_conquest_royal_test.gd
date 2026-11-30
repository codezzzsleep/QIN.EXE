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

func _check(label: String, passed: bool) -> void:
	print(("PASS " if passed else "FAIL ") + label)
	if not passed:
		failures += 1
