class_name CampEconomy
extends RefCounted
## Central availability, local goods and warehouse reservations have separate balances.

const RESOURCES := ["food", "material", "money", "supplies"]

var onhand: Dictionary = {}
var reserved: Dictionary = {}
var incoming: Dictionary = {}
var pending_delivery: Array = []
var facilities: Array = []
var worker_total: int = 6
var construction_job: Dictionary = {}
var auto_produce := false
var production_target := 40
var production_floor := {"food": 100, "material": 30, "money": 20}
var _defs: Dictionary = {}
var _unlocks: Dictionary = {}

func setup(initial: Dictionary, defs: Dictionary) -> void:
	_defs = defs
	var state := initial.duplicate(true)
	for resource in RESOURCES:
		onhand[resource] = int(initial.get(resource, 0))
		reserved[resource] = 0
		incoming[resource] = 0
	facilities = state.get("facilities", [])
	for facility in facilities:
		facility.cycles = []
	worker_total = int(state.get("worker_total", 6))
	construction_job.clear()
	pending_delivery.clear()
	_unlocks.clear()
	auto_produce = false
	production_target = 40
	production_floor = {"food": 100, "material": 30, "money": 20}

func available(resource: String) -> int:
	return int(onhand.get(resource, 0)) - int(reserved.get(resource, 0))

func available_all() -> Dictionary:
	var result := {}
	for resource in RESOURCES:
		result[resource] = available(resource)
	return result

func warehouse_cap() -> Dictionary:
	var warehouse := get_facility("warehouse_0")
	var levels: Array = _defs.get("warehouse", {}).get("storage", [])
	if levels.is_empty():
		return {"food": 300, "material": 200, "supplies": 200}
	return levels[clampi(int(warehouse.get("level", 1)) - 1, 0, levels.size() - 1)].duplicate()

func warehouse_space(resource: String) -> int:
	return maxi(0, int(warehouse_cap().get(resource, 0)) - int(onhand.get(resource, 0))
		- int(incoming.get(resource, 0)))

func dispatch_space(resource: String) -> int:
	var room := warehouse_space(resource)
	for item in pending_delivery:
		if item.resource == resource:
			room -= int(item.amount)
	return maxi(0, room)

func can_spend(amounts: Dictionary) -> bool:
	for resource in amounts:
		if resource not in RESOURCES or int(amounts[resource]) < 0 or available(resource) < int(amounts[resource]):
			return false
	return true

func reserve(amounts: Dictionary) -> bool:
	if not can_spend(amounts):
		return false
	for resource in amounts:
		reserved[resource] += int(amounts[resource])
	return true

func commit(amounts: Dictionary) -> void:
	for resource in amounts:
		onhand[resource] -= int(amounts[resource])
		reserved[resource] = maxi(0, int(reserved[resource]) - int(amounts[resource]))

func pay(amounts: Dictionary) -> bool:
	if not reserve(amounts):
		return false
	commit(amounts)
	return true

func add(amounts: Dictionary, delivery_id: String = "") -> void:
	for resource in amounts:
		var amount := int(amounts[resource])
		if amount <= 0 or resource not in RESOURCES:
			continue
		if resource == "money":
			onhand[resource] += amount
			continue
		var fits := mini(amount, warehouse_space(resource))
		onhand[resource] += fits
		if amount > fits:
			pending_delivery.append({"id": delivery_id, "resource": resource, "amount": amount - fits})

func flush_pending() -> void:
	var kept: Array = []
	for item in pending_delivery:
		var amount := mini(int(item.amount), warehouse_space(item.resource))
		onhand[item.resource] += amount
		item.amount -= amount
		if int(item.amount) > 0:
			kept.append(item)
	pending_delivery = kept

func workers_free() -> int:
	var assigned := 0 if construction_job.is_empty() else 1
	for facility in facilities:
		assigned += int(facility.workers)
	return worker_total - assigned

func get_facility(id: String) -> Dictionary:
	for facility in facilities:
		if facility.id == id:
			return facility
	return {}

func has_facility(type: String) -> bool:
	return facilities.any(func(facility): return facility.type == type)

