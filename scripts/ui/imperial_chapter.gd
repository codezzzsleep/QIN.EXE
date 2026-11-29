extends Control
## Imperial first chapter: a throne, three people, one consequential decree.
## Presentation sends commands; ImperialChapterCore owns every world mutation.

const BASE := Vector2(1440, 810)
const INK := Color("#0b1111")
const PANEL := Color("#111b1b")
const GOLD := Color("#d9b578")
const TEXT := Color("#eee4d2")
const MUTED := Color("#a5aba2")
const JADE := Color("#84b9a7")
const RED := Color("#d58d78")
const BORDER := Color("#414437")
const SAVE_PATH := "user://imperial_chapter_v1.json"
const WEB_SAVE_KEY := "qin.imperial_chapter.v1"

var core := ImperialChapterCore.new()
var story: Dictionary = {}
var snapshot: Dictionary = {}
var saved: Dictionary = {}
var canvas: Control
var title_screen: Control
var game_screen: Control
var ending_screen: Control
var portrait: TextureRect
var npc_name: Label
var npc_office: Label
var npc_motive: Label
var resources: Label
var phase_label: Label
var chat_scroll: ScrollContainer
var chat_rows: VBoxContainer
var question_rows: VBoxContainer
var free_input: LineEdit
var council_group: Control
var report_group: Control
var report_kicker: Label
var report_title: Label
var report_body: Label
var report_foot: Label
var care_keep: Button
var care_break: Button
var map_view: Control
var map_status: Label
var notes_rows: VBoxContainer
var notes_tab: String = "brief"
var main_action: Button
var advice_button: Button
var bottom_hint: Label
var toast: PanelContainer
var toast_text: Label
var toast_tween: Tween
var actor_buttons: Dictionary = {}
var modal_shade: ColorRect
var order_modal: PanelContainer
var detail_modal: PanelContainer
var detail_title: Label
var detail_body: Label
var detail_action: Button
var detail_evidence: String = ""
var route_choice: OptionButton
var amount: SpinBox
var executor_choice: OptionButton
var condition_choice: OptionButton
var promise_box: CheckBox
var order_preview: Label
var order_validation: Label
var order_caption: Label
var confirm_button: Button
var draft_identity: Dictionary = {}
var order_building := false
var ending_title: Label
var ending_subtitle: Label
var ending_causal: Label
var ending_memory: Label
var ending_stats: Label
var ambience: AudioStreamPlayer
var sfx: AudioStreamPlayer
var muted := false
var animation_time := 0.0
var saving := false
var last_notice := ""


func _ready() -> void:
	story = JSON.parse_string(FileAccess.get_file_as_string("res://data/imperial_chapter.json"))
	var font := preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	font.fallbacks = [preload("res://assets/fonts/NotoEmoji-Variable.ttf"), preload("res://assets/fonts/NotoSansSymbols2-Regular.ttf")]
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 17
	canvas = Control.new()
	canvas.size = BASE
	add_child(canvas)
	canvas.draw.connect(_draw_palace)
	_build_title()
	_build_game()
	_build_ending()
	_build_modals()
	_build_toast()
	_setup_audio()
	core.chapter_changed.connect(_on_change)
	if FileAccess.file_exists(SAVE_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			saved = parsed
	if OS.has_feature("web"):
		# IndexedDB sync runs asynchronously; the immediate browser copy survives a
		# reload between a visible resource change and that filesystem sync.
		var text: Variant = JavaScriptBridge.eval("(()=>{try{return localStorage.getItem(%s)||'';}catch(e){return '';}})()" % JSON.stringify(WEB_SAVE_KEY), true)
		if text is String and not text.is_empty():
			var immediate: Variant = JSON.parse_string(text)
			if immediate is Dictionary and float(immediate.get("_saved_at", 0)) >= float(saved.get("_saved_at", 0)):
				saved = immediate
	if not saved.is_empty():
		var continue_button := _button(title_screen, "继续上次朝议  →", Vector2(64, 642), Vector2(360, 48), _resume, false)
		continue_button.name = "ContinueChapter"
	game_screen.hide()
	ending_screen.hide()
	get_viewport().size_changed.connect(_layout_canvas)
	_layout_canvas()


func _layout_canvas() -> void:
	var available := get_viewport_rect().size
	var factor := minf(available.x / BASE.x, available.y / BASE.y)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (available - BASE * factor) * 0.5


func _process(delta: float) -> void:
	animation_time += delta
	canvas.queue_redraw()
	if is_instance_valid(map_view):
		map_view.queue_redraw()


func _draw_palace() -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, BASE), INK)
	# A view outward from the emperor's seat: no second emperor opposite the player.
	for i in range(48):
		var a := 0.0003 * float(48 - i)
		canvas.draw_circle(Vector2(230, 350), 55.0 + float(i) * 7.0, Color(0.5, 0.35, 0.16, a))
	for x in [26.0, 447.0, 1398.0]:
		canvas.draw_rect(Rect2(x, 92, 13, 652), Color("#202622"))
		canvas.draw_line(Vector2(x+3, 94), Vector2(x+3, 740), Color(0.55, 0.43, 0.24, 0.22), 1.0)
	for i in range(11):
		var y := 160.0 + float(i) * 54.0
		canvas.draw_line(Vector2(44,y), Vector2(440,y), Color(0.48,0.43,0.29,0.055), 1.0)
	canvas.draw_line(Vector2(36, 88), Vector2(1404,88), BORDER, 1.0)
	canvas.draw_line(Vector2(36, 744), Vector2(1404,744), BORDER, 1.0)
	for i in range(17):
		var px := 65.0 + fmod(float(i)*73.0 + sin(animation_time*0.2+float(i))*9.0, 355.0)
		var py := 692.0 - fmod(animation_time * (7.0+float(i%4)) + float(i)*51.0, 550.0)
		canvas.draw_circle(Vector2(px,py), 1.0 + float(i%2)*0.4, Color(0.86,0.66,0.35,0.14))


