class_name TransformationBoard
extends Node3D
## Material world view: structures and moving pieces follow the replayed operation.
signal site_selected(id: String)
var camera: Camera3D
var environment: WorldEnvironment
var stage:=Node3D.new()
var items: Dictionary={}
var sites: Dictionary={}
var current: TransformationOperation
var selected:=""
var age:=0.0
var paused:=false
var reduced_motion:=false
var orbit:=.06
var distance:=12.2
var water_material: StandardMaterial3D
var convoy: Node3D
var convoy_goal:=Vector3.ZERO
var detail:=""
var world_mode:=false
var captions: Dictionary={}
var wheel_nodes: Array=[]
var walking_bodies: Array=[]
var selection_ring: MeshInstance3D
var convoy_direction:=0.0
var raiders: Node3D
var raiders_goal:=Vector3.ZERO
var last_wave:=-1
const POS={"bridge":Vector3(0,.15,1),"ridge":Vector3(-2,1,-3.5),"camp":Vector3(5.7,.15,3.3),"north":Vector3(-5,.15,-3.7),"east":Vector3(5,.15,-3.3),"monopoly":Vector3(-4,.15,2),"alternate":Vector3(5,.15,1.5),"warehouse":Vector3(0,.15,-3.5),"upstream":Vector3(-5,.5,-3),"downstream":Vector3(4,.15,4),"senate":Vector3(0,.15,-3.5),"ports":Vector3(-5,.15,2),"legions":Vector3(5,.15,2),"coast":Vector3(-5,.15,2),"trade_wind":Vector3(0,.15,-2),"island":Vector3(4,.15,2),"observe":Vector3(-6,.15,-1),"advise":Vector3(-2,.15,-1),"execute":Vector3(2,.15,-1),"revoke":Vector3(6,.15,-1)}

func _ready() -> void:
 add_child(stage)
 environment=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#101b1e");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#d5d3bc");env.ambient_light_energy=.58;environment.environment=env;add_child(environment)
 var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-58,-38,0);sun.light_color=Color("#fff0dd");sun.light_energy=.95;sun.shadow_enabled=false;add_child(sun)
 camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=distance;camera.far=90;add_child(camera);camera.current=true;update_camera()

func mat(color: Color,metal: float=0.0) -> StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=.7;m.metallic=metal;return m
func cube(at: Vector3,size_value: Vector3,color: Color,parent: Node3D=stage) -> MeshInstance3D:
 var mesh:=BoxMesh.new();mesh.size=size_value;var node:=MeshInstance3D.new();node.mesh=mesh;node.material_override=mat(color);node.position=at;parent.add_child(node);return node
func model(id: String,at: Vector3,scale_value: float=1.0,parent: Node3D=stage) -> MeshInstance3D:
 var node:=MeshInstance3D.new();node.mesh=FieldAssets.mesh(id);node.position=at;node.scale=Vector3.ONE*scale_value;parent.add_child(node);return node
func beam(a: Vector3,b: Vector3,color: Color,width: float=.04) -> MeshInstance3D:
 var shape:=CylinderMesh.new();shape.top_radius=width;shape.bottom_radius=width;shape.height=a.distance_to(b);shape.radial_segments=6;var node:=MeshInstance3D.new();node.mesh=shape;node.material_override=mat(color,.25);stage.add_child(node);node.position=(a+b)/2
 var direction: Vector3=(b-a).normalized();var basis_up: Vector3=Vector3.FORWARD if absf(direction.dot(Vector3.UP))>.95 else Vector3.UP
 node.look_at(node.position+direction,basis_up);node.rotate_object_local(Vector3.RIGHT,PI*.5);return node
func label_at(text: String,at: Vector3,color: Color=Color("#f0ddb4")) -> Label3D:
 var label:=Label3D.new();label.text=text;label.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf");label.font_size=42;label.pixel_size=.012;label.outline_size=12;label.outline_modulate=Color("#102022");label.modulate=color;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.position=at;stage.add_child(label);return label

func clear_stage() -> void:
 for n in stage.get_children():stage.remove_child(n);n.queue_free()
 items.clear();sites.clear();captions.clear();convoy=null;selection_ring=null;raiders=null;last_wave=-1
 wheel_nodes.clear();walking_bodies.clear()

