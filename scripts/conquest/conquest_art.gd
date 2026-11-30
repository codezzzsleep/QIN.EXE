class_name ConquestArt
extends RefCounted
## Original scenery and readable company silhouettes, baked to one surface per design.

static var _meshes: Dictionary = {}
var _surface := SurfaceTool.new()
var _combat_mesh := false

static func model(kind: String, enemy: bool = false) -> ArrayMesh:
	var key := kind + ("_han" if enemy else "")
	if _meshes.has(key):
		return _meshes[key]
	var artist := ConquestArt.new()
	artist._surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"farm": artist._farm()
		"warehouse": artist._hall(Vector3.ZERO, 2.7, 1.52, Color("#365a5c"), Color("#e5c58c"))
		"barracks": artist._barracks()
		"workshop", "academy", "office", "waystation", "overseas_warehouse": artist._hall(Vector3.ZERO, 2.2, 1.45, Color("#476866"), Color("#c99564"))
		"site": artist._site()
		"copse": artist._copse()
		"gate": artist._gate()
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
	mesh.radial_segments = 6 if _combat_mesh else 8
	mesh.rings = 1 if _combat_mesh else 3
	mesh.height = 1.0
	_primitive(mesh, at, paint, Basis(Vector3.UP, yaw).scaled(size))

func _rod(a: Vector3, b: Vector3, radius: float, paint: Color, top: float = -1.0) -> void:
	var direction := b - a
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0 else top
	mesh.height = direction.length()
	mesh.radial_segments = 5 if _combat_mesh else 7
	_primitive(mesh, (a + b) / 2.0, paint, Basis(Quaternion(Vector3.UP, direction.normalized())))

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point in [a, b, c, a, c, d]:
		_surface.set_color(paint.srgb_to_linear())
		_surface.set_normal(normal)
		_surface.add_vertex(point)

func _roof(at: Vector3, width: float, depth: float, roof: Color) -> void:
	var ridge := at + Vector3(0, 0.60, 0)
	_rod(ridge - Vector3(width * 0.55, 0, 0), ridge + Vector3(width * 0.55, 0, 0), 0.071, roof.lightened(0.30))
	for side in [-1, 1]:
		var from := ridge - Vector3(width * 0.52, 0.03, 0)
		var end := at - Vector3(width * 0.56, 0, -depth * 0.57 * side)
		var edge := Vector3(width * 1.12, 0, 0)
		var middle := from.lerp(end, 0.60) - Vector3(0, 0.10, 0)
		for row in [[from, middle], [middle, end]]:
			if side > 0:
				_quad(row[0] + edge, row[1] + edge, row[1], row[0], roof)
			else:
				_quad(row[0], row[1], row[1] + edge, row[0] + edge, roof.darkened(0.10))
		_rod(end, end + edge, 0.053, roof.lightened(0.16))
		var count := ceili(width / 0.18)
		for i in range(count + 1):
			var shift := edge * float(i) / float(count) + Vector3.UP * 0.026
			var rib := roof.lightened(0.12 if i % 3 == 0 else 0.05)
			_rod(from + shift, middle + shift, 0.029, rib)
			_rod(middle + shift, end + shift, 0.029, rib)

func _hall(at: Vector3, width: float, depth: float, roof: Color, walls: Color) -> void:
	var wood := Color("#624134")
	var stone := Color("#ab9a78")
	_box(at + Vector3(0, 0.12, 0), Vector3(width + 0.30, 0.24, depth + 0.37), stone)
	_box(at + Vector3(0, 0.67, 0), Vector3(width, 0.96, depth), walls)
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
	_roof(at + Vector3(0, 1.22, 0), width + 0.45, depth + 0.48, roof)

func _farm() -> void:
	_box(Vector3(0, 0.015, 0), Vector3(4.8, 0.16, 3.0), Color("#97704a"))
	for row in range(7):
		var z := -1.14 + row * 0.38
		_box(Vector3(0, 0.10, z), Vector3(4.64, 0.09, 0.22), Color("#b18b53"))
		for plant in range(11):
			var x := -2.08 + plant * 0.42 + sin(float(row * 13 + plant)) * 0.05
			var length := 0.28 + cos(plant * 1.4 + row) * 0.06
			var bottom := Vector3(x, 0.11, z)
			var top := bottom + Vector3(0.055, length, 0.026)
			_rod(bottom, top, 0.016, Color("#838245"), 0.008)
			_rod(top - Vector3(0.016, 0.08, 0), top + Vector3(0.03, 0.08, 0.011), 0.043,
				Color("#e2ac4c").lightened(0.11 * (plant % 3)), 0.021)
	_roof(Vector3(-1.38, 0.79, -1.75), 1.00, 0.83, Color("#9c7345"))
	for x in [-1.79, -0.98]:
		for z in [-2.06, -1.44]:
			_box(Vector3(x, 0.41, z), Vector3(0.08, 0.82, 0.08), Color("#765334"))

