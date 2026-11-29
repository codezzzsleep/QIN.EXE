class_name RainAudience
extends Control
## A complete authored scene. The campaign core owns every meaningful action.
signal action_requested(index: int, revision: int)
signal edict_requested
signal scan_requested
signal title_requested
signal sound_requested
signal words_requested(text: String)
signal draft_requested(choice_id: String)
signal seal_requested(operation_id: String, revision: int)
const BASE := Vector2(1440,810)
const GOLD := Color("#dec28d")
const TEXT := Color("#eee5d3")
const TEAL := Color("#79d5cf")
var core: RainAudienceCore
var shot: TextureRect
var old_shot: TextureRect
var speaker: Label
var caption: Label
var direction: Label
var scene_hint: Label
var voice: CharacterVoice
var options: VBoxContainer
var continue_cue: Label
var prop: Control
var prop_title: Label
var prop_body: Label
var paper: Control
var paper_detail: Label
var paper_warning: Label
var paper_budget: Label
var seal_button: Button
var selected := "verify"
var option_buttons: Array[Button] = []
var free_panel: Control
var words: LineEdit
var state: Dictionary = {}
var last_signature := ""
var age := 0.0
var ready_at := 0.0
var elapsed := 0.0
var paused := false
var muted := false
var voice_enabled := true
var pause_button: Button
var sound_button: Button
var voice_button: Button
var examine_button: Button
var scan_button: Button
var curtain: ColorRect
var transition: Tween
var from_position := Vector2.ZERO
var to_position := Vector2.ZERO
var detail_text := ""
var prop_kind := ""
var seal_fx := 0.0
var seal_picture: TextureRect
var root_layer: Control
var age_before_pause := 0.0
var submitted_revision := 0
var tools_menu: Control

