class_name PhysicalExpedition
extends ContinuousExpedition
## The same rehearsal, operated through actual models on a persistent landscape.
const BOARD_RECT := Rect2(29,145,1048,560)
var field_view: SubViewport
var field: TerrainBoard
var field_image: TextureRect
var field_key:=""
var selected_unit:="convoy"
var dragged_unit:=""
var camera_drag:=false
var projection_age:=0.0
var unit_controls: Dictionary={}
var terrain_hint: Label
var command_note: Label
var label_leaders: Control
var frame_total:=0.0
var frame_count:=0
var max_frame:=0.0
var frame_clock:=0
var result_shown:=false
var was_moving:=false
var fluid_quality:=false
var pixel_ratio:=1.0

func ensure_field() -> void:
 var key: String=str(view["run"])+":"+core.chapter()["id"]+":"+str(journey.get("attempts",{}).get(core.chapter()["id"]+":"+proposed_stance,0))
 if field_key==key and is_instance_valid(field):return
 if is_instance_valid(field_view):remove_child(field_view);field_view.queue_free()
 field_view=SubViewport.new();field_view.name="Tactical3DViewport";field_view.size=Vector2i(BOARD_RECT.size);field_view.own_world_3d=true
 field_view.transparent_bg=false;field_view.msaa_3d=Viewport.MSAA_2X;field_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(field_view)
 field=TerrainBoard.new();field.name="PhysicalLogistics";field_view.add_child(field);field.build(mission.definition,mission.state)
 field_key=key;selected_unit="convoy";dragged_unit="";result_shown=false;was_moving=false
 fluid_quality=bool(journey.get("fluid_terrain",OS.has_feature("web")));apply_quality()
 frame_total=0;frame_count=0;max_frame=0;frame_clock=0

func field_point(point: Vector2) -> Vector2:return point*pixel_ratio
func canvas_point(point: Vector2) -> Vector2:return BOARD_RECT.position+point/pixel_ratio

func map_point(id: String) -> Vector2:
 if is_instance_valid(field) and is_instance_valid(field.camera) and mission.definition.get("kind","")!="circuit":
  return canvas_point(field.camera.unproject_position(field.node_position(id)+Vector3(0,.8,0)))
 return super.map_point(id)

