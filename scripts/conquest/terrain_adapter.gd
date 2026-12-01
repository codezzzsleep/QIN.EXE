class_name ConquestTerrainAdapter
extends TerrainBoard
## Landscape, building positions and the shared delivery route for Conquest.

const CAMP_ZOOM := 15.8
const BATTLE_ZOOM := 15.4
const GRAIN = preload("res://assets/conquest/ground_grain.webp")
const GROUND_SHADER = preload("res://shaders/conquest_ground.gdshader")
const WATER_SHADER = preload("res://shaders/conquest_water.gdshader")
const HOME_CAMERA := Vector3(7.2, 20.5, 25.0)
const COURT := Vector3(0.10, 0.12, 9.68)
const COURT_SEATS := {
	"clan": Vector3(-2.42, 0.45, 0.08), "marshal": Vector3(2.42, 0.45, 0.08),
	"clerk": Vector3(-2.15, 0.45, 1.93), "artisan": Vector3(2.22, 0.45, 1.94)
}
const ANCHORS := {
	"farm": Vector2(-5.9, 1.50), "warehouse": Vector2(5.45, 1.55),
	"lumber": Vector2(-8.6, -2.75), "barracks": Vector2(0.3, -2.05),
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
var _standard: MeshInstance3D
var _fortification: MeshInstance3D
var _shadow_mesh: PlaneMesh
var _road_material: ShaderMaterial
var _ground_material: ShaderMaterial
var _victory_view := false
var _captured_outpost: MeshInstance3D
var _hostile_standards: Array[MeshInstance3D] = []
var ruler: Node3D
var _farmers: Array[Node3D] = []
var _ambient_time := 0.0
var _warehouse_view: Node3D
var _warehouse_roof: Node3D
var _stock_display: Dictionary = {}
var _store_models := {}
var _court_bow := 0.0
var court_officials: Dictionary = {}
var _court_focus := ""

func build_conquest(camp: bool, own_camera := true) -> void:
	camp_view = camp
	if own_camera:
		_build_camera()
	_ground_material = ShaderMaterial.new()
	_ground_material.shader = GROUND_SHADER
	_ground_material.set_shader_parameter("grain", GRAIN)
	_ground_material.set_shader_parameter("blend_frontier", not own_camera)
	_road_material = _ground_material.duplicate()
	_road_material.set_shader_parameter("road", true)
	_landscape()
	if camp:
		_camp_landmarks()
	else:
		_battle_landmarks()
	flush_static()

func _build_camera() -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#506f60") if camp_view else Color("#73634d")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#eaf2f1")
	environment.ambient_light_energy = 0.67
	environment_node.environment = environment
	add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -37, 0)
	sun.light_color = Color("#fff2d6")
	sun.light_energy = 1.08
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMP_ZOOM if camp_view else BATTLE_ZOOM
	camera.far = 85.0
	add_child(camera)
	set_view(Vector3.ZERO)
	camera.current = true

func set_view(pan: Vector3) -> void:
	var focus := Vector3(-0.55, 0.0, 1.15) if camp_view else Vector3(0, 0, 0.45)
	var viewpoint := HOME_CAMERA if camp_view else Vector3(3.2, 21.0, 23.5)
	if _victory_view:
		focus = Vector3(-0.23, 0, -2.36)
		viewpoint = Vector3(7.8, 16.85, 21.0)
	camera.position = viewpoint + pan
	camera.look_at(focus + pan, Vector3.UP)

func show_victory(won: bool, pan: Vector3) -> void:
	if _victory_view != won:
		_victory_view = won
		if is_instance_valid(camera):
			camera.size = 13.1 if won else BATTLE_ZOOM
			set_view(pan)
	if is_instance_valid(_standard):
		_standard.visible = won
	if is_instance_valid(_fortification):
		_fortification.visible = not won
	for flag in _hostile_standards:
		flag.visible = not won
	if won and not is_instance_valid(_standard):
		var point := Vector3(0.70, height_at(0.70, -2.78), -2.78)
		_standard = _art_object(self, "victory_standard", point, 1.24)
		var palisade := Vector3(2.72, height_at(2.72, -5.85), -5.85)
		_captured_outpost = _art_object(self, "captured_outpost", palisade, 1.02)
	if is_instance_valid(_captured_outpost):
		_captured_outpost.visible = won