func _ready() -> void:
	name = "RainAudience"
	size = BASE
	mouse_filter = Control.MOUSE_FILTER_STOP
	old_shot = picture(self,"res://assets/cinematic/palace.jpg",Vector2.ZERO,BASE)
	shot = picture(self,"res://assets/cinematic/palace.jpg",Vector2.ZERO,BASE)
	# Grade only the subtitle edge; let faces and their shared space carry the scene.
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.015,0.02,0.025,0),Color(0.015,0.02,0.025,0.97)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0,0)
	texture.fill_to = Vector2(0,1)
	var shade := TextureRect.new()
	shade.name = "SubtitleShade"
	shade.texture = texture
	shade.position = Vector2(0,392)
	shade.size = Vector2(1440,418)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	root_layer = Control.new()
	root_layer.size = BASE
	root_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_layer)
	root_layer.draw.connect(draw_atmosphere)
	label_at(self,"一  /  雨 夜 军 报",Vector2(48,26),Vector2(500,32),19,GOLD).name = "AudienceHeading"
	button_at(self,"御座",Vector2(862,24),Vector2(78,34),func(): title_requested.emit())
	sound_button = button_at(self,"声音 开",Vector2(949,24),Vector2(94,34),func(): sound_requested.emit())
	button_at(self,"案前工具",Vector2(1052,24),Vector2(94,34),func(): tools_menu.visible=not tools_menu.visible)
	button_at(self,"重听",Vector2(1155,24),Vector2(78,34),replay)
	pause_button = button_at(self,"暂停",Vector2(1242,24),Vector2(94,34),toggle_pause)
	tools_menu = Control.new()
	tools_menu.size = Vector2(620,120)
	tools_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tools_menu)
	button_at(tools_menu,"自由质询",Vector2(48,74),Vector2(116,33),toggle_words)
	scan_button = button_at(tools_menu,"2076 · 视界",Vector2(178,74),Vector2(145,33),func(): tools_menu.hide(); scan_requested.emit())
	button_at(tools_menu,"案上凭据",Vector2(337,74),Vector2(116,33),show_evidence)
	voice_button = button_at(tools_menu,"配音 开",Vector2(467,74),Vector2(116,33),toggle_voice)
	tools_menu.hide()
	examine_button = button_at(self,"展开军报",Vector2(568,463),Vector2(304,48),func(): choose(0),true)
	examine_button.name = "RainExamine"
	prop = Control.new()
	prop.position = Vector2(42,133)
	prop.size = Vector2(345,290)
	prop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prop)
	prop.draw.connect(draw_bamboo)
	prop_title = label_at(prop,"",Vector2(20,20),Vector2(305,60),23,Color("#392a1a"))
	var prop_scroll := ScrollContainer.new()
	prop_scroll.position = Vector2(20,91)
	prop_scroll.size = Vector2(305,180)
	prop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	prop.add_child(prop_scroll)
	prop_body = label_at(prop_scroll,"",Vector2.ZERO,Vector2(295,180),21,Color("#3d3021"))
	prop_body.custom_minimum_size = Vector2(290,180)
	prop_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene_hint = label_at(self,"",Vector2(64,445),Vector2(1260,44),18,Color("#c4bcaa"))
	direction = label_at(self,"",Vector2(64,493),Vector2(1290,31),17,Color("#b6c6c5"))
	speaker = label_at(self,"",Vector2(64,536),Vector2(600,33),23,GOLD)
	caption = label_at(self,"",Vector2(64,583),Vector2(1295,92),29,TEXT)
	caption.add_theme_color_override("font_shadow_color",Color.BLACK)
	caption.add_theme_constant_override("shadow_offset_y",2)
	options = VBoxContainer.new()
	options.position = Vector2(64,686)
	options.size = Vector2(1040,96)
	options.add_theme_constant_override("separation",6)
	add_child(options)
	continue_cue = label_at(self,"",Vector2(64,755),Vector2(800,30),16,Color("#c4bcaa"))
	free_panel = Control.new()
	free_panel.position = Vector2(48,121)
	free_panel.size = Vector2(690,78)
	add_child(free_panel)
	words = LineEdit.new()
	words.placeholder_text = "亲自问话：例如，粮道谁作保？"
	words.max_length = 400
	words.size = Vector2(540,44)
	free_panel.add_child(words)
	button_at(free_panel,"朕问",Vector2(550,0),Vector2(105,44),submit_words,true)
	words.text_submitted.connect(func(_text: String): submit_words())
	free_panel.hide()
	build_decree()
	seal_picture = picture(self,"res://assets/cinematic/imperial_seal.png",Vector2(1110,466),Vector2(165,165))
	seal_picture.hide()
	voice = CharacterVoice.new()
	add_child(voice)
	curtain = ColorRect.new()
	curtain.size = BASE
	curtain.color = Color.BLACK
	curtain.modulate.a = 0
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(curtain)
	hide()

func label_at(parent: Node, text: String, pos: Vector2, dimensions: Vector2, font_size: int, color: Color) -> Label:
	var value := Label.new()
	value.text = text
	value.position = pos
	value.size = dimensions
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.add_theme_font_size_override("font_size",font_size)
	value.add_theme_color_override("font_color",color)
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(value)
	return value