func draw_mission() -> void:
 if mission.definition.get("kind","")=="circuit":
  if is_instance_valid(field_view):field_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
  super.draw_mission();return
 ensure_field();mode="mission";clear(play_layer);result_shown=false
 image_at(play_layer,art_path(chapter_play()["art"]),Vector2.ZERO,BASE).modulate=Color(.2,.25,.25)
 field_image=TextureRect.new();field_image.texture=field_view.get_texture();field_image.position=BOARD_RECT.position;field_image.size=BOARD_RECT.size
 field_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;field_image.stretch_mode=TextureRect.STRETCH_SCALE;field_image.mouse_filter=Control.MOUSE_FILTER_IGNORE;play_layer.add_child(field_image)
 label_leaders=group(play_layer);label_leaders.draw.connect(draw_label_leaders)
 panel_at(play_layer,Vector2(1097,145),Vector2(316,620),Color(.025,.045,.048,.97))
 panel_at(play_layer,Vector2(29,708),Vector2(1048,83),Color(.025,.045,.048,.96))
 text_at(play_layer,"亲征 · "+core.chapter()["region"],Vector2(45,28),Vector2(1000,53),34,GOLD)
 text_at(play_layer,"第%d / %d刻    行粮 %d格    补给 %d份    兵力 %d" % [mission.state["turn"],mission.state["deadline"],mission.state["reserve"],mission.state["cargo"],mission.state["people"]],Vector2(47,94),Vector2(1320,42),22)
 button(play_layer,"mission_home","暂停 / 离开",Vector2(1140,29),Vector2(255,45),pause_mission)
 unit_controls={}
 var ids: Array=["convoy"]+mission.state["loadout"]
 for i in range(ids.size()):
  var id: String=ids[i]
  var label: String="粮船" if core.chapter()["id"]=="americas" else "粮队"
  if id!="convoy":label=mission.kit_name(id)
  var value: int=mission.state["cargo"] if id=="convoy" else int(mission.state["tools"].get(id,0))
  var suffix:=str(value)+("份" if id=="convoy" else "次")
  unit_controls[id]=button(play_layer,"unit:"+id,label+" · "+suffix,Vector2(47+i*164,158),Vector2(151,39),func():select_unit(id),id==selected_unit)
 button(play_layer,"camera_follow","总览" if field.follow_convoy else "近看队伍",Vector2(732,158),Vector2(130,39),toggle_follow)
 button(play_layer,"terrain_quality","画面 · 流畅" if fluid_quality else "画面 · 精细",Vector2(874,158),Vector2(177,39),toggle_quality)
 for site in mission.definition["nodes"]:
  var id: String=site["id"]
  var b:=button(play_layer,"node:"+id,site["name"],Vector2.ZERO,Vector2(114,30),func():selected_node=id;field.set_selected(selected_unit,id);draw_mission())
  b.add_theme_font_size_override("font_size",16)
 var detail: Dictionary=mission.node(selected_node)
 text_at(play_layer,detail.get("name","点一处地点"),Vector2(1120,163),Vector2(270,48),29,GOLD)
 var description: String=str(detail.get("detail","")).replace("队伍","兵力")
 if mission.state["prepared"].has(selected_node):
  description={"bridge":"工匠已补齐桥板。粮车与兵阵可以安全通过，修复记录会随这次推演保留。","rough":"绳索队已固定险道，陡坡上的人与粮草有了保护。","watch":"护卫已先行布防，经过这里不再因巡哨折损。","sick":"医官已处理疫水并隔离病源，这段风险已处置。","device":"护卫已经接应，单方扣押不会再造成这段路的折损。"}.get(detail.get("terrain",""),"准备已经完成，这一段的风险得到处置。")
 narrow_note(description,Vector2(1120,224),Vector2(270,138),20)
 command_note=text_at(play_layer,"",Vector2(1120,367),Vector2(270,48),17,JADE)
 command_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 button(play_layer,"move","",Vector2(1120,424),Vector2(270,59),func():mission_action("move",selected_node),true)
 button(play_layer,"prepare","",Vector2(1120,495),Vector2(270,59),func():mission_action("prepare",selected_node))
 button(play_layer,"wait","原地等一刻 · 错开巡哨",Vector2(1120,566),Vector2(270,52),func():mission_action("wait"))
 var local: String=mission.node(mission.state["node"]).get("terrain","")
 if local=="market":button(play_layer,"trade","订互保约 · 换补给",Vector2(1120,631),Vector2(270,53),func():mission_action("trade"))
 elif local=="water":button(play_layer,"rest","整队换水 · 补行粮",Vector2(1120,631),Vector2(270,53),func():mission_action("rest"))
 terrain_hint=text_at(play_layer,"",Vector2(48,661),Vector2(1008,36),18,GOLD)
 terrain_hint.add_theme_color_override("font_outline_color",Color.BLACK);terrain_hint.add_theme_constant_override("outline_size",5)
 text_at(play_layer,"右键转镜头 · 滚轮缩放 · 每车约百份，兵阵随剩余兵力变化",Vector2(47,720),Vector2(1020,28),17,JADE)
 var limits: Dictionary=mission.definition["stances"][proposed_stance]
 text_at(play_layer,"送达：补给≥%d · 兵力≥%d · 必经 %s%s" % [limits["cargo"],limits["people"],mission.node(limits["via"])["name"]," · 须订互保约" if proposed_stance=="gold" else ""],Vector2(47,754),Vector2(1030,31),18,GOLD)
 field.set_selected(selected_unit,selected_node);project_labels();refresh_command_buttons();play_layer.show()
 if mission.state["status"]!="playing" and not field.actors.moving():show_arrival_result()

