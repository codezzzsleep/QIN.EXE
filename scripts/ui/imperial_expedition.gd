class_name ImperialExpedition
extends ImperialParticipation
## Observation, an authored history, and a playable command rehearsal share one run.
const EXP_SAVE := "user://expedition_campaign_v1.json"
const EXP_KEY := "qin.expedition.campaign.v1"
const JOURNEY_SAVE := "user://expedition_journey_v1.json"
const JOURNEY_KEY := "qin.expedition.journey.v1"
var play_data: Dictionary={}
var journey: Dictionary={}
var play_layer: Control
var prologue: ComicPrologue
var mission:=ExpeditionMission.new()
var mode:=""
var place_id:=""
var selected_node:="fork"
var selected_kit: Array=[]
var proposed_stance:="steady"
var proof_pair: Array=[]
var scene_back: TextureRect
var mission_draw: Control
var token_from:=Vector2.ZERO
var token_to:=Vector2.ZERO
var token_age:=1.0
var motion_age:=0.0
var prologue_replay:=false
var next_place_after_line:=""
const SCENE_OFFSET := Vector2(0,82)
var scene_hint: Label
var actor_material: ShaderMaterial
var scene_material: ShaderMaterial
var dialogue_material: ShaderMaterial
var convoy: Texture2D
var dragging_convoy:=false
var drag_position:=Vector2.ZERO

func _ready() -> void:
	play_data=JSON.parse_string(FileAccess.get_file_as_string("res://data/expedition_play.json"))
	journey=read_record(JOURNEY_SAVE,JOURNEY_KEY)
	super._ready()
	scene_record=read_record("user://expedition_stage_v1.json","qin.expedition.stage.v1")
	get_node("/root/GameConnection").configure_seven("expedition")
	soundtrack.settings_namespace="expedition";soundtrack.read_settings()
	preference_panel.storage_namespace="expedition";preference_panel.read();preference_panel.refresh()
	play_layer=group(canvas);play_layer.z_index=12;play_layer.hide()
	convoy=load("res://assets/expedition/convoy.svg")
	dialogue_material=ShaderMaterial.new();dialogue_material.shader=load("res://shaders/expedition_living_scene.gdshader")
	stage_art.material=dialogue_material
	prologue=ComicPrologue.new();prologue.z_index=20;canvas.add_child(prologue);prologue.hide()
	prologue.completed.connect(finish_prologue)
	prologue.return_requested.connect(show_title)
	prologue.panel_changed.connect(func(index: int):
		if prologue_replay:return
		journey["intro_page"]=index;save_journey())
	prologue.sound_toggled.connect(func():toggle_sound();prologue.set_muted(muted))
	prologue.panels=prologue.panels.duplicate(true)
	prologue.panels[0]["image"]=art_path("unified_qin")
	prologue.panels[-1]["kicker"]="从六国归一，到始皇三十八年 · 第一份西征奏报"
	button(title_group,"replay_history","先看前情 · 六国归一",Vector2(935,614),Vector2(415,47),func():begin_prologue(true))
	for child in title_group.get_children():
		if child is Label and child.text=="朕的话，天下的回声":child.text="天下已一统，你会怎样守住它？"
		if child is Label and child.text.begins_with("粮车停"):
			child.text="六国虽定，天下未安。\n走入粮帐，亲手查证；调配人手，把军令走通。\n路会走错，人会被说服，历史等你亲自改变。"

func art_path(id: String) -> String:
	var path: String="res://assets/expedition/"+id+".jpg"
	if ResourceLoader.exists(path):return path
	var fallbacks: Dictionary={"unified_qin":"res://assets/prologue/unification.jpg","yumen_command":"res://assets/participation/zhao_boast.jpg","yumen_granary":"res://assets/participation/meng_presents.jpg","yumen_bridge":"res://assets/landmarks/west.jpg","steppe_watch":"res://assets/seven/steppe.jpg","market_port":"res://assets/seven/markets.jpg","monsoon_water":"res://assets/seven/monsoon.jpg","roman_archive":"res://assets/seven/europe.jpg","ocean_landfall":"res://assets/seven/americas.jpg","core_court":"res://assets/seven/paradox.jpg"}
	return fallbacks.get(id,"res://assets/presence/presence.jpg")

func chapter_play() -> Dictionary:
	return play_data["chapters"][core.chapter()["id"]]

func save_journey() -> void:
	if not view.is_empty():journey["run"]=view["run"]
	journey["mode"]=mode;journey["place"]=place_id
	if not mission.state.is_empty():journey["mission"]=mission.export_save()
	write_record(JOURNEY_SAVE,JOURNEY_KEY,journey)

func read_save() -> void:
	saved=read_record(EXP_SAVE,EXP_KEY)

func save_game() -> void:
	saved=core.export_save();write_record(EXP_SAVE,EXP_KEY,saved)