func button_at(parent: Node,text: String,pos: Vector2,dimensions: Vector2,callback: Callable,primary: bool=false) -> Button:
	var value := Button.new()
	value.text = text
	value.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	value.add_theme_font_size_override("font_size",18)
	value.add_theme_color_override("font_color",Color("#171b1a") if primary else TEXT)
	value.add_theme_color_override("font_hover_color",Color("#171b1a") if primary else TEXT)
	value.add_theme_color_override("font_pressed_color",Color("#171b1a") if primary else TEXT)
	var style := StyleBoxFlat.new()
	style.bg_color = GOLD if primary else Color(0.025,0.04,0.045,0.65)
	style.border_color = Color("#a28b63")
	style.set_border_width_all(1)
	style.set_content_margin_all(6)
	value.add_theme_stylebox_override("normal",style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#d7c7a8") if primary else Color("#263b3c")
	value.add_theme_stylebox_override("hover",hover)
	parent.add_child(value)
	value.position = pos
	value.size = dimensions
	value.pressed.connect(callback)
	return value

func picture(parent: Node,path: String,pos: Vector2,dimensions: Vector2) -> TextureRect:
	var value := TextureRect.new()
	value.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	value.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(path): value.texture = load(path)
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(value)
	value.position = pos
	value.size = dimensions
	return value

func build_decree() -> void:
	paper = Control.new()
	paper.position = Vector2(204,123)
	paper.size = Vector2(1032,562)
	add_child(paper)
	var panel := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045,0.05,0.045,0.98)
	style.border_color = GOLD
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel",style)
	panel.size = paper.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(panel)
	label_at(paper,"制 曰",Vector2(38,24),Vector2(850,50),34,GOLD)
	label_at(paper,"谁承担代价，谁带着命令离殿。",Vector2(40,81),Vector2(920,35),19,TEXT)
	for i in range(3):
		var which := i
		var b := button_at(paper,"",Vector2(40,137+i*64),Vector2(952,54),func(): selected=core.current_scene()["choices"][which]["id"]; update_decree())
		option_buttons.append(b)
	paper_detail = label_at(paper,"",Vector2(40,335),Vector2(952,80),20,TEXT)
	paper_budget = label_at(paper,"",Vector2(40,424),Vector2(952,30),21,GOLD)
	paper_warning = label_at(paper,"",Vector2(40,464),Vector2(952,28),16,TEAL)
	button_at(paper,"暂不盖玺，回到案前",Vector2(40,495),Vector2(310,44),func(): paper.hide(); set_dialogue_visible(true); replay())
	seal_button = button_at(paper,"检视草案",Vector2(630,495),Vector2(362,44),seal,true)
	seal_button.name = "RainSeal"
	paper.hide()

func render(value: Dictionary, dramatic_core: RainAudienceCore) -> void:
	core = dramatic_core
	state = value
	show()
	scan_button.disabled = state.get("scan_used",{}).has("west") or state.get("phase","") != "audience"
	scan_button.text = "视界 · 本幕已用" if state.get("scan_used",{}).has("west") else "2076 · 视界"
	var node := core.current_beat()
	var id: String = state["rain_night"]["beat"]
	var signature := id+str(state["rain_night"]["treatment"])
	if signature != last_signature:
		var was_result := last_signature.contains("decision")
		last_signature = signature
		age = 0
		paused = false
		pause_button.text = "暂停"
		voice.stop()
		paper.hide()
		set_dialogue_visible(true)
		free_panel.hide()
		tools_menu.hide()
		set_shot(str(node["shot"]))
		speaker.text = node.get("speaker",{"zhao":"赵 明 · 西征少将","meng":"蒙 毅 · 督运","terminal":"2076 · 量子视界"}[node["actor"]])
		caption.text = node["text"]
		direction.text = node.get("direction","")
		scene_hint.text = "御案上，还压着一份未批的军报。" if id == "arrival" else ""
		voice.say(str(node["actor"]),str(node["text"]))
		ready_at = minf(1.8,maxf(0.5,float(caption.text.length())/70.0))
		if state["phase"] == "result" and was_result:
			seal_fx = 1.0
		setup_prop(str(node.get("prop","")))
		build_actions(node)
		trace()
	if not state.get("draft",{}).is_empty() and id == "decision":
		selected = state["draft"]["choice"]
		open_decree()

func set_shot(id: String) -> void:
	var path := "res://assets/rain_audience/"+id+".jpg"
	if not ResourceLoader.exists(path): path="res://assets/cinematic/palace.jpg"
	old_shot.texture = shot.texture
	shot.texture = load(path)
	shot.modulate.a = 0
	from_position = Vector2.ZERO
	to_position = Vector2(-10,-5) if id in ["zhao","zhao_doubt"] else Vector2(-5,-2)
	if transition != null and transition.is_valid(): transition.kill()
	transition = create_tween()
	transition.tween_property(shot,"modulate:a",1.0,0.6)

