class_name ConquestLogisticsView
extends Node3D
## One vehicle per active receipt. Visual timing never closes or modifies the receipt.

var board: ConquestTerrainAdapter
var wagons: Dictionary = {}

func setup(terrain_board: TerrainBoard) -> void:
	board = terrain_board as ConquestTerrainAdapter

func sync(shipments: Array, facilities: Array) -> void:
	var active := {}
	var warehouse_id := "warehouse_0"
	for facility in facilities:
		if facility.type == "warehouse":
			warehouse_id = facility.id
			break
	for shipment in shipments:
		var id: String = shipment.id
		active[id] = true
		if not wagons.has(id):
			var cart := Node3D.new()
			add_child(cart)
			board.add_mesh(cart, "wagon", Vector3.ZERO, 1.12)
			var load := board.add_mesh(cart, "sack", Vector3(-0.25, 0.57, 0.29), 1.0)
			board.add_mesh(cart, "horse", Vector3(0, 0, -1.4), 0.9)
			wagons[id] = {"cart":cart, "load":load, "arrival":false}
		var record: Dictionary = wagons[id]
		var from := board.facility_point(shipment.facility_id)
		var to := board.facility_point(warehouse_id)
		var progress := 1.0 - float(shipment.ticks_left) / float(maxi(1, int(shipment.total_ticks)))
		var point := from.lerp(to, clampf(progress, 0.0, 1.0))
		point.y = board.height_at(point.x, point.z) + 0.04
		var cart: Node3D = record.cart
		cart.position = point
		cart.rotation.y = atan2(from.x - to.x, from.z - to.z)
	for id in wagons.keys():
		if active.has(id) or wagons[id].arrival:
			continue
		var record: Dictionary = wagons[id]
		record.arrival = true
		record.cart.position = board.facility_point(warehouse_id)
		var animation := create_tween()
		animation.tween_property(record.load, "position:y", 0.14, 0.3)
		animation.tween_callback(func():
			record.cart.queue_free()
			wagons.erase(id))
