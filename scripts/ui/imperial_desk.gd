class_name ImperialDesk
extends Control
## Tactile presentation only. Drafts, costs and execution remain in ScenarioCore.
signal route_selected(index: int)
signal review_requested
signal seal_started
signal seal_released
signal return_requested
const BASE := Vector2(1440,810)
const GOLD := Color("#dec28d")
const PAPER := Color("#d9c39c")
const INK := Color("#30281f")
var title: Label
var facts: Label
var budget: Label
var warning: Label
var caption: Label
var signature: Label
var seal: Button
var progress: ProgressBar
var routes: Array[Button]=[]
var map: Control
var slip_drawings: Array[Control]=[]
var selected_index := 0
var inspected := false
var pressing := false
var press_fraction := 0.0
var route_age := 0.0
var route_points: Array=[]
var moving := true
var selection_tween: Tween
var route_hint: Label
var seal_art: TextureRect

func _ready() -> void:
	name="ImperialDesk"
	size=BASE
	mouse_filter=Control.MOUSE_FILTER_STOP
	var table:=TextureRect.new()
	table.texture=load("res://assets/presence/command_table.jpg")
	table.size=BASE
	table.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	table.modulate=Color(0.68,0.68,0.68)
	table.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(table)
	var bottom:=Gradient.new()
	bottom.colors=PackedColorArray([Color(0.03,0.025,0.02,0),Color(0.025,0.02,0.015,0.95)])
	var gradient:=GradientTexture2D.new()
	gradient.gradient=bottom
	gradient.fill_to=Vector2(0,1)
	var shadow:=TextureRect.new()
	shadow.texture=gradient
	shadow.position=Vector2(0,360)
	shadow.size=Vector2(1440,450)
	shadow.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(shadow)
	label_at(self,"御 案   /   三 策 待 裁",Vector2(70,37),Vector2(720,35),18,GOLD)
	title=label_at(self,"",Vector2(68,88),Vector2(1260,70),43,Color("#f1e3c7"))
	map=Control.new()
	map.position=Vector2(58,176)
	map.size=Vector2(806,330)
	map.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(map)
	map.draw.connect(draw_map)
	label_at(map,"秦军",Vector2(25,253),Vector2(150,32),20,INK)
	label_at(map,"谷口",Vector2(605,108),Vector2(150,32),20,INK)
	route_hint=label_at(map,"一枚简牍，一种去路。尚未发令。",Vector2(22,4),Vector2(750,30),17,INK)
	route_hint.add_theme_color_override("font_color",Color("#f0dfbd"))
	var hint_backing:=StyleBoxFlat.new()
	hint_backing.bg_color=Color(0.09,0.075,0.055,0.9)
	hint_backing.set_content_margin_all(7)
	route_hint.add_theme_stylebox_override("normal",hint_backing)
	for i in range(3):
		var index:=i
		var drawing:=Control.new()
		drawing.position=Vector2(70+i*281,529)
		drawing.size=Vector2(264,147)
		drawing.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(drawing)
		slip_drawings.append(drawing)
		drawing.draw.connect(draw_slip.bind(index))
		var b:=button_at(self,"",Vector2(70+i*281,529),Vector2(264,147),func():route_selected.emit(index))
		b.name="Mandate%d" % i
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size",21)
		for kind in ["normal","hover","pressed","focus"]:
			var style:=StyleBoxFlat.new()
			style.bg_color=Color(0.9,0.77,0.5,0.05) if kind in ["hover","focus"] else Color.TRANSPARENT
			style.set_content_margin_all(20)
			style.border_color=GOLD if kind=="focus" else Color.TRANSPARENT
			style.set_border_width_all(2 if kind=="focus" else 0)
			b.add_theme_stylebox_override(kind,style)
		routes.append(b)
	var slip:=Control.new()
	slip.position=Vector2(941,178)
	slip.size=Vector2(423,435)
	slip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(slip)
	slip.draw.connect(func():
		slip.draw_rect(Rect2(8,8,423,435),Color(0,0,0,0.35))
		slip.draw_rect(Rect2(0,0,423,435),PAPER)
		for i in range(14):slip.draw_line(Vector2(16+i*30,3),Vector2(16+i*30,432),Color(0.33,0.24,0.14,0.07),1)
		slip.draw_line(Vector2(18,72),Vector2(405,72),Color(0.35,0.24,0.12,0.4),1)
	)
	budget=label_at(self,"",Vector2(967,197),Vector2(368,41),21,Color("#673c25"))
	facts=label_at(self,"",Vector2(967,270),Vector2(365,270),22,INK)
	signature=label_at(self,"",Vector2(967,562),Vector2(368,36),17,Color("#715137"))
	warning=label_at(self,"",Vector2(73,693),Vector2(778,42),18,Color("#ebd8b5"))
	caption=label_at(self,"",Vector2(302,750),Vector2(570,40),15,GOLD)
	button_at(self,"收回简牍 · 返回奏对",Vector2(70,744),Vector2(215,44),func():return_requested.emit()).add_theme_font_size_override("font_size",17)
	seal_art=TextureRect.new()
	seal_art.texture=load("res://assets/cinematic/imperial_seal.png")
	seal_art.position=Vector2(1191,605)
	seal_art.size=Vector2(90,90)
	seal_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	seal_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(seal_art)
	seal=button_at(self,"检视这道诏令 →",Vector2(943,679),Vector2(420,76),func():review_requested.emit())
	seal.name="DeliberateSeal"
	seal.add_theme_font_size_override("font_size",23)
	seal.button_down.connect(func():seal_started.emit())
	seal.button_up.connect(func():seal_released.emit())
	seal.mouse_exited.connect(func():if pressing:seal_released.emit())
	seal.focus_exited.connect(func():if pressing:seal_released.emit())
	progress=ProgressBar.new()
	progress.position=Vector2(944,766)
	progress.size=Vector2(418,5)
	progress.max_value=0.9
	progress.show_percentage=false
	var fill:=StyleBoxFlat.new()
	fill.bg_color=Color("#a94c37")
	progress.add_theme_stylebox_override("fill",fill)
	add_child(progress)
	route_points=[PackedVector2Array([Vector2(75,225),Vector2(250,190),Vector2(410,92),Vector2(640,75)]),PackedVector2Array([Vector2(75,225),Vector2(300,260),Vector2(460,150),Vector2(640,75)]),PackedVector2Array([Vector2(75,225),Vector2(280,70),Vector2(470,36),Vector2(640,75)])]
	hide()