func setup_prop(kind: String) -> void:
	prop_kind = kind
	prop_body.add_theme_font_size_override("font_size",21)
	prop.visible = not kind.is_empty() and kind != "dispatch"
	examine_button.visible = kind == "dispatch"
	if kind == "receipt":
		prop_title.text = "前营 · 逐车签收"
		prop_body.text = "发出   三百石\n实收   一百六十五石\n最低所需   二百一十石"
	elif kind == "route":
		prop_title.text = "当日勘察 · 断桥新路"
		prop_body.text = "原路   165石，今夜可行\n高地   255石，也须两日\n修桥   270石，须等两日"
	prop.queue_redraw()

func build_actions(node: Dictionary) -> void:
	for child in options.get_children():
		options.remove_child(child)
		child.queue_free()
	var actions: Array = node.get("actions",[])
	for i in range(actions.size()):
		var index := i
		var b := button_at(options,str(actions[i]["label"]),Vector2.ZERO,Vector2(1040,44),func(): choose(index))
		b.add_theme_font_size_override("font_size",20)
		b.custom_minimum_size = Vector2(1040,44)
		b.name = "RainChoice"+str(i)
	if node.get("decree",false):
		var b := button_at(options,"把两份粮数留在案上 · 展诏",Vector2.ZERO,Vector2(1040,48),open_decree,true)
		b.custom_minimum_size = Vector2(1040,48)
	options.visible = prop_kind != "dispatch"
	continue_cue.text = "拿起眼前的军报，先听他要什么。" if prop_kind == "dispatch" else ""

func choose(index: int) -> void:
	if paused or paper.visible:
		return
	voice.stop()
	action_requested.emit(index,int(state["revision"]))

func open_decree() -> void:
	voice.stop()
	prop.hide()
	free_panel.hide()
	set_dialogue_visible(false)
	paper.show()
	update_decree()

func set_dialogue_visible(value: bool) -> void:
	for item in [speaker,caption,direction,scene_hint,options,continue_cue,examine_button]:
		item.visible = value
	examine_button.visible = value and prop_kind == "dispatch"

func update_decree() -> void:
	if core == null: return
	var choices: Array = core.current_scene()["choices"]
	for i in range(3):
		var option: Dictionary = choices[i]
		option_buttons[i].text = ("● " if selected == option["id"] else "○ ")+str(option["label"])+"  ·  %d石" % int(option["cost"])
		option_buttons[i].modulate = GOLD if selected == option["id"] else Color.WHITE
	var evaluation := core.assess(selected)
	paper_detail.text = str(core.choice(selected)["description"])
	paper_budget.text = "国库 %d石  →  颁布后 %d石" % [int(state["grain"]),int(evaluation.get("remaining",state["grain"]))]
	var draft: Dictionary = state.get("draft",{})
	var reviewed: bool = not draft.is_empty() and draft["choice"] == selected and int(draft["revision"]) == int(state["revision"])
	seal_button.text = "盖玺 · 让这道命令出殿" if reviewed else "检视草案 · 核对责任与代价"
	seal_button.disabled = not evaluation["ok"]
	paper_warning.text = "新证词会令旧草案失效；盖玺前不扣粮。" if evaluation["ok"] else "\n".join(evaluation["errors"])

func seal() -> void:
	var draft: Dictionary = state.get("draft",{})
	if draft.is_empty() or draft["choice"] != selected or int(draft["revision"]) != int(state["revision"]):
		draft_requested.emit(selected)
	else:
		seal_requested.emit(str(draft["id"]),int(draft["revision"]))

func show_evidence() -> void:
	if paper.visible: return
	tools_menu.hide()
	if prop.visible:
		prop.hide()
		return
	prop.show()
	prop_title.text = "案上凭据 · 只列已查明之事"
	var lines: Array[String] = []
	for id in state.get("known",[]):
		var ev: Dictionary = core.current_scene()["evidence"][id]
		lines.append(str(ev["title"])+"："+str(ev["text"]))
	prop_body.text = "\n".join(lines)
	prop_body.add_theme_font_size_override("font_size",16)
	prop.queue_redraw()

