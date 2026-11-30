extends RefCounted
## A complete campaign driver using production data and public commands.

const Rules = preload("res://tests/conquest_test_harness.gd")
const CHINA := ["Q01", "Q02", "Q03", "Q04", "Q05", "Q06", "Q07", "Q08", "Q09", "Q10", "Q11", "Q12"]

static func found_camp() -> ConquestCore:
	var core := Rules.army_ready()
	Rules.build(core, "lumber", 60)
	core.command("assign_workers", {"facility_id": "test_lumber", "count": 1})
	return core

static func fund(core: ConquestCore, cost: Dictionary, rounds: int = 40) -> bool:
	for period in range(rounds):
		if core.economy.can_spend(cost):
			return true
		if core.economy.available("money") < int(cost.get("money", 0)) + 25:
			for order in ["food_order", "material_order"]:
				core.command("fill_order", {"order_id": order})
		Rules.advance(core, 200)
	return core.economy.can_spend(cost)

static func recover(core: ConquestCore) -> bool:
	for unit in core.army.units:
		if int(unit.readiness) >= 90:
			continue
		if not fund(core, core.army.readiness_cost(unit.id)):
			return false
		var repair := core.command("restore_readiness", {"unit_id": unit.id})
		if not repair.ok:
			return false
		Rules.advance(core, 200)
	return true

static func research(core: ConquestCore, id: String) -> bool:
	if core.economy.has_unlock(id) or core.researched.has(id):
		return true
	var definition: Dictionary = core.tech_defs.get(id, {})
	var cost: Dictionary = definition.get("cost", {"material": 60, "money": 60})
	if not fund(core, cost):
		return false
	var queued := core.command("research", {"tech_id": id})
	if not queued.ok:
		print("Research ", id, ": ", queued)
		return false
	Rules.advance(core, int(core.research_queue.ticks_left))
	return core.researched.has(id)

static func china(core: ConquestCore, keep_result: bool = false) -> bool:
	for node in CHINA:
		if node == "Q02":
			Rules.build(core, "workshop", 80)
			core.command("assign_workers", {"facility_id": "test_workshop", "count": 1})
			Rules.collect(core, "farm_0")
			core.command("toggle_auto_collect")
			core.command("start_production", {"facility_id": "test_workshop"})
			Rules.advance(core, 270)
		if node == "Q04":
			Rules.build(core, "waystation", 120)
		if node == "Q06":
			Rules.build(core, "academy", 150)
			if not core.economy.has_facility("academy"):
				return false
			core.command("train", {"type": "siege", "unit_id": "engines"})
			Rules.advance(core, 100)
			if core.army.get_unit("engines").is_empty():
				return false
		if node == "Q07" and not research(core, "M4"):
			return false
		if node != "Q01" and not recover(core):
			print("FAIL could not restore armies in ", node)
			return false
		if not launch_node(core, node):
			return false
		if node == "Q12" and keep_result:
			return true
		core.command("acknowledge_result")
		if node == "Q02":
			Rules.advance(core, 1)
			core.command("toggle_auto_produce")
			core.command("production_policy", {"target": 80})
		if node == "Q04":
			core.command("toggle_auto_orders")
	return true

static func launch_node(core: ConquestCore, node: String) -> bool:
	var prepared := Rules.prepare(core, node)
	if not prepared.ok:
		print("FAIL preparation ", node, " ", prepared)
		return false
	if node in ["Q06", "Q07"]:
		core.command("place_unit", {"slot": "BL", "unit_id": "engines"})
	var price: Dictionary = core.map.nodes[node].expedition_cost
	if not fund(core, price):
		print("FAIL funding ", node, " ", price, " ", core.economy.onhand)
		return false
	var result := Rules.fight(core, node, "campaign_" + node)
	print("PASS " if result.ok else "FAIL ", "campaign ", node, " ", result)
	return result.ok
