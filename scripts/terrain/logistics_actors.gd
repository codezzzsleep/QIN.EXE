class_name LogisticsActors
extends Node3D
## Models follow the accepted command history. ExpeditionMission owns every quantity.
var board
var convoy: Node3D
var wagon_bodies: MultiMeshInstance3D
var wheels: MultiMeshInstance3D
var sacks: MultiMeshInstance3D
var horses: MultiMeshInstance3D
var horse_legs: MultiMeshInstance3D
var transfers: MultiMeshInstance3D
var lost_cargo: MultiMeshInstance3D
var escort: Dictionary={}
var crews: Dictionary={}
var state: Dictionary={}
var selected:="convoy"
var from:=Vector3.ZERO
var to:=Vector3.ZERO
var travel:=1.0
var duration:=1.0
var elapsed:=0.0
var prepare_target:=""
var dispatch:=""
var dispatch_from:=Vector3.ZERO
var dispatch_to:=Vector3.ZERO
var dispatch_age:=1.0
var transfer_age:=1.0
var transfer_kind:=""
var wheel_phase:=0.0
var selection_ring: MeshInstance3D
var route: Array[Vector3]=[]
var cargo_delta:=0
var people_delta:=0
const SCALE:=.78
const CART_SPACING:=2.8

func build(owner_board,definition: Dictionary,value: Dictionary) -> void:
 board=owner_board;state=value.duplicate(true)
 convoy=Node3D.new();convoy.name="GrainConvoy";add_child(convoy)
 wagon_bodies=batch("ship" if definition["id"]=="americas" else "wagon",4,self)
 wheels=batch("wheel",16,self);sacks=batch("sack",16,self)
 horses=batch("horse",4,self);horse_legs=batch("horse_leg",16,self)
 transfers=batch("sack",4,self);transfers.multimesh.visible_instance_count=0
 lost_cargo=batch("sack",4,self);lost_cargo.multimesh.visible_instance_count=0
 pick_box(convoy,"convoy",Vector3(0,.65,0),Vector3(2.0,1.8,2.5))
 escort=formation("soldier",12,"escort");escort["root"].scale=Vector3.ONE*.73
 if seafaring():
  var barge:=MeshInstance3D.new();barge.mesh=FieldAssets.mesh("skiff");barge.scale=Vector3(1.3,.7,1.5);barge.position=Vector3(0,-.25,.8);escort["root"].add_child(barge)
 var i:=0
 for id in value["loadout"]:
  var mesh_id: String={"builders":"worker","guard":"soldier","medicine":"medic","ropes":"porter"}[id]
  crews[id]=formation(mesh_id,3,id)
  crews[id]["offset"]=Vector3(-1.9 if i==0 else 1.9,0,-.2)
  crews[id]["root"].scale=Vector3.ONE*.85
  if definition["id"]=="americas":
   var tender:=MeshInstance3D.new();tender.mesh=FieldAssets.mesh("skiff");tender.scale=Vector3(1.3,.65,1.1);tender.position=Vector3(0,-.15,.5);crews[id]["root"].add_child(tender)
  pick_box(crews[id]["root"],id,Vector3(0,.8,.5),Vector3(1.9,1.9,2.2));i+=1
 selection_ring=MeshInstance3D.new();var ring:=TorusMesh.new();ring.inner_radius=.8;ring.outer_radius=.85;ring.rings=24;ring.ring_segments=6;selection_ring.mesh=ring
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#d9bd7e");mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;selection_ring.material_override=mat;add_child(selection_ring)
 route.append(board.node_position("start")+(Vector3(5.0,0,.7) if seafaring() else Vector3(-2.5,0,4.1)))
 for id in value["trail"]:route.append(board.node_position(id))
 from=board.node_position(value["node"]);to=from;convoy.position=from
 var ahead: Vector3=board.node_position("fork")-board.node_position("start") if route.size()<2 else route[-1]-route[-2]
 convoy.rotation.y=atan2(-ahead.x,-ahead.z)
 refresh_quantities();animate(0,false)

func batch(id: String,count: int,parent: Node3D) -> MultiMeshInstance3D:
 var item:=MultiMeshInstance3D.new();var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=FieldAssets.mesh(id);mm.instance_count=count
 item.multimesh=mm;parent.add_child(item);return item

func formation(mesh_id: String,count: int,id: String) -> Dictionary:
 var root:=Node3D.new();root.name="Formation_"+id;add_child(root)
 return {"root":root,"bodies":batch(mesh_id,count,root),"legs":batch("leg",count*2,root),"count":count,"id":id}

func pick_box(parent: Node3D,id: String,at: Vector3,size: Vector3) -> void:
 var area:=Area3D.new();area.collision_layer=4;area.collision_mask=0;area.set_meta("unit",id);area.position=at;parent.add_child(area)
 var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=size;shape.shape=box;area.add_child(shape)

