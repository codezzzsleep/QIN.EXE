class_name SevenCampaign
extends Control
## Seven ordered interactive dramas. Every consequential change belongs to the core.
const BASE := Vector2(1440,810)
const GOLD := Color("#dfbf82")
const TEXT := Color("#f0e4ce")
const MUTED := Color("#b6b1a4")
const JADE := Color("#8ccbc0")
const SAVE := "user://seven_campaign_v1.json"
const STORAGE := "qin.seven.campaign.v1"
var data: Dictionary
var core:=SevenCampaignCore.new()
var view: Dictionary={}
var saved: Dictionary={}
var canvas: Control
var title_group: Control
var map_group: Control
var stage_group: Control
var ending_group: Control
var ending_art: TextureRect
var map_art: TextureRect
var map_marks: Control
var stage_art: TextureRect
var portrait: TextureRect
var stage_kicker: Label
var stage_title: Label
var actor_label: Label
var dialogue: Label
var dialogue_scroll: ScrollContainer
var prompt: Label
var actions: Control
var toolrow: Control
var map_options: Control
var map_caption: Label
var ending_title: Label
var ending_body: Label
var ending_curve: Control
var ending_records: VBoxContainer
var overlay: Control
var modal_panel: Control
var proof_title: Label
var proof_text: Label
var modal := ""
var modal_payload := ""
var modal_prior_pause := false
var draft_choice := "steady"
var reviewed_hidden := false
var hidden_choice := 0
var hidden_revision := -1
var seal_button: Button
var seal_progress: ProgressBar
var seal_holding := false
var seal_age := 0.0
var hold_id := ""
var hold_revision := -1
var selected_companion := ""
var paused := false
var muted := false
var phase_age := 0.0
var last_phase := ""
var line_signature := ""
var map_age := 0.0
var voice: CharacterVoice
var soundtrack: ImperialSoundtrack
var music_controls: MusicControls
var preview_context := ""
var preference_panel: PresencePreferences
var desktop_options: DesktopOptions
var free_words: LineEdit
var free_pending := false
var expected_reply_revision := -1
var expected_reply_actor := ""
var reply_request := 0
var client: ScenarioDialogueClient
var toast: Label
var toast_left := 0.0
var diagnostics_age := 0.0
var controls: Array[Button]=[]
var pause_buttons: Array[Button]=[]
var room: AudioStreamPlayer
var result_art := false
var cancel_button: Button
var council_detail: Label

func _ready() -> void:
	data=JSON.parse_string(FileAccess.get_file_as_string("res://data/seven_campaign.json"))
	get_node("/root/GameConnection").configure_seven()
	var font:=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	font.fallbacks=[preload("res://assets/fonts/NotoEmoji-Variable.ttf"),preload("res://assets/fonts/NotoSansSymbols2-Regular.ttf")]
	theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=18
	canvas=Control.new()
	canvas.size=BASE
	add_child(canvas)
	build_title()
	build_map()
	build_stage()
	build_ending()
	build_overlay()
	voice=CharacterVoice.new()
	voice.campaign="seven"
	add_child(voice)
	soundtrack=ImperialSoundtrack.new()
	soundtrack.settings_namespace="seven"
	add_child(soundtrack)
	client=ScenarioDialogueClient.new()
	client.campaign="seven"
	add_child(client)
	client.reply_ready.connect(on_reply)
	music_controls=MusicControls.new()
	music_controls.z_index=40
	canvas.add_child(music_controls)
	music_controls.close_requested.connect(close_music)
	music_controls.preview_requested.connect(func(track: String):soundtrack.set_music_enabled(true);soundtrack.set_volume(maxf(50,soundtrack.volume_percent));soundtrack.set_context(track))
	music_controls.global_sound_requested.connect(toggle_sound)
	preference_panel=PresencePreferences.new()
	preference_panel.storage_namespace="seven"
	preference_panel.z_index=39
	canvas.add_child(preference_panel)
	preference_panel.close_requested.connect(close_preferences)
	preference_panel.preferences_changed.connect(apply_preferences)
	desktop_options=DesktopOptions.new()
	desktop_options.z_index=39
	canvas.add_child(desktop_options)
	desktop_options.close_requested.connect(close_desktop)
	desktop_options.online_changed.connect(func(value: bool):get_node("/root/GameConnection").set_online(value);desktop_options.refresh())
	desktop_options.fullscreen_requested.connect(toggle_fullscreen)
	room=AudioStreamPlayer.new()
	room.stream=load("res://assets/court_presence/rain_room.ogg")
	(room.stream as AudioStreamOggVorbis).loop=true
	room.volume_db=-22
	add_child(room)
	toast=text_at(canvas,"",Vector2(275,85),Vector2(890,66),19,GOLD)
	toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toast.z_index=45
	toast.hide()
	core.campaign_changed.connect(on_change)
	read_save()
	show_title()
	get_viewport().size_changed.connect(layout)
	layout()

func group(parent: Node) -> Control:
	var control:=Control.new()
	control.size=BASE
	control.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)
	return control

func text_at(parent: Node,text: String,pos: Vector2,dimensions: Vector2,font_size: int=22,color: Color=TEXT) -> Label:
	var label:=Label.new()
	label.text=text
	label.position=pos
	label.size=dimensions
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)
	return label

func image_at(parent: Node,path: String,pos: Vector2,dimensions: Vector2) -> TextureRect:
	var image:=TextureRect.new()
	image.position=pos
	image.size=dimensions
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	image.texture=load(resolve_art(path))
	parent.add_child(image)
	return image

func resolve_art(path: String) -> String:
	if ResourceLoader.exists(path):return path
	var id:=path.get_file().get_basename()
	var fallback: Dictionary={"steppe":"steppe","markets":"west_asia","monsoon":"south_asia","europe":"europe","americas":"americas","paradox":"paradox_core"}
	var alternate: String="res://assets/landmarks/"+str(fallback.get(id,"west"))+".jpg"
	return alternate if ResourceLoader.exists(alternate) else "res://assets/presence/presence.jpg"

func panel_at(parent: Node,pos: Vector2,dimensions: Vector2,color: Color=Color(0.025,0.045,0.05,0.96)) -> Panel:
	var panel:=Panel.new()
	panel.position=pos
	panel.size=dimensions
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new()
	style.bg_color=color
	style.border_color=Color("#675538")
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel",style)
	parent.add_child(panel)
	return panel