func project_labels() -> void:
 if not is_instance_valid(field) or mode!="mission" or mission.definition.get("kind","")=="circuit":return
 var occupied: Array[Rect2]=[]
 var models: Array[Rect2]=[]
 var actors:=field.actors
 for i in range(actors.wagon_bodies.multimesh.visible_instance_count):
  var t: Transform3D=actors.wagon_bodies.multimesh.get_instance_transform(i)
  var at:=canvas_point(field.camera.unproject_position(t*Vector3(0,.7,0)))
  models.append(Rect2(at-Vector2(37,44),Vector2(74,88)))
 for id in actors.crews:
  var at:=canvas_point(field.camera.unproject_position(actors.crews[id]["root"].position+Vector3(0,.65,.3)))
  models.append(Rect2(at-Vector2(42,48),Vector2(84,96)))
 var offsets: Array[Vector2]=[Vector2(-57,-73),Vector2(-57,-112),Vector2(35,-90),Vector2(-149,-90),Vector2(-57,-151),Vector2(50,-130),Vector2(-164,-130),Vector2(-57,34)]
 for b in controls:
  if not is_instance_valid(b) or not play_layer.is_ancestor_of(b):continue
  var id: String=b.get_meta("action_id","")
  if not id.begins_with("node:"):continue
  var key:=id.get_slice(":",1);var p:=map_point(key)+Vector2(-108,-90) if key=="start" else map_point(key)+Vector2(-57,-73)
  b.visible=BOARD_RECT.grow(-9).has_point(p+Vector2(57,15))
  if not b.visible:continue
  var rect:=Rect2(p,Vector2(114,30));var best_cost:=INF
  for offset in offsets:
   var candidate:=Rect2(map_point(key)+offset,rect.size)
   candidate.position.x=clampf(candidate.position.x,BOARD_RECT.position.x+10,BOARD_RECT.end.x-124)
   candidate.position.y=clampf(candidate.position.y,BOARD_RECT.position.y+67,BOARD_RECT.end.y-89)
   var cost: float=offset.distance_to(Vector2(-57,-73))*.01
   for other in occupied:
    if candidate.intersects(other.grow(4)):cost+=1000
   for model in models:
    if candidate.intersects(model):cost+=1000
   if cost<best_cost:rect=candidate;best_cost=cost
  occupied.append(rect);b.position=rect.position;b.size=rect.size
  if b.has_meta("terrain_styled"):continue
  b.set_meta("terrain_styled",true)
  for state_name in ["normal","hover","focus","pressed"]:
   var box:=StyleBoxFlat.new();box.bg_color=Color(.04,.075,.075,.75) if key!=selected_node else Color(.73,.62,.41,.95)
   box.border_color=Color(.67,.61,.45,.6);box.set_border_width_all(1);box.set_corner_radius_all(3);box.set_content_margin_all(3)
   b.add_theme_stylebox_override(state_name,box)
  b.add_theme_color_override("font_color",Color("#142728") if key==selected_node else Color("#ede3cd"))

 if is_instance_valid(label_leaders):label_leaders.queue_redraw()

func draw_label_leaders() -> void:
 if not is_instance_valid(field):return
 for b in controls:
  if not is_instance_valid(b) or not b.is_visible_in_tree() or not play_layer.is_ancestor_of(b):continue
  var id: String=b.get_meta("action_id","")
  if not id.begins_with("node:"):continue
  var at:=canvas_point(field.camera.unproject_position(field.node_position(id.get_slice(":",1))))
  var start:=b.position+Vector2(b.size.x*.5,b.size.y)
  label_leaders.draw_line(start,at,Color(.79,.72,.51,.52),1,true)
  label_leaders.draw_circle(at,2,Color(.84,.76,.57,.8))

func select_unit(id: String) -> void:
 if id!="convoy" and id not in mission.state["loadout"]:return
 selected_unit=id;field.set_selected(selected_unit,selected_node)
 for key in unit_controls:
  var b: Button=unit_controls[key]
  if is_instance_valid(b):
   var box:=StyleBoxFlat.new();box.bg_color=GOLD if key==id else Color(.025,.045,.05,.92);box.border_color=GOLD;box.set_border_width_all(1);box.set_content_margin_all(6)
   b.add_theme_stylebox_override("normal",box);b.add_theme_color_override("font_color",Color("#142728") if key==id else TEXT)
 refresh_command_buttons()

func required_unit(target: String) -> String:
 return {"bridge":"builders","rough":"ropes","watch":"guard","sick":"medicine","device":"guard"}.get(mission.node(target).get("terrain",""),"")

