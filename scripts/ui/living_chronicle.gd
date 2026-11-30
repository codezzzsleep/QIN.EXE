class_name LivingChronicle
extends PhysicalExpedition
## A continuous story: background, a visible example, inquiry, sealed order, actual march.
var story: Dictionary={}
var cinema: Control
var movie: ChronicleMovie
var demo: ChronicleDemo
var cinema_kind:=""
var cinema_page:=0
var cinema_next:=0
var cinema_paused:=false
var film_voice: CharacterVoice
var coach: Label
var coach_action: Button
var live_visual:=false
var live_dispatch_key:=""
var reconnect_result:=false
var cinema_age:=0.0
var future_sight: FutureSightOverlay
var audience: AudienceStage

func _ready() -> void:
 core=LiveCampaignCore.new()
 story=JSON.parse_string(FileAccess.get_file_as_string("res://data/chronicle_direction.json"))
 super._ready()
 cinema=group(canvas);cinema.z_index=40;cinema.hide()
 film_voice=CharacterVoice.new();film_voice.campaign="seven";add_child(film_voice)
 if FileAccess.file_exists("res://data/chronicle_voice_clips.json"):
  var clips=JSON.parse_string(FileAccess.get_file_as_string("res://data/chronicle_voice_clips.json"))
  film_voice.manifest.get_or_add("clips",{}).merge(clips.get("clips",{}),true)
 voice.manifest.get_or_add("clips",{}).merge(film_voice.manifest.get("clips",{}),true)
 for n in [overlay,preference_panel,desktop_options,music_controls]:canvas.move_child(n,canvas.get_child_count()-1)
 canvas.move_child(continuity,canvas.get_child_count()-1)
 rebuild_title()

func ensure_audience() -> void:
 if not is_instance_valid(audience):
  audience=AudienceStage.new();audience.z_index=11;canvas.add_child(audience)
 audience.configure(core.chapter()["id"],place_id,view.get("known",[]),view.get("reversal",false),data["characters"])
 audience.show()

func court_beat() -> bool:
 return event_kind in ["intro","question","free_reply","proof","scan","companion","reversal"]

func present_beat() -> void:
 super.present_beat()
 if not court_beat():
  if is_instance_valid(audience):audience.hide()
  stage_art.show()
  return
 ensure_audience()
 audience.address(sequence[sequence_index]["actor"])
 for n in play_layer.get_children():
  if n is TextureRect:n.hide()
  if event_kind in ["intro","reversal"]:n.hide()
 hide_world_controls()
 stage_kicker.hide();stage_title.hide();scene_note.hide()
 actor_label.hide();dialogue_scroll.hide();scene_controls.hide()
 in_world_dialogue=true;show_conversation()

func build_sequence(kind: String,id: String) -> Array[Dictionary]:
 var beats: Array[Dictionary]=super.build_sequence(kind,id)
 # The courier already departed before the real field operation. Its arrival
 # now opens the frontline report, without reenacting departure afterwards.
 if kind=="result" and beats.size()>3:
  return beats.slice(3)
 return beats

func read_record(path: String,key: String) -> Dictionary:
 return super.read_record(path.replace("expedition_","chronicle_"),key.replace("qin.expedition.","qin.chronicle."))
func write_record(path: String,key: String,value: Dictionary) -> void:
 super.write_record(path.replace("expedition_","chronicle_"),key.replace("qin.expedition.","qin.chronicle."),value)

func text_at(parent: Node,text: String,pos: Vector2,dimensions: Vector2,font_size: int=22,color: Color=TEXT) -> Label:
 var readable:=text
 for mark in ["。","，","；","：","？","！","、","）","》"]:readable=readable.replace(mark,"\u2060"+mark)
 var label:=super.text_at(parent,readable,pos,dimensions,font_size,color)
 label.language="zh_CN"
 return label