func refresh_quantities() -> void:
 var carts:=clampi(ceili(float(state["cargo"])/100),0,4)
 wagon_bodies.multimesh.visible_instance_count=carts;wheels.multimesh.visible_instance_count=0 if seafaring() else carts*4
 sacks.multimesh.visible_instance_count=clampi(ceili(float(state["cargo"])/25),0,16)
 horses.multimesh.visible_instance_count=0 if seafaring() else carts;horse_legs.multimesh.visible_instance_count=0 if seafaring() else carts*4
 var alive:=clampi(ceili(12.0*float(state["people"])/100),0,12)
 escort["bodies"].multimesh.visible_instance_count=alive;escort["legs"].multimesh.visible_instance_count=alive*2

func seafaring() -> bool:return board.definition["id"]=="americas"

func apply(value: Dictionary,kind: String,target: String,unit: String) -> void:
 var previous: String=state["node"]
 cargo_delta=int(value["cargo"])-int(state["cargo"]);people_delta=int(value["people"])-int(state["people"])
 state=value.duplicate(true);lost_cargo.multimesh.visible_instance_count=0
 if kind=="move" and previous!=value["node"]:
  from=convoy.position;to=board.node_position(value["node"])
  duration=clampf(from.distance_to(to)*.32,1.5,3.2);travel=0
 elif kind=="prepare" and crews.has(unit):
  dispatch=unit;prepare_target=target;dispatch_age=0
  dispatch_from=crews[unit]["root"].position;dispatch_to=board.node_position(target)+Vector3(.85,0,.65)
 elif kind in ["trade","rest"]:
  transfer_kind=kind;transfer_age=0
  transfers.multimesh.visible_instance_count=4 if kind=="trade" else 0
 else:refresh_quantities()

func moving() -> bool:return travel<1 or dispatch_age<1 or transfer_age<1

func point_behind(distance: float) -> Transform3D:
 var points: Array[Vector3]=route.duplicate()
 if travel<1:points.append(convoy.position)
 var cursor: Vector3=points[-1]
 var toward: Vector3=board.node_position("fork")-board.node_position("start")
 for i in range(points.size()-2,-1,-1):
  var length:=Vector2(cursor.x,cursor.z).distance_to(Vector2(points[i].x,points[i].z))
  if length<.001:continue
  toward=cursor-points[i]
  if distance<=length:
   cursor=cursor.lerp(points[i],distance/length);distance=0;break
  distance-=length;cursor=points[i]
 if distance>0:cursor-=toward.normalized()*distance
 cursor.y=board.surface_height(cursor.x,cursor.z)
 var angle:=atan2(-toward.x,-toward.z)
 if seafaring():cursor.x=clampf(cursor.x,-10.3,10.3);cursor.z=clampf(cursor.z,-5.8,5.8)
 return Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*(.64 if seafaring() else SCALE)),cursor)