func grant_facility(type: String, id: String) -> void:
	facilities.append({"id": id, "type": type, "level": 1, "workers": 0,
		"local_buffer": 0, "local_cap": int(_defs.get(type, {}).get("local_cap", 60)),
		"output_reserved": 0, "cycles": []})

func resource_at(facility: Dictionary) -> String:
	var def: Dictionary = _defs.get(facility.get("type", ""), {})
	return def.get("output", def.get("recipe", {}).get("output", {})).get("resource", "")

func can_build(type: String) -> Dictionary:
	var def: Dictionary = _defs.get(type, {})
	if def.is_empty() or type == "basic_material" or type == "office":
		return {"ok": false, "reason": "该设施不能施工"}
	var unlock: String = def.get("unlock_after", "")
	if not unlock.is_empty() and not has_unlock(unlock):
		return {"ok": false, "reason": "建筑尚未解锁"}
	if not construction_job.is_empty():
		return {"ok": false, "reason": "施工队正在施工"}
	if workers_free() < 1:
		return {"ok": false, "reason": "无空闲工组"}
	if facilities.size() >= 12 or (bool(def.get("unique", type != "farm")) and has_facility(type)):
		return {"ok": false, "reason": "没有对应的空闲设施槽"}
	var costs: Array = def.get("build_cost", [])
	if costs.is_empty() or not can_spend(costs[0]):
		return {"ok": false, "reason": "施工物资不足"}
	return {"ok": true}

func start_build(type: String, id: String) -> Dictionary:
	var check := can_build(type)
	if not check.ok:
		return check
	if not get_facility(id).is_empty():
		return {"ok": false, "reason": "建筑 ID 已使用"}
	var def: Dictionary = _defs[type]
	var cost: Dictionary = def.build_cost[0]
	pay(cost)
	_queue_construction(id, type, 1, int(def.build_ticks[0]), cost)
	return {"ok": true}

func start_upgrade(id: String) -> Dictionary:
	var facility := get_facility(id)
	if facility.is_empty():
		return {"ok": false, "reason": "建筑不存在"}
	var def: Dictionary = _defs.get(facility.type, {})
	var level := int(facility.level) + 1
	if level > int(def.get("max_level", 1)):
		return {"ok": false, "reason": "已达最高等级"}
	if not has_unlock("E2") or (level == 3 and not has_unlock("E3")):
		return {"ok": false, "reason": "先取得相应营造科技"}
	if not construction_job.is_empty() or workers_free() < 1:
		return {"ok": false, "reason": "缺少空闲施工位或工组"}
	var base: Dictionary = def.get("upgrade_base", {})
	if base.is_empty():
		base = def.get("build_cost", [{}])[0]
	var cost := {}
	for resource in base:
		cost[resource] = int(base[resource]) * (2 if level == 2 else 4)
	if not pay(cost):
		return {"ok": false, "reason": "升级物资不足"}
	var ticks := maxi(60, int(def.get("build_ticks", [60])[0])) * level
	_queue_construction(id, facility.type, level, ticks, cost)
	return {"ok": true}

func _queue_construction(id: String, type: String, level: int, ticks: int, cost: Dictionary) -> void:
	construction_job = {"facility_id": id, "type": type, "level": level,
		"ticks_left": ticks, "total_ticks": ticks, "cost": cost.duplicate()}

func cancel_construction() -> Dictionary:
	if construction_job.is_empty():
		return {"ok": false, "reason": "没有施工"}
	var refund := {}
	for resource in construction_job.cost:
		refund[resource] = int(int(construction_job.cost[resource]) *
			float(construction_job.ticks_left) / int(construction_job.total_ticks))
	add(refund, "construction_refund")
	construction_job.clear()
	return {"ok": true}

func tick_construction() -> Dictionary:
	if construction_job.is_empty():
		return {}
	var facility := get_facility(construction_job.facility_id)
	if not facility.is_empty() and not facility.get("cycles", []).is_empty():
		return {}
	construction_job.ticks_left -= 1
	if int(construction_job.ticks_left) > 0:
		return {}
	var finished := construction_job
	construction_job = {}
	if facility.is_empty():
		grant_facility(finished.type, finished.facility_id)
	else:
		facility.level = finished.level
	return {"finished": true, "facility": finished}