func toggle_words() -> void:
	tools_menu.hide()
	free_panel.visible = not free_panel.visible
	if free_panel.visible: words.grab_focus()

func submit_words() -> void:
	var text := words.text.strip_edges()
	if text.is_empty(): return
	voice.stop()
	words_requested.emit(text)
	words.clear()
	free_panel.hide()

func say_reply(actor: String,text: String) -> void:
	caption.text = text
	voice.say(actor,text)

func set_muted(value: bool) -> void:
	muted = value
	voice.mute(muted)
	voice.player.stream_paused = muted or paused
	sound_button.text = "声音 关" if muted else "声音 开"

func toggle_voice() -> void:
	voice_enabled = not voice_enabled
	voice.set_enabled(voice_enabled)
	voice_button.text = "配音 开" if voice_enabled else "配音 关"
	if voice_enabled: replay()

func replay() -> void:
	if core == null or paper.visible: return
	var node := core.current_beat()
	caption.text = node["text"]
	voice.say(str(node["actor"]),str(node["text"]))
	voice.player.stream_paused = muted or paused

func toggle_pause() -> void:
	paused = not paused
	pause_button.text = "继续" if paused else "暂停"
	voice.player.stream_paused = paused or muted
	if transition != null and transition.is_valid():
		if paused: transition.pause()
		else: transition.play()
	trace()

func close() -> void:
	if is_instance_valid(voice): voice.stop()
	if transition != null and transition.is_valid(): transition.kill()
	last_signature = ""
	hide()

func _process(delta: float) -> void:
	if not visible: return
	if not paused:
		age += delta
		elapsed += delta
		seal_fx = maxf(0,seal_fx-delta)
	shot.position = from_position.lerp(to_position,minf(age/12.0,1))
	shot.scale = Vector2.ONE*(1.0+minf(age/15.0,1)*0.018)
	# A short reaction beat, never a timer that chooses for the player.
	options.modulate.a = clampf((age-ready_at)/0.45,0,1)
	for b in options.get_children():
		if b is Button: b.disabled = paused or age < ready_at
	examine_button.disabled = paused
	seal_picture.visible = seal_fx > 0
	seal_picture.scale = Vector2.ONE*(1.0+seal_fx*0.18)
	root_layer.queue_redraw()

func draw_bamboo() -> void:
	prop.draw_rect(Rect2(Vector2.ZERO,prop.size),Color("#cbb48b"))
	for i in range(15):
		var x := i*24.0
		prop.draw_line(Vector2(x,0),Vector2(x,290),Color(0.32,0.2,0.09,0.18),1)
	prop.draw_line(Vector2(0,78),Vector2(345,78),Color("#80603e"),2)
	if prop_kind == "receipt":
		prop.draw_rect(Rect2(16,120,310,44),Color(0.45,0.08,0.03,0.12))
		prop.draw_line(Vector2(18,164),Vector2(327,164),Color("#8f3527"),2)

func draw_atmosphere() -> void:
	if not visible: return
	for i in range(42):
		var x := fposmod(i*91.7+elapsed*31,1440)
		var y := 106+fposmod(i*67.3+elapsed*230,360)
		root_layer.draw_line(Vector2(x,y),Vector2(x-4,y+13),Color(0.5,0.7,0.8,0.1),1,true)
	if state.get("scan_used",{}).has("west") and age < 3:
		var y := 120+fmod(age*95,340)
		root_layer.draw_line(Vector2(30,y),Vector2(1410,y),Color(0.3,1,0.85,0.2),2)

func trace() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.qinRain=%s;" % JSON.stringify({"beat":state.get("rain_night",{}).get("beat",""),"revision":state.get("revision",0),"paused":paused,"treatment":state.get("rain_night",{}).get("treatment","")}),true)
