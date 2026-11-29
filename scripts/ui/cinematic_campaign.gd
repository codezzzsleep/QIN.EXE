extends Control
## Image-first cinematic presentation. No videos or shared API keys in client.
const BASE := Vector2(1440,810)
const INK := Color("#080e10")
const GOLD := Color("#dec28d")
const TEXT := Color("#eee5d3")
const MUTED := Color("#b6b4a7")
const JADE := Color("#79d5cf")
const RED := Color("#d9937f")
const SAVE_PATH := "user://cinematic_campaign_v2.json"
const STORAGE := "qin.campaign.v2"
const PRESENTATION_PATH := "user://campaign_presentation_v1.json"
const PRESENTATION_STORAGE := "qin.presentation.v1"
var core := RainAudienceCore.new()
var data: Dictionary
var view: Dictionary = {}
var saved: Dictionary = {}
var canvas: Control
var background: TextureRect
var title_group: Control
var audience: Control
var result_group: Control
var ending_group: Control
var actor: TextureRect
var actor_name: Label
var actor_office: Label
var scene_title: Label
var scene_kicker: Label
var objective: Label
var grain: Label
var outside: Label
var subtitle: Label
var speaker: Label
var subtitle_text := ""
var question_buttons: Array[Button] = []
var words: LineEdit
var submit_button: Button
var scan_button: Button
var edict_button: Button
var shade: ColorRect
var edict_modal: PanelContainer
var evidence_modal: PanelContainer
var option_buttons: Array[Button] = []
var selected := ""
var edict_detail: Label
var edict_status: Label
var seal_button: Button
var detail_rows: VBoxContainer
var result_title: Label
var result_body: Label
var result_memory: Label
var next_button: Button
var ending_title: Label
var ending_subtitle: Label
var review_rows: VBoxContainer
var curve: Control
var ending_image: TextureRect
var curve_labels: Array[Label] = []
var toast: Label
var notify_left := 0.0
var elapsed := 0.0
var typing := 0.0
var scan_left := 0.0
var seal_left := 0.0
var stamp: TextureRect
var reveal_overlay: ColorRect
var dialogue_client: ScenarioDialogueClient
var expected_revision := 0
var pending_words := ""
var active_request := 0
var last_dialogue := ""
var last_scene := -1
var muted := false
var soundtrack: ImperialSoundtrack
var music_controls: MusicControls
var music_entry: Button
var preview_context := ""
var music_owner := ""
var owner_was_paused := false
var uprising: AudioStreamPlayer
var effects: AudioStreamPlayer
var character_voice: CharacterVoice
var voice_status: Label
var voice_button: Button
var voice_enabled := true
var prologue: ComicPrologue
var presentation: Dictionary = {"schema":1,"intro_active":false,"intro_page":0,"guide_dismissed":false}
var start_button: Button
var intro_replay := false
var guide: Control
var guide_title: Label
var guide_text: Label
var guide_focus := Rect2()
@export var use_legacy_palace := false
@export var experimental_experience := false
@export var use_imperial_stage := false
@export var use_imperial_words := false
@export var use_court_presence := false
var rain_audience
var desktop_options: DesktopOptions
var options_owner := ""
var options_was_paused := false

func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios.json"))
	read_presentation()
	var font := preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	font.fallbacks = [preload("res://assets/fonts/NotoEmoji-Variable.ttf"),preload("res://assets/fonts/NotoSansSymbols2-Regular.ttf")]
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 18
	canvas = Control.new()
	canvas.size = BASE
	add_child(canvas)
	background = picture(canvas,"res://assets/cinematic/palace.jpg",Vector2.ZERO,BASE)
	background.modulate = Color(0.86,0.86,0.86)
	var wash := ColorRect.new()
	wash.color = Color(0.015,0.02,0.025,0.18)
	wash.size = BASE
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(wash)
	build_title()
	build_audience()
	build_result()
	build_ending()
	build_modals()
	reveal_overlay = ColorRect.new()
	reveal_overlay.size = BASE
	reveal_overlay.color = Color(0.08,0.65,0.62,0)
	reveal_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(reveal_overlay)
	stamp = picture(canvas,"res://assets/cinematic/imperial_seal.png",Vector2(560,205),Vector2(320,320))
	stamp.hide()
	toast = label(canvas,"",Vector2(350,100),Vector2(740,54),17,GOLD)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.hide()
	canvas.draw.connect(draw_atmosphere)
	dialogue_client = ScenarioDialogueClient.new()
	add_child(dialogue_client)
	dialogue_client.reply_ready.connect(on_model_reply)
	character_voice = CharacterVoice.new()
	add_child(character_voice)
	character_voice.state_changed.connect(on_voice_state)
	prologue = ComicPrologue.new()
	canvas.add_child(prologue)
	prologue.completed.connect(finish_prologue)
	prologue.return_requested.connect(show_title)
	prologue.panel_changed.connect(on_prologue_panel)
	prologue.sound_toggled.connect(toggle_audio)
	prologue.narration.state_changed.connect(on_voice_state)
	rain_audience = ThirdPersonPalace.new() if use_legacy_palace else CourtPresence.new() if use_court_presence else ImperialWords.new() if use_imperial_words else ImperialStage.new() if use_imperial_stage else ImperialAgency.new() if experimental_experience else CinematicPresence.new()
	canvas.add_child(rain_audience)
	rain_audience.action_requested.connect(on_rain_action)
	rain_audience.title_requested.connect(show_title)
	rain_audience.sound_requested.connect(toggle_audio)
	rain_audience.scan_requested.connect(on_rain_scan)
	rain_audience.words_requested.connect(on_rain_words)
	rain_audience.draft_requested.connect(on_rain_draft)
	rain_audience.seal_requested.connect(on_rain_seal)
	rain_audience.question_requested.connect(ask_action)
	rain_audience.advance_requested.connect(advance_action)
	rain_audience.voice.state_changed.connect(on_voice_state)
	if rain_audience is CinematicPresence:rain_audience.emperor.state_changed.connect(on_voice_state)
	core.scenario_changed.connect(on_change)
	read_save()
	if not saved.is_empty():
		button(title_group,"继续御前奏对 →",Vector2(92,688),Vector2(340,42),resume_game).name = "ContinueCampaign"
	audio_setup()
	build_music_controls()
	build_desktop_options()
	show_title()
	get_viewport().size_changed.connect(layout)
	layout()

func group(parent: Node) -> Control:
	var value := Control.new()
	value.size = BASE
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(value)
	return value