func landscape(region: String) -> void:
 cube(Vector3(0,-.7,0),Vector3(19,.8,12),Color("#2b231c"));cube(Vector3(0,-.26,0),Vector3(19.2,.09,12.2),Color("#a58b52"))
 var water: bool=region=="americas"
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for z in range(48):
  for x in range(76):
   var vertices: Array=[]
   for p in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
    var px: float=-9.5+(x+p.x)*.25;var pz: float=-6+(z+p.y)*.25
    var height: float=-.1 if water else .05+sin(px*.6)*cos(pz*.45)*.11+exp(-pow((px+3)/2.0,2)-pow((pz+4)/1.7,2))*1.8
    if region=="west":height-=exp(-pow(px/.9,2))*.85
    vertices.append(Vector3(px,height,pz))
   for index in [0,2,1,1,2,3]:
    var color:=Color("#786f58")
    if region in ["steppe","monsoon","europe"]:color=Color("#536943")
    if water:color=Color("#2f676a")
    var shade: float=sin(vertices[index].x*3.7+vertices[index].z)*.035
    st.set_color(color.lightened(shade+vertices[index].y*.06).srgb_to_linear());st.add_vertex(vertices[index])
 st.generate_normals();var terrain:=MeshInstance3D.new();terrain.mesh=st.commit();terrain.material_override=FieldAssets.material();stage.add_child(terrain)
 if not water:
  for i in range(12):model("stone",Vector3(-8+fmod(i*3.73,16),.06,-4.8+fmod(i*1.81,9)),.25+float(i%3)*.1)
  for i in range(10):
   if region in ["steppe","monsoon","europe"]:model("tree",Vector3(-8+fmod(i*5.7,16),.1,-5.3+fmod(i*2.7,10)),.26)
 if region in ["west","monsoon"]:
  for i in range(30):
   var z: float=-5.8+i*.4
   cube(Vector3(0,-.19,z),Vector3(1.55,.045,.43),Color("#477f92"))
 if region=="west":
  road([Vector3(-7,.21,3.8),Vector3(-3,.21,1.1),Vector3(-1.4,.21,1)],Color("#baa980"))
  road([Vector3(1.4,.21,1),Vector3(3,.21,1.7),Vector3(5.7,.21,3.3)],Color("#baa980"))
  road([Vector3(-7,.23,3.8),Vector3(-5,.23,-.7),Vector3(-3,1.55,-3.5),Vector3(1.8,.21,-3.3),Vector3(4.5,.21,-.5),Vector3(5.7,.21,3.3)],Color("#776d4c"))
  label_at("出发粮仓 · 300份",Vector3(-7,3.3,4.5),Color("#c4c09c"))
  model("tent",Vector3(-7,.2,3.5),.6)
  for i in range(5):model("sack",Vector3(-8.2+i*.4,.2,4.6),1.1)
  for i in range(16):model("grass",Vector3(-8+fmod(i*3.5,16),.1,-5.3+fmod(i*1.7,10)),.45)

func road(points: Array,color: Color) -> void:
 for i in range(points.size()-1):beam(points[i],points[i+1],color,.12)

