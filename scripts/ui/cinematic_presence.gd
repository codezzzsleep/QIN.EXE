class_name CinematicPresence
extends RainAudience
## Directs the existing authored story. Only the core can reveal or execute.
signal question_requested(index: int)
signal advance_requested
const CONNECTIVE := ["confidence","guarantee","interruption","public_admission","private_admission","road_offer","price","verified_road","verified_cost","rushed_fields","rushed_cost","delegated_road","delegated_cost","reaction"]
var frame: Control
var shade: TextureRect
var chapter: Label
var open_words: Button
var next_line: Button
var auto_button: Button
var proof: Control
var proof_title: Label
var proof_body: Label
var proof_scroll: ScrollContainer
var proof_confirm: Button
var decree_map: Control
var decree_title: Label
var decree_facts: Label
var decree_caption: Label
var route_buttons: Array[Button] = []
var feedback: Label
var moment: Label
var outcome: Label
var seal_progress: ProgressBar
var holding := false
var hold_age := 0.0
var hold_id := ""
var hold_revision := -1
var automatic := true
var current_id := ""
var auto_delay := 0.0
var in_reply := false
var last_phase := ""
var departure_age := -1.0
var departure_seconds := 1.5
var preferences_storage := "qin.director.auto"
var moment_age := 0.0
var flash_age := 0.0
var toast_age := 0.0
var scan_age := 0.0
var diagnostics_age := 0.0
var modal := ""
var art: String = ""
var emperor: CharacterVoice
var pending_index := -1
var pending_revision := -1
var command_age := 0.0
var command_delay := 0.0
var action_quote: Label
var menu: Control
var awaiting_reply := false
var subtitle_scroll: ScrollContainer
var speaker_portrait: TextureRect