func style(bg: Color,edge: Color = Color("#655a45"),padding: int = 16) -> StyleBoxFlat:
	var value := StyleBoxFlat.new()
	value.bg_color = bg
	value.border_color = edge
	value.set_border_width_all(1)
	value.set_content_margin_all(padding)
	value.set_corner_radius_all(3)
	return value

func label(parent: Node,text: String,pos: Vector2,dimensions: Vector2,font_size: int=18,color: Color=TEXT) -> Label:
	var value := Label.new()
	value.text = text
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.add_theme_font_size_override("font_size",font_size)
	value.add_theme_color_override("font_color",color)
	parent.add_child(value)
	value.position = pos
	value.size = dimensions
	return value

func button(parent: Node,text: String,pos: Vector2,dimensions: Vector2,action: Callable,primary: bool=false) -> Button:
	var value := Button.new()
	value.text = text
	value.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	value.add_theme_font_size_override("font_size",17)
	value.add_theme_color_override("font_color",INK if primary else TEXT)
	value.add_theme_color_override("font_hover_color",INK if primary else GOLD)
	value.add_theme_stylebox_override("normal",style(GOLD if primary else Color(0.025,0.055,0.065,0.88),Color("#655a45"),7))
	value.add_theme_stylebox_override("hover",style(GOLD.lightened(0.12) if primary else Color("#203837"),JADE,7))
	value.add_theme_stylebox_override("pressed",style(Color("#9d885e"),GOLD,7))
	value.add_theme_stylebox_override("disabled",style(Color("#151c1d"),Color("#586264"),7))
	parent.add_child(value)
	value.position = pos
	value.size = dimensions
	value.pressed.connect(func(): play("res://assets/audio/sfx_click.wav"); action.call())
	return value

func picture(parent: Node,path: String,pos: Vector2,dimensions: Vector2) -> TextureRect:
	var value := TextureRect.new()
	value.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	value.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(path):
		value.texture = load(path)
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(value)
	value.position = pos
	value.size = dimensions
	return value

func panel(parent: Node,pos: Vector2,dimensions: Vector2) -> PanelContainer:
	var value := PanelContainer.new()
	value.add_theme_stylebox_override("panel",style(Color(0.025,0.045,0.05,0.96)))
	parent.add_child(value)
	value.position = pos
	value.size = dimensions
	return value

