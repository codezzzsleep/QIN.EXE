class_name ArmyRoster
extends RefCounted
## Unit roster, 6-slot formation, hero/advisor, readiness.

const SLOTS := ["FL", "FC", "FR", "BL", "BC", "BR"]
const MAX_UNITS := 12

var units: Array = []          ## [{id, type, readiness}]
var formation: Dictionary = {} ## slot → unit_id or ""
var hero_slot: String = ""     ## hero id
var advisor_slot: String = ""  ## advisor id
var barracks_busy: bool = false ## action slot in use

var _unit_defs: Dictionary = {}
var _hero_defs: Dictionary = {}
var _advisor_defs: Dictionary = {}

func setup(initial: Dictionary, unit_defs: Dictionary,
           hero_defs: Dictionary, advisor_defs: Dictionary) -> void:
	_unit_defs = unit_defs
	_hero_defs = hero_defs
	_advisor_defs = advisor_defs
	barracks_busy = false
	units = initial.get("units", []).duplicate(true)
	formation = initial.get("formation", {}).duplicate()
	for s in SLOTS:
		if not formation.get(s) is String:
			formation[s] = ""
	hero_slot = initial["hero_slot"] if initial.get("hero_slot") is String else ""
	advisor_slot = initial["advisor_slot"] if initial.get("advisor_slot") is String else ""

func get_unit(uid: String) -> Dictionary:
	for u in units:
		if u.id == uid:
			return u
	return {}

## Place a unit into a formation slot.
func place_unit(unit_id: String, slot: String, open_slots: Array) -> Dictionary:
	if slot not in SLOTS:
		return {"ok": false, "reason": "无效格位"}
	if slot not in open_slots:
		return {"ok": false, "reason": "格位尚未开放"}
	var u := get_unit(unit_id)
	if u.is_empty():
		return {"ok": false, "reason": "部队不存在"}
	if not is_free(unit_id):
		return {"ok": false, "reason": "部队正在副军任职"}
	if int(u.get("readiness", 0)) < 60:
		return {"ok": false, "reason": "整备度不足60，无法出征"}
	## If slot already occupied, swap
	var old_occupant: String = formation.get(slot, "")
	var current_slot := _slot_of(unit_id)
	if not current_slot.is_empty():
		formation[current_slot] = old_occupant
	formation[slot] = unit_id
	return {"ok": true}

func _slot_of(uid: String) -> String:
	for s in SLOTS:
		if formation.get(s, "") == uid:
			return s
	return ""

func clear_slot(slot: String) -> void:
	if slot in SLOTS:
		formation[slot] = ""

func units_in_formation() -> Array:
	var result: Array = []
	for s in SLOTS:
		var uid: String = formation.get(s, "")
		if uid != "":
			var u := get_unit(uid)
			if not u.is_empty():
				result.append(u.duplicate())
	return result

func can_deploy(min_units: int) -> Dictionary:
	var ready := units_in_formation()
	if ready.size() < min_units:
		return {"ok": false, "reason": "编队部队不足%d支" % min_units}
	for u in ready:
		if not is_free(u.id) or int(u.get("readiness", 0)) < 60:
			return {"ok": false, "reason": "部队整备度不足60"}
	return {"ok": true}

## ── Training ───────────────────────────────────────────────────────────────

func can_train(utype: String, economy: CampEconomy) -> Dictionary:
	if units.size() >= MAX_UNITS:
		return {"ok": false, "reason": "部队总数已达上限12"}
	if barracks_busy:
		return {"ok": false, "reason": "军营正在作业"}
	var def: Dictionary = _unit_defs.get(utype, {})
	if def.is_empty():
		return {"ok": false, "reason": "未知兵种"}
	var unlock: String = def.get("unlock", "start")
	if unlock != "start" and not economy.has_unlock(unlock):
		return {"ok": false, "reason": "兵种尚未解锁"}
	var cost: Dictionary = def.get("train_cost", {})
	for res in cost:
		if economy.available(res) < int(cost[res]):
			return {"ok": false, "reason": "资源不足：" + res}
	return {"ok": true}