func _ready() -> void:
	name="CinematicPresence"
	size=BASE
	mouse_filter=Control.MOUSE_FILTER_STOP
	frame=Control.new()
	frame.size=BASE
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	old_shot=picture(frame,"res://assets/rain_audience/hall.jpg",Vector2.ZERO,BASE)
	shot=picture(frame,"res://assets/rain_audience/hall.jpg",Vector2.ZERO,BASE)
	speaker_portrait=picture(frame,"",Vector2(625,70),Vector2(640,710))
	speaker_portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var portrait_material:=ShaderMaterial.new()
	portrait_material.shader=preload("res://shaders/cinematic_portrait.gdshader")
	speaker_portrait.material=portrait_material
	speaker_portrait.hide()
	var gradient:=Gradient.new()
	gradient.offsets=PackedFloat32Array([0,0.48,0.72,1])
	gradient.colors=PackedColorArray([Color(0.01,0.015,0.02,0.08),Color(0.01,0.015,0.02,0),Color(0.01,0.015,0.02,0.72),Color(0.01,0.015,0.02,0.99)])
	var texture:=GradientTexture2D.new()
	texture.gradient=gradient
	texture.fill_from=Vector2(0,0)
	texture.fill_to=Vector2(0,1)
	shade=TextureRect.new()
	shade.texture=texture
	shade.size=BASE
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(shade)
	root_layer=Control.new()
	root_layer.size=BASE
	root_layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(root_layer)
	root_layer.draw.connect(draw_presence)
	chapter=label_at(self,"",Vector2(48,34),Vector2(790,34),18,GOLD)
	button_at(self,"御座",Vector2(1040,29),Vector2(74,34),func():title_requested.emit())
	sound_button=button_at(self,"声音 开",Vector2(1126,29),Vector2(104,34),func():sound_requested.emit())
	pause_button=button_at(self,"暂停",Vector2(1244,29),Vector2(82,34),toggle_pause)
	button_at(self,"···",Vector2(1340,29),Vector2(54,34),func():menu.visible=not menu.visible)
	speaker=label_at(self,"",Vector2(88,555),Vector2(850,34),22,GOLD)
	subtitle_scroll=ScrollContainer.new()
	subtitle_scroll.position=Vector2(88,599)
	subtitle_scroll.size=Vector2(1255,87)
	subtitle_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(subtitle_scroll)
	caption=label_at(subtitle_scroll,"",Vector2.ZERO,Vector2(1238,87),28,TEXT)
	caption.custom_minimum_size.x=1238
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.add_theme_color_override("font_shadow_color",Color(0,0,0,0.9))
	caption.add_theme_constant_override("shadow_offset_y",2)
	direction=label_at(self,"",Vector2(88,515),Vector2(1160,28),17,Color("#b9b0a0"))
	options=HBoxContainer.new()
	options.position=Vector2(88,694)
	options.size=Vector2(1020,64)
	options.add_theme_constant_override("separation",18)
	add_child(options)
	open_words=button_at(self,"亲自开口  /",Vector2(1142,708),Vector2(204,54),toggle_words)
	next_line=button_at(self,"继续  →",Vector2(935,716),Vector2(168,44),continue_story)
	auto_button=button_at(self,"自动演出 开",Vector2(88,766),Vector2(151,32),toggle_auto)
	auto_button.add_theme_font_size_override("font_size",14)
	continue_cue=label_at(self,"你可以随时打断；决定，始终由你。",Vector2(270,772),Vector2(900,25),14,Color("#938f85"))
	build_input()
	build_proof()
	build_command_table()
	menu=Control.new()
	menu.position=Vector2(1130,80)
	menu.size=Vector2(265,234)
	add_child(menu)
	panel_at(menu,Vector2.ZERO,menu.size,Color(0.025,0.035,0.04,0.97))
	button_at(menu,"重听当前一句",Vector2(14,12),Vector2(237,42),func():menu.hide();replay())
	scan_button=button_at(menu,"启2076视界",Vector2(14,66),Vector2(237,42),func():menu.hide();scan_requested.emit())
	button_at(menu,"案上凭据",Vector2(14,120),Vector2(237,42),show_evidence)
	voice_button=button_at(menu,"配音 开",Vector2(14,174),Vector2(237,42),toggle_voice)
	menu.hide()
	feedback=label_at(self,"",Vector2(280,88),Vector2(880,70),19,TEXT)
	feedback.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	feedback.hide()
	action_quote=label_at(self,"",Vector2(88,591),Vector2(1255,100),30,GOLD)
	action_quote.hide()
	moment=label_at(self,"",Vector2(88,541),Vector2(560,53),37,TEXT)
	outcome=label_at(self,"",Vector2(655,559),Vector2(690,35),18,GOLD)
	moment.hide()
	outcome.hide()
	seal_picture=picture(self,"res://assets/cinematic/imperial_seal.png",Vector2(1210,500),Vector2(125,125))
	seal_picture.hide()
	voice=CharacterVoice.new()
	add_child(voice)
	emperor=CharacterVoice.new()
	add_child(emperor)
	read_preferences()
	hide()

func panel_at(parent: Node,pos: Vector2,dimensions: Vector2,color: Color) -> Panel:
	var p:=Panel.new()
	p.position=pos
	p.size=dimensions
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new()
	style.bg_color=color
	style.border_color=Color("#665744")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel",style)
	parent.add_child(p)
	return p

func build_input() -> void:
	free_panel=Control.new()
	free_panel.position=Vector2(75,687)
	free_panel.size=Vector2(1288,100)
	add_child(free_panel)
	panel_at(free_panel,Vector2.ZERO,free_panel.size,Color(0.02,0.03,0.035,0.98))
	words=LineEdit.new()
	words.position=Vector2(18,15)
	words.size=Vector2(992,53)
	words.max_length=400
	words.add_theme_font_size_override("font_size",23)
	words.placeholder_text="你可以亲自质询，也可以直接说出眼前要做的事。"
	free_panel.add_child(words)
	button_at(free_panel,"朕问",Vector2(1027,15),Vector2(123,53),submit_words,true)
	button_at(free_panel,"收起",Vector2(1163,15),Vector2(105,53),toggle_words)
	words.text_submitted.connect(func(_text: String):submit_words())
	free_panel.hide()