func build_title() -> void:
	title_group = group(canvas)
	label(title_group,"望 秦 社    /    架 空 历 史",Vector2(92,92),Vector2(600,32),17,JADE)
	label(title_group,"大秦 · 2076",Vector2(88,175),Vector2(950,106),76)
	label(title_group,"天下，等你一句话",Vector2(95,294),Vector2(900,65),35,GOLD)
	label(title_group,str(data["premise"]),Vector2(95,392),Vector2(715,110),24)
	label(title_group,"一份军报，两种真相。\n你开口之后，有人的命运会改变。",Vector2(95,524),Vector2(750,70),21,TEXT)
	start_button = button(title_group,"开始故事 · 序章入殿 →",Vector2(92,630),Vector2(340,48),begin_prologue,true)
	start_button.name = "StartCampaign"
	button(title_group,"军粮首章",Vector2(465,637),Vector2(175,38),func(): get_tree().change_scene_to_file("res://scenes/imperial_chapter.tscn"))
	button(title_group,"旧版沙盘",Vector2(660,637),Vector2(175,38),func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	button(title_group,"故事前情",Vector2(855,637),Vector2(175,38),replay_prologue).name = "ReplayPrologue"
	label(title_group,"对白自然接续，你可以随时打断、查证、下令。",Vector2(465,693),Vector2(850,34),18,GOLD)
	label(title_group,"人物配音  ·  亲自问话  ·  你的命令，当场见效",Vector2(95,742),Vector2(1140,32),15,MUTED)

func build_audience() -> void:
	audience = group(canvas)
	label(audience,"大秦 · 2076",Vector2(42,28),Vector2(300,40),27,GOLD)
	scene_title = label(audience,"",Vector2(390,34),Vector2(690,34),22)
	grain = label(audience,"",Vector2(1100,32),Vector2(300,32),17,GOLD)
	button(audience,"御座",Vector2(1300,78),Vector2(96,34),show_title)
	button(audience,"声音",Vector2(1190,78),Vector2(96,34),toggle_audio)
	scene_kicker = label(audience,"",Vector2(48,135),Vector2(360,70),26,GOLD)
	objective = label(audience,"",Vector2(48,217),Vector2(315,116),18,MUTED)
	actor = picture(audience,"res://assets/cinematic/zhao_ming.jpg",Vector2(420,75),Vector2(610,660))
	actor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/cinematic_portrait.gdshader")
	actor.material = material
	actor_name = label(audience,"",Vector2(1040,166),Vector2(360,60),36)
	actor_office = label(audience,"",Vector2(1042,225),Vector2(340,35),17,JADE)
	scan_button = button(audience,"启 2076 视界\n本幕可用一次",Vector2(1155,291),Vector2(238,68),scan_action)
	scan_button.name = "ScanCampaign"
	edict_button = button(audience,"展诏 · 由朕裁决 →",Vector2(1155,378),Vector2(238,61),open_edict,true)
	edict_button.name = "OpenCampaignEdict"
	button(audience,"案卷 · 已取得的证据",Vector2(1155,459),Vector2(238,42),open_evidence).name = "CampaignEvidence"
	outside = label(audience,"",Vector2(42,610),Vector2(240,72),17,MUTED)
	var guide_panel := panel(audience,Vector2(42,355),Vector2(247,140))
	guide_panel.add_theme_stylebox_override("panel",style(Color(0.025,0.045,0.05,0.96),Color("#655a45"),0))
	guide = group(guide_panel)
	guide.custom_minimum_size = Vector2(245,138)
	guide_title = label(guide,"",Vector2(12,8),Vector2(220,27),17,GOLD)
	guide_text = label(guide,"",Vector2(12,41),Vector2(220,66),16)
	button(guide,"收起引导",Vector2(112,105),Vector2(116,29),dismiss_guide).add_theme_font_size_override("font_size",14)
	var subtitle_panel := panel(audience,Vector2(300,494),Vector2(830,193))
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.add_theme_stylebox_override("panel",style(Color(0.02,0.03,0.035,0.91),Color("#6a5a40"),0))
	speaker = label(subtitle_panel,"",Vector2.ZERO,Vector2(1,1))
	# Child labels are positioned under a free-layout Control inside the panel.
	subtitle_panel.remove_child(speaker)
	speaker.queue_free()
	var body := group(subtitle_panel)
	body.custom_minimum_size = Vector2(830,193)
	speaker = label(body,"",Vector2(22,17),Vector2(470,28),17,JADE)
	voice_status = label(body,"",Vector2(560,17),Vector2(245,28),16,JADE)
	voice_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	subtitle = label(body,"",Vector2(22,55),Vector2(785,114),24,TEXT)
	button(audience,"重听台词",Vector2(1155,518),Vector2(112,36),replay_voice).name = "ReplayVoice"
	voice_button = button(audience,"配音 开",Vector2(1280,518),Vector2(112,36),toggle_voice)
	voice_button.name = "ToggleVoice"
	for i in range(3):
		var index := i
		var b := button(audience,"",Vector2(300+i*280,707),Vector2(270,40),func(): ask_action(index))
		b.add_theme_font_size_override("font_size",14)
		b.name = "CampaignQuestion"+str(i)
		question_buttons.append(b)
	words = LineEdit.new()
	words.placeholder_text = "亲自质询，或追问奏报中的凭据…"
	words.max_length = 400
	words.add_theme_font_size_override("font_size",17)
	words.add_theme_stylebox_override("normal",style(Color("#101d20"),Color("#655a45"),7))
	words.add_theme_stylebox_override("focus",style(Color("#101d20"),JADE,7))
	audience.add_child(words)
	words.position = Vector2(300,758)
	words.size = Vector2(680,40)
	words.text_submitted.connect(func(_text: String): submit_words())
	submit_button = button(audience,"朕问",Vector2(995,758),Vector2(135,40),submit_words)
	submit_button.name = "CampaignSubmit"

func build_result() -> void:
	result_group = group(canvas)
	var dark := ColorRect.new()
	dark.color = Color(0,0,0,0.7)
	dark.size = BASE
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_group.add_child(dark)
	label(result_group,"实 战 验 真",Vector2(145,130),Vector2(1150,60),22,JADE)
	result_title = label(result_group,"",Vector2(140,218),Vector2(1160,85),46,GOLD)
	result_body = label(result_group,"",Vector2(145,327),Vector2(1100,130),29)
	result_memory = label(result_group,"",Vector2(145,505),Vector2(1100,110),22,MUTED)
	next_button = button(result_group,"继续下一幕 →",Vector2(930,700),Vector2(365,52),advance_action,true)
	next_button.name = "CampaignAdvance"

func build_ending() -> void:
	ending_group = group(canvas)
	ending_image = picture(ending_group,"res://assets/textures/ending_victory.jpg",Vector2.ZERO,BASE)
	ending_image.modulate = Color(0.4,0.4,0.4)
	label(ending_group,"御 案 之 后    /    真 相 初 见",Vector2(58,40),Vector2(1100,38),18,JADE)
	ending_title = label(ending_group,"",Vector2(55,98),Vector2(1250,80),53,GOLD)
	ending_subtitle = label(ending_group,"",Vector2(60,194),Vector2(1270,83),21)
	label(ending_group,"真实支持 · 此刻揭晓",Vector2(60,314),Vector2(560,35),23,GOLD)
	curve = Control.new()
	curve.position = Vector2(60,366)
	curve.size = Vector2(555,275)
	curve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ending_group.add_child(curve)
	curve.draw.connect(draw_curve)
	for i in range(5):
		var l := label(ending_group,"",Vector2(66+i*121,650),Vector2(112,55),15,MUTED)
		curve_labels.append(l)
	label(ending_group,"逐幕识人 · 你的诏令留下了什么",Vector2(677,314),Vector2(690,38),23,GOLD)
	var p := panel(ending_group,Vector2(670,365),Vector2(710,345))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	review_rows = VBoxContainer.new()
	review_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	review_rows.add_theme_constant_override("separation",12)
	scroll.add_child(review_rows)
	button(ending_group,"再作一次不同的决定 →",Vector2(670,740),Vector2(390,48),start_game,true).name = "ReplayCampaign"
	button(ending_group,"返回御座",Vector2(1080,740),Vector2(300,48),show_title)

func build_modals() -> void:
	shade = ColorRect.new()
	shade.color = Color(0,0,0,0.85)
	shade.size = BASE
	canvas.add_child(shade)
	edict_modal = panel(canvas,Vector2(245,72),Vector2(950,680))
	var b := group(edict_modal)
	b.custom_minimum_size = Vector2(918,648)
	var texture := picture(b,"res://assets/cinematic/edic_scroll.jpg",Vector2.ZERO,Vector2(918,648))
	texture.modulate = Color(0.24,0.24,0.24)
	label(b,"制 曰",Vector2(25,10),Vector2(870,58),37,GOLD)
	label(b,"听过奏报，仍由你决定。先检视，再盖玺。",Vector2(25,76),Vector2(870,35),18,MUTED)
	for i in range(3):
		var index := i
		var opt := button(b,"",Vector2(25,131+i*77),Vector2(866,62),func(): select_option(index))
		opt.add_theme_font_size_override("font_size",19)
		opt.name = "CampaignChoice"+str(i)
		option_buttons.append(opt)
	edict_detail = label(b,"",Vector2(25,373),Vector2(870,85),19,TEXT)
	edict_status = label(b,"",Vector2(25,467),Vector2(870,70),18,JADE)
	button(b,"返回质询",Vector2(25,570),Vector2(240,48),close_modals)
	seal_button = button(b,"检视草案 →",Vector2(420,570),Vector2(470,48),seal_action,true)
	seal_button.name = "CampaignSeal"
	evidence_modal = panel(canvas,Vector2(300,125),Vector2(840,570))
	var eb := group(evidence_modal)
	eb.custom_minimum_size = Vector2(808,538)
	label(eb,"御前案卷 · 只存已取得的凭据",Vector2(20,12),Vector2(760,48),25,GOLD)
	var scroll := ScrollContainer.new()
	eb.add_child(scroll)
	scroll.position = Vector2(20,80)
	scroll.size = Vector2(765,367)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_rows = VBoxContainer.new()
	detail_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_rows.add_theme_constant_override("separation",14)
	scroll.add_child(detail_rows)
	button(eb,"收起案卷",Vector2(492,467),Vector2(290,48),close_modals)
	close_modals()

func layout() -> void:
	var size := get_viewport_rect().size
	var factor := minf(size.x/BASE.x,size.y/BASE.y)
	canvas.scale = Vector2.ONE*factor
	canvas.position = (size-BASE*factor)*0.5

func _process(delta: float) -> void:
	sync_soundtrack()
	elapsed += delta
	if not view.is_empty() and audience.visible:
		actor.position.y = 75+sin(elapsed*1.4)*2.2
		if subtitle.visible_characters >= 0:
			typing += delta*42
			subtitle.visible_characters = mini(int(typing),subtitle_text.length())
	if scan_left > 0:
		scan_left = maxf(0,scan_left-delta)
		actor.material.set_shader_parameter("scan_strength",minf(1.0,scan_left))
		actor.material.set_shader_parameter("scan_y",1.0-fmod(scan_left/2.6,1.0))
		reveal_overlay.color.a = minf(0.14,scan_left*0.12)
	elif is_instance_valid(reveal_overlay):
		reveal_overlay.color.a = 0
	if seal_left > 0:
		seal_left = maxf(0,seal_left-delta)
		stamp.visible = seal_left > 0
		canvas.position.x += sin(elapsed*80)*seal_left*0.4
		if seal_left == 0:
			layout()
	if notify_left > 0:
		notify_left -= delta
		toast.visible = notify_left > 0
	canvas.queue_redraw()
	if ending_group.visible:
		curve.queue_redraw()

func show_title() -> void:
	if is_instance_valid(desktop_options) and desktop_options.visible:close_desktop_options()
	if is_instance_valid(music_controls) and music_controls.visible:close_music_controls()
	cancel_dialogue()
	if is_instance_valid(rain_audience):
		rain_audience.close()
	if is_instance_valid(prologue):
		prologue.close()
	if is_instance_valid(character_voice):
		character_voice.stop()
	close_modals()
	title_group.show()
	audience.hide()
	result_group.hide()
	ending_group.hide()
	background.texture = load("res://assets/presence/presence.jpg") if ResourceLoader.exists("res://assets/presence/presence.jpg") else load("res://assets/cinematic/palace.jpg")
	start_button.text = "继续序章 →" if presentation.get("intro_active",false) else "开始故事 · 序章入殿 →"
	if not saved.is_empty() and not title_group.has_node("ContinueCampaign"):
		button(title_group,"继续御前奏对 →",Vector2(92,688),Vector2(340,42),resume_game).name = "ContinueCampaign"

func begin_prologue() -> void:
	open_prologue(false,int(presentation.get("intro_page",0)) if presentation.get("intro_active",false) else 0)

func replay_prologue() -> void:
	open_prologue(true,0)

func open_prologue(replay: bool, page: int) -> void:
	if is_instance_valid(soundtrack):soundtrack.unlock()
	cancel_dialogue()
	rain_audience.close()
	character_voice.stop()
	close_modals()
	title_group.hide()
	audience.hide()
	result_group.hide()
	ending_group.hide()
	intro_replay = replay
	prologue.narration.set_enabled(voice_enabled)
	prologue.set_muted(muted)
	prologue.open(page,replay)

func on_prologue_panel(page: int) -> void:
	if not intro_replay:
		presentation["intro_active"] = true
		presentation["intro_page"] = page
		write_presentation()

func finish_prologue() -> void:
	if intro_replay:
		show_title()
		return
	presentation["intro_active"] = false
	presentation["intro_page"] = 0
	presentation["guide_dismissed"] = false
	write_presentation()
	start_game()

func start_game() -> void:
	if is_instance_valid(soundtrack):soundtrack.unlock()
	cancel_dialogue()
	prologue.close()
	rain_audience.close()
	rain_audience.reset_navigation()
	last_scene = -1
	last_dialogue = ""
	core.start(data)
	title_group.hide()
	play("res://assets/audio/sfx_turn_chime.wav")

func resume_game() -> void:
	if is_instance_valid(soundtrack):soundtrack.unlock()
	prologue.close()
	last_dialogue = ""
	if not core.restore(data,saved):
		notify("上次记录不完整，保留旧记录并开启新局。")
		start_game()
		return
	title_group.hide()

func on_change(value: Dictionary) -> void:
	view = value
	save_game()
	refresh()

func refresh() -> void:
	if view["phase"] != "ending":
		title_group.hide()
		audience.hide()
		result_group.hide()
		ending_group.hide()
		character_voice.stop()
		close_modals()
		rain_audience.render(view,core)
		return
	rain_audience.close()
	var scene := core.current_scene()
	var npc: Dictionary = data["actors"][scene["actor"]]
	audience.visible = view["phase"] == "audience"
	result_group.visible = view["phase"] == "result"
	ending_group.visible = view["phase"] == "ending"
	title_group.hide()
	if int(view["scene_index"]) != last_scene:
		last_scene = int(view["scene_index"])
		selected = ""
		if ResourceLoader.exists(npc["portrait"]):
			actor.texture = load(npc["portrait"])
		actor.modulate.a = 0.1
		create_tween().tween_property(actor,"modulate:a",1.0,0.45)
	scene_title.text = scene["title"]
	scene_kicker.text = scene["kicker"]
	objective.text = "此幕之问\n"+str(npc["motive"])+"\n\n你可以相信，也可以追问。"
	grain.text = "国库现存 %d 石" % int(view["grain"])
	actor_name.text = npc["name"]
	actor_office.text = npc["office"]
	outside.text = {"steady":"殿外 · 炊烟未断","strained":"殿外 · 门扉渐闭","unrest":"殿外 · 鼓声逼近"}[view["atmosphere"]]
	for i in range(3):
		var q: Dictionary = scene["questions"][i]
		question_buttons[i].text = ("✓ " if view["asked"].has(q["id"]) else "")+str(q["label"])
	scan_button.disabled = view["scan_used"].has(scene["id"])
	scan_button.text = "2076 视界 · 已用\n本幕仍可继续查证" if scan_button.disabled else "启 2076 视界\n本幕可用一次"
	var dialogue: Array = view["dialogue"]
	var message: Dictionary = dialogue[-1]
	var signature := str(view["scene_index"])+str(message)
	if signature != last_dialogue:
		last_dialogue = signature
		speaker.text = message["speaker"]
		subtitle_text = message["text"]
		subtitle.text = subtitle_text
		typing = 0
		subtitle.visible_characters = 0
		if view["phase"] == "audience":
			speak_current()
	if view["phase"] != "audience" and is_instance_valid(character_voice):
		character_voice.stop()
	if view["phase"] == "result":
		background.texture = load(scene["background"])
		var event: Dictionary = view["history"][-1]
		result_title.text = event["choice"]
		result_body.text = event["result"]
		result_memory.text = str(event["memory"])+"\n本幕已耗 %d 石 · 国库余 %d 石" % [int(event["cost"]),int(view["grain"])]
		next_button.text = "揭晓帝国的终局 →" if int(view["scene_index"]) == 3 else "下一幕奏报 →"
	elif view["phase"] == "audience" and ResourceLoader.exists("res://assets/cinematic/palace.jpg"):
		background.texture = load("res://assets/cinematic/palace.jpg")
	elif view["phase"] == "ending":
		refresh_ending()
	if is_instance_valid(uprising):
		uprising.volume_db = -16 if view["atmosphere"] == "unrest" else -28 if view["atmosphere"] == "strained" else -60
	refresh_guide()

func on_rain_action(index: int, revision: int) -> void:
	cancel_dialogue()
	var result := core.act(index,revision)
	if not result["ok"]: notify(result["error"])

func on_rain_scan() -> void:
	cancel_dialogue()
	var result := core.scan()
	if result["ok"]:
		rain_audience.say_reply("terminal",str(result["reply"]))
	else:
		notify(result["error"])

func on_rain_words(text: String) -> void:
	cancel_dialogue()
	if use_imperial_words:
		if rain_audience.offer_words(text):return
		# Unmatched conversation never runs the old keyword-to-action shortcut.
		request_free_words(text,str(core.current_beat()["text"]) if core.active() else "陛下，臣不能替尚未查明的事作保。请追问眼前的奏报、证据与代价；涉及执行，仍须由您展诏盖玺。")
		return
	var result := core.local_reply(text)
	if not result.get("ok",false):
		notify(result.get("error","请继续眼前的质询。"))
	elif result.get("open_edict",false):
		rain_audience.open_decree()
	elif result.get("free",false):
		request_free_words(text,str(result["reply"]))
	elif result.has("reply"):
		rain_audience.say_reply("terminal" if result.has("verdict") else str(core.current_beat()["actor"] if core.active() else core.current_scene()["actor"]),str(result["reply"]))

func request_free_words(text: String,fallback: String) -> void:
	expected_revision = int(view["revision"])
	pending_words = text
	if rain_audience.has_method("set_reply_pending"):rain_audience.set_reply_pending(true)
	active_request = dialogue_client.request_reply(text,core.dialogue_context(),fallback)

func on_rain_draft(choice_id: String) -> void:
	cancel_dialogue()
	var result := core.propose(choice_id)
	if not result["ok"]: notify(result["error"])
	else: rain_audience.open_decree()

func on_rain_seal(operation_id: String, revision: int) -> void:
	cancel_dialogue()
	var result := core.confirm(operation_id,revision)
	if not result["ok"]: notify(result["error"])
	elif not result.get("replayed",false): play("res://assets/audio/sfx_strike.wav")

func refresh_guide() -> void:
	guide.get_parent().visible = view.get("phase","") == "audience" and int(view.get("scene_index",-1)) == 0 and not presentation.get("guide_dismissed",false)
	guide_focus = Rect2()
	if not guide.get_parent().visible:
		return
	objective.text = "眼前的事\n赵明要三百石粮出征。\n你要判断：粮能不能送到？"
	var known: Array = view["known"]
	if not known.has("west_receipt"):
		guide_title.text = "第一问 · 问清来处"
		guide_text.text = "先听完奏报。\n点第一句：九成从何而来？"
		guide_focus = Rect2(298,705,274,44)
	elif not known.has("west_road"):
		guide_title.text = "第二问 · 对照新路"
		guide_text.text = "旧表不是今日实测。\n点第二句，呈上新路报。"
		guide_focus = Rect2(578,705,274,44)
	else:
		guide_title.text = "由你裁决 · 展诏"
		guide_text.text = "新路报已经查明。\n展诏看代价，想好再盖玺。"
		guide_focus = Rect2(1153,376,242,65)

func dismiss_guide() -> void:
	presentation["guide_dismissed"] = true
	write_presentation()
	refresh_guide()

func ask_action(index: int) -> void:
	cancel_dialogue()
	var result := core.ask(str(core.current_scene()["questions"][index]["id"]))
	if not result["ok"]:
		notify(result["error"])

func scan_action() -> void:
	cancel_dialogue()
	var result := core.scan()
	if not result["ok"]:
		notify(result["error"])
		return
	scan_left = 3.0
	notify(result["verdict"])
	play("res://assets/audio/sfx_event.wav")

func open_edict() -> void:
	cancel_dialogue()
	character_voice.stop()
	if view.get("phase","") != "audience":
		return
	shade.show()
	edict_modal.show()
	evidence_modal.hide()
	update_edict()

func select_option(index: int) -> void:
	selected = str(core.current_scene()["choices"][index]["id"])
	update_edict()

func update_edict() -> void:
	var options: Array = core.current_scene()["choices"]
	if selected.is_empty():
		selected = options[0]["id"]
	for i in range(3):
		var option: Dictionary = options[i]
		var assessment := core.assess(str(option["id"]))
		option_buttons[i].text = ("● " if selected == option["id"] else "○ ")+str(option["label"])+"    ·    %d 石" % int(option["cost"])
		option_buttons[i].modulate = GOLD if selected == option["id"] else Color.WHITE
		option_buttons[i].tooltip_text = "\n".join(assessment["errors"]) if not assessment["ok"] else str(option["description"])
	var option := core.choice(selected)
	var assessed := core.assess(selected)
	edict_detail.text = str(option["description"])+"\n承办：%s · 本次耗 %d 石，余粮 %d 石。" % [data["actors"][core.current_scene()["actor"]]["name"] if selected != "delegate" else "2076",int(assessed["cost"]),int(assessed["remaining"])]
	edict_status.text = "\n".join(assessed["errors"]) if not assessed["ok"] else "盖玺前不扣粮。你可以返回质询，新的证词会要求重新检视。"
	if assessed["promise"]:
		edict_status.text = "此诏承诺下一幕停征、另还 160 石种粮。答应尚未兑现。"
	elif assessed["breaks_promise"]:
		edict_status.text = "此举将违背已盖玺的停征承诺，地方与人物会记住。"
	elif option.get("transfer",false) and assessed["ok"]:
		edict_status.text = "永久授权后，人类签署不再必要，撤回由终端判定。"
	edict_status.add_theme_color_override("font_color",JADE if assessed["ok"] and not assessed["breaks_promise"] and not option.get("transfer",false) else RED)
	seal_button.disabled = not assessed["ok"]
	var draft: Dictionary = view.get("draft",{})
	seal_button.text = "盖玺 · 正式颁布" if not draft.is_empty() and draft["choice"] == selected and int(draft["revision"]) == int(view["revision"]) else "检视草案 →"

func seal_action() -> void:
	var draft: Dictionary = view.get("draft",{})
	if draft.is_empty() or draft["choice"] != selected or int(draft["revision"]) != int(view["revision"]):
		var result := core.propose(selected)
		if not result["ok"]:
			notify(result["error"])
		else:
			update_edict()
		return
	var result := core.confirm(str(draft["id"]),int(draft["revision"]))
	if not result["ok"]:
		notify(result["error"])
		return
	close_modals()
	stamp.show()
	seal_left = 0.8
	play("res://assets/audio/sfx_strike.wav")

func advance_action() -> void:
	cancel_dialogue()
	var result := core.advance()
	if not result["ok"]:
		notify(result["error"])
	else:
		play("res://assets/audio/sfx_turn_chime.wav")

func open_evidence() -> void:
	cancel_dialogue()
	character_voice.stop()
	for child in detail_rows.get_children():
		detail_rows.remove_child(child)
		child.queue_free()
	var scene := core.current_scene()
	for id in view["known"]:
		var ev: Dictionary = scene["evidence"][id]
		var caption := label(detail_rows,str(ev["title"])+"  /  "+str(ev["source"]),Vector2.ZERO,Vector2(700,35),19,GOLD)
		caption.custom_minimum_size = Vector2(700,35)
		var text := label(detail_rows,str(ev["text"]),Vector2.ZERO,Vector2(700,65),18)
		text.custom_minimum_size = Vector2(700,65)
		var evidence_id := str(id)
		var b := button(detail_rows,"出示这份凭据 →",Vector2.ZERO,Vector2(700,36),func(): close_modals(); core.present(evidence_id))
		b.custom_minimum_size = Vector2(700,36)
	shade.show()
	evidence_modal.show()
	edict_modal.hide()

func close_modals() -> void:
	if is_instance_valid(shade):
		shade.hide()
	if is_instance_valid(edict_modal):
		edict_modal.hide()
	if is_instance_valid(evidence_modal):
		evidence_modal.hide()
	if is_instance_valid(toast):
		toast.position.y = 84

func submit_words() -> void:
	cancel_dialogue()
	character_voice.stop()
	var text := words.text.strip_edges()
	var result := core.local_reply(text)
	if not result.get("ok",false):
		notify(result.get("error","请先写下质询。"))
		return
	words.clear()
	if result.get("open_edict",false):
		open_edict()
	elif result.get("free",false):
		expected_revision = int(view["revision"])
		pending_words = text
		submit_button.text = "收回质询"
		active_request = dialogue_client.request_reply(text,core.dialogue_context(),str(result["reply"]))
		notify("奏对正在组织，你仍可继续查证或收回质询。")

func on_model_reply(id: int,reply: String,_source: String) -> void:
	if id != active_request:
		return
	active_request = 0
	submit_button.text = "朕问"
	if rain_audience.has_method("set_reply_pending"):rain_audience.set_reply_pending(false)
	if not core.record_reply(pending_words,reply,expected_revision):return
	if rain_audience.visible:
		rain_audience.say_reply(str(core.current_beat()["actor"] if core.active() else core.current_scene()["actor"]),reply)

func cancel_dialogue() -> void:
	if is_instance_valid(dialogue_client):
		dialogue_client.cancel()
	active_request = 0
	if is_instance_valid(rain_audience) and rain_audience.has_method("set_reply_pending"):rain_audience.set_reply_pending(false)
	if is_instance_valid(submit_button):
		submit_button.text = "朕问"

func notify(text: String) -> void:
	if is_instance_valid(rain_audience) and rain_audience.visible:
		rain_audience.show_message(text)
		return
	toast.text = text
	toast.show()
	notify_left = 3.0

func read_save() -> void:
	if FileAccess.file_exists(campaign_path()):
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(campaign_path()))
		if value is Dictionary:
			saved = value
	if OS.has_feature("web"):
		var text: Variant = JavaScriptBridge.eval("(()=>{try{return localStorage.getItem(%s)||'';}catch(e){return '';}})()" % JSON.stringify(campaign_storage()),true)
		if text is String and not text.is_empty():
			var value: Variant = JSON.parse_string(text)
			if value is Dictionary and float(value.get("_saved_at",0)) >= float(saved.get("_saved_at",0)):
				saved = value

