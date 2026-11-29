class_name ComicPrologue
extends Control
## Still illustrations, live Godot camera/ink/rain, and locally authored speech.
signal completed
signal return_requested
signal panel_changed(index: int)
signal sound_toggled
const BASE := Vector2(1440,810)
const GOLD := Color("#dec28d")
const PAPER := Color("#eee5d3")
const TEAL := Color("#79d5cf")
var panels: Array = []
var index := 0
var age := 0.0
var paused := false
var muted := false
var narration: CharacterVoice
var image: TextureRect
var portrait: TextureRect
var backdrop: TextureRect
var art: Control
var heading: Label
var subtitle: Label
var kicker: Label
var narrator: Label
var caption: Label
var counter: Label
var previous: Button
var next: Button
var pause_button: Button
var sound_button: Button
var fade: ColorRect
var transition: Tween
var replay := false
var page_duration := 10.0
var motion_layer: Control

func _ready() -> void:
	name = "ComicPrologue"
	size = BASE
	mouse_filter = Control.MOUSE_FILTER_STOP
	panels = JSON.parse_string(FileAccess.get_file_as_string("res://data/prologue.json"))["panels"]
	backdrop = picture(self,"res://assets/cinematic/palace.jpg",Vector2.ZERO,BASE)
	backdrop.modulate = Color(0.18,0.18,0.18)
	var wash := ColorRect.new()
	wash.color = Color(0.015,0.02,0.025,0.52)
	wash.size = BASE
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)
	control_button("御座",Vector2(74,32),Vector2(90,38),func(): return_requested.emit())
	text_label(self,"序 章   /   天 下 未 安",Vector2(191,36),Vector2(650,35),20,GOLD)
	sound_button = control_button("声音 开",Vector2(995,32),Vector2(100,38),func(): sound_toggled.emit())
	pause_button = control_button("暂停",Vector2(1108,32),Vector2(100,38),toggle_pause)
	control_button("跳过序章 →",Vector2(1221,32),Vector2(145,38),finish)
	art = Control.new()
	art.position = Vector2(74,98)
	art.size = Vector2(1292,455)
	art.clip_contents = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	var paper_fill := picture(art,"res://assets/cinematic/palace.jpg",Vector2.ZERO,Vector2(1292,455))
	paper_fill.name = "PaperFill"
	paper_fill.modulate = Color(0.32,0.32,0.32)
	image = picture(art,"res://assets/cinematic/palace.jpg",Vector2(21,12),Vector2(1250,430))
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait = picture(art,"res://assets/cinematic/zhao_ming.jpg",Vector2(900,5),Vector2(340,450))
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.hide()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0,0,0,0),Color(0.02,0.025,0.03,0.76)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0,0)
	texture.fill_to = Vector2(0,1)
	var shadow := TextureRect.new()
	shadow.texture = texture
	shadow.position = Vector2(0,325)
	shadow.size = Vector2(1292,130)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(shadow)
	counter = text_label(art,"",Vector2(29,22),Vector2(300,34),19,GOLD)
	counter.add_theme_color_override("font_shadow_color",Color.BLACK)
	counter.add_theme_constant_override("shadow_offset_x",2)
	counter.add_theme_constant_override("shadow_offset_y",2)
	heading = text_label(art,"",Vector2(33,317),Vector2(1180,64),45,PAPER)
	subtitle = text_label(art,"",Vector2(36,390),Vector2(1180,42),22,GOLD)
	motion_layer = Control.new()
	motion_layer.size = BASE
	motion_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(motion_layer)
	motion_layer.draw.connect(draw_motion)
	kicker = text_label(self,"",Vector2(77,590),Vector2(1200,30),16,TEAL)
	narrator = text_label(self,"",Vector2(77,627),Vector2(160,35),17,GOLD)
	caption = text_label(self,"",Vector2(270,622),Vector2(1040,88),25,PAPER)
	text_label(self,"空格继续   ·   ← / → 翻页   ·   可暂停细读",Vector2(310,750),Vector2(670,32),16,Color("#c0b7a7"))
	previous = control_button("← 上一幅",Vector2(75,737),Vector2(180,48),back)
	next = control_button("继续 →",Vector2(1106,737),Vector2(260,48),advance,true)
	previous.name = "ProloguePrevious"
	next.name = "PrologueNext"
	narration = CharacterVoice.new()
	add_child(narration)
	fade = ColorRect.new()
	fade.size = BASE
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	hide()

func text_label(parent: Node, text: String, pos: Vector2, dimensions: Vector2, font_size: int, color: Color) -> Label:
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

func control_button(text: String, pos: Vector2, dimensions: Vector2, action: Callable, primary: bool = false) -> Button:
	var value := Button.new()
	value.text = text
	value.position = pos
	value.size = dimensions
	value.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	value.add_theme_font_size_override("font_size",18)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#29251d") if primary else Color("#101718")
	box.border_color = GOLD if primary else Color("#655a45")
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	value.add_theme_stylebox_override("normal",box)
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#3b3425")
	value.add_theme_stylebox_override("hover",hover)
	value.add_theme_color_override("font_color",PAPER)
	value.pressed.connect(action)
	add_child(value)
	return value

func picture(parent: Node, path: String, pos: Vector2, dimensions: Vector2) -> TextureRect:
	var value := TextureRect.new()
	value.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if ResourceLoader.exists(path):
		value.texture = load(path)
	value.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(value)
	value.position = pos
	value.size = dimensions
	return value