func _river_center(x: float) -> float:
	return royal_river(x)

static func royal_river(x: float) -> float:
	return -7.6 + 1.64 * sin(x * 0.15 + 0.37) + x * 0.061

func height_at(x: float, z: float) -> float:
	var plains := 0.10 + sin(x * 0.47) * cos(z * 0.45) * 0.077
	if camp_view:
		var bank := absf(z - _river_center(x))
		var rim := smoothstep(2.31, 3.41, bank)
		var ridge := (0.32 + 0.47 * sin(x * 0.25 + 1.1) + 0.32 * cos(x * 0.65))
		return lerpf(-1.08, plains, rim) + smoothstep(3.9, 12.5, bank) * ridge * float(z < _river_center(x))
	var hills := smoothstep(6.8, 16.0, absf(x)) * (1.06 + 0.65 * sin(z * 0.31 + x))
	return plains + hills

func _terrain_color(x: float, z: float) -> Color:
	var variation := sin(x * 0.38 + z * 0.61) * cos(z * 0.43) * 0.16
	var tone := 0.50 + variation + sin(x * 0.64 - z * 0.57) * 0.074
	var meadow := Color("#527340").lerp(Color("#a4ab62"), tone)
	if not camp_view:
		var clearing := (1.0 - smoothstep(3.5, 8.9, absf(x))) * 0.65
		var patches := smoothstep(0.15, 0.74, 0.5 + sin(z * 0.47 + x * 0.38) * cos(x * 0.33) * 0.46)
		var field := meadow.lerp(Color("#b9a47a"), clearing * (0.37 + patches * 0.63))
		field.a = clearing * 0.81
		return field
	var bank := absf(z - _river_center(x))
	var verge := smoothstep(2.83, 4.25, bank + sin(x * 0.88) * 0.22)
	var soil := Color("#95876a").lerp(Color("#c4af85"), smoothstep(2.4, 3.3, bank))
	var terrace := 1.0 - smoothstep(3.4, 8.0, Vector2(x * 0.87, z).length())
	var ground := soil.lerp(meadow.lerp(Color("#a7a26c"), terrace * 0.46), verge)
	ground.a = (1.0 - verge) * 0.81
	return ground

func _landscape() -> void:
	var land := SurfaceTool.new()
	land.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 1 if camp_view else 2
	for x in range(-32, 32, step):
		for z in range(-24, 20, step):
			for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var px: float = x + corner.x * step
				var pz: float = z + corner.y * step
				land.set_color(_terrain_color(px, pz))
				land.add_vertex(Vector3(px, height_at(px, pz), pz))
	land.generate_normals()
	land.index()
	var ground := MeshInstance3D.new()
	ground.mesh = land.commit()
	ground.material_override = _ground_material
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
			var z: float = _river_center(x) + (corner.y - 0.5) * 6.60
			stream.set_uv(Vector2((x + 32.0) / 64.0, corner.y))
			stream.set_normal(Vector3.UP)
			stream.add_vertex(Vector3(x, -0.125, z))
	var water := MeshInstance3D.new()
	water.mesh = stream.commit()
	var shade := ShaderMaterial.new()
	shade.shader = WATER_SHADER
	shade.set_shader_parameter("grain", GRAIN)
	water.material_override = shade
	add_child(water)