func read_presentation() -> void:
	var raw := FileAccess.get_file_as_string(presentation_path()) if FileAccess.file_exists(presentation_path()) else ""
	var local: Variant = JSON.parse_string(raw) if not raw.is_empty() else null
	if local is Dictionary and local.get("schema") == 1:
		presentation.merge(local,true)
	if OS.has_feature("web"):
		var browser: Variant = JavaScriptBridge.eval("(()=>{try{return localStorage.getItem(%s)||'';}catch(e){return '';}})()" % JSON.stringify(presentation_storage()),true)
		if browser is String and not browser.is_empty():
			var value: Variant = JSON.parse_string(browser)
			if value is Dictionary and value.get("schema") == 1 and float(value.get("_saved_at",0)) >= float(presentation.get("_saved_at",0)):
				presentation.merge(value,true)

func write_presentation() -> void:
	presentation["_saved_at"] = Time.get_unix_time_from_system()
	var serialized := JSON.stringify(presentation)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(()=>{try{localStorage.setItem(%s,%s);}catch(e){}})()" % [JSON.stringify(presentation_storage()),JSON.stringify(serialized)],true)
	var file := FileAccess.open(presentation_path()+".tmp",FileAccess.WRITE)
	if file:
		file.store_string(serialized)
		file.close()
		DirAccess.rename_absolute(presentation_path()+".tmp",presentation_path())

