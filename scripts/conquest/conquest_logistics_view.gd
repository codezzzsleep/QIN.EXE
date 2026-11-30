class_name ConquestLogisticsView
extends Node3D
## One vehicle per active receipt. Visual timing never closes or modifies the receipt.

var board: ConquestTerrainAdapter
var wagons: Dictionary = {}
var paused := false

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
			board.add_contact(cart, Vector3(0.0, 0.0, -0.65), Vector2(0.83, 1.82))
			var wagon := _part(cart, "wagon", Vector3.ZERO, 0.91)
			var load := board.add_mesh(cart, "sack", Vector3(0.01, 0.95, 0.05), 0.95)
			_part(cart, "horse", Vector3(0, 0, -1.82), 0.77)
			var wheels: Array[MeshInstance3D] = []
			var legs: Array[MeshInstance3D] = []
			for x in [-0.56, 0.56]:
				for z in [-0.49, 0.49]:
					wheels.append(_part(cart, "wheel", Vector3(x, 0.32, z), 0.91))
			for x in [-0.16, 0.16]:
				for z in [-2.10, -1.53]:
					legs.append(_part(cart, "horse_leg", Vector3(x, 0.55, z), 0.74))
			var path := Curve3D.new()
			for point in board.delivery_waypoints(shipment.facility_id, warehouse_id):
				path.add_point(point)
			var progress := 1.0 - float(shipment.ticks_left) / float(maxi(1, int(shipment.total_ticks)))
			cart.position = path.sample_baked(path.get_baked_length() * progress)
			wagons[id] = {"cart": cart, "load": load, "body": wagon, "wheels": wheels, "legs": legs,
				"path": path, "rotation": 0.0, "arrival": false}
		if paused:
			continue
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
		record.body.position.y = absf(sin(float(record.rotation) * 1.63)) * 0.041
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
		animation.tween_property(record.load, "position", Vector3(1.12, 0.17, 0.23), 0.50)
		animation.tween_callback(func():
			record.cart.queue_free()
			wagons.erase(id))

func wagon_position(id: String) -> Vector3:
	var record: Dictionary = wagons.get(id, {})
	return record.cart.position if not record.is_empty() else Vector3.ZERO

func _part(parent: Node3D, model: String, at: Vector3, size: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = ConquestArt.model(model)
	part.position = at
	part.scale = Vector3.ONE * size
	parent.add_child(part)
	return part
