class_name BattleSim
extends RefCounted
## Deterministic auto-battle. Same initial state + commands → same result.
## 6-slot grid: FL FC FR / BL BC BR
## Slots index: front=rows 0, back=row 1; left=col 0, center=col 1, right=col 2

const SLOTS := ["FL", "FC", "FR", "BL", "BC", "BR"]
const FRONT := ["FL", "FC", "FR"]
const BACK  := ["BL", "BC", "BR"]
const COLS  := {"L": 0, "C": 1, "R": 2}

## Max battle ticks (1800 = 180 sim-seconds at 10 ticks/sec)
const MAX_TICKS := 1800
## Command point rules
const CP_MAX := 3
const CP_REGEN_TICKS := 150   ## 1 point per 15 sim-seconds
const ORDER_Q_TICKS := 80     ## 8 sim-seconds
const ORDER_E_TICKS := 50     ## 5 sim-seconds

var battle_id: String = ""
var tick: int = 0
var status: String = "idle"   ## idle | running | won | lost | retreated

var attacker: Array = []  ## [{id,slot,type,hp,max_hp,attack,attack_ticks,armor,cooldown,...}]
var defender: Array = []

var orders_enabled := true
var result_reason := ""
var cp: int = 2
var cp_cooldown: int = 0
var order_q: Dictionary = {}  ## {target_id, ticks_left}
var order_e: Dictionary = {}  ## {ticks_left}

var terrain: Array = []       ## [{slot, effect}]
var has_gate: bool = false
var gate_hp: int = 0
var gate_max_hp: int = 0
var escort: Dictionary = {}
var escort_raids: Dictionary = {}
var reinforcements: Array = []
var _unit_definitions: Dictionary = {}

var hero_modifiers: Dictionary = {}
var advisor_scheme: Dictionary = {}

var log: Array = []
var command_seq: int = 0

static func entry_stats(definition: Dictionary, readiness: int, modifiers: Dictionary, type: String) -> Dictionary:
	var multiplier := float(modifiers.get("unit_multiplier", 1.0))
	var health := floori(float(definition.get("hp", 500)) * multiplier * readiness / 100.0)
	var armor := int(definition.get("armor", 10))
	if type == "infantry":
		armor += int(modifiers.get("infantry_armor_bonus", 0))
	return {
		"hp": roundi(health * (1.0 + float(modifiers.get("entry_hp_pct", 0.0)))),
		"attack": float(definition.get("attack", 30)) * multiplier,
		"attack_ticks": int(definition.get("attack_ticks", 20)), "armor": armor
	}

static func combat_value(stats: Dictionary) -> int:
	if int(stats.get("hp", 0)) <= 0:
		return 0
	var health := float(stats.hp) * (1.0 + float(stats.get("armor", 0)) / 100.0)
	var attack_rate := float(stats.get("attack", 0)) * 10.0 / maxi(1, int(stats.get("attack_ticks", 20)))
	return roundi(health / 10.0 + attack_rate * 2)

## ── Setup ──────────────────────────────────────────────────────────────────