func animate(delta: float,paused: bool) -> void:
 if not is_instance_valid(convoy):return
 if not paused:
  if not board.reduced_motion:elapsed+=delta
  if travel<1:
   travel=minf(1,travel+delta/duration)
   var line: Vector3=from.lerp(to,smoothstep(0,1,travel));line.y=board.surface_height(line.x,line.z)
   wheel_phase+=convoy.position.distance_to(line)/(.34*SCALE);convoy.position=line
   var toward:=Vector3(to.x-from.x,0,to.z-from.z)
   if toward.length()>.01:convoy.rotation.y=atan2(-toward.x,-toward.z)
   if travel>=1:
    convoy.position=to;convoy.position.y=board.surface_height(to.x,to.z);route.append(to);refresh_quantities();show_losses()
  if dispatch_age<1:
   var before:=dispatch_age;dispatch_age=minf(1,dispatch_age+delta/3.2)
   var crew_root: Node3D=crews[dispatch]["root"]
   var working: bool=dispatch_age>=.4 and dispatch_age<.65
   var fraction:=smoothstep(0,1,dispatch_age/.4) if dispatch_age<.4 else 1.0 if working else 1-smoothstep(0,1,(dispatch_age-.65)/.35)
   var location:=dispatch_from.lerp(dispatch_to,fraction);location.y=.2 if seafaring() else board.surface_height(location.x,location.z)
   crew_root.position=location
   var toward:=dispatch_to-dispatch_from
   if toward.length()>.01:crew_root.rotation.y=atan2(-toward.x,-toward.z)+(PI if dispatch_age>=.65 else 0)
   if before<.65 and dispatch_age>=.65:board.preparation_finished(prepare_target)
  if transfer_age<1:
   transfer_age=minf(1,transfer_age+delta/1.6)
   for i in range(4):
    var t:=clampf(transfer_age*1.5-i*.13,0,1)
    var start: Vector3=board.node_position(state["node"])+Vector3(1.0,.4,-.8)
    var end:=convoy.position+Vector3(0,.65,0)
    var location:=start.lerp(end,t)+Vector3(0,sin(t*PI)*.8,0)
    transfers.multimesh.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ONE*.75),location))
   if transfer_age>=1:transfers.multimesh.visible_instance_count=0;refresh_quantities()
 pose_carts()
 var escort_root: Node3D=escort["root"]
 escort_root.position=convoy.position+convoy.basis*Vector3(-2.15,0,2.4);escort_root.position.y=.2 if seafaring() else board.surface_height(escort_root.position.x,escort_root.position.z)
 if seafaring():escort_root.position=point_behind(2.8).origin+Vector3(0,.4,1.2)
 escort_root.position.x=clampf(escort_root.position.x,-9.65,9.65);escort_root.position.z=clampf(escort_root.position.z,-5.0,5.0)
 if not seafaring():escort_root.position.y=board.surface_height(escort_root.position.x,escort_root.position.z)
 escort_root.rotation.y=convoy.rotation.y
 pose_formation(escort,travel<1)
 for id in crews:
  var group: Dictionary=crews[id]
  if id!=dispatch or dispatch_age>=1:
   group["root"].position=convoy.position+convoy.basis*group["offset"]
   if seafaring():group["root"].position=point_behind(1.2 if id==state["loadout"][0] else 4.1).origin+Vector3(0,.3,.9)
   group["root"].position.y=.2 if seafaring() else board.surface_height(group["root"].position.x,group["root"].position.z);group["root"].rotation.y=convoy.rotation.y
  pose_formation(group,travel<1 or id==dispatch and (dispatch_age<.4 or dispatch_age>.65 and dispatch_age<1))
 var focus: Node3D=convoy if selected=="convoy" or not crews.has(selected) else crews[selected]["root"]
 selection_ring.position=focus.position+Vector3(0,.045,0)
 selection_ring.scale=Vector3(1.1,1,1.1) if selected=="convoy" else Vector3(.85,1,.85)

func pose_carts() -> void:
 for i in range(4):
  var basis_transform:=point_behind(i*CART_SPACING)
  wagon_bodies.multimesh.set_instance_transform(i,basis_transform)
  var horse_transform:=basis_transform*Transform3D(Basis().scaled(Vector3.ONE*.82),Vector3(0,0,-2))
  horses.multimesh.set_instance_transform(i,horse_transform)
  for j in range(4):
   var side: float=-1 if j%2==0 else 1
   wheels.multimesh.set_instance_transform(i*4+j,basis_transform*Transform3D(Basis(Vector3.RIGHT,wheel_phase),Vector3(side*.72,.4,-.65 if j<2 else .65)))
   var phase: float=sin(elapsed*9+j*PI*.5)*(.35 if travel<1 and not board.reduced_motion else 0)
   horse_legs.multimesh.set_instance_transform(i*4+j,horse_transform*Transform3D(Basis(Vector3.RIGHT,phase),Vector3(side*.17,.72,-.37 if j<2 else .34)))
   var cargo_at:=Vector3((j%2)*.45-.225,.74,-.5+int(j/2)*.7)
   sacks.multimesh.set_instance_transform(i*4+j,basis_transform*Transform3D(Basis(),cargo_at))

func show_losses() -> void:
 var count:=clampi(ceili(float(-cargo_delta)/25),0,4)
 lost_cargo.multimesh.visible_instance_count=count
 for i in range(count):
  var p:=convoy.position+Vector3(.75+i*.3,0,.5-i*.22);p.y=board.surface_height(p.x,p.z)
  lost_cargo.multimesh.set_instance_transform(i,Transform3D(Basis.from_euler(Vector3(.7,i*.9,.3)).scaled(Vector3.ONE*.7),p))

func pose_formation(group: Dictionary,walking: bool) -> void:
 var root: Node3D=group["root"]
 for i in range(group["count"]):
  var pos:=Vector3((i%3-1)*.58,0,int(i/3)*.78)
  var at: Vector3=root.to_global(pos)
  pos.y=0.0 if seafaring() else (board.surface_height(at.x,at.z)-root.position.y)/root.scale.y
  var gait: float=sin(elapsed*8+i*1.7)*(.38 if walking and not board.reduced_motion else 0)
  group["bodies"].multimesh.set_instance_transform(i,Transform3D(Basis(),pos))
  for side in range(2):
   var hip:=pos+Vector3(-.13 if side==0 else .13,.6,0)
   group["legs"].multimesh.set_instance_transform(i*2+side,Transform3D(Basis(Vector3.RIGHT,gait if side==0 else -gait),hip))
