extends Node3D

const MAINLAND := {
	"Q01": Vector2(48, 5), "Q02": Vector2(92, 8), "Q03": Vector2(123, -39),
	"Q04": Vector2(157, -58), "Q05": Vector2(200, -82), "Q06": Vector2(125, 40),
	"Q07": Vector2(166, 43), "Q08": Vector2(133, 89), "Q09": Vector2(175, 100),
	"Q10": Vector2(220, 108), "Q11": Vector2(254, -76), "Q12": Vector2(236, -9)
}
const THEATRES := [Vector2(-113, -133), Vector2(-121, 126), Vector2(-251, 21),
	Vector2(-364, -81), Vector2(287, 198), Vector2(507, 123)]
const OUTPOSTS := [Vector2(-25, 14), Vector2(25, -17), Vector2(1, 50)]
const ANGLE := Vector3(7.0, 21.5, 25.0)

var camera: Camera3D
var camp: ConquestTerrainAdapter
var battle: ConquestTerrainAdapter
var battlefield: ConquestBattleView
var convoys: ConquestLogisticsView
var focus := Vector3.ZERO
var zoom := 17.5
var drag_distance := 0.0
var discovered: Dictionary = {}
var _frontier_key: Array = []
var _path_mesh: MeshInstance3D
var _camera_motion: Tween
var _clouds: Dictionary = {}
var _settlements: Dictionary = {}
var _active := ""

func build(sites: Dictionary) -> void:
	process_priority = -5
	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = Environment.new()
	atmosphere.environment.background_mode = Environment.BG_COLOR
	atmosphere.environment.background_color = Color("#263b3a")
	atmosphere.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.environment.ambient_light_color = Color("#f2e8ce")
	atmosphere.environment.ambient_light_energy = 0.68
	add_child(atmosphere)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -38, 0)
	sun.light_color = Color("#fff0d3")
	sun.light_energy = 1.09
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 1100.0
	add_child(camera)
	camera.current = true
	_landscape()
	_distant_river()
	camp = ConquestTerrainAdapter.new()
	add_child(camp)
	camp.build_conquest(true, false)
	convoys = ConquestLogisticsView.new()
	camp.add_child(convoys)
	convoys.setup(camp)
	_create_sites(sites)
	_apply_camera()

func _process(_delta: float) -> void:
	_apply_camera()

func site_point(id: String) -> Vector3:
	var location: Vector2 = MAINLAND.get(id, Vector2.ZERO)
	if id.begins_with("W"):
		var region := clampi(id.substr(1, 1).to_int() - 1, 0, THEATRES.size() - 1)
		var slot := clampi(id.right(1).to_int() - 1, 0, OUTPOSTS.size() - 1)
		location = THEATRES[region] + OUTPOSTS[slot]
	return Vector3(location.x, 0.0, location.y)

func prepare_site(id: String) -> void:
	if _active == id and is_instance_valid(battle):
		return
	if is_instance_valid(battle):
		battle.hide()
		battle.queue_free()
	_active = id
	battle = ConquestTerrainAdapter.new()
	battle.position = site_point(id)
	add_child(battle)
	battle.build_conquest(false, false)
	battlefield = ConquestBattleView.new()
	battle.add_child(battlefield)
	battlefield.setup(battle)
	for key in _settlements:
		_settlements[key].visible = discovered.has(key) and key != _active

func sync_frontier(sites: Dictionary, campaign: ConquestCore) -> void:
	var owned: Dictionary = campaign.map.owned
	var imperial := campaign.economy.has_unlock("empire")
	var frontier: Array = []
	for id in sites:
		var can_see: bool = (id.begins_with("Q") or imperial) and campaign.map.is_reachable(id)
		if can_see:
			discovered[id] = true
			frontier.append(id)
		else:
			discovered.erase(id)
		_clouds[id].visible = not can_see
		_settlements[id].visible = can_see and id != _active
	var key := [frontier, owned.keys()]
	if key != _frontier_key:
		_frontier_key = key
		_draw_paths(sites, owned)

func fly_to(destination: Vector3, height: float, transition: float = 0.46) -> void:
	_stop_motion()
	var horizontal := camera.basis.x
	var frame := destination - horizontal * height * 0.18
	frame.y = 0.0
	if transition <= 0.0:
		focus = frame
		zoom = height
		_apply_camera()
		return
	_camera_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_camera_motion.tween_property(self, "focus", frame, transition)
	_camera_motion.tween_property(self, "zoom", height, transition)

func move_by(amount: Vector3) -> void:
	_stop_motion()
	focus.x = clampf(focus.x + amount.x, -460.0, 610.0)
	focus.z = clampf(focus.z + amount.z, -260.0, 300.0)
	_apply_camera()

func drag(from: Vector2, to: Vector2) -> void:
	drag_distance += from.distance_to(to)
	move_by(_ground_at(from) - _ground_at(to))

func zoom_at(point: Vector2, amount: float) -> void:
	_stop_motion()
	var anchor := _ground_at(point)
	zoom = clampf(zoom * amount, 9.5, 425.0)
	_apply_camera()
	move_by(anchor - _ground_at(point))