func label_at(parent: Node,text: String,pos: Vector2,dimensions: Vector2,font_size: int,color: Color) -> Label:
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

func button_at(parent: Node,text: String,pos: Vector2,dimensions: Vector2,callback: Callable) -> Button:
	var b:=Button.new()
	b.text=text
	b.position=pos
	b.size=dimensions
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color",GOLD)
	b.add_theme_color_override("font_hover_color",Color("#f9ead0"))
	b.add_theme_color_override("font_focus_color",Color("#f9ead0"))
	b.add_theme_color_override("font_disabled_color",Color("#91877b"))
	for kind in ["normal","hover","pressed","focus","disabled"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("#251d18") if kind=="normal" else Color("#3d2b21")
		style.border_color=GOLD if kind in ["hover","focus"] else Color("#796148")
		style.set_border_width_all(1)
		style.set_content_margin_all(10)
		b.add_theme_stylebox_override(kind,style)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func refresh_choices(choices: Array,chosen: String,reviewed: bool,actor_name: String) -> void:
	var changed:=false
	for i in range(choices.size()):
		if choices[i]["id"]==chosen and selected_index!=i:
			selected_index=i
			changed=true
		routes[i].text="%s 策\n%s" % [["一","二","三"][i],choices[i]["label"]]
		routes[i].modulate=Color.WHITE
	inspected=reviewed
	signature.text="承办 · "+actor_name+("   /   已检视，待御玺" if reviewed else "   /   请先检视")
	if changed:
		route_age=0
		if selection_tween!=null and selection_tween.is_valid():selection_tween.kill()
		selection_tween=create_tween().set_parallel(true)
		for i in range(routes.size()):
			var target:=Vector2(70+i*281,518 if i==selected_index else 535)
			selection_tween.tween_property(routes[i],"position",target,0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			selection_tween.tween_property(slip_drawings[i],"position",target,0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for drawing in slip_drawings:drawing.queue_redraw()
	map.queue_redraw()

func draw_slip(index: int) -> void:
	var drawing:=slip_drawings[index]
	var chosen:=index==selected_index
	drawing.draw_rect(Rect2(6,7,264,147),Color(0,0,0,0.45))
	drawing.draw_rect(Rect2(0,0,264,147),Color("#423025") if chosen else Color("#29221c"))
	for x in range(7):
		drawing.draw_line(Vector2(8+x*40,2),Vector2(8+x*40,145),Color(0.9,0.72,0.45,0.07),1)
	drawing.draw_line(Vector2(0,12),Vector2(264,12),Color("#845c3c"),2)
	drawing.draw_line(Vector2(0,137),Vector2(264,137),Color("#845c3c"),2)
	drawing.draw_rect(Rect2(0,0,264,147),GOLD if chosen else Color("#6e5540"),false,2 if chosen else 1)
	if chosen:drawing.draw_rect(Rect2(245,4,7,139),Color("#9a3b2c"))

func draw_map() -> void:
	if route_points.is_empty():return
	for i in range(3):
		var points: PackedVector2Array=route_points[i]
		var chosen:=i==selected_index
		map.draw_polyline(points,Color("#762c24") if chosen else Color(0.25,0.21,0.15,0.25),5 if chosen else 1.5,true)
		for point in points:map.draw_circle(point,6 if chosen else 3,Color("#762c24") if chosen else Color(0.25,0.21,0.15,0.3))
	var route: PackedVector2Array=route_points[selected_index]
	var progress_along:=fposmod(route_age/2.8,1)*3
	var section:=mini(int(progress_along),2)
	map.draw_circle(route[section].lerp(route[section+1],fmod(progress_along,1)),5,Color("#b6813d"))
	map.draw_circle(Vector2(75,225),16,Color("#5c251f"))
	map.draw_circle(Vector2(640,75),21,Color("#5c251f"),false,3,true)

func _process(delta: float) -> void:
	if not visible:return
	if moving:route_age+=delta
	seal_art.position.y=605+press_fraction*24
	seal_art.rotation=-0.08*(1-press_fraction)
	seal_art.modulate.a=1 if inspected else 0.55
	map.queue_redraw()
