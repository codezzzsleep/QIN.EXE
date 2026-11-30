class_name ConquestAtlas
extends Control
## An interactive theatre map. Links follow the actual prerequisite graph.

const FONT = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const QIN := Vector2(0.19, 0.52)
const CENTRAL_SITES := [Vector2(.31,.56), Vector2(.45,.56), Vector2(.49,.39), Vector2(.61,.30),
	Vector2(.75,.19), Vector2(.54,.57), Vector2(.66,.50), Vector2(.51,.73), Vector2(.67,.71),
	Vector2(.78,.77), Vector2(.87,.18), Vector2(.82,.44)]
const WORLD_SITES := [Vector2(.66,.24), Vector2(.81,.50), Vector2(.51,.58),
	Vector2(.36,.29), Vector2(.87,.75), Vector2(.15,.62)]
const SHORES := [
	[Vector2(.22,.20), Vector2(.31,.10), Vector2(.42,.13), Vector2(.53,.09), Vector2(.62,.16),
		Vector2(.78,.15), Vector2(.93,.28), Vector2(.89,.40), Vector2(.81,.46), Vector2(.82,.58), Vector2(.76,.66),
		Vector2(.67,.60), Vector2(.62,.72), Vector2(.54,.78), Vector2(.49,.67), Vector2(.38,.64),
		Vector2(.27,.51), Vector2(.27,.39), Vector2(.22,.33)],
	[Vector2(.32,.44), Vector2(.46,.43), Vector2(.57,.52), Vector2(.54,.64), Vector2(.46,.79),
		Vector2(.39,.94), Vector2(.34,.87), Vector2(.36,.72), Vector2(.29,.58)],
	[Vector2(.04,.49), Vector2(.17,.51), Vector2(.26,.63), Vector2(.24,.76), Vector2(.16,.83), Vector2(.12,.93),
		Vector2(.074,.86), Vector2(.087,.71), Vector2(.04,.62)],
	[Vector2(.78,.71), Vector2(.86,.65), Vector2(.96,.71), Vector2(.95,.83), Vector2(.86,.90), Vector2(.79,.84)]
]
const CENTRAL_LAND := [[Vector2(.07,.35), Vector2(.12,.23), Vector2(.26,.17), Vector2(.36,.22),
	Vector2(.49,.25), Vector2(.61,.17), Vector2(.71,.10), Vector2(.86,.13), Vector2(.96,.20), Vector2(.92,.32),
	Vector2(.88,.38), Vector2(.91,.44), Vector2(.83,.52), Vector2(.88,.64), Vector2(.81,.79), Vector2(.65,.88),
	Vector2(.51,.88), Vector2(.41,.82), Vector2(.28,.89), Vector2(.16,.72), Vector2(.08,.61)]]
const CENTRAL_REGIONS := [
	["秦", Vector2(.19,.65)], ["韩", Vector2(.43,.48)], ["赵", Vector2(.56,.22)],
	["魏", Vector2(.63,.59)], ["楚", Vector2(.59,.87)], ["燕", Vector2(.78,.12)], ["齐", Vector2(.80,.36)]
]

var sites: Dictionary = {}
var won: Dictionary = {}
var world := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(460, 396)
	resized.connect(queue_redraw)

func site_point(id: String) -> Vector2:
	if id.begins_with("Q"):
		return CENTRAL_SITES[clampi(id.substr(1).to_int() - 1, 0, CENTRAL_SITES.size() - 1)]
	var zone := clampi(id.substr(1, 1).to_int() - 1, 0, WORLD_SITES.size() - 1)
	var slot := clampi(id.right(1).to_int() - 1, 0, 2)
	return WORLD_SITES[zone] + [Vector2(-.061,-.052), Vector2(.052,-.037), Vector2(0,.061)][slot]

func _draw() -> void:
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#274f51")
	surface.border_color = Color("#72968c")
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(10)
	draw_style_box(surface, Rect2(Vector2.ZERO, size))
	for row in range(1, 8):
		var y := size.y * row / 8.0
		draw_line(Vector2(7, y), Vector2(size.x - 7.0, y), Color("#597b761d"), 1.0)
	_draw_shores(SHORES if world else CENTRAL_LAND)
	if world:
		for zone in range(1, 7):
			var groups := ["北方与中亚", "南亚河谷", "西亚与尼罗", "地中海", "季风岛链", "跨洋新洲"]
			var at: Vector2 = WORLD_SITES[zone - 1] * size
			draw_string(FONT, at + Vector2(-36, -48), groups[zone - 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#d0ddbb"))
	else:
		_draw_central_detail()
	for id in sites:
		var point := site_point(id) * size
		for prior in sites[id].get("prereqs", []):
			if sites.has(prior):
				_route(site_point(prior) * size, point, won.has(prior) and won.has(id))
	if not world:
		_route(QIN * size, site_point("Q01") * size, true)
		draw_circle(QIN * size, 7.0, Color("#e6c488"))

func _draw_shores(outlines: Array) -> void:
	for outline in outlines:
		var perimeter := PackedVector2Array()
		for point in outline:
			perimeter.append(point * size)
		draw_colored_polygon(perimeter, Color("#698b6e"))
		perimeter.append(perimeter[0])
		draw_polyline(perimeter, Color("#a6b89a"), 2.0, true)

func _draw_central_detail() -> void:
	var river := PackedVector2Array()
	for mark in [Vector2(.13,.42),Vector2(.25,.36),Vector2(.34,.41),Vector2(.50,.39),
		Vector2(.61,.43),Vector2(.69,.37),Vector2(.84,.35),Vector2(.91,.43)]:
		river.append(mark * size)
	draw_polyline(river, Color("#a6c9ac"), 3.0, true)
	for named in CENTRAL_REGIONS:
		var at: Vector2 = named[1] * size
		draw_string(FONT, at, named[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("#e5dbc5"))

func _route(a: Vector2, b: Vector2, established: bool) -> void:
	if established:
		draw_line(a, b, Color("#ecd196"), 2.2, true)
	else:
		draw_dashed_line(a, b, Color("#c6d1b26a"), 1.2, 5.0, true, true)