func save_game() -> void:
	saved = core.export_save()
	saved["_saved_at"] = Time.get_unix_time_from_system()
	var serialized := JSON.stringify(saved)
	if OS.has_feature("web"):
		var ok: Variant = JavaScriptBridge.eval("(()=>{try{localStorage.setItem(%s,%s);return true;}catch(e){return false;}})()" % [JSON.stringify(campaign_storage()),JSON.stringify(serialized)],true)
		if not ok:
			notify("浏览器不允许即时存档，请开启站点存储后再刷新。")
	var file := FileAccess.open(campaign_path()+".tmp",FileAccess.WRITE)
	if file:
		file.store_string(serialized)
		file.close()
		DirAccess.rename_absolute(campaign_path()+".tmp",campaign_path())

func campaign_path() -> String:
	return "user://agency_campaign_v2.json" if experimental_experience else SAVE_PATH

func campaign_storage() -> String:
	return "qin.agency.campaign.v2" if experimental_experience else STORAGE

func presentation_path() -> String:
	return "user://agency_presentation_v1.json" if experimental_experience else PRESENTATION_PATH

func presentation_storage() -> String:
	return "qin.agency.presentation.v1" if experimental_experience else PRESENTATION_STORAGE

func refresh_ending() -> void:
	var ending: Dictionary = view["ending"]
	ending_title.text = str(ending["title"])+" · "+str(ending["subtitle"])
	ending_subtitle.text = ending["text"]
	if ResourceLoader.exists(ending["image"]):
		ending_image.texture = load(ending["image"])
	for child in review_rows.get_children():
		review_rows.remove_child(child)
		child.queue_free()
	for entry in ending["review"]:
		var h := label(review_rows,str(entry["title"])+"  ·  "+str(entry["choice"]),Vector2.ZERO,Vector2(650,62),19,GOLD)
		h.custom_minimum_size = Vector2(650,62)
		var t := label(review_rows,str(entry["truth"])+"\n"+str(entry["memory"])+"\n支持变化：%d → %d" % [int(entry["before"]),int(entry["after"])] ,Vector2.ZERO,Vector2(650,135),17)
		t.custom_minimum_size = Vector2(650,135)
	for i in range(5):
		curve_labels[i].text = ["登基","西域","南亚","大泽乡","欧罗巴"][i]+"\n"+str(int(ending["curve"][i]))
	curve.queue_redraw()
	play("res://assets/audio/sfx_victory.wav" if ending["code"] == "guardian" else "res://assets/audio/sfx_defeat.wav")

