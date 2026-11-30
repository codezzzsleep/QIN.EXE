class_name TerrainBoard
extends Node3D
## A lit miniature landscape. All commands still go to ExpeditionMission.
var definition: Dictionary={}
var state: Dictionary={}
var camera: Camera3D
var actors: LogisticsActors
var terrain: MeshInstance3D
var water: MeshInstance3D
var water_material: ShaderMaterial
var bridge_planks: MultiMeshInstance3D
var markers: Dictionary={}
var time:=0.0
var paused:=false
var orbit_angle:=.12
var zoom:=17.5
var camera_target:=Vector3.ZERO
var follow_convoy:=false
var reduced_motion:=false
var sunlight: DirectionalLight3D
var route_overlay: MeshInstance3D
var visible_preparations: Dictionary={}
var selected_node:="fork"
var world_seed:=731
var terrain_draws:=0
var static_models: Dictionary={}
var static_blocks: Array=[]
var static_ready:=false
const WIDTH:=24.0
const DEPTH:=15.0
var sand:=Color("#aaa083")
var rock:=Color("#8e8870")
var green:=Color("#7d8e5e")

func build(config: Dictionary,value: Dictionary) -> void:
	definition=config.duplicate(true);state=value.duplicate(true);world_seed=str(config["id"]).hash()
	visible_preparations=value.get("prepared",{}).duplicate(true)
	match config["id"]:
		"steppe":sand=Color("#8c9787");green=Color("#829b7c");rock=Color("#a0a899")
		"monsoon":sand=Color("#64775f");green=Color("#4c7554");rock=Color("#6f7d6c")
		"europe":sand=Color("#979f77");green=Color("#789268");rock=Color("#a0a58e")
		"americas":sand=Color("#baac83");green=Color("#71865b");rock=Color("#968f76")
	var world_env:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#263b3b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#c6d2cf");env.ambient_light_energy=.38
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR;env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	world_env.environment=env;add_child(world_env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-63,-37,0);sun.light_color=Color("#fff0d5");sun.light_energy=.82
	sun.shadow_enabled=true;sun.directional_shadow_max_distance=48;sun.shadow_bias=.04;sun.shadow_normal_bias=1.0;add_child(sun);sunlight=sun
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=zoom;camera.far=90;camera.near=.1;add_child(camera);camera.current=true;update_camera()
	wooden_base();create_ground();create_water();create_paths();create_sites();scatter_nature();flush_static()
	actors=LogisticsActors.new();actors.name="SuppliesAndArmy";add_child(actors);actors.build(self,definition,state)
	update_routes()

func height_at(x: float,z: float) -> float:
	var ridges: float=exp(-pow((x+.6)/3.4,2)-pow((z+3.4)/2.1,2))*3.3
	var hills: float=sin(x*.44)*cos(z*.36)*.24+sin(z*1.1+x*.3)*.09
	var edge: float=pow(maxf(absf(x)/12,absf(z)/7.5),7)*.38
	var channel: float=exp(-pow((x-river_x(z))/.68,2))*.78
	if definition.get("id","")=="americas":
		var islands:=0.0
		for site in definition["nodes"]:
			var p: Array=site["pos"];var px: float=(p[0]-.5)*20;var pz: float=(p[1]-.5)*11.5
			islands=maxf(islands,exp(-pow((x-px)/1.65,2)-pow((z-pz)/1.5,2))*1.05)
		return islands-.66+hills*.25
	return .12+ridges+hills-channel-edge

func river_x(z: float) -> float:
	return sin((z-1.84)*.48)*.52

func surface_height(x: float,z: float) -> float:
	var point:=Vector3(x,0,z)
	if definition.get("id","")=="americas":return -.2
	return maxf(height_at(x,z)+.035,.4 if over_bridge(point) else -.27)

func node_position(id: String) -> Vector3:
	for site in definition.get("nodes",[]):
		if site["id"]!=id:continue
		var p: Array=site["pos"];var x: float=(float(p[0])-.5)*20;var z: float=(float(p[1])-.5)*11.5
		if definition.get("id","")=="americas":return Vector3(x,-.2,z+2.6)
		var y:=height_at(x,z)
		if site["terrain"]=="bridge":y=.38
		return Vector3(x,y+.02,z)
	return Vector3.ZERO

func over_bridge(point: Vector3) -> bool:
	if not is_instance_valid(bridge_planks):return false
	var center:=node_position("bridge")
	return absf(point.x-center.x)<1.45 and absf(point.z-center.z)<.55