func build_proof() -> void:
	proof=Control.new()
	proof.size=BASE
	add_child(proof)
	var dark:=ColorRect.new()
	dark.size=BASE
	dark.color=Color(0.015,0.02,0.025,0.75)
	dark.mouse_filter=Control.MOUSE_FILTER_STOP
	proof.add_child(dark)
	panel_at(proof,Vector2(355,135),Vector2(730,485),Color("#bca47d"))
	proof_title=label_at(proof,"",Vector2(405,170),Vector2(630,55),29,Color("#31291f"))
	proof_scroll=ScrollContainer.new()
	proof_scroll.position=Vector2(405,248)
	proof_scroll.size=Vector2(630,310)
	proof_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	proof.add_child(proof_scroll)
	proof_body=label_at(proof_scroll,"",Vector2.ZERO,Vector2(610,310),30,Color("#332c24"))
	proof_body.custom_minimum_size.x=610
	proof_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	proof_confirm=button_at(proof,"把凭据摆到他面前",Vector2(398,648),Vector2(645,61),confirm_proof,true)
	button_at(proof,"先收起",Vector2(1160,42),Vector2(180,45),close_proof)
	proof.hide()

func build_command_table() -> void:
	paper=Control.new()
	paper.size=BASE
	add_child(paper)
	picture(paper,"res://assets/presence/command_table.jpg",Vector2.ZERO,BASE)
	var dark:=ColorRect.new()
	dark.color=Color(0.015,0.02,0.025,0.28)
	dark.size=BASE
	dark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	paper.add_child(dark)
	label_at(paper,"御 案  /  军 令 待 发",Vector2(70,38),Vector2(900,35),18,GOLD)
	decree_title=label_at(paper,"今夜，怎样定局",Vector2(70,90),Vector2(1150,75),47,TEXT)
	decree_map=Control.new()
	decree_map.position=Vector2(58,176)
	decree_map.size=Vector2(806,330)
	decree_map.mouse_filter=Control.MOUSE_FILTER_IGNORE
	paper.add_child(decree_map)
	decree_map.draw.connect(draw_routes)
	label_at(decree_map,"秦军",Vector2(25,253),Vector2(150,32),20,Color("#4b3324"))
	label_at(decree_map,"谷口",Vector2(605,108),Vector2(150,32),20,Color("#4b3324"))
	label_at(decree_map,"推演  /  尚未发令",Vector2(22,4),Vector2(500,30),17,Color("#5c4030"))
	for i in range(3):
		var index:=i
		var b:=button_at(paper,"",Vector2(70+i*281,536),Vector2(264,82),func():select_route(index))
		b.add_theme_font_size_override("font_size",20)
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		route_buttons.append(b)
	var draft_sheet:=panel_at(paper,Vector2(942,178),Vector2(420,435),Color("#bca582"))
	draft_sheet.rotation=deg_to_rad(0.6)
	paper_budget=label_at(paper,"",Vector2(968,201),Vector2(366,42),21,Color("#593723"))
	decree_facts=label_at(paper,"",Vector2(968,269),Vector2(366,290),22,Color("#352c22"))
	paper_warning=label_at(paper,"",Vector2(77,643),Vector2(795,65),18,TEXT)
	decree_caption=label_at(paper,"",Vector2(300,738),Vector2(570,59),16,GOLD)
	button_at(paper,"返回奏对",Vector2(70,739),Vector2(195,41),close_decree)
	seal_button=button_at(paper,"检视这道诏令 →",Vector2(943,679),Vector2(420,76),seal,true)
	seal_button.add_theme_font_size_override("font_size",23)
	seal_button.button_down.connect(begin_seal_hold)
	seal_button.button_up.connect(end_seal_hold)
	seal_progress=ProgressBar.new()
	seal_progress.position=Vector2(944,764)
	seal_progress.size=Vector2(418,6)
	seal_progress.show_percentage=false
	seal_progress.max_value=0.9
	paper.add_child(seal_progress)
	paper.hide()