func rebuild_title() -> void:
 clear(title_group)
 image_at(title_group,"res://assets/expedition/unified_qin.jpg",Vector2.ZERO,BASE)
 var shade:=Gradient.new();shade.colors=PackedColorArray([Color(.015,.025,.03,.96),Color(.015,.025,.03,.04)]);var t:=GradientTexture2D.new();t.gradient=shade;t.fill_from=Vector2.ZERO;t.fill_to=Vector2(1,0)
 var wash:=TextureRect.new();wash.texture=t;wash.size=BASE;wash.mouse_filter=Control.MOUSE_FILTER_IGNORE;title_group.add_child(wash)
 text_at(title_group,"望 秦 社  /  一 道 军 令 的 旅 程",Vector2(75,93),Vector2(900,39),18,JADE)
 text_at(title_group,"大秦 · 2076",Vector2(70,183),Vector2(900,100),72)
 text_at(title_group,"天下已定。人心未定。",Vector2(77,311),Vector2(930,68),37,GOLD)
 text_at(title_group,"你是嬴政。\n有人献上捷报，有人藏起实收簿。\n来自未来的声音，等着你交出权力。\n\n亲自问清真相，再带着你的军令去前线。",Vector2(80,402),Vector2(770,195),25)
 button(title_group,"new","从六国归一开始 →",Vector2(80,651),Vector2(360,59),new_game,true)
 button(title_group,"resume","继续朕的天下",Vector2(457,651),Vector2(300,59),resume_game).disabled=saved.is_empty()
 button(title_group,"story_demo","先看怎么玩",Vector2(80,733),Vector2(220,43),func():show_cinema("demo",0))
 button(title_group,"story_background","重看时代背景",Vector2(321,733),Vector2(220,43),func():journey["history_replay"]=true;show_cinema("opening",0))
 build_header(title_group)

func build_header(parent: Node) -> void:
 super.build_header(parent)
 button(parent,"story_help","前情 / 指引",Vector2(859,27),Vector2(132,36),show_story_help)

func begin_prologue(replay: bool=false) -> void:
 prologue_replay=replay;journey["history_replay"]=replay
 prologue.hide();prologue.narration.stop()
 show_cinema("opening",0 if replay else int(journey.get("film_page",0)))

func show_cinema(kind: String,page: int=0) -> void:
 if not is_instance_valid(cinema):return
 if is_instance_valid(audience):audience.hide()
 if is_instance_valid(movie):movie.stop()
 if is_instance_valid(film_voice):film_voice.stop()
 voice.stop();directing=false;cinema_kind=kind;cinema_page=page;cinema_paused=false;cinema_age=0
 for node in [title_group,map_group,stage_group,ending_group,play_layer,conversation]:node.hide()
 clear(cinema);cinema.show();mode="cinema"
 var image: String="res://assets/expedition/yumen_bridge.jpg"
 var title:="";var text:="";var era:="";var clip:=""
 if kind=="opening":
  var card: Dictionary=story["opening"][page];image=card["image"];title=card["title"];text=card["text"];era=card["era"];clip=card["clip"]
  if not journey.get("history_replay",false):journey["intro_active"]=true;journey["film_page"]=page;save_journey()
 elif kind=="briefing":
  var c: Dictionary=data["chapters"][cinema_next];var thread: Dictionary=story["journey"][cinema_next]
  image=art_path(play_data["chapters"][c["id"]]["art"]);title=c["region"];era=c["time"]+" · 第%d章" % (cinema_next+1);text=thread["why"]+"\n"+thread["question"]
 elif kind=="dispatch":
  title="御玺已落。接下来，亲自把军令送到。";era="国库已按诏令结算 · 现在进入真实调度";text="你选定的人手、道路与时机会决定前线结果。失败后的再征发会额外消耗75石，已经下过的军令不会退回。";clip="dispatch";image=shot(direction["results"]["depart"]["image"])
 elif kind=="demo":
  title="先让人到场，再让粮车过桥。";era="操作演示 · 不改变你的进度";text="在现场点人物与原件查证；决定后长按盖玺。到前线，选队伍再点相邻地点，也可直接拖动模型。你可以先看一遍，再亲自做。"
 panel_at(cinema,Vector2.ZERO,BASE,Color(.018,.032,.036))
 if kind!="demo":
  movie=ChronicleMovie.new();movie.position=Vector2(52,89);movie.size=Vector2(1336,440);cinema.add_child(movie);movie.open(clip,image)
  if kind=="opening" and page==1:
   future_sight=FutureSightOverlay.new();future_sight.position=Vector2(52,89);future_sight.size=Vector2(1336,440);cinema.add_child(future_sight)
 else:
  demo=ChronicleDemo.new();demo.position=Vector2(190,129);demo.size=Vector2(980,380);cinema.add_child(demo);demo.active=true
 panel_at(cinema,Vector2(0,553),Vector2(1440,257),Color(.02,.035,.04,.98))
 text_at(cinema,era,Vector2(61,32),Vector2(1160,37),19,JADE)
 text_at(cinema,title,Vector2(61,575),Vector2(1300,58),33,GOLD)
 text_at(cinema,text,Vector2(65,640),Vector2(1280,78),23)
 button(cinema,"cinema_back","回到御座",Vector2(62,742),Vector2(190,47),show_title)
 button(cinema,"cinema_pause","暂停 / 继续",Vector2(1096,28),Vector2(205,40),func():cinema_paused=not cinema_paused)
 button(cinema,"cinema_next","接着看 →" if kind=="opening" and page<2 else "看一遍怎么做 →" if kind=="opening" else "亲自查问，开始第一章 →" if kind=="demo" and not journey.get("history_replay",false) and not view.is_empty() else "回到御座 →" if kind=="demo" else "接过军令，去前线 →" if kind=="dispatch" else "走进这一章 →",Vector2(804,738),Vector2(574,55),advance_cinema,true)
 if kind=="opening" and page<2:button(cinema,"cinema_skip","已了解背景 · 看操作",Vector2(276,746),Vector2(380,40),func():show_cinema("demo",0))
 if not text.is_empty():film_voice.say("historian",text.replace("\n","，"))