func write_direction() -> void:
	scene_record={"key":sequence_key,"kind":event_kind,"id":event_id,"index":sequence_index}
	write_record("user://expedition_stage_v1.json","qin.expedition.stage.v1",scene_record)

func new_game() -> void:
	journey={"intro_active":true,"intro_page":0,"plans":{},"attempts":{},"notes":[]}
	mode="";place_id="";mission=ExpeditionMission.new()
	if is_instance_valid(play_layer):play_layer.hide()
	super.new_game();save_journey();begin_prologue(false)

func begin_prologue(replay: bool=false) -> void:
	prologue_replay=replay
	voice.stop();room.stop();play_layer.hide()
	for node in [title_group,map_group,stage_group,ending_group]:node.hide()
	prologue.show();prologue.set_muted(muted)
	prologue.open(0 if replay else int(journey.get("intro_page",0)),replay)

func finish_prologue() -> void:
	prologue.hide();prologue.narration.stop()
	if prologue_replay:show_title();return
	journey["intro_active"]=false;mode="";save_journey();render()

func resume_game() -> void:
	if saved.is_empty():new_game();return
	var recovered: Dictionary=read_record(JOURNEY_SAVE,JOURNEY_KEY)
	journey=recovered.duplicate(true)
	soundtrack.unlock();line_signature=""
	if not core.restore(data,saved):
		notify("这份进度未通过核对，原记录仍保留。可回御座开始新的远征。")
		return
	journey=recovered
	if journey.get("run","")!=view.get("run",""):
		journey={"run":view["run"],"intro_active":false,"plans":{},"attempts":{},"notes":[]}
	if journey.get("intro_active",false):begin_prologue(false);return
	if view.get("phase","")=="audience" and journey.get("mode","")=="mission":
		if mission.restore(chapter_play(),journey.get("mission",{})):
			proposed_stance=mission.state["stance"];selected_kit=mission.state["loadout"].duplicate();mode="mission";draw_mission();save_journey();return
	if view.get("phase","")=="audience" and not directing:show_exploration(str(journey.get("place","")))

func show_title() -> void:
	dragging_convoy=false
	if is_instance_valid(play_layer):play_layer.hide()
	if is_instance_valid(prologue):prologue.hide();prologue.narration.stop()
	super.show_title()

func on_change(value: Dictionary) -> void:
	if is_instance_valid(play_layer):play_layer.hide()
	super.on_change(value)
	if value["phase"]!="audience":mode=""

func show_idle() -> void:
	super.show_idle()
	if view.get("phase","")=="audience" and is_instance_valid(play_layer):show_exploration(place_id)

func present_beat() -> void:
	if is_instance_valid(play_layer):play_layer.hide()
	mode="dialogue"
	super.present_beat()

func render_map() -> void:
	if is_instance_valid(play_layer):play_layer.hide()
	super.render_map()
	if not is_instance_valid(play_layer):return
	var plans: Dictionary=journey.get("plans",{})
	text_at(map_options,"亲征记录 · %d道军令已亲自走通" % plans.size(),Vector2(63,674),Vector2(970,34),19,JADE)