func begin(bid: String, player_formation: Dictionary, node_def: Dictionary,
           hero_def: Dictionary, advisor_scheme_def: Dictionary,
           unit_defs: Dictionary, army: ArmyRoster) -> void:
	battle_id = bid
	tick = 0
	status = "running"
	result_reason = ""
	orders_enabled = bool(node_def.get("enable_orders", true))
	cp = 2
	cp_cooldown = 0
	order_q = {}
	order_e = {}
	terrain = node_def.get("terrain", [])
	log = []
	command_seq = 0
	hero_modifiers = hero_def
	advisor_scheme = advisor_scheme_def
	_unit_definitions = unit_defs
	reinforcements = node_def.get("reinforcements", []).duplicate(true)
	reinforcements.sort_custom(func(a, b): return a.arrival_tick < b.arrival_tick if a.arrival_tick != b.arrival_tick else a.slot < b.slot)

	## Build attacker list from formation
	attacker = []
	for s in ArmyRoster.SLOTS:
		var uid: String = player_formation.get(s, "")
		if uid.is_empty():
			continue
		var u := army.get_unit(uid)
		if u.is_empty():
			continue
		var def: Dictionary = unit_defs.get(u.type, {})
		var stats := entry_stats(def, int(u.get("readiness", 100)), hero_modifiers, u.type)
		attacker.append({
			"id": uid, "slot": s, "type": u.type,
			"hp": stats.hp, "max_hp": stats.hp, "attack": stats.attack,
			"attack_ticks": stats.attack_ticks, "armor": stats.armor,
			"cooldown": 0, "module": str(u.get("module", "")),
			"ready_at": ceili(_approach_ticks(u.type, s) / (1.0 + float(hero_modifiers.get("cavalry_speed_bonus", 0.0)))) if u.type == "cavalry" else _approach_ticks(u.type, s),
			"type_bonus": def.get("type_bonus", {}),
			"special": def.get("special", ""),
			"gate_bonus": float(def.get("gate_bonus", 0.5)) * (1.0 + (float(hero_modifiers.get("siege_gate_bonus", 0.0)) if u.type == "siege" else 0.0)),
			"vs_normal": float(def.get("vs_normal", 1.0)),
			"side": "attacker"
		})

	## Build defender list from node definition
	defender = []
	for enemy_def in node_def.get("enemy", []):
		_add_defender(enemy_def)
	if advisor_scheme.get("effect") == "enemy_armor_debuff" and not defender.is_empty():
		defender[0]["armor_debuff"] = int(advisor_scheme.get("value", -10))

	## Gate setup
	has_gate = bool(node_def.get("has_gate", false))
	gate_hp = int(node_def.get("gate_hp", 1200)) if has_gate else 0
	gate_max_hp = gate_hp
	escort = {}
	escort_raids = node_def.get("escort_raid_ticks", {}).duplicate()
	if node_def.get("has_escort_target", false):
		var hp := int(node_def.get("escort_hp", 800))
		escort = {"id": "escort", "hp": hp, "max_hp": hp, "type": "escort",
			"side": "attacker", "slot": "escort", "armor": 0, "arrived": false, "progress": 0}

func _add_defender(definition: Dictionary) -> void:
	var type: String = definition.type
	var def: Dictionary = _unit_definitions.get(type, {})
	defender.append({"id": "e_" + str(definition.slot), "slot": definition.slot, "type": type,
		"hp": int(definition.hp), "max_hp": int(definition.hp),
		"attack": int(definition.attack), "attack_ticks": int(definition.attack_ticks),
		"armor": int(definition.armor), "cooldown": 0, "side": "defender",
		"ready_at": tick + _approach_ticks(type, definition.slot),
		"type_bonus": def.get("type_bonus", {}), "gate_bonus": float(def.get("gate_bonus", 0.5)),
		"vs_normal": float(def.get("vs_normal", 1.0)), "module": ""})

func _approach_ticks(type: String, slot: String) -> int:
	var front_time: int = {"archer": 0, "cavalry": 12, "infantry": 20, "siege": 25}.get(type, 20)
	return front_time * (2 if slot in BACK else 1)

## ── Commands ───────────────────────────────────────────────────────────────

## Issue order Q (focus fire) or E (hold). Returns ok/fail.
func issue_order(order: String, target_id: String = "") -> Dictionary:
	if status != "running":
		return {"ok": false, "reason": "战斗未进行"}
	if not orders_enabled:
		return {"ok": false, "reason": "前哨战后开放军令"}
	if cp < 1:
		return {"ok": false, "reason": "指挥点不足"}
	if order == "Q":
		if target_id.is_empty():
			return {"ok": false, "reason": "集火需指定目标"}
		if not can_focus(target_id):
			return {"ok": false, "reason": "没有部队能攻击此目标"}
		## Duplicate target → reject, don't cost point
		if order_q.get("target_id", "") == target_id:
			return {"ok": false, "reason": "已经在集火该目标"}
		cp -= 1
		order_q = {"target_id": target_id, "ticks_left": ORDER_Q_TICKS}
		command_seq += 1
		return {"ok": true}
	elif order == "E":
		if not order_e.is_empty():
			return {"ok": false, "reason": "坚守已生效，不叠加"}
		cp -= 1
		order_e = {"ticks_left": ORDER_E_TICKS + int(hero_modifiers.get("hold_bonus_ticks", 0))}
		command_seq += 1
		return {"ok": true}
	return {"ok": false, "reason": "未知命令"}

func retreat() -> void:
	status = "retreated"

## ── Main tick ──────────────────────────────────────────────────────────────