func _camp_landmarks() -> void:
	var road: Array[Vector3] = []
	for x in range(-17, 16):
		road.append(Vector3(x, 0, _road_z(x)))
	_draw_road(road, 1.20)
	for id in ["farm", "warehouse", "barracks", "lumber", "workshop"]:
		var at := plot_point(id)
		_draw_road([at + Vector3(0, 0, 0.77), Vector3(at.x, 0, _road_z(at.x) + 0.04)], 0.61)
	_draw_road([COURT + Vector3(0, 0, 2.67), COURT + Vector3(3.9, 0, 1.67),
		Vector3(4.0, 0, _road_z(4.0))], 0.47)
	var bridge_x := 9.55
	var crossing := _river_center(bridge_x)
	_draw_road([Vector3(bridge_x, 0, crossing + 3.27), Vector3(bridge_x + 0.9, 0, _road_z(bridge_x))], 0.84)
	_art_object(self, "bridge", Vector3(bridge_x, 0.04, crossing))
	var dock_x := 3.25
	var dock_bank := _river_center(dock_x)
	_art_object(self, "landing", Vector3(dock_x, 0.03, dock_bank + 2.80))
	_art_object(self, "skiff", Vector3(dock_x + 0.83, -0.123, dock_bank + 1.82), 0.88).rotation.y = -0.46
	var escarpment := Vector3(-7.8, 0, _river_center(-7.8) - 4.47)
	escarpment.y = height_at(escarpment.x, escarpment.z)
	_art_object(self, "watchtower", escarpment, 1.12)
	add_contact(self, escarpment, Vector2(2.05, 1.8))

	var trees: Array[Transform3D] = []
	var autumn: Array[Transform3D] = []
	var pines: Array[Transform3D] = []
	var reeds: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	var random := RandomNumberGenerator.new()
	random.seed = 230
	for i in range(76):
		var x := random.randf_range(-20.0, 20.0)
		var z := _river_center(x) - random.randf_range(3.7, 11.0)
		if i % 4 == 0:
			x = random.randf_range(9.7, 19.0) * (-1.0 if i % 8 == 0 else 1.0)
			z = random.randf_range(0.05, 11.1)
		if Vector2(x - bridge_x, z - crossing).length() < 4.15 or Vector2(x - escarpment.x, z - escarpment.z).length() < 2.3:
			continue
		var placement := _scatter(x, z, random.randf_range(0.72, 1.68), random.randf_range(0.0, TAU))
		if i % 5 == 0:
			autumn.append(placement)
		elif i % 4 == 2:
			pines.append(placement)
		else:
			trees.append(placement)
	for i in range(56):
		var x := random.randf_range(-17.0, 16.0)
		var bank := _river_center(x) + (3.35 + random.randf_range(-0.2, 0.64)) * (-1.0 if i % 3 == 0 else 1.0)
		if absf(x - bridge_x) > 1.45:
			reeds.append(_scatter(x, bank, random.randf_range(0.45, 1.13), random.randf_range(0, TAU)))
		if i % 2 == 0:
			var z := (7.9 + random.randf_range(-0.64, 2.38)) if i % 4 == 0 else bank + random.randf_range(0.04, 0.78)
			stones.append(_scatter(x, z, random.randf_range(0.33, 1.22), random.randf_range(0, TAU)))
	_art_batch("copse", trees)
	_art_batch("autumn_tree", autumn)
	_art_batch("pine", pines)
	_art_batch("reeds", reeds)
	_art_batch("river_stone", stones)
	for x in [-8.9, -4.1, 1.7, 7.1]:
		var z := 8.35 + sin(x * 0.39) * 0.48
		_art_object(self, "reeds", Vector3(x, height_at(x, z), z), 1.35)
	_art_object(self, "pine", Vector3(-8.90, height_at(-8.90, 7.6), 7.6), 1.27)
	_art_object(self, "autumn_tree", Vector3(7.87, height_at(7.87, 7.55), 7.55), 1.34)
	_site = Node3D.new()
	_site.position = plot_point("barracks")
	add_child(_site)
	_art_object(_site, "site", Vector3.ZERO)
	add_contact(_site, Vector3.ZERO, Vector2(1.72, 1.12))
	_art_object(self, "court", COURT)
	ruler = _art_object(self, "king", COURT + Vector3(0.0, 0.77, -1.27), 1.16)
	for id in COURT_SEATS:
		var seat: Vector3 = COURT_SEATS[id]
		var official := _art_object(self, id, COURT + seat, 0.94)
		official.rotation.y = _court_facing(seat)
		court_officials[id] = official
	_art_object(self, "qin_standard", COURT + Vector3(3.20, 0.45, -0.88), 0.69)