func render(value: Dictionary,dramatic_core: RainAudienceCore) -> void:
	core=dramatic_core
	state=value
	show()
	set_process(true)
	var id: String=str(state["rain_night"]["beat"]) if core.active() else "scene%d:%s:%s:%s" % [int(state["scene_index"]),state["phase"],state.get("last_action",""),str(state["dialogue"][-1]).sha256_text()]
	if id==current_id:
		if paper.visible:update_decree()
		return
	var just_executed: bool=last_phase=="audience" and state["phase"]=="result"
	last_phase=str(state["phase"])
	current_id=id
	age=0
	modal=""
	in_reply=false
	holding=false
	pending_index=-1
	command_age=0
	voice.stop()
	emperor.stop()
	action_quote.hide()
	proof.hide()
	paper.hide()
	free_panel.hide()
	menu.hide()
	paused=false
	pause_button.text="暂停"
	if core.choice(selected).is_empty():selected=str(core.current_scene()["choices"][0]["id"])
	chapter.text=str(core.current_scene()["kicker"])+"   /   "+str(core.current_scene()["title"])
	scan_button.disabled=state.get("scan_used",{}).has(core.current_scene()["id"]) or state["phase"]!="audience"
	render_line()
	if just_executed:
		departure_age=0
		flash_age=0.75
		set_art("departure")
		voice.stop()
		show_moment()
	if state["phase"]=="audience" and not state.get("draft",{}).is_empty():
		selected=str(state["draft"]["choice"])
		open_decree()
	trace()

func render_line() -> void:
	var text: String
	var actor: String
	speaker_portrait.hide()
	if core.active():
		caption.add_theme_font_size_override("font_size",28)
		var node:=core.current_beat()
		actor=str(node["actor"])
		text=str(node["text"])
		prop_kind=str(node.get("prop",""))
		speaker.text=str(node.get("speaker",{"zhao":"赵明  ·  西征少将","meng":"蒙毅  ·  督运","terminal":"2076  ·  量子视界"}[actor]))
		direction.text=str(node.get("direction",""))
		var image_id:=str(node["shot"])
		if current_id=="arrival":image_id="presence"
		elif current_id in ["interruption","ledger"]:image_id="interruption"
		set_art(image_id)
	else:
		caption.add_theme_font_size_override("font_size",24)
		actor=str(core.current_scene()["actor"])
		var message: Dictionary=state["dialogue"][-1]
		text=str(message["text"])
		speaker.text=str(message["speaker"])
		prop_kind=""
		direction.text=""
		if actor=="meng":set_art("meng")
		else:
			set_art("hall")
			speaker_portrait.texture=load(str(core.script_data["actors"][actor]["portrait"]))
			speaker_portrait.show()
		if state["phase"]=="result":
			speaker_portrait.hide()
			set_art(str(core.current_scene()["background"]))
			text=str(state["history"][-1]["result"])
	caption.text=text
	subtitle_scroll.scroll_vertical=0
	voice.say(actor,text)
	auto_delay=maxf(3.6,float(text.length())/4.8+0.8)
	if voice.player.stream!=null and voice.player.playing:auto_delay=voice.player.stream.get_length()+0.65
	build_choices()

func set_art(id: String) -> void:
	var path:=id if id.begins_with("res://") else "res://assets/presence/"+id+".jpg"
	if not ResourceLoader.exists(path):path="res://assets/rain_audience/"+id+".jpg"
	if not ResourceLoader.exists(path):path="res://assets/rain_audience/hall.jpg"
	if path==art:return
	art=path
	old_shot.texture=shot.texture
	old_shot.position=shot.position
	old_shot.scale=shot.scale
	shot.texture=load(path)
	shot.modulate.a=0
	shot.position=Vector2(-8,-4)
	shot.scale=Vector2.ONE*1.015
	if transition!=null and transition.is_valid():transition.kill()
	transition=create_tween()
	transition.tween_property(shot,"modulate:a",1.0,0.45)

func clear_options() -> void:
	for child in options.get_children():
		options.remove_child(child)
		child.queue_free()