## Advance one sim tick. Returns event list (for animation/HUD).
func advance_tick() -> Array:
	if status != "running":
		return []
	tick += 1
	var events: Array = []
	while not reinforcements.is_empty() and int(reinforcements[0].arrival_tick) <= tick:
		var wave: Dictionary = reinforcements.pop_front()
		_add_defender(wave)
		events.append({"type": "reinforce", "id": defender[-1].id})

	## 1. Tick orders
	_tick_orders(events)

	## 2. CP regeneration
	cp_cooldown += 1
	if cp_cooldown >= CP_REGEN_TICKS:
		cp_cooldown = 0
		if cp < CP_MAX:
			cp += 1

	## 3. Collect attack intentions (simultaneous)
	var attacks: Array = []
	for u in attacker:
		if u.hp <= 0 or tick < int(u.get("ready_at", 0)): continue
		if _ready_to_fire(u):
			var tgt := _pick_target(u, defender, attacker)
			if not tgt.is_empty():
				attacks.append({"attacker": u, "target": tgt})

	for u in defender:
		if u.hp <= 0 or tick < int(u.get("ready_at", 0)): continue
		if _ready_to_fire(u):
			var tgt := _pick_target(u, attacker, defender)
			if not tgt.is_empty():
				attacks.append({"attacker": u, "target": tgt})

	## Commit damage only after all attacks and splash targets have been chosen.
	var damage_events: Array = []
	for swing in attacks:
		var strike: Dictionary = swing.attacker
		var target: Dictionary = swing.target
		var scale := 0.8 if strike.get("module") == "M5" else 1.0
		damage_events.append({"attacker": strike, "target": target, "damage": _calc_damage(strike, target, scale)})
		if strike.get("module") == "M6":
			for neighbour in defender:
				if neighbour.hp <= 0 or neighbour.id == target.id:
					continue
				var adjacent: bool = neighbour.slot == "FC" if target.id == "gate" else (
					neighbour.slot.left(1) == target.slot.left(1) and
					absi(COLS[neighbour.slot.right(1)] - COLS[target.slot.right(1)]) == 1)
				if adjacent:
					damage_events.append({"attacker": strike, "target": neighbour,
						"damage": _calc_damage(strike, neighbour, 0.35)})
	for swing in damage_events:
		var damage := int(swing.damage)
		if swing.target.id == "gate":
			gate_hp = maxi(0, gate_hp - damage)
		else:
			swing.target.hp = maxi(0, int(swing.target.hp) - damage)
		events.append({"type": "attack", "from": swing.attacker.id,
			"to": swing.target.id, "damage": damage})

	if not escort.is_empty() and not escort.arrived and int(escort.hp) > 0:
		escort.progress = mini(400, tick)
		escort.arrived = tick >= 400
	if not order_q.is_empty() and order_q.target_id != "gate" and not _unit_alive(order_q.target_id, "defender"):
		order_q.clear()

	## 5. Win/lose conditions
	var atk_alive := attacker.any(func(u): return u.hp > 0)
	var def_alive := defender.any(func(u): return u.hp > 0)
	var gate_ok := not has_gate or gate_hp <= 0

	var escort_ok := escort.is_empty() or bool(escort.arrived)
	if not atk_alive or (not escort.is_empty() and int(escort.hp) <= 0):
		status = "lost"
		result_reason = "全军覆没" if not atk_alive else "补给车队被截断"
		events.append({"type": "result", "status": "lost", "reason": result_reason})
	elif not def_alive and gate_ok and escort_ok and reinforcements.is_empty():
		status = "won"
		events.append({"type": "result", "status": "won"})
	elif tick >= MAX_TICKS:
		status = "lost"
		result_reason = "超过180秒，目标仍未完成"
		events.append({"type": "result", "status": "lost", "reason": result_reason})

	return events

func _ready_to_fire(unit: Dictionary) -> bool:
	unit.cooldown += 1
	if unit.get("module") != "M5":
		if int(unit.cooldown) < int(unit.attack_ticks):
			return false
		unit.cooldown = 0
		return true
	if int(unit.get("burst_left", 0)) > 0 and tick >= int(unit.burst_due):
		unit.burst_left -= 1
		unit.burst_due += 2
		return true
	if int(unit.cooldown) < 60:
		return false
	unit.cooldown = 0
	unit.burst_left = 2
	unit.burst_due = tick + 2
	return true

## ── Targeting ──────────────────────────────────────────────────────────────

