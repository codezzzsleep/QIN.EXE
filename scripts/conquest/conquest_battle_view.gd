class_name ConquestBattleView
extends Node3D
## Animates companies from the current simulation snapshot and attack events.

const RANK_X := {"L": -4.65, "C": 0.0, "R": 4.65}
const FRONT_Z := 3.25
const BACK_Z := 6.80
const COMPANY_WIDTH := 3.55
const COMPANY_DEPTH := 2.85
const SPACING := 0.12
const NAMES := {"infantry": "步阵", "archer": "弩队", "cavalry": "骑兵", "siege": "攻城队"}
const CJK = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const QIN := Color("#91dec9")
const ENEMY := Color("#f8a47d")

var _board: ConquestTerrainAdapter
var _groups: Dictionary = {}
var _pads: Dictionary = {}
var _id := ""
var _escort_wagon: MeshInstance3D
var _bolt_style: StandardMaterial3D
var _bolt_mesh: BoxMesh
var _spark_mesh: BoxMesh
var _meters: Array[Array] = []
var _elapsed := 0.0
var paused := false

func setup(board: ConquestTerrainAdapter) -> void:
	_board = board
	_bolt_style = StandardMaterial3D.new()
	_bolt_style.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_style.albedo_color = Color("#ffdc92")
	_bolt_mesh = BoxMesh.new()
	_bolt_mesh.size = Vector3(0.055, 0.044, 0.72)
	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.095, 0.095, 0.43)
	for pigment in [QIN, ENEMY]:
		var steps: Array[ImageTexture] = []
		for step in range(21):
			var image := Image.create(64, 8, false, Image.FORMAT_RGBA8)
			image.fill(Color("#242b27"))
			if step > 0:
				image.fill_rect(Rect2i(2, 2, step * 3, 4), pigment)
			steps.append(ImageTexture.create_from_image(image))
		_meters.append(steps)

func slot_point(slot: String, friendly: bool) -> Vector3:
	var x: float = RANK_X.get(slot.right(1), 0.0)
	var z := (BACK_Z if slot.begins_with("B") else FRONT_Z) * (1.0 if friendly else -1.0)
	return Vector3(x, _board.height_at(x, z), z)

func show_pads(slots: Array, formation: Dictionary, open: Array, selected: String) -> void:
	if _pads.is_empty():
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(2.12, 1.59)
		var shader := Shader.new()
		shader.code = """
			shader_type spatial;
			render_mode unshaded, depth_draw_never, shadows_disabled;
			uniform vec4 tint : source_color;
			void fragment() {
				vec2 d = abs(UV * 2.0 - 1.0);
				float border = max(d.x, d.y);
				float edge = smoothstep(0.91, 0.965, border);
				float corner = smoothstep(0.53, 0.64, min(d.x, d.y));
				ALBEDO = tint.rgb;
				ALPHA = (0.16 + edge * (0.24 + corner * 0.47)) * tint.a;
			}
		"""
		for slot in slots:
			var pad := MeshInstance3D.new()
			pad.mesh = mesh
			var material := ShaderMaterial.new()
			material.shader = shader
			pad.material_override = material
			pad.position = slot_point(slot, true) + Vector3.UP * 0.058
			add_child(pad)
			_pads[slot] = pad
	for slot in _pads:
		var pad: MeshInstance3D = _pads[slot]
		var anchored: bool = not str(formation.get(slot, "")).is_empty()
		var color := Color("#e8c77b") if (not selected.is_empty() and open.has(slot)) else QIN
		if not open.has(slot):
			color = Color("#aaa69465")
		elif not anchored and selected.is_empty():
			color.a = 0.68
		pad.material_override.set_shader_parameter("tint", color)
		pad.show()