func refresh_command_buttons() -> void:
 if not is_instance_valid(field) or mission.definition.get("kind","")=="circuit":return
 var busy: bool=field.actors.moving();var playing: bool=mission.state["status"]=="playing"
 var adjacent: bool=selected_node in mission.neighbors(mission.state["node"])
 var required:=required_unit(selected_node)
 var prepared: bool=mission.state["prepared"].has(selected_node)
 for b in controls:
  if not is_instance_valid(b) or not play_layer.is_ancestor_of(b):continue
  var id: String=b.get_meta("action_id","")
  if id=="move":
   b.text="当前位置 · 请选下一地点" if selected_node==mission.state["node"] else "先选相邻地点" if not adjacent else "让粮队前往 · 耗1刻" if selected_unit=="convoy" else "先选粮队，再下行军令"
   b.disabled=busy or not playing or selected_unit!="convoy" or not adjacent
  elif id=="prepare":
   b.text="已准备，粮队可通行" if prepared else "此处无需准备" if required.is_empty() else "派"+mission.kit_name(required)+"先行 · 耗1刻"
   b.disabled=busy or not playing or selected_unit!=required or not adjacent or prepared or int(mission.state["tools"].get(required,0))<1
  elif id in ["wait","rest","trade"]:b.disabled=busy or not playing or id=="rest" and int(mission.state["reserve"])>8 or id=="trade" and mission.state["node"] in mission.state["traded"]
 if is_instance_valid(command_note):
  command_note.text="粮队已在这里 · 请选择相邻地点" if selected_node==mission.state["node"] else "准备已完成 · 风险已处置" if prepared else "下一刻巡哨经过 · 可等待避开" if mission.danger(selected_node,int(mission.state["turn"])+1) else "可先派"+mission.kit_name(required)+"处置风险" if not required.is_empty() else "从这里选择相邻的下一段路"
 if is_instance_valid(terrain_hint):
  if busy:terrain_hint.text="工匠正在到场、作业并归队…" if field.actors.dispatch_age<1 else "粮草正在装车…" if field.actors.transfer_age<1 else "军令已发出，队伍正在路上…"
  elif mission.state["turn"]>0:terrain_hint.text=str(mission.state["log"][-1])
  else:terrain_hint.text="点粮队或准备队，再拖到相邻地点；也可点地点，用右侧按钮下令。"

func mission_action(kind: String,target: String="") -> void:
 if mission.definition.get("kind","")=="circuit":super.mission_action(kind,target);return
 if explicit_pause() or not modal.is_empty() or not is_instance_valid(field) or field.actors.moving():return
 if kind=="move" and selected_unit!="convoy":notify("先点粮队，再决定它要走的路。");return
 if kind=="prepare" and selected_unit!=required_unit(target):notify("这段需要"+mission.kit_name(required_unit(target))+"。先选对人，再让他们先行。");return
 if not mission.act(kind,target):notify("这一步无法执行。请查看相邻路线、人手余量和已完成的准备。");return
 field.apply(mission.state,kind,target,selected_unit);was_moving=field.actors.moving()
 play_cue(kind=="move");save_journey();draw_mission()

func show_arrival_result() -> void:
 if result_shown:return
 result_shown=true;draw_mission_result()

func toggle_follow() -> void:
 field.follow_convoy=not field.follow_convoy
 field.zoom=12.5 if field.follow_convoy else 17.5
 if not field.follow_convoy:field.camera_target=Vector3.ZERO;field.orbit_angle=.12
 field.update_camera();draw_mission()

func apply_quality() -> void:
 pixel_ratio=.75 if fluid_quality else 1.0
 field_view.size=Vector2i(BOARD_RECT.size*pixel_ratio);field_view.msaa_3d=Viewport.MSAA_DISABLED if fluid_quality else Viewport.MSAA_2X
 field.sunlight.shadow_enabled=not fluid_quality

func toggle_quality() -> void:
 fluid_quality=not fluid_quality;journey["fluid_terrain"]=fluid_quality;apply_quality();save_journey();draw_mission()

func show_modal(kind: String) -> void:
 dragged_unit="";camera_drag=false
 super.show_modal(kind)

func over_field_button(point: Vector2) -> bool:
 var screen: Vector2=canvas.get_global_transform()*point
 for b in controls:
  if is_instance_valid(b) and b.is_visible_in_tree() and play_layer.is_ancestor_of(b) and b.get_global_rect().has_point(screen):return true
 return false