func select_region(op: TransformationOperation) -> void:
 current=op;world_mode=false;clear_stage();landscape(op.kind)
 for id in op.sites():
  var p: Vector3=POS[id];sites[id]=p
  match id:
   "bridge":
    for side in [-.75,.75]:cube(p+Vector3(0,.3,side),Vector3(3.4,.16,.16),Color("#775432"))
    for side in [-1.4,1.4]:
     cube(p+Vector3(side,-.15,0),Vector3(.55,.6,2),Color("#766b59"))
     for z in [-.75,.75]:cube(p+Vector3(side,.15,z),Vector3(.19,1,.19),Color("#755339"))
    for i in range(2):
     var deck:=cube(p+Vector3(-.79+i*1.58,.41,0),Vector3(1.54,.1,1.45),Color("#b49769"));items["bridge_deck"+str(i)]=deck;deck.visible=false
   "ridge":
    for i in range(4):model("stone",p+Vector3(i*.7-1,0,0),1.2)
    model("banner",p+Vector3(-.6,0,1),.75)
   "north","east":model("tower",p,.65);model("banner",p+Vector3(.8,0,.4),.8)
   "camp":
    model("tent",p,.7);model("tent",p+Vector3(1.8,0,-.4),.5)
    for i in range(5):model("sack",p+Vector3(-1+i*.25,0,1.4),.8)
   "monopoly","alternate","ports":
    model("tower",p+Vector3(0,0,-.5),.55);cube(p+Vector3(0,0,1.3),Vector3(3,.12,1),Color("#4b7270"));model("ship",p+Vector3(0,0,1.3),.45)
   "warehouse":
    model("tent",p,.65)
    for i in range(9):model("crate",p+Vector3(i%3*.5-1,0,int(i/3)*.5),.55)
   "upstream","downstream":
    model("well",p,.8);model("tree",p+Vector3(-1,0,0),.5)
   "senate":model("tower",p,.8);model("banner",p+Vector3(1.2,0,.4),.8)
   "legions":
    model("tent",p,.7)
    for i in range(4):model("soldier",p+Vector3(i*.4-.6,0,1),.55)
   "coast","trade_wind","island":
    model("stone",p-Vector3(0,.4,0),1.5);model("tree",p+Vector3(.2,.2,0),.45);model("tower",p+Vector3(-.4,.1,-.4),.35)
   "observe","advise","execute","revoke":
    cube(p,Vector3(1.8,.35,1.8),Color("#555949"));model("well",p+Vector3(0,.15,0),.7)
    model("banner",p+Vector3(-.5,.3,.2),.7)
  captions[id]=label_at(op.site_name(id),p+Vector3(0,2.6,0))
 if op.kind in ["west","americas"]:
  convoy=Node3D.new();stage.add_child(convoy)
  for i in range(3):
   var cart:=Node3D.new();convoy.add_child(cart);cart.position=Vector3(i*1.6-1.6,0,i*.55);cart.scale=Vector3.ONE*(.64 if op.kind=="west"else .52)
   model("ship"if op.kind=="americas"else"wagon",Vector3.ZERO,1,cart)
   if op.kind=="west":
    for side in [-.8,.8]:
     for z in [-.65,.65]:wheel_nodes.append(model("wheel",Vector3(side,.37,z),1,cart))
    var horse:=model("horse",Vector3(0,0,-2.1),1,cart)
    for x in [-.17,.17]:
     for z in [-2.45,-1.8]:model("horse_leg",Vector3(x,.72,z),1,cart)
   for bag in range(4):model("sack",Vector3(bag%2*.45-.25,.7,int(bag/2)*.5-.25),1,cart)
  convoy.position=Vector3(-7,.18,3.8);convoy_goal=convoy.position
 if op.kind=="monsoon":
  water_material=mat(Color("#43635b"));var river:=cube(Vector3(0,.12,0),Vector3(1.4,.08,10),Color("#43635b"));river.material_override=water_material;items["river"]=river
 refresh(op)