func _ground_at(point: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	return origin - ray * (origin.y / ray.y)

func _stop_motion() -> void:
	if _camera_motion != null:
		_camera_motion.kill()
		_camera_motion = null

func _apply_camera() -> void:
	camera.size = zoom
	camera.position = focus + ANGLE * maxf(1.0, zoom / 34.0)
	camera.look_at(focus, Vector3.UP)

func _land_height(at: Vector2) -> float:
	var east := 1.0 - ((at - Vector2(102, 12)) / Vector2(222, 160)).length()
	var west := 1.0 - ((at - Vector2(-214, -26)) / Vector2(236, 153)).length()
	var south := 1.0 - ((at - Vector2(-110, 105)) / Vector2(94, 129)).length()
	var islands := 1.0 - ((at - Vector2(284, 208)) / Vector2(91, 77)).length()
	var far_coast := 1.0 - ((at - Vector2(517, 116)) / Vector2(97, 126)).length()
	var edge := maxf(maxf(east, west), maxf(south, maxf(islands, far_coast)))
	return edge + 0.065 * sin(at.x * 0.045 + cos(at.y * 0.07)) + 0.035 * cos(at.y * 0.09 - at.x * 0.04)

func _ground_color(at: Vector2, land: float) -> Color:
	if land < 0.0:
		var sea := Color("#244e52").lerp(Color("#5d8a7a"), smoothstep(-0.15, 0.0, land))
		return sea.lightened(0.038 * sin(at.x * 0.051 + at.y * 0.042))
	var ridge := sin(at.x * 0.083 + sin(at.y * 0.041)) * cos(at.y * 0.069) * 0.5 + 0.5
	var shade := Color("#778366").lerp(Color("#a5a17a"), ridge)
	var home := 1.0 - smoothstep(18.0, 102.0, at.length())
	shade = shade.lerp(Color("#718547").lerp(Color("#acb468"), ridge), home)
	return Color("#b5a984").lerp(shade, smoothstep(0.0, 0.24, land))

func _landscape() -> void:
	var land := SurfaceTool.new()
	land.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-506, 660, 14):
		for z in range(-345, 356, 14):
			for corner in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]:
				var at: Vector2 = Vector2(x, z) + corner * 14.0
				var relief := _land_height(at)
				land.set_color(_ground_color(at, relief))
				land.set_normal(Vector3.UP)
				land.add_vertex(Vector3(at.x, -2.2 + clampf(relief * 0.94, -1.0, 0.8), at.y))
	land.index()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	var terrain := MeshInstance3D.new()
	terrain.mesh = land.commit()
	terrain.material_override = material
	add_child(terrain)

func _distant_river() -> void:
	var stream := SurfaceTool.new()
	stream.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-91, 94, 2):
		for corner in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]:
			var px: float = x + corner.x * 2.0
			var z: float = ConquestTerrainAdapter.royal_river(px) + (corner.y - 0.5) * 6.65
			stream.set_normal(Vector3.UP)
			stream.set_uv(Vector2((px + 91.0) / 185.0, corner.y))
			stream.add_vertex(Vector3(px, -1.08, z))
	var bank := MeshInstance3D.new()
	bank.mesh = stream.commit()
	var material := ShaderMaterial.new()
	material.shader = ConquestTerrainAdapter.WATER_SHADER
	material.set_shader_parameter("grain", ConquestTerrainAdapter.GRAIN)
	bank.material_override = material
	add_child(bank)

func _create_sites(sites: Dictionary) -> void:
	var fog_shader := Shader.new()
	fog_shader.code = """
		shader_type spatial;
		render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
		uniform float seed;
		void fragment() {
			vec2 p = (UV - 0.5) * 2.0;
			vec2 flow = UV * 9.0 + vec2(TIME * 0.075 + seed, seed * 0.34);
			float wisps = sin(flow.x * 1.9 + sin(flow.y * 2.5)) * 0.29;
			wisps += sin(flow.y * 2.6 - flow.x * 0.73) * 0.21;
			wisps += cos(flow.x * 3.9 + flow.y * 4.8) * 0.12;
			float edge = length(p) + wisps * 0.12;
			ALBEDO = mix(vec3(0.58, 0.68, 0.68), vec3(0.87, 0.87, 0.79), 0.57 + wisps * 0.62);
			ALPHA = 1.0 - smoothstep(0.68, 1.03, edge);
		}
	"""
	for id in sites:
		var at := site_point(id)
		var cloud := MeshInstance3D.new()
		var cover := PlaneMesh.new()
		cover.size = Vector2(105, 84) if id.begins_with("W") else Vector2(72, 62)
		cloud.mesh = cover
		var material := ShaderMaterial.new()
		material.shader = fog_shader
		material.set_shader_parameter("seed", float(_clouds.size()) * 1.31)
		cloud.material_override = material
		cloud.position = at + Vector3(0, 7.0, 0)
		add_child(cloud)
		_clouds[id] = cloud
		var fort := MeshInstance3D.new()
		fort.mesh = ConquestArt.model("watchtower")
		fort.position = at + Vector3.DOWN * 1.2
		fort.scale = Vector3.ONE * 2.15
		add_child(fort)
		_settlements[id] = fort

func _draw_paths(sites: Dictionary, owned: Dictionary) -> void:
	if is_instance_valid(_path_mesh):
		_path_mesh.queue_free()
	var paths := SurfaceTool.new()
	paths.begin(Mesh.PRIMITIVE_TRIANGLES)
	for id in discovered:
		var previous: Array = sites[id].get("prereqs", [])
		if id == "Q01":
			previous = [""]
		for from_id in previous:
			if not from_id.is_empty() and not discovered.has(from_id):
				continue
			var start := site_point(from_id)
			var end := site_point(id)
			var side := (end - start).normalized().cross(Vector3.UP) * (0.9 if owned.has(id) else 0.58)
			paths.set_color(Color("#d9b769") if owned.has(id) else Color("#c4af87"))
			for at in [start - side, start + side, end - side, start + side, end + side, end - side]:
				paths.set_normal(Vector3.UP)
				paths.add_vertex(Vector3(at.x, -1.02, at.z))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_path_mesh = MeshInstance3D.new()
	_path_mesh.mesh = paths.commit()
	_path_mesh.material_override = material
	add_child(_path_mesh)