func sync(frame: Dictionary) -> void:
	var id := str(frame.get("battle_id", ""))
	if id != _id:
		for group in _groups.values():
			group.root.hide()
			group.root.queue_free()
		_groups.clear()
		_id = id
		_elapsed = 0.0
	var preview := id.begins_with("preview:")
	var parade := id.begins_with("victory:")
	if not preview:
		for pad: MeshInstance3D in _pads.values():
			pad.hide()
	var active := {}
	var tick := int(frame.get("tick", 0))
	var parade_index := 0
	for unit in frame.get("attacker", []) + frame.get("defender", []):
		active[unit.id] = true
		if _groups.has(unit.id) and _groups[unit.id].kind != unit.type:
			_groups[unit.id].root.hide()
			_groups[unit.id].root.queue_free()
			_groups.erase(unit.id)
		var entering := not _groups.has(unit.id)
		if entering:
			_groups[unit.id] = _make_company(unit, frame.get("compact", false))
		var group: Dictionary = _groups[unit.id]
		var point := slot_point(unit.slot, group.friendly)
		var back: bool = unit.slot.begins_with("B")
		var ready := int(unit.get("ready_at", 0))
		var forward := clampf(float(tick) / maxi(1, ready), 0.0, 1.0)
		var distance := 0.0 if unit.type == "archer" else (0.22 if back else 1.24)
		if parade:
			point.x = (float(parade_index % 3) - 1.0) * 4.15 + 0.50
			point.z = 0.42 + floori(float(parade_index) / 3.0) * 3.55
			group.pieces.rotation.y = PI
			parade_index += 1
		else:
			point.z -= distance * forward * (1.0 if group.friendly else -1.0)
		point.y = _board.height_at(point.x, point.z) + 0.034
		group.target = point
		group.walking = distance > 0.0 and tick < ready and tick > 0
		if entering or preview or parade:
			group.root.position = group.target
		group.root.visible = int(unit.hp) > 0
		group.nameplate.visible = preview and not group.friendly
		group.meter.visible = not (preview or parade)
		var rate := clampf(float(unit.hp) / float(maxi(1, int(unit.max_hp))), 0.0, 1.0)
		var meter_texture: Texture2D = _meters[0 if group.friendly else 1][ceili(rate * 20.0)]
		if group.meter.texture != meter_texture:
			group.meter.texture = meter_texture
	for old_id in _groups.keys():
		if not active.has(old_id):
			_groups[old_id].root.queue_free()
			_groups.erase(old_id)
	var convoy: Dictionary = frame.get("escort", {})
	if not convoy.is_empty() and not convoy.arrived and int(convoy.hp) > 0:
		if not is_instance_valid(_escort_wagon):
			_escort_wagon = _board.add_mesh(self, "wagon", Vector3.ZERO, 1.03)
		_escort_wagon.show()
		_escort_wagon.position = Vector3(lerpf(-9.0, 9.0, float(convoy.progress) / 400.0), 0.12, 10.15)
		_escort_wagon.rotation.y = -PI / 2.0
	elif is_instance_valid(_escort_wagon):
		_escort_wagon.hide()

func _process(delta: float) -> void:
	if paused or _id.begins_with("preview:") or _id.begins_with("victory:"):
		return
	_elapsed += delta
	for group in _groups.values():
		if not group.root.visible:
			continue
		group.attack = maxf(0.0, float(group.attack) - delta)
		group.shock = maxf(0.0, float(group.shock) - delta)
		var strike := sin(float(group.attack) * PI / 0.27) * 0.18
		var target: Vector3 = group.target + group.heading * strike
		group.root.position = group.root.position.lerp(target, minf(delta * 12.0, 1.0))
		group.pieces.position.y = absf(sin(_elapsed * 14.5 + float(group.seed))) * (0.100 if group.walking else 0.013)
		group.pieces.rotation.x = float(group.shock) * (-0.27 if group.friendly else 0.27)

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
			target.shock = 0.23
		elif event.to == "escort" and is_instance_valid(_escort_wagon):
			finish = _escort_wagon.position + Vector3.UP * 0.63
		elif event.to != "gate":
			continue
		origin.attack = 0.27
		origin.heading = Vector3(finish.x - start.x, 0, finish.z - start.z).normalized()
		if origin.kind in ["archer", "siege"]:
			_draw_shot(start, finish)
		else:
			_hit_spark(start.lerp(finish, 0.64))