func build_choices() -> void:
	clear_options()
	options.show()
	next_line.hide()
	next_line.text="继续  →"
	open_words.visible=state["phase"]=="audience"
	continue_cue.text="你可以随时打断；决定，始终由你。"
	if core.active():
		var node:=core.current_beat()
		if current_id=="decision":
			add_choice("把命令写下，让它出殿",open_decree,true)
		elif current_id=="arrival":
			add_choice("接过军报  →",func():choose(0),true)
		elif prop_kind in ["receipt","route"]:
			add_choice("对照签收簿" if prop_kind=="receipt" else "展开新路报",inspect_proof,true)
			continue_cue.text="凭据就在眼前。亲自看过，再让他回答。"
		elif current_id in CONNECTIVE:
			next_line.show()
			continue_cue.text="奏对继续中  ·  可随时暂停、打断或跳过当前一句"
		else:
			var actions: Array=node.get("actions",[])
			for i in range(actions.size()):
				var index:=i
				add_choice(str(actions[i]["label"]),func():choose(index))
	else:
		if state["phase"]=="result":
			add_choice("这道命令已经发生  ·  继续",func():advance_requested.emit(),true)
			open_words.hide()
		else:
			for i in range(3):
				var index:=i
				var q: Dictionary=core.current_scene()["questions"][i]
				add_choice(("✓ " if state["asked"].has(q["id"]) else "")+str(q["label"]),func():question_requested.emit(index))
			add_choice("拟诏",open_decree,true)
			options.position.y=687
			options.size.x=1256
			open_words.position=Vector2(1142,759)
			open_words.size=Vector2(204,32)
			open_words.add_theme_font_size_override("font_size",15)
	if core.active():
		options.position=Vector2(88,694)
		options.size.x=1020
		open_words.position=Vector2(1142,708)
		open_words.size=Vector2(204,54)

func add_choice(text: String,callback: Callable,primary: bool=false) -> void:
	var count:=4 if not core.active() and state["phase"]=="audience" else 2
	var width:=300.0 if count==4 else 499.0
	var b:=button_at(options,text,Vector2.ZERO,Vector2(width,64),callback,primary)
	b.custom_minimum_size=Vector2(width,64)
	b.add_theme_font_size_override("font_size",18 if count==4 else 20)
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode=Control.FOCUS_NONE

func choose(index: int) -> void:
	if paused or modal!="" or pending_index>=0:return
	if not core.active():return
	var actions: Array=core.current_beat().get("actions",[])
	if index<0 or index>=actions.size():return
	voice.stop()
	# The ruler's selected line is heard before the other person answers.
	var quote:=str(actions[index]["label"])
	var key:=CharacterVoice.content_key("emperor",quote)
	if emperor.manifest.get("clips",{}).has(key) and voice_enabled:
		pending_index=index
		pending_revision=int(state["revision"])
		command_age=0
		emperor.say("emperor",quote)
		command_delay=emperor.player.stream.get_length()+0.15 if emperor.player.stream!=null else 1.5
		action_quote.text="「 "+quote+" 」"
		action_quote.show()
		options.hide()
		next_line.hide()
		open_words.hide()
	else:action_requested.emit(index,int(state["revision"]))

func continue_story() -> void:
	if paused or modal!="":return
	if in_reply:
		in_reply=false
		age=0
		render_line()
		return
	if core.active() and (current_id in CONNECTIVE or current_id=="closing"):choose(0)

func inspect_proof() -> void:
	if paused:return
	modal="proof"
	voice.player.stream_paused=true
	proof.show()
	proof_body.add_theme_font_size_override("font_size",30)
	if prop_kind=="receipt":
		proof_title.text="前营签收簿  /  原件"
		proof_body.text="发出                  三百石\n\n实收       一百六十五石\n\n前营所需           二百一十石"
		proof_confirm.text="把“实收165石”摆到赵明面前"
	else:
		proof_title.text="当日新路报  /  不是旧表"
		proof_body.text="原路       165石  ·  今夜可行\n\n高地       255石  ·  也须两日\n\n修桥       270石  ·  须等两日"
		proof_confirm.text="看清路况，把这份新路报留下"

func confirm_proof() -> void:
	if modal=="evidence":
		close_proof()
		return
	if modal!="proof":return
	proof.hide()
	modal=""
	voice.player.stream_paused=muted or paused
	choose(0)

func close_proof() -> void:
	proof.hide()
	modal=""
	voice.player.stream_paused=muted or paused

func show_evidence() -> void:
	menu.hide()
	modal="evidence"
	proof.show()
	voice.player.stream_paused=true
	proof_title.text="你已经查明的事"
	var lines: Array[String]=[]
	for id in state.get("known",[]):
		var ev: Dictionary=core.current_scene()["evidence"][id]
		lines.append(str(ev["title"])+"："+str(ev["text"]))
	proof_body.text="\n\n".join(lines)
	proof_body.add_theme_font_size_override("font_size",18)
	proof_confirm.text="收好，回到当前奏对"