func draw_curve() -> void:
	if view.get("phase","") != "ending":
		return
	for i in range(5):
		var y := 15+i*57.5
		curve.draw_line(Vector2(20,y),Vector2(530,y),Color(1,1,1,0.1))
	var points := PackedVector2Array()
	var values: Array = view["ending"]["curve"]
	for i in range(values.size()):
		points.append(Vector2(20+i*125,245-float(values[i])*2.2))
	curve.draw_polyline(points,GOLD,3.0,true)
	for p in points:
		curve.draw_circle(p,5,JADE)

func draw_atmosphere() -> void:
	if not audience.visible:
		return
	var atmosphere: String = view.get("atmosphere","steady")
	var energy := 1.0 if atmosphere == "steady" else 0.6 if atmosphere == "strained" else 0.26
	# Bronze tripod and a living flame replace a numeric support HUD.
	canvas.draw_circle(Vector2(142,520),62,Color(0.7,0.34,0.11,0.05*energy))
	canvas.draw_arc(Vector2(142,528),42,0,PI,25,Color("#8c6d3e"),9.0)
	for x in [108,142,176]:
		canvas.draw_line(Vector2(x,536),Vector2(x-8,579),Color("#8c6d3e"),7)
	for i in range(9):
		var pos := Vector2(142+sin(elapsed*2+i*1.5)*18*energy,515-float(i)*5*energy)
		canvas.draw_circle(pos,(14-i)*energy,Color(0.95,0.48+float(i)*0.025,0.13,0.1))
	if atmosphere == "unrest":
		canvas.draw_rect(Rect2(0,0,BASE.x,6),Color(0.55,0.08,0.04,0.3+sin(elapsed*3)*0.1))
	if scan_left > 0:
		var points := PackedVector2Array()
		for i in range(90):
			var x := 460+float(i)*6
			var pulse := sin(float(i)*0.6+elapsed*12)*4+exp(-pow(fmod(float(i)+elapsed*25,30)-14,2))*30
			points.append(Vector2(x,465-pulse))
		canvas.draw_polyline(points,JADE,1.5,true)
	if guide_focus.has_area() and not shade.visible:
		canvas.draw_rect(guide_focus,Color(0.85,0.72,0.46,0.5+sin(elapsed*3)*0.25),false,2.0)