func _scatter(x: float, z: float, scale_value: float, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_value),
		Vector3(x, height_at(x, z), z))

func _battle_landmarks() -> void:
	var tracks: Array[Vector3] = []
	for z in range(-15, 14):
		tracks.append(Vector3(-2.25 + sin(z * 0.19) * 2.6, 0, z))
	_draw_road(tracks, 0.63)
	var trees: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	var reeds: Array[Transform3D] = []
	var random := RandomNumberGenerator.new()
	random.seed = 221
	for index in range(44):
		var side := -1.0 if index % 2 == 0 else 1.0
		var x := random.randf_range(8.3, 15.4) * side
		var z := random.randf_range(-12.0, 10.2)
		var yaw := random.randf_range(0, TAU)
		if index % 3 == 0:
			trees.append(_scatter(x, z, random.randf_range(0.59, 1.39), yaw))
		stones.append(_scatter(x - 0.74 * side, z, random.randf_range(0.55, 1.35), yaw))
		reeds.append(_scatter(x - 1.38 * side, z + 0.5, random.randf_range(0.55, 1.10), yaw))
	_art_batch("copse", trees)
	_art_batch("river_stone", stones)
	_art_batch("reeds", reeds)
	_art_object(self, "pine", Vector3(8.01, height_at(8.01, 7.0), 7.0), 1.13)
	_art_object(self, "autumn_tree", Vector3(-8.25, height_at(-8.25, 6.90), 6.90), 1.30)
	for x in [-7.45, 7.45]:
		_hostile_standards.append(_art_object(self, "han_standard",
			Vector3(x, height_at(x, -5.3), -5.3), 0.80))
		_art_object(self, "qin_standard", Vector3(x, height_at(x, 5.8), 5.8), 0.80)
	_fortification = _art_object(self, "palisade", Vector3(0, height_at(0, -9.0), -9.0), 1.30)
	add_contact(self, _fortification.position, Vector2(5.75, 1.03))

func configure_battle(node: Dictionary, gate_alive: bool, stage: String) -> void:
	var tints := {"W1": Color("#ced8db"), "W2": Color("#bdcfad"), "W3": Color("#dfbc8d"),
		"W4": Color("#dfd8af"), "W5": Color("#bdd6b3"), "W6": Color("#b4c98b")}
	_ground_material.set_shader_parameter("region_tint", tints.get(stage.left(2), Color.WHITE))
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
		var z := 3.25 if slot.begins_with("F") else 6.0
		var position := Vector3(x - 1.58, height_at(x - 1.58, z), z)
		if feature.get("effect") == "forest":
			_art_object(_cover, "copse", position, 0.90)
		else:
			add_mesh(_cover, "stone", position, 0.85)

func set_battle_detail(compact: bool) -> void:
	_ground_material.set_shader_parameter("fine_detail", not compact)
	_road_material.set_shader_parameter("fine_detail", not compact)

func set_gate_open(open: bool) -> void:
	if is_instance_valid(_gate):
		_gate.visible = not open

func _road_z(x: float) -> float:
	return 4.87 + sin(x * 0.28 + 0.42) * 0.63