func toggle_words() -> void:
	if paper.visible or proof.visible:return
	free_panel.visible=not free_panel.visible
	modal="words" if free_panel.visible else ""
	voice.player.stream_paused=free_panel.visible or paused or muted
	if free_panel.visible:words.grab_focus()
	else:words.release_focus()

func submit_words() -> void:
	var text:=words.text.strip_edges()
	if text.is_empty():return
	free_panel.hide()
	words.release_focus()
	modal=""
	voice.player.stream_paused=muted or paused
	words.clear()
	words_requested.emit(text)

func say_reply(actor: String,text: String) -> void:
	set_reply_pending(false)
	caption.text=text
	subtitle_scroll.scroll_vertical=0
	speaker.text="2076  ·  视界" if actor=="terminal" else str(core.script_data["actors"].get(actor,{}).get("name",actor))
	voice.say(actor,text)
	in_reply=true
	age=0
	clear_options()
	next_line.show()
	next_line.text="回到奏对 →"
	continue_cue.text="你可以滚动读完这段回应，再回到眼前的奏对。"
	if actor=="terminal":scan_age=3.0

func set_reply_pending(value: bool) -> void:
	var was_waiting:=awaiting_reply
	awaiting_reply=value
	if value:
		voice.stop()
		feedback.text="他在斟酌你的话。"
		feedback.show()
	elif was_waiting:
		feedback.hide()
		toast_age=0

func open_decree() -> void:
	if state.get("phase","")!="audience":return
	voice.stop()
	emperor.stop()
	modal="decree"
	proof.hide()
	free_panel.hide()
	paper.show()
	update_decree()

func close_decree() -> void:
	end_seal_hold()
	paper.hide()
	modal=""
	age=0
	build_choices()

func select_route(index: int) -> void:
	selected=str(core.current_scene()["choices"][index]["id"])
	end_seal_hold()
	update_decree()

func reviewed() -> bool:
	var draft: Dictionary=state.get("draft",{})
	return state.get("phase","")=="audience" and not draft.is_empty() and draft["choice"]==selected and int(draft["revision"])==int(state["revision"])

func update_decree() -> void:
	if core==null:return
	var choices: Array=core.current_scene()["choices"]
	if core.choice(selected).is_empty():selected=str(choices[0]["id"])
	for i in range(3):
		var c: Dictionary=choices[i]
		route_buttons[i].text=("●  " if selected==c["id"] else "○  ")+str(c["label"])
		route_buttons[i].modulate=GOLD if selected==c["id"] else Color.WHITE
	var c:=core.choice(selected)
	var assessment:=core.assess(selected)
	decree_title.text="今夜，怎样定局" if core.active() else str(core.current_scene()["title"])
	paper_budget.text="国库  %d石  →  %d石" % [int(state["grain"]),int(assessment.get("remaining",state["grain"]))]
	decree_facts.text=str(c["description"])
	if core.active():
		decree_facts.text={"verify":"等两日，修粮道\n\n300石发出 · 270石到营\n\n民户种粮留下\n谷口失去抢先的机会","rush":"今夜出兵，先抢谷口\n\n300石发出 · 165石到营\n\n另取45石民户种粮\n前营凑足210石","delegate":"交2076改道\n\n200石 · 今夜执行\n\n提前取得两处关口\n交出本幕地方调度权"}[selected]
	decree_caption.text="两份粮数，一张新路报。现在，由你让其中一个未来发生。" if core.active() else "命令会改变眼前的人，也会留下下一幕必须面对的事。"
	paper_warning.text="盖玺才执行。新的证词会让旧草案失效。" if assessment["ok"] else "\n".join(assessment["errors"])
	seal_button.text="按住盖玺  ·  正式颁布" if reviewed() else "检视这道诏令  →"
	seal_button.disabled=not assessment["ok"] or paused
	decree_map.queue_redraw()
	decree_map.visible=core.active()

func seal() -> void:
	if paused or state.get("phase","")!="audience":return
	if not reviewed():draft_requested.emit(selected)

func begin_seal_hold() -> void:
	if paused or not reviewed():return
	holding=true
	hold_age=0
	hold_id=str(state["draft"]["id"])
	hold_revision=int(state["revision"])