func show_exploration(place: String="") -> void:
	if directing or view.get("phase","")!="audience":return
	if not modal.is_empty():play_layer.hide();return
	mode="explore"
	var places: Array=chapter_play()["scenes"]
	var location: Dictionary=places[0]
	for item in places:
		if item["id"]==place:location=item
	place_id=location["id"]
	clear(play_layer)
	scene_back=image_at(play_layer,art_path(location["art"]),SCENE_OFFSET,BASE)
	scene_material=ShaderMaterial.new();scene_material.shader=load("res://shaders/expedition_living_scene.gdshader")
	scene_back.material=scene_material
	if core.chapter()["id"]=="west" and place_id=="command":
		var actor_image:=image_at(play_layer,"res://assets/participation/zhao_boast.jpg",Vector2(92,126),Vector2(480,530))
		actor_image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		actor_material=ShaderMaterial.new();actor_material.shader=load("res://shaders/expedition_portrait.gdshader")
		actor_image.material=actor_material
	panel_at(play_layer,Vector2.ZERO,Vector2(1440,93),Color(0.025,0.04,0.045,0.9))
	text_at(play_layer,core.chapter()["time"]+"  /  "+location["name"],Vector2(46,24),Vector2(880,33),18,JADE)
	text_at(play_layer,"亲自看，亲自问，再让这道军令走通。",Vector2(46,62),Vector2(990,36),25,GOLD)
	build_header(play_layer)
	var marker_index:=0
	for point in location["points"]:
		marker_index+=1
		var p: Dictionary=point.duplicate(true)
		var target: Vector2=Vector2(float(p["x"])*1440,float(p["y"])*810)+SCENE_OFFSET
		var offset: Array=p.get("offset",[0,0])
		var center: Vector2=target+Vector2(float(offset[0]),float(offset[1]))
		if center!=target:
			var leader:=Line2D.new();leader.points=PackedVector2Array([target,center]);leader.width=1.5;leader.default_color=Color(.86,.72,.48,.65);play_layer.add_child(leader)
		var marker:=button(play_layer,"hotspot:"+p["id"],str(marker_index),center-Vector2(25,25),Vector2(50,50),func():interact(p))
		marker.tooltip_text=p["label"]
		if p.has("short"):
			var short_label:=text_at(play_layer,p["short"],center+Vector2(-55,27),Vector2(110,28),17,GOLD)
			short_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			short_label.add_theme_color_override("font_outline_color",Color.BLACK);short_label.add_theme_constant_override("outline_size",3)
		for state_name in ["normal","hover","pressed","focus"]:
			var style:=StyleBoxFlat.new();style.bg_color=Color(.025,.055,.06,.82);style.border_color=GOLD
			style.set_border_width_all(2);style.set_corner_radius_all(25);marker.add_theme_stylebox_override(state_name,style)
		marker.mouse_entered.connect(func():if is_instance_valid(scene_hint):scene_hint.text=p["label"])
		marker.focus_entered.connect(func():if is_instance_valid(scene_hint):scene_hint.text=p["label"])
	panel_at(play_layer,Vector2(25,711),Vector2(1390,80),Color(0.025,0.04,0.045,0.97))
	scene_hint=text_at(play_layer,"点场景里的圆点，与人物交谈、查看原件或观察细节。",Vector2(47,667),Vector2(1320,34),19,GOLD)
	scene_hint.add_theme_color_override("font_outline_color",Color.BLACK);scene_hint.add_theme_constant_override("outline_size",4)
	var x:=47.0
	for item in places:
		var key: String=item["id"]
		button(play_layer,"place:"+key,item["name"],Vector2(x,729),Vector2(210,45),func():show_exploration(key),key==place_id)
		x+=222
	button(play_layer,"exp_actions","御前行动  ···",Vector2(763,729),Vector2(226,45),open_actions)
	button(play_layer,"exp_decree","展诏 · 亲自推演 →",Vector2(1003,726),Vector2(387,51),open_decree,true)
	play_layer.show();actions.hide();toolrow.hide();objective.hide();trail.hide();prompt.hide()
	dialogue_scroll.hide();actor_label.hide()
	save_journey()

func open_actions() -> void:
	show_modal("field_actions")
	panel_at(modal_panel,Vector2(300,120),Vector2(840,590))
	text_at(modal_panel,"下一步，由朕亲自来。",Vector2(341,157),Vector2(756,65),33,GOLD)
	button(modal_panel,"exp_questions","与眼前的人交谈",Vector2(341,249),Vector2(756,64),open_questions)
	button(modal_panel,"exp_case","案卷 · 把相关凭据摆到一起",Vector2(341,332),Vector2(756,64),open_deduction)
	button(modal_panel,"exp_words","亲自开口 · 问自己的话",Vector2(341,415),Vector2(756,64),open_words)
	button(modal_panel,"exp_scan","查2076视界" if not view["scans"].has(core.chapter()["id"]) else "查看扫描原件",Vector2(341,498),Vector2(756,64),scan_or_read)
	button(modal_panel,"close_modal","回到现场",Vector2(341,617),Vector2(756,51),close_modal,true)

func interact(point: Dictionary) -> void:
	if paused:return
	var kind: String=point["kind"]
	if kind=="questions":open_questions()
	elif kind=="scan":scan_or_read()
	elif kind=="deduction":open_deduction()
	elif kind=="observe":
		show_modal("observation")
		image_at(modal_panel,art_path(chapter_play()["scenes"][0]["art"]),Vector2(40,100),Vector2(640,570))
		panel_at(modal_panel,Vector2(710,160),Vector2(660,500))
		text_at(modal_panel,point["label"],Vector2(755,211),Vector2(570,70),31,GOLD)
		text_at(modal_panel,point["text"],Vector2(755,320),Vector2(570,230),27)
		button(modal_panel,"close_modal","记下，再亲自核对",Vector2(755,570),Vector2(570,60),close_modal,true)
	elif kind=="evidence":read_available(point["proof"])
	elif kind=="question" or kind=="question_proof":
		if kind=="question_proof" and point["proof"] in view["offered"]:read_available(point["proof"]);return
		ask_at_scene(point["question"])

func ask_at_scene(id: String) -> void:
	close_modal()
	initiated="question:"+id
	var result:=core.ask(id,int(view["revision"]))
	if not result.get("ok",false):
		initiated="";notify(result.get("error","先核对眼前的凭据。"))

func read_available(id: String) -> void:
	if id not in view["offered"]:notify("这份原件还没呈上。先向持有人问清来处。");return
	open_proof(id)

func scan_or_read() -> void:
	if view["scans"].has(core.chapter()["id"]):read_available("scan");return
	close_modal();initiated="scan";perform(core.scan(int(view["revision"])))