func set_workers(id: String, count: int, immediate: bool = false) -> Dictionary:
	var facility := get_facility(id)
	if facility.is_empty():
		return {"ok": false, "reason": "建筑不存在"}
	var limits: Array = _defs.get(facility.type, {}).get("worker_slots", [])
	if limits.is_empty() or count < 0 or count > int(limits[int(facility.level) - 1]):
		return {"ok": false, "reason": "超过该设施的工组岗位"}
	if count - int(facility.workers) > workers_free():
		return {"ok": false, "reason": "空闲工组不足"}
	if count < int(facility.workers):
		if immediate:
			_cancel_cycles(facility, count)
		elif facility.cycles.any(func(cycle): return int(cycle.worker) >= count):
			facility.release_to = count
			return {"ok": true}
	facility.erase("release_to")
	facility.workers = count
	return {"ok": true}

func start_production(id: String) -> Dictionary:
	var facility := get_facility(id)
	if facility.is_empty() or not _defs.get(facility.type, {}).has("recipe"):
		return {"ok": false, "reason": "请选择有生产配方的设施"}
	if construction_job.get("facility_id") == id:
		return {"ok": false, "reason": "设施正在升级"}
	var worker := _free_worker(facility)
	if worker == -1:
		return {"ok": false, "reason": "没有空闲生产工组"}
	var reason := _begin_cycle(facility, worker, false, 0)
	return {"ok": true} if reason.is_empty() else {"ok": false, "reason": reason}

func cancel_production(id: String) -> Dictionary:
	var facility := get_facility(id)
	if facility.is_empty() or facility.cycles.is_empty():
		return {"ok": false, "reason": "没有正在生产的批次"}
	_cancel_cycles(facility, 0)
	return {"ok": true}

func _cancel_cycles(facility: Dictionary, from_worker: int) -> void:
	var remaining: Array = []
	for cycle in facility.cycles:
		if int(cycle.worker) >= from_worker:
			add(cycle.input, "production_refund")
			facility.output_reserved -= int(cycle.amount)
		else:
			remaining.append(cycle)
	facility.cycles = remaining

func _free_worker(facility: Dictionary) -> int:
	for worker in range(int(facility.get("release_to", facility.workers))):
		if not facility.cycles.any(func(cycle): return int(cycle.worker) == worker):
			return worker
	return -1

func _begin_cycle(facility: Dictionary, worker: int, automatic: bool, arriving: int) -> String:
	var def: Dictionary = _defs[facility.type]
	var recipe: Dictionary = def.get("recipe", {})
	var output: Dictionary = def.get("output", recipe.get("output", {}))
	var input: Dictionary = recipe.get("input", {})
	var amount := int(output.amounts[int(facility.level) - 1])
	if facility.type == "farm" and has_unlock("E4"):
		amount = floori(amount * 1.1)
	if facility.type == "workshop" and has_unlock("E5"):
		input = {"material": 4, "money": 2}
		amount = [6, 9, 12][int(facility.level) - 1]
	if int(facility.local_buffer) + int(facility.get("output_reserved", 0)) + amount > int(facility.local_cap):
		return "本地仓满"
	if automatic and not recipe.is_empty():
		if total_output(output.resource) + arriving >= production_target:
			return "已达生产配额"
		for resource in input:
			if available(resource) - int(input[resource]) < int(production_floor.get(resource, 0)):
				return "缺料或低于底线"
	if not pay(input):
		return "原料不足"
	facility.output_reserved = int(facility.get("output_reserved", 0)) + amount
	facility.cycles.append({"worker": worker, "ticks_left": int(def.output_ticks),
		"input": input.duplicate(), "amount": amount, "resource": output.resource})
	return ""

func total_output(resource: String) -> int:
	var count := int(onhand.get(resource, 0))
	for facility in facilities:
		if resource_at(facility) == resource:
			count += int(facility.local_buffer) + int(facility.get("output_reserved", 0))
	for item in pending_delivery:
		if item.resource == resource:
			count += int(item.amount)
	return count