func _draw_road(points: Array[Vector3], half_width: float) -> void:
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	var traveled := 0.0
	for segment in range(points.size() - 1):
		var a := points[segment]
		var b := points[segment + 1]
		var length := a.distance_to(b)
		var prev := a - points[maxi(segment - 1, 0)]
		var next := points[mini(segment + 2, points.size() - 1)] - b
		var tangent_a := (b - a).normalized() + prev.normalized()
		var tangent_b := (b - a).normalized() + next.normalized()
		var across_a := Vector3(tangent_a.z, 0, -tangent_a.x).normalized() * half_width
		var across_b := Vector3(tangent_b.z, 0, -tangent_b.x).normalized() * half_width
		var edge := [a - across_a, a + across_a, b - across_b, b + across_b]
		for corner in [0, 1, 2, 1, 3, 2]:
			var point: Vector3 = edge[corner]
			point.y = height_at(point.x, point.z) + 0.036
			var y := traveled + (length if corner >= 2 else 0.0)
			ribbon.set_uv(Vector2(-1 if corner % 2 == 0 else 1, y))
			ribbon.set_color(Color("#bc9d70"))
			ribbon.set_normal(Vector3.UP)
			ribbon.add_vertex(point)
		traveled += length
	var road := MeshInstance3D.new()
	road.mesh = ribbon.commit()
	road.material_override = _road_material
	add_child(road)

func _process(delta: float) -> void:
	if not camp_view or not visible:
		return
	_ambient_time += delta
	_court_bow = maxf(0.0, _court_bow - delta)
	for index in range(_farmers.size() - 1, -1, -1):
		var hand: Node3D = _farmers[index]
		if not is_instance_valid(hand):
			_farmers.remove_at(index)
			continue
		var beat := _ambient_time * 2.45 + index * 1.9
		var base: Vector3 = hand.get_meta("plot_start")
		hand.position = base + Vector3(sin(beat * 0.15) * 0.42, 0, sin(beat * 0.23) * 0.21)
		hand.rotation.x = -0.20 - 0.21 * sin(beat)
		hand.rotation.z = sin(beat) * 0.095
	for id in court_officials:
		var official: Node3D = court_officials[id]
		var seat: Vector3 = COURT_SEATS[id]
		var focused: bool = id == _court_focus
		var at := seat
		if focused:
			at.x *= 0.83
		official.position = official.position.lerp(COURT + at, minf(delta * 7.0, 1.0))
		official.rotation.y = lerp_angle(official.rotation.y, _court_facing(seat) + (0.23 * signf(seat.x) if focused else 0.0),
			minf(delta * 6.0, 1.0))
		official.rotation.x = sin(_ambient_time * 1.05 + seat.x) * 0.026
		if focused or _court_focus.is_empty() and id == "clerk":
			official.rotation.x += sin(_court_bow * PI) * 0.32

func _court_facing(seat: Vector3) -> float:
	return PI - signf(seat.x) * (0.68 if seat.z < 0.5 else 0.38)

func focus_official(official: String, bow := false) -> void:
	if _court_focus != official:
		_court_bow = 0.0
	_court_focus = official
	if bow:
		_court_bow = 1.0

func show_stores(open: bool, inventory: Dictionary, capacity: Dictionary) -> void:
	if not is_instance_valid(_warehouse_view):
		return
	_warehouse_view.visible = open
	_warehouse_roof.visible = not open
	if not open:
		return
	for resource in _store_models:
		var goods: Array = _store_models[resource]
		var amount := int(inventory.get(resource, 0))
		var cap := int(capacity.get(resource, 100))
		var visible_lots := clampi(ceili(float(amount) * goods.size() / float(maxi(cap, 1))), 0, goods.size())
		for index in range(goods.size()):
			goods[index].visible = index < visible_lots

func _add_stores(scene: Node3D, scale_value: float) -> void:
	_warehouse_view = Node3D.new()
	scene.add_child(_warehouse_view)
	_warehouse_view.scale = Vector3.ONE * scale_value
	_art_object(_warehouse_view, "warehouse_open", Vector3.ZERO)
	_store_models.clear()
	var kinds := {"food": "grain_lot", "material": "timber_lot", "money": "coin_lot", "supplies": "arms_lot"}
	var positions := {"food": Vector2(-1.42, -0.74), "material": Vector2(0.66, -0.80),
		"money": Vector2(-1.42, 0.82), "supplies": Vector2(0.66, 0.82)}
	for resource in kinds:
		var point: Vector2 = positions[resource]
		var goods: Array[Node3D] = []
		for index in range(4):
			var at := Vector3(point.x + (index % 2) * 0.71, 0.31, point.y + (index / 2) * 0.46)
			goods.append(_art_object(_warehouse_view, kinds[resource], at, 0.89))
		_store_models[resource] = goods
	_warehouse_view.hide()