func end_seal_hold() -> void:
	holding=false
	hold_age=0
	if is_instance_valid(seal_progress):seal_progress.value=0

func show_moment() -> void:
	if not core.active():return
	var choice_id: String=core.state["history"][-1]["choice_id"]
	moment.text={"verify":"粮道，通了","rush":"玄旗，已至谷口","delegate":"两关，已下"}[choice_id]
	outcome.text={"verify":"270石送达  ·  民户种粮未动","rush":"今夜取关  ·  补征45石种粮","delegate":"200石调度  ·  地方复核权转交"}[choice_id]
	moment_age=4.5
	moment.show()
	outcome.show()

func replay() -> void:
	if core==null or modal!="":return
	voice.stop()
	age=0
	in_reply=false
	render_line()

func show_message(text: String) -> void:
	feedback.text=text
	feedback.show()
	toast_age=5

func toggle_pause() -> void:
	paused=not paused
	end_seal_hold()
	pause_button.text="继续" if paused else "暂停"
	voice.player.stream_paused=paused or muted or modal in ["proof","evidence","words"]
	emperor.player.stream_paused=paused or muted
	if transition!=null and transition.is_valid():
		if paused:transition.pause()
		else:transition.play()
	if paper.visible:update_decree()
	trace()

func set_muted(value: bool) -> void:
	muted=value
	voice.mute(value)
	emperor.mute(value)
	voice.player.stream_paused=value or paused or modal in ["proof","evidence","words"]
	sound_button.text="声音 关" if value else "声音 开"

func toggle_voice() -> void:
	voice_enabled=not voice_enabled
	voice.set_enabled(voice_enabled)
	emperor.set_enabled(voice_enabled)
	voice_button.text="配音 开" if voice_enabled else "配音 关"
	if voice_enabled:replay()

func toggle_auto() -> void:
	automatic=not automatic
	auto_button.text="自动演出 开" if automatic else "自动演出 关"
	if OS.has_feature("web"):JavaScriptBridge.eval("try{localStorage.setItem(%s,%s)}catch(e){}" % [JSON.stringify(preferences_storage),JSON.stringify(str(automatic))],true)
	else:
		var file:=FileAccess.open(director_preferences_path(),FileAccess.WRITE)
		if file:file.store_string(JSON.stringify({"automatic":automatic}))

func read_preferences() -> void:
	if OS.has_feature("web"):
		var pref: Variant=JavaScriptBridge.eval("try{localStorage.getItem(%s)}catch(e){''}" % JSON.stringify(preferences_storage),true)
		if pref=="false":automatic=false
	elif FileAccess.file_exists(director_preferences_path()):
		var pref: Variant=JSON.parse_string(FileAccess.get_file_as_string(director_preferences_path()))
		if pref is Dictionary and pref.get("automatic") is bool:automatic=pref["automatic"]
	auto_button.text="自动演出 开" if automatic else "自动演出 关"

func director_preferences_path() -> String:
	return "user://agency_director_v1.json" if preferences_storage.contains("agency") else "user://director_v1.json"

func reset_navigation() -> void:
	# Campaign owns progress; the new presentation has no separate movement save.
	current_id=""
	last_phase=""
	age=0
	moment_age=0
	flash_age=0
	departure_age=-1

