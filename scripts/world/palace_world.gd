class_name PalaceWorld
extends Node3D
## Real third-person locomotion/camera and proximity; never changes campaign state.
signal interaction_requested(id: String)
signal movement_observed
const SPEED := 4.6
const TARGETS := {
	"zhao":Vector3(-4,0,0),"meng":Vector3(4,0,-1),
	"yan":Vector3(-4,0,-4),
	"accounts":Vector3(5.8,0,-5.5),"desk":Vector3(0,0,-9),
	"terminal":Vector3(-5.8,0,-5.5),"door":Vector3(0,0,12)
}
var player: CharacterBody3D
var avatar: Node3D
var camera: Camera3D
var world_env: WorldEnvironment
var target_id := "zhao"
var active := false
var blocked := false
var yaw := 0.0
var pitch := 0.38
var distance := 6.8
var orbiting := false
var click_destination := Vector3.ZERO
var walking_to_click := false
var click_interaction := ""
var walk_time := 0.0
var moving := false
var travel := 0.0
var last_sent_position := Vector3.ZERO
var marker: MeshInstance3D
var destination_marker: MeshInstance3D
var target_label: Label3D
var actors: Dictionary = {}
var interaction_points: Dictionary = {}
var gold: StandardMaterial3D
var stone: StandardMaterial3D
var darkwood: StandardMaterial3D
var redwood: StandardMaterial3D
var lamps: Array[OmniLight3D] = []
var time := 0.0
var last_snapshot := -1.0
var pickup_flash := 0.0
var input_enabled := true
var orbit_pixels := Vector2.ZERO
var camera_position := Vector3.ZERO
var navigation_grid: AStarGrid2D
var path_points: Array[Vector3] = []
var path_index := 0
var grouped_at_accounts := false
var npc_bodies: Dictionary = {}
var staging: Tween
var material_cache: Dictionary = {}
var software_renderer := false
var adapter := ""
var waiting_for_discussion := false

func _ready() -> void:
	name = "WalkablePalace"
	adapter=RenderingServer.get_video_adapter_name()
	if OS.has_feature("web"):
		var web_adapter: Variant=JavaScriptBridge.eval("(()=>{const gl=document.querySelector('canvas')?.getContext('webgl2');const ext=gl?.getExtension('WEBGL_debug_renderer_info');return ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):'';})()",true)
		if web_adapter is String and not web_adapter.is_empty():adapter=web_adapter
	software_renderer="swiftshader" in adapter.to_lower() or "llvmpipe" in adapter.to_lower() or "software" in adapter.to_lower()
	gold = material(Color("#a2854f"),0.7,0.3)
	stone = material(Color("#7e858b"),0.12,0.7)
	if ResourceLoader.exists("res://assets/palace/stone_floor.jpg"):
		stone.albedo_texture = load("res://assets/palace/stone_floor.jpg")
		stone.uv1_scale = Vector3(6,9,1)
	darkwood = material(Color("#211c1b"),0.15,0.48)
	redwood = material(Color("#53272a"),0.08,0.45)
	build_environment()
	build_palace()
	bake_meshes(self)
	build_player()
	build_people()
	build_targets()
	build_navigation()
	update_camera(1.0)
	set_physics_process(false)

func material(color: Color, metallic: float=0.0, roughness: float=0.7) -> StandardMaterial3D:
	var key:=str(color)+str(metallic)+str(roughness)
	if material_cache.has(key):return material_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if software_renderer:m.shading_mode=BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material_cache[key]=m
	return m

func bake_meshes(parent: Node3D, exclude: Array[String]=[]) -> void:
	# Batch authored geometry by material. Collision and animated body parts stay separate.
	var groups: Dictionary={}
	var originals: Array[Node]=[]
	for child in parent.get_children():
		if child is MeshInstance3D and str(child.name) not in exclude:
			var mat: Material=child.material_override
			if mat==null:continue
			var key:=mat.get_instance_id()
			if not groups.has(key):
				var surface:=SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key]={"surface":surface,"material":mat}
			groups[key]["surface"].append_from(child.mesh,0,child.transform)
			originals.append(child)
	for entry in groups.values():
		var combined:=entry["surface"].commit() as ArrayMesh
		if combined!=null:mesh(parent,combined,Vector3.ZERO,entry["material"])
	for original in originals:
		parent.remove_child(original)
		original.free()

