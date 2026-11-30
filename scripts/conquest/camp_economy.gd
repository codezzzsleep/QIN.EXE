class_name CampEconomy
extends RefCounted
## Single ledger for all resources. All transactions go through reserve/commit.
## available = onhand - reserved. Only available can be spent.

const RESOURCES := ["food", "material", "money", "supplies"]
const SLOT_NAMES := ["FL", "FC", "FR", "BL", "BC", "BR"]

var onhand: Dictionary = {}
var reserved: Dictionary = {}
var pending_delivery: Array = []   ## [{id, resource, amount}] - no expiry

var facilities: Array = []         ## see _facility_template()
var worker_total: int = 6
var construction_job: Dictionary = {}  ## {facility_id, ticks_left, total_ticks}

var _defs: Dictionary = {}
var _unlocks: Dictionary = {}      ## set of unlock keys

## Called once after data load.
func setup(initial: Dictionary, defs: Dictionary) -> void:
	_defs = defs
	for r in RESOURCES:
		onhand[r] = int(initial.get(r, 0))
		reserved[r] = 0
	worker_total = int(initial.get("worker_total", 6))
	facilities = []
	for f in initial.get("facilities", []):
		facilities.append(f.duplicate(true))
	pending_delivery = []

## ── Ledger helpers ─────────────────────────────────────────────────────────

func available(res: String) -> int:
	return onhand.get(res, 0) - reserved.get(res, 0)

func available_all() -> Dictionary:
	var r: Dictionary = {}
	for res in RESOURCES:
		r[res] = available(res)
	return r

func warehouse_cap() -> Dictionary:
	for f in facilities:
		if f.type == "warehouse":
			var lvl := int(f.level) - 1
			var storage: Array = _defs.get("warehouse", {}).get("storage", [{}])
			return storage[clampi(lvl, 0, storage.size() - 1)].duplicate(true)
	return {"food": 300, "material": 200, "supplies": 200}

func warehouse_used() -> Dictionary:
	var r: Dictionary = {}
	for res in RESOURCES:
		r[res] = onhand.get(res, 0)
	return r

## Reserve amounts atomically. Returns false (and changes nothing) if insufficient.
func reserve(amounts: Dictionary) -> bool:
	for res in amounts:
		if available(res) < int(amounts[res]):
			return false
	for res in amounts:
		reserved[res] = reserved.get(res, 0) + int(amounts[res])
	return true

## Commit a reservation: deduct onhand and release reservation.
func commit(amounts: Dictionary) -> void:
	for res in amounts:
		onhand[res] = onhand.get(res, 0) - int(amounts[res])
		reserved[res] = max(0, reserved.get(res, 0) - int(amounts[res]))

## Add to onhand (capped by warehouse; overflow goes to pending_delivery).
func add(amounts: Dictionary, delivery_id: String = "") -> void:
	var cap := warehouse_cap()
	for res in amounts:
		if res == "money":          ## money has no cap
			onhand[res] = onhand.get(res, 0) + int(amounts[res])
			continue
		var space: int = int(cap.get(res, 999999)) - int(onhand.get(res, 0))
		var fits := mini(int(amounts[res]), maxi(0, space))
		var overflow := int(amounts[res]) - fits
		onhand[res] = onhand.get(res, 0) + fits
		if overflow > 0 and not delivery_id.is_empty():
			pending_delivery.append({
				"id": delivery_id + "_" + res,
				"resource": res, "amount": overflow
			})

## Drain pending_delivery into warehouse as space appears.
func flush_pending() -> void:
	var i := 0
	while i < pending_delivery.size():
		var item: Dictionary = pending_delivery[i]
		var cap := warehouse_cap()
		var space: int = int(cap.get(item.resource, 0)) - int(onhand.get(item.resource, 0))
		if space > 0:
			var take := mini(item.amount, space)
			onhand[item.resource] = onhand.get(item.resource, 0) + take
			item.amount -= take
			if item.amount <= 0:
				pending_delivery.remove_at(i)
				continue
		i += 1

## ── Workers ────────────────────────────────────────────────────────────────

func workers_assigned() -> int:
	var n := 0
	for f in facilities:
		n += int(f.get("workers", 0))
	if not construction_job.is_empty():
		n += 1
	return n

func workers_free() -> int:
	return worker_total - workers_assigned()

## ── Facilities ─────────────────────────────────────────────────────────────

func get_facility(fid: String) -> Dictionary:
	for f in facilities:
		if f.id == fid:
			return f
	return {}

func can_build(ftype: String) -> Dictionary:
	var def: Dictionary = _defs.get(ftype, {})
	if def.is_empty():
		return {"ok": false, "reason": "未知建筑类型"}
	var unlock: String = def.get("unlock_after", "")
	if not unlock.is_empty() and not _unlocks.has(unlock):
		return {"ok": false, "reason": "尚未解锁"}
	if not construction_job.is_empty():
		return {"ok": false, "reason": "施工队正在施工"}
	if workers_free() < 1:
		return {"ok": false, "reason": "无空闲工组"}
	var costs: Array = def.get("build_cost", [])
	if costs.size() > 0:
		var cost: Dictionary = costs[0]
		for res in cost:
			if available(res) < int(cost[res]):
				return {"ok": false, "reason": "资源不足：" + res}
	return {"ok": true}