func create_ground() -> void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols:=84;var rows:=54
	for row in range(rows):
		for col in range(cols):
			var points: Array[Vector3]=[]
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
				var x: float=(float(col)+corner.x)/cols*WIDTH-WIDTH*.5
				var z: float=(float(row)+corner.y)/rows*DEPTH-DEPTH*.5
				points.append(Vector3(x,height_at(x,z),z))
			for index in [0,1,2,1,3,2]:
				var p: Vector3=points[index]
				var tint: float=(sin(p.x*3.17+p.z*1.6)+cos(p.z*4.3))*.038
				var color:=sand.lightened(tint) if tint>=0 else sand.darkened(-tint)
				if p.y>.8:color=rock.lerp(sand,.3)
				if p.y>1.8:color=color.darkened(.08)
				if definition["id"]=="steppe" and p.y>.6:color=Color("#d3d8c9")
				if definition["id"] in ["monsoon","europe","americas"]:color=color.lerp(green,clampf(sin(p.x*.65)*.25+.35,0,.6))
				st.set_color(color.srgb_to_linear());st.add_vertex(p)
	# Close the cut terrain down to the wooden rim, including raised edges.
	var corners: Array[Vector2]=[Vector2(-12,-7.5),Vector2(-12,7.5),Vector2(12,7.5),Vector2(12,-7.5)]
	for side in range(4):
		for i in range(48):
			var a:=corners[side].lerp(corners[(side+1)%4],i/48.0)
			var b:=corners[side].lerp(corners[(side+1)%4],(i+1)/48.0)
			var vertices: Array[Vector3]=[Vector3(a.x,height_at(a.x,a.y),a.y),Vector3(b.x,height_at(b.x,b.y),b.y),Vector3(a.x,-.65,a.y),Vector3(b.x,-.65,b.y)]
			for index in [0,1,2,1,3,2]:st.set_color(sand.darkened(.28).srgb_to_linear());st.add_vertex(vertices[index])
	st.generate_normals();var mesh:=st.commit()
	var detail:=ShaderMaterial.new();detail.shader=load("res://shaders/terrain_detail.gdshader");detail.set_shader_parameter("grain_texture",FieldAssets.grain_texture());mesh.surface_set_material(0,detail)
	terrain=MeshInstance3D.new();terrain.mesh=mesh;terrain.name="SculptedTerrain";add_child(terrain);terrain_draws+=1

func plain_material(color: Color,roughness: float=.75,metallic: float=0) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new();mat.albedo_color=color;mat.roughness=roughness;mat.metallic=metallic;return mat
func block(at: Vector3,size: Vector3,color: Color) -> void:
	static_blocks.append([Transform3D(Basis().scaled(size),at),color.srgb_to_linear()])
func instance(id: String,at: Vector3,scale_value: float=1,rotation_y: float=0) -> void:
	var transform:=Transform3D(Basis(Vector3.UP,rotation_y).scaled(Vector3.ONE*scale_value),at)
	if static_ready:batch(id,[transform]);return
	static_models.get_or_add(id,[]).append(transform)
func flush_static() -> void:
	for id in static_models:batch(id,static_models[id])
	static_models.clear()
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true
	var cube:=BoxMesh.new();cube.size=Vector3.ONE;mm.mesh=cube;mm.instance_count=static_blocks.size()
	for i in range(static_blocks.size()):mm.set_instance_transform(i,static_blocks[i][0]);mm.set_instance_color(i,static_blocks[i][1])
	var node:=MultiMeshInstance3D.new();node.name="BatchedTimberAndStone";node.multimesh=mm;node.material_override=FieldAssets.material();add_child(node)
	static_blocks.clear();static_ready=true
func batch(id: String,transforms: Array) -> MultiMeshInstance3D:
	var item:=MultiMeshInstance3D.new();var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=FieldAssets.mesh(id);mm.instance_count=transforms.size()
	for i in range(transforms.size()):mm.set_instance_transform(i,transforms[i])
	item.multimesh=mm;add_child(item);return item