func _pick_target(unit: Dictionary, enemies: Array, _allies: Array) -> Dictionary:
	var col: String = unit.slot.right(1)   ## L, C, or R
	var is_front: bool = unit.slot.left(1) == "F"
	if unit.side == "defender" and not escort.is_empty() and not escort.arrived and int(escort.hp) > 0:
		if escort_raids.has(unit.slot) and tick >= int(escort_raids[unit.slot]):
			if not enemies.any(func(enemy): return enemy.hp > 0 and enemy.slot == "F" + col):
				return escort

	## Siege: gate first
	if unit.side == "attacker" and has_gate and gate_hp > 0 and (
		unit.type == "siege" or not enemies.any(func(enemy): return enemy.hp > 0)):
		return {"id": "gate", "type": "gate", "hp": gate_hp,
		        "armor": 0, "slot": "gate", "side": "gate"}

	## Collect alive enemies
	var alive: Array = enemies.filter(func(u): return u.hp > 0)
	if alive.is_empty():
		return {}

	## Focus fire override (Q order)
	if unit.side == "attacker" and not order_q.is_empty():
		var focus_id: String = order_q.get("target_id", "")
		for e in alive:
			if e.id == focus_id and _in_reach(unit, e, alive):
				return e

	var enemy_front := alive.any(func(enemy): return enemy.slot == "F" + col)
	if unit.type == "cavalry" and not enemy_front and not _terrain_at(unit.slot, "forest"):
		for enemy in alive:
			if enemy.slot == "B" + col:
				return enemy

	## Normal priority: same column front → nearest front → nearest back
	var priority := _sort_targets(alive, col, is_front)
	if priority.size() > 0:
		return priority[0]
	return {}

func _sort_targets(alive: Array, col: String, _is_front: bool) -> Array:
	## Priority: front rank same col > front rank > back rank
	## Tiebreak: column distance, then stable id
	var copy := alive.duplicate()
	copy.sort_custom(func(a, b):
		var a_front: bool = a.slot.left(1) == "F"
		var b_front: bool = b.slot.left(1) == "F"
		var a_col: String = a.slot.right(1)
		var b_col: String = b.slot.right(1)
		var a_dist: int = absi(COLS.get(a_col, 1) - COLS.get(col, 1))
		var b_dist: int = absi(COLS.get(b_col, 1) - COLS.get(col, 1))
		if a_front != b_front: return a_front  ## front before back
		if a_dist != b_dist: return a_dist < b_dist
		return a.id < b.id
	)
	return copy

## ── Damage ─────────────────────────────────────────────────────────────────

func _calc_damage(attacker_u: Dictionary, target: Dictionary, scale: float = 1.0) -> int:
	var base := float(attacker_u.attack) * scale
	if attacker_u.side == "attacker" and order_q.get("target_id", "") == target.id:
		if attacker_u.type == "cavalry":
			base *= 1.0 + float(hero_modifiers.get("focus_cavalry_bonus", 0.0))
		if attacker_u.type == "siege" and target.type == "gate":
			base *= 1.0 + float(hero_modifiers.get("focus_siege_bonus", 0.0))
	## Type bonus
	var type_b: float = float(attacker_u.get("type_bonus", {})
		.get(target.get("type", ""), 1.0))
	if type_b == 0.0: type_b = 1.0

	## Gate bonus / penalty
	if target.get("type") == "gate" or target.get("id") == "gate":
		type_b = attacker_u.get("gate_bonus", 0.5)

	## vs_normal for siege against regular units
	if attacker_u.type == "siege" and target.get("type") != "gate":
		type_b *= attacker_u.get("vs_normal", 0.5)

	## Terrain modifiers
	var terrain_mult := 1.0
	if attacker_u.type == "cavalry" and _terrain_at(attacker_u.slot, "forest"):
		terrain_mult = 0.8
	elif attacker_u.type == "archer" and _terrain_at(attacker_u.slot, "high_ground"):
		terrain_mult = 1.1

	## Order E: hold reduces damage received by 0.75
	var defend_mult: float = 1.0
	if not order_e.is_empty() and target.side == "attacker":
		defend_mult = 0.75

	var armor: int = int(target.get("armor", 0))
	if tick <= 200:
		armor = maxi(0, armor + int(target.get("armor_debuff", 0)))
	if tick < 100 and target.type == "infantry" and _terrain_at(target.slot, "ford"):
		armor = maxi(0, armor - 10)
	# A bow company in the front rank loses its light protection under close attack.
	if target.type == "archer" and target.slot in FRONT and attacker_u.type in ["infantry", "cavalry"]:
		armor = maxi(0, armor - 10)
	if not order_e.is_empty() and target.side == "attacker":
		if target.type == "infantry":
			armor += int(hero_modifiers.get("hold_infantry_armor", 0))
		if target.type == "cavalry":
			armor += int(hero_modifiers.get("hold_cavalry_armor", 0))
	var dmg: float = base * type_b * terrain_mult * defend_mult * 100.0 / (100.0 + armor)
	return maxi(1, int(floorf(dmg)))

## ── Helpers ────────────────────────────────────────────────────────────────

func _unit_alive(uid: String, side: String) -> bool:
	var arr := attacker if side == "attacker" else defender
	for u in arr:
		if u.id == uid and u.hp > 0:
			return true
	return false