func start_build(ftype: String, fid: String) -> Dictionary:
	var check := can_build(ftype)
	if not check.ok:
		return check
	var def: Dictionary = _defs[ftype]
	var costs: Array = def.get("build_cost", [])
	if costs.size() > 0:
		commit(costs[0])
	var ticks: int = int(def.get("build_ticks", [100])[0])
	construction_job = {
		"facility_id": fid, "type": ftype, "level": 1,
		"ticks_left": ticks, "total_ticks": ticks
	}
	return {"ok": true}

## Called each tick when construction_job is active.
func tick_construction() -> Dictionary:
	if construction_job.is_empty():
		return {}
	construction_job.ticks_left -= 1
	if construction_job.ticks_left <= 0:
		var finished := construction_job.duplicate(true)
		facilities.append({
			"id": finished.facility_id, "type": finished.type,
			"level": 1, "workers": 0,
			"local_buffer": 0, "local_cap": 60, "job_ticks": 0,
			"output_reserved": 0
		})
		construction_job = {}
		return {"finished": true, "facility": finished}
	return {"finished": false}

## Assign/remove a worker from a facility.
func set_workers(fid: String, count: int) -> Dictionary:
	var f := get_facility(fid)
	if f.is_empty():
		return {"ok": false, "reason": "建筑不存在"}
	var def: Dictionary = _defs.get(f.type, {})
	var slots: Array = def.get("worker_slots", [])
	if slots.is_empty():
		return {"ok": false, "reason": "该建筑无生产岗位"}
	var lvl := int(f.level) - 1
	var max_workers: int = slots[clampi(lvl, 0, slots.size() - 1)]
	var clamped := clampi(count, 0, max_workers)
	var delta := clamped - int(f.get("workers", 0))
	if delta > 0 and workers_free() < delta:
		return {"ok": false, "reason": "工组不足"}
	f.workers = clamped
	if clamped == 0:
		f.job_ticks = 0
	return {"ok": true}

## ── Production tick ────────────────────────────────────────────────────────
## Called each sim tick for every producing facility.

func tick_production(fid: String) -> Dictionary:
	var f := get_facility(fid)
	if f.is_empty() or int(f.get("workers", 0)) == 0:
		return {}
	var def: Dictionary = _defs.get(f.type, {})
	var out_ticks: int = int(def.get("output_ticks", 200))
	f.job_ticks = int(f.get("job_ticks", 0)) + 1

	## Check if output period complete
	if f.job_ticks < out_ticks:
		return {}

	f.job_ticks = 0

	## Deduct recipe input (workshop)
	var recipe: Dictionary = def.get("recipe", {})
	if not recipe.is_empty():
		var inp: Dictionary = recipe.input
		if not reserve(inp):
			return {"blocked": "input_shortage"}
		commit(inp)

	## Compute output
	var out_def: Dictionary = def.get("output", recipe.get("output", {}))
	if out_def.is_empty():
		return {}
	var lvl := int(f.level) - 1
	var amounts_arr: Array = out_def.get("amounts", [0])
	var amount: int = amounts_arr[clampi(lvl, 0, amounts_arr.size() - 1)]
	amount *= int(f.get("workers", 1))
	var res: String = out_def.get("resource", "food")

	## Add to local buffer
	var local_cap: int = int(def.get("local_cap", f.get("local_cap", 60)))
	var space := local_cap - int(f.get("local_buffer", 0))
	var store := mini(amount, space)
	f.local_buffer = int(f.get("local_buffer", 0)) + store
	return {"produced": store, "resource": res, "facility": fid,
	        "blocked": "local_full" if store < amount else ""}

## Transport: move local_buffer to warehouse.
## Returns amount transported.
func collect_from(fid: String) -> int:
	var f := get_facility(fid)
	if f.is_empty():
		return 0
	var amount: int = int(f.get("local_buffer", 0))
	if amount == 0:
		return 0
	var def: Dictionary = _defs.get(f.type, {})
	var res: String = def.get("output", def.get("recipe", {}).get("output", {})).get("resource", "food")
	add({"food": 0, "material": 0, "money": 0, "supplies": 0}.merged({res: amount}))
	f.local_buffer = 0
	return amount

## ── Unlocks ────────────────────────────────────────────────────────────────

func add_unlock(key: String) -> void:
	_unlocks[key] = true

func has_unlock(key: String) -> bool:
	return _unlocks.has(key)

## ── Persistence ────────────────────────────────────────────────────────────

func export_save() -> Dictionary:
	return {
		"onhand": onhand.duplicate(),
		"reserved": reserved.duplicate(),
		"facilities": facilities.duplicate(true),
		"worker_total": worker_total,
		"construction_job": construction_job.duplicate(true),
		"pending_delivery": pending_delivery.duplicate(true),
		"unlocks": _unlocks.duplicate()
	}

func restore(d: Dictionary) -> void:
	for r in RESOURCES:
		onhand[r] = int(d.get("onhand", {}).get(r, 0))
		reserved[r] = int(d.get("reserved", {}).get(r, 0))
	facilities = d.get("facilities", []).duplicate(true)
	worker_total = int(d.get("worker_total", 6))
	construction_job = d.get("construction_job", {}).duplicate(true)
	pending_delivery = d.get("pending_delivery", []).duplicate(true)
	_unlocks = d.get("unlocks", {}).duplicate()