func mesh(parent: Node3D, shape: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = shape
	m.material_override = mat
	parent.add_child(m)
	m.position = pos
	return m

func box(parent: Node3D, pos: Vector3, dimensions: Vector3, mat: Material, collision: bool=false) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dimensions
	var m := mesh(parent,shape,pos,mat)
	if collision:
		var body := StaticBody3D.new()
		parent.add_child(body)
		body.position = pos
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = dimensions
		c.shape = s
		body.add_child(c)
	return m

func cylinder(parent: Node3D,pos: Vector3,bottom: float,top: float,height: float,mat: Material,sides: int=16) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = height
	shape.radial_segments = sides
	return mesh(parent,shape,pos,mat)

func sphere(parent: Node3D,pos: Vector3,radius: float,mat: Material) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius*2
	shape.radial_segments = 16
	shape.rings = 8
	return mesh(parent,shape,pos,mat)

func build_environment() -> void:
	world_env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#192733")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#8c9fad")
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = e
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#abc8da")
	sun.light_energy = 1.1
	sun.rotation_degrees = Vector3(-48,-20,0)
	sun.shadow_enabled = not software_renderer
	sun.directional_shadow_max_distance = 35
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#f2c98d")
	fill.light_energy = 0.65
	fill.rotation_degrees = Vector3(-30,145,0)
	add_child(fill)

func build_palace() -> void:
	box(self,Vector3(0,-0.2,0),Vector3(23,0.4,32),stone,true)
	var joint := material(Color("#777e85"))
	for x in range(-11,12,2):
		box(self,Vector3(x,0.006,0),Vector3(0.012,0.008,32),joint)
	for z in range(-16,17,2):
		box(self,Vector3(0,0.009,z),Vector3(23,0.008,0.012),joint)
	var carpet := material(Color("#5b2026"),0,0.95)
	box(self,Vector3(0,0.022,0),Vector3(3.5,0.035,27),carpet)
	for x in [-1.76,1.76]: box(self,Vector3(x,0.045,0),Vector3(0.055,0.015,27),gold)
	for side in [-1,1]:
		box(self,Vector3(side*11.5,3,0),Vector3(0.4,6,32),darkwood,true)
		for z in [-12,-6,0,6,12]:
			var x: float = side*8.9
			cylinder(self,Vector3(x,2.5,z),0.42,0.33,5,redwood)
			box(self,Vector3(x,0.24,z),Vector3(1.05,0.48,1.05),stone,true)
			for y in [0.55,4.55]: cylinder(self,Vector3(x,y,z),0.44,0.44,0.12,gold)
			box(self,Vector3(x,5,z),Vector3(1.2,0.25,1.4),redwood)
			box(self,Vector3(x,5.18,z),Vector3(1.5,0.12,1.15),gold)
			for k in range(6):
				box(self,Vector3(side*11.24,1.3+k*0.42,z),Vector3(0.08,0.04,4.4),gold)
			lantern(Vector3(side*7.2,2.7,z))
	box(self,Vector3(0,3,-15.5),Vector3(23,6,0.6),redwood,true)
	box(self,Vector3(-7,2.6,15.5),Vector3(9,5.2,0.6),redwood,true)
	box(self,Vector3(7,2.6,15.5),Vector3(9,5.2,0.6),redwood,true)
	box(self,Vector3(0,5.6,15.5),Vector3(23,0.6,0.7),darkwood)
	# Visible roof beams rather than a closed ceiling that blocks the following camera.
	for z in [-13,-6,1,8,15]:
		box(self,Vector3(0,5.5,z),Vector3(23,0.35,0.42),redwood)
		for x in [-5,5]: box(self,Vector3(x,5.0,z),Vector3(0.7,0.2,1.5),gold)
	box(self,Vector3(0,0.1,-12.2),Vector3(7.6,0.2,4.8),darkwood)
	box(self,Vector3(0,0.22,-12.85),Vector3(6.2,0.16,3.2),redwood)
	box(self,Vector3(0,0.32,-13.2),Vector3(5.4,0.12,2.5),gold)
	box(self,Vector3(0,1.42,-13.32),Vector3(2.6,2.55,0.52),darkwood,true)
	box(self,Vector3(0,2.76,-13.32),Vector3(2.92,0.16,0.62),gold)
	for x in [-1.24,1.24]:
		cylinder(self,Vector3(x,0.85,-12.8),0.14,0.12,1.55,gold)
		box(self,Vector3(x,1.08,-12.55),Vector3(0.18,0.12,1.32),gold)
	box(self,Vector3(0,0.72,-12.88),Vector3(2.55,0.22,1.52),redwood)
	var relief := material(Color("#d4bd84"),0.7,0.35)
	if ResourceLoader.exists("res://assets/palace/bronze_relief.jpg"):
		relief.albedo_texture = load("res://assets/palace/bronze_relief.jpg")
	box(self,Vector3(0,3.2,-15.05),Vector3(5.6,3.6,0.1),relief)
	for x in [-3.0,3.0]: box(self,Vector3(x,3.2,-14.97),Vector3(0.12,4,0.15),gold)
	for y in [1.2,5.2]: box(self,Vector3(0,y,-14.97),Vector3(6.12,0.12,0.15),gold)
	desk(Vector3(0,0,-10.1),3.5,1.25)
	desk(Vector3(6.6,0,-6),2.8,1.5)
	for i in range(5):
		box(self,Vector3(5.65+i*0.42,0.95,-6),Vector3(0.31,0.045,0.76),material(Color("#d0b57d")))
	box(self,Vector3(0.5,0.97,-10.05),Vector3(0.9,0.035,0.65),material(Color("#d3bc8e")))
	box(self,Vector3(-0.8,1.05,-10.05),Vector3(0.24,0.22,0.24),material(Color("#9c382e"),0.2))
	var bronze_ding := material(Color("#546257"),0.72,0.34)
	var fire_core := material(Color("#ffd17a"))
	fire_core.emission_enabled = true
	fire_core.emission = Color("#ff9838")
	fire_core.emission_energy_multiplier = 2.4
	for x in [-5.8,5.8]:
		# Sculpted Qin 3-legged bronze Ding cauldron with twin ears and layered flames
		cylinder(self,Vector3(x,0.08,-10.5),0.56,0.50,0.16,stone,12)
		for leg_i in range(3):
			var a := leg_i*TAU/3.0
			cylinder(self,Vector3(x+cos(a)*0.30,0.42,-10.5+sin(a)*0.30),0.085,0.065,0.68,bronze_ding,10)
		sphere(self,Vector3(x,0.88,-10.5),0.46,bronze_ding).scale = Vector3(1.0,0.72,1.0)
		cylinder(self,Vector3(x,1.12,-10.5),0.44,0.52,0.14,gold,16)
		for side in [-1,1]:
			var ear := TorusMesh.new()
			ear.inner_radius = 0.08
			ear.outer_radius = 0.13
			mesh(self,ear,Vector3(x+side*0.48,1.24,-10.5),gold)
		sphere(self,Vector3(x,1.28,-10.5),0.26,fire_core).scale = Vector3(1.0,1.35,1.0)
		sphere(self,Vector3(x,1.46,-10.5),0.15,fire_core).scale = Vector3(0.8,1.5,0.8)
	var terminal_mat := material(Color("#276c6f"),0.75,0.22)
	terminal_mat.emission_enabled = true
	terminal_mat.emission = Color("#45e3dc")
	terminal_mat.emission_energy_multiplier = 1.15
	cylinder(self,Vector3(-5.8,0.12,-6),0.66,0.58,0.24,stone,8)
	cylinder(self,Vector3(-5.8,0.64,-6),0.46,0.34,0.86,darkwood,8)
	cylinder(self,Vector3(-5.8,1.08,-6),0.42,0.46,0.08,gold,16)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.49
	var ring := mesh(self,torus,Vector3(-5.8,1.58,-6),terminal_mat)
	ring.rotation_degrees.x = 65
	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = 0.25
	inner_torus.outer_radius = 0.30
	var inner_ring := mesh(self,inner_torus,Vector3(-5.8,1.58,-6),gold)
	inner_ring.rotation_degrees = Vector3(-48,32,20)
	sphere(self,Vector3(-5.8,1.58,-6),0.12,terminal_mat)
	# Exterior courtyard stays visible beyond the palace entrance.
	box(self,Vector3(0,-0.3,23),Vector3(23,0.3,16),stone)
	for x in [-10,10]:
		for z in [18,22,26]:
			cylinder(self,Vector3(x,0.4,z),0.45,0.4,0.8,stone)
			box(self,Vector3(x,0.5,z),Vector3(0.25,0.15,3.8),stone)

func desk(pos: Vector3,width: float,depth: float) -> void:
	box(self,pos+Vector3(0,0.85,0),Vector3(width,0.18,depth),redwood,true)
	for x in [-width*0.4,width*0.4]:
		for z in [-depth*0.35,depth*0.35]: box(self,pos+Vector3(x,0.4,z),Vector3(0.13,0.8,0.13),gold)
	box(self,pos+Vector3(0,0.95,0),Vector3(width+0.03,0.025,depth+0.03),darkwood)

func lantern(pos: Vector3) -> void:
	var glow := material(Color("#e2a24b"),0.1,0.7)
	glow.emission_enabled = true
	glow.emission = Color("#f5ab55")
	glow.emission_energy_multiplier = 0.25
	cylinder(self,pos,0.32,0.32,0.65,glow)
	for d in [-0.4,0.4]: cylinder(self,pos+Vector3(0,d,0),0.36,0.36,0.08,gold)
	box(self,pos+Vector3(0,0.8,0),Vector3(0.025,0.8,0.025),gold)
	# Emissive lanterns supply the visible flame; four local lights are enough
	# to warm the court without shading every batched wall with ten lights.
	if software_renderer or pos.z not in [-6.0, 0.0]:return
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = Color("#ffbc75")
	light.light_energy = 0.8
	light.omni_range = 7
	add_child(light)
	lamps.append(light)

func figure(role: String,robe_color: Color) -> Node3D:
	var body := Node3D.new()
	body.name = role
	var robe := material(robe_color,0.05,0.9)
	if role=="emperor" and ResourceLoader.exists("res://assets/palace/imperial_brocade.jpg"):
		robe.albedo_texture=load("res://assets/palace/imperial_brocade.jpg")
		robe.albedo_color=Color("#695e46")
		robe.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var skin := material(Color("#b99173"),0,0.9)
	var hair := material(Color("#171819"),0.1,0.65)
	var dress := mesh(body,folded_robe(),Vector3.ZERO,robe)
	dress.name = "Robe"
	var torso:=cylinder(body,Vector3(0,1.3,0),0.27,0.32,0.61,robe,20)
	torso.scale.z=0.65
	var belt := box(body,Vector3(0,1.03,0),Vector3(0.62,0.1,0.42),gold)
	box(body,Vector3(0,1.06,0.23),Vector3(0.13,0.13,0.035),gold)
	var collar := box(body,Vector3(0,1.58,0.05),Vector3(0.28,0.055,0.29),gold)
	cylinder(body,Vector3(0,1.65,0),0.09,0.09,0.15,skin,12)
	for side in [-1,1]:
		var lapel:=box(body,Vector3(side*0.1,1.38,0.22),Vector3(0.045,0.48,0.025),gold)
		lapel.rotation.z=side*0.4
	for side in [-1,1]:
		var arm := Node3D.new()
		arm.name = "LeftArm" if side < 0 else "RightArm"
		arm.position = Vector3(side*0.3,1.5,0)
		body.add_child(arm)
		var sleeve := cylinder(arm,Vector3(side*0.10,-0.25,0),0.19,0.13,0.58,robe,16)
		sleeve.rotation.z = side*0.32
		cylinder(arm,Vector3(side*0.2,-0.49,0.02),0.12,0.12,0.055,gold,12)
		var hand:=sphere(arm,Vector3(side*0.2,-0.56,0.04),0.072,skin)
		hand.scale=Vector3(0.72,1.2,0.65)
		var foot := box(body,Vector3(side*0.18,0.08,0.08),Vector3(0.19,0.14,0.42),hair)
		foot.name = "LeftFoot" if side < 0 else "RightFoot"
	var head:=sphere(body,Vector3(0,1.85,0),0.178,skin)
	head.scale=Vector3(0.91,1.26,0.87)
	var hair_back := sphere(body,Vector3(0,1.94,-0.05),0.18,hair)
	hair_back.scale = Vector3(0.96,0.82,0.9)
	for x in [-0.065,0.065]:
		var eye:=sphere(body,Vector3(x,1.88,0.15),0.012,hair)
		eye.scale.y=0.55
		box(body,Vector3(x,1.91,0.14),Vector3(0.055,0.012,0.015),hair)
	box(body,Vector3(0,1.84,0.17),Vector3(0.025,0.06,0.035),skin)
	box(body,Vector3(0,1.77,0.145),Vector3(0.07,0.01,0.015),material(Color("#7a5442")))
	if role == "emperor":
		cylinder(body,Vector3(0,2.08,0),0.17,0.14,0.2,hair)
		box(body,Vector3(0,2.21,0.03),Vector3(0.58,0.045,0.48),hair)
		for side in [-1,1]:box(body,Vector3(side*0.045,1.76,0.15),Vector3(0.08,0.022,0.018),hair)
		var beard:=cylinder(body,Vector3(0,1.66,0.10),0.015,0.09,0.19,hair,16)
		for i in range(7):
			var x := -0.26+i*0.087
			for z in [-0.22,0.28]:
				box(body,Vector3(x,2.05,z),Vector3(0.012,0.32,0.012),gold)
				for y in [1.91,2.0,2.09]:sphere(body,Vector3(x,y,z),0.024,gold)
		# Broad hanging embroidered borders, visible from the following camera.
		for x in [-0.25,0.25]:box(body,Vector3(x,0.6,-0.34),Vector3(0.055,0.95,0.025),gold)
		for y in [0.25,0.4,0.55,0.7,0.85]:
			var badge := box(body,Vector3(0,y,-0.38),Vector3(0.14,0.08,0.018),gold)
			badge.rotation.z = PI/4
	elif role == "zhao":
		cylinder(body,Vector3(0,2.12,-0.02),0.12,0.08,0.24,hair)
		for y in [1.1,1.24,1.38,1.52]:
			box(body,Vector3(0,y,0.2),Vector3(0.54,0.035,0.03),gold)
	else:
		box(body,Vector3(0,2.08,-0.03),Vector3(0.43,0.24,0.4),hair)
		var beard := cylinder(body,Vector3(0,1.58,0.18),0.035,0.16,0.3,material(Color("#92918a")),12)
	for part in ["LeftArm","RightArm"]:bake_meshes(body.get_node(part))
	bake_meshes(body,["Robe","LeftFoot","RightFoot"])
	return body

func folded_robe() -> ArrayMesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights: Array[float]=[0.12,0.22,0.5,0.85,1.02]
	var radii: Array[float]=[0.44,0.45,0.40,0.31,0.27]
	var segments:=48
	for row in range(heights.size()-1):
		for col in range(segments):
			var vertices: Array[Vector3]=[]
			var uvs: Array[Vector2]=[]
			for v in [Vector2i(col,row),Vector2i(col+1,row),Vector2i(col+1,row+1),Vector2i(col,row+1)]:
				var a:=float(v.x)/segments*TAU
				var wave:=sin(a*12)*0.024*(1-float(v.y)/6)
				var radius: float=radii[v.y]+wave
				vertices.append(Vector3(sin(a)*radius,heights[v.y],cos(a)*radius*0.8))
				uvs.append(Vector2(float(v.x)/segments,float(v.y)/(heights.size()-1)))
			for i in [0,1,2,0,2,3]:
				tool.set_uv(uvs[i])
				tool.add_vertex(vertices[i])
	tool.generate_normals()
	return tool.commit()

func build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "EmperorController"
	player.position = Vector3(0,0.05,7)
	player.floor_snap_length = 0.4
	player.floor_max_angle = deg_to_rad(48)
	add_child(player)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.33
	capsule.height = 1.9
	collision.shape = capsule
	collision.position.y = 0.96
	player.add_child(collision)
	avatar = figure("emperor",Color("#17262c"))
	avatar.rotation.y = PI
	player.add_child(avatar)
	camera = Camera3D.new()
	camera.fov = 57
	camera.near = 0.15
	camera.far = 70
	add_child(camera)
	camera.current = true
	var player_label := world_label("秦始皇 · 你",Vector3(0,2.7,0),Color("#e7ca8b"))
	player_label.hide()
	player.add_child(player_label)
	last_sent_position = player.position

func world_label(text: String,pos: Vector3,color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font = load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	label.font_size = 32
	label.pixel_size = 0.007
	label.modulate = color
	label.outline_size = 10
	label.outline_modulate = Color("#151c20")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	return label

func build_people() -> void:
	for id in ["zhao","meng","yan"]:
		var colors := {"zhao":Color("#343c43"),"meng":Color("#686359"),"yan":Color("#513436")}
		var person := figure(id,colors[id])
		person.position = TARGETS[id]
		person.rotation.y = 0.4 if id == "zhao" else -0.5
		add_child(person)
		actors[id] = person
		var label := world_label({"zhao":"赵明","meng":"蒙毅","yan":"严高"}[id],Vector3(0,0.2,0),Color("#e6ddc9"))
		person.add_child(label)
		var receipt := box(person,Vector3(0.17,1.08,0.35),Vector3(0.4,0.3,0.08),material(Color("#bfa273")))
		var static_body := StaticBody3D.new()
		static_body.position = person.position+Vector3(0,1,0)
		var shape := CollisionShape3D.new()
		var sphere_shape := SphereShape3D.new()
		sphere_shape.radius = 0.52
		shape.shape = sphere_shape
		static_body.add_child(shape)
		add_child(static_body)
		npc_bodies[id]=static_body
	for x in [-8,8]:
		var guard := figure("zhao",Color("#28292b"))
		guard.position = Vector3(x,0,10)
		guard.rotation.y = PI
		add_child(guard)
		cylinder(guard,Vector3(0.6,1.4,0),0.025,0.025,2.8,gold,8)
	for side in [-1,1]:
		for z in [3.8,7.3]:
			var attendant:=figure("attendant",Color("#403d38") if z<5 else Color("#393f45"))
			attendant.position=Vector3(side*6.7,0,z)
			attendant.rotation.y=side*0.38
			add_child(attendant)

func build_targets() -> void:
	for id in TARGETS:
		interaction_points[id] = TARGETS[id]
		if id in ["accounts","desk","terminal"]:
			var label := world_label({"accounts":"账案 · 粮数与路报","desk":"御案 · 拟诏盖玺","terminal":"2076 · 视界"}[id],TARGETS[id]+Vector3(0,2.0,0),Color("#d3c299"))
			add_child(label)
	var ring_mat := material(Color("#e4c076"))
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.emission_enabled = true
	ring_mat.emission = Color("#cba565")
	var torus := TorusMesh.new()
	torus.inner_radius = 0.58
	torus.outer_radius = 0.64
	marker = mesh(self,torus,Vector3.ZERO,ring_mat)
	marker.position.y = 0.06
	destination_marker = mesh(self,torus,Vector3.ZERO,material(Color("#80d6ce")))
	destination_marker.scale = Vector3.ONE*0.5
	destination_marker.hide()
	target_label = world_label("下一步",Vector3.ZERO,Color("#efd096"))
	add_child(target_label)
	set_target("zhao")

func build_navigation() -> void:
	navigation_grid=AStarGrid2D.new()
	navigation_grid.region=Rect2i(-21,-28,43,57)
	navigation_grid.cell_size=Vector2(0.5,0.5)
	navigation_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	navigation_grid.update()
	for x in range(-21,22):
		for z in range(-28,29):
			var p:=Vector2(x*0.5,z*0.5)
			var solid:=false
			for side in [-1,1]:
				for column_z in [-12,-6,0,6,12]:
					if p.distance_to(Vector2(side*8.9,column_z))<1.0:solid=true
			for npc in actors:
				var pos: Vector3=target_point(npc)
				if p.distance_to(Vector2(pos.x,pos.z))<0.9:solid=true
			if absf(p.x)<2.15 and absf(p.y+10.1)<1.05:solid=true
			if absf(p.x-6.6)<1.8 and absf(p.y+6)<1.15:solid=true
			if absf(p.x)<1.9 and p.y < -11.8:solid=true
			navigation_grid.set_point_solid(Vector2i(x,z),solid)

func set_target(id: String) -> void:
	if id!=target_id:waiting_for_discussion=false
	target_id = id
	var available := TARGETS.has(id)
	marker.visible = available
	target_label.visible = false
	if available:
		marker.position = target_point(id)+Vector3(0,0.06,0)
		target_label.position = target_point(id)+Vector3(0,3.18,0)
		target_label.text = "◆ 目标"

func target_point(id: String) -> Vector3:
	if id in actors:return actors[id].position
	return TARGETS.get(id,Vector3.ZERO)

func stage_discussion(grouped: bool) -> void:
	if grouped==grouped_at_accounts:return
	grouped_at_accounts=grouped
	if staging!=null and staging.is_valid():staging.kill()
	staging=create_tween().set_parallel(true)
	for id in actors:
		if id=="yan":continue
		var destination: Vector3=Vector3(3.5,0,-5.1) if id=="zhao" else Vector3(6.8,0,-3.9)
		if not grouped:destination=TARGETS[id]
		staging.tween_property(actors[id],"position",destination,1.5)
		npc_bodies[id].position=destination+Vector3(0,1,0)

func discussion_ready() -> bool:
	return staging==null or not staging.is_valid() or not staging.is_running()

func activate(value: bool) -> void:
	active = value
	set_physics_process(value)
	if not value:
		waiting_for_discussion = false
		orbiting = false
		walking_to_click = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func start_walk(destination: Vector3, interaction: String="") -> void:
	if blocked: return
	# Courtiers move to the accounts during this audience. Route around their
	# current bodies rather than the places they stood at the start of the game.
	build_navigation()
	click_destination = Vector3(clampf(destination.x,-10.5,10.5),0,clampf(destination.z,-14.0,13.8))
	var start:=Vector2i(roundi(player.position.x*2),roundi(player.position.z*2))
	var end:=Vector2i(roundi(click_destination.x*2),roundi(click_destination.z*2))
	if navigation_grid.is_in_boundsv(start):navigation_grid.set_point_solid(start,false)
	if not navigation_grid.is_in_boundsv(start) or not navigation_grid.is_in_boundsv(end) or navigation_grid.is_point_solid(end):return
	var ids:=navigation_grid.get_id_path(start,end)
	path_points.clear()
	for point in ids:path_points.append(Vector3(point.x*0.5,0,point.y*0.5))
	if path_points.is_empty():return
	path_points.append(click_destination)
	path_index=mini(1,path_points.size()-1)
	walking_to_click = true
	click_interaction = interaction
	destination_marker.position = click_destination+Vector3(0,0.065,0)
	destination_marker.show()

func walk_to_target() -> void:
	if not TARGETS.has(target_id):return
	if not discussion_ready():
		waiting_for_discussion=true
		return
	waiting_for_discussion=false
	var destination: Vector3 = target_point(target_id)
	if target_id == "accounts": destination=Vector3(5.3,0,-4.5)
	if target_id == "desk": destination=Vector3(0,0,-8.2)
	if target_id == "terminal": destination=Vector3(-5.8,0,-4.8)
	if actors.has(target_id):
		var to_player := (player.position-destination).normalized()
		if to_player.length()<0.1: to_player=Vector3.BACK
		destination += to_player*1.35
	start_walk(destination,target_id)

func can_interact() -> bool:
	return TARGETS.has(target_id) and player.position.distance_to(target_point(target_id)) < 2.5 and not blocked

func interact() -> void:
	if not active or blocked:return
	if can_interact():
		walking_to_click = false
		destination_marker.hide()
		interaction_requested.emit(target_id)

func handle_key(event: InputEventKey) -> bool:
	if not active or event.echo or not event.pressed:return false
	if event.keycode == KEY_E:
		interact()
		return true
	if event.keycode == KEY_R and not blocked:
		yaw=avatar.rotation.y-PI
		return true
	return false

func handle_mouse(event: InputEvent) -> void:
	if not active or blocked:return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT: orbiting=event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP: distance=clampf(distance-0.6,4.3,10)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN: distance=clampf(distance+0.6,4.3,10)
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var from := camera.project_ray_origin(event.position)
			var dir := camera.project_ray_normal(event.position)
			var space := get_world_3d().direct_space_state
			var q := PhysicsRayQueryParameters3D.create(from,from+dir*65)
			q.exclude = [player.get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var p: Vector3 = hit["position"]
				if TARGETS.has(target_id) and p.distance_to(target_point(target_id))<2.8:walk_to_target()
				elif p.y<0.4:start_walk(p)
	elif event is InputEventMouseMotion and orbiting:
		yaw -= event.relative.x*0.006
		pitch = clampf(pitch+event.relative.y*0.004,0.15,0.8)

func _physics_process(delta: float) -> void:
	time += delta
	if waiting_for_discussion and discussion_ready() and not blocked:walk_to_target()
	var axis := Vector2.ZERO
	if not blocked and input_enabled:
		axis = Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var direction := Vector3.ZERO
	if axis.length()>0.01:
		waiting_for_discussion=false
		walking_to_click = false
		destination_marker.hide()
		direction = Vector3(axis.x,0,axis.y).rotated(Vector3.UP,yaw).normalized()
	elif walking_to_click and not blocked:
		var goal: Vector3=path_points[path_index] if path_index<path_points.size() else click_destination
		var gap := goal-player.position
		gap.y=0
		if gap.length()<0.18 and path_index<path_points.size()-1:
			path_index+=1
		elif gap.length()<0.18 or (not click_interaction.is_empty() and can_interact()):
			walking_to_click = false
			destination_marker.hide()
			if not click_interaction.is_empty():interact()
		else:direction=gap.normalized()
	var previous := player.position
	player.velocity.x = direction.x*SPEED
	player.velocity.z = direction.z*SPEED
	if not player.is_on_floor():player.velocity.y -= 16*delta
	else:player.velocity.y = -0.1
	player.move_and_slide()
	player.position.x = clampf(player.position.x,-10.8,10.8)
	player.position.z = clampf(player.position.z,-14.3,14.0)
	if player.position.y < -0.5:player.position.y=0.05
	moving = direction.length()>0.1 and player.position.distance_to(previous)>0.003
	if moving:
		travel += player.position.distance_to(previous)
		walk_time += delta*8
		avatar.rotation.y = lerp_angle(avatar.rotation.y,atan2(direction.x,direction.z),minf(delta*10,1))
		movement_observed.emit()
	avatar.position.y = absf(sin(walk_time))*0.035 if moving else sin(time*1.8)*0.008
	for part in ["LeftArm","RightArm"]:
		var side: float = -1 if part == "LeftArm" else 1
		avatar.get_node(part).rotation.x = sin(walk_time)*0.18*side if moving else sin(time*1.5)*0.018
	for part in ["LeftFoot","RightFoot"]:
		var side: float = -1 if part == "LeftFoot" else 1
		avatar.get_node(part).position.z = 0.08+sin(walk_time)*0.14*side if moving else 0.08
	for id in actors:
		var person: Node3D=actors[id]
		var relative:=player.position-person.position
		if relative.length()<8:
			person.rotation.y=lerp_angle(person.rotation.y,atan2(relative.x,relative.z),minf(delta*2,1))
		if blocked and id==target_id:
			person.get_node("RightArm").rotation.x=-0.4+sin(time*1.4)*0.1
		else:person.get_node("RightArm").rotation.x=sin(time*1.2)*0.015
	if TARGETS.has(target_id):marker.position=target_point(target_id)+Vector3(0,0.06,0)
	marker.scale = Vector3.ONE*(1+sin(time*3)*0.08)
	for i in range(lamps.size()): lamps[i].light_energy=0.8+sin(time*3+i)*0.035
	update_camera(delta)
	if time-last_snapshot>0.2:
		last_snapshot=time
		trace()

func update_camera(delta: float) -> void:
	var focus := player.position+Vector3(0,1.4,0)
	var offset := Vector3(0,sin(pitch)*distance+0.7,cos(pitch)*distance).rotated(Vector3.UP,yaw)
	var desired := focus+offset
	desired.x = clampf(desired.x,-10.9,10.9)
	desired.z = clampf(desired.z,-14.6,14.7)
	desired.y = clampf(desired.y,2.2,5.0)
	camera.position = desired if delta>=1 else camera.position.lerp(desired,1-exp(-delta*9))
	camera.look_at(focus)

func trace() -> void:
	if OS.has_feature("web"):
		var targets := {}
		for id in TARGETS:
			var p: Vector3 = target_point(id)+Vector3(0,1,0)
			if not camera.is_position_behind(p):
				var s := camera.unproject_position(p)
				var scale:=1440.0/get_viewport().get_visible_rect().size.x
				targets[id] = [s.x*scale,s.y*scale]
		JavaScriptBridge.eval("window.qinPalace=%s;" % JSON.stringify({"active":active,"blocked":blocked,"player":[player.position.x,player.position.y,player.position.z],"camera":[camera.position.x,camera.position.y,camera.position.z],"yaw":yaw,"target":target_id,"near":can_interact(),"travel":travel,"moving":moving,"targets":targets,"fps":Engine.get_frames_per_second(),"renderer":adapter,"software_renderer":software_renderer}),true)