func button(parent: Node,id: String,text: String,pos: Vector2,dimensions: Vector2,action: Callable,primary: bool=false) -> Button:
	var value:=Button.new()
	value.name=id.replace(":","_")
	value.set_meta("action_id",id)
	value.text=text
	value.position=pos
	value.size=dimensions
	value.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	value.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	value.add_theme_font_size_override("font_size",19)
	for state_name in ["normal","hover","pressed","focus","disabled"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=GOLD if primary else Color(0.03,0.055,0.06,0.9)
		if state_name in ["hover","focus"]:style.bg_color=GOLD.lightened(0.1) if primary else Color("#30413d")
		if state_name=="disabled":style.bg_color=Color("#1b2424")
		style.border_color=Color("#887147")
		style.set_border_width_all(1)
		style.set_content_margin_all(10)
		value.add_theme_stylebox_override(state_name,style)
	value.add_theme_color_override("font_color",Color("#172124") if primary else TEXT)
	value.add_theme_color_override("font_hover_color",Color("#172124") if primary else GOLD)
	value.add_theme_color_override("font_focus_color",Color("#172124") if primary else GOLD)
	value.add_theme_color_override("font_disabled_color",Color("#969181"))
	value.pressed.connect(action)
	parent.add_child(value)
	controls.append(value)
	return value

func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func build_header(parent: Node) -> void:
	button(parent,"home","御座",Vector2(1004,27),Vector2(78,36),show_title)
	button(parent,"music","音乐",Vector2(1094,27),Vector2(80,36),open_music)
	pause_buttons.append(button(parent,"pause","暂停",Vector2(1186,27),Vector2(80,36),toggle_pause))
	button(parent,"settings","设置",Vector2(1278,27),Vector2(103,36),open_settings)

func build_title() -> void:
	title_group=group(canvas)
	image_at(title_group,"res://assets/presence/presence.jpg",Vector2.ZERO,BASE).modulate=Color(0.56,0.56,0.56)
	text_at(title_group,"望 秦 社   /   七 关 互 动 短 剧",Vector2(83,80),Vector2(1150,39),18,JADE)
	text_at(title_group,"大秦 · 2076",Vector2(78,175),Vector2(1100,105),73)
	text_at(title_group,"天下，等你落下最后一玺",Vector2(84,303),Vector2(1130,65),37,GOLD)
	text_at(title_group,"你拥有未来的视界，却仍要亲自判断。\n问清人心，查明凭据；让玄旗走过六大板块，\n再决定，人类是否还需要亲自作答。",Vector2(87,407),Vector2(1100,133),25)
	button(title_group,"new","开始七关远征 →",Vector2(86,607),Vector2(352,59),new_game,true)
	button(title_group,"resume","继续这一次天下 →",Vector2(86,690),Vector2(352,48),resume_game)
	button(title_group,"title_music","音乐试听",Vector2(488,615),Vector2(195,43),open_music)
	button(title_group,"title_settings","游玩设置",Vector2(707,615),Vector2(195,43),open_settings)
	text_at(title_group,"始皇三十八年 · 春  →  始皇四十一年 · 冬",Vector2(490,691),Vector2(870,40),19,MUTED)
	text_at(title_group,"查证 · 名臣 · 金色破局 · 你的命令与它真实的代价",Vector2(86,759),Vector2(1255,29),16,MUTED)

func build_map() -> void:
	map_group=group(canvas)
	var bg:=ColorRect.new()
	bg.size=BASE
	bg.color=Color("#0c1518")
	map_group.add_child(bg)
	map_art=image_at(map_group,"res://assets/textures/sandtable_map.jpg",Vector2(0,112),Vector2(1060,596))
	map_art.modulate=Color(0.75,0.75,0.75)
	map_marks=group(map_group)
	map_marks.draw.connect(draw_map)
	text_at(map_group,"天下沙盘",Vector2(62,35),Vector2(900,55),32,GOLD)
	map_caption=text_at(map_group,"",Vector2(64,91),Vector2(950,45),18)
	build_header(map_group)
	map_options=group(map_group)

func build_stage() -> void:
	stage_group=group(canvas)
	stage_art=image_at(stage_group,"res://assets/presence/presence.jpg",Vector2.ZERO,BASE)
	portrait=image_at(stage_group,"res://assets/cinematic/meng_yi.jpg",Vector2(895,70),Vector2(475,625))
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var material:=ShaderMaterial.new()
	material.shader=preload("res://shaders/cinematic_portrait.gdshader")
	portrait.material=material
	portrait.hide()
	var gradient:=Gradient.new()
	gradient.offsets=PackedFloat32Array([0,0.22,0.43,0.64,1])
	gradient.colors=PackedColorArray([Color(0,0,0,0.74),Color(0,0,0,0.1),Color(0,0,0,0.28),Color(0.02,0.025,0.03,0.8),Color(0.02,0.025,0.03,1)])
	var texture:=GradientTexture2D.new()
	texture.gradient=gradient
	texture.fill_to=Vector2(0,1)
	var shade:=TextureRect.new()
	shade.texture=texture
	shade.size=BASE
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage_group.add_child(shade)
	stage_kicker=text_at(stage_group,"",Vector2(65,33),Vector2(915,39),18,GOLD)
	stage_title=text_at(stage_group,"",Vector2(65,106),Vector2(1220,66),40)
	build_header(stage_group)
	prompt=text_at(stage_group,"",Vector2(80,394),Vector2(1260,70),23,GOLD)
	for label in [stage_kicker,stage_title,prompt]:
		label.add_theme_color_override("font_outline_color",Color(0,0,0,0.9))
		label.add_theme_constant_override("outline_size",3)
	actor_label=text_at(stage_group,"",Vector2(80,480),Vector2(1250,37),22,GOLD)
	dialogue_scroll=ScrollContainer.new()
	dialogue_scroll.position=Vector2(80,528)
	dialogue_scroll.size=Vector2(1260,103)
	dialogue_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	stage_group.add_child(dialogue_scroll)
	dialogue=text_at(dialogue_scroll,"",Vector2.ZERO,Vector2(1240,0),26)
	dialogue.custom_minimum_size.x=1240
	dialogue.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions=group(stage_group)
	toolrow=group(stage_group)

func build_ending() -> void:
	ending_group=group(canvas)
	ending_art=image_at(ending_group,"res://assets/textures/ending_victory.jpg",Vector2.ZERO,BASE)
	ending_art.modulate=Color(0.24,0.24,0.24)
	text_at(ending_group,"青 史 定 评   /   此 刻 揭 晓",Vector2(60,40),Vector2(1200,39),19,JADE)
	ending_title=text_at(ending_group,"",Vector2(57,110),Vector2(1320,77),45,GOLD)
	ending_body=text_at(ending_group,"",Vector2(62,203),Vector2(1300,102),23)
	text_at(ending_group,"暗线民心 · 终于能看见的曲线",Vector2(62,337),Vector2(560,39),22,GOLD)
	text_at(ending_group,"纵轴：民心  /  横轴：实际落玺先后",Vector2(62,379),Vector2(560,24),15,MUTED)
	ending_curve=Control.new()
	ending_curve.position=Vector2(65,404)
	ending_curve.size=Vector2(525,243)
	ending_group.add_child(ending_curve)
	ending_curve.draw.connect(draw_ending_curve)
	text_at(ending_group,"命令与列传 · 他们记住了什么",Vector2(665,337),Vector2(710,39),23,GOLD)
	var scroll:=ScrollContainer.new()
	scroll.position=Vector2(668,404)
	scroll.size=Vector2(710,290)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	ending_group.add_child(scroll)
	ending_records=VBoxContainer.new()
	ending_records.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	ending_records.add_theme_constant_override("separation",19)
	scroll.add_child(ending_records)
	button(ending_group,"ending_new","再作一次不同的决定 →",Vector2(665,731),Vector2(450,51),new_game,true)
	button(ending_group,"ending_home","回到御座",Vector2(1134,731),Vector2(245,51),show_title)

func build_overlay() -> void:
	overlay=group(canvas)
	overlay.z_index=30
	overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	var dark:=ColorRect.new()
	dark.size=BASE
	dark.color=Color(0.01,0.02,0.025,0.86)
	overlay.add_child(dark)
	modal_panel=group(overlay)
	overlay.hide()

func layout() -> void:
	var dimensions:=get_viewport_rect().size
	var scale_value:=minf(dimensions.x/BASE.x,dimensions.y/BASE.y)
	canvas.scale=Vector2.ONE*scale_value
	canvas.position=(dimensions-BASE*scale_value)*0.5

func show_title() -> void:
	cancel_reply()
	seal_holding=false
	modal=""
	if is_instance_valid(overlay):overlay.hide()
	for node in [map_group,stage_group,ending_group]:node.hide()
	title_group.show()
	if is_instance_valid(voice):voice.stop()
	if is_instance_valid(room):room.stop()
	paused=false

func new_game() -> void:
	close_modal()
	soundtrack.unlock()
	line_signature=""
	selected_companion=""
	core.start(data)

func resume_game() -> void:
	if saved.is_empty():new_game();return
	soundtrack.unlock()
	line_signature=""
	if not core.restore(data,saved):
		notify("旧记录未被覆盖。这份进度不完整，请开始新的七关远征。")
		return

func on_change(value: Dictionary) -> void:
	view=value
	selected_companion=str(view.get("companion",""))
	if last_phase!=str(view["phase"]):
		phase_age=0
		last_phase=str(view["phase"])
	if view["phase"] not in ["audience","interlude"]:
		modal=""
		overlay.hide()
		seal_holding=false
	save_game()
	render()

func render() -> void:
	title_group.hide()
	map_group.visible=view["phase"]=="map"
	ending_group.visible=view["phase"]=="ending"
	stage_group.visible=not map_group.visible and not ending_group.visible
	if map_group.visible:render_map()
	elif ending_group.visible:render_ending()
	else:render_stage()
	if modal=="decree":render_decree()
	apply_preferences()

func render_map() -> void:
	voice.stop()
	room.stop()
	clear(map_options)
	map_caption.text="第 %d 道玄旗之后，天下仍等你下一句话。   国库 %d石" % [view["completed"].size(),view["grain"]]
	if view["completed"].is_empty():map_caption.text="始皇三十八年 · 春。第一道军令，从玉门之外开始。"
	for i in range(7):
		var index:=i
		var chapter_data: Dictionary=data["chapters"][i]
		var done: bool=i<view["completed"].size()
		var available: bool=i==view["completed"].size()
		var label: String=("已定 · " if done else "下一关 · " if available else "未抵达 · ")+str(chapter_data["region"])
		var entry:=button(map_options,"chapter:%d" % i,label,Vector2(1090,133+i*57),Vector2(302,48),func():begin_chapter(index),available)
		entry.disabled=not available or core.mandatory_crisis()
	button(map_options,"camp","招贤 / 选择随行",Vector2(1090,565),Vector2(302,53),open_camp,true)
	var companion_name: String=data["advisers"].get(selected_companion,{}).get("name","本次独自裁决")
	text_at(map_options,"随行 · "+companion_name,Vector2(1091,637),Vector2(302,56),18,GOLD)
	var hidden_x:=62.0
	for id in ["penglai","daze","antarctica"]:
		if view["hidden"].get(id,"")!="available":continue
		var hidden_id: String=id
		var text: String=data["interludes"][id]["title"]
		button(map_options,"hidden:"+id,text,Vector2(hidden_x,725),Vector2(318,55),func():perform(core.enter_interlude(hidden_id)),id=="daze")
		hidden_x+=334
	if core.mandatory_crisis():notify("大泽乡急报未决。先让那里的人把话送到御前。")
	map_marks.queue_redraw()

func begin_chapter(index: int) -> void:
	cancel_reply()
	perform(core.enter_chapter(index,selected_companion,int(view["revision"])))

func render_stage() -> void:
	clear(actions)
	clear(toolrow)
	var phase: String=view["phase"]
	var chapter_data:=core.chapter()
	var art_path: String=chapter_data["image"]
	stage_kicker.text=str(chapter_data["time"])+"   /   "+str(chapter_data["region"])
	stage_title.text=str(chapter_data["title"])
	prompt.text=""
	portrait.hide()
	if phase in ["recruit","recruit_result"]:
		var adviser: Dictionary=data["advisers"][view["recruit"]]
		art_path=str(data["characters"][view["recruit"]]["portrait"])
		stage_title.text="招贤 · "+str(adviser["name"])
		stage_kicker.text=str(adviser["office"])+"   /   入幕之前，先把话说透"
		if phase=="recruit":
			var round_data: Dictionary=adviser["rounds"][int(view["recruit_round"]) ]
			prompt.text=round_data["prompt"]
			for i in range(round_data["choices"].size()):
				var index:=i
				button(actions,"recruit_answer:%d" % i,round_data["choices"][i]["label"],Vector2(80+i*642,674),Vector2(620,70),func():perform(core.recruit_answer(index,int(view["revision"]))))
			button(toolrow,"recruit_leave","先记下，稍后再谈",Vector2(1108,755),Vector2(250,36),func():perform(core.leave_recruit()))
		else:
			prompt.text="请入幕，随朕看更远的天下。" if view["recruits"].get(view["recruit"],"")=="joined" else "这一回，还没能说到一处。你仍可再来问策。"
			button(actions,"recruit_return","回到沙盘 →",Vector2(80,678),Vector2(1278,62),func():perform(core.leave_recruit()),true)
	elif phase in ["interlude","interlude_result"]:
		var hidden: Dictionary=data["interludes"][view["interlude"]]
		art_path=hidden["image"]
		stage_kicker.text="沙盘破雾   /   "+str(hidden["region"])
		stage_title.text=hidden["title"]
		if phase=="interlude":
			for i in range(hidden["choices"].size()):
				var index:=i
				button(actions,"hidden_choice:%d" % i,hidden["choices"][i]["label"],Vector2(80+i*432,678),Vector2(414,72),func():open_hidden_decree(index))
		else:
			prompt.text="这段暗流，已经成为你的史册。"
			button(actions,"hidden_return","带着这件事，回到沙盘 →",Vector2(80,678),Vector2(1278,62),func():perform(core.leave_interlude()),true)
	elif phase=="intro":
		prompt.text="先听他如何开口。你可以看完这一幕，也可以直接进入质询。"
		button(actions,"finish_intro","进入奏对  →",Vector2(1020,700),Vector2(335,56),func():perform(core.finish_intro()),true)
		if int(view["chapter"])==6 and not view["roster"].is_empty():button(actions,"council","先听入幕诸臣说一句",Vector2(80,700),Vector2(906,56),open_council)
	elif phase=="reversal":
		prompt.text="当堂反转   /   凭据已经摆在他面前"
		if chapter_data["id"]=="west":art_path="res://assets/court_presence/zhao_public.jpg"
		button(actions,"finish_reversal","听清之后，继续由朕裁决 →",Vector2(80,689),Vector2(1278,61),func():perform(core.finish_reversal()),true)
	elif phase=="result":
		var event: Dictionary=view["history"][-1]
		prompt.text="你的军令，已经越过殿门。"
		stage_title.text=event["choice"]
		button(actions,"return_map","看玄旗如何推进  →" if int(view["chapter"])<6 else "落下最后的判词  →",Vector2(80,688),Vector2(1278,64),func():perform(core.return_to_map()),true)
	elif phase=="audience":
		for i in range(chapter_data["questions"].size()):
			var q: Dictionary=chapter_data["questions"][i]
			var question_id: String=q["id"]
			var b:=button(actions,"question:"+question_id,("已问 · " if question_id in view["asked"] else "")+str(q["label"]),Vector2(80+i*432,652),Vector2(414,68),func():perform(core.ask(question_id,int(view["revision"]))))
			b.add_theme_font_size_override("font_size",18)
			for required in q.get("requires",[]):
				if required not in view["known"]:b.disabled=true
			if q.get("after_reversal",false) and not view["reversal"]:b.disabled=true
		button(toolrow,"words","朕亲自问  /",Vector2(80,740),Vector2(188,44),open_words)
		var scan_button:=button(toolrow,"scan","2076视界 · 已用" if view["scans"].has(chapter_data["id"]) else "启2076视界",Vector2(282,740),Vector2(185,44),func():perform(core.scan(int(view["revision"]))))
		scan_button.disabled=view["scans"].has(chapter_data["id"])
		button(toolrow,"evidence","案上凭据 %d" % view["known"].size(),Vector2(481,740),Vector2(180,44),open_evidence)
		var confront_button:=button(toolrow,"confront","举证 · 让他回应",Vector2(675,740),Vector2(209,44),func():perform(core.confront(int(view["revision"]))))
		confront_button.disabled=not core.can_confront()
		var help_button:=button(toolrow,"companion","名臣助攻",Vector2(898,740),Vector2(169,44),func():perform(core.consult_companion(int(view["revision"]))))
		help_button.disabled=view["companion"].is_empty() or view["companion_used"]
		button(toolrow,"decree","展诏 · 由朕裁决",Vector2(1081,740),Vector2(277,44),open_decree,true)
		if int(view["chapter"])==6 and not view["roster"].is_empty():button(actions,"council","诸臣在场 · 分别具名复核",Vector2(80,228),Vector2(650,54),open_council)
		if core.golden_unlocked():prompt.text="金色破局已可写入军令。你仍可选择其他道路。"
		else:prompt.text="问清来处，亲自看凭据。有人仍在等你下一句话。"
	stage_art.texture=load(resolve_art(art_path))
	if phase=="result":
		var result_id: String=view["history"][-1]["choice_id"]
		var result_path: String="res://assets/seven/outcomes/"+str(chapter_data["id"])+"_"+result_id+".jpg"
		if ResourceLoader.exists(result_path):stage_art.texture=load(result_path)
	var current_line: Dictionary=view["dialogue"][-1] if not view["dialogue"].is_empty() else chapter_data["opening"]
	if phase in ["result","interlude_result"]:current_line={"actor":"historian","text":view["history"][-1]["result"]}
	show_line(current_line)
	if phase=="audience" and not view["offered"].is_empty():
		var unread: Array=[]
		for id in view["offered"]:
			if id not in view["known"]:unread.append(id)
		for i in range(mini(3,unread.size())):
			var proof_id: String=unread[i]
			button(actions,"proof:"+proof_id,"展开 · "+str(chapter_data["evidence"][proof_id]["title"]),Vector2(82+i*414,302),Vector2(396,54),func():open_proof(proof_id),true)
	if not room.playing:room.play()

func show_line(line: Dictionary) -> void:
	var actor: String=line["actor"]
	actor_label.text=str(data["characters"].get(actor,{}).get("name",actor))+"  ·  "+str(data["characters"].get(actor,{}).get("office",""))
	dialogue.text=line["text"]
	var signature: String=actor+"|"+str(line["text"])
	if signature!=line_signature:
		line_signature=signature
		dialogue_scroll.scroll_vertical=0
		voice.say(actor,line["text"])
	if view["phase"]=="audience" and actor not in [core.chapter()["actor"],"historian"]:
		var path: String=data["characters"].get(actor,{}).get("portrait","")
		if ResourceLoader.exists(path):portrait.texture=load(path);portrait.show()

func render_ending() -> void:
	room.stop()
	var ending: Dictionary=view["ending"]
	var backgrounds: Dictionary={"guardian":"res://assets/textures/ending_victory.jpg","tyrant":"res://assets/textures/ending_tyrant.jpg","uprising":"res://assets/textures/ending_defeat.jpg","machine":"res://assets/seven/paradox.jpg","watcher":"res://assets/seven/outcomes/watcher.jpg"}
	ending_art.texture=load(resolve_art(backgrounds.get(ending["code"],"res://assets/textures/ending_victory.jpg")))
	ending_title.text=ending["title"]
	ending_body.text=str(ending["subtitle"])+"\n"+str(ending["body"])
	clear(ending_records)
	for event in view["history"]:
		var heading:=text_at(ending_records,str(event.get("title",data["interludes"].get(event["scene"],{}).get("title",event["scene"])))+"\n"+str(event["choice"]),Vector2.ZERO,Vector2(675,0),21,GOLD)
		heading.custom_minimum_size.x=675
		text_at(ending_records,str(event["result"])+"\n"+str(event["memory"]),Vector2.ZERO,Vector2(675,0),18)
	for id in view["roster"]:
		var journeys: Array[String]=[]
		for event in view["history"]:
			if event.get("kind","")=="main" and event.get("companion","")==id:
				journeys.append("第%d关%s" % [int(event["chapter"])+1,"具名进言" if event.get("companion_used",false) else "随行"])
		var origin: String="在蓬莱核对星图后入幕。" if id=="tanghe" else "在君臣问答中入幕，共议天下。"
		var record: String="；".join(journeys)+"。" if not journeys.is_empty() else "本次未随军出征，留在幕中候命。"
		text_at(ending_records,"列传 · "+str(data["advisers"][id]["name"])+" / "+str(data["advisers"][id]["office"])+"\n"+origin+record,Vector2.ZERO,Vector2(675,0),19,JADE)
	ending_curve.queue_redraw()
	var signature: String="ending:"+str(ending["code"])
	if line_signature!=signature:line_signature=signature;voice.say("historian",ending["body"])

func perform(result: Dictionary) -> void:
	if not result.get("ok",false):notify(result.get("error","眼前的局势已经变化。"))

func show_modal(kind: String) -> void:
	seal_holding=false
	if modal.is_empty():modal_prior_pause=paused
	paused=true
	modal=kind
	clear(modal_panel)
	overlay.show()
	voice.player.stream_paused=true

func close_modal() -> void:
	seal_holding=false
	if modal.is_empty():return
	paused=modal_prior_pause
	modal=""
	if is_instance_valid(overlay):overlay.hide()
	if is_instance_valid(voice):voice.player.stream_paused=paused or muted

func open_evidence() -> void:
	show_modal("evidence")
	panel_at(modal_panel,Vector2(230,118),Vector2(980,596))
	text_at(modal_panel,"御前案卷 · 只留你真正看过的凭据",Vector2(270,155),Vector2(890,50),29,GOLD)
	var index:=0
	for id in view["known"]:
		var proof_id: String=id
		button(modal_panel,"known:"+id,core.chapter()["evidence"][id]["title"],Vector2(275,239+index*74),Vector2(880,59),func():open_proof(proof_id))
		index+=1
	if index==0:text_at(modal_panel,"还没有实际读过的凭据。先问清来处，再亲自展开。",Vector2(275,270),Vector2(880,160),25)
	button(modal_panel,"close_modal","收好，回到眼前奏对",Vector2(275,637),Vector2(880,49),close_modal)

func open_proof(id: String) -> void:
	if not core.chapter()["evidence"].has(id):return
	var preserve_pause:=modal_prior_pause if not modal.is_empty() else paused
	show_modal("proof")
	modal_prior_pause=preserve_pause
	modal_payload=id
	var proof: Dictionary=core.chapter()["evidence"][id]
	panel_at(modal_panel,Vector2(300,136),Vector2(840,511),Color("#c7ad83"))
	text_at(modal_panel,proof["title"],Vector2(345,174),Vector2(750,60),32,Color("#332a1e"))
	text_at(modal_panel,proof["source"],Vector2(345,251),Vector2(750,44),17,Color("#6d4d2f"))
	text_at(modal_panel,proof["text"],Vector2(345,323),Vector2(750,250),28,Color("#332a1e"))
	button(modal_panel,"accept_proof","看清了，把它留在御案上",Vector2(300,679),Vector2(840,58),func():var proof_id:=modal_payload;close_modal();perform(core.inspect(proof_id,int(view["revision"]))),true)
	button(modal_panel,"close_modal","先收起",Vector2(1190,73),Vector2(170,44),close_modal)

func open_camp() -> void:
	show_modal("camp")
	panel_at(modal_panel,Vector2(190,111),Vector2(1060,600))
	text_at(modal_panel,"招贤入幕 · 第2关起可选1位随行",Vector2(232,147),Vector2(975,55),31,GOLD)
	var i:=0
	for id in data["advisers"]:
		var adviser_id: String=id
		var adviser: Dictionary=data["advisers"][id]
		var joined: bool=id in view["roster"]
		var available: bool=id in core.available_recruits()
		var label: String=str(adviser["name"])+" · "+str(adviser["office"])+("   ✓ 已入幕" if joined else "   招贤" if available else "   尚未相遇")
		var entry:=button(modal_panel,"adviser:"+id,label,Vector2(232,236+i*63),Vector2(975,52),func():choose_adviser(adviser_id,joined))
		entry.disabled=not joined and not available
		i+=1
	button(modal_panel,"companion_none","本次不带名臣 · 回沙盘",Vector2(232,639),Vector2(473,48),func():close_modal();perform(core.select_companion("",int(view["revision"]))))
	button(modal_panel,"close_modal","选定后回沙盘",Vector2(725,639),Vector2(482,48),close_modal,true)

func choose_adviser(id: String,joined: bool) -> void:
	close_modal()
	if joined:perform(core.select_companion(id,int(view["revision"])))
	else:perform(core.enter_recruit(id))

func open_council() -> void:
	show_modal("council")
	panel_at(modal_panel,Vector2(230,101),Vector2(980,623))
	text_at(modal_panel,"最后一玺之前 · 听见每个在场的人",Vector2(272,143),Vector2(896,60),30,GOLD)
	panel_at(modal_panel,Vector2(574,221),Vector2(594,412),Color("#17292b"))
	council_detail=text_at(modal_panel,"先听谁的声音？\n\n选择一位在场名臣，听他如何看待终端的永久最高权限。",Vector2(605,248),Vector2(530,350),25,TEXT)
	for i in range(view["roster"].size()):
		var id: String=view["roster"][i]
		var testimony: String=data["advisers"][id].get("testimony",data["advisers"][id]["general"])
		button(modal_panel,"council:"+id,str(data["advisers"][id]["name"])+" · 具名进言",Vector2(272,221+i*65),Vector2(277,55),func():council_detail.text=str(data["advisers"][id]["name"])+"\n\n"+testimony;voice.say(id,testimony);voice.player.stream_paused=muted)
	button(modal_panel,"close_modal","他们都已在场。最后，仍由朕决定。",Vector2(272,660),Vector2(896,47),close_modal,true)

func open_decree() -> void:
	show_modal("decree")
	reviewed_hidden=false
	render_decree()

func open_hidden_decree(index: int) -> void:
	hidden_choice=index
	reviewed_hidden=false
	show_modal("hidden_decree")
	render_decree()

func render_decree() -> void:
	clear(modal_panel)
	image_at(modal_panel,"res://assets/presence/command_table.jpg",Vector2.ZERO,BASE).modulate=Color(0.62,0.62,0.62)
	text_at(modal_panel,"御 案  /  命 令 尚 在 你 手 中",Vector2(62,42),Vector2(1200,45),22,GOLD)
	var is_hidden: bool=modal=="hidden_decree"
	var options: Array=data["interludes"][view["interlude"]]["choices"] if is_hidden else core.chapter()["decrees"]
	for i in range(options.size()):
		var option: Dictionary=options[i]
		var index:=i
		var chosen: bool=(i==hidden_choice) if is_hidden else option["id"]==draft_choice
		var b:=button(modal_panel,"decree:"+str(option["id"]),("★ " if option["id"]=="gold" else "")+str(option["label"])+"\n耗 %d石" % int(option["cost"]),Vector2(62+i*338,151),Vector2(320,124),func():select_decree(index,is_hidden),chosen)
		if not is_hidden and option["id"]=="gold" and not core.golden_unlocked():b.text="未解 · 金色破局\n继续查证或请名臣助攻"
	var selected: Dictionary=options[hidden_choice] if is_hidden else core.choice(draft_choice)
	if selected.is_empty():draft_choice="steady";selected=core.choice(draft_choice)
	panel_at(modal_panel,Vector2(625,324),Vector2(750,282),Color("#c8ad82"))
	text_at(modal_panel,"朕将颁下\n"+str(selected["label"]),Vector2(663,354),Vector2(670,86),29,Color("#382b1e"))
	var preview: String=str(selected["memory"])
	if not is_hidden:
		var assessment:=core.assess(draft_choice)
		if not assessment["ok"]:preview="\n".join(assessment["errors"])
	text_at(modal_panel,preview,Vector2(663,456),Vector2(680,123),22,Color("#382b1e"))
	text_at(modal_panel,"国库 %d石\n此令耗 %d石\n\n检视不扣粮。\n只有你的御玺，才让命令生效。" % [view["grain"],selected["cost"]],Vector2(75,351),Vector2(490,244),26,TEXT)
	var reviewed:=decree_reviewed()
	seal_button=button(modal_panel,"seal","按住御玺 · 正式颁布" if reviewed else "检视这道诏令 →",Vector2(815,672),Vector2(558,78),review_decree,true)
	seal_button.button_down.connect(begin_hold)
	seal_button.button_up.connect(cancel_hold)
	seal_button.mouse_exited.connect(cancel_hold)
	seal_button.focus_exited.connect(cancel_hold)
	if not is_hidden:seal_button.disabled=not core.assess(draft_choice)["ok"]
	seal_progress=ProgressBar.new()
	seal_progress.position=Vector2(815,762)
	seal_progress.size=Vector2(558,5)
	seal_progress.max_value=0.9
	seal_progress.show_percentage=false
	modal_panel.add_child(seal_progress)
	button(modal_panel,"close_modal","返回奏对 · 仍可重想",Vector2(62,691),Vector2(660,52),close_modal)

func select_decree(index: int,is_hidden: bool) -> void:
	cancel_hold()
	if is_hidden:hidden_choice=index;reviewed_hidden=false
	else:draft_choice=str(core.chapter()["decrees"][index]["id"])
	render_decree()

func decree_reviewed() -> bool:
	if modal=="hidden_decree":return reviewed_hidden and hidden_revision==int(view["revision"])
	var draft: Dictionary=view.get("draft",{})
	return not draft.is_empty() and draft["choice"]==draft_choice and int(draft["revision"])==int(view["revision"])

func review_decree() -> void:
	if decree_reviewed():return
	if modal=="hidden_decree":reviewed_hidden=true;hidden_revision=int(view["revision"]);render_decree()
	else:perform(core.propose(draft_choice,int(view["revision"])))

func begin_hold() -> void:
	if not decree_reviewed():return
	seal_holding=true
	seal_age=0
	hold_revision=int(view["revision"])
	hold_id=str(view["draft"].get("id",""))

func cancel_hold() -> void:
	seal_holding=false
	seal_age=0
	if is_instance_valid(seal_progress):seal_progress.value=0

func open_words() -> void:
	show_modal("words")
	panel_at(modal_panel,Vector2(60,498),Vector2(1320,285))
	text_at(modal_panel,"朕亲自问 · 你的话由你决定",Vector2(88,526),Vector2(1240,45),26,GOLD)
	free_words=LineEdit.new()
	free_words.position=Vector2(90,594)
	free_words.size=Vector2(1042,63)
	free_words.max_length=400
	free_words.placeholder_text="问眼前的人、凭据与代价；涉及行动，仍由你确认。"
	free_words.add_theme_font_size_override("font_size",24)
	modal_panel.add_child(free_words)
	free_words.text_submitted.connect(func(_text: String):submit_words())
	button(modal_panel,"submit_words","朕问",Vector2(1150,594),Vector2(190,63),submit_words,true)
	button(modal_panel,"close_modal","先收回这句话",Vector2(90,699),Vector2(1250,48),close_modal)
	free_words.grab_focus()

func submit_words() -> void:
	var words:=free_words.text.strip_edges()
	if words.is_empty():return
	close_modal()
	var candidates: Array[Dictionary]=[]
	for q in core.chapter()["questions"]:
		var aliases: Array=q.get("keywords",[q["label"]])
		if ImperialIntent.matches(words,aliases):candidates.append({"id":q["id"],"label":q["label"]})
	if not candidates.is_empty():
		show_modal("intent")
		panel_at(modal_panel,Vector2(60,461),Vector2(1320,325))
		text_at(modal_panel,"你刚才说："+words,Vector2(90,490),Vector2(1250,93),25)
		for i in range(mini(3,candidates.size())):
			var id: String=candidates[i]["id"]
			button(modal_panel,"intent:"+id,"问清："+str(candidates[i]["label"]),Vector2(90+i*420,615),Vector2(402,86),func():close_modal();perform(core.ask(id,int(view["revision"]))))
		button(modal_panel,"close_modal","先收回，不行动",Vector2(90,727),Vector2(1244,40),close_modal)
		return
	free_pending=true
	expected_reply_revision=int(view["revision"])
	expected_reply_actor=str(conversation_context()["actor"])
	voice.stop()
	notify("他在斟酌你的话。")
	reply_request=client.request_reply(words,conversation_context(),conversation_fallback())
	client.set_meta("player_words",words)

func conversation_context() -> Dictionary:
	return core.dialogue_context()

func conversation_fallback() -> String:
	return str(view["dialogue"][-1]["text"])

func on_reply(id: int,reply: String,source: String) -> void:
	if id!=reply_request:return
	free_pending=false
	if expected_reply_revision!=int(view["revision"]):return
	if source=="local":notify("此刻没有新的回答。仍可按眼前的凭据继续。")
	core.record_reply(str(client.get_meta("player_words","")),reply,expected_reply_actor,expected_reply_revision)

func cancel_reply() -> void:
	if is_instance_valid(client):client.cancel()
	free_pending=false
	reply_request=0

func open_settings() -> void:
	show_modal("settings")
	panel_at(modal_panel,Vector2(300,159),Vector2(840,511))
	text_at(modal_panel,"按你的节奏，看清这一场天下",Vector2(342,201),Vector2(755,60),30,GOLD)
	button(modal_panel,"preferences","演出偏好 · 镜头 / 大字幕 / 雨声",Vector2(342,307),Vector2(755,66),func():close_modal();open_preferences())
	button(modal_panel,"sound","声音 · "+("关" if muted else "开"),Vector2(342,398),Vector2(755,66),func():toggle_sound();open_settings())
	button(modal_panel,"desktop_options","联机问答 / 窗口与全屏",Vector2(342,489),Vector2(755,66),func():close_modal();open_desktop())
	button(modal_panel,"close_modal","回到眼前",Vector2(342,589),Vector2(755,53),close_modal,true)

func open_music() -> void:
	soundtrack.unlock()
	modal_prior_pause=paused
	paused=true
	modal="music"
	preview_context=soundtrack.requested
	music_controls.open(soundtrack)

func close_music() -> void:
	music_controls.hide()
	soundtrack.set_context(preview_context)
	close_modal()

func open_preferences() -> void:
	show_modal("preferences")
	preference_panel.show()

func close_preferences() -> void:
	preference_panel.hide()
	close_modal()
	apply_preferences()

func open_desktop() -> void:
	show_modal("desktop_options")
	desktop_options.refresh()
	desktop_options.show()

func close_desktop() -> void:
	desktop_options.hide()
	close_modal()

func apply_preferences() -> void:
	if not is_instance_valid(preference_panel):return
	dialogue.add_theme_font_size_override("font_size",31 if preference_panel.large_subtitles else 26)

func toggle_pause() -> void:
	if not modal.is_empty():return
	paused=not paused
	cancel_hold()

func toggle_sound() -> void:
	muted=not muted
	voice.mute(muted)
	soundtrack.set_muted(muted)

func toggle_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func notify(message: String) -> void:
	toast.text=message
	toast_left=5
	toast.show()

func read_save() -> void:
	var raw:=FileAccess.get_file_as_string(SAVE) if FileAccess.file_exists(SAVE) else ""
	if OS.has_feature("web"):
		var browser: Variant=JavaScriptBridge.eval("try{localStorage.getItem('%s')||''}catch(e){''}" % STORAGE,true)
		if browser is String and not browser.is_empty():raw=browser
	var value: Variant=JSON.parse_string(raw) if not raw.is_empty() else null
	if value is Dictionary:saved=value

func save_game() -> void:
	saved=core.export_save()
	var raw:=JSON.stringify(saved)
	if OS.has_feature("web"):JavaScriptBridge.eval("try{localStorage.setItem('%s',%s)}catch(e){}" % [STORAGE,JSON.stringify(raw)],true)
	var file:=FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
	if file:file.store_string(raw);file.close();DirAccess.rename_absolute(SAVE+".tmp",SAVE)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		cancel_hold()
		if is_instance_valid(stage_group) and stage_group.visible:paused=true

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	if event.keycode==KEY_F11:toggle_fullscreen();get_viewport().set_input_as_handled()
	elif event.keycode==KEY_ESCAPE:
		if modal in ["preferences","desktop_options","music"]:return
		if not modal.is_empty():close_modal()
		else:toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.keycode==KEY_SLASH and modal.is_empty() and view.get("phase","")=="audience":open_words();get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	for value in pause_buttons:value.text="继续" if paused and modal.is_empty() else "暂停"
	var running:=not paused and modal.is_empty() and not free_pending
	if running:
		phase_age+=delta
		map_age+=delta
	if is_instance_valid(voice):
		var speech_paused: bool=muted or (paused or not modal.is_empty()) and modal!="council" or view.get("phase","")=="result" and phase_age<2.0
		if voice.player.stream_paused!=speech_paused:voice.player.stream_paused=speech_paused
		soundtrack.set_speaking(score_has_speech())
		soundtrack.set_paused(score_is_paused())
		if modal!="music":soundtrack.set_context(score_context())
	if is_instance_valid(room):
		var room_paused: bool=room_is_paused()
		if room.stream_paused!=room_paused:room.stream_paused=room_paused
	if stage_group.visible:
		var zoom:=1.0 if preference_panel.reduced_motion else 1.01+minf(phase_age/250.0,0.025)
		stage_art.scale=Vector2.ONE*zoom
		stage_art.position=-(BASE*(zoom-1))*Vector2(0.5,0.28)
		for node in [actions,toolrow]:
			for child in node.get_children():
				if child is Button:
					var id: String=child.get_meta("action_id","")
					if id not in ["finish_intro","finish_reversal"]:child.mouse_filter=Control.MOUSE_FILTER_IGNORE if paused or free_pending or not modal.is_empty() else Control.MOUSE_FILTER_STOP
		if view.get("phase","")=="result" and phase_age<2.0:
			prompt.text="军令已出殿 · "+str(view["history"][-1]["choice"])
			stage_art.texture=load("res://assets/presence/departure.jpg")
			dialogue_scroll.hide()
			actor_label.hide()
			result_art=false
		elif view.get("phase","")=="result":
			dialogue_scroll.show()
			actor_label.show()
			if not result_art:
				result_art=true
				var event: Dictionary=view["history"][-1]
				var result_path: String="res://assets/seven/outcomes/"+str(core.chapter()["id"])+"_"+str(event["choice_id"])+".jpg"
				stage_art.texture=load(resolve_art(result_path if ResourceLoader.exists(result_path) else core.chapter()["image"]))
				prompt.text="你下过的命令，正在成为现场。"
		else:
			result_art=false
			dialogue_scroll.show()
			actor_label.show()
	if running and automatic_scene_enabled() and view.get("phase","")=="intro" and phase_age>=maxf(10.0,voice.player.stream.get_length() if voice.player.stream!=null else 10.0):perform(core.finish_intro())
	if running and automatic_scene_enabled() and view.get("phase","")=="reversal" and phase_age>=maxf(7.0,voice.player.stream.get_length() if voice.player.stream!=null else 7.0):perform(core.finish_reversal())
	if seal_holding:
		seal_age+=delta
		if is_instance_valid(seal_progress):seal_progress.value=seal_age
		if seal_age>=0.9:
			seal_holding=false
			var hidden: bool=modal=="hidden_decree"
			if decree_reviewed() and hold_revision==int(view["revision"]):
				if hidden:close_modal();perform(core.resolve_interlude(hidden_choice,hold_revision))
				else:close_modal();perform(core.confirm(hold_id,hold_revision))
	toast_left=maxf(0,toast_left-delta)
	if is_instance_valid(toast):toast.visible=toast_left>0
	if map_group.visible:map_marks.queue_redraw()
	diagnostics_age+=delta
	if diagnostics_age>=0.2:
		diagnostics_age=0
		trace()

func automatic_scene_enabled() -> bool:
	return true

func score_has_speech() -> bool:
	return voice.player.playing and not voice.player.stream_paused

func score_is_paused() -> bool:
	return paused and modal!="music"

func score_context() -> String:
	return "command" if modal in ["decree","hidden_decree"] else "court"

func room_is_paused() -> bool:
	return muted or paused or not stage_group.visible or not modal.is_empty() or not preference_panel.environment_enabled

func draw_map() -> void:
	if view.is_empty():return
	var points: Array=data["map"]["points"]
	for i in range(7):
		var original:=Vector2(points[i][0],points[i][1])
		var point:=original*Vector2(1060.0/1440.0,596.0/810.0)+Vector2(0,112)
		var done: bool=i<view["completed"].size()
		var active: bool=i==view["completed"].size()
		var color:=GOLD if done else JADE if active else Color("#64635a")
		if i<6 and i<view["completed"].size():
			var next:=Vector2(points[i+1][0],points[i+1][1])*Vector2(1060.0/1440.0,596.0/810.0)+Vector2(0,112)
			map_marks.draw_line(point,next,Color(0.85,0.66,0.3,0.6),3,true)
			var direction: Vector2=(next-point).normalized()
			var tip: Vector2=next-direction*31
			map_marks.draw_colored_polygon(PackedVector2Array([tip,tip-direction.rotated(0.48)*19,tip-direction.rotated(-0.48)*19]),GOLD)
		map_marks.draw_circle(point,17 if active else 11,color,false,2,true)
		if active:map_marks.draw_circle(point,25+sin(map_age*2)*4,Color(0.5,0.8,0.73,0.3),false,1,true)
		if done:
			map_marks.draw_line(point,point+Vector2(0,-42),GOLD,3,true)
			map_marks.draw_colored_polygon(PackedVector2Array([point+Vector2(1,-42),point+Vector2(31,-38),point+Vector2(24,-23),point+Vector2(1,-27)]),Color("#11191a"))
			map_marks.draw_line(point+Vector2(3,-41),point+Vector2(28,-37),GOLD,1,true)

func draw_ending_curve() -> void:
	if view.is_empty() or view.get("phase","")!="ending":return
	var curve: Array=view["support_curve"]
	var font:=theme.default_font
	for value in [0,25,50,75,100]:
		ending_curve.draw_line(Vector2(0,240-value*2.2),Vector2(520,240-value*2.2),Color(0.7,0.7,0.6,0.18),1,true)
		ending_curve.draw_string(font,Vector2(-35,245-value*2.2),str(value),HORIZONTAL_ALIGNMENT_RIGHT,27,14,MUTED)
	var points:=PackedVector2Array()
	for i in range(curve.size()):points.append(Vector2(float(i)/maxi(1,curve.size()-1)*520,240-float(curve[i])*2.2))
	if points.size()>1:ending_curve.draw_polyline(points,JADE,4,true)
	for i in range(points.size()):
		var point:=points[i]
		ending_curve.draw_circle(point,5,GOLD)
		ending_curve.draw_string(font,point+Vector2(6 if i==0 else -15,-13),str(int(curve[i])),HORIZONTAL_ALIGNMENT_CENTER,30,14,GOLD)
		var label: String="启程"
		if i>0:
			var event: Dictionary=view["history"][i-1]
			label="%d关" % (int(event["chapter"])+1) if event.get("kind","")=="main" else str({"penglai":"蓬莱","daze":"大泽","antarctica":"南极"}.get(event["scene"],"插曲"))
		ending_curve.draw_string(font,Vector2(point.x-20,268),label,HORIZONTAL_ALIGNMENT_CENTER,40,14,MUTED)

func trace() -> void:
	if not OS.has_feature("web"):return
	var live_controls: Dictionary={}
	var retained: Array[Button]=[]
	for b in controls:
		if not is_instance_valid(b):continue
		retained.append(b)
		if not b.is_visible_in_tree():continue
		if not modal.is_empty() and overlay.visible and not modal_panel.is_ancestor_of(b):continue
		var rect:=b.get_global_rect()
		live_controls[str(b.get_meta("action_id"))]={"x":rect.get_center().x,"y":rect.get_center().y,"disabled":b.disabled,"text":b.text}
	controls=retained
	JavaScriptBridge.eval("window.qinSeven=%s;" % JSON.stringify({"phase":view.get("phase","title") if not title_group.visible else "title","chapter":view.get("chapter",0),"completed":view.get("completed",[]),"modal":modal,"paused":paused,"age":phase_age,"voice":voice.status,"speaker":actor_label.text,"text":dialogue.text,"hold":seal_age,"reviewed":decree_reviewed() if modal in ["decree","hidden_decree"] else false,"controls":live_controls,"pending_reply":free_pending}),true)
