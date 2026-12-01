class_name ConquestArt
extends RefCounted
## Original scenery and readable company silhouettes, baked to one surface per design.

const WOOD := Color("#654332")
const DARK_WOOD := Color("#463024")
const STONE := Color("#a09278")
const LACQUER := Color("#823e32")
const TILE := Color("#3e5356")
const BRONZE := Color("#c59b54")

static var _meshes: Dictionary = {}
var _surface := SurfaceTool.new()
var _combat_mesh := false
var _compact := false

static func model(kind: String, enemy: bool = false, compact: bool = false) -> ArrayMesh:
	var key := kind + ("_han" if enemy else "") + ("_compact" if compact else "")
	if _meshes.has(key):
		return _meshes[key]
	var artist := ConquestArt.new()
	artist._compact = compact
	artist._surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"farm": artist._farm()
		"warehouse": artist._warehouse()
		"warehouse_open": artist._warehouse_open()
		"court": artist._court()
		"king", "clerk", "marshal", "clan", "artisan": artist._court_figure(kind)
		"grain_lot", "timber_lot", "coin_lot", "arms_lot": artist._stock_lot(kind)
		"barracks": artist._barracks()
		"workshop", "academy", "office", "waystation", "overseas_warehouse": artist._facility(kind)
		"site": artist._site()
		"copse": artist._copse(false)
		"autumn_tree": artist._copse(true)
		"pine": artist._pine()
		"farmhand": artist._farmhand()
		"gate": artist._gate()
		"watchtower": artist._watchtower()
		"bridge": artist._bridge()
		"landing": artist._landing()
		"skiff": artist._skiff()
		"reeds": artist._reeds()
		"river_stone": artist._river_stone()
		"stores": artist._stores(Vector3.ZERO)
		"wagon": artist._wagon()
		"horse": artist._horse(Color("#82553d"))
		"horse_leg": artist._horse_leg()
		"wheel": artist._wheel()
		"palisade": artist._palisade()
		"captured_outpost": artist._captured_outpost()
		"qin_standard", "han_standard", "victory_standard": artist._standard(Vector3.ZERO, kind == "han_standard", kind == "victory_standard")
		"cavalry", "infantry", "archer", "siege": artist._company(kind, enemy)
	artist._surface.index()
	artist._surface.set_material(FieldAssets.surface_material(FieldAssets.MAT_MATTE))
	var mesh := artist._surface.commit()
	_meshes[key] = mesh
	return mesh

func _primitive(mesh: PrimitiveMesh, at: Vector3, paint: Color, basis: Basis = Basis.IDENTITY) -> void:
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var normal_transform := basis.inverse().transposed()
	var color := paint.srgb_to_linear()
	for index in arrays[Mesh.ARRAY_INDEX]:
		_surface.set_color(color)
		_surface.set_normal((normal_transform * normals[index]).normalized())
		_surface.add_vertex(at + basis * vertices[index])