func audio_setup() -> void:
	soundtrack=ImperialSoundtrack.new()
	soundtrack.settings_namespace="agency" if experimental_experience else ""
	add_child(soundtrack)
	if DisplayServer.get_name() == "headless":
		return
	uprising = AudioStreamPlayer.new()
	uprising.stream = preload("res://assets/audio/sfx_uprising_loop.wav")
	uprising.volume_db = -60
	add_child(uprising)
	uprising.finished.connect(func(): if not muted: uprising.play())
	uprising.play()
	effects = AudioStreamPlayer.new()
	effects.volume_db = -14
	add_child(effects)

func play(path: String) -> void:
	if muted or not is_instance_valid(effects):
		return
	effects.stream = load(path)
	effects.play()

func toggle_audio() -> void:
	muted = not muted
	for player in [uprising,effects]:
		if is_instance_valid(player):
			player.stream_paused = muted
	if is_instance_valid(character_voice):
		character_voice.mute(muted)
	if is_instance_valid(prologue):
		prologue.set_muted(muted)
	if is_instance_valid(rain_audience):
		rain_audience.set_muted(muted)
	if is_instance_valid(soundtrack):soundtrack.set_muted(muted)
	notify("殿内声音已关闭" if muted else "殿内声音已开启")

func speak_current() -> void:
	if not is_instance_valid(character_voice) or view.get("phase","") != "audience":
		return
	var message: Dictionary = view["dialogue"][-1]
	var actor_id: String = "terminal" if str(message["speaker"]).begins_with("2076") else str(core.current_scene()["actor"])
	character_voice.say(actor_id,str(message["text"]))

func replay_voice() -> void:
	speak_current()

func toggle_voice() -> void:
	voice_enabled = not voice_enabled
	character_voice.set_enabled(voice_enabled)
	voice_button.text = "配音 开" if voice_enabled else "配音 关"
	if voice_enabled:
		speak_current()
	else:
		voice_status.text = "配音已关闭"

func on_voice_state(status: String) -> void:
	if not is_instance_valid(voice_status):
		return
	voice_status.text = {"playing":"人物配音中","loading":"配音准备中","muted":"声音已静音","unavailable":"当前配音暂不可用","idle":""}.get(status,"")