func wooden_base() -> void:
	block(Vector3(0,-1.16,0),Vector3(24.6,.94,15.6),Color("#3f3122"))
	block(Vector3(0,-.73,0),Vector3(24.36,.14,15.36),Color("#b89a5a"))
	block(Vector3(0,-.64,0),Vector3(24.10,.10,15.10),Color("#584f3a"))
	for x in [-12.22,12.22]:block(Vector3(x,-.82,0),Vector3(.12,.38,15.40),Color("#8f7744"))
	for z in [-7.72,7.72]:block(Vector3(0,-.82,z),Vector3(24.48,.38,.12),Color("#8f7744"))
	for cx in [-12.24,12.24]:
		for cz in [-7.74,7.74]:block(Vector3(cx,-.80,cz),Vector3(.38,.48,.38),Color("#c6a45e"))

func create_water() -> void:
	water_material=ShaderMaterial.new();water_material.shader=load("res://shaders/terrain_water.gdshader")
	water_material.set_shader_parameter("water_color",Vector3(.13,.27,.29) if definition["id"]!="americas" else Vector3(.12,.3,.34))
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if definition["id"]=="americas":
		for p in [Vector3(-12,-.15,-7.5),Vector3(-12,-.15,7.5),Vector3(12,-.15,-7.5),Vector3(12,-.15,-7.5),Vector3(-12,-.15,7.5),Vector3(12,-.15,7.5)]:
			st.set_normal(Vector3.UP);st.set_uv(Vector2((p.x+12)/24,(p.z+7.5)/15));st.add_vertex(p)
	else:
		for i in range(60):
			var z0: float=-7.5+i*.25;var z1: float=z0+.25
			var points: Array[Vector3]=[Vector3(river_x(z0)-.53,-.3,z0),Vector3(river_x(z0)+.53,-.3,z0),Vector3(river_x(z1)-.53,-.3,z1),Vector3(river_x(z1)+.53,-.3,z1)]
			for index in [0,1,2,1,3,2]:
				st.set_normal(Vector3.UP);st.set_uv(Vector2(index%2,float(i)/60));st.add_vertex(points[index])
	water=MeshInstance3D.new();water.name="MovingWater";water.mesh=st.commit();water.material_override=water_material;add_child(water)

func create_paths() -> void:
	var valid:=SurfaceTool.new();valid.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge in definition["edges"]:
		var sea: bool=definition["id"]=="americas"
		var a:=node_position(edge[0]);var b:=node_position(edge[1]);var right:=Vector3(b.z-a.z,0,a.x-b.x).normalized()*(.04 if sea else .23)
		for step in range(16):
			var center: Vector3=a.lerp(b,(step+.5)/16)
			if sea and step%3==0:continue
			if not sea and (over_bridge(center) or height_at(center.x,center.z)<-.24):continue
			var points: Array[Vector3]=[a.lerp(b,float(step)/16)-right,a.lerp(b,float(step)/16)+right,a.lerp(b,float(step+1)/16)-right,a.lerp(b,float(step+1)/16)+right]
			for index in [0,1,2,1,3,2]:
				var p: Vector3=points[index];p.y=-.11 if sea else surface_height(p.x,p.z)+.025;valid.set_color(Color("#81a7a2" if sea else "#b8a788").srgb_to_linear());valid.add_vertex(p)
	valid.generate_normals();var roads:=MeshInstance3D.new();roads.mesh=valid.commit();roads.material_override=FieldAssets.material();roads.name="GroundedRoutes";add_child(roads)

func create_sites() -> void:
	for site in definition["nodes"]:
		var id: String=site["id"];var p:=node_position(id)
		var dock_position:=p
		if definition["id"]=="americas":
			p.z-=2.6;p.y=height_at(p.x,p.z)
			for plank in range(12):block(Vector3(p.x,-.04,p.z+.65+plank*.15),Vector3(.85,.09,.13),Color("#8d7450"))
			for x in [-.32,.32]:
				for z in [.8,2.15]:block(Vector3(p.x+x,-.33,p.z+z),Vector3(.1,.7,.1),Color("#514b38"))
		match site["terrain"]:
			"bridge":create_bridge(p)
			"market":
				instance("tent",p+Vector3(1.1,0,-.8),.55,-.3)
				for i in range(8):instance("crate",p+Vector3(-.9+(i%2)*.45,0,-1.2+int(i/2)*.4),.65)
			"water":instance("well",p+Vector3(.8,0,.2),.85)
			"watch":instance("tower",p+Vector3(.5,0,-.6),.65)
			"sick":
				instance("tent",p+Vector3(.8,0,-.6),.55)
				instance("well",p+Vector3(-.7,0,.2),.65)
			"device":instance("tower",p+Vector3(.5,0,-.5),.55)
		if id=="start":
			instance("tent",p+Vector3(-1.4,0,-.7),.65)
			instance("banner",p+Vector3(.6,0,-1),.85)
			for i in range(9):instance("sack",p+Vector3(-2+(i%3)*.34,.02+int(i/3)*.18,1.0),.8)
		elif id=="goal":
			instance("tower",p+Vector3(.75,0,-.7),.85)
			block(p+Vector3(.5,.48,.12),Vector3(2.8,.96,.38),Color("#7e7f6e"))
			block(p+Vector3(.5,.08,.12),Vector3(2.96,.18,.48),Color("#66685c"))
			for m in range(5):block(p+Vector3(-.65+m*.58,1.06,.12),Vector3(.32,.22,.40),Color("#8c8d7a"))
			block(p+Vector3(.5,.32,.14),Vector3(.62,.64,.42),Color("#342c24"))
			instance("banner",p+Vector3(-.95,0,-.25),.95)
		var marker:=MeshInstance3D.new();var torus:=TorusMesh.new();torus.inner_radius=.29;torus.outer_radius=.33;torus.rings=20;torus.ring_segments=6;marker.mesh=torus;marker.position=dock_position+Vector3(0,.08,0)
		marker.material_override=plain_material(Color("#d5bf7c"),.4,.35);add_child(marker);markers[id]=marker