func _terrain_at(slot: String, effect: String) -> bool:
	return terrain.any(func(item): return item.slot == slot and item.effect == effect)

func _in_reach(unit: Dictionary, target: Dictionary, opponents: Array) -> bool:
	if target.slot in FRONT or not opponents.any(func(enemy): return enemy.hp > 0 and enemy.slot in FRONT):
		return true
	return unit.type == "cavalry" and not _terrain_at(unit.slot, "forest") and unit.slot.right(1) == target.slot.right(1) and not opponents.any(
		func(enemy): return enemy.hp > 0 and enemy.slot == "F" + target.slot.right(1))

func can_focus(target_id: String) -> bool:
	if target_id == "gate":
		return gate_hp > 0 and attacker.any(func(unit): return unit.hp > 0 and tick >= int(unit.get("ready_at", 0)) and unit.type == "siege")
	for unit in attacker:
		if unit.hp <= 0 or tick < int(unit.get("ready_at", 0)):
			continue
		for target in defender:
			if target.id == target_id and target.hp > 0 and _in_reach(unit, target, defender):
				return true
	return false

func _tick_orders(events: Array) -> void:
	if not order_q.is_empty():
		order_q.ticks_left -= 1
		if order_q.ticks_left <= 0 or (order_q.target_id != "gate" and not _unit_alive(order_q.target_id, "defender")) or (order_q.target_id == "gate" and gate_hp <= 0):
			order_q = {}
	if not order_e.is_empty():
		order_e.ticks_left -= 1
		if order_e.ticks_left <= 0:
			order_e = {}
			events.append({"type": "order_expired", "order": "E"})

## Loss ratio per unit (for readiness deduction after battle).
func loss_ratios() -> Array:
	var result: Array = []
	for u in attacker:
		result.append({
			"unit_id": u.id,
			"loss_ratio": clampf(
				1.0 - float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0
			)
		})
	return result

## ── State snapshot for UI ──────────────────────────────────────────────────

func snapshot() -> Dictionary:
	return {
		"battle_id": battle_id, "tick": tick, "status": status,
		"cp": cp, "cp_max": CP_MAX, "orders_enabled": orders_enabled,
		"order_q": order_q.duplicate(),
		"order_e": order_e.duplicate(),
		"attacker": attacker.map(func(u): return u.duplicate()),
		"defender": defender.map(func(u): return u.duplicate()),
		"has_gate": has_gate,
		"gate_hp": gate_hp, "gate_max_hp": gate_max_hp, "escort": escort.duplicate(), "reinforcements_left": reinforcements.size()
	}

## ── Persistence ────────────────────────────────────────────────────────────

func export_save() -> Dictionary:
	return {
		"battle_id": battle_id, "tick": tick, "status": status,
		"cp": cp, "cp_cooldown": cp_cooldown, "orders_enabled": orders_enabled,
		"result_reason": result_reason,
		"order_q": order_q.duplicate(),
		"order_e": order_e.duplicate(),
		"attacker": attacker.duplicate(true),
		"defender": defender.duplicate(true),
		"has_gate": has_gate,
		"gate_hp": gate_hp, "gate_max_hp": gate_max_hp,
		"terrain": terrain.duplicate(true),
		"hero_modifiers": hero_modifiers.duplicate(),
		"command_seq": command_seq
	}

func restore_save(d: Dictionary) -> void:
	battle_id = d.get("battle_id", "")
	tick = int(d.get("tick", 0))
	status = d.get("status", "idle")
	orders_enabled = bool(d.get("orders_enabled", true))
	result_reason = d.get("result_reason", "")
	cp = int(d.get("cp", 2))
	cp_cooldown = int(d.get("cp_cooldown", 0))
	order_q = d.get("order_q", {}).duplicate()
	order_e = d.get("order_e", {}).duplicate()
	attacker = d.get("attacker", []).duplicate(true)
	defender = d.get("defender", []).duplicate(true)
	has_gate = bool(d.get("has_gate", false))
	gate_hp = int(d.get("gate_hp", 0))
	gate_max_hp = int(d.get("gate_max_hp", 0))
	terrain = d.get("terrain", []).duplicate(true)
	escort = d.get("escort", {}).duplicate()
	escort_raids = d.get("escort_raids", {}).duplicate()
	reinforcements = d.get("reinforcements", []).duplicate(true)
	_unit_definitions = d.get("unit_defs", {}).duplicate(true)
	hero_modifiers = d.get("hero_modifiers", {}).duplicate()
	command_seq = int(d.get("command_seq", 0))
