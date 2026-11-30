class_name ConquestTerrainAdapter
extends TerrainBoard
## Reuses sculpted ground, lighting and meshes without creating an old-mode mission.

const ANCHORS := {
	"farm": Vector2(-7.8, 1.7), "warehouse": Vector2(6.7, 2.0),
	"lumber": Vector2(-8.2, -3.8), "barracks": Vector2(4.5, -3.4),
	"workshop": Vector2(8.9, -1.4), "office": Vector2(-4.2, -4.3),
	"waystation": Vector2(0.5, 4.4), "academy": Vector2(8.6, -4.8),
	"shipyard": Vector2(8.8, 5.2), "overseas_warehouse": Vector2(4.2, 5.8),
	"basic_material": Vector2(-9.6, 5.6)
}
const STRUCTURES := {"farm":"tent", "warehouse":"tent", "lumber":"tree",
	"barracks":"tent", "workshop":"tower", "office":"tower", "waystation":"tent",
	"academy":"tower", "shipyard":"ship", "overseas_warehouse":"tent", "basic_material":"stone"}

var camp_view := true
var locations: Dictionary = {}
var structures: Dictionary = {}
var finish_levels: Dictionary = {}

func build_conquest(camp: bool) -> void:
	camp_view = camp
	definition = {"id": "qin_camp" if camp else "qin_battle",
		"nodes": [
			{"id":"farm_road", "pos":[0.11, 0.65], "terrain":"road"},
			{"id":"camp_crossing", "pos":[0.5, 0.67], "terrain":"road"},
			{"id":"warehouse_road", "pos":[0.835, 0.67], "terrain":"road"},
			{"id":"quartermaster", "pos":[0.835, 0.28], "terrain":"road"}
		] if camp else [],
		"edges": [["farm_road","camp_crossing"],["camp_crossing","warehouse_road"],
			["warehouse_road","quartermaster"]] if camp else []}
	sand = Color("#bfa677") if camp else Color("#a99072")
	rock = Color("#978364")
	green = Color("#7e995b")
	var environment_node := WorldEnvironment.new()
	var light := Environment.new()
	light.background_mode = Environment.BG_COLOR
	light.background_color = Color("#22332d") if camp else Color("#2d2923")
	light.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.ambient_light_color = Color("#f3e4c3")
	light.ambient_light_energy = 0.62
	environment_node.environment = light
	add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-59, -38, 0)
	sun.light_color = Color("#fff0cb")
	sun.light_energy = 1.1
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 23.9
	camera.position = Vector3(1.8, 18.2, 17.0)
	add_child(camera)
	camera.look_at(Vector3(0, -0.15, 0), Vector3.UP)
	camera.current = true

	wooden_base()
	create_ground()
	if camp:
		create_paths()
		for index in range(28):
			var x := -11.0 + (index % 14) * 1.65
			var z := -6.3 if index < 14 else 6.6
			instance("tree", Vector3(x, height_at(x, z), z), 0.52 + (index % 4) * 0.07)
		for row in range(5):
			block(Vector3(-7.6, 0.10, 0.65 - 0.39 * row), Vector3(4.1, 0.09, 0.13), Color("#a0ad58"))
	else:
		for x in [-10.8, 10.8]:
			for z in [-5.8, 5.8]:
				instance("banner", Vector3(x, height_at(x, z), z), 1.15)
		for column in range(3):
			var x := (column - 1) * 5.3
			block(Vector3(x, 0.10, 0), Vector3(0.045, 0.035, 12.0), Color("#c2ae84"))
	flush_static()

func height_at(x: float, z: float) -> float:
	var variation := sin(x * 0.48) * cos(z * 0.37) * (0.085 if camp_view else 0.041)
	return 0.10 + variation

func _process(_delta: float) -> void:
	pass

func facility_point(id: String) -> Vector3:
	return locations.get(id, Vector3(0, height_at(0, 0), 0))

func sync_facilities(facilities: Array, names: Dictionary) -> void:
	var type_counts := {}
	var active := {}
	for facility in facilities:
		active[facility.id] = true
		var type: String = facility.type
		var order := int(type_counts.get(type, 0))
		type_counts[type] = order + 1
		var id: String = facility.id
		if not locations.has(id):
			var point: Vector2 = ANCHORS.get(type, Vector2(-2.8, -3.2))
			if order > 0:
				point = Vector2(-4.3 + float((order - 1) % 4) * 2.65,
					-0.65 + float(floori((order - 1) / 4.0)) * 2.4)
			locations[id] = Vector3(point.x, height_at(point.x, point.y), point.y)
		var level := int(facility.level)
		if finish_levels.get(id) == level:
			continue
		if structures.has(id):
			structures[id].queue_free()
		var scene := Node3D.new()
		scene.position = facility_point(id)
		add_child(scene)
		structures[id] = scene
		finish_levels[id] = level
		var building := add_mesh(scene, STRUCTURES.get(type, "tent"), Vector3.ZERO,
			1.0 + 0.18 * (level - 1))
		building.rotation.y = -0.25
		for number in range(2 + level):
			add_mesh(scene, "sack" if type in ["farm", "warehouse"] else "crate",
				Vector3(-0.75 + 0.5 * number, 0, 0.9), 0.72)
		var title := Label3D.new()
		title.font = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
		title.text = names.get(type, type)
		title.modulate = Color("#fff0cc")
		title.pixel_size = 0.0075
		title.font_size = 54
		title.outline_size = 13
		title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		title.no_depth_test = true
		title.position = Vector3(0, 2.0, 0)
		scene.add_child(title)
	for id in structures.keys():
		if not active.has(id):
			structures[id].queue_free()
			structures.erase(id)
			locations.erase(id)
			finish_levels.erase(id)

func add_mesh(parent: Node3D, id: String, point: Vector3, size: float = 1.0) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = FieldAssets.mesh(id)
	item.position = point
	item.scale = Vector3.ONE * size
	parent.add_child(item)
	return item