func _box(at: Vector3, size: Vector3, paint: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_primitive(mesh, at, paint)

func _oval(at: Vector3, size: Vector3, paint: Color, yaw: float = 0.0) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 5 if _compact else (6 if _combat_mesh else 8)
	mesh.rings = 1 if _combat_mesh else 3
	mesh.height = 1.0
	_primitive(mesh, at, paint, Basis(Vector3.UP, yaw).scaled(size))

func _rod(a: Vector3, b: Vector3, radius: float, paint: Color, top: float = -1.0) -> void:
	var direction := b - a
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0 else top
	mesh.height = direction.length()
	mesh.radial_segments = 4 if _compact else (5 if _combat_mesh else 7)
	_primitive(mesh, (a + b) / 2.0, paint, Basis(Quaternion(Vector3.UP, direction.normalized())))

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point in [a, b, c, a, c, d]:
		_surface.set_color(paint.srgb_to_linear())
		_surface.set_normal(normal)
		_surface.add_vertex(point)

func _roof(at: Vector3, width: float, depth: float, roof: Color) -> void:
	var ridge := at + Vector3(0, 0.73, 0)
	var overhang := width * 0.54
	_rod(ridge - Vector3(overhang, 0, 0), ridge + Vector3(overhang, 0, 0), 0.095, roof.lightened(0.21))
	for sign_x in [-1, 1]:
		var tip := ridge + Vector3(sign_x * overhang, 0, 0)
		_rod(tip, tip + Vector3(0.20 * sign_x, 0.17, 0), 0.093, roof.lightened(0.18), 0.035)
	for side in [-1, 1]:
		var rows := [Vector2(0.01, 0.71), Vector2(0.22, 0.44), Vector2(0.42, 0.22), Vector2(0.60, 0.115)]
		var courses := ceili(width / 0.17)
		for column in range(courses):
			var x0 := -overhang + 2.0 * overhang * float(column) / courses
			var x1 := -overhang + 2.0 * overhang * float(column + 1) / courses
			var tint := roof.lightened(0.018 + (column * 7 % 5) * 0.021)
			var lift0 := pow(absf(x0) / overhang, 8)
			var lift1 := pow(absf(x1) / overhang, 8)
			for row in range(rows.size() - 1):
				var upper: Vector2 = rows[row]
				var lower: Vector2 = rows[row + 1]
				var a := at + Vector3(x0, upper.y + lift0 * upper.x * 0.29, upper.x * depth * side)
				var b := at + Vector3(x1, upper.y + lift1 * upper.x * 0.29, upper.x * depth * side)
				var c := at + Vector3(x1, lower.y + lift1 * lower.x * 0.29, lower.x * depth * side)
				var d := at + Vector3(x0, lower.y + lift0 * lower.x * 0.29, lower.x * depth * side)
				if side > 0:
					_quad(b, c, d, a, tint.darkened(row * 0.037))
				else:
					_quad(a, d, c, b, tint.darkened(0.13 + row * 0.023))
				_rod(a + Vector3.UP * 0.027, d + Vector3.UP * 0.027, 0.025, tint.lightened(0.12), 0.023)
			var edge := at + Vector3(x0, 0.14 + lift0 * 0.17, 0.60 * depth * side)
			_rod(edge - Vector3(0, 0, side * 0.10), edge + Vector3(0, -0.008, side * 0.025), 0.038, tint.lightened(0.18))
		var rail := at + Vector3(0, 0.088, side * depth * 0.57)
		_rod(rail - Vector3(overhang, 0, 0), rail + Vector3(overhang, 0, 0), 0.066, DARK_WOOD)
		var trim := at + Vector3(0, 0.045, side * depth * 0.51)
		_box(trim, Vector3(width * 1.01, 0.09, 0.11), WOOD)
		for tooth in range(ceili(width / 0.22)):
			var x := -width * 0.50 + tooth * 0.22
			_box(trim + Vector3(x, -0.035, side * 0.09), Vector3(0.082, 0.10, 0.18), WOOD.lightened(0.065))

func _hall(at: Vector3, width: float, depth: float, roof: Color, walls: Color) -> void:
	var wood := WOOD
	var stone := STONE
	_box(at + Vector3(0, 0.12, 0), Vector3(width + 0.36, 0.27, depth + 0.38), stone.darkened(0.15))
	_box(at + Vector3(0, 0.27, 0), Vector3(width + 0.24, 0.095, depth + 0.26), stone.lightened(0.13))
	for i in range(ceili(width / 0.30)):
		var x := -width * 0.50 + i * 0.306
		_box(at + Vector3(x, 0.14, depth * 0.5 + 0.195), Vector3(0.287, 0.18, 0.095),
			stone.lightened((i * 11 % 4) * 0.052))
	_box(at + Vector3(0, 0.73, 0), Vector3(width, 0.88, depth), walls)
	_box(at + Vector3(0, 0.392, depth * 0.506), Vector3(width, 0.19, 0.055), walls.darkened(0.18))
	_box(at + Vector3(0, 1.105, depth * 0.509), Vector3(width * 1.02, 0.118, 0.083), DARK_WOOD)
	for x in [-0.48, 0.0, 0.48]:
		for z in [-0.51, 0.51]:
			_box(at + Vector3(x * width, 0.72, z * depth), Vector3(0.105, 1.04, 0.13), wood)
	_box(at + Vector3(0, 1.16, 0), Vector3(width + 0.15, 0.14, depth + 0.17), wood)
	_box(at + Vector3(0, 0.59, depth * 0.51 + 0.02), Vector3(0.60, 0.74, 0.12), Color("#382e27"))
	for x in [-0.32, 0.32]:
		_box(at + Vector3(x * width, 0.73, depth * 0.51 + 0.045), Vector3(0.34, 0.30, 0.065), Color("#654739"))
		for bar in [-0.10, 0.0, 0.10]:
			_box(at + Vector3(x * width + bar, 0.73, depth * 0.51 + 0.087), Vector3(0.026, 0.26, 0.028), Color("#c49560"))
	for step in range(3):
		_box(at + Vector3(0, 0.04 * (3 - step), depth * 0.63 + step * 0.13),
			Vector3(0.93, 0.08 * (3 - step), 0.17), stone.lightened(float(step) * 0.035))
	for x_sign in [-1, 1]:
		var x_axis := at + Vector3(x_sign * width * 0.48, 0, 0)
		var from := x_axis + Vector3(0, 1.19, depth * 0.49)
		var to := x_axis + Vector3(0, 1.19, -depth * 0.49)
		var top := x_axis + Vector3(0, 1.73, 0)
		if x_sign > 0:
			_quad(to, top, from, from, walls.darkened(0.12))
		else:
			_quad(from, top, to, to, walls.darkened(0.12))
	_roof(at + Vector3(0, 1.23, 0), width + 0.45, depth + 0.48, roof)

func _farm() -> void:
	var soil := Color("#866342")
	_box(Vector3(0, 0.027, 0.06), Vector3(5.46, 0.23, 3.55), soil.darkened(0.29))
	_box(Vector3(0, 0.12, 0.06), Vector3(5.23, 0.14, 3.37), soil)
	_box(Vector3(0, 0.213, 0.03), Vector3(0.19, 0.065, 3.35), Color("#c9ab75"))
	for row in range(8):
		var z := -1.44 + row * 0.412
		for half in [-1, 1]:
			var center: float = half * 1.34
			_box(Vector3(center, 0.207, z), Vector3(2.34, 0.065, 0.252), soil.lightened((row % 3) * 0.058))
			for plant in range(10):
				var x := center - 1.07 + plant * 0.23 + sin(float(row * 13 + plant)) * 0.067
				var offset := Vector3(x, 0.221, z + cos(plant * 3.1 + row) * 0.06)
				var height := 0.33 + sin(x * 7.0 + z * 4.5) * 0.091
				var gold := Color("#d7a448").lightened(((plant * 7 + row * 5) % 7) * 0.050)
				_grain(offset, height, gold)
	_hall(Vector3(-1.62, 0, -2.19), 1.38, 0.81, Color("#8c7147"), Color("#d0a878"))
	_rod(Vector3(0.15, 0.09, -2.19), Vector3(0.15, 1.12, -2.19), 0.066, WOOD)
	_rod(Vector3(1.12, 0.09, -2.19), Vector3(1.12, 1.12, -2.19), 0.066, WOOD)
	_rod(Vector3(0.09, 1.08, -2.19), Vector3(1.23, 1.08, -2.19), 0.065, WOOD)
	for i in range(5):
		_grain(Vector3(0.29 + i * 0.174, 0.59, -2.19), 0.42, Color("#dfaf63").darkened((i % 3) * 0.064))
	_fence(Vector3(-2.67, 0, -1.62), Vector3(-2.67, 0, 1.72), 6)
	_fence(Vector3(2.66, 0, -1.62), Vector3(2.66, 0, 1.72), 6)
	_stores(Vector3(1.76, 0.06, 1.91))

func _grain(base: Vector3, height: float, gold: Color) -> void:
	var top := base + Vector3(0.085, height, 0.035)
	_rod(base, top, 0.017, Color("#a29550"), 0.009)
	for side in [-1, 1]:
		var branch := base.lerp(top, 0.49 + side * 0.12)
		_rod(branch, branch + Vector3(side * 0.104, height * 0.28, side * 0.035), 0.023, gold.darkened(0.13), 0.005)
	_rod(top - Vector3(0.016, 0.086, 0), top + Vector3(0.029, 0.09, 0.02), 0.052, gold, 0.012)

func _fence(a: Vector3, b: Vector3, count: int) -> void:
	for i in range(count):
		var foot := a.lerp(b, float(i) / (count - 1))
		_rod(foot, foot + Vector3(0, 0.45, 0), 0.059, WOOD.lightened((i % 3) * 0.05), 0.049)
	for y in [0.19, 0.345]:
		_rod(a + Vector3.UP * y, b + Vector3.UP * y, 0.041, Color("#9a744d"))

func _warehouse() -> void:
	_box(Vector3(0, 0.066, 0.36), Vector3(4.10, 0.15, 2.95), STONE.darkened(0.16))
	_hall(Vector3(0, 0.12, -0.19), 3.08, 1.75, TILE, Color("#dfbb83"))
	_hall(Vector3(0.03, 1.66, -0.21), 1.62, 0.87, TILE.darkened(0.12), Color("#b68f61"))
	_box(Vector3(0, 1.25, 0.84), Vector3(0.77, 0.24, 0.14), LACQUER.darkened(0.30))
	_box(Vector3(0, 1.25, 0.921), Vector3(0.63, 0.045, 0.036), BRONZE)
	_stores(Vector3(-1.29, 0.16, 1.43))
	_stores(Vector3(1.32, 0.16, 1.34))
	_fence(Vector3(-2.03, 0.10, -1.08), Vector3(-2.03, 0.10, 1.76), 5)
	_fence(Vector3(2.03, 0.10, -1.08), Vector3(2.03, 0.10, 1.76), 5)

func _warehouse_open() -> void:
	_box(Vector3(0, 0.14, 0), Vector3(4.35, 0.28, 3.42), WOOD.lightened(0.16))
	_box(Vector3(0, 0.43, -1.64), Vector3(4.32, 0.58, 0.19), STONE)
	for side in [-1, 1]:
		_box(Vector3(side * 2.12, 0.39, -0.12), Vector3(0.18, 0.53, 3.1), STONE.darkened(0.10))
		_box(Vector3(side * 1.12, 0.29, 0.03), Vector3(1.9, 0.11, 0.06), BRONZE.darkened(0.4))
	_box(Vector3(0, 0.29, 0.02), Vector3(0.07, 0.11, 3.15), BRONZE.darkened(0.4))

func _stock_lot(kind: String) -> void:
	match kind:
		"grain_lot":
			for row in range(2):
				for col in range(2):
					_oval(Vector3((col - 0.5) * 0.26, 0.13, (row - 0.5) * 0.28),
						Vector3(0.29, 0.25, 0.31), Color("#d7b17b").darkened(row * 0.12), col)
		"timber_lot":
			for item in range(5):
				_box(Vector3(0.0, 0.14 + (item % 2) * 0.11, (item - 2) * 0.13),
					Vector3(0.67, 0.13, 0.13), WOOD.lightened(item * 0.045))
		"coin_lot":
			_crate(Vector3.ZERO, 0.48)
			for index in range(5):
				_rod(Vector3((index - 2) * 0.087, 0.36, 0), Vector3((index - 2) * 0.087, 0.42, 0),
					0.066, BRONZE.lightened(0.16))
		"arms_lot":
			_crate(Vector3.ZERO, 0.60)
			for index in range(4):
				var x := (index - 1.5) * 0.137
				_rod(Vector3(x, 0.48, 0.44), Vector3(x, 0.49, -0.45), 0.024, WOOD.lightened(0.30))
				_rod(Vector3(x, 0.49, -0.35), Vector3(x, 0.49, -0.54), 0.065, Color("#76827b"), 0.009)

func _court() -> void:
	var floor_tone := Color("#958674")
	_box(Vector3(0, 0.18, 0.08), Vector3(8.42, 0.34, 5.46), floor_tone.darkened(0.17))
	_box(Vector3(0, 0.39, 0.06), Vector3(8.14, 0.085, 5.21), floor_tone)
	for i in range(8):
		_box(Vector3(-3.2 + i * 0.91, 0.439, 0.14), Vector3(0.024, 0.031, 5.0), floor_tone.darkened(0.25))
	for z in [-2.59, 0.1, 2.63]:
		_box(Vector3(0, 0.44, z), Vector3(8.14, 0.052, 0.09), floor_tone.lightened(0.21))
	_hall(Vector3(0, 0.36, -2.52), 7.65, 1.58, TILE.darkened(0.35), Color("#b68a64"))
	for side in [-1, 1]:
		var x: float = side * 3.71
		_rod(Vector3(x, 0.40, -1.44), Vector3(x, 2.28, -1.44), 0.137, LACQUER)
		_rod(Vector3(x, 0.42, 1.77), Vector3(x, 1.01, 1.77), 0.066, BRONZE)
		_oval(Vector3(x, 0.97, 1.77), Vector3(0.33, 0.22, 0.33), BRONZE)
		_oval(Vector3(x, 1.10, 1.77), Vector3(0.115, 0.28, 0.115), Color("#f9c06a"))
		for z in [0.08, 1.93]:
			_box(Vector3(side * 2.29, 0.448, z), Vector3(1.91, 0.043, 0.98), Color("#706a51"))
	_box(Vector3(0, 0.449, 0.50), Vector3(1.74, 0.047, 3.64), LACQUER.darkened(0.18))
	for x in [-0.83, 0.83]:
		_box(Vector3(x, 0.468, 0.50), Vector3(0.035, 0.02, 3.61), BRONZE.darkened(0.25))
	_box(Vector3(0, 0.57, -1.04), Vector3(2.65, 0.34, 1.05), WOOD.darkened(0.28))
	_box(Vector3(0, 0.82, -0.76), Vector3(1.66, 0.20, 0.70), LACQUER.darkened(0.23))
	_box(Vector3(0, 0.927, -0.75), Vector3(1.65, 0.037, 0.66), BRONZE.darkened(0.22))
	for strip in range(7):
		_box(Vector3(-0.35 + strip * 0.091, 0.96, -0.77), Vector3(0.084, 0.029, 0.33),
			Color("#dec586").darkened((strip % 3) * 0.071))
	for step in range(3):
		_box(Vector3(0, 0.28 - step * 0.083, 2.63 + step * 0.25),
			Vector3(2.42, 0.17, 0.34), STONE.lightened(step * 0.08))

func _court_figure(kind: String) -> void:
	var king := kind == "king"
	var silk: Color = {"king": Color("#212929"), "clerk": Color("#527579"),
		"marshal": Color("#783f36"), "clan": Color("#68617e"), "artisan": Color("#6a7050")}[kind]
	var trim: Color = BRONZE if king else silk.lightened(0.21)
	if kind == "clan":
		trim = Color("#d0c199")
	var skin := Color("#c89b79")
	_rod(Vector3(0, 0.05, 0), Vector3(0, 0.65, -0.02), 0.37, silk.darkened(0.09), 0.21)
	_rod(Vector3(0, 0.62, 0), Vector3(0, 1.22, -0.02), 0.28, silk, 0.25)
	_rod(Vector3(0, 0.52, 0), Vector3(0, 0.62, 0), 0.292, trim)
	_oval(Vector3(0, 1.40, 0.015), Vector3(0.36, 0.42, 0.34), skin)
	_oval(Vector3(0.0, 1.33, 0.137), Vector3(0.23, 0.16, 0.085), Color("#4b3730"))
	for side in [-1, 1]:
		_rod(Vector3(side * 0.22, 1.18, 0), Vector3(side * 0.34, 0.82, 0.27), 0.161, silk, 0.113)
		_oval(Vector3(side * 0.21, 0.87, 0.33), Vector3(0.16, 0.145, 0.13), skin)
		_rod(Vector3(side * 0.016, 1.17, 0.23), Vector3(side * 0.19, 0.69, 0.20), 0.032, trim)
	_rod(Vector3(0, 1.57, -0.02), Vector3(0, 1.83 if king or kind == "clan" else 1.71, -0.045),
		0.172, Color("#282522"), 0.138)
	if king:
		_box(Vector3(0, 1.81, 0.02), Vector3(0.46, 0.065, 0.55), Color("#34332d"))
		_box(Vector3(0, 1.813, 0.29), Vector3(0.45, 0.035, 0.042), trim)
	elif kind == "marshal":
		for z in [-0.21, 0.17]:
			_box(Vector3(0.0, 0.98, z), Vector3(0.51, 0.34, 0.16), Color("#49423d"))
		_rod(Vector3(0.34, 0.38, 0.02), Vector3(0.33, 1.09, 0.12), 0.035, BRONZE)
	elif kind == "artisan":
		_box(Vector3(0, 0.87, 0.34), Vector3(0.45, 0.055, 0.31), WOOD.lightened(0.45))
		_box(Vector3(0, 0.905, 0.28), Vector3(0.43, 0.018, 0.022), BRONZE)
	else:
		_box(Vector3(0, 0.88, 0.36), Vector3(0.30, 0.045, 0.30), Color("#c4ad74"))

func _stores(at: Vector3) -> void:
	for i in range(4):
		var bag := at + Vector3((i % 2 - 0.5) * 0.36, 0.18 + floori(float(i) / 2.0) * 0.17, (i % 2 - 0.5) * 0.34)
		_oval(bag, Vector3(0.44, 0.32, 0.62), Color("#d6b17a").lightened(i * 0.043), 0.35 + i * 0.61)
		_rod(bag + Vector3(0, 0.07, 0.16), bag + Vector3(0.06, 0.11, 0.26), 0.044, WOOD.lightened(0.17))
	for x in [-0.46, 0.43]:
		_crate(at + Vector3(x, 0, -0.43), 0.46)

func _crate(at: Vector3, size: float) -> void:
	_box(at + Vector3.UP * size * 0.41, Vector3(size, size * 0.78, size), WOOD.lightened(0.18))
	for side in [-1, 1]:
		_box(at + Vector3(side * size * 0.39, size * 0.44, 0), Vector3(size * 0.15, size * 0.88, size * 1.04), DARK_WOOD)
		_box(at + Vector3(0, size * (0.43 + side * 0.33), size * 0.503), Vector3(size, size * 0.08, 0.065), WOOD.lightened(0.26))

func _facility(kind: String) -> void:
	match kind:
		"workshop":
			_hall(Vector3(-0.42, 0, -0.14), 2.08, 1.52, Color("#725043"), Color("#c2996e"))
			_roof(Vector3(1.11, 1.28, 0.30), 1.38, 1.25, Color("#875d44"))
			for x in [0.62, 1.61]:
				_box(Vector3(x, 0.63, 0.94), Vector3(0.13, 1.26, 0.13), WOOD)
			_box(Vector3(1.20, 0.30, 0.55), Vector3(0.64, 0.61, 0.85), STONE.darkened(0.22))
			_box(Vector3(1.37, 0.79, -0.46), Vector3(0.36, 1.57, 0.39), Color("#817365"))
			_crate(Vector3(1.58, 0, 1.26), 0.49)
		"academy":
			_hall(Vector3.ZERO, 2.38, 1.63, Color("#405c60"), Color("#e3c097"))
			_roof(Vector3(0, 1.85, 0), 1.68, 1.22, TILE.darkened(0.12))
		"overseas_warehouse":
			_warehouse()
		"office", "waystation":
			_hall(Vector3.ZERO, 2.26, 1.40, TILE, Color("#bb946f"))
			_standard(Vector3(-1.25, 0, 0.49), false)

func _barracks() -> void:
	_box(Vector3(0, 0.063, 0.42), Vector3(4.28, 0.14, 3.21), Color("#887359"))
	_hall(Vector3(0, 0.09, -0.48), 3.15, 1.58, Color("#764a42"), Color("#c6a176"))
	_roof(Vector3(0, 1.46, 0.84), 1.36, 0.82, TILE)
	for x in [-1.88, 1.88]:
		_fence(Vector3(x, 0.08, -1.14), Vector3(x, 0.08, 1.93), 7)
		_standard(Vector3(x * 0.79, 0.10, 1.08), false, false, 0.71)
	for i in range(4):
		var x := -0.76 + i * 0.22
		_rod(Vector3(x, 0.1, 1.42), Vector3(x + 0.18, 1.38, 1.27), 0.033, WOOD)
		_rod(Vector3(x + 0.18, 1.32, 1.27), Vector3(x + 0.21, 1.53, 1.24), 0.062, BRONZE, 0.007)
	for i in range(3):
		_box(Vector3(0.88 + i * 0.22, 0.39, 1.27), Vector3(0.39, 0.63, 0.18), LACQUER.darkened(i * 0.048))

func _site() -> void:
	_box(Vector3(0, 0.022, 0), Vector3(3.63, 0.10, 2.62), Color("#a58860"))
	for x in [-1.72, 1.72]:
		_fence(Vector3(x, 0, -1.18), Vector3(x, 0, 1.14), 5)
	for i in range(6):
		var x := -1.47 + i * 0.58
		_box(Vector3(x, 0.11, -1.09), Vector3(0.47, 0.18, 0.28), STONE.darkened((i % 3) * 0.12))
	for z in [-0.15, 0.17, 0.44]:
		_rod(Vector3(-0.98, 0.16, z), Vector3(0.43, 0.16, z + 0.08), 0.14, WOOD.lightened(0.12))
		_rod(Vector3(0.43, 0.16, z + 0.08), Vector3(0.46, 0.16, z + 0.082), 0.105, STONE)

func _copse(autumn: bool) -> void:
	var foliage := [Color("#2f513a"), Color("#4f713f"), Color("#658445"), Color("#829a53"), Color("#95a75c")]
	if autumn:
		foliage = [Color("#76633a"), Color("#a17038"), Color("#b18442"), Color("#c89950"), Color("#d1ac5f")]
	_rod(Vector3.ZERO, Vector3(-0.09, 1.64, 0.12), 0.108, DARK_WOOD, 0.041)
	for i in range(10):
		var angle := i * 2.38
		var spread := 0.35 + sin(i * 0.67) * 0.25
		var puff := Vector3(cos(angle) * spread - 0.12, 1.04 + 0.089 * i, sin(angle) * spread)
		_rod(Vector3(0, 0.61 + i * 0.061, 0), puff, 0.035, WOOD, 0.018)
		var shade: Color = foliage[clampi(floori(float(i) * 0.52), 0, 4)]
		_oval(puff, Vector3(0.86, 0.65, 0.79) * (1.16 - i * 0.039), shade, angle)
	_oval(Vector3(0.42, 0.18, 0.27), Vector3(0.75, 0.38, 0.56), foliage[1])
	_oval(Vector3(-0.43, 0.14, -0.18), Vector3(0.66, 0.33, 0.55), foliage[2])
	_oval(Vector3(0.26, 0.012, 0.18), Vector3(1.49, 0.047, 1.03), Color("#596342").darkened(0.10))

func _pine() -> void:
	_rod(Vector3.ZERO, Vector3(0.16, 2.18, 0.010), 0.095, DARK_WOOD, 0.016)
	for tier in range(4):
		var y := 0.72 + tier * 0.30
		var reach := 0.56 - tier * 0.114
		var offset := Vector3(sin(tier * 0.98) * 0.128, y, cos(tier * 1.70) * 0.093)
		_rod(offset, offset + Vector3(0.067, 0.55, 0.03), reach, Color("#3b6250").lightened(tier * 0.076), reach * 0.14)
		var skirt := offset + Vector3(-0.10, 0.10, 0.11)
		_oval(skirt, Vector3(reach * 2.12, reach * 0.52, reach * 1.68), Color("#507052").lightened(tier * 0.069), tier)
	_oval(Vector3(0.22, 0.012, 0.14), Vector3(1.35, 0.052, 1.17), Color("#4d5e43"))

func _farmhand() -> void:
	var trousers := Color("#5c6254")
	var tunic := Color("#a7774b")
	for side in [-1, 1]:
		_rod(Vector3(side * 0.13, 0.07, 0.025), Vector3(side * 0.11, 0.49, -0.033), 0.09, trousers)
	_rod(Vector3(0, 0.44, 0), Vector3(0.02, 0.92, 0.08), 0.25, tunic, 0.18)
	_oval(Vector3(0.045, 1.04, 0.087), Vector3(0.28, 0.31, 0.28), Color("#c8996c"))
	_rod(Vector3(0.043, 1.12, 0.085), Vector3(0.061, 1.32, 0.073), 0.29, Color("#cbb17b"), 0.052)
	_rod(Vector3(-0.19, 0.88, 0.01), Vector3(-0.30, 0.61, -0.31), 0.071, tunic, 0.055)
	_rod(Vector3(0.19, 0.87, 0.035), Vector3(0.26, 0.64, -0.26), 0.067, tunic, 0.05)
	_rod(Vector3(-0.31, 0.89, -0.31), Vector3(0.78, 0.18, -0.43), 0.033, WOOD)
	_box(Vector3(0.74, 0.16, -0.48), Vector3(0.19, 0.062, 0.19), BRONZE)

func _reeds() -> void:
	for i in range(7):
		var angle := i * 2.36
		var at := Vector3(cos(angle) * 0.27, 0, sin(angle) * 0.22)
		var top := at + Vector3(cos(angle) * 0.24, 0.48 + (i * 7 % 4) * 0.098, sin(angle) * 0.13)
		var leaf := Color("#77834c").lightened((i % 4) * 0.08)
		var width := Vector3(cos(angle + PI * 0.5), 0.0, sin(angle + PI * 0.5))
		var root := at.lerp(top, 0.28)
		_leaf(at, at.lerp(top, 0.61) + width * 0.058, top, leaf)
		_leaf(root, root + width * 0.12 + Vector3.UP * 0.12,
			root + width * 0.27 + Vector3.UP * 0.32, leaf.darkened(0.14))
		_leaf(top - Vector3.UP * 0.10, top + width * 0.061, top + Vector3.UP * 0.087, Color("#b29e61"))

func _leaf(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_quad(a, b, c, c, color)
	_quad(c, b, a, a, color.darkened(0.18))

func _river_stone() -> void:
	for i in range(4):
		var angle := i * 2.39
		_oval(Vector3(sin(angle) * 0.40, 0.13 + (i % 2) * 0.08, cos(angle) * 0.27),
			Vector3(0.62, 0.43 + (i % 2) * 0.26, 0.61) * (1.0 - i * 0.12),
			Color("#8a8571").lightened(i * 0.067), angle)

func _bridge() -> void:
	for i in range(23):
		var z := -3.46 + i * 0.315
		var height := 0.29 + 0.43 * (1.0 - pow(z / 3.66, 2))
		_box(Vector3(0, height, z), Vector3(2.29, 0.16, 0.30), WOOD.lightened(0.26 + (i * 7 % 5) * 0.061))
		for side in [-1, 1]:
			var foot := Vector3(side * 1.0, height, z)
			if i % 4 == 0:
				_rod(foot - Vector3.UP * 0.20, foot + Vector3.UP * 0.63, 0.087, DARK_WOOD, 0.074)
				_rod(foot + Vector3.UP * 0.52, foot + Vector3.UP * 0.61, 0.102, BRONZE)
			if i < 22:
				var next := 0.29 + 0.43 * (1.0 - pow((z + 0.315) / 3.66, 2))
				_rod(foot + Vector3.UP * 0.49, Vector3(side, next + 0.49, z + 0.32), 0.036, Color("#be9a64"))
		for side in [-1, 1]:
			_box(Vector3(side * 1.15, height - 0.114, z), Vector3(0.125, 0.15, 0.32), DARK_WOOD)
	for z in [-2.15, 2.15]:
		for x in [-0.84, 0.84]:
			_box(Vector3(x, -0.04, z), Vector3(0.21, 0.94, 0.26), DARK_WOOD)

func _landing() -> void:
	for i in range(9):
		var z := -1.13 + i * 0.21
		_box(Vector3(0, 0.16 - i * 0.012, z), Vector3(1.38, 0.13, 0.196), WOOD.lightened(0.26 + (i % 4) * 0.043))
	for x in [-0.59, 0.59]:
		for z in [-1.05, -0.36, 0.46]:
			_rod(Vector3(x, -1.12, z), Vector3(x, 0.38, z), 0.071, DARK_WOOD)
			_rod(Vector3(x, 0.26, z), Vector3(x, 0.31, z), 0.079, Color("#b79863"))

func _skiff() -> void:
	var sealed := Color("#4c3c2d")
	for side in [-1, 1]:
		var bow := Vector3(0, 0.43, -1.28)
		var stern := Vector3(0, 0.30, 1.04)
		var rail := Vector3(side * 0.44, 0.32, -0.24)
		var rear := Vector3(side * 0.33, 0.28, 0.62)
		for segment in [[bow, rail], [rail, rear], [rear, stern]]:
			_rod(segment[0], segment[1], 0.063, WOOD.lightened(0.29))
			_rod(segment[0] - Vector3.UP * 0.17, segment[1] - Vector3.UP * 0.17, 0.098, sealed)
		_box(Vector3(side * 0.21, 0.17, 0.02), Vector3(0.31, 0.13, 1.61), WOOD.lightened(0.16))
	for z in [-0.53, 0.34]:
		_box(Vector3(0, 0.28, z), Vector3(0.67, 0.075, 0.182), WOOD.lightened(0.38))
	_rod(Vector3(0.39, 0.30, 0.32), Vector3(-0.45, 0.38, -0.55), 0.036, Color("#9a7e5c"))

func _watchtower() -> void:
	var foundation := Color("#a18b67")
	for i in range(4):
		var width := 2.26 - i * 0.107
		_box(Vector3(0, 0.22 + i * 0.44, 0), Vector3(width, 0.45, width * 0.79),
			foundation.lightened((i % 2) * 0.071))
	_hall(Vector3(0, 1.55, 0), 1.56, 1.29, TILE, Color("#c9a977"))
	_standard(Vector3(-1.09, 0, 0.84), false)

func _standard(at: Vector3, enemy: bool, victory: bool = false, scale_value: float = 1.0) -> void:
	var height := (3.45 if victory else 2.33) * scale_value
	var top := at + Vector3.UP * height
	var cloth := Color("#a95536") if enemy else Color("#3b3732")
	var accent := Color("#e3b975") if enemy else Color("#c48554")
	_rod(at, top + Vector3.UP * 0.12, 0.061 * scale_value, DARK_WOOD, 0.035)
	_oval(top + Vector3.UP * 0.10, Vector3(0.14, 0.18, 0.14) * scale_value, BRONZE)
	var width := (1.66 if victory else 0.83) * scale_value
	var drop := (1.07 if victory else 0.61) * scale_value
	for i in range(9):
		var u := float(i) / 9
		var v := float(i + 1) / 9
		var a := top + Vector3(width * u, -0.06 + sin(u * 3.9) * 0.14, sin(u * 6.0) * 0.21) * scale_value
		var b := top + Vector3(width * v, -0.06 + sin(v * 3.9) * 0.14, sin(v * 6.0) * 0.21) * scale_value
		var c := b - Vector3.UP * drop * (1.0 - v * 0.43)
		var d := a - Vector3.UP * drop * (1.0 - u * 0.43)
		var shade := cloth.lightened(0.04 + pow(sin(u * 5.2), 2) * 0.21)
		_quad(a, b, c, d, shade)
		_quad(b, a, d, c, shade.darkened(0.13))
		_rod(a, b, 0.027 * scale_value, accent, 0.022 * scale_value)
		_rod(d, c, 0.020 * scale_value, accent.darkened(0.12), 0.017 * scale_value)
	_rod(top - Vector3.UP * 0.55, top - Vector3.UP * 0.17, 0.040, BRONZE)
	if victory:
		_oval(at + Vector3(0, 0.10, 0), Vector3(0.71, 0.22, 0.70), STONE.darkened(0.15))

func _palisade() -> void:
	for side in [-1, 1]:
		for i in range(13):
			var x: float = side * (1.53 + i * 0.228)
			var height := 1.0 + (i * 7 % 4) * 0.075
			_rod(Vector3(x, 0, 0), Vector3(x, height, 0), 0.128, WOOD.lightened((i % 3) * 0.08), 0.10)
			_rod(Vector3(x, height, 0), Vector3(x, height + 0.27, 0), 0.10, WOOD.lightened(0.17), 0.015)
		for y in [0.32, 0.79]:
			_box(Vector3(side * 2.94, y, 0.13), Vector3(2.95, 0.125, 0.14), DARK_WOOD)
		_hall(Vector3(side * 4.30, 0, -0.62), 1.33, 1.19, TILE, Color("#ad855d"))
		_standard(Vector3(side * 1.45, 0, 0.24), true, false, 0.68)

func _captured_outpost() -> void:
	var at := Vector3.ZERO
	_box(at + Vector3(0, 0.10, 0), Vector3(5.16, 0.26, 2.0), STONE.darkened(0.19))
	_hall(at + Vector3(0, 0.18, -0.22), 2.43, 1.53, TILE.darkened(0.11), Color("#c79e72"))
	for side in [-1, 1]:
		for i in range(7):
			var x: float = side * (1.18 + i * 0.22)
			_rod(Vector3(x, 0.1, 0.54), Vector3(x, 0.92, 0.54), 0.125, WOOD, 0.092)
			_rod(Vector3(x, 0.92, 0.54), Vector3(x, 1.16, 0.54), 0.095, WOOD.lightened(0.16), 0.009)
		_box(Vector3(side * 1.9, 0.63, 0.63), Vector3(1.48, 0.111, 0.095), DARK_WOOD)
		_stores(Vector3(side * 1.62, 0.11, 1.03))
	_standard(Vector3(1.69, 0.16, 0.5), false, false, 0.71)

func _wagon() -> void:
	_box(Vector3(0, 0.61, 0.04), Vector3(1.12, 0.19, 1.48), DARK_WOOD)
	for side in [-1, 1]:
		for row in range(4):
			var z := -0.62 + row * 0.386
			_box(Vector3(side * 0.51, 0.83, z), Vector3(0.12, 0.33, 0.33), WOOD.lightened(0.22 + row % 2 * 0.082))
		_box(Vector3(side * 0.57, 0.99, 0.02), Vector3(0.12, 0.10, 1.56), LACQUER)
		_rod(Vector3(side * 0.51, 0.66, -0.64), Vector3(side * 0.23, 0.70, -1.74), 0.057, DARK_WOOD)
		_rod(Vector3(side * 0.61, 0.36, -0.53), Vector3(side * 0.61, 0.36, 0.54), 0.054, WOOD)
	_box(Vector3(0, 0.83, 0.75), Vector3(1.12, 0.34, 0.124), WOOD.lightened(0.17))
	_stores(Vector3(0, 0.71, 0.08))

func _wheel() -> void:
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.287
	hoop.outer_radius = 0.354
	hoop.rings = 12
	hoop.ring_segments = 5
	_primitive(hoop, Vector3.ZERO, DARK_WOOD, Basis(Vector3.FORWARD, PI * 0.5))
	for spoke in range(8):
		var angle := spoke * TAU / 8.0
		_rod(Vector3.ZERO, Vector3(0, sin(angle) * 0.31, cos(angle) * 0.31), 0.031, WOOD.lightened(0.37))
	_rod(Vector3(-0.085, 0, 0), Vector3(0.083, 0, 0), 0.112, BRONZE, 0.084)

func _horse(coat: Color) -> void:
	_oval(Vector3(0, 0.78, 0.075), Vector3(0.65, 0.61, 1.51), coat)
	_oval(Vector3(0, 0.76, 0.43), Vector3(0.64, 0.61, 0.78), coat.lightened(0.09))
	_rod(Vector3(0, 0.76, -0.35), Vector3(0, 1.34, -0.68), 0.259, coat, 0.134)
	_oval(Vector3(0, 1.33, -0.87), Vector3(0.37, 0.31, 0.59), coat.lightened(0.09), -0.045)
	_oval(Vector3(0, 1.26, -1.061), Vector3(0.28, 0.23, 0.24), DARK_WOOD.lightened(0.15))
	_rod(Vector3(0, 1.30, -0.58), Vector3(0, 0.97, -0.24), 0.096, DARK_WOOD, 0.059)
	_rod(Vector3(0, 0.89, 0.67), Vector3(0.08, 0.54, 1.02), 0.076, DARK_WOOD, 0.021)
	for side in [-1, 1]:
		_rod(Vector3(side * 0.10, 1.42, -0.76), Vector3(side * 0.12, 1.60, -0.71), 0.057, coat, 0.009)
		_rod(Vector3(side * 0.142, 1.35, -0.91), Vector3(side * 0.183, 1.35, -0.91), 0.041, DARK_WOOD)
		_rod(Vector3(side * 0.24, 0.78, -0.565), Vector3(side * 0.16, 1.29, -0.95), 0.029, BRONZE)

func _horse_leg() -> void:
	_rod(Vector3(0, 0.04, 0.05), Vector3(0, -0.37, 0), 0.088, Color("#82553d"), 0.060)
	_rod(Vector3(0, -0.37, 0), Vector3(0, -0.66, -0.035), 0.065, Color("#704b39"), 0.041)
	_box(Vector3(0, -0.68, -0.058), Vector3(0.14, 0.116, 0.18), DARK_WOOD)

func _gate() -> void:
	for x in [-2.13, 2.13]:
		_hall(Vector3(x, 0, 0), 0.92, 0.94, Color("#394d4b"), Color("#b89064"))
		_box(Vector3(x, 0.12, 0), Vector3(1.02, 0.28, 1.15), Color("#a18c68"))
	_box(Vector3(0, 1.06, 0), Vector3(3.72, 0.29, 0.56), Color("#744c34"))
	_roof(Vector3(0, 1.27, 0), 3.93, 0.96, Color("#3e5b59"))

func _company(kind: String, enemy: bool) -> void:
	var cloth := Color("#ab5039") if enemy else Color("#39776d")
	var armor := Color("#644138") if enemy else Color("#263e41")
	var bronze := Color("#cb9b50")
	_combat_mesh = true
	if kind == "siege":
		_box(Vector3(0, 0.37, 0), Vector3(0.98, 0.16, 1.60), armor)
		_box(Vector3(0, 0.63, 0.41), Vector3(0.85, 0.49, 0.32), armor.lightened(0.12))
		_box(Vector3(0, 0.59, 0.584), Vector3(0.71, 0.09, 0.049), bronze)
		_box(Vector3(0, 0.51, -0.13), Vector3(0.97, 0.13, 0.83), WOOD)
		for x in [-0.43, 0.43]:
			for z in [-0.43, 0.43]:
				_rod(Vector3(x - 0.075, 0.27, z), Vector3(x + 0.075, 0.27, z), 0.24, bronze)
			_rod(Vector3(x, 0.43, 0.62), Vector3(x, 0.91, -0.13), 0.070, cloth)
			_rod(Vector3(x, 0.43, -0.65), Vector3(x, 0.91, -0.13), 0.070, cloth)
		_rod(Vector3(0, 0.75, 0.50), Vector3(0, 0.91, -0.89), 0.13, Color("#995f35"), 0.075)
		_box(Vector3(0, 0.99, -0.13), Vector3(0.90, 0.13, 0.26), bronze)
		return

	var seat := 0.0
	if kind == "cavalry":
		seat = 1.07
		var hide := Color("#ad764d") if enemy else Color("#785941")
		_oval(Vector3(0, 0.69, 0.03), Vector3(0.60, 0.62, 1.18), hide)
		_rod(Vector3(0, 0.70, -0.31), Vector3(0, 1.22, -0.53), 0.237, hide, 0.114)
		_oval(Vector3(0, 1.27, -0.63), Vector3(0.31, 0.30, 0.57), hide)
		_rod(Vector3(0, 0.91, 0.40), Vector3(0, 0.43, 0.79), 0.066, armor, 0.021)
		for x in [-0.16, 0.16]:
			_rod(Vector3(x * 0.53, 1.31, -0.55), Vector3(x * 0.57, 1.48, -0.55), 0.051, hide, 0.006)
			for z in [-0.36, 0.38]:
				var hoof := Vector3(x, 0.065, z + x * 0.55)
				_rod(Vector3(x, 0.61, z), hoof, 0.092, hide, 0.067)
		_box(Vector3(0, 0.88, 0.11), Vector3(0.67, 0.13, 0.66), cloth)
		for side in [-1, 1]:
			_box(Vector3(side * 0.32, 0.77, 0.13), Vector3(0.10, 0.33, 0.48), cloth)
			_box(Vector3(side * 0.385, 0.64, 0.12), Vector3(0.058, 0.060, 0.49), bronze)
	else:
		for x in [-0.127, 0.127]:
			_rod(Vector3(x * 1.19, 0.08, x * 0.61 - 0.03), Vector3(x, 0.68, 0.008), 0.102, armor, 0.089)

	var lower := Vector3(0, seat + (0.0 if seat > 0.0 else 0.42), 0)
	var collar := Vector3(0, seat + 1.04, 0.014)
	if seat > 0.0:
		collar.y -= 0.22
	var jacket := CylinderMesh.new()
	jacket.radial_segments = 6
	jacket.bottom_radius = 0.35
	jacket.top_radius = 0.24
	jacket.height = collar.y - lower.y
	_primitive(jacket, (lower + collar) / 2.0, cloth, Basis().scaled(Vector3(1, 1, 0.66)))
	for side in [-1, 1]:
		_box(collar + Vector3(0, -0.20, 0.137 * side), Vector3(0.43, 0.355, 0.13), armor)
		for row in range(1 if _compact else 2):
			var strip := collar + Vector3(0, -0.145 - row * 0.15, 0.209 * side)
			_box(strip, Vector3(0.43 + row * 0.05, 0.092, 0.044), armor.lightened(0.37 - row * 0.06))
			_box(strip + Vector3(0, -0.055, 0.023 * side), Vector3(0.43, 0.031, 0.026), bronze.darkened(0.09))
	_oval(collar + Vector3(0, 0.18, -0.032), Vector3(0.34, 0.36, 0.34), Color("#e3aa7d"))
	_rod(collar + Vector3(0, 0.225, -0.015), collar + Vector3(0, 0.43, 0.022), 0.218, armor, 0.109)
	_rod(collar + Vector3(0, 0.41, 0.025), collar + Vector3(0, 0.55, 0.09), 0.064, cloth.lightened(0.29), 0.018)
	for x in [-0.26, 0.26]:
		var shoulder := collar + Vector3(x, -0.08, 0)
		var hand := shoulder + Vector3(x * 0.28, -0.16, -0.29)
		_rod(shoulder, hand, 0.111, cloth, 0.069)
		if not _compact:
			_oval(shoulder + Vector3(x * 0.14, 0.037, -0.025), Vector3(0.26, 0.18, 0.36), armor.lightened(0.30))
	if kind == "archer":
		var bow := collar + Vector3(0, -0.27, -0.49)
		_rod(bow + Vector3(0, 0, 0.23), bow - Vector3(0, 0, 0.33), 0.055, Color("#956943"))
		for side in [-1, 1]:
			var wing := bow + Vector3(side * 0.39, 0, 0.08)
			_rod(bow, wing, 0.051, bronze, 0.036)
			_rod(wing, bow + Vector3(side * 0.55, 0, 0.30), 0.036, bronze, 0.015)
	else:
		var base := collar + Vector3(0.38, -0.71, 0.059)
		var end := collar + Vector3(0.37, 0.79, -0.72)
		_rod(base, end, 0.025, Color("#855b36"))
		_rod(end, end + Vector3(0, 0.24, -0.108), 0.082, Color("#f0d9a6"), 0.008)
		var shield := collar + Vector3(-0.34, -0.19, -0.39)
		_oval(shield, Vector3(0.66, 0.83, 0.16), bronze.darkened(0.08))
		_oval(shield - Vector3(0, 0, 0.058), Vector3(0.55, 0.72, 0.14), armor.lightened(0.19))
		_box(shield - Vector3(0, 0, 0.135), Vector3(0.084, 0.52, 0.035), bronze)
		_oval(shield - Vector3(0, 0.01, 0.148), Vector3(0.23, 0.23, 0.10), bronze.lightened(0.16))