func advance_cinema() -> void:
 if cinema_kind=="opening":
  if cinema_page<2:show_cinema("opening",cinema_page+1)
  else:show_cinema("demo",0)
 elif cinema_kind=="demo":
  if view.is_empty() or journey.get("history_replay",false):show_title()
  else:
   journey["intro_active"]=false;journey["onboarding_done"]=true;hide_cinema();save_journey();begin_chapter(0)
 elif cinema_kind=="briefing":
  var i:=cinema_next;hide_cinema();super.begin_chapter(i)
 elif cinema_kind=="dispatch":hide_cinema();open_live_field()

func hide_cinema() -> void:
 cinema_kind=""
 if is_instance_valid(movie):movie.stop()
 if is_instance_valid(film_voice):film_voice.stop()
 if is_instance_valid(cinema):cinema.hide()

func show_title() -> void:
 if is_instance_valid(audience):audience.hide()
 if is_instance_valid(cinema):hide_cinema()
 super.show_title()
 if is_instance_valid(cinema):rebuild_title()

func begin_chapter(index: int) -> void:
 cinema_next=index;show_cinema("briefing",0)

func render_map() -> void:
 super.render_map()
 if not is_instance_valid(map_caption):return
 var count: int=view["completed"].size()
 if count<7:map_caption.text=story["journey"][count]["why"]+"    国库%d石" % view["grain"]
 for n in map_options.get_children():
  if n is Button and str(n.get_meta("action_id","")).begins_with("chapter:"):
   var i:=int(str(n.get_meta("action_id","")).get_slice(":",1))
   if i==count:n.text="继续主线 · "+data["chapters"][i]["region"]

func show_report() -> void:
 if is_instance_valid(audience):audience.hide()
 stage_art.show()
 super.show_report()
 if view.get("history",[]).is_empty():return
 var operation: String=view["history"][-1]["operation"]
 var order: Dictionary=view.get("field_orders",{}).get(operation,{})
 if order.is_empty():return
 panel_at(report_card,Vector2(106,436),Vector2(1210,64),Color(.025,.05,.055,.99))
 text_at(report_card,"诏令耗粮%d石  ·  补救另耗%d石  ·  国库现余%d石" % [view["history"][-1]["cost"],order["expense"],view["grain"]],Vector2(110,443),Vector2(1210,48),24,TEXT)