func create_bridge(p: Vector3) -> void:
	var timber:=Color("#6b4930")
	var stone_col:=Color("#76776a")
	for x in [-1.36,1.36]:
		block(Vector3(p.x+x,.02,p.z),Vector3(.34,.72,1.22),stone_col)
		block(Vector3(p.x+x,.39,p.z),Vector3(.38,.08,1.28),stone_col.lightened(.12))
	for z in [-.44,.44]:
		block(Vector3(p.x,.29,p.z+z),Vector3(2.85,.12,.11),timber)
		block(Vector3(p.x,.66,p.z+z),Vector3(2.72,.045,.055),Color("#9e7c4c"))
		for x in [-1.12,-.55,.55,1.12]:
			block(Vector3(p.x+x,-.06,p.z+z),Vector3(.13,.84,.13),timber)
			block(Vector3(p.x+x,.53,p.z+z),Vector3(.07,.34,.07),timber.lightened(.12))
	var plank:=BoxMesh.new();plank.size=Vector3(.165,.065,.98)
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=plank;mm.instance_count=16
	for i in range(16):mm.set_instance_transform(i,Transform3D(Basis(),Vector3(p.x-1.32+i*.176,.38,p.z)))
	bridge_planks=MultiMeshInstance3D.new();bridge_planks.name="RepairableBridgeDeck";bridge_planks.multimesh=mm;bridge_planks.material_override=plain_material(Color("#a18050"));add_child(bridge_planks)
	refresh_bridge()

func refresh_bridge() -> void:
	if not is_instance_valid(bridge_planks):return
	var p:=node_position("bridge")
	for i in range(16):
		var scale_value:=Vector3.ONE if visible_preparations.has("bridge") or i<5 or i>10 else Vector3(.01,.01,.01)
		bridge_planks.multimesh.set_instance_transform(i,Transform3D(Basis().scaled(scale_value),Vector3(p.x-1.32+i*.176,.38,p.z)))

func preparation_finished(id: String) -> void:
	visible_preparations[id]=true;refresh_bridge()
	if id!="bridge":
		instance("banner",node_position(id)+Vector3(-.7,0,.25),.65)

func scatter_nature() -> void:
	var rng:=RandomNumberGenerator.new();rng.seed=world_seed
	var rocks: Array=[];var trees: Array=[];var grass: Array=[]
	for i in range(120):
		var x:=rng.randf_range(-11.4,11.4);var z:=rng.randf_range(-6.8,6.8);var y:=height_at(x,z)
		if y<-.22:continue
		var near_path:=false
		for site in definition["nodes"]:
			if Vector2(x,z).distance_to(Vector2(node_position(site["id"]).x,node_position(site["id"]).z))<1.5:near_path=true
		if near_path:continue
		var scale_value:=rng.randf_range(.22,.8)
		var t:=Transform3D(Basis.from_euler(Vector3(0,rng.randf()*TAU,0)).scaled(Vector3.ONE*scale_value),Vector3(x,y+.08,z))
		if i%5==0 and definition["id"] in ["steppe","monsoon","europe","americas"]:trees.append(t)
		elif i%3==0:rocks.append(t)
		else:grass.append(t)
	batch("stone",rocks);batch("tree",trees);batch("grass",grass)