func open_questions() -> void:
	show_modal("questions")
	panel_at(modal_panel,Vector2(70,100),Vector2(1300,646))
	text_at(modal_panel,"先问哪一处？",Vector2(110,137),Vector2(1210,61),34,GOLD)
	var i:=0
	for question in core.chapter()["questions"]:
		var q: Dictionary=question
		var available: bool=not q.get("after_reversal",false) or view["reversal"]
		for requirement in q.get("requires",[]):
			if requirement not in view["known"]:available=false
		var b:=button(modal_panel,"question:"+q["id"],("已问 · " if q["id"] in view["asked"] else "")+q["label"],Vector2(110,235+i*104),Vector2(1210,87),func():ask_at_scene(q["id"]),available)
		b.disabled=not available;i+=1
	button(modal_panel,"questions_evidence","展开已经呈上的原件",Vector2(110,574),Vector2(590,57),open_presented_evidence)
	button(modal_panel,"close_modal","回现场看看",Vector2(720,574),Vector2(600,57),close_modal)
	text_at(modal_panel,"你问过的话不会自动变成证据；原件仍要亲自读。",Vector2(110,659),Vector2(1210,43),20,JADE)

func open_presented_evidence() -> void:
	show_modal("presented")
	panel_at(modal_panel,Vector2(170,110),Vector2(1100,610))
	text_at(modal_panel,"亲手查阅原件",Vector2(214,144),Vector2(1000,60),33,GOLD)
	var i:=0
	for key in view["offered"]:
		var id: String=key
		button(modal_panel,"proof:"+id,("已读 · " if id in view["known"] else "未读 · ")+core.chapter()["evidence"][id]["title"],Vector2(214,236+i*80),Vector2(1000,60),func():open_proof(id),id not in view["known"])
		i+=1
	button(modal_panel,"close_modal","回现场",Vector2(214,645),Vector2(1000,48),close_modal)

func open_deduction() -> void:
	proof_pair=[];draw_deduction()

func draw_deduction() -> void:
	show_modal("deduction")
	panel_at(modal_panel,Vector2(60,80),Vector2(1320,674))
	text_at(modal_panel,"别急着定罪。哪两份原件，让这句话站不住？",Vector2(103,113),Vector2(1230,60),30,GOLD)
	text_at(modal_panel,"他的原话 · "+str(chapter_play()["claim"]),Vector2(103,194),Vector2(1230,100),24)
	var i:=0
	for key in core.chapter()["evidence"]:
		var id: String=key
		var known: bool=id in view["known"]
		var title: String=core.chapter()["evidence"][id]["title"] if known else "尚未亲自读过 · 先去找原件"
		var b:=button(modal_panel,"link:"+id,("● " if id in proof_pair else "○ ")+title,Vector2(105+(i%2)*622,327+(i/2)*96),Vector2(600,75),func():select_proof(id),id in proof_pair)
		b.disabled=not known;i+=1
	button(modal_panel,"present_pair","把这两份凭据摆到他面前 →",Vector2(105,563),Vector2(1222,65),submit_pair,proof_pair.size()==2)
	button(modal_panel,"close_modal","再去看看其他地方",Vector2(105,659),Vector2(600,48),close_modal)
	text_at(modal_panel,"只知道不够，还要判断它能证明什么。",Vector2(740,667),Vector2(590,44),19,JADE)

func select_proof(id: String) -> void:
	if id in proof_pair:proof_pair.erase(id)
	elif proof_pair.size()<2:proof_pair.append(id)
	draw_deduction()

func submit_pair() -> void:
	var required: Array=core.chapter()["reversal_requires"]
	if view["reversal"]:notify("这次对质已经发生；原件和问法都在史册里。");return
	var correct: bool=proof_pair.size()==required.size()
	for id in required:
		if id not in proof_pair:correct=false
	if not correct:
		notify("这两份材料还接不成矛盾。对照他声称的事实，再找直接相关的原件。");return
	close_modal();open_confrontation()

func open_decree() -> void:
	close_modal();super.open_decree()

func show_modal(kind: String) -> void:
	# CanvasItem.z_index controls painting, not Control mouse dispatch order.
	dragging_convoy=false
	if is_instance_valid(play_layer):play_layer.hide()
	super.show_modal(kind)

func close_modal() -> void:
	super.close_modal()
	if not is_instance_valid(play_layer) or directing or view.get("phase","")!="audience":return
	if mode=="explore":show_exploration(place_id)
	elif mode in ["mission","loadout"]:play_layer.show()

func open_music() -> void:
	if is_instance_valid(play_layer):play_layer.hide()
	super.open_music()

func review_decree() -> void:
	if modal=="hidden_decree":super.review_decree();return
	if not core.assess(draft_choice)["ok"]:return
	proposed_stance=draft_choice
	if plan_valid(proposed_stance):super.review_decree();return
	close_modal();open_loadout()