func show_exploration(place: String="") -> void:
 super.show_exploration(place)
 if not is_instance_valid(play_layer) or mode!="explore" or not modal.is_empty():return
 var court: bool=place_id!="road"
 if court:
  stage_art.hide()
  ensure_audience();audience.address("meng" if place_id=="grain" else {"west":"zhao","steppe":"steppe","markets":"merchant","monsoon":"meng","europe":"roman","americas":"navigator","paradox":"terminal"}.get(core.chapter()["id"],"zhao"))
  for n in play_layer.get_children():
   if n is TextureRect:n.hide()
   if n is Line2D:n.hide()
   if n is Label and n.position.y>105 and n.position.y<632:n.hide()
  position_audience_interactions()
 else:
  stage_art.show()
  if is_instance_valid(audience):audience.hide()
 if is_instance_valid(coach):coach.queue_free()
 if is_instance_valid(coach_action):coach_action.queue_free()
 stage_kicker.hide();stage_title.hide()
 for n in play_layer.get_children():
  if court and n is Label and n.position.y==24:n.text=core.chapter()["time"]+" / 御前 · "+("蒙毅呈簿" if place_id=="grain" else core.chapter()["region"]+"奏对")
  if n is Label and n.text.replace("\u2060","")=="亲自看，亲自问，再让这道军令走通。":n.position.y=53;n.add_theme_font_size_override("font_size",22)
 var task:=guide_task()
 coach=text_at(play_layer,task["text"],Vector2(47,632),Vector2(945,53),20,GOLD)
 coach.add_theme_color_override("font_outline_color",Color.BLACK);coach.add_theme_constant_override("outline_size",5)
 coach_action=button(play_layer,"guide_action",task["button"],Vector2(1003,646),Vector2(387,50),guide_action,true)
 coach_action.add_theme_font_size_override("font_size",17)
 if is_instance_valid(scene_hint):scene_hint.hide()
 for c in controls:
  if is_instance_valid(c) and c.get_meta("action_id","")=="exp_decree" and play_layer.is_ancestor_of(c):c.text="展诏 · 点将与盖玺 →"

func position_audience_interactions() -> void:
 var points: Array=[]
 for location in chapter_play()["scenes"]:
  if location["id"]==place_id:points=location["points"]
 for i in range(points.size()):
  var p: Dictionary=points[i]
  var at:=Vector2(586+i*203,556)
  if core.chapter()["id"]=="west":at={"talk":Vector2(1340,547),"scan":Vector2(1133,218),"board":Vector2(785,557),"grain":Vector2(1340,547),"receipt":Vector2(785,557),"sacks":Vector2(1100,570)}.get(p["id"],at)
  for b in controls:
   if is_instance_valid(b) and play_layer.is_ancestor_of(b) and b.get_meta("action_id","")=="hotspot:"+p["id"]:b.position=at-Vector2(25,25)
  var label:=text_at(play_layer,p.get("short",p["label"].split(" · ")[0]),at+Vector2(-90,28),Vector2(180,28),17,GOLD)
  label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.add_theme_color_override("font_outline_color",Color.BLACK);label.add_theme_constant_override("outline_size",4)

