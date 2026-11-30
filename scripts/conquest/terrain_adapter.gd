class_name ConquestTerrainAdapter
extends TerrainBoard
## Landscape, building positions and the shared delivery route for Conquest.

const HOME_CAMERA := Vector3(9.0, 22.0, 24.0)
const ANCHORS := {
	"farm": Vector2(-6.1, 2.25), "warehouse": Vector2(6.25, 1.76),
	"lumber": Vector2(-7.8, -2.65), "barracks": Vector2(1.5, -2.2),
	"workshop": Vector2(8.45, -1.22), "office": Vector2(-3.6, -3.26),
	"waystation": Vector2(-1.40, 6.7), "academy": Vector2(6.80, -4.00),
	"shipyard": Vector2(11.0, -7.3), "overseas_warehouse": Vector2(7.4, 6.6),
	"basic_material": Vector2(-9.6, 5.8)
}
const BUILDING_MODELS := ["farm", "warehouse", "barracks", "workshop", "academy", "office", "waystation", "overseas_warehouse"]

var camp_view := true
var locations: Dictionary = {}
var structures: Dictionary = {}
var _finish_levels: Dictionary = {}
var _site: Node3D
var _scaffold: Node3D
var _scaffold_type := ""
var _gate: MeshInstance3D
var _cover: Node3D

func build_conquest(camp: bool) -> void:
	camp_view = camp
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#8ea98f") if camp else Color("#ada586")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#eef0da")
	environment.ambient_light_energy = 0.78
	environment_node.environment = environment
	add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -32, 0)
	sun.light_color = Color("#fff1cb")
	sun.light_energy = 1.15
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 17.8 if camp else 15.9
	add_child(camera)
	set_view(Vector3.ZERO)
	camera.current = true
	_landscape()
	if camp:
		_camp_landmarks()
	else:
		_battle_landmarks()
	flush_static()

func set_view(pan: Vector3) -> void:
	var focus := Vector3(0, 0, -0.7 if camp_view else 0.0) + pan
	var viewpoint := HOME_CAMERA if camp_view else Vector3(12.0, 24.0, 21.0)
	camera.position = viewpoint + pan
	camera.look_at(focus, Vector3.UP)

func _river_center(x: float) -> float:
	return -8.1 + sin(x * 0.17) * 1.4 + x * 0.10

func height_at(x: float, z: float) -> float:
	var hills := 0.11 + sin(x * 0.47) * cos(z * 0.45) * 0.12
	if camp_view:
		var from_water := absf(z - _river_center(x))
		return lerpf(-0.84, hills, smoothstep(2.45, 3.12, from_water)) + maxf(0.0, -z - 13.0) * 0.095
	return hills + smoothstep(8.0, 16.0, absf(x)) * 0.93

func _terrain_color(x: float, z: float) -> Color:
	var tint := sin(x * 0.39 + z * 0.62) * cos(z * 0.48) * 0.13
	if not camp_view:
		var green_edge := smoothstep(6.0, 14.0, absf(x))
		return Color("#bf9a68").lerp(Color("#8c9b66"), green_edge).lightened(tint)
	var river_edge := absf(z - _river_center(x))
	var edge := Color("#e1c996").lerp(Color("#9db57a").lightened(tint), smoothstep(2.75, 3.88, river_edge))
	var square := 1.0 - smoothstep(3.2, 7.7, Vector2(x, z * 1.18).length())
	return edge.lerp(Color("#cebf8d").lightened(tint), square * 0.83)

func _landscape() -> void:
	var land := SurfaceTool.new()
	land.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 1 if camp_view else 2
	for x in range(-32, 32, step):
		for z in range(-24, 20, step):
			for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var px: float = x + corner.x * step
				var pz: float = z + corner.y * step
				land.set_color(_terrain_color(px, pz).srgb_to_linear())
				land.add_vertex(Vector3(px, height_at(px, pz), pz))
	land.generate_normals()
	land.index()
	var ground := MeshInstance3D.new()
	ground.mesh = land.commit()
	ground.material_override = FieldAssets.surface_material(FieldAssets.MAT_MATTE)
	add_child(ground)
	if camp_view:
		_watercourse()