func tick_production(facility: Dictionary) -> void:
	var ongoing: Array = []
	for cycle in facility.cycles:
		cycle.ticks_left -= 1
		if int(cycle.ticks_left) > 0:
			ongoing.append(cycle)
			continue
		facility.local_buffer += int(cycle.amount)
		facility.output_reserved -= int(cycle.amount)
		if facility.type == "workshop":
			add_unlock("supplies_batch")
		elif facility.type == "basic_material":
			facility.workers = 0
	facility.cycles = ongoing
	if facility.has("release_to"):
		var target := int(facility.release_to)
		if not ongoing.any(func(cycle): return int(cycle.worker) >= target):
			facility.workers = target
			facility.erase("release_to")
	var def: Dictionary = _defs.get(facility.type, {})
	facility.blocked_reason = ""
	if facility.type == "basic_material" or not (def.has("output_ticks") and
		(def.has("output") or def.has("recipe"))):
		return
	if int(facility.workers) == 0:
		facility.blocked_reason = "无工组"
		return
	if construction_job.get("facility_id") == facility.id:
		facility.blocked_reason = "等待升级"
		return
	if def.has("recipe") and not auto_produce:
		facility.blocked_reason = "待手动开工" if ongoing.is_empty() else ""
		return
	var worker := _free_worker(facility)
	while worker >= 0:
		var reason := _begin_cycle(facility, worker, true, int(incoming.get(resource_at(facility), 0)))
		if not reason.is_empty():
			facility.blocked_reason = reason
			break
		worker = _free_worker(facility)

func gather_material() -> Dictionary:
	if has_facility("lumber") or not has_unlock("first_collect") or workers_free() < 1:
		return {"ok": false, "reason": "仅无材场、首车入仓后有空闲工组时可采料"}
	var facility := get_facility("material_forage")
	if facility.is_empty():
		grant_facility("basic_material", "material_forage")
		facility = get_facility("material_forage")
	if not facility.cycles.is_empty():
		return {"ok": false, "reason": "正在采料"}
	var reason := _begin_cycle(facility, 0, false, 0)
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	facility.workers = 1
	return {"ok": true}

func add_unlock(key: String) -> void:
	_unlocks[key] = true

func has_unlock(key: String) -> bool:
	return _unlocks.has(key)

func facility_snapshot() -> Array:
	var result := facilities.duplicate(true)
	for facility in result:
		var first := 0
		for cycle in facility.cycles:
			var remaining := int(cycle.ticks_left)
			first = remaining if first == 0 else mini(first, remaining)
		facility.ticks_until_output = first
	return result

func export_save() -> Dictionary:
	return {"onhand": onhand.duplicate(), "reserved": reserved.duplicate(),
		"incoming": incoming.duplicate(), "facilities": facilities.duplicate(true),
		"worker_total": worker_total, "construction_job": construction_job.duplicate(true),
		"pending_delivery": pending_delivery.duplicate(true), "unlocks": _unlocks.duplicate(),
		"auto_produce": auto_produce, "production_target": production_target,
		"production_floor": production_floor.duplicate()}

func restore(data: Dictionary) -> void:
	for resource in RESOURCES:
		onhand[resource] = int(data.get("onhand", {}).get(resource, 0))
		reserved[resource] = int(data.get("reserved", {}).get(resource, 0))
		incoming[resource] = int(data.get("incoming", {}).get(resource, 0))
	facilities = data.get("facilities", []).duplicate(true)
	for facility in facilities:
		if not facility.has("cycles"):
			facility.cycles = []
	worker_total = int(data.get("worker_total", 6))
	construction_job = data.get("construction_job", {}).duplicate(true)
	pending_delivery = data.get("pending_delivery", []).duplicate(true)
	_unlocks = data.get("unlocks", {}).duplicate()
	auto_produce = bool(data.get("auto_produce", false))
	production_target = int(data.get("production_target", 40))
	production_floor = data.get("production_floor", production_floor).duplicate()
