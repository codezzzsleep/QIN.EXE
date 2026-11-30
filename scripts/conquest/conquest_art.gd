class_name ConquestArt
extends RefCounted
## Original scenery and readable company silhouettes, baked to one surface per design.

static var _meshes: Dictionary = {}
var _surface := SurfaceTool.new()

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
	mesh.radial_segments = 9
	mesh.rings = 4
	mesh.height = 1.0
	_primitive(mesh, at, paint, Basis(Vector3.UP, yaw).scaled(size))

func _rod(a: Vector3, b: Vector3, radius: float, paint: Color, top: float = -1.0) -> void:
	var direction := b - a
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0 else top
	mesh.height = direction.length()
	mesh.radial_segments = 7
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
	var cloth := Color("#a74c37") if enemy else Color("#427a71")
	var armor := Color("#613731") if enemy else Color("#2b4145")
	var bronze := Color("#c99b51")
	if kind == "siege":
		_box(Vector3(0, 0.38, 0), Vector3(0.86, 0.14, 1.32), armor)
		for x in [-0.41, 0.41]:
			for z in [-0.41, 0.41]:
				_rod(Vector3(x - 0.055, 0.27, z), Vector3(x + 0.055, 0.27, z), 0.24, bronze)
		_rod(Vector3(0, 0.66, 0.45), Vector3(0, 0.69, -0.87), 0.13, Color("#995f35"))
		_roof(Vector3(0, 1.02, 0.13), 0.98, 1.12, cloth)
		return
	var seat := 0.0
	if kind == "cavalry":
		seat = 0.98
		var hide := Color("#a47251") if enemy else Color("#745642")
		_oval(Vector3(0, 0.71, 0.04), Vector3(0.59, 0.54, 1.16), hide)
		_rod(Vector3(0, 0.74, -0.37), Vector3(0, 1.21, -0.56), 0.22, hide, 0.135)
		_oval(Vector3(0, 1.22, -0.65), Vector3(0.29, 0.29, 0.57), hide)
		_rod(Vector3(0, 1.05, 0.27), Vector3(0, 0.41, 0.76), 0.071, armor, 0.028)
		for x in [-0.16, 0.16]:
			_rod(Vector3(x * 0.59, 1.31, -0.57), Vector3(x * 0.66, 1.50, -0.55), 0.055, hide, 0.010)
			for z in [-0.36, 0.38]:
				var hoof := Vector3(x, 0.07, z + x * 0.42)
				_rod(Vector3(x, 0.65, z), hoof, 0.092, hide, 0.058)
				_box(hoof, Vector3(0.135, 0.14, 0.16), armor)
		_box(Vector3(0, 0.91, 0.13), Vector3(0.62, 0.13, 0.60), cloth)
	else:
		for x in [-0.129, 0.129]:
			_rod(Vector3(x * 1.15, 0.14, x * 0.58), Vector3(x, 0.71, 0.015), 0.101, armor, 0.087)
			_oval(Vector3(x * 1.16, 0.12, -0.035 + x * 0.58), Vector3(0.215, 0.19, 0.28), Color("#523a32"))
	var lower := Vector3(0, seat + 0.47, 0)
	var top := Vector3(0, seat + 1.27, 0.013)
	var coat := CylinderMesh.new()
	coat.radial_segments = 9
	coat.bottom_radius = 0.37
	coat.top_radius = 0.26
	coat.height = top.y - lower.y
	_primitive(coat, (top + lower) / 2.0, cloth, Basis().scaled(Vector3(1, 1, 0.63)))
	_oval(Vector3(0, seat + 1.02, -0.103), Vector3(0.52, 0.49, 0.27), armor)
	for row in range(3):
		for col in [-1, 0, 1]:
			_box(Vector3(col * 0.135, seat + 0.82 + row * 0.11, -0.242 + absf(col) * 0.025),
				Vector3(0.103, 0.086, 0.038), armor.lightened(0.09 + row * 0.026))
	_oval(Vector3(0, seat + 1.42, -0.015), Vector3(0.34, 0.37, 0.32), Color("#e0a578"))
	_oval(Vector3(0, seat + 1.53, 0.020), Vector3(0.41, 0.26, 0.40), armor)
	_box(Vector3(0, seat + 1.46, -0.096), Vector3(0.38, 0.066, 0.24), bronze)
	_rod(Vector3(0, seat + 1.60, 0.025), Vector3(0, seat + 1.79, 0.09), 0.049, cloth.lightened(0.25), 0.015)
	for x in [-0.285, 0.285]:
		_rod(Vector3(x, seat + 1.16, 0), Vector3(x * 1.22, seat + 0.91, -0.30), 0.103, cloth, 0.076)
		_oval(Vector3(x * 1.22, seat + 0.90, -0.33), Vector3(0.16, 0.16, 0.17), Color("#dc9c72"))
	if kind == "archer":
		var grip := Vector3(0, seat + 0.91, -0.47)
		_rod(grip + Vector3(0, 0, 0.27), grip - Vector3(0, 0, 0.36), 0.052, Color("#9d693d"))
		for side in [-1, 1]:
			var wing := grip + Vector3(side * 0.40, 0, 0.10)
			_rod(grip, wing, 0.046, bronze, 0.035)
			_rod(wing, grip + Vector3(side * 0.52, 0, 0.30), 0.035, bronze, 0.015)
	else:
		var haft := Vector3(0.37, seat + 0.17, 0.08)
		var tip := Vector3(0.36, seat + 1.89, -0.71)
		_rod(haft, tip, 0.026, Color("#855b36"))
		_rod(tip - Vector3(0, 0.08, -0.038), tip + Vector3(0, 0.23, -0.10), 0.074, Color("#e7d29c"), 0.01)
		_oval(Vector3(-0.33, seat + 0.89, -0.36), Vector3(0.44, 0.62, 0.10), armor.lightened(0.18))
		_oval(Vector3(-0.33, seat + 0.89, -0.42), Vector3(0.17, 0.18, 0.085), bronze)