func guide_task() -> Dictionary:
 var c:=core.chapter()
 for id in view.get("offered",[]):
  if id not in view["known"]:return {"kind":"proof","id":id,"text":"原件已呈上。先亲自读它，决定是否相信。","button":"阅读 · "+c["evidence"][id]["title"]}
 if not view["reversal"]:
  var all_known:=true
  for id in c["reversal_requires"]:
   if id not in view["known"]:all_known=false
  if all_known:return {"kind":"case","text":"两份材料与奏报对不上。把直接相关的原件摆在一起。","button":"把凭据摆到他面前 →"}
  for q in c["questions"]:
   if q["id"] not in view["asked"] and guide_question_ready(q):return {"kind":"question","id":q["id"],"text":"先问清楚，再读原件。"+story["journey"][int(view["chapter"])]["goal"],"button":("去粮帐问蒙毅 →" if place_id!="grain" else "问蒙毅 · 核对实收粮数 →") if c["id"]=="west" and q["id"]=="grain" else "向当事人追问 →"}
  if not view["scans"].has(c["id"]):return {"kind":"scan","text":"证词仍有缺口。用一次2076视界寻找可核对的线索。","button":"开启2076视界 →"}
 for q in c["questions"]:
  if q["id"] not in view["asked"] and guide_question_ready(q):return {"kind":"question","id":q["id"],"text":"事实已经反转。再追问，争取另一条可行的路。","button":"继续追问，找另一条路 →"}
 return {"kind":"decree","text":"凭据已经在案。决定怎样做，再亲自把军令带到前线。","button":"展诏 · 比较代价与人手 →"}

func guide_question_ready(question: Dictionary) -> bool:
 if question.get("after_reversal",false) and not view["reversal"]:return false
 for requirement in question.get("requires",[]):
  if requirement not in view["known"]:return false
 return true

func guide_action() -> void:
 var task:=guide_task()
 match task["kind"]:
  "proof":open_proof(task["id"])
  "question":
   for place in chapter_play()["scenes"]:
    for point in place["points"]:
     if point.get("question","")==task["id"]:show_exploration(place["id"]);break
   ask_at_scene(task["id"])
  "scan":scan_or_read()
  "case":open_deduction()
  "decree":open_decree()

func show_story_help() -> void:
 show_modal("story_help")
 panel_at(modal_panel,Vector2(74,114),Vector2(1292,600))
 text_at(modal_panel,"朕走到哪里了？",Vector2(113,149),Vector2(1160,60),36,GOLD)
 var text: String="你是统一六国后的秦始皇。2076提供未来视界，但终局会索取永久最高权限。\n\n主线：西域 → 草原 → 西亚北非 → 南亚大洋 → 欧罗巴 → 美洲 → 悖论核心。\n\n玩法：问人物、读原件、举证对质；比较诏令，选两队人手并长按盖玺；\n到前线亲自调度，等队伍抵达，读回书，再进下一章。"
 if not view.is_empty():text+="\n\n眼前的目标："+story["journey"][int(view["chapter"])]["goal"]
 text_at(modal_panel,text,Vector2(116,238),Vector2(1180,337),25)
 button(modal_panel,"help_demo","看一遍操作演示",Vector2(116,618),Vector2(540,55),func():close_modal();journey["history_replay"]=true;show_cinema("demo",0))
 button(modal_panel,"close_modal","回到刚才的现场 →",Vector2(687,618),Vector2(612,55),close_modal,true)

func review_decree() -> void:
 if modal=="hidden_decree":
  if not reviewed_hidden:reviewed_hidden=true;hidden_revision=int(view["revision"]);render_decree()
  return
 if decree_reviewed():return
 if not core.assess(draft_choice)["ok"]:return
 proposed_stance=draft_choice;close_modal();open_loadout()

func open_loadout() -> void:
 super.open_loadout()
 if chapter_play().get("kind","")=="circuit":return
 for n in play_layer.get_children():
  if n is Label and n.text.begins_with("这是行军推演"):n.text="点将不扣粮。长按御玺后正式征发；前线失败后的补给队另耗75石。"
  if n is Button and n.get_meta("action_id","")=="start_mission":n.text="带这两队，回御案盖玺 →"

func start_mission() -> void:
 if chapter_play().get("kind","")=="circuit":selected_kit=["guard","builders"]
 (core as LiveCampaignCore).next_crew=selected_kit.duplicate()
 mode="explore";play_layer.hide();super.open_decree();draft_choice=proposed_stance;render_decree()
 perform(core.propose(draft_choice,int(view["revision"])))

func begin_hold() -> void:
 if not decree_reviewed():return
 seal_holding=true;seal_age=0;hold_revision=int(view["revision"]);hold_id=str(view["draft"].get("id",""))