func _input(event: InputEvent) -> void:
 var physical: bool=mode=="mission" and is_instance_valid(field) and mission.definition.get("kind","")!="circuit" and play_layer.visible
 if physical and event is InputEventMouse and not explicit_pause() and modal.is_empty():
  if is_instance_valid(continuity) and continuity.active:return
  var p: Vector2=canvas.get_global_transform_with_canvas().affine_inverse()*event.position
  var local:=field_point(p-BOARD_RECT.position)
  if event is InputEventMouseMotion:
   if camera_drag:field.orbit_angle=clampf(field.orbit_angle-event.relative.x*.004,-.75,.75);field.update_camera();project_labels();get_viewport().set_input_as_handled()
   return
  if event is InputEventMouseButton:
   if event.button_index==MOUSE_BUTTON_RIGHT:
    camera_drag=event.pressed and BOARD_RECT.has_point(p);get_viewport().set_input_as_handled();return
   if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and BOARD_RECT.has_point(p):
    field.zoom=clampf(field.zoom+(-.8 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .8),11.5,25);field.update_camera();project_labels();get_viewport().set_input_as_handled();return
   if event.button_index==MOUSE_BUTTON_LEFT:
    if event.pressed and BOARD_RECT.has_point(p) and p.y>BOARD_RECT.position.y+58 and not result_shown:
     if over_field_button(p):return
     var unit:=field.pick_unit(local)
     if not unit.is_empty():select_unit(unit);dragged_unit=unit;get_viewport().set_input_as_handled();return
     var destination:=field.pick_node(local)
     if not destination.is_empty():
      selected_node=destination;field.set_selected(selected_unit,destination);draw_mission();get_viewport().set_input_as_handled();return
    elif not event.pressed and not dragged_unit.is_empty():
     var unit:=dragged_unit;dragged_unit=""
     var destination:=field.pick_node(local) if BOARD_RECT.has_point(p) else ""
     if not destination.is_empty() and destination!=mission.state["node"]:selected_node=destination;mission_action("move" if unit=="convoy" else "prepare",destination)
     get_viewport().set_input_as_handled();return
   return
 super._input(event)

func _process(delta: float) -> void:
 super._process(delta)
 if not is_instance_valid(field_view) or not is_instance_valid(field):return
 var visible_field: bool=mode=="mission" and mission.definition.get("kind","")!="circuit" and play_layer.visible and stage_group.visible
 field_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS if visible_field else SubViewport.UPDATE_DISABLED
 field.paused=not visible_field or explicit_pause();field.reduced_motion=preference_panel.reduced_motion
 if visible_field:
  var now:=Time.get_ticks_usec()
  if frame_clock>0:
   var seconds:=float(now-frame_clock)/1000000.0
   frame_total+=seconds;frame_count+=1;max_frame=maxf(max_frame,seconds)
  frame_clock=now
  projection_age+=delta
  if projection_age>.1:projection_age=0;project_labels();refresh_command_buttons()
  if was_moving and not field.actors.moving():
   was_moving=false;refresh_command_buttons()
   if mission.state["status"]!="playing":show_arrival_result()
 else:frame_clock=0

func trace() -> void:
 super.trace()
 if not OS.has_feature("web") or not is_instance_valid(field):return
 if mode!="mission" or mission.definition.get("kind","")=="circuit":
  JavaScriptBridge.eval("window.qinTerrain={visible:false}",true);return
 var units: Dictionary={}
 for id in ["convoy"]+mission.state.get("loadout",[]):
  var at: Vector3=field.actors.convoy.position+Vector3(0,.65,0) if id=="convoy" else field.actors.crews[id]["root"].position+Vector3(0,.6,.45)
  var screen: Vector2=canvas_point(field.camera.unproject_position(at))
  var point: Vector2=canvas.get_global_transform()*screen
  units[id]={"x":point.x,"y":point.y,"world":[at.x,at.y,at.z]}
 var a:=field.actors
 var places: Dictionary={}
 for site in mission.definition["nodes"]:
  var at: Vector2=canvas.get_global_transform()*canvas_point(field.camera.unproject_position(field.node_position(site["id"])+Vector3(0,.18,0)))
  places[site["id"]]={"x":at.x,"y":at.y}
 JavaScriptBridge.eval("window.qinTerrain=%s" % JSON.stringify({"visible":mode=="mission" and play_layer.visible,"selected_unit":selected_unit,"drag_unit":dragged_unit,"moving":a.moving(),"travel":a.travel,"dispatch":a.dispatch_age,"paused":field.paused,"prepared_visible":field.visible_preparations,"units":units,"nodes":places,"model_carts":a.wagon_bodies.multimesh.visible_instance_count,"model_sacks":a.sacks.multimesh.visible_instance_count,"model_troops":a.escort["bodies"].multimesh.visible_instance_count,"lost_sacks":a.lost_cargo.multimesh.visible_instance_count,"zoom":field.zoom,"angle":field.orbit_angle,"follow":field.follow_convoy,"fluid":fluid_quality,"frames":frame_count,"mean_fps":float(frame_count)/frame_total if frame_total>0 else 0,"max_frame_seconds":max_frame}),true)