func refresh(op: TransformationOperation) -> void:
 current=op
 for id in captions:
  var known: bool=id in op.state["inspected"]
  captions[id].modulate=Color("#f2dcad")if known else Color("#93a7a1")
 for i in range(2):
  if items.has("bridge_deck"+str(i)):items["bridge_deck"+str(i)].visible=op.state.get("bridge",0)>i
 for key in items.keys():
  if key.begins_with("dynamic_"):
   if is_instance_valid(items[key]):items[key].queue_free()
   items.erase(key)
 match op.kind:
  "west":
   if convoy!=null:
    var path: Array=[Vector3(-7,.2,3.8),Vector3(-2.3,.2,1),Vector3(2.5,.2,1.7),POS["camp"]]
    if op.state["route"]=="ridge":path=[Vector3(-7,.2,3.8),Vector3(-3,1.7,-3.5),Vector3(4,.2,-1),POS["camp"]]
    convoy_goal=path[mini(op.state["progress"],3)]
    if op.state["progress"]>=3:convoy_goal+=Vector3(-1.7,0,-.1)
   if op.state["contract"]:dynamic("banner","contract",POS["ridge"]+Vector3(1,0,1),.8)
   if op.state["escort"]:formation("escort",Vector3(-6,.15,2.3),3,Color.GOLD)
  "steppe":
   for site in ["north","east"]:
    if op.state["patrols"].get(site,"")=="watch":formation("watch"+site,POS[site]+Vector3(0,0,1.2),3,Color.GOLD)
   formation("reserve",POS[op.state["reserve"]]+Vector3(-1,0,.6),2,Color.GOLD)
   if op.state["turn"]>0:
    var target: String=["north","east","camp"][mini(op.state["turn"]-1,2)]
    if op.state["changes"].get(target,"")=="burned":dynamic("banner","raid",POS[target]+Vector3(1.4,0,0),1)
    if last_wave!=op.state["turn"]:
     if is_instance_valid(raiders):raiders.queue_free()
     raiders=Node3D.new();stage.add_child(raiders);raiders.position=POS[target]+Vector3(0,0,-3.5);raiders_goal=POS[target]+Vector3(0,0,-1);last_wave=op.state["turn"]
     for i in range(3):
      var rider:=model("horse",Vector3(i*.65-.65,0,0),.5,raiders);rider.material_override=mat(Color("#9f4637"))
  "markets":
   dynamic("banner","selected_port",POS[op.state["port"]]+Vector3(-1,0,0),.9)
   if op.state["escort"]:formation("harbor_guard",POS[op.state["port"]]+Vector3(0,0,-1.6),3,Color.GOLD)
   if op.state["accepted"]:
    for i in range(4):dynamic("sack","cargo"+str(i),POS[op.state["port"]]+Vector3(i*.4-.6,.15,1.1),1)
  "monsoon":
   if water_material!=null:water_material.albedo_color=Color("#4b9fba")if op.state["changes"].get("water","")=="clean"else Color("#6d6450")
   if op.state["source"]=="upstream":dynamic("well","intake",POS["upstream"]+Vector3(1.1,0,0),.7)
   if op.state["isolate"]:dynamic("tent","isolation",Vector3(-4,.1,2),.65)
   if op.state["boil"]:dynamic("crate","fuel",Vector3(-4,.2,3.2),.5)
   if op.state["drain"]=="downstream":
    var pipe:=beam(POS["camp"]+Vector3(-1,.2,0),POS["downstream"]+Vector3(0,.2,0),Color("#bdad74"),.09);items["dynamic_drain"]=pipe
   formation("patients",POS["camp"]+Vector3(0,0,-1.5),maxi(1,int(op.state["patients"])/12),Color.RED)
  "europe":
   if op.state["autonomy"]:dynamic("banner","charter",POS["senate"]+Vector3(-1.3,0,0),.9)
   if op.state["review"]:dynamic("crate","archives",POS["senate"]+Vector3(1.1,0,0),.8)
   if op.state["trade"]:dynamic("ship","treaty_trade",POS["ports"]+Vector3(-1.4,0,1.4),.5)
   if op.state["garrison"]:formation("garrison",POS["legions"]+Vector3(0,0,-1.4),4,Color.GOLD)
   for site in op.state["votes"]:
    if op.state["votes"][site]:
     dynamic("banner","signed"+site,POS[site]+Vector3(1,.1,0),1)
     items["dynamic_treaty"+site]=beam(POS[site]+Vector3(0,.3,0),Vector3(0,.3,0),Color("#7db5a0"),.09)
  "americas":
   if convoy!=null:convoy_goal=Vector3(-7+float(op.state["position"])*2.3,.2,2-sin(float(op.state["position"])*.8)*1.4)
   var course: Array=[Vector3(-7,.18,2),POS[op.state["course"]]+Vector3(0,.18,0),Vector3(7,.18,0)]
   for i in range(course.size()-1):items["dynamic_course"+str(i)]=beam(course[i],course[i+1],Color("#c6b786"),.05)
   if op.state["stop"]:dynamic("banner","supply_stop",POS["island"]+Vector3(.7,0,.6),.9)
  "paradox":
   for i in range(3):
    var ids: Array=["observe","advise","execute","revoke"];var a: Vector3=POS[ids[i]]+Vector3(0,1,0);var b: Vector3=POS[ids[i+1]]+Vector3(0,1,0)
    var owner: String=op.state["rights"][ids[i+1]]
    var link:=beam(a,b,Color("#5bc2b2")if owner=="human"else Color("#c58c4e"),.065);items["dynamic_link"+str(i)]=link

func dynamic(id: String,key: String,at: Vector3,scale_value: float) -> void:items["dynamic_"+key]=model(id,at,scale_value)
func formation(key: String,at: Vector3,count: int,_color: Color) -> void:
 var root:=Node3D.new();stage.add_child(root);root.position=at
 for i in range(count):model("soldier",Vector3((i%3)*.35,0,int(i/3)*.38),.55,root)
 items["dynamic_"+key]=root

func highlight(id: String) -> void:
 selected=id
 if is_instance_valid(selection_ring):selection_ring.queue_free();selection_ring=null
 if not sites.has(id):return
 var shape:=TorusMesh.new();shape.inner_radius=1.05;shape.outer_radius=1.14;shape.rings=24;shape.ring_segments=8
 selection_ring=MeshInstance3D.new();selection_ring.mesh=shape;selection_ring.material_override=mat(Color("#d7bb74"),.3);selection_ring.position=sites[id]+Vector3(0,.14,0);stage.add_child(selection_ring)