func update_camera() -> void:
	if not is_instance_valid(camera):return
	camera.size=zoom;camera.position=camera_target+Vector3(sin(orbit_angle)*25,24,cos(orbit_angle)*25)
	camera.look_at(camera_target+Vector3(0,.3,0),Vector3.UP)

func pick_unit(point: Vector2) -> String:
	# Select the model the player can see, including every wagon in the column.
	var nearest:="";var distance:=clampf(get_viewport().size.y/camera.size*.7,16,34)
	for i in range(actors.wagon_bodies.multimesh.visible_instance_count):
		var model: Transform3D=actors.wagon_bodies.multimesh.get_instance_transform(i)
		var screen:=camera.unproject_position(model*Vector3(0,.7,0))
		var value:=screen.distance_to(point)
		if value<distance:nearest="convoy";distance=value
	for id in actors.crews:
		var root_node: Node3D=actors.crews[id]["root"]
		for i in range(3):
			var screen:=camera.unproject_position(root_node.to_global(Vector3((i%3-1)*.58,.8,0)))
			var value:=screen.distance_to(point)
			if value<distance:nearest=id;distance=value
	if not nearest.is_empty():return nearest
	var from:=camera.project_ray_origin(point);var to:=from+camera.project_ray_normal(point)*80
	var query:=PhysicsRayQueryParameters3D.create(from,to,4);query.collide_with_areas=true;query.collide_with_bodies=false
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	return str(hit["collider"].get_meta("unit","")) if not hit.is_empty() else ""

func pick_node(point: Vector2) -> String:
	var closest:="";var distance:=80.0
	for id in markers:
		var screen:=camera.unproject_position(node_position(id)+Vector3(0,.18,0))
		var value: float=screen.distance_to(point)
		if value<distance:closest=id;distance=value
	return closest

func apply(value: Dictionary,kind: String,target: String,unit: String) -> void:
	state=value.duplicate(true);actors.apply(value,kind,target,unit)
	if kind!="prepare":
		visible_preparations=value.get("prepared",{}).duplicate(true);refresh_bridge()
	update_routes()

func set_selected(unit: String,node_id: String) -> void:
	actors.selected=unit;selected_node=node_id
	for id in markers:markers[id].scale=Vector3.ONE*(1.35 if id==node_id else 1)
	update_routes()

func update_routes() -> void:
	if not is_instance_valid(actors):return
	if is_instance_valid(route_overlay):route_overlay.queue_free()
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);var vertices:=0
	var adjacent: Array=[]
	for edge in definition["edges"]:
		if edge[0]==state["node"]:adjacent.append(edge[1])
		elif edge[1]==state["node"]:adjacent.append(edge[0])
	for edge in definition["edges"]:
		var trail: Array=state["trail"];var walked:=false
		for i in range(1,trail.size()):
			if [trail[i-1],trail[i]]==edge or [trail[i],trail[i-1]]==edge:walked=true
		var chosen: bool=state["node"] in edge and selected_node in edge and selected_node in adjacent
		if not chosen and not walked:continue
		var color:=Color("#e1bf79") if chosen else Color("#709c8e")
		var a:=node_position(edge[0]);var b:=node_position(edge[1]);var right:=Vector3(b.z-a.z,0,a.x-b.x).normalized()*.055
		for step in range(30):
			if chosen and step%3==0:continue
			var points: Array[Vector3]=[a.lerp(b,step/30.0)-right,a.lerp(b,step/30.0)+right,a.lerp(b,(step+1)/30.0)-right,a.lerp(b,(step+1)/30.0)+right]
			for index in [0,1,2,1,3,2]:
				var p: Vector3=points[index];p.y=surface_height(p.x,p.z)+.07;st.set_color(color.srgb_to_linear());st.add_vertex(p);vertices+=1
	if vertices==0:return
	st.generate_normals();route_overlay=MeshInstance3D.new();route_overlay.mesh=st.commit()
	var mat:=FieldAssets.material().duplicate() as StandardMaterial3D;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	route_overlay.material_override=mat;add_child(route_overlay)

func _process(delta: float) -> void:
	if not paused and not reduced_motion:time+=delta
	if is_instance_valid(water_material):water_material.set_shader_parameter("field_time",time)
	if is_instance_valid(actors):actors.animate(delta,paused)
	if follow_convoy and is_instance_valid(actors) and not paused:
		camera_target=camera_target.lerp(actors.convoy.position*.66,minf(1,delta*3));update_camera()