func plan_valid(stance: String) -> bool:
	var key: String=core.chapter()["id"]+":"+stance
	var record: Dictionary=journey.get("plans",{}).get(key,{})
	var verified:=ExpeditionMission.new()
	return record.get("run","")==view["run"] and verified.restore(chapter_play(),record.get("replay",{})) and verified.state["status"]=="won"

func begin_hold() -> void:
	if modal=="decree" and not plan_valid(draft_choice):notify("这条军令尚未走通。先检视，再亲自安排一次。");return
	super.begin_hold()

func open_loadout() -> void:
	if chapter_play().get("kind","")=="circuit":
		selected_kit=["guard","builders"];start_mission();return
	mode="loadout";clear(play_layer)
	image_at(play_layer,art_path(chapter_play()["art"]),Vector2.ZERO,BASE).modulate=Color(0.3,0.3,0.3)
	text_at(play_layer,"点将配装 · 只能带两队",Vector2(73,63),Vector2(1250,70),41,GOLD)
	text_at(play_layer,"先看路线风险，再决定谁同行。每支队伍可准备两次；现场能用等待避开巡哨。",Vector2(76,154),Vector2(1270,70),24)
	text_at(play_layer,"所选军令 · "+str(core.choice(proposed_stance)["label"]),Vector2(76,239),Vector2(1270,60),27,JADE)
	var i:=0
	for key in play_data["kit"]:
		var id: String=key
		var item: Dictionary=play_data["kit"][id]
		button(play_layer,"kit:"+id,("● " if id in selected_kit else "○ ")+item["name"]+"\n"+item["detail"],Vector2(76+(i%2)*649,338+(i/2)*125),Vector2(624,103),func():toggle_kit(id),id in selected_kit)
		i+=1
	button(play_layer,"start_mission","带这两队，亲自走一遍 →",Vector2(736,669),Vector2(638,68),start_mission,selected_kit.size()==2).disabled=selected_kit.size()!=2
	button(play_layer,"back_explore","回现场换个想法",Vector2(76,669),Vector2(627,68),func():show_exploration(place_id))
	text_at(play_layer,"这是行军推演，失败可重来，不扣国库。真正执行仍须你检视、盖玺。",Vector2(77,758),Vector2(1270,33),18,MUTED)
	play_layer.show();save_journey()

func toggle_kit(id: String) -> void:
	if id in selected_kit:selected_kit.erase(id)
	elif selected_kit.size()<2:selected_kit.append(id)
	else:notify("只能带两队。先撤下一队，再换人。")
	open_loadout()

func start_mission() -> void:
	if not mission.start(chapter_play(),proposed_stance,selected_kit):return
	var key: String=core.chapter()["id"]+":"+proposed_stance
	journey.get_or_add("attempts",{})[key]=int(journey.get("attempts",{}).get(key,0))+1
	mode="mission";selected_node="fork";token_from=map_point("start");token_to=token_from;token_age=1
	draw_mission();save_journey()

func map_point(id: String) -> Vector2:
	var p: Array=mission.node(id).get("pos",[0,0])
	return Vector2(45+float(p[0])*1000,170+float(p[1])*480)