func _draw_shot(start: Vector3, finish: Vector3) -> void:
	if start.distance_squared_to(finish) < 0.02:
		return
	var bolt := MeshInstance3D.new()
	bolt.mesh = _bolt_mesh
	bolt.material_override = _bolt_style
	bolt.position = start
	add_child(bolt)
	bolt.look_at(finish)
	var flight := create_tween()
	flight.tween_property(bolt, "position", finish, 0.22)
	flight.tween_callback(_hit_spark.bind(finish))
	flight.tween_callback(bolt.queue_free)

func _hit_spark(point: Vector3) -> void:
	if not is_inside_tree():
		return
	var spark := MeshInstance3D.new()
	spark.mesh = _spark_mesh
	spark.material_override = _bolt_style
	spark.position = point
	spark.rotation = Vector3(0.72, point.x, 0.86)
	add_child(spark)
	var fade := create_tween().set_parallel()
	fade.tween_property(spark, "scale", Vector3.ONE * 0.06, 0.21)
	fade.tween_property(spark, "position:y", point.y + 0.28, 0.21)
	fade.chain().tween_callback(spark.queue_free)

static func company_transforms(bounds: AABB, kind: String, compact: bool, friendly: bool) -> Array[Transform3D]:
	var wide := compact or kind in ["cavalry", "siege"]
	var instances := 4 if wide else 5
	var columns := 2 if wide else 3
	var model_scale := minf(1.0, minf((COMPANY_WIDTH / columns - SPACING) / maxf(0.01, bounds.size.x),
		(COMPANY_DEPTH / 2.0 - SPACING) / maxf(0.01, bounds.size.z)))
	var step := Vector2(bounds.size.x, bounds.size.z) * model_scale + Vector2.ONE * SPACING
	var direction := Basis(Vector3.UP, 0.0 if friendly else PI).scaled(Vector3.ONE * model_scale)
	var center := bounds.get_center()
	var offset := direction * Vector3(center.x, 0, center.z)
	var transforms: Array[Transform3D] = []
	for index in range(instances):
		var row := floori(float(index) / columns)
		var count := mini(columns, instances - row * columns)
		var x := (index % columns - (count - 1) * 0.5) * step.x
		var location := Vector3(x, 0, (row - 0.5) * step.y) - offset
		transforms.append(Transform3D(direction, location))
	return transforms

func _make_company(unit: Dictionary, compact: bool) -> Dictionary:
	var friendly: bool = unit.side == "attacker"
	var root := Node3D.new()
	add_child(root)
	if not compact:
		_board.add_contact(root, Vector3.ZERO, Vector2(1.43, 0.94))
	var group := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = ConquestArt.model(unit.type, not friendly, compact)
	var bounds := batch.mesh.get_aabb()
	var transforms := company_transforms(bounds, unit.type, compact, friendly)
	batch.instance_count = transforms.size()
	for index in range(batch.instance_count):
		batch.set_instance_transform(index, transforms[index])
	group.multimesh = batch
	root.add_child(group)
	var plate_height := (transforms[0] * bounds.end).y + 0.37
	var nameplate := Label3D.new()
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.font = CJK
	nameplate.font_size = 56
	nameplate.text = str(NAMES.get(unit.type, unit.type))
	nameplate.outline_size = 13
	nameplate.pixel_size = 0.0080
	nameplate.outline_modulate = Color("#272c25")
	nameplate.modulate = QIN if friendly else ENEMY
	nameplate.position.y = plate_height
	root.add_child(nameplate)
	var meter := Sprite3D.new()
	meter.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	meter.pixel_size = 0.020
	meter.position.y = plate_height
	root.add_child(meter)
	return {"root": root, "pieces": group, "target": Vector3.ZERO, "nameplate": nameplate,
		"meter": meter, "kind": unit.type, "friendly": friendly, "walking": false,
		"heading": Vector3.FORWARD, "attack": 0.0, "shock": 0.0, "seed": float(hash(str(unit.id)) % 24)}
