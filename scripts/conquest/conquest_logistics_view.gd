class_name ConquestLogisticsView
extends Node3D
## One vehicle per active receipt. Visual timing never closes or modifies the receipt.

var board: ConquestTerrainAdapter
var wagons: Dictionary = {}

func setup(terrain_board: TerrainBoard) -> void:
	board = terrain_board as ConquestTerrainAdapter

func sync(shipments: Array, facilities: Array, delta: float) -> void:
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
			board.add_mesh(cart, "wagon", Vector3.ZERO, 0.88)
			var load := board.add_mesh(cart, "sack", Vector3(-0.20, 0.57, -0.4), 1.12)
			board.add_mesh(cart, "sack", Vector3(0.20, 0.57, -0.37), 0.96)
			board.add_mesh(cart, "horse", Vector3(0, 0, -2.0), 0.70)
			var wheels: Array[MeshInstance3D] = []
			var legs: Array[MeshInstance3D] = []
			for x in [-0.57, 0.57]:
				for z in [-0.56, 0.56]:
					wheels.append(board.add_mesh(cart, "wheel", Vector3(x, 0.33, z), 0.83))
			for x in [-0.15, 0.15]:
				for z in [-2.29, -1.71]:
					legs.append(board.add_mesh(cart, "horse_leg", Vector3(x, 0.50, z), 0.67))
			var path := Curve3D.new()
			for point in board.delivery_waypoints(shipment.facility_id, warehouse_id):
				path.add_point(point)
			var progress := 1.0 - float(shipment.ticks_left) / float(maxi(1, int(shipment.total_ticks)))
			cart.position = path.sample_baked(path.get_baked_length() * progress)
			wagons[id] = {"cart": cart, "load": load, "wheels": wheels, "legs": legs,
				"path": path, "rotation": 0.0, "arrival": false}
		var record: Dictionary = wagons[id]
		var route: Curve3D = record.path
		var progress := 1.0 - float(shipment.ticks_left) / float(maxi(1, int(shipment.total_ticks)))
		var length := route.get_baked_length()
		var distance := length * clampf(progress, 0.0, 1.0)
		var point := route.sample_baked(distance)
		var cart: Node3D = record.cart
		var turn := point - route.sample_baked(maxf(0.0, distance - 0.38))
		if turn.length_squared() < 0.0001:
			turn = route.sample_baked(minf(length, distance + 0.38)) - point
		cart.rotation.y = lerp_angle(cart.rotation.y, atan2(-turn.x, -turn.z), minf(1.0, 15.0 * delta))
		var before := cart.position
		cart.position = cart.position.lerp(point, minf(1.0, 15.0 * delta))
		record.rotation -= before.distance_to(cart.position) * 3.6
		for wheel in record.wheels:
			wheel.rotation.x = float(record.rotation)
		for leg in range(record.legs.size()):
			record.legs[leg].rotation.x = sin(float(record.rotation) * 1.7 + leg * PI * 0.66) * 0.32
	for id in wagons.keys():
		if active.has(id) or wagons[id].arrival:
			continue
		var record: Dictionary = wagons[id]
		record.arrival = true
		record.cart.position = record.path.sample_baked(record.path.get_baked_length())
		var animation := create_tween()
		animation.tween_property(record.load, "position:y", 0.14, 0.3)
		animation.tween_callback(func():
			record.cart.queue_free()
			wagons.erase(id))