func draw_mission() -> void:
	if mission.definition.get("kind","")=="circuit":draw_circuit();return
	mode="mission";clear(play_layer)
	image_at(play_layer,art_path(chapter_play()["art"]),Vector2.ZERO,BASE).modulate=Color(0.24,0.28,0.28)
	panel_at(play_layer,Vector2(29,145),Vector2(1048,560),Color(0.03,0.06,0.064,0.87))
	panel_at(play_layer,Vector2(1097,145),Vector2(316,620),Color(0.03,0.05,0.054,0.98))
	text_at(play_layer,"拖粮车到相邻地点行军 · 点地点看风险 · 红圈表示下一刻巡哨",Vector2(49,161),Vector2(1000,37),18,JADE)
	text_at(play_layer,"亲征 · "+core.chapter()["region"],Vector2(45,28),Vector2(1000,53),34,GOLD)
	text_at(play_layer,"第%d / %d刻    行粮 %d格    补给 %d份    队伍 %d" % [mission.state["turn"],mission.state["deadline"],mission.state["reserve"],mission.state["cargo"],mission.state["people"]],Vector2(47,94),Vector2(1320,42),22)
	button(play_layer,"mission_home","暂停 / 离开",Vector2(1140,29),Vector2(255,45),pause_mission)
	mission_draw=group(play_layer);mission_draw.draw.connect(draw_paths)
	for item in mission.definition["nodes"]:
		var id: String=item["id"]
		var p:=map_point(id)
		var entry:=button(play_layer,"node:"+id,item["name"],p-Vector2(71,27),Vector2(142,55),func():selected_node=id;draw_mission(),id==selected_node)
		entry.add_theme_font_size_override("font_size",18)
		if id==mission.state["node"]:text_at(play_layer,"▲ 你的队伍",p+Vector2(-62,33),Vector2(180,29),16,JADE)
	var detail: Dictionary=mission.node(selected_node)
	text_at(play_layer,detail.get("name","先点一处地点"),Vector2(1120,169),Vector2(270,53),29,GOLD)
	narrow_note(detail.get("detail",""),Vector2(1120,236),Vector2(270,174),21)
	var adjacent: bool=selected_node in mission.neighbors(mission.state["node"])
	button(play_layer,"move","行军到这里 · 耗1刻",Vector2(1120,424),Vector2(270,59),func():mission_action("move",selected_node),true).disabled=not adjacent or mission.state["status"]!="playing"
	button(play_layer,"prepare","先派准备队 · 耗1刻",Vector2(1120,495),Vector2(270,59),func():mission_action("prepare",selected_node)).disabled=not adjacent or mission.state["status"]!="playing"
	button(play_layer,"wait","原地等一刻 · 错开巡哨",Vector2(1120,566),Vector2(270,52),func():mission_action("wait")).disabled=mission.state["status"]!="playing"
	var local: String=mission.node(mission.state["node"]).get("terrain","")
	if local=="market":button(play_layer,"trade","订互保约 · 换补给",Vector2(1120,631),Vector2(270,53),func():mission_action("trade")).disabled=mission.state["node"] in mission.state["traded"] or mission.state["status"]!="playing"
	elif local=="water":button(play_layer,"rest","整队换水 · 补行粮",Vector2(1120,631),Vector2(270,53),func():mission_action("rest")).disabled=int(mission.state["reserve"])>8 or mission.state["status"]!="playing"
	text_at(play_layer,"随行 · "+" / ".join(selected_kit.map(func(id):return mission.kit_name(id)+"%d" % int(mission.state["tools"].get(id,0)))),Vector2(46,715),Vector2(1020,33),18,JADE)
	var limits: Dictionary=mission.definition["stances"][proposed_stance]
	text_at(play_layer,"补给≥%d · 队伍≥%d · 必经 %s%s" % [limits["cargo"],limits["people"],mission.node(limits["via"])["name"]," · 须订互保约" if proposed_stance=="gold" else ""],Vector2(46,754),Vector2(1040,38),19,GOLD)
	var log: Array=mission.state["log"]
	text_at(play_layer,str(log[-1]),Vector2(50,651),Vector2(1000,50),18)
	play_layer.show()
	if mission.state["status"]!="playing":draw_mission_result()

func mission_action(kind: String,target: String="") -> void:
	if paused:return
	var old: String=mission.state["node"]
	if not mission.act(kind,target):notify("这里没有合适的准备队，或这一步已完成。可以点别的地点查看路况。");return
	play_cue(kind in ["move","submit"])
	token_from=map_point(old);token_to=map_point(mission.state["node"]);token_age=0
	draw_mission();save_journey()

func draw_paths() -> void:
	if not is_instance_valid(mission_draw) or mission.state.is_empty():return
	var circuit: bool=mission.definition.get("kind","")=="circuit"
	for i in range(mission.definition["edges"].size()):
		var edge: Array=mission.definition["edges"][i]
		var a:=map_point(edge[0]);var b:=map_point(edge[1])
		var color: Color=GOLD if circuit and i in mission.state["links"] else Color(0.42,0.48,0.43,0.7)
		mission_draw.draw_line(a,b,color,4 if circuit else 3,true)
		if circuit:
			var along: Vector2=(b-a).normalized();var center: Vector2=a.lerp(b,.77)
			mission_draw.draw_colored_polygon(PackedVector2Array([center+along*8,center-along*7+along.orthogonal()*7,center-along*7-along.orthogonal()*7]),color)
	if circuit:return
	var path: Array=mission.state["trail"]
	for i in range(1,path.size()):mission_draw.draw_line(map_point(path[i-1]),map_point(path[i]),JADE*Color(1,1,1,0.65),6,true)
	var point:=token_from.lerp(token_to,smoothstep(0,1,minf(token_age*1.5,1)))
	if token_to==Vector2.ZERO:point=map_point(mission.state["node"])
	if dragging_convoy:point=drag_position-Vector2(0,55)
	if is_instance_valid(convoy):mission_draw.draw_texture_rect(convoy,Rect2(point+Vector2(-43,28+sin(motion_age*7)*minf(1.0-token_age,1.0)),Vector2(86,57)),false)
	mission_draw.draw_circle(point+Vector2(0,39),8,JADE)
	mission_draw.draw_line(point+Vector2(0,20),point+Vector2(0,1),GOLD,3)
	mission_draw.draw_colored_polygon(PackedVector2Array([point+Vector2(1,1),point+Vector2(22,6+sin(motion_age*3)*2),point+Vector2(1,14)]),GOLD)
	for item in mission.definition["nodes"]:
		if mission.danger(item["id"],int(mission.state["turn"])+1):mission_draw.draw_arc(map_point(item["id"]),42,0,TAU,32,Color(0.9,0.3,0.17,0.5+sin(motion_age*3)*0.2),3,true)