func on_change(value: Dictionary) -> void:
 if value.get("phase","")=="result" and core is LiveCampaignCore:
  var m: ExpeditionMission=(core as LiveCampaignCore).field_mission()
  if not m.state.is_empty() and (m.state["status"]!="won" or live_visual):
   view=value.duplicate(true);save_game();return
 super.on_change(value)

func render_stage() -> void:
 if core is LiveCampaignCore and (core as LiveCampaignCore).field_pending():
  if is_instance_valid(cinema) and cinema_kind!="dispatch":show_dispatch_once()
  return
 stage_kicker.show();stage_title.show();super.render_stage()

func show_dispatch_once() -> void:
 var op: String=view["history"][-1]["operation"]
 if journey.get("dispatch_seen","")!=op:
  journey["dispatch_seen"]=op;save_journey();show_cinema("dispatch",0)
 else:open_live_field()

func open_live_field() -> void:
 if is_instance_valid(audience):audience.hide()
 if is_instance_valid(movie):movie.stop()
 var m: ExpeditionMission=(core as LiveCampaignCore).field_mission()
 if m.state.is_empty():return
 mission=m;selected_kit=m.state["loadout"].duplicate();proposed_stance=m.state["stance"]
 selected_node=mission.neighbors(mission.state["node"])[0] if mission.state["status"]=="playing" else mission.state["node"]
 mode="mission";directing=false;stage_group.show();play_layer.show();conversation.hide();scene_controls.hide();report_card.hide()
 field_key="";draw_mission();save_journey()

func draw_mission() -> void:
 super.draw_mission()
 if not is_instance_valid(play_layer) or mission.state.is_empty():return
 var info: String="已盖玺 · 国库%d石 · 每道行军令耗1刻" % int(view["grain"])
 info+=" · 先点相邻地点，再选人下令" if int(mission.state["turn"])==0 else " · 右键转镜头 · 滚轮缩放"
 for n in play_layer.get_children():
  if n is Label and n.position==Vector2(45,28):n.text="军令正在执行 · "+core.chapter()["region"]
  if n is Label and n.text.begins_with("这仍是推演"):n.text="诏令已经生效。亲自复核每条执行通路，把具名复核与撤回落实到线路上。"
  if n is Label and n.position==Vector2(47,720):n.text=info

func pause_mission() -> void:
 show_modal("mission_pause")
 panel_at(modal_panel,Vector2(300,210),Vector2(840,420))
 text_at(modal_panel,"军令已生效，队伍停在刚才那一步。",Vector2(341,246),Vector2(756,80),30,GOLD)
 button(modal_panel,"close_modal","继续刚才的调度",Vector2(341,366),Vector2(756,60),close_modal,true)
 button(modal_panel,"mission_title","回御座 · 保留这道军令",Vector2(341,448),Vector2(756,60),func():close_modal();show_title())
 text_at(modal_panel,"离开会保存当前进度，已经发生的征发与损耗不会撤回。",Vector2(341,540),Vector2(756,57),20,JADE)

func mission_action(kind: String,target: String="") -> void:
 if explicit_pause() or not modal.is_empty():return
 var circuit: bool=mission.definition.get("kind","")=="circuit"
 if not circuit and (not is_instance_valid(field) or field.actors.moving()):return
 if kind=="prepare" and selected_unit!=required_unit(target):notify("先选对准备队，再让他们先行。");return
 var before: int=int(mission.state["turn"])
 live_visual=true
 var result: Dictionary=(core as LiveCampaignCore).field_act(kind,target,int(view["revision"]))
 if not result.get("ok",false):live_visual=false;notify(result.get("error","无法调度"));return
 var current: ExpeditionMission=(core as LiveCampaignCore).field_mission();mission=current
 if not circuit:
  field.apply(mission.state,kind,target,selected_unit);was_moving=field.actors.moving()
 draw_mission();save_journey()
 if circuit or not was_moving:live_visual=false

func show_arrival_result() -> void:
 if result_shown:return
 live_visual=false;result_shown=true;draw_mission_result()