func open(page: int = 0, is_replay: bool = false) -> void:
	replay = is_replay
	paused = false
	pause_button.text = "暂停"
	show()
	show_panel(clampi(page,0,panels.size()-1))
	next.grab_focus()

func close() -> void:
	narration.stop()
	if transition != null and transition.is_valid():
		transition.kill()
	hide()
	trace()

func show_panel(page: int) -> void:
	narration.stop()
	index = page
	age = 0
	var panel: Dictionary = panels[index]
	image.texture = load(str(panel["image"]))
	(art.get_node("PaperFill") as TextureRect).texture = image.texture
	backdrop.texture = image.texture
	heading.text = panel["title"]
	subtitle.text = panel["subtitle"]
	kicker.text = panel["kicker"]
	narrator.text = str(panel["speaker"])+"  /"
	caption.text = readable_caption(str(panel["text"]))
	caption.visible_characters = -1
	counter.text = ["壹","贰","叁","肆","伍"][index]+"    /    五"
	previous.disabled = index == 0
	next.text = ("返回御座 →" if replay else "宣赵明入殿 →") if index == panels.size()-1 else "继续 →"
	portrait.visible = panel.has("portrait")
	if portrait.visible:
		portrait.texture = load(str(panel["portrait"]))
	narration.say(str(panel["actor"]),str(panel["text"]))
	narration.player.stream_paused = paused or muted
	var duration := narration.player.stream.get_length() if narration.player.stream != null else 0.0
	page_duration = maxf(maxf(duration+1.0,float(caption.text.length())/5.5),8.0)
	if transition != null and transition.is_valid():
		transition.kill()
	fade.modulate.a = 1
	transition = create_tween()
	transition.tween_property(fade,"modulate:a",0.0,0.55)
	panel_changed.emit(index)
	trace()

func set_muted(value: bool) -> void:
	muted = value
	narration.mute(value)
	narration.player.stream_paused = muted or paused
	sound_button.text = "声音 关" if value else "声音 开"

func readable_caption(text: String) -> String:
	# Prefer a real sentence boundary so a final single character is not orphaned.
	if text.length() <= 38:
		return text
	var best := -1
	var distance := 999
	for i in range(17,mini(text.length()-1,45)):
		if text[i] in ["。","，","；","？"]:
			var d := absi(i-int(text.length()/2.0))
			if d < distance:
				distance = d
				best = i
	return text.substr(0,best+1)+"\n"+text.substr(best+1) if best >= 0 else text

func toggle_pause() -> void:
	paused = not paused
	pause_button.text = "继续播放" if paused else "暂停"
	narration.player.stream_paused = paused or muted
	if transition != null and transition.is_valid():
		if paused: transition.pause()
		else: transition.play()
	trace()

func advance() -> void:
	if index < panels.size()-1:
		show_panel(index+1)
	else:
		finish()

func back() -> void:
	if index > 0:
		show_panel(index-1)

func finish() -> void:
	if not visible:
		return
	close()
	completed.emit()

func _process(delta: float) -> void:
	if not visible:
		return
	if not paused:
		age += delta
		if age >= page_duration and index < panels.size()-1:
			advance()
	var p: Dictionary = panels[index]
	var from: Array = p["pan_from"]
	var to: Array = p["pan_to"]
	var t := clampf(age/page_duration,0,1)
	image.position = Vector2(21,12)+Vector2(float(from[0]),float(from[1])).lerp(Vector2(float(to[0]),float(to[1])),t)*0.15
	image.scale = Vector2.ONE*(1.0+t*0.012)
	portrait.position.x = 925-minf(age*8,25)
	portrait.modulate.a = minf(age/0.65,1)
	queue_redraw()
	motion_layer.queue_redraw()

func _draw() -> void:
	if not visible or panels.is_empty():
		return
	draw_rect(Rect2(72,96,1296,459),Color(0.7,0.6,0.4,0.65),false,1.2)
	for i in range(5):
		var rect := Rect2(75+i*260,571,251,2)
		draw_rect(rect,Color(1,1,1,0.12))
		if i <= index:
			rect.size.x *= 1.0 if i < index or index == 4 else clampf(age/page_duration,0,1)
			draw_rect(rect,TEAL if index == 2 else GOLD)

func draw_motion() -> void:
	var motion: String = panels[index]["motion"]
	for i in range(42):
		var x := 86+fposmod(i*127.7+age*(25 if motion == "rain" else 9),1264)
		var y := 108+fposmod(i*73.9+age*(180 if motion == "rain" else -16),287)
		if motion == "rain":
			motion_layer.draw_line(Vector2(x,y),Vector2(x-8,y+21),Color(0.7,0.8,0.85,0.3),1,true)
		else:
			motion_layer.draw_circle(Vector2(x,y),1.0+fmod(i,2),Color(0.4,0.9,0.85,0.32) if motion == "signal" else Color(0.95,0.7,0.3,0.32))
	if motion == "signal":
		var y := 108+fmod(age*35,287)
		motion_layer.draw_line(Vector2(90,y),Vector2(1350,y),Color(0.3,1,0.9,0.2),1.5)

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		match event.keycode:
			KEY_SPACE,KEY_RIGHT: advance()
			KEY_LEFT: back()
			KEY_ESCAPE: return_requested.emit()
			_: return
		get_viewport().set_input_as_handled()

func trace() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.qinPrologue=%s;" % JSON.stringify({"visible":visible,"page":index,"id":panels[index]["id"],"paused":paused,"replay":replay}),true)
