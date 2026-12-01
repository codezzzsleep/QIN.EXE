class_name ConquestMap
extends RefCounted
## Node graph: prerequisites, ownership, first-win rewards, region income.

var nodes: Dictionary = {}      ## id → node_def (from data)
var owned: Dictionary = {}      ## node_id → true
var first_wins: Dictionary = {} ## node_id → true
var integrated: Dictionary = {} ## node_id → {method, income_resource, income_amount}
var income_tick: int = 0
const INCOME_PERIOD_TICKS := 600  ## every 60 sim-seconds

func setup(node_defs: Dictionary) -> void:
	nodes = node_defs.duplicate(true)
	owned.clear()
	first_wins.clear()
	integrated.clear()
	income_tick = 0

func is_reachable(node_id: String) -> bool:
	var def: Dictionary = nodes.get(node_id, {})
	if def.is_empty():
		return false
	for prereq in def.get("prereqs", []):
		if not owned.has(prereq):
			return false
	return true

func can_integrate(node_id: String) -> bool:
	return owned.has(node_id) and not integrated.has(node_id)

## Record first win, apply unlock rewards.
## Returns the reward dictionary.
func record_win(node_id: String, economy: CampEconomy,
                army: ArmyRoster) -> Dictionary:
	var def: Dictionary = nodes.get(node_id, {})
	owned[node_id] = true
	var rewards: Dictionary = {}
	if first_wins.has(node_id):
		return rewards   ## already won, no duplicate reward
	first_wins[node_id] = true
	economy.add_unlock("first_win_" + node_id)
	economy.add_unlock("node_" + node_id)
	var reward: Dictionary = def.get("first_win_reward", {})
	var delivery_id: String = "firstwin_" + node_id
	economy.add(reward, delivery_id)
	rewards = reward.duplicate()
	## Trigger unlocks
	for unlock in def.get("unlock_on_win", []):
		economy.add_unlock(unlock)
		if unlock.begins_with("slot_"):
			## Formation slot unlock handled by ConquestCore
			pass
	return rewards

func integration_offer(node_id: String, method: String, discount: int) -> Dictionary:
	var direct := method == "direct"
	var cost := {"material": 20, "money": maxi(0, 20 - discount)} if direct else {"money": maxi(0, 10 - discount)}
	var income: Dictionary = nodes[node_id].region_income
	var amount := int(income.amount)
	return {"cost": cost, "resource": income.resource,
		"amount": amount if direct else maxi(1, roundi(amount * 2.0 / 3.0)),
		"setup_ticks": 200 if direct else 100}

func integrate(node_id: String, method: String, economy: CampEconomy, discount: int = 0) -> Dictionary:
	if not can_integrate(node_id) or not nodes[node_id].has("region_income"):
		return {"ok": false, "reason": "该地区未攻取、无法接入或已安排接入"}
	if method not in ["direct", "local"]:
		return {"ok": false, "reason": "请选择仓驿直辖或地方协作"}
	var offer := integration_offer(node_id, method, discount)
	if not economy.pay(offer.cost):
		return {"ok": false, "reason": "接入物资不足"}
	integrated[node_id] = {"method": method, "resource": offer.resource,
		"amount": offer.amount, "setup_ticks": offer.setup_ticks, "ticks_left": INCOME_PERIOD_TICKS,
		"route_open": true, "buffer": 0, "port_bonus": 0}
	return {"ok": true}

func connected(node_id: String) -> bool:
	var region: Dictionary = integrated.get(node_id, {})
	return not region.is_empty() and int(region.get("setup_ticks", 0)) <= 0 and bool(region.get("route_open", true))

func toggle_route(node_id: String) -> Dictionary:
	if not integrated.has(node_id):
		return {"ok": false, "reason": "先接入这块地区"}
	var region: Dictionary = integrated[node_id]
	region.route_open = not bool(region.get("route_open", true))
	return {"ok": true, "open": region.route_open}

static func income_amount(region: Dictionary, percent: int) -> int:
	var amount := int(region.amount) + int(region.get("port_bonus", 0))
	return maxi(1, roundi(amount * percent / 100.0))

func tick_income(economy: CampEconomy, logistics: Logistics, percent := 100) -> void:
	income_tick += 1
	for node_id in integrated:
		var region: Dictionary = integrated[node_id]
		if not bool(region.get("route_open", true)):
			continue
		if int(region.get("setup_ticks", 0)) > 0:
			region.setup_ticks -= 1
			continue
		logistics.regional_dispatch(node_id, region, economy, income_tick)
		if int(region.get("buffer", 0)) > 0:
			continue
		region.ticks_left -= 1
		if int(region.ticks_left) == 0:
			region.ticks_left = INCOME_PERIOD_TICKS
			var amount := income_amount(region, percent)
			if region.resource == "money":
				economy.add({"money": amount}, "income_%s_%d" % [node_id, income_tick])
			else:
				region.buffer = amount
				logistics.regional_dispatch(node_id, region, economy, income_tick)

func open_formation_slots() -> Array:
	var slots: Array = ["FL", "FC", "BC"]
	for node_id in first_wins:
		for slot in nodes[node_id].get("open_slots_after_win", []):
			if slot not in slots:
				slots.append(slot)
	return slots

## ── Persistence ────────────────────────────────────────────────────────────

func export_save() -> Dictionary:
	return {
		"owned": owned.duplicate(),
		"first_wins": first_wins.duplicate(),
		"integrated": integrated.duplicate(true),
		"income_tick": income_tick
	}

func restore(d: Dictionary) -> void:
	owned = d.get("owned", {}).duplicate()
	first_wins = d.get("first_wins", {}).duplicate()
	integrated = d.get("integrated", {}).duplicate(true)
	income_tick = int(d.get("income_tick", 0))
