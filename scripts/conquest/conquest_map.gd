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

## Integrate a node (simpler model: direct intake).
func integrate(node_id: String, _method: String = "direct") -> Dictionary:
	if not can_integrate(node_id):
		return {"ok": false, "reason": "节点未占领或已接入"}
	var def: Dictionary = nodes.get(node_id, {})
	var inc: Dictionary = def.get("region_income", {})
	integrated[node_id] = {
		"method": _method,
		"resource": inc.get("resource", "food"),
		"amount": int(inc.get("amount", 0)),
		"ticks_left": INCOME_PERIOD_TICKS
	}
	return {"ok": true}

## Called each tick. Returns income events.
func tick_income(economy: CampEconomy) -> Array:
	income_tick += 1
	var events: Array = []
	for nid in integrated:
		var info: Dictionary = integrated[nid]
		info.ticks_left -= 1
		if info.ticks_left <= 0:
			info.ticks_left = INCOME_PERIOD_TICKS
			if info.amount > 0:
				var did: String = "income_" + nid + "_" + str(income_tick)
				economy.add({info.resource: info.amount}, did)
				events.append({"node": nid, "resource": info.resource,
				               "amount": info.amount})
	return events

## Open slots from won nodes.
func open_formation_slots() -> Array:
	var slots: Array = ["FL", "FC", "BC"]  ## always open
	if first_wins.has("Q01"):
		slots.append("FR")
	if first_wins.has("Q03"):
		slots.append_array(["BL", "BR"])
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