func _barracks() -> void:
	_hall(Vector3(0, 0, -0.32), 2.45, 1.49, Color("#884835"), Color("#d5a76e"))
	var wood := Color("#65442f")
	_box(Vector3(0, 0.08, 1.11), Vector3(2.78, 0.13, 1.32), Color("#b18d59"))
	for x in [-1.06, 1.06]:
		_rod(Vector3(x, 0.10, 1.08), Vector3(x, 1.32, 1.08), 0.055, wood)
		_box(Vector3(x, 0.89, 1.08), Vector3(0.40, 0.54, 0.064), Color("#a44535"))
		_box(Vector3(x, 0.89, 1.13), Vector3(0.085, 0.29, 0.025), Color("#edc276"))

func _site() -> void:
	_box(Vector3(0, 0.015, 0), Vector3(2.75, 0.09, 1.91), Color("#987753"))
	for x in [-1.25, 1.25]:
		for z in [-0.85, 0.85]:
			_box(Vector3(x, 0.15, z), Vector3(0.12, 0.31, 0.12), Color("#caab75"))

func _copse() -> void:
	_rod(Vector3.ZERO, Vector3(0, 1.27, 0), 0.085, Color("#644c37"), 0.033)
	for i in range(5):
		var angle := i * 2.4
		var at := Vector3(cos(angle) * 0.38, 0.92 + 0.15 * i, sin(angle) * 0.35)
		_oval(at, Vector3(0.80, 0.74, 0.76), Color("#547e51").lightened(i * 0.052), angle)

func _gate() -> void:
	for x in [-2.13, 2.13]:
		_hall(Vector3(x, 0, 0), 0.92, 0.94, Color("#394d4b"), Color("#b89064"))
		_box(Vector3(x, 0.12, 0), Vector3(1.02, 0.28, 1.15), Color("#a18c68"))
	_box(Vector3(0, 1.06, 0), Vector3(3.72, 0.29, 0.56), Color("#744c34"))
	_roof(Vector3(0, 1.27, 0), 3.93, 0.96, Color("#3e5b59"))

func _company(kind: String, enemy: bool) -> void:
	var cloth := Color("#bd6746") if enemy else Color("#4c9280")
	var armor := Color("#694131") if enemy else Color("#2e4c4d")
	var bronze := Color("#d0a25e")
	_combat_mesh = true
	if kind == "siege":
		_box(Vector3(0, 0.37, 0), Vector3(0.92, 0.16, 1.45), armor)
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
		_box(Vector3(0, 0.88, 0.11), Vector3(0.63, 0.14, 0.56), cloth)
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
	_box(collar - Vector3(0, 0.21, 0.148), Vector3(0.41, 0.32, 0.12), armor)
	for row in range(2):
		_box(collar - Vector3(0, 0.16 + row * 0.18, 0.206), Vector3(0.39, 0.040, 0.033), bronze)
	_oval(collar + Vector3(0, 0.18, -0.032), Vector3(0.34, 0.36, 0.34), Color("#e3aa7d"))
	_rod(collar + Vector3(0, 0.225, -0.015), collar + Vector3(0, 0.43, 0.022), 0.218, armor, 0.109)
	_rod(collar + Vector3(0, 0.41, 0.025), collar + Vector3(0, 0.55, 0.09), 0.064, cloth.lightened(0.29), 0.018)
	for x in [-0.26, 0.26]:
		var shoulder := collar + Vector3(x, -0.08, 0)
		var hand := shoulder + Vector3(x * 0.28, -0.16, -0.29)
		_rod(shoulder, hand, 0.11, cloth, 0.074)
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
		var shield := collar + Vector3(-0.35, -0.25, -0.32)
		_oval(shield, Vector3(0.47, 0.62, 0.13), armor.lightened(0.22))
		_box(shield - Vector3(0, 0, 0.069), Vector3(0.093, 0.43, 0.042), bronze)