func narrow_note(text: String,pos: Vector2,dimensions: Vector2,font_size: int) -> Label:
	var container:=Control.new();container.position=pos;container.size=dimensions;container.clip_contents=true
	container.mouse_filter=Control.MOUSE_FILTER_IGNORE;play_layer.add_child(container)
	var label:=text_at(container,text,Vector2.ZERO,dimensions,font_size)
	label.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
	label.clip_text=true
	# text_at assigned size before text shaping; shrink the earlier minimum width.
	label.size=dimensions
	return label

func draw_circuit() -> void:
	mode="mission";clear(play_layer)
	image_at(play_layer,art_path("core_court"),Vector2.ZERO,BASE).modulate=Color(.24,.29,.3)
	panel_at(play_layer,Vector2(29,145),Vector2(1048,560),Color(.025,.045,.06,.94))
	panel_at(play_layer,Vector2(1097,145),Vector2(316,620),Color(.025,.045,.05,.98))
	text_at(play_layer,"最后的军令 · 权限真的归谁？",Vector2(45,28),Vector2(1050,53),34,GOLD)
	text_at(play_layer,"点线路上的数字接通 / 断开 · 箭头决定流向 · 任何一条旁路都会影响结果",Vector2(47,94),Vector2(1310,42),21)
	button(play_layer,"mission_home","暂停 / 离开",Vector2(1140,29),Vector2(255,45),pause_mission)
	mission_draw=group(play_layer);mission_draw.draw.connect(draw_paths)
	for item in mission.definition["nodes"]:
		var id: String=item["id"]
		button(play_layer,"node:"+id,item["name"],map_point(id)-Vector2(70,25),Vector2(140,50),func():selected_node=id;draw_circuit(),id==selected_node)
	for i in range(mission.definition["edges"].size()):
		var index:=i
		var edge: Array=mission.definition["edges"][i]
		var midpoint: Vector2=map_point(edge[0]).lerp(map_point(edge[1]),.5)
		var b:=button(play_layer,"edge:%d" % index,str(index+1),midpoint-Vector2(19,18),Vector2(38,36),func():mission_action("toggle",str(index)),index in mission.state["links"])
		b.add_theme_font_size_override("font_size",16);b.disabled=mission.state["status"]!="playing"
	var duty: String="让每条抵达执行席的通路都经过【具名复核】与【撤回权限】。隔离【永久最高权】。"
	if proposed_stance=="delegate":duty="你选了终端永久接管：接通【永久最高权】与【执行席】，并使【具名复核】离线。先看清代价，再亲自盖玺。"
	elif proposed_stance=="gold":duty+="还须接通独立的【原件存档】。"
	text_at(play_layer,"你选定的安排",Vector2(1120,169),Vector2(270,53),28,GOLD)
	narrow_note(duty,Vector2(1120,238),Vector2(270,277),22)
	button(play_layer,"circuit_check","按实际通路复核 →",Vector2(1120,552),Vector2(270,72),func():mission_action("submit"),true).disabled=mission.state["status"]!="playing"
	var detail: Dictionary=mission.node(selected_node)
	text_at(play_layer,detail.get("detail","每条线都要由你决定是否接通。"),Vector2(49,660),Vector2(1000,86),20,JADE)
	text_at(play_layer,"这仍是推演：改接线路不会自行把正式权限交给终端。",Vector2(49,755),Vector2(1010,35),18,MUTED)
	play_layer.show()
	if mission.state["status"]!="playing":draw_mission_result()

func draw_mission_result() -> void:
	var success: bool=mission.state["status"]=="won"
	panel_at(play_layer,Vector2(170,256),Vector2(1100,340),Color(0.02,0.035,0.04,0.98))
	text_at(play_layer,"这道军令，走通了。" if success else "这支队伍，没能完成你的军令。",Vector2(214,283),Vector2(1000,70),34,GOLD)
	text_at(play_layer,mission.state["reason"],Vector2(214,375),Vector2(1000,101),25)
	button(play_layer,"mission_retry","重排人手，再走一条路",Vector2(214,500),Vector2(485,62),open_loadout)
	button(play_layer,"mission_accept","把走通的安排写进军令 →" if success else "先回现场查明原因",Vector2(724,500),Vector2(500,62),accept_plan if success else func():show_exploration(place_id),success)

func accept_plan() -> void:
	if mission.state.get("status","")!="won":return
	var key: String=core.chapter()["id"]+":"+proposed_stance
	journey.get_or_add("plans",{})[key]={"run":view["run"],"replay":mission.export_save(),"summary":mission.state["reason"]}
	mode="explore";play_layer.hide();save_journey()
	super.open_decree();draft_choice=proposed_stance;render_decree();super.review_decree()