func _watercourse() -> void:
	var stream := SurfaceTool.new()
	stream.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(96):
		var x0 := -32.0 + index * (64.0 / 96.0)
		var x1 := x0 + 64.0 / 96.0
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var x := lerpf(x0, x1, corner.x)
			var z: float = _river_center(x) + (corner.y - 0.5) * 6.02
			stream.set_uv(Vector2((x + 32.0) / 64.0, corner.y))
			stream.set_normal(Vector3.UP)
			stream.add_vertex(Vector3(x, -0.025, z))
	var flowing := MeshInstance3D.new()
	flowing.mesh = stream.commit()
	var shade := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
		shader_type spatial;
		render_mode unshaded;
		void fragment() {
			float flecks = sin(UV.x * 263.0 + UV.y * 27.0 + TIME * 1.6 + 1.8 * sin(UV.y * 38.0));
			float waterline = min(UV.y, 1.0 - UV.y);
			float foam = (1.0 - smoothstep(0.022, 0.057, waterline)) * (0.36 + 0.64 * smoothstep(0.0, 0.76, flecks));
			vec3 river = mix(vec3(0.115, 0.357, 0.365), vec3(0.234, 0.58, 0.535), 1.0 - smoothstep(0.04, 0.39, waterline));
			ALBEDO = mix(river + max(flecks, 0.0) * 0.044, vec3(0.63, 0.79, 0.67), foam * 0.52);
		}
	"""
	shade.shader = shader
	flowing.material_override = shade
	add_child(flowing)

func _camp_landmarks() -> void:
	var road: Array[Vector3] = []
	for x in range(-16, 17):
		road.append(Vector3(x, 0, _road_z(x)))
	_draw_road(road, 1.05)
	for id in ["farm", "warehouse", "barracks", "lumber", "workshop"]:
		var at := plot_point(id)
		_draw_road([Vector3(at.x, 0, at.z + 0.65), Vector3(at.x, 0, _road_z(at.x))], 0.61)
	var bridge_x := 11.9
	var crossing := _river_center(bridge_x)
	for index in range(21):
		var z := crossing - 3.15 + index * 0.315
		block(Vector3(bridge_x, 0.25, z), Vector3(1.9, 0.18, 0.29), Color("#b49768").darkened((index % 3) * 0.057))
		if index % 5 == 0:
			for x in [bridge_x - 0.92, bridge_x + 0.92]:
				block(Vector3(x, 0.45, z), Vector3(0.12, 0.45, 0.12), Color("#745942"))
	for x in [bridge_x - 0.92, bridge_x + 0.92]:
		block(Vector3(x, 0.66, crossing), Vector3(0.096, 0.10, 6.03), Color("#9c7d50"))
	var bank_forest: Array = []
	var random := RandomNumberGenerator.new()
	random.seed = 230
	for i in range(104):
		var x := random.randf_range(-23.0, 22.0)
		var z := _river_center(x) - random.randf_range(3.55, 11.50)
		if i % 4 == 0:
			x = random.randf_range(12.8, 24.0) * (-1.0 if i % 8 == 0 else 1.0)
			z = random.randf_range(0.15, 12.9)
		var scale_value := random.randf_range(0.69, 1.68)
		bank_forest.append(Transform3D(Basis(Vector3.UP, random.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale_value),
			Vector3(x, height_at(x, z), z)))
	_art_batch("copse", bank_forest)
	var rocks: Array[Vector3] = [Vector3(-11, 0, -3), Vector3(12.7, 0, 1.5), Vector3(9.8, 0, 8.4), Vector3(-8, 0, 7.3)]
	for point in rocks:
		instance("stone", Vector3(point.x, height_at(point.x, point.z), point.z), 0.64, point.x)
	_site = Node3D.new()
	_site.position = plot_point("barracks")
	add_child(_site)
	_art_object(_site, "site", Vector3.ZERO)
	for x in [-2.25, 2.25]:
		instance("banner", Vector3(x, height_at(x, 5.85), 5.85), 1.20)

func _battle_landmarks() -> void:
	_draw_road([Vector3(-13, 0, -7), Vector3(-5, 0, -1), Vector3(3, 0, 1), Vector3(11, 0, 7)], 1.32)
	var edges: Array = []
	for index in range(20):
		var x := (8.1 + (index % 7) * 1.07) * (-1.0 if index % 2 == 0 else 1.0)
		var z := -8.4 + float((index * 13) % 25) * 0.61
		var scale_value := 0.70 + (index % 5) * 0.16
		edges.append(Transform3D(Basis(Vector3.UP, index * 0.64).scaled(Vector3.ONE * scale_value),
			Vector3(x, height_at(x, z), z)))
	_art_batch("copse", edges)
	for x in [-7.1, 7.1]:
		for z in [-5.95, 5.95]:
			instance("banner", Vector3(x, height_at(x, z), z), 1.05)

func configure_battle(node: Dictionary, gate_alive: bool) -> void:
	if gate_alive and not is_instance_valid(_gate):
		_gate = _art_object(self, "gate", Vector3(0, height_at(0, -6.7), -6.7), 1.36)
	if is_instance_valid(_gate):
		_gate.visible = gate_alive
	if is_instance_valid(_cover):
		_cover.queue_free()
	_cover = Node3D.new()
	add_child(_cover)
	for feature in node.get("terrain", []):
		var slot := str(feature.get("slot", "FC"))
		var x: float = {"L": -5.0, "C": 0.0, "R": 5.0}.get(slot.right(1), 0.0)
		var z := 3.20 if slot.begins_with("F") else 5.8
		var position := Vector3(x - 1.58, height_at(x - 1.58, z), z)
		if feature.get("effect") == "forest":
			_art_object(_cover, "copse", position, 0.90)
		else:
			add_mesh(_cover, "stone", position, 0.85)

func set_gate_open(open: bool) -> void:
	if is_instance_valid(_gate):
		_gate.visible = not open

func _road_z(x: float) -> float:
	return 4.4 + sin(x * 0.26) * 0.49

func _draw_road(points: Array[Vector3], half_width: float) -> void:
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in range(points.size() - 1):
		var a := points[segment]
		var b := points[segment + 1]
		var across := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
		for lane in [[-1.0, -0.72], [-0.72, 0.72], [0.72, 1.0]]:
			var color := Color("#b39a6b") if float(lane[1]) - float(lane[0]) > 1.0 else Color("#c6ac7e")
			var edge := [a + across * float(lane[0]) * half_width, a + across * float(lane[1]) * half_width,
				b + across * float(lane[0]) * half_width, b + across * float(lane[1]) * half_width]
			for corner in [0, 1, 2, 1, 3, 2]:
				var point: Vector3 = edge[corner]
				point.y = height_at(point.x, point.z) + 0.045
				ribbon.set_color(color.srgb_to_linear())
				ribbon.set_normal(Vector3.UP)
				ribbon.add_vertex(point)
	var road := MeshInstance3D.new()
	road.mesh = ribbon.commit()
	road.material_override = FieldAssets.surface_material(FieldAssets.MAT_MATTE)
	add_child(road)

func _process(_delta: float) -> void:
	pass

func plot_point(type: String) -> Vector3:
	var point: Vector2 = ANCHORS.get(type, Vector2(-2.6, -2.3))
	return Vector3(point.x, height_at(point.x, point.y), point.y)

func facility_point(id: String) -> Vector3:
	return locations.get(id, Vector3(0, height_at(0, 0), 0))

func delivery_waypoints(from_id: String, to_id: String) -> Array[Vector3]:
	var from := facility_point(from_id)
	var to := facility_point(to_id)
	var points: Array[Vector3] = [from + Vector3(0, 0, 1.64)]
	for step in range(7):
		var x := lerpf(from.x, to.x, float(step) / 6.0)
		points.append(Vector3(x, height_at(x, _road_z(x)), _road_z(x)))
	points.append(to + Vector3(0, 0, 1.56))
	return points

func sync_facilities(facilities: Array, construction: Dictionary = {}) -> void:
	var type_counts := {}
	var active := {}
	for facility in facilities:
		var id: String = facility.id
		var type: String = facility.type
		active[id] = true
		var order := int(type_counts.get(type, 0))
		type_counts[type] = order + 1
		if not locations.has(id):
			var point := plot_point(type)
			if order > 0:
				point.x = -5.2 + float((order - 1) % 4) * 2.82
				point.z = 7.5 + float(floori((order - 1) / 4.0)) * 2.6
				point.y = height_at(point.x, point.z)
			locations[id] = point
		_sync_building(id, type, int(facility.level))
	for id in structures.keys():
		if not active.has(id):
			structures[id].queue_free()
			structures.erase(id)
			locations.erase(id)
			_finish_levels.erase(id)
	_site.visible = not type_counts.has("barracks")
	_sync_scaffold(construction)

func _sync_building(id: String, type: String, level: int) -> void:
	if _finish_levels.get(id) == level:
		return
	if structures.has(id):
		structures[id].queue_free()
	var scene := Node3D.new()
	scene.position = facility_point(id)
	add_child(scene)
	structures[id] = scene
	_finish_levels[id] = level
	var scale_value := 1.0 + 0.14 * (level - 1)
	if type in BUILDING_MODELS:
		_art_object(scene, type, Vector3.ZERO, scale_value)
	else:
		var model: String = {"lumber": "tree", "shipyard": "ship", "basic_material": "stone"}.get(type, "tent")
		add_mesh(scene, model, Vector3.ZERO, scale_value)
	var cargo := "sack" if type in ["warehouse", "farm"] else "crate"
	for index in range(2 + level):
		var offset := Vector3(-0.94 + index * 0.42, 0.0, 1.22 if type != "farm" else 1.66)
		add_mesh(scene, cargo, offset, 0.66).rotation.y = index * 0.44

func _sync_scaffold(construction: Dictionary) -> void:
	var type := str(construction.get("type", ""))
	if type == _scaffold_type:
		return
	_scaffold_type = type
	if is_instance_valid(_scaffold):
		_scaffold.queue_free()
	if type.is_empty():
		return
	_scaffold = Node3D.new()
	_scaffold.position = plot_point(type)
	add_child(_scaffold)
	add_mesh(_scaffold, "worker", Vector3(-0.64, 0.0, 0.43), 0.74).rotation.y = -0.53
	add_mesh(_scaffold, "worker", Vector3(0.65, 0.0, -0.25), 0.78).rotation.y = 1.36
	add_mesh(_scaffold, "crate", Vector3(0, 0, 0.86), 0.72)

func _art_batch(id: String, transforms: Array) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ConquestArt.model(id)
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var group := MultiMeshInstance3D.new()
	group.multimesh = multimesh
	add_child(group)

func _art_object(parent: Node3D, id: String, point: Vector3, size: float = 1.0) -> MeshInstance3D:
	return _place_mesh(parent, ConquestArt.model(id), point, size)

func add_mesh(parent: Node3D, id: String, point: Vector3, size: float = 1.0) -> MeshInstance3D:
	return _place_mesh(parent, FieldAssets.mesh(id), point, size)

func _place_mesh(parent: Node3D, mesh: Mesh, point: Vector3, size: float) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = point
	item.scale = Vector3.ONE * size
	parent.add_child(item)
	return item