func draw_mission_result() -> void:
 var won: bool=mission.state["status"]=="won"
 panel_at(play_layer,Vector2(150,250),Vector2(1140,380),Color(.02,.035,.04,.98))
 text_at(play_layer,"这道军令，真正抵达了。" if won else "前线失利。已经发生的代价不会撤回。",Vector2(188,284),Vector2(1060,64),33,GOLD)
 text_at(play_layer,mission.state["reason"],Vector2(190,373),Vector2(1056,99),24)
 if won:button(play_layer,"mission_accept","启封前线回书 →",Vector2(190,518),Vector2(1055,65),accept_plan,true)
 else:
  button(play_layer,"mission_retry","另征补给队 · 国库再耗75石",Vector2(190,518),Vector2(680,65),reinforce_field,true).disabled=int(view["grain"])<75
  button(play_layer,"mission_home","先回御座",Vector2(899,518),Vector2(345,65),show_title)

func reinforce_field() -> void:
 var result: Dictionary=(core as LiveCampaignCore).reinforce(selected_kit,int(view["revision"]))
 if result.get("ok",false):open_live_field()
 else:notify(result.get("error","补给无法征发。"))

func accept_plan() -> void:
 if mission.state.get("status","")!="won":return
 live_visual=false;mode="";play_layer.hide();journey["field_reported"]=view["history"][-1]["operation"];save_journey()
 sequence_key="";initiated="";event_kind="result";event_id="";scene_record={}
 super.on_change(core.snapshot())

func resume_game() -> void:
 super.resume_game()
 if view.is_empty():return
 if journey.get("intro_active",false):return
 if view.get("phase","")=="result" and core is LiveCampaignCore:
  var op: String=view["history"][-1]["operation"]
  if journey.get("field_reported","")!=op:show_dispatch_once()

func explicit_pause() -> bool:
 if not cinema_kind.is_empty():return cinema_paused
 return super.explicit_pause()
func score_has_speech() -> bool:
 return (is_instance_valid(film_voice) and film_voice.player.playing and not film_voice.player.stream_paused) or super.score_has_speech()

func score_context() -> String:
 if cinema_kind in ["opening","demo","briefing"]:return "chronicle"
 if cinema_kind=="dispatch" or mode=="mission":return "frontline"
 return super.score_context()

func _process(delta: float) -> void:
 super._process(delta)
 if is_instance_valid(audience):
  audience.motion=not preference_panel.reduced_motion
  audience.suspended=explicit_pause()
  if not stage_group.visible or mode in ["mission","loadout"] or not cinema_kind.is_empty():audience.hide()
 if is_instance_valid(cinema) and cinema.visible:
  cinema.show();play_layer.hide();conversation.hide()
  film_voice.player.stream_paused=cinema_paused or muted
  if is_instance_valid(movie):movie.is_paused=cinema_paused
  if is_instance_valid(future_sight):future_sight.paused=cinema_paused
  if not cinema_paused:cinema_age+=delta
  if cinema_kind=="opening" and cinema_age>17 and not film_voice.player.playing:advance_cinema()
 if view.get("phase","")=="result" and (core as LiveCampaignCore).field_pending() and cinema_kind.is_empty() and mode!="mission" and not title_group.visible and is_instance_valid(cinema):show_dispatch_once()

func _input(event: InputEvent) -> void:
 if not cinema_kind.is_empty() and event is InputEventKey and event.pressed and not event.echo:
  if event.keycode==KEY_ESCAPE:show_title();get_viewport().set_input_as_handled();return
  if event.keycode in [KEY_SPACE,KEY_ENTER]:advance_cinema();get_viewport().set_input_as_handled();return
 super._input(event)

func trace() -> void:
 super.trace()
 if not OS.has_feature("web") or not is_instance_valid(cinema):return
 var c: Dictionary={};collect_controls(cinema,c)
 JavaScriptBridge.eval("window.qinChronicle=%s" % JSON.stringify({"cinema":cinema_kind,"page":cinema_page,"paused":cinema_paused,"controls":c,"live":(core as LiveCampaignCore).field_pending() if not view.is_empty() else false,"guide":guide_task() if view.get("phase","")=="audience" else {},"field_orders":view.get("field_orders",{})}),true)