func pause_mission() -> void:
	show_modal("mission_pause")
	panel_at(modal_panel,Vector2(300,210),Vector2(840,420))
	text_at(modal_panel,"所有人，都停在你刚才那一步。",Vector2(341,248),Vector2(756,85),32,GOLD)
	button(modal_panel,"close_modal","继续刚才的安排",Vector2(341,366),Vector2(756,60),close_modal,true)
	button(modal_panel,"mission_leave","先回现场 · 保留推演",Vector2(341,448),Vector2(756,60),func():close_modal();show_exploration(place_id))
	button(modal_panel,"mission_title","回御座 · 下次继续",Vector2(341,530),Vector2(756,51),func():close_modal();show_title())

func _process(delta: float) -> void:
	pause_buttons=pause_buttons.filter(func(value):return is_instance_valid(value))
	super._process(delta)
	if not is_instance_valid(play_layer):return
	if not paused and modal.is_empty():motion_age+=delta;token_age+=delta
	if is_instance_valid(scene_material):
		scene_material.set_shader_parameter("scene_time",motion_age)
		scene_material.set_shader_parameter("movement",0.0 if preference_panel.reduced_motion else 1.0)
	if is_instance_valid(actor_material):actor_material.set_shader_parameter("scene_time",motion_age)
	if is_instance_valid(dialogue_material):
		dialogue_material.set_shader_parameter("scene_time",motion_age)
		dialogue_material.set_shader_parameter("movement",0.0 if preference_panel.reduced_motion else 1.0)
	if mode=="explore" and play_layer.visible and is_instance_valid(scene_back):
		var zoom:=1.0 if preference_panel.reduced_motion else 1.018
		scene_back.scale=Vector2.ONE*zoom
		var mouse:=canvas.get_local_mouse_position()/BASE-Vector2(0.5,0.5)
		scene_back.position=SCENE_OFFSET-BASE*(zoom-1)*0.5+(Vector2.ZERO if preference_panel.reduced_motion else -mouse*7+Vector2(0,sin(motion_age*0.6)*1.2))
	if mode=="mission" and play_layer.visible and is_instance_valid(mission_draw):mission_draw.queue_redraw()
	if play_layer.visible and mode in ["explore","mission","loadout"]:
		actions.hide();toolrow.hide();dialogue_scroll.hide();actor_label.hide()

func _input(event: InputEvent) -> void:
	if is_instance_valid(prologue) and prologue.visible:return
	if mode=="mission" and mission.definition.get("kind","")!="circuit" and mission.state.get("status","")=="playing" and not paused and modal.is_empty():
		if event is InputEventMouseMotion and dragging_convoy:
			drag_position=canvas.get_global_transform_with_canvas().affine_inverse()*event.position
			get_viewport().set_input_as_handled();return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			var point: Vector2=canvas.get_global_transform_with_canvas().affine_inverse()*event.position
			if event.pressed and point.distance_to(map_point(mission.state["node"])+Vector2(0,55))<53:
				dragging_convoy=true;drag_position=point
				get_viewport().set_input_as_handled();return
			if not event.pressed and dragging_convoy:
				dragging_convoy=false
				for id in mission.neighbors(mission.state["node"]):
					if point.distance_to(map_point(id))<80:selected_node=id;mission_action("move",id);break
				get_viewport().set_input_as_handled();return
	if event is InputEventKey and event.pressed and not event.echo and mode=="loadout" and event.keycode==KEY_ESCAPE:
		show_exploration(place_id);get_viewport().set_input_as_handled();return
	if event is InputEventKey and event.pressed and not event.echo and mode=="mission" and event.keycode==KEY_SLASH:
		get_viewport().set_input_as_handled();return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE and mode=="mission" and modal.is_empty():
		pause_mission();get_viewport().set_input_as_handled();return
	super._input(event)

func trace() -> void:
	super.trace()
	if not OS.has_feature("web") or not is_instance_valid(play_layer):return
	var controls: Dictionary={}
	for root_node in [play_layer,modal_panel,title_group]:collect_controls(root_node,controls)
	JavaScriptBridge.eval("window.qinExpedition=%s" % JSON.stringify({"mode":mode,"place":place_id,"intro":prologue.visible if is_instance_valid(prologue) else false,"intro_page":prologue.index if is_instance_valid(prologue) else -1,"controls":controls,"selected_node":selected_node,"kit":selected_kit,"stance":proposed_stance,"mission":mission.state,"plans":journey.get("plans",{})}),true)

func collect_controls(parent: Node,values: Dictionary) -> void:
	for child in parent.get_children():
		if child is Button and child.is_visible_in_tree():
			var rect: Rect2=child.get_global_rect()
			values[child.get_meta("action_id",child.name)]={"x":rect.get_center().x,"y":rect.get_center().y,"disabled":child.disabled,"text":child.text}
		collect_controls(child,values)
