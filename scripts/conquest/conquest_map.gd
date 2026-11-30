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

func integrate(node_id: String, method: String, economy: CampEconomy) -> Dictionary:
	if not can_integrate(node_id) or not nodes[node_id].has("region_income"):
		return {"ok": false, "reason": "该地区未攻取、无法接入或已安排接入"}
	if method not in ["direct", "local"]:
		return {"ok": false, "reason": "请选择仓驿直辖或地方协作"}
	var direct := method == "direct"
	var cost := {"material": 20, "money": 20} if direct else {"money": 10}
	if not economy.pay(cost):
		return {"ok": false, "reason": "接入物资不足"}
	var income: Dictionary = nodes[node_id].region_income
	var amount := int(income.amount)
	integrated[node_id] = {"method": method, "resource": income.resource,
		"amount": amount if direct else maxi(1, roundi(amount * 2.0 / 3.0)),
		"setup_ticks": 200 if direct else 100, "ticks_left": INCOME_PERIOD_TICKS}
	return {"ok": true}

func tick_income(economy: CampEconomy) -> Array:
	income_tick += 1
	var events: Array = []
	for node_id in integrated:
		var region: Dictionary = integrated[node_id]
		if int(region.get("setup_ticks", 0)) > 0:
			region.setup_ticks -= 1
			continue
		region.ticks_left -= 1
		if int(region.ticks_left) == 0:
			region.ticks_left = INCOME_PERIOD_TICKS
			var id := "income_%s_%d" % [node_id, income_tick]
			economy.add({region.resource: region.amount}, id)
			events.append({"node": node_id, "resource": region.resource, "amount": region.amount})
	return events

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
