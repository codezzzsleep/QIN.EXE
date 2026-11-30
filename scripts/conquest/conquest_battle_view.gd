class_name ConquestBattleView
extends Node3D
## Keeps one draw batch per unit ID and moves it with the fixed-tick approach.

const RANK_X := {"L": -5.3, "C": 0.0, "R": 5.3}
var _board: ConquestTerrainAdapter
var _groups: Dictionary = {}
var _id := ""
var _escort_wagon: MeshInstance3D
var _bolt_material: StandardMaterial3D
var _wounded_material: ShaderMaterial
var _bolt_mesh: BoxMesh
static var _formation_meshes: Dictionary = {}

func setup(board: ConquestTerrainAdapter) -> void:
	_board = board
	_bolt_material = board.plain_material(Color("#f0d4a2"))
	_bolt_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_mesh = BoxMesh.new()
	_bolt_mesh.size = Vector3(0.035, 0.035, 0.43)
	_wounded_material = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded; uniform float intensity = 0.26; void fragment(){ ALBEDO = vec3(0.8, 0.08, 0.035); ALPHA = intensity; }"
	_wounded_material.shader = shader

func sync(frame: Dictionary) -> void:
	var id := str(frame.get("battle_id", ""))
	if id != _id:
		for group in _groups.values():
			group.queue_free()
		_groups.clear()
		_id = id
	for unit in frame.get("attacker", []) + frame.get("defender", []):
		if not _groups.has(unit.id):
			_groups[unit.id] = _make_group(unit)
		var group: MultiMeshInstance3D = _groups[unit.id]
		var faction := 1.0 if unit.side == "attacker" else -1.0
		var back: bool = unit.slot.begins_with("B")
		var ready := int(unit.get("ready_at", 0))
		var forward := clampf(float(frame.get("tick", 0)) / maxi(1, ready), 0.0, 1.0)
		var z := (5.6 if back else 4.1) - (0.0 if unit.type == "archer" else 2.35 * forward)
		var x: float = RANK_X.get(unit.slot.right(1), 0.0)
		group.position = Vector3(x, _board.height_at(x, z * faction), z * faction)
		group.visible = int(unit.hp) > 0
		var overlay := _wounded_material if 10 * int(unit.hp) < 3 * int(unit.max_hp) else null
		if group.material_overlay != overlay:
			group.material_overlay = overlay

	var convoy: Dictionary = frame.get("escort", {})
	if not convoy.is_empty() and not convoy.arrived and int(convoy.hp) > 0:
		if not is_instance_valid(_escort_wagon):
			_escort_wagon = _board.add_mesh(self, "wagon", Vector3.ZERO, 1.1)
		_escort_wagon.visible = true
		_escort_wagon.position = Vector3(lerpf(-9.0, 9.0, float(convoy.progress) / 400.0), 0.12, 6.7)
		_escort_wagon.rotation.y = PI / 2.0
	elif is_instance_valid(_escort_wagon):
		_escort_wagon.visible = false

func hit(events: Array) -> void:
	for event in events:
		if event.type != "attack" or not _groups.has(event.from) or not _groups.has(event.to):
			continue
		var start: Vector3 = _groups[event.from].position + Vector3(0, 0.94, 0)
		var finish: Vector3 = _groups[event.to].position + Vector3(0, 0.72, 0)
		var bolt := MeshInstance3D.new()
		bolt.mesh = _bolt_mesh
		bolt.material_override = _bolt_material
		bolt.position = start
		add_child(bolt)
		bolt.look_at(finish)
		var flight := create_tween()
		flight.tween_property(bolt, "position", finish, 0.23)
		flight.tween_callback(bolt.queue_free)

func _make_group(unit: Dictionary) -> MultiMeshInstance3D:
	var group := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _formation_mesh(unit.type)
	batch.instance_count = 4
	var player: bool = unit.side == "attacker"
	for index in range(batch.instance_count):
		var location := Vector3((index % 3 - 1) * 0.54, 0, floori(index / 3.0) * 0.53)
		var color := Color("#95bdad") if player else Color("#e3a284")
		if unit.type == "archer":
			color = color.lightened(0.31)
		batch.set_instance_transform(index, Transform3D(Basis(Vector3.UP, PI if player else 0.0), location))
		batch.set_instance_color(index, color)
	group.multimesh = batch
	add_child(group)
	return group

static func _formation_mesh(type: String) -> Mesh:
	if _formation_meshes.has(type):
		return _formation_meshes[type]
	if type == "siege":
		_formation_meshes[type] = FieldAssets.mesh("wagon")
		return _formation_meshes[type]
	# Keep the recognisable kit in a single low-detail surface for distant formations.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var silk := Color("#333e3b")
	var leather := Color("#6d4e36")
	var bronze := Color("#8e754f")
	var red := Color("#993d30")
	var skin := Color("#c9956b")
	var height := 0.86 if type == "cavalry" else 0.0
	if type == "cavalry":
		_piece(surface, Vector3(0, .54, .06), Vector3(.40,.38,.77), leather)
		_piece(surface, Vector3(0, .75,-.40), Vector3(.25,.46,.25), leather)
		_piece(surface, Vector3(0, .94,-.55), Vector3(.22,.22,.36), leather)
		_piece(surface, Vector3(0, .73,.12), Vector3(.41,.08,.43), red)
		for x in [-.13,.13]:
			for z in [-.19,.32]:
				_piece(surface, Vector3(x, .21,z), Vector3(.11,.41,.12), silk)
	else:
		for x in [-.11,.11]:
			_piece(surface, Vector3(x,.23,0), Vector3(.15,.46,.18), silk)
	_piece(surface, Vector3(0,height+.63,0), Vector3(.43,.50,.25), silk)
	_piece(surface, Vector3(0,height+.65,-.14), Vector3(.39,.30,.06), bronze)
	_piece(surface, Vector3(0,height+.43,-.02), Vector3(.44,.14,.27), red)
	_piece(surface, Vector3(0,height+1.00,0), Vector3(.22,.25,.21), skin)
	_piece(surface, Vector3(0,height+1.13,0), Vector3(.27,.14,.24), silk)
	_piece(surface, Vector3(0,height+1.22,.035), Vector3(.10,.09,.18), red)
	if type == "archer":
		_piece(surface, Vector3(0,height+.78,-.23), Vector3(.62,.07,.09), leather)
		_piece(surface, Vector3(0,height+.78,-.22), Vector3(.11,.09,.40), bronze)
	else:
		_piece(surface, Vector3(-.23,height+.68,-.19), Vector3(.24,.42,.08), bronze)
		_piece(surface, Vector3(.25,height+.88,-.13), Vector3(.055,1.34,.055), leather)
		_piece(surface, Vector3(.25,height+1.58,-.13), Vector3(.09,.17,.07), bronze)
	surface.index()
	surface.set_material(FieldAssets.material())
	var result := surface.commit()
	_formation_meshes[type] = result
	return result

static func _piece(surface: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var arrays := shape.get_mesh_arrays()
	for index in arrays[Mesh.ARRAY_INDEX]:
		surface.set_color(color.srgb_to_linear())
		surface.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
		surface.add_vertex(center + arrays[Mesh.ARRAY_VERTEX][index])
