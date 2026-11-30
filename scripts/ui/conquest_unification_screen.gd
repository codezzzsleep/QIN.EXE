class_name ConquestUnificationScreen
extends Control

signal finished

const SHOW_SECONDS := 36.0
const REALMS := ["韩", "赵", "魏", "楚", "燕", "齐"]
const SITES := [Vector2(0.46, 0.59), Vector2(0.50, 0.30), Vector2(0.61, 0.48),
	Vector2(0.57, 0.73), Vector2(0.71, 0.27), Vector2(0.78, 0.48)]
const CHINA := [Vector2(.12,.59),Vector2(.16,.39),Vector2(.31,.26),Vector2(.44,.32),
	Vector2(.52,.19),Vector2(.72,.13),Vector2(.86,.29),Vector2(.91,.41),Vector2(.80,.57),
	Vector2(.73,.71),Vector2(.57,.83),Vector2(.42,.79),Vector2(.29,.91),Vector2(.24,.71)]
var elapsed := 0.0
var headline: Label
var history_line: Label
var _done := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.position = Vector2(45, 35)
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	headline = Label.new()
	headline.text = "前221年 · 秦始皇帝"
	headline.add_theme_color_override("font_color", Color("#f4d596"))
	headline.add_theme_font_size_override("font_size", 42)
	column.add_child(headline)
	history_line = Label.new()
	history_line.text = "六国归秦。你即皇帝位，始称秦始皇。"
	history_line.add_theme_color_override("font_color", Color("#dae3cf"))
	history_line.add_theme_font_size_override("font_size", 20)
	column.add_child(history_line)
	var row := HBoxContainer.new()
	column.add_child(row)
	var skip := Button.new()
	skip.text = "继续 · 查看战果"
	skip.pressed.connect(_finish)
	row.add_child(skip)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= 13.0:
		history_line.text = "粮道已通，军队已备。远征地图将展开，先往哪走由你决定。"
	queue_redraw()
	if elapsed >= SHOW_SECONDS:
		_finish()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finish()

func _finish() -> void:
	if not _done:
		_done = true
		finished.emit()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#162520"))
	var area := Rect2(size * Vector2(.09,.30), size * Vector2(.65,.61))
	var points := PackedVector2Array()
	for point in CHINA:
		points.append(area.position + point * area.size)
	draw_colored_polygon(points, Color("#616e52").lerp(Color("#9b6d46"), clampf(elapsed / 18.0, 0.0, 1.0)))
	points.append(points[0])
	draw_polyline(points, Color("#c8ad73"), 2.0, true)
	var font: Font = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	for index in range(SITES.size()):
		var site: Vector2 = area.position + SITES[index] * area.size
		var shown := clampf((elapsed - index * 2.0) / 1.2, 0.12, 1.0)
		draw_circle(site, 5, Color("#f3d38b", shown))
		draw_string(font, site + Vector2(8, -6), REALMS[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#f2eaac", shown))
	var origin := Vector2(size.x * 0.71, size.y * 0.57)
	draw_line(origin, Vector2(size.x * 0.91, size.y * 0.47), Color("#80b8aa"), 2.0, true)
	draw_line(origin, Vector2(size.x * 0.89, size.y * 0.73), Color("#80b8aa"), 2.0, true)
	draw_string(font, origin + Vector2(24, -37), "世界航路", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#a5d2bc"))