func plot_point(type: String) -> Vector3:
	var point: Vector2 = ANCHORS.get(type, Vector2(-2.6, -2.3))
	return Vector3(point.x, height_at(point.x, point.y), point.y)

func facility_point(id: String) -> Vector3:
	return locations.get(id, Vector3(0, height_at(0, 0), 0))

func delivery_waypoints(from_id: String, to_id: String) -> Array[Vector3]:
	var from := facility_point(from_id)
	var to := facility_point(to_id)
	var direction := signf(to.x - from.x)
	var from_z := _road_z(from.x)
	var to_z := _road_z(to.x)
	var points: Array[Vector3] = []
	var route_points := [Vector2(from.x, from.z + 2.15), Vector2(from.x, from_z - 0.45),
		Vector2(from.x + direction * 0.72, from_z)]
	for step in range(1, 12):
		var x := lerpf(from.x, to.x, float(step) / 12.0)
		route_points.append(Vector2(x, _road_z(x)))
	route_points.append(Vector2(to.x - direction * 0.56, to_z))
	route_points.append(Vector2(to.x, to.z + 2.54))
	for point: Vector2 in route_points:
		points.append(Vector3(point.x, height_at(point.x, point.y) + 0.025, point.y))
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
		var building := _art_object(scene, type, Vector3.ZERO, scale_value)
		if type == "warehouse":
			_warehouse_roof = building
			_add_stores(scene, scale_value)
	else:
		var model: String = {"lumber": "tree", "shipyard": "ship", "basic_material": "stone"}.get(type, "tent")
		add_mesh(scene, model, Vector3.ZERO, scale_value)
	var footprint := Vector2(2.78, 2.13) if type == "farm" else Vector2(2.15, 1.70)
	add_contact(scene, Vector3.ZERO, footprint * scale_value)
	if type != "farm" and type != "warehouse":
		for index in range(1 + level):
			var offset := Vector3(-0.84 + index * 0.40, 0.0, 1.15)
			add_mesh(scene, "crate", offset, 0.59).rotation.y = index * 0.27
	if type == "farm":
		for index in range(2):
			var at := Vector3(-0.64 + index * 1.70, 0.22, 0.86 - index * 0.62)
			var hand := _art_object(scene, "farmhand", at, 0.84)
			hand.rotation.y = -0.74 + index * 1.5
			hand.set_meta("plot_start", at)
			_farmers.append(hand)
	if level >= 2:
		_art_object(scene, "stores", Vector3(1.43 * scale_value, 0, 1.25), 0.69 + level * 0.10)
	if level >= 3:
		_art_object(scene, "qin_standard", Vector3(-1.72 * scale_value, 0, 0.95), 0.62)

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

func _art_batch(id: String, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ConquestArt.model(id)
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var group := MultiMeshInstance3D.new()
	group.multimesh = multimesh
	add_child(group)

func add_contact(parent: Node3D, point: Vector3, footprint: Vector2) -> MeshInstance3D:
	if _shadow_mesh == null:
		_shadow_mesh = PlaneMesh.new()
		_shadow_mesh.size = Vector2(2, 2)
		var shader := Shader.new()
		shader.code = """
			shader_type spatial;
			render_mode unshaded, shadows_disabled, depth_draw_never;
			void fragment() {
				vec2 d = abs(UV * 2.0 - 1.0);
				float distance = length(pow(d, vec2(1.4)));
				ALBEDO = vec3(0.12, 0.15, 0.10);
				ALPHA = (1.0 - smoothstep(0.24, 0.97, distance)) * 0.37;
			}
		"""
		var material := ShaderMaterial.new()
		material.shader = shader
		_shadow_mesh.material = material
	var patch := _place_mesh(parent, _shadow_mesh, point + Vector3(0.20, 0.050, 0.19), 1.0)
	patch.scale = Vector3(footprint.x, 1.0, footprint.y)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return patch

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