func show_empire(record: Array,available: int) -> void:
 clear_stage();world_mode=true;world_landscape()
 var coordinates: Array=[geo(73,38),geo(102,57),geo(27,19),geo(93,-4),geo(4,59),geo(-104,30),Vector3(7.4,.18,4.1)]
 var titles: Array=["西域","草原","西亚北非","南亚大洋","欧罗巴","美洲","悖论核心"]
 for i in range(7):
  var p: Vector3=coordinates[i];sites[str(i)]=p
  model("tower",p,.42 if i<=available else .3)
  if i<record.size():
   model("banner",p+Vector3(.7,0,.4),.85)
   var cap: String=record[i].get("capability","")
   if cap in ["verified_supply","trade_network"]:model("wagon",p+Vector3(-.8,0,.8),.45)
   elif cap=="clean_water":model("well",p+Vector3(-.8,0,.8),.65)
   elif cap=="ocean_network":model("ship",p+Vector3(-.8,0,.8),.35)
   else:model("soldier",p+Vector3(-.8,0,.8),.65)
  var caption:=label_at(titles[i],p+Vector3(0,1.85,0));caption.visible=false;captions[str(i)]=caption
  if i>0:beam(coordinates[i-1]+Vector3(0,.2,0),p+Vector3(0,.2,0),Color("#bca16c")if i<=record.size()else Color("#3d4941"))

func geo(longitude: float,latitude: float) -> Vector3:return Vector3(longitude/180*8.6,.12,-latitude/90*4.8)
func world_landscape() -> void:
 cube(Vector3(0,-.6,0),Vector3(19,.8,12),Color("#352c21"))
 cube(Vector3(0,-.17,0),Vector3(18.6,.09,11.6),Color("#274e54"))
 var continents: Array=[
  [[-166,66],[-130,70],[-105,80],[-57,58],[-80,25],[-97,16],[-113,28],[-125,45],[-153,58]],
  [[-81,12],[-48,-1],[-35,-8],[-43,-25],[-68,-55],[-75,-25]],
  [[-11,36],[3,60],[34,71],[71,74],[132,61],[176,60],[151,44],[124,21],[112,0],[95,6],[76,7],[64,28],[45,12],[28,35]],
  [[-17,34],[9,36],[35,30],[51,12],[38,-19],[20,-35],[10,-22],[-1,5],[-17,15]],
  [[113,-22],[130,-11],[151,-22],[154,-38],[134,-44],[115,-34]],
  [[-53,59],[-22,72],[-40,83],[-61,77]],
  [[-172,-69],[-121,-70],[-61,-65],[3,-72],[59,-67],[129,-70],[173,-69],[174,-84],[-171,-84]]]
 for points in continents:
  var polygon:=PackedVector2Array()
  for p in points:
   var v:=geo(p[0],p[1]);polygon.append(Vector2(v.x,v.z))
  var indices:=Geometry2D.triangulate_polygon(polygon);var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
  for idx in indices:
   var v: Vector2=polygon[idx];surface.set_color(Color("#8c8d62").srgb_to_linear());surface.add_vertex(Vector3(v.x,.08,v.y))
  surface.generate_normals();var land:=MeshInstance3D.new();land.mesh=surface.commit();land.material_override=FieldAssets.material();stage.add_child(land)
  for i in range(polygon.size()):
   var a: Vector2=polygon[i];var b: Vector2=polygon[(i+1)%polygon.size()]
   beam(Vector3(a.x,.09,a.y),Vector3(b.x,.09,b.y),Color("#c1ab71"),.025)
 for latitude in [-60,-30,0,30,60]:beam(geo(-178,latitude),geo(178,latitude),Color("#426b6d"),.015)
 label_at("架空远征图 · 地形示意",Vector3(-5,.15,4.6),Color("#bbb896"))

func pick(point: Vector2) -> String:
 var best:="";var distance_px:=65.0
 for id in sites:
  var screen:=camera.unproject_position(sites[id]+Vector3(0,.6,0));var d:=screen.distance_to(point)
  if d<distance_px:best=id;distance_px=d
 return best
func update_camera() -> void:
 camera.size=distance;camera.position=Vector3(sin(orbit)*24,20,cos(orbit)*24);camera.look_at(Vector3.ZERO)
func _process(delta: float) -> void:
 if paused:return
 if reduced_motion:
  if convoy!=null:convoy.position=convoy_goal
  if raiders!=null:raiders.position=raiders_goal
  return
 age+=delta
 if convoy!=null:
  var traveling: bool=convoy.position.distance_to(convoy_goal)>.03
  convoy.position=convoy.position.lerp(convoy_goal,minf(1,delta*1.8))
  if traveling:
   for wheel in wheel_nodes:wheel.rotation.x+=delta*5
 if raiders!=null:raiders.position=raiders.position.lerp(raiders_goal,minf(1,delta*1.7))