func sync_soundtrack() -> void:
	if not is_instance_valid(soundtrack):return
	if is_instance_valid(music_controls) and music_controls.visible:
		if music_owner=="prologue" and prologue.visible and not prologue.paused:prologue.toggle_pause()
		elif music_owner=="audience" and rain_audience.visible and not rain_audience.paused:rain_audience.toggle_pause()
	var voices: Array=[character_voice,prologue.narration,rain_audience.voice]
	if rain_audience is CinematicPresence:voices.append(rain_audience.emperor)
	var speaking_now:=false
	for channel in voices:
		if is_instance_valid(channel) and is_instance_valid(channel.player) and channel.player.playing and not channel.player.stream_paused:
			speaking_now=true
	soundtrack.set_speaking(speaking_now)
	var scene_paused: bool=(prologue.visible and prologue.paused) or (rain_audience.visible and rain_audience.paused)
	soundtrack.set_paused(scene_paused and not music_controls.visible)
	for player in [uprising,effects]:
		if is_instance_valid(player):player.stream_paused=muted or scene_paused
	var context: String="court"
	if rain_audience.visible and (rain_audience.paper.visible or view.get("phase","")=="result"):context="command"
	elif ending_group.visible and view.get("ending",{}).get("code","")=="guardian":context="command"
	if not preview_context.is_empty():context=preview_context
	soundtrack.set_context(context)
	if OS.has_feature("web") and is_instance_valid(music_controls):
		JavaScriptBridge.eval("window.qinMusicControls=%s;" % JSON.stringify({"visible":music_controls.visible,"preview":preview_context,"owner":music_owner,"owner_was_paused":owner_was_paused}),true)

func build_music_controls() -> void:
	music_entry=button(canvas,"音乐",Vector2(871,29),Vector2(108,38),open_music_controls)
	music_entry.name="OpenMusic"
	music_entry.z_index=20
	music_controls=MusicControls.new()
	music_controls.z_index=21
	canvas.add_child(music_controls)
	music_controls.close_requested.connect(close_music_controls)
	music_controls.preview_requested.connect(preview_music)
	music_controls.global_sound_requested.connect(toggle_audio)

func open_music_controls() -> void:
	if music_controls.visible:return
	soundtrack.unlock()
	preview_context=soundtrack.requested
	music_owner="prologue" if prologue.visible else "audience" if rain_audience.visible else ""
	owner_was_paused=prologue.paused if music_owner=="prologue" else rain_audience.paused if music_owner=="audience" else false
	if not owner_was_paused:
		if music_owner=="prologue":prologue.toggle_pause()
		elif music_owner=="audience":rain_audience.toggle_pause()
	music_controls.open(soundtrack)
	sync_soundtrack()

func close_music_controls() -> void:
	if not is_instance_valid(music_controls) or not music_controls.visible:return
	music_controls.hide()
	preview_context=""
	if not owner_was_paused:
		if music_owner=="prologue" and prologue.visible and prologue.paused:prologue.toggle_pause()
		elif music_owner=="audience" and rain_audience.visible and rain_audience.paused:rain_audience.toggle_pause()
	music_owner=""
	sync_soundtrack()

func preview_music(track: String) -> void:
	if not music_controls.visible:return
	preview_context=track
	soundtrack.set_music_enabled(true)
	if soundtrack.volume_percent<=0:soundtrack.set_volume(75)
	if muted:toggle_audio()
	soundtrack.set_context(track)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F11:
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(rain_audience) and rain_audience.visible:
		return
	if is_instance_valid(prologue) and prologue.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		cancel_dialogue()
		close_modals()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if audience.visible and not edict_modal.visible and not evidence_modal.visible:
			subtitle.visible_characters = -1

func build_desktop_options() -> void:
	if OS.has_feature("web"):return
	button(title_group,"游玩设置  ·  F11 全屏",Vector2(1080,85),Vector2(300,44),open_desktop_options)
	desktop_options=DesktopOptions.new()
	desktop_options.z_index=25
	canvas.add_child(desktop_options)
	desktop_options.close_requested.connect(close_desktop_options)
	desktop_options.online_changed.connect(func(value: bool):
		cancel_dialogue()
		get_node("/root/GameConnection").set_online(value)
		desktop_options.refresh()
	)
	desktop_options.fullscreen_requested.connect(toggle_fullscreen)
	if rain_audience is CinematicPresence:
		rain_audience.menu.size.y+=54
		(rain_audience.menu.get_child(0) as Control).size=rain_audience.menu.size
		rain_audience.button_at(rain_audience.menu,"游玩设置  ·  F11",Vector2(14,rain_audience.menu.size.y-52),Vector2(237,40),func():rain_audience.menu.hide();open_desktop_options())
	var build_info: Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/build.json")) if FileAccess.file_exists("res://data/build.json") else {}
	var package_info:=OS.get_executable_path().get_base_dir().path_join("build.json")
	if FileAccess.file_exists(package_info):
		var package: Variant=JSON.parse_string(FileAccess.get_file_as_string(package_info))
		if package is Dictionary:build_info=package
	var version_text: String=str(build_info.get("label","体验探索"))+" · Windows x64" if build_info is Dictionary else "体验探索 · Windows x64"
	if build_info is Dictionary and build_info.has("source_head"):version_text+=" · "+str(build_info["source_head"]).left(7)
	label(title_group,version_text,Vector2(1080,139),Vector2(300,31),14,MUTED)

func open_desktop_options() -> void:
	if not is_instance_valid(desktop_options):return
	options_owner="prologue" if prologue.visible else "audience" if rain_audience.visible else ""
	options_was_paused=prologue.paused if options_owner=="prologue" else rain_audience.paused if options_owner=="audience" else false
	if not options_was_paused:
		if options_owner=="prologue":prologue.toggle_pause()
		elif options_owner=="audience":rain_audience.toggle_pause()
	desktop_options.refresh()
	desktop_options.show()

func close_desktop_options() -> void:
	if not is_instance_valid(desktop_options) or not desktop_options.visible:return
	desktop_options.hide()
	if not options_was_paused:
		if options_owner=="prologue" and prologue.paused:prologue.toggle_pause()
		elif options_owner=="audience" and rain_audience.paused:rain_audience.toggle_pause()
	options_owner=""

func toggle_fullscreen() -> void:
	if OS.has_feature("web"):return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
