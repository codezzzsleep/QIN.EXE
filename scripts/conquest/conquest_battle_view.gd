class_name ConquestBattleView
extends Node3D
## Animates existing companies from the simulation's positions and attack events.

const RANK_X := {"L": -5.0, "C": 0.0, "R": 5.0}
const NAMES := {"infantry": "步阵", "archer": "弩队", "cavalry": "骑兵", "siege": "攻城队"}
const CJK = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
var _board: ConquestTerrainAdapter
var _groups: Dictionary = {}
var _id := ""
var _escort_wagon: MeshInstance3D
var _bolt_style: StandardMaterial3D
var _bolt_mesh: BoxMesh
var _ground_ring: TorusMesh
var _side_materials: Array[StandardMaterial3D] = []
var _elapsed := 0.0
var paused := false

func setup(board: ConquestTerrainAdapter) -> void:
	_board = board
	_bolt_style = _unlit(Color("#ffe4aa"))
	_bolt_mesh = BoxMesh.new()
	_bolt_mesh.size = Vector3(0.037, 0.037, 0.70)
	_ground_ring = TorusMesh.new()
	_ground_ring.inner_radius = 0.81
	_ground_ring.outer_radius = 0.87
	_ground_ring.rings = 16
	_ground_ring.ring_segments = 5
	_side_materials.append(_unlit(Color("#79caba")))
	_side_materials.append(_unlit(Color("#db8061")))

