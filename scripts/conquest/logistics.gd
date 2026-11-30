class_name Logistics
extends RefCounted
## A stable shipment id identifies one transfer from local stock to reserved warehouse space.

var shipments: Array = []
var auto_collect := false
var manual_arrivals := 0
var auto_arrivals := 0
var last_arrivals: Array = []
var _round_trip_ticks := 40
var _capacity := 20
var _issued: Dictionary = {}
var _last_source := ""

func setup(definition: Dictionary) -> void:
	_round_trip_ticks = int(definition.get("base_round_trip_ticks", 40))
	_capacity = int(definition.get("base_capacity", 20))
	shipments.clear()
	_issued.clear()
	last_arrivals.clear()
	_last_source = ""
	auto_collect = false
	manual_arrivals = 0
	auto_arrivals = 0

func dispatch(id: String, resource: String, amount: int, economy: CampEconomy,
		shipment_id: String, automatic: bool = false, travel_ticks: int = 0) -> Dictionary:
	if _issued.has(shipment_id):
		return {"ok": true, "duplicate": true, "shipment": _issued[shipment_id].duplicate()}
	var source := economy.get_facility(id)
	if shipment_id.is_empty() or source.is_empty() or resource != economy.resource_at(source):
		return {"ok": false, "reason": "货单或产地无效"}
	var planned := mini(_capacity, mini(amount, int(source.local_buffer)))
	if planned <= 0:
		return {"ok": false, "reason": "本地没有待运物资"}
	var send := mini(planned, economy.dispatch_space(resource))
	if send <= 0:
		return {"ok": false, "reason": "仓库已满，无法入仓"}
	if shipments.any(func(shipment): return not shipment.get("regional", false)):
		return {"ok": false, "reason": "运输队将在卸货后空闲"}
	var duration := travel_ticks if travel_ticks > 0 else _round_trip_ticks
	var shipment := {"id": shipment_id, "facility_id": id, "resource": resource,
		"amount": send, "ticks_left": duration, "total_ticks": duration,
		"automatic": automatic}
	source.local_buffer -= send
	economy.incoming[resource] += send
	shipments.append(shipment)
	_issued[shipment_id] = shipment.duplicate()
	_last_source = id
	return {"ok": true, "shipment": shipment.duplicate()}

func regional_dispatch(region_id: String, region: Dictionary, economy: CampEconomy, tick_num: int) -> void:
	var resource: String = region.resource
	if int(region.get("buffer", 0)) <= 0 or resource == "money":
		return
	if shipments.any(func(shipment): return shipment.get("regional", false)):
		return
	var amount := mini(int(region.buffer), economy.dispatch_space(resource))
	if amount <= 0:
		return
	var id := "region_%s_%d" % [region_id, tick_num]
	var shipment := {"id": id, "facility_id": "region_" + region_id, "resource": resource,
		"amount": amount, "ticks_left": 100, "total_ticks": 100, "automatic": true, "regional": true}
	region.buffer -= amount
	economy.incoming[resource] += amount
	shipments.append(shipment)

func tick(economy: CampEconomy) -> Array:
	last_arrivals = []
	var underway: Array = []
	for shipment in shipments:
		shipment.ticks_left -= 1
		if int(shipment.ticks_left) > 0:
			underway.append(shipment)
			continue
		economy.incoming[shipment.resource] -= int(shipment.amount)
		economy.add({shipment.resource: shipment.amount}, shipment.id)
		if shipment.get("regional", false):
			pass
		elif shipment.automatic:
			auto_arrivals += 1
		else:
			manual_arrivals += 1
		last_arrivals.append(shipment.duplicate())
	shipments = underway
	return last_arrivals

func auto_tick(economy: CampEconomy, tick_num: int) -> void:
	if not auto_collect or shipments.any(func(shipment): return not shipment.get("regional", false)):
		return
	var sites := economy.facilities
	var last_index := sites.find_custom(func(facility): return facility.id == _last_source)
	for offset in range(1, sites.size() + 1):
		var facility: Dictionary = sites[(last_index + offset) % sites.size()]
		var resource := economy.resource_at(facility)
		if not resource.is_empty() and int(facility.local_buffer) > 0:
			var receipt := dispatch(facility.id, resource, int(facility.local_buffer), economy,
				"auto_%d_%s" % [tick_num, facility.id], true)
			if receipt.ok:
				return

func apply_waystation(level: int) -> void:
	_capacity = 20 + clampi(level, 0, 3) * 20

func export_save() -> Dictionary:
	return {"shipments": shipments.duplicate(true), "auto_collect": auto_collect,
		"issued": _issued.duplicate(true), "last_source": _last_source, "capacity": _capacity,
		"manual_arrivals": manual_arrivals, "auto_arrivals": auto_arrivals}

func restore(data: Dictionary) -> void:
	shipments = data.get("shipments", []).duplicate(true)
	auto_collect = bool(data.get("auto_collect", false))
	_issued = data.get("issued", {}).duplicate(true)
	_last_source = data.get("last_source", "")
	_capacity = int(data.get("capacity", 20))
	manual_arrivals = int(data.get("manual_arrivals", 0))
	auto_arrivals = int(data.get("auto_arrivals", 0))
	last_arrivals = []