func _style(background: Color, edge: Color = BORDER, padding: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_content_margin(side,padding)
	return style


func _panel(parent: Node, pos: Vector2, dimensions: Vector2, edge: Color = BORDER) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = pos
	panel.size = dimensions
	panel.add_theme_stylebox_override("panel", _style(PANEL,edge))
	parent.add_child(panel)
	return panel


func _label(parent: Node, text: String, pos: Vector2, dimensions: Vector2, font_size: int = 17, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = dimensions
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, pos: Vector2, dimensions: Vector2, callback: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.position = pos
	button.size = dimensions
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", INK if primary else TEXT)
	button.add_theme_color_override("font_hover_color", INK if primary else GOLD)
	button.add_theme_color_override("font_pressed_color", INK if primary else GOLD)
	button.add_theme_stylebox_override("normal", _style(GOLD if primary else Color("#172120"),GOLD if primary else BORDER,10))
	button.add_theme_stylebox_override("hover", _style(Color("#edcc93") if primary else Color("#26302a"),GOLD,10))
	button.add_theme_stylebox_override("pressed", _style(Color("#bfa16c") if primary else INK,GOLD,10))
	button.add_theme_stylebox_override("disabled", _style(Color("#181f1b"),Color("#2b342d"),10))
	button.pressed.connect(func(): _click(); callback.call())
	parent.add_child(button)
	return button


func _group(parent: Node, pos: Vector2 = Vector2.ZERO, dimensions: Vector2 = BASE) -> Control:
	var group := Control.new()
	group.position = pos
	group.size = dimensions
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(group)
	return group


func _image(parent: Node, path: String, pos: Vector2, dimensions: Vector2, cutout: bool = false) -> TextureRect:
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture = load(path)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if cutout:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/chapter_portrait.gdshader")
		picture.material = material
	parent.add_child(picture)
	picture.position = pos
	picture.size = dimensions
	return picture


func _build_title() -> void:
	title_screen = _group(canvas)
	_label(title_screen,"大秦  /  2076",Vector2(64,38),Vector2(450,40),24,GOLD)
	_label(title_screen,"第一章   ·   第一道远征诏令",Vector2(64,142),Vector2(570,36),18,JADE)
	_label(title_screen,"天下已定\n天下未安",Vector2(60,205),Vector2(640,180),67,TEXT)
	_label(title_screen,str(story["opening"]),Vector2(66,418),Vector2(590,120),20,MUTED)
	_label(title_screen,"你就是秦始皇。问清事实，再为自己的诏令盖玺。",Vector2(66,548),Vector2(620,32),17,GOLD)
	_button(title_screen,"先问清楚，后下诏  →",Vector2(64,588),Vector2(360,48),func(): _start("inquiry"),true).name = "StartInquiry"
	_button(title_screen,"军机不可误",Vector2(440,588),Vector2(190,48),func(): _start("decisive")).name = "StartDecisive"
	var map_art := _image(title_screen,"res://assets/textures/sandtable_map.jpg",Vector2(705,144),Vector2(680,450))
	map_art.modulate = Color(1.0,0.9,0.7,0.55)
	_label(title_screen,"一封奏报   三个人   一道有后果的诏令",Vector2(740,140),Vector2(610,32),17,GOLD)
	for i in range(3):
		var npc: Dictionary = story["npcs"][i]
		var x := 775.0 + float(i)*180.0
		_image(title_screen,str(npc["portrait"]),Vector2(x,415),Vector2(145,165),true)
		var name_label := _label(title_screen,str(npc["name"]),Vector2(x,590),Vector2(145,30),24,TEXT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var office := _label(title_screen,str(npc["office"]),Vector2(x-10,626),Vector2(165,40),14,MUTED)
		office.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(title_screen,"架空历史 · 首章试玩 · 约 10—15 分钟",Vector2(64,755),Vector2(630,30),14,MUTED)
	_button(title_screen,"旧版卡牌沙盘 ↗",Vector2(1190,750),Vector2(190,34),_open_legacy)


func _build_game() -> void:
	game_screen = _group(canvas)
	_label(game_screen,"大秦 · 2076",Vector2(40,22),Vector2(260,38),25,GOLD)
	phase_label = _label(game_screen,"",Vector2(320,27),Vector2(470,32),17,MUTED)
	resources = _label(game_screen,"",Vector2(820,18),Vector2(420,54),16,TEXT)
	_button(game_screen,"音效",Vector2(1262,25),Vector2(64,34),_toggle_audio)
	_button(game_screen,"御座",Vector2(1338,25),Vector2(64,34),_return_title)
	npc_office = _label(game_screen,"",Vector2(66,119),Vector2(355,30),15,JADE)
	npc_name = _label(game_screen,"",Vector2(64,156),Vector2(350,64),42,TEXT)
	portrait = _image(game_screen,str(story["npcs"][0]["portrait"]),Vector2(53,219),Vector2(390,360),true)
	npc_motive = _label(game_screen,"",Vector2(65,577),Vector2(350,55),17,MUTED)
	_label(game_screen,"召 见",Vector2(65,646),Vector2(330,24),13,GOLD)
	for i in range(3):
		var npc: Dictionary = story["npcs"][i]
		var id := str(npc["id"])
		actor_buttons[id] = _button(game_screen,str(npc["name"]),Vector2(64+float(i)*120,679),Vector2(108,43),func(): _visit(id))
		actor_buttons[id].name = "Visit_" + id
	_button(game_screen,"2076 · 看一看此人的顾虑",Vector2(64,535),Vector2(342,35),_scan).name = "ScanNPC"
	council_group = _group(game_screen)
	_label(council_group,"朝 议   /   先让同一件事，听见不同的说法",Vector2(489,120),Vector2(553,30),14,JADE)
	var chat_panel := _panel(council_group,Vector2(488,163),Vector2(558,333))
	chat_scroll = ScrollContainer.new()
	chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chat_scroll.custom_minimum_size = Vector2(520,293)
	chat_panel.add_child(chat_scroll)
	chat_rows = VBoxContainer.new()
	chat_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_rows.add_theme_constant_override("separation",14)
	chat_scroll.add_child(chat_rows)
	question_rows = VBoxContainer.new()
	question_rows.position = Vector2(488,510)
	question_rows.size = Vector2(558,159)
	question_rows.add_theme_constant_override("separation",7)
	council_group.add_child(question_rows)
	free_input = LineEdit.new()
	free_input.position = Vector2(488,683)
	free_input.size = Vector2(470,42)
	free_input.placeholder_text = "亲自问话，或拟诏：拨一半军粮，由使者验账…"
	free_input.max_length = 400
	free_input.add_theme_font_size_override("font_size",16)
	free_input.add_theme_stylebox_override("normal",_style(Color("#0c1414"),BORDER,10))
	free_input.add_theme_stylebox_override("focus",_style(Color("#0c1414"),GOLD,10))
	free_input.text_submitted.connect(func(_text: String): _submit_words())
	council_group.add_child(free_input)
	_button(council_group,"朕问",Vector2(970,683),Vector2(76,42),_submit_words).name = "SubmitWords"
	var map_panel := _panel(game_screen,Vector2(1070,120),Vector2(334,240))
	map_panel.add_theme_stylebox_override("panel",_style(Color("#101918"),BORDER,0))
	map_view = Control.new()
	map_view.custom_minimum_size = Vector2(334,240)
	map_panel.add_child(map_view)
	map_view.draw.connect(_draw_map)
	_label(map_view,"天下舆图 / 北境一隅",Vector2(18,12),Vector2(300,28),14,GOLD)
	map_status = _label(map_view,"",Vector2(18,198),Vector2(302,30),15,TEXT)
	for i in range(4):
		var key: String = ["brief","evidence","promises","journal"][i]
		var caption: String = ["进展","案卷","承诺","纪事"][i]
		_button(game_screen,caption,Vector2(1070+float(i)*85,382),Vector2(79,34),func(): notes_tab=key; _refresh_notes()).name = "Tab_"+str(key)
	var notes_panel := _panel(game_screen,Vector2(1070,428),Vector2(334,297))
	var notes_scroll := ScrollContainer.new()
	notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	notes_panel.add_child(notes_scroll)
	notes_rows = VBoxContainer.new()
	notes_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_rows.add_theme_constant_override("separation",8)
	notes_scroll.add_child(notes_rows)
	bottom_hint = _label(game_screen,"",Vector2(40,750),Vector2(765,48),15,MUTED)
	advice_button = _button(game_screen,"听取此人方案",Vector2(832,757),Vector2(230,40),_request_advice)
	advice_button.name = "RequestAdvice"
	main_action = _button(game_screen,"拟一道远征诏令  →",Vector2(1080,757),Vector2(324,40),_main_action,true)
	main_action.name = "MainAction"
	_build_reports()


func _build_reports() -> void:
	report_group = _group(game_screen)
	_panel(report_group,Vector2(488,120),Vector2(558,605),GOLD)
	report_kicker = _label(report_group,"",Vector2(516,148),Vector2(502,34),15,JADE)
	report_title = _label(report_group,"",Vector2(516,211),Vector2(500,94),31,TEXT)
	report_body = _label(report_group,"",Vector2(516,325),Vector2(500,182),20,TEXT)
	report_foot = _label(report_group,"",Vector2(516,524),Vector2(500,70),16,MUTED)
	care_keep = _button(report_group,"拨出 220 石，停止额外征发",Vector2(516,608),Vector2(500,43),func(): _aftermath(true),true)
	care_keep.name = "KeepPromise"
	care_break = _button(report_group,"暂不拨粮，把余粮留在国库",Vector2(516,663),Vector2(500,38),func(): _aftermath(false))
	care_break.name = "BreakPromise"
	report_group.hide()


func _build_ending() -> void:
	ending_screen = _group(canvas)
	var shade := ColorRect.new()
	shade.color = Color("#0c1211")
	shade.size = BASE
	ending_screen.add_child(shade)
	_label(ending_screen,"第一道远征诏令 / 章末",Vector2(70,63),Vector2(1000,34),18,GOLD)
	ending_title = _label(ending_screen,"",Vector2(66,141),Vector2(1240,94),51,TEXT)
	ending_subtitle = _label(ending_screen,"",Vector2(72,255),Vector2(1200,64),23,MUTED)
	_image(ending_screen,"res://assets/textures/sandtable_map.jpg",Vector2(60,355),Vector2(600,310)).modulate = Color(1,0.9,0.7,0.65)
	ending_stats = _label(ending_screen,"",Vector2(76,657),Vector2(600,76),18,GOLD)
	_label(ending_screen,"朕的决定，怎样抵达了这里",Vector2(735,355),Vector2(600,45),24,GOLD)
	ending_causal = _label(ending_screen,"",Vector2(735,418),Vector2(600,171),18,TEXT)
	ending_memory = _label(ending_screen,"",Vector2(735,606),Vector2(600,116),16,JADE)
	_button(ending_screen,"再下一道不同的诏令  →",Vector2(735,736),Vector2(370,46),func(): _start("inquiry"),true).name = "ReplayChapter"
	_button(ending_screen,"返回御座",Vector2(1120,736),Vector2(210,46),_return_title)


func _build_modals() -> void:
	modal_shade = ColorRect.new()
	modal_shade.color = Color(0.015,0.025,0.025,0.9)
	modal_shade.size = BASE
	canvas.add_child(modal_shade)
	modal_shade.hide()
	order_modal = _panel(canvas,Vector2(315,65),Vector2(810,685),GOLD)
	var body := _group(order_modal,Vector2.ZERO,Vector2(810,685))
	_label(body,"制 曰",Vector2(34,18),Vector2(700,50),34,GOLD)
	order_caption = _label(body,"写清楚，谁去做、拨多少、何时执行。",Vector2(34,77),Vector2(740,36),16,MUTED)
	_label(body,"这道诏令要做什么",Vector2(34,128),Vector2(740,28),15,JADE)
	route_choice = _option(body,Vector2(34,165),Vector2(742,43))
	for route in story["routes"]:
		route_choice.add_item(str(route["name"]))
	route_choice.item_selected.connect(func(_index: int): _invalidate_draft())
	_label(body,"调拨粮秣（石）",Vector2(34,226),Vector2(350,26),15,JADE)
	amount = SpinBox.new()
	amount.position = Vector2(34,261)
	amount.size = Vector2(350,43)
	amount.min_value = 0
	amount.max_value = 99999
	amount.step = 1
	amount.value = 600
	amount.value_changed.connect(func(_value: float): _invalidate_draft())
	body.add_child(amount)
	_label(body,"承办人",Vector2(409,226),Vector2(350,26),15,JADE)
	executor_choice = _option(body,Vector2(409,261),Vector2(367,43))
	for npc in story["npcs"]:
		executor_choice.add_item(str(npc["name"]) + " · " + str(npc["office"]))
	executor_choice.item_selected.connect(func(_index: int): _invalidate_draft())
	_label(body,"执行条件",Vector2(34,323),Vector2(740,26),15,JADE)
	condition_choice = _option(body,Vector2(34,359),Vector2(742,43))
	for caption in ["盖玺后立即执行","按签收与实收核验后执行","粮道修通后执行"]:
		condition_choice.add_item(caption)
	condition_choice.item_selected.connect(func(_index: int): _invalidate_draft())
	promise_box = CheckBox.new()
	promise_box.position = Vector2(29,418)
	promise_box.size = Vector2(750,38)
	promise_box.text = "许诺战后另拨 220 石抚恤，并停止额外征发"
	promise_box.toggled.connect(func(_pressed: bool): _invalidate_draft())
	body.add_child(promise_box)
	order_preview = _label(body,"",Vector2(34,477),Vector2(742,74),17,TEXT)
	order_validation = _label(body,"",Vector2(34,555),Vector2(742,54),15,MUTED)
	_button(body,"返回朝议",Vector2(34,623),Vector2(215,40),_close_modal)
	confirm_button = _button(body,"检视草案 →",Vector2(269,623),Vector2(507,40),_confirm_order,true)
	confirm_button.name = "SealDecree"
	order_modal.hide()
	detail_modal = _panel(canvas,Vector2(388,170),Vector2(664,438),GOLD)
	var detail := _group(detail_modal,Vector2.ZERO,Vector2(664,438))
	detail_title = _label(detail,"",Vector2(30,24),Vector2(604,55),29,GOLD)
	detail_body = _label(detail,"",Vector2(30,100),Vector2(604,235),20,TEXT)
	detail_action = _button(detail,"",Vector2(30,358),Vector2(442,48),_present_detail,true)
	detail_action.name = "PresentEvidence"
	_button(detail,"收起",Vector2(488,358),Vector2(146,48),_close_modal)
	detail_modal.hide()


func _option(parent: Node, pos: Vector2, dimensions: Vector2) -> OptionButton:
	var option := OptionButton.new()
	option.position = pos
	option.size = dimensions
	option.add_theme_stylebox_override("normal",_style(Color("#182420"),BORDER,10))
	option.add_theme_stylebox_override("hover",_style(Color("#23352c"),GOLD,10))
	parent.add_child(option)
	return option


func _build_toast() -> void:
	toast = _panel(canvas,Vector2(430,76),Vector2(580,38),GOLD)
	toast.add_theme_stylebox_override("panel",_style(PANEL,GOLD,8))
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_text = Label.new()
	toast_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_text.add_theme_font_size_override("font_size",16)
	toast_text.add_theme_color_override("font_color",GOLD)
	toast.add_child(toast_text)
	toast.hide()


func _toast(message: String) -> void:
	toast.position.y = 14 if order_modal.visible or detail_modal.visible else 76
	toast_text.text = message
	toast.show()
	toast.modulate.a = 1.0
	if toast_tween:
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(3.7)
	toast_tween.tween_property(toast,"modulate:a",0.0,0.4)
	toast_tween.tween_callback(toast.hide)


func _start(stance: String) -> void:
	notes_tab = "brief"
	title_screen.hide()
	ending_screen.hide()
	game_screen.show()
	_close_modal()
	core.start_chapter(story,stance)
	_play("res://assets/audio/sfx_turn_chime.wav")


func _resume() -> void:
	if not core.restore_chapter_save(story,saved):
		_toast("上次记录无法恢复，正在开启新的朝议。")
		_start("inquiry")
		return
	title_screen.hide()
	game_screen.visible = snapshot.get("phase","") != "ending"
	ending_screen.visible = snapshot.get("phase","") == "ending"
	_refresh()
	var draft: Dictionary = snapshot.get("draft", {})
	if snapshot.get("phase", "") == "council" and not draft.is_empty():
		_open_order(draft)
		# New testimony still requires another review before the seal can be used.
		if int(draft.get("revision", -1)) == int(snapshot["revision"]):
			draft_identity = draft.duplicate(true)
		_update_order_preview()


func _return_title() -> void:
	_close_modal()
	game_screen.hide()
	ending_screen.hide()
	title_screen.show()
	if not core.world.is_empty() and not title_screen.has_node("ContinueChapter"):
		var button := _button(title_screen,"继续上次朝议  →",Vector2(64,642),Vector2(360,48),_resume,false)
		button.name = "ContinueChapter"
		saved = core.export_chapter_save()


func _open_legacy() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_change(state: Dictionary) -> void:
	snapshot = state
	saved = core.export_chapter_save()
	_save()
	_refresh()
	var notice := str(snapshot.get("last_notice",""))
	if not notice.is_empty() and notice != last_notice:
		_toast(notice)
	last_notice = notice


func _save() -> void:
	if saving:
		return
	saving = true
	saved["_saved_at"] = Time.get_unix_time_from_system()
	var serialized := JSON.stringify(saved)
	var immediate_ok := true
	if OS.has_feature("web"):
		var result: Variant = JavaScriptBridge.eval("(()=>{try{localStorage.setItem(%s,%s);return true;}catch(e){return false;}})()" % [JSON.stringify(WEB_SAVE_KEY), JSON.stringify(serialized)], true)
		immediate_ok = result is bool and result
	var file := FileAccess.open(SAVE_PATH+".tmp",FileAccess.WRITE)
	var file_ok := false
	if file:
		file.store_string(serialized)
		file.close()
		file_ok = DirAccess.rename_absolute(SAVE_PATH+".tmp",SAVE_PATH) == OK
	saving = false
	if not immediate_ok:
		_toast("浏览器即时存档不可用，请允许此站点保存数据，避免立刻刷新。")
	elif not file_ok:
		_toast("本机存档写入失败，请检查可用空间与保存权限。")


func _refresh() -> void:
	if snapshot.is_empty():
		return
	var npc_id := str(snapshot["active_npc"])
	var npc := core.npc_definition(npc_id)
	npc_name.text = str(npc["name"])
	npc_office.text = str(npc["office"]) + "  /  " + str(npc["tag"])
	npc_motive.text = str(npc["motive"])
	portrait.texture = load(str(npc["portrait"]))
	resources.text = "国库现存 %d 石   /   封雪前 %d 日\n本土 %s   ·   前线 %s" % [int(snapshot["grain"]),int(snapshot["days"]),_support(int(snapshot["home_support"])),_support(int(snapshot["front_support"]))]
	var phase := str(snapshot["phase"])
	phase_label.text = {"council":"01  朝议    /    02  定令    /    03  行军    /    04  担责","march":"朝议已毕   /   诏令正抵达世界","aftermath":"战报已回   /   接下来，是你的承诺","ending":"第一章 · 诏令之后"}.get(phase,"")
	for actor_id in actor_buttons:
		actor_buttons[actor_id].modulate = GOLD if actor_id==npc_id else Color.WHITE
	council_group.visible = phase == "council"
	report_group.visible = phase in ["march","aftermath"]
	advice_button.visible = phase == "council"
	advice_button.text = "听%s的方案 →" % npc["name"]
	main_action.visible = phase in ["council", "march"]
	if phase == "council":
		_refresh_chat()
		_refresh_questions()
		main_action.text = "拟一道远征诏令  →"
		var unheard: Array[String] = []
		for actor in story["npcs"]:
			if actor["id"] not in snapshot["visited"]:
				unheard.append(str(actor["name"]))
		bottom_hint.text = "尚未召见：%s。可继续问话，也可直接拟诏。" % "、".join(unheard) if not unheard.is_empty() else "三人均已召见。可听取方案或亲自拟诏；盖玺前不扣粮。"
	elif phase == "march":
		_refresh_report()
		main_action.text = "确认谷口结果  →" if int(snapshot["march_index"]) == 2 else "阅下一份军报  →"
		bottom_hint.text = "军令已经发出。看看你的决定，怎样走过粮道、抵达前线。"
	elif phase == "aftermath":
		_refresh_report()
		main_action.text = "请在案前作出战后决定"
		bottom_hint.text = "答应不是兑现。你可以守诺，也可以承担失信的后果。"
	elif phase == "ending":
		_refresh_ending()
	map_status.text = "谷口 · " + str(snapshot["control"])
	_refresh_notes()


func _support(value: int) -> String:
	return "较稳" if value >= 60 else "承压" if value >= 35 else "动荡"


func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _refresh_chat() -> void:
	_clear_children(chat_rows)
	var messages: Array = snapshot["dialogues"][snapshot["active_npc"]]
	for message in messages:
		var who := Label.new()
		who.text = str(message["speaker"])
		who.add_theme_font_size_override("font_size",13)
		who.add_theme_color_override("font_color",GOLD if message["speaker"]=="朕" else JADE)
		chat_rows.add_child(who)
		var line := Label.new()
		line.text = str(message["text"])
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(505,0)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_theme_font_size_override("font_size",20)
		line.add_theme_color_override("font_color",TEXT if message["speaker"]!="朕" else MUTED)
		line.add_theme_constant_override("line_spacing",5)
		chat_rows.add_child(line)
	_scroll_bottom.call_deferred()


func _scroll_bottom() -> void:
	await get_tree().process_frame
	if is_instance_valid(chat_scroll):
		chat_scroll.scroll_vertical = int(chat_scroll.get_v_scroll_bar().max_value)


func _refresh_questions() -> void:
	_clear_children(question_rows)
	var npc := core.npc_definition(str(snapshot["active_npc"]))
	var index := 0
	var row: HBoxContainer
	for question in npc.get("questions",[]):
		if index % 2 == 0:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation",8)
			question_rows.add_child(row)
		var qid := str(question["id"])
		var caption := str(question["label"])
		if snapshot["asked"].has(str(npc["id"])+":"+qid):
			caption = "✓ " + caption
		var button := _button(row,caption,Vector2.ZERO,Vector2(274,44),func(): _ask(qid))
		button.custom_minimum_size = Vector2(274 if index<4 else 558,44)
		button.add_theme_font_size_override("font_size",14)
		button.name = "Ask_"+qid
		index += 1


func _refresh_notes() -> void:
	_clear_children(notes_rows)
	if snapshot.is_empty():
		return
	if notes_tab == "brief":
		var brief := core.chapter_brief()
		_note(str(brief["title"]),str(brief["text"]))
		if brief.has("label"):
			var lead := _button(notes_rows,str(brief["label"]),Vector2.ZERO,Vector2(290,40),func(): _follow_lead(brief))
			lead.custom_minimum_size = Vector2(290,40)
			lead.add_theme_font_size_override("font_size",14)
			lead.name = "FollowLead"
		_note("眼前两笔账", "前批军粮：发出 1200 / 实收 720。\n当前国库：另有 %d 石可用。" % int(snapshot["grain"]))
	elif notes_tab == "evidence":
		for evidence_id in snapshot["known"]:
			var id := str(evidence_id)
			var ev: Dictionary = story["evidence"][id]
			var button := _button(notes_rows,"〔%s〕 %s" % [ev["mark"],ev["title"]],Vector2.ZERO,Vector2(290,46),func(): _show_evidence(id))
			button.custom_minimum_size = Vector2(290,46)
			button.add_theme_font_size_override("font_size",15)
			button.name = "Evidence_"+id
	elif notes_tab == "promises":
		var pledge := str(snapshot["promise"])
		_note("玺印下的承诺",{"none":"尚未许下正式承诺。你可以在诏令中写入战后抚恤与停止加征。","pending":"待兑现：战后另拨 220 石抚恤，并停止额外征发。乌衡会带着这句话回来。","kept":"已兑现：220 石送达，额外征发停止。人物和地方记住了这件事。","voluntary":"已安排：你主动拨粮抚恤，给地方留下再相信一次的理由。","broken":"未兑现：那份盖玺的承诺仍在，失信不会被最后一次补数抹去。"}.get(pledge,""))
		for memory in snapshot["memories"].get(snapshot["active_npc"],[]):
			_note("%s记得" % core.npc_definition(str(snapshot["active_npc"]))["name"],str(memory))
	else:
		var events: Array = snapshot["journal"]
		for i in range(events.size()-1,-1,-1):
			_note(str(events[i]["title"]),str(events[i]["text"]))


func _note(title: String, text: String) -> void:
	var heading := Label.new()
	heading.text = title
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.custom_minimum_size = Vector2(286,0)
	heading.add_theme_font_size_override("font_size",15)
	heading.add_theme_color_override("font_color",GOLD)
	notes_rows.add_child(heading)
	var line := Label.new()
	line.text = text + "\n"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(286,0)
	line.add_theme_font_size_override("font_size",15)
	line.add_theme_color_override("font_color",MUTED)
	notes_rows.add_child(line)


func _draw_map() -> void:
	var ink := Color("#101918")
	map_view.draw_rect(Rect2(0,45,334,145),ink)
	for i in range(6):
		var points := PackedVector2Array()
		for j in range(25):
			var x := 8.0+float(j)*13.2
			var y := 64.0+float(i)*21.0+sin(x*0.027+float(i)*0.8)*13.0
			points.append(Vector2(x,y))
		map_view.draw_polyline(points,Color(0.51,0.57,0.4,0.11),1.0)
	var origin := Vector2(62,164)
	var bridge := Vector2(154,123)
	var target := Vector2(258,76)
	var controlled: bool = not snapshot.is_empty() and snapshot.get("control","未控制") != "未控制"
	var route_color := GOLD if controlled else JADE
	map_view.draw_dashed_line(origin,bridge,route_color,1.5,5.0)
	map_view.draw_dashed_line(bridge,target,route_color,1.5,5.0)
	for point in [origin,bridge,target]:
		map_view.draw_circle(point,5.0,route_color)
		map_view.draw_arc(point,9.0,0,TAU,32,route_color,1.0)
	var pulse := 14.0+sin(animation_time*1.6)*3.0
	map_view.draw_arc(target,pulse,0,TAU,32,Color(route_color,0.4),1.0)
	if not snapshot.is_empty() and snapshot.get("phase","")=="march":
		var progress := fmod(animation_time*0.18,1.0)
		map_view.draw_circle(origin.lerp(target,progress),4.0,TEXT)
	var font: Font = theme.default_font
	map_view.draw_string(font,origin+Vector2(-15,25),"咸阳",HORIZONTAL_ALIGNMENT_LEFT,-1,13,MUTED)
	map_view.draw_string(font,bridge+Vector2(-25,26),"渭北旧桥",HORIZONTAL_ALIGNMENT_LEFT,-1,12,MUTED)
	map_view.draw_string(font,target+Vector2(-30,-17),"北境 · 谷口",HORIZONTAL_ALIGNMENT_LEFT,-1,13,GOLD)


func _visit(npc_id: String) -> void:
	var result := core.visit(npc_id)
	if not result["ok"]:
		_toast(str(result["error"]))
	portrait.modulate.a = 0.4
	create_tween().tween_property(portrait,"modulate:a",1.0,0.3)


func _ask(question_id: String) -> void:
	var result := core.ask(str(snapshot["active_npc"]),question_id)
	if not result["ok"]:
		_toast(str(result["error"]))


func _scan() -> void:
	var result := core.scan(str(snapshot["active_npc"]))
	if not result["ok"]:
		_toast(str(result["error"]))
	else:
		_toast("终端侧写完成 · 还可使用 %d 次" % int(snapshot["scans"]))
		_play("res://assets/audio/sfx_event.wav")


func _submit_words() -> void:
	var result := core.interpret(free_input.text,str(snapshot["active_npc"]))
	if not result.get("ok",false):
		_toast(str(result["error"]))
		return
	free_input.clear()
	if result.get("kind","")=="draft":
		_open_order(result["options"])
		order_caption.text = str(result["message"])
		_toast(str(result["message"]))


func _request_advice() -> void:
	var result := core.request_advice(str(snapshot["active_npc"]))
	if not result.get("ok",false):
		_toast(str(result["error"]))
	elif result.get("kind","") == "draft":
		_open_order(result["options"])
		order_caption.text = str(result["message"])
	else:
		_toast("此人还有条件需要问清，先听他的回应。")


func _follow_lead(brief: Dictionary) -> void:
	if snapshot.get("phase","") != "council":
		return
	_visit(str(brief["npc"]))
	if brief.has("evidence"):
		_show_evidence(str(brief["evidence"]))
	else:
		_ask(str(brief["question"]))


func _main_action() -> void:
	match str(snapshot.get("phase","")):
		"council": _open_order(core.default_order())
		"march":
			var result := core.advance_march()
			if result.get("ok",false):
				_play("res://assets/audio/sfx_turn_chime.wav")
		"aftermath": _toast("请在案前选择是否拨粮抚恤。")


func _open_order(options: Dictionary) -> void:
	order_caption.text = "写清楚，谁去做、拨多少、何时执行。"
	order_building = true
	route_choice.select(["rush","secure","accord"].find(str(options["route"])))
	amount.value = int(options["amount"])
	var actor_index := 0
	for i in range(story["npcs"].size()):
		if story["npcs"][i]["id"]==options["executor"]:
			actor_index = i
	executor_choice.select(actor_index)
	condition_choice.select(["now","verified","road"].find(str(options["condition"])))
	promise_box.button_pressed = bool(options["promise"])
	order_building = false
	draft_identity = {}
	modal_shade.show()
	order_modal.show()
	toast.position.y = 14
	_update_order_preview()


func _order_options() -> Dictionary:
	return {"route":["rush","secure","accord"][route_choice.selected],"amount":int(amount.value),"executor":story["npcs"][executor_choice.selected]["id"],"condition":["now","verified","road"][condition_choice.selected],"promise":promise_box.button_pressed}


func _invalidate_draft() -> void:
	if order_building:
		return
	draft_identity = {}
	_update_order_preview()


func _update_order_preview() -> void:
	if snapshot.is_empty():
		return
	var options := _order_options()
	var assessment := core.assess_order(options)
	var remaining := int(snapshot["grain"]) - int(assessment["cost"])
	order_preview.text = "本次：军粮 %d + 工粮 %d = %d 石，耗时 %d 日。\n盖玺后国库余 %d 石。%s" % [int(options["amount"]),int(assessment["works"]),int(assessment["cost"]),int(assessment["days"]),remaining,"再留战后抚恤 220 石，可余 %d 石。" % (remaining-220) if options["promise"] else "本诏未承诺战后抚恤。"]
	order_validation.text = "\n".join(assessment["risks"]) if assessment["ok"] else "\n".join(assessment["errors"])
	if assessment["ok"] and options["route"] == "accord":
		order_validation.text = "救冬粮 %d 石 / 对方所需 %d 石。正式承诺减征，战后仍须兑现。" % [int(options["amount"]),int(assessment["threshold"])]
	elif assessment["ok"] and "limited_plan" in snapshot["known"]:
		order_validation.text = "预计实收 %d 石 / 所需 %d 石 · %s\n%s" % [int(assessment["delivered"]),int(assessment["threshold"]),"补给足够" if assessment["success"] else "补给不足，出征将受挫","修桥将失去突袭时机。" if options["route"] == "secure" else "粮道尚未核实。" if "bridge_report" not in snapshot["known"] else "依据已核实的断桥路报。"]
	if assessment["ok"] and options["promise"] and remaining < 220:
		order_validation.text = "战后不足 220 石，抚恤承诺将无法兑现。\n" + order_validation.text.get_slice("\n",0)
	order_validation.add_theme_color_override("font_color",JADE if assessment["ok"] and assessment["success"] and (not options["promise"] or remaining >= 220) else RED)
	confirm_button.disabled = not bool(assessment["ok"])
	confirm_button.text = "盖玺 · 正式颁布" if not draft_identity.is_empty() else "检视草案 →"


func _confirm_order() -> void:
	if draft_identity.is_empty():
		var proposal := core.propose_order(_order_options())
		if not proposal["ok"]:
			_toast(str(proposal["error"]))
			return
		draft_identity = proposal["draft"]
		confirm_button.text = "盖玺 · 正式颁布"
		_toast("草案已置于御案。请再核对一次，然后盖玺。")
		return
	var result := core.confirm_order(str(draft_identity["id"]),int(draft_identity["revision"]))
	if not result["ok"]:
		_toast(str(result["error"]))
		draft_identity = {}
		_update_order_preview()
		return
	_close_modal()
	_play("res://assets/audio/sfx_strike.wav")
	_toast("制曰 · 诏令已发。粮与人的命运，开始沿着你的决定前行。")


func _show_evidence(evidence_id: String) -> void:
	detail_evidence = evidence_id
	var ev: Dictionary = story["evidence"][evidence_id]
	detail_title.text = str(ev["title"])
	detail_body.text = str(ev["source"])+"\n\n"+str(ev["text"])
	detail_action.text = "出示给"+str(core.npc_definition(str(snapshot["active_npc"]))["name"])
	detail_action.visible = snapshot["phase"]=="council"
	modal_shade.show()
	detail_modal.show()
	toast.position.y = 14


func _present_detail() -> void:
	var result := core.present(str(snapshot["active_npc"]),detail_evidence)
	_close_modal()
	if not result["ok"]:
		_toast(str(result["error"]))


func _close_modal() -> void:
	if is_instance_valid(modal_shade):
		modal_shade.hide()
	if is_instance_valid(order_modal):
		order_modal.hide()
	if is_instance_valid(detail_modal):
		detail_modal.hide()
	if is_instance_valid(toast):
		toast.position.y = 76
	draft_identity = {}


func _refresh_report() -> void:
	var after: bool = snapshot["phase"]=="aftermath"
	care_keep.visible = after
	care_break.visible = after
	if after:
		report_kicker.text = "战后 · 一份尚未兑现的承诺"
		report_title.text = "玄旗升起之后，\n百姓仍要过冬。" if snapshot["result"]["success"] else "远征受挫之后，\n还有人等着回家。"
		report_body.text = str(snapshot["dialogues"]["envoy"][-1]["text"])
		report_foot.text = "现有余粮 %d 石。%s" % [int(snapshot["grain"]),"这笔抚恤支付得起，是否兑现由你决定。" if int(snapshot["grain"])>=220 else "此前的调拨已挤掉抚恤余地，你须承担无法兑现的后果。"]
		care_keep.disabled = int(snapshot["grain"]) < 220
	else:
		var index := mini(int(snapshot["march_index"]),2)
		var report: Dictionary = snapshot["reports"][index]
		report_kicker.text = "军报 %d / 3   ·   %s" % [index+1,str(report["day"])]
		report_title.text = str(report["title"])
		report_body.text = str(report["text"])
		var result: Dictionary = snapshot["result"]
		report_foot.text = "救冬粮 %d 石 / 对方所需 %d 石" % [int(result["delivered"]),int(result["threshold"])] if result["route"] == "accord" else "调拨 %d 石 → 实收 %d 石 / 所需 %d 石" % [int(snapshot["decree"]["amount"]),int(result["delivered"]),int(result["threshold"])]
		report_foot.text += "\n" + ("战后承诺待兑现，军报不会再次扣粮。" if snapshot["promise"]=="pending" else "诏令未约定抚恤，仍需作出战后决定。")


func _aftermath(keep: bool) -> void:
	var result := core.resolve_aftermath(keep)
	if not result["ok"]:
		_toast(str(result["error"]))
	else:
		_play("res://assets/audio/sfx_victory.wav" if snapshot["result"]["success"] else "res://assets/audio/sfx_defeat.wav")


func _refresh_ending() -> void:
	game_screen.hide()
	title_screen.hide()
	ending_screen.show()
	var ending: Dictionary = snapshot["ending"]
	ending_title.text = str(ending["title"])
	ending_subtitle.text = str(ending["subtitle"])
	var lines: Array[String] = []
	for line in ending["causal"]:
		lines.append("·  "+str(line))
	ending_causal.text = "\n\n".join(lines)
	if ending.has("people"):
		var voices: Array[String] = []
		for person in ending["people"]:
			voices.append("%s：%s" % [person["name"],person["text"]])
		ending_memory.text = "\n".join(voices)
	else:
		ending_memory.text = str(ending["epilogue"])
	ending_stats.text = "北境 · %s\n余粮 %d 石  /  本土%s  /  前线%s" % [snapshot["control"],int(snapshot["grain"]),_support(int(snapshot["home_support"])),_support(int(snapshot["front_support"]))]


func _setup_audio() -> void:
	if DisplayServer.get_name()=="headless":
		return
	ambience = AudioStreamPlayer.new()
	ambience.stream = preload("res://assets/audio/bgm_ambient.wav")
	ambience.volume_db = -24.0
	add_child(ambience)
	ambience.finished.connect(func():
		if not muted: ambience.play()
	)
	ambience.play()
	sfx = AudioStreamPlayer.new()
	sfx.volume_db = -13.0
	add_child(sfx)


func _click() -> void:
	_play("res://assets/audio/sfx_click.wav")


func _play(path: String) -> void:
	if muted or not is_instance_valid(sfx):
		return
	sfx.stream = load(path)
	sfx.play()


func _toggle_audio() -> void:
	muted = not muted
	if is_instance_valid(ambience):
		if muted: ambience.stop()
		else: ambience.play()
	_toast("音效已关闭" if muted else "音效已开启")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and modal_shade.visible:
		_close_modal()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and title_screen.visible:
		_start("inquiry")
		get_viewport().set_input_as_handled()