func _unlit(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material

func sync(frame: Dictionary) -> void:
	var id := str(frame.get("battle_id", ""))
	var starting := id != _id
	if starting:
		for group in _groups.values():
			group.root.queue_free()
		_groups.clear()
		_id = id
		_elapsed = 0.0
	var active := {}
	var tick := int(frame.get("tick", 0))
	for unit in frame.get("attacker", []) + frame.get("defender", []):
		active[unit.id] = true
		var entering := not _groups.has(unit.id)
		if entering:
			_groups[unit.id] = _make_company(unit)
		var group: Dictionary = _groups[unit.id]
		var friendly: bool = unit.side == "attacker"
		var back: bool = unit.slot.begins_with("B")
		var ready := int(unit.get("ready_at", 0))
		var forward := clampf(float(tick) / maxi(1, ready), 0.0, 1.0)
		var distance := 0.0 if unit.type == "archer" else (1.0 if back else 3.1)
		var z := ((5.62 if back else 4.31) - distance * forward) * (1.0 if friendly else -1.0)
		var x: float = RANK_X.get(unit.slot.right(1), 0.0)
		group.target = Vector3(x, _board.height_at(x, z) + 0.025, z)
		group.walking = distance > 0.0 and tick < ready and tick > 0
		if entering or id.begins_with("preview:"):
			group.root.position = group.target
		var lively := int(unit.hp) > 0
		group.root.visible = lively
		var percent: int = ceilf(100.0 * float(unit.hp) / maxi(1, int(unit.max_hp)))
		if group.health != percent:
			group.health = percent
			group.insignia.text = str(NAMES.get(unit.type, unit.type)) + (" · %d%%" % percent if not id.begins_with("preview:") else "")
	for old_id in _groups.keys():
		if not active.has(old_id):
			_groups[old_id].root.queue_free()
			_groups.erase(old_id)
	var convoy: Dictionary = frame.get("escort", {})
	if not convoy.is_empty() and not convoy.arrived and int(convoy.hp) > 0:
		if not is_instance_valid(_escort_wagon):
			_escort_wagon = _board.add_mesh(self, "wagon", Vector3.ZERO, 1.03)
		_escort_wagon.visible = true
		_escort_wagon.position = Vector3(lerpf(-9.0, 9.0, float(convoy.progress) / 400.0), 0.12, 6.71)
		_escort_wagon.rotation.y = -PI / 2.0
	elif is_instance_valid(_escort_wagon):
		_escort_wagon.visible = false

func _process(delta: float) -> void:
	if paused or _id.begins_with("preview:"):
		return
	_elapsed += delta
	for group in _groups.values():
		if not group.root.visible:
			continue
		group.attack = maxf(0.0, float(group.attack) - delta)
		group.shock = maxf(0.0, float(group.shock) - delta)
		var strike := sin(float(group.attack) * PI / 0.20) * 0.38
		var target: Vector3 = group.target + group.heading * strike
		group.root.position = group.root.position.lerp(target, minf(delta * 12.0, 1.0))
		group.pieces.position.y = absf(sin(_elapsed * 14.5 + float(group.seed))) * (0.115 if group.walking else 0.024)
		group.pieces.rotation.x = float(group.shock) * (-0.63 if group.friendly else 0.63)

func hit(events: Array) -> void:
	for event in events:
		if event.type != "attack" or not _groups.has(event.from):
			continue
		var origin: Dictionary = _groups[event.from]
		var start: Vector3 = origin.root.position + Vector3(0, 0.94, 0)
		var finish := Vector3(0, 1.0, -6.7)
		if _groups.has(event.to):
			var target: Dictionary = _groups[event.to]
			finish = target.root.position + Vector3(0, 0.75, 0)
			target.shock = 0.17
		elif event.to != "gate":
			continue
		origin.attack = 0.20
		origin.heading = Vector3(finish.x - start.x, 0, finish.z - start.z).normalized()
		if origin.kind in ["archer", "siege"]:
			_draw_shot(start, finish)

func _draw_shot(start: Vector3, finish: Vector3) -> void:
	if start.distance_squared_to(finish) < 0.02:
		return
	var next := MeshInstance3D.new()
	next.mesh = _bolt_mesh
	next.material_override = _bolt_style
	next.position = start
	add_child(next)
	next.look_at(finish)
	var flight := create_tween()
	flight.tween_property(next, "position", finish, 0.24)
	flight.tween_callback(next.queue_free)

func _make_company(unit: Dictionary) -> Dictionary:
	var friendly: bool = unit.side == "attacker"
	var root := Node3D.new()
	add_child(root)
	var emblem := MeshInstance3D.new()
	emblem.mesh = _ground_ring
	emblem.scale = Vector3(1.47, 0.26, 0.82)
	emblem.position = Vector3(0, 0.04, 0)
	emblem.material_override = _side_materials[0 if friendly else 1]
	root.add_child(emblem)
	var group := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = ConquestArt.model(unit.type, not friendly)
	var wide: bool = unit.type in ["cavalry", "siege"]
	batch.instance_count = 4 if wide else 5
	for index in range(batch.instance_count):
		var lane := index % 2 if wide else index % 3
		var row := floori(index / (2.0 if wide else 3.0))
		var location := Vector3((lane - (0.5 if wide else 1.0)) * (1.03 if wide else 0.72) + row * (0.0 if wide else 0.33),
			0, (row - 0.5) * (0.83 if wide else 0.73))
		var direction := Basis(Vector3.UP, (0.0 if friendly else PI) + (index % 3 - 1) * 0.08)
		batch.set_instance_transform(index, Transform3D(direction, location))
	group.multimesh = batch
	root.add_child(group)
	var nameplate := Label3D.new()
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.no_depth_test = true
	nameplate.font = CJK
	nameplate.font_size = 52
	nameplate.outline_size = 17
	nameplate.pixel_size = 0.0072
	nameplate.outline_modulate = Color("#263330")
	nameplate.modulate = Color("#c5f4e1") if friendly else Color("#ffcfb4")
	nameplate.position.y = 2.81 if unit.type == "cavalry" else 2.22
	root.add_child(nameplate)
	return {"root": root, "pieces": group, "insignia": nameplate, "health": -1, "target":Vector3.ZERO,
		"kind": unit.type, "friendly": friendly, "walking": false, "heading": Vector3.FORWARD,
		"attack": 0.0, "shock": 0.0, "seed": float(hash(str(unit.id)) % 24)}