## Actually deducts cost and starts training (barracks_busy → true).
## Returns the new unit id. Caller ticks down train job externally.
func start_train(utype: String, economy: CampEconomy, uid: String) -> Dictionary:
	var check := can_train(utype, economy)
	if not check.ok:
		return check
	var def: Dictionary = _unit_defs[utype]
	economy.commit(def.get("train_cost", {}))
	barracks_busy = true
	return {"ok": true, "unit_id": uid, "type": utype,
	        "train_ticks": int(def.get("train_ticks", 50))}

## Called when training completes.
func finish_train(uid: String, utype: String) -> void:
	units.append({"id": uid, "type": utype, "readiness": 100})
	barracks_busy = false

func refit_unit(id: String, type: String) -> void:
	var unit := get_unit(id)
	if not unit.is_empty():
		unit.type = type
		unit.erase("module")

func is_free(id: String) -> bool:
	var unit := get_unit(id)
	return not unit.is_empty() and not unit.has("detachment")

func lock_detachment(ids: Array, task: String) -> void:
	for id in ids:
		get_unit(id)["detachment"] = task

func release_detachment(ids: Array) -> void:
	for id in ids:
		var unit := get_unit(id)
		unit.erase("detachment")
		unit.readiness = maxi(20, int(unit.readiness) - 10)

func equip_module(id: String, module: String) -> void:
	get_unit(id)["module"] = module

## ── Readiness recovery ─────────────────────────────────────────────────────

## Apply battle losses to readiness.
func apply_battle_losses(results: Array, is_win: bool) -> void:
	for entry in results:
		var u := get_unit(entry.get("unit_id", ""))
		if u.is_empty():
			continue
		var loss_ratio: float = float(entry.get("loss_ratio", 0.0))
		var max_loss: int = 40 if not is_win else 30
		var readiness_loss: int = mini(max_loss, ceili(loss_ratio * max_loss))
		u.readiness = maxi(0 if is_win else 20, int(u.readiness) - readiness_loss)

func restore_free(unit_id: String, target: int) -> void:
	var unit := get_unit(unit_id)
	if not unit.is_empty():
		unit.readiness = clampi(target, int(unit.readiness), 100)

## Restore readiness for a unit. Returns cost.
func readiness_cost(uid: String, target: int = 100) -> Dictionary:
	var u := get_unit(uid)
	if u.is_empty():
		return {}
	var current: int = int(u.get("readiness", 0))
	var diff: int = clampi(target - current, 0, 100)
	if diff == 0:
		return {"food": 0, "supplies": 0}
	var g: int = ceili(float(diff) / 10.0)
	return {"food": 2 * g, "supplies": g}

func restore_readiness(uid: String, economy: CampEconomy,
                       target: int = 100) -> Dictionary:
	var cost := readiness_cost(uid, target)
	if cost.is_empty():
		return {"ok": false, "reason": "部队不存在"}
	for res in cost:
		if economy.available(res) < cost[res]:
			return {"ok": false, "reason": "恢复资源不足"}
	economy.commit(cost)
	var u := get_unit(uid)
	u.readiness = clampi(target, int(u.readiness), 100)
	return {"ok": true}

## ── Hero/Advisor ───────────────────────────────────────────────────────────

func assign_hero(hero_id: String, unlocks: Dictionary) -> Dictionary:
	if not hero_id.is_empty() and not unlocks.has(_hero_defs.get(hero_id, {}).get("unlock", "")):
		return {"ok": false, "reason": "武将尚未开放"}
	hero_slot = hero_id
	return {"ok": true}

func assign_advisor(advisor_id: String, unlocks: Dictionary) -> Dictionary:
	if not advisor_id.is_empty() and not unlocks.has(_advisor_defs.get(advisor_id, {}).get("unlock", "")):
		return {"ok": false, "reason": "谋士尚未开放"}
	advisor_slot = advisor_id
	return {"ok": true}

## ── Persistence ────────────────────────────────────────────────────────────

func export_save() -> Dictionary:
	return {
		"units": units.duplicate(true),
		"formation": formation.duplicate(),
		"hero_slot": hero_slot,
		"advisor_slot": advisor_slot,
		"barracks_busy": barracks_busy
	}

func restore(d: Dictionary) -> void:
	units = d.get("units", []).duplicate(true)
	formation = d.get("formation", {}).duplicate()
	for s in SLOTS:
		if not formation.get(s) is String:
			formation[s] = ""
	hero_slot = d.get("hero_slot", "")
	advisor_slot = d.get("advisor_slot", "")
	barracks_busy = bool(d.get("barracks_busy", false))