func close() -> void:
	if is_instance_valid(voice):voice.stop()
	if is_instance_valid(emperor):emperor.stop()
	if transition!=null and transition.is_valid():transition.kill()
	current_id=""
	pending_index=-1
	holding=false
	hide()
	set_process(false)

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or event.echo:return
	if event.keycode==KEY_ESCAPE and event.pressed:
		if free_panel.visible:toggle_words()
		elif proof.visible:close_proof()
		elif paper.visible:close_decree()
		elif menu.visible:menu.hide()
		else:toggle_pause()
	elif event.keycode==KEY_SLASH and event.pressed:toggle_words()
	elif event.keycode==KEY_SPACE and modal=="decree":
		if event.pressed:
			if reviewed():begin_seal_hold()
			else:seal()
		else:end_seal_hold()
	elif event.keycode==KEY_SPACE and event.pressed and modal=="":continue_story()
	else:return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:return
	var advancing:=not paused and modal=="" and not menu.visible and not awaiting_reply
	if advancing:
		age+=delta
		elapsed+=delta
		if pending_index>=0:
			command_age+=delta
			if command_age>=command_delay:
				var index:=pending_index
				var revision:=pending_revision
				pending_index=-1
				action_requested.emit(index,revision)
				return
		elif departure_age>=0:
			departure_age+=delta
			if departure_age>departure_seconds:
				departure_age=-1
				age=0
				render_line()
		elif automatic and not in_reply and core!=null and core.active() and current_id in CONNECTIVE and age>=auto_delay:
			choose(0)
			return
	if holding and not paused:
		hold_age+=delta
		seal_progress.value=hold_age
		if hold_age>=0.9:
			holding=false
			if reviewed() and str(state["draft"]["id"])==hold_id and int(state["revision"])==hold_revision:
				seal_requested.emit(hold_id,hold_revision)
				return
	if not paused:
		moment_age=maxf(0,moment_age-delta)
		flash_age=maxf(0,flash_age-delta)
		scan_age=maxf(0,scan_age-delta)
		toast_age=maxf(0,toast_age-delta)
	shot.position=Vector2(-8,-4)+Vector2(-1.5,-0.65)*minf(age,9)
	shot.scale=Vector2.ONE*(1.015+minf(age/50,0.018))
	frame.position=Vector2(sin(elapsed*75)*flash_age*4,cos(elapsed*61)*flash_age*3) if flash_age>0 else Vector2.ZERO
	moment.modulate.a=minf(moment_age,1)
	outcome.modulate.a=minf(moment_age,1)
	moment.visible=moment_age>0
	outcome.visible=moment_age>0
	seal_picture.visible=paper.visible and holding
	speaker.visible=moment_age<=0 and pending_index<0
	caption.visible=pending_index<0
	feedback.visible=toast_age>0 or awaiting_reply
	root_layer.queue_redraw()
	diagnostics_age+=delta
	if diagnostics_age>0.2:
		diagnostics_age=0
		trace()

func draw_routes() -> void:
	var routes: Array=[PackedVector2Array([Vector2(75,225),Vector2(250,190),Vector2(410,92),Vector2(640,75)]),PackedVector2Array([Vector2(75,225),Vector2(300,260),Vector2(460,150),Vector2(640,75)]),PackedVector2Array([Vector2(75,225),Vector2(280,70),Vector2(470,36),Vector2(640,75)])]
	for i in range(3):
		var chosen:=core!=null and selected==str(core.current_scene()["choices"][i]["id"])
		var color:=Color("#8f3527") if chosen else Color(0.24,0.21,0.16,0.42)
		decree_map.draw_polyline(routes[i],color,5 if chosen else 2,true)
		for point in routes[i]:decree_map.draw_circle(point,8 if chosen else 4,color)
	decree_map.draw_circle(Vector2(75,225),17,Color("#5c251f"))
	decree_map.draw_circle(Vector2(640,75),22,Color("#5c251f"),false,3,true)

func draw_presence() -> void:
	for i in range(24):
		var x:=fposmod(i*149.3+elapsed*3,1440)
		var y:=fposmod(i*79.1-elapsed*8,540)
		root_layer.draw_circle(Vector2(x,y),0.65,Color(0.93,0.77,0.49,0.12))
	if scan_age>0:
		var y:=90+fposmod((3-scan_age)*220,460)
		root_layer.draw_rect(Rect2(0,0,1440,810),Color(0.05,0.48,0.46,0.08))
		root_layer.draw_line(Vector2(40,y),Vector2(1400,y),Color(0.35,1,0.86,0.6),2,true)

func trace() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.qinPresence=%s;" % JSON.stringify({"visible":visible,"beat":current_id,"modal":modal,"paused":paused,"automatic":automatic,"age":age,"delay":auto_delay,"paper":paper.visible,"reviewed":reviewed() if core!=null else false,"holding":holding,"hold":hold_age,"pending":pending_index,"awaiting_reply":awaiting_reply,"art":art,"caption":caption.text,"moment":moment.text if moment.visible else "","fps":Engine.get_frames_per_second()}),true)
