class_name Logistics
extends RefCounted
## Transport queue. Each shipment has a unique ID; same ID → idempotent.
## Physical animation is decoupled from ledger: ledger moves on dispatch/arrival.

var shipments: Array = []     ## [{id, facility_id, resource, amount, ticks_left}]
var auto_collect: bool = false
var _round_trip_ticks: int = 40
var _capacity: int = 20
var _issued_ids: Dictionary = {}   ## id → true (dedup)

func setup(transport_def: Dictionary) -> void:
	_round_trip_ticks = int(transport_def.get("base_round_trip_ticks", 40))
	_capacity = int(transport_def.get("base_capacity", 20))

## Dispatch a manual or auto shipment from facility fid.
## economy must have available warehouse space; amount is clamped to capacity.
func dispatch(fid: String, resource: String, amount: int,
              economy: CampEconomy, shipment_id: String) -> Dictionary:
	if _issued_ids.has(shipment_id):
		## Idempotent: return existing receipt
		for s in shipments:
			if s.id == shipment_id:
				return {"ok": true, "duplicate": true, "shipment": s.duplicate()}
		return {"ok": true, "duplicate": true}

	## Capacity check
	var send := mini(amount, _capacity)
	if send <= 0:
		return {"ok": false, "reason": "无可运货物"}

	## Warehouse space check
	var cap := economy.warehouse_cap()
	var used := int(economy.onhand.get(resource, 0))
	var space := int(cap.get(resource, 0)) - used
	## Also subtract already in-flight for this resource
	for s in shipments:
		if s.resource == resource:
			space -= s.amount
	send = mini(send, maxi(0, space))
	if send <= 0:
		return {"ok": false, "reason": "仓库已满，无法入仓"}

	var shipment := {
		"id": shipment_id, "facility_id": fid,
		"resource": resource, "amount": send,
		"ticks_left": _round_trip_ticks, "total_ticks": _round_trip_ticks
	}
	shipments.append(shipment)
	_issued_ids[shipment_id] = true
	return {"ok": true, "shipment": shipment.duplicate()}

## Called every sim tick. Returns list of arrived shipments.
func tick(economy: CampEconomy) -> Array:
	var arrived: Array = []
	var i := 0
	while i < shipments.size():
		shipments[i].ticks_left -= 1
		if shipments[i].ticks_left <= 0:
			var s: Dictionary = shipments[i]
			economy.add({s.resource: s.amount}, s.id)
			arrived.append(s.duplicate())
			shipments.remove_at(i)
		else:
			i += 1
	return arrived

## Auto-collect: scan all facilities with local_buffer > 0 and dispatch.
func auto_tick(economy: CampEconomy, tick_num: int) -> void:
	if not auto_collect:
		return
	for f in economy.facilities:
		var buf: int = int(f.get("local_buffer", 0))
		if buf <= 0:
			continue
		var def: Dictionary = economy._defs.get(f.type, {})
		var out_def: Dictionary = def.get("output", def.get("recipe", {}).get("output", {}))
		var res: String = out_def.get("resource", "food")
		var sid: String = "auto_%s_%d" % [f.id, tick_num]
		dispatch(f.id, res, buf, economy, sid)
		f.local_buffer = 0  ## optimistic: mark sent

func apply_waystation(level: int) -> void:
	_capacity = 20 + (20 if level >= 1 else 0) + (20 if level >= 3 else 0)

func export_save() -> Dictionary:
	return {
		"shipments": shipments.duplicate(true),
		"auto_collect": auto_collect,
		"issued_ids": _issued_ids.duplicate()
	}

func restore(d: Dictionary) -> void:
	shipments = d.get("shipments", []).duplicate(true)
	auto_collect = bool(d.get("auto_collect", false))
	_issued_ids = d.get("issued_ids", {}).duplicate()
