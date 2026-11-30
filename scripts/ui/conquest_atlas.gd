class_name ConquestAtlas
extends Control
## An interactive theatre map. Links follow the actual prerequisite graph.

const FONT = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const NAME_FONT = preload("res://assets/conquest/NotoSerifCJKsc-SemiBold-Conquest.otf")
const CENTRAL_RELIEF = preload("res://assets/conquest/atlas_central.webp")
const WORLD_RELIEF = preload("res://assets/conquest/atlas_world.webp")
const RIVER := [Vector2(.106,.46), Vector2(.145,.426), Vector2(.21,.396), Vector2(.25,.367),
	Vector2(.274,.37), Vector2(.321,.405), Vector2(.367,.422), Vector2(.404,.404), Vector2(.48,.386),
	Vector2(.51,.389), Vector2(.566,.41), Vector2(.603,.422), Vector2(.654,.399), Vector2(.711,.364),
	Vector2(.78,.341), Vector2(.841,.345), Vector2(.90,.413)]
const SOUTH_RIVER := [Vector2(.19,.672), Vector2(.246,.66), Vector2(.292,.68), Vector2(.356,.704),
	Vector2(.407,.69), Vector2(.442,.668), Vector2(.485,.66), Vector2(.546,.688), Vector2(.612,.686),
	Vector2(.697,.648), Vector2(.741,.603), Vector2(.807,.574), Vector2(.837,.546)]
const QIN := Vector2(0.19, 0.52)
const CENTRAL_SITES := [Vector2(.31,.56), Vector2(.45,.56), Vector2(.49,.39), Vector2(.61,.30),
	Vector2(.75,.19), Vector2(.54,.57), Vector2(.66,.50), Vector2(.51,.73), Vector2(.67,.71),
	Vector2(.78,.77), Vector2(.87,.18), Vector2(.82,.44)]
const WORLD_SITES := [Vector2(.66,.24), Vector2(.81,.50), Vector2(.51,.58),
	Vector2(.36,.29), Vector2(.87,.75), Vector2(.15,.62)]
const CENTRAL_REGIONS := [
	["秦", Vector2(.19,.65)], ["韩", Vector2(.43,.48)], ["赵", Vector2(.56,.22)],
	["魏", Vector2(.63,.59)], ["楚", Vector2(.59,.87)], ["燕", Vector2(.78,.12)], ["齐", Vector2(.80,.36)]
]

var sites: Dictionary = {}
var won: Dictionary = {}
var world := false
var opening := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	if not opening:
		custom_minimum_size = Vector2(460, 396)
	resized.connect(queue_redraw)

func site_point(id: String) -> Vector2:
	if id.begins_with("Q"):
		return CENTRAL_SITES[clampi(id.substr(1).to_int() - 1, 0, CENTRAL_SITES.size() - 1)]
	var zone := clampi(id.substr(1, 1).to_int() - 1, 0, WORLD_SITES.size() - 1)
	var slot := clampi(id.right(1).to_int() - 1, 0, 2)
	return WORLD_SITES[zone] + [Vector2(-.061,-.052), Vector2(.052,-.037), Vector2(0,.061)][slot]

func _draw() -> void:
	if opening:
		_draw_opening()
		return
	draw_texture_rect(WORLD_RELIEF if world else CENTRAL_RELIEF, Rect2(Vector2.ZERO, size), false)
	draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color("#a5966a98"), false, 1.0)
	draw_rect(Rect2(Vector2(6, 6), size - Vector2(12, 12)), Color("#a5966a48"), false, 1.0)
	if world:
		var groups := ["北方与中亚", "南亚河谷", "西亚与尼罗", "地中海", "季风岛链", "跨洋新洲"]
		for zone in range(WORLD_SITES.size()):
			var at: Vector2 = WORLD_SITES[zone] * size
			_place_name(groups[zone], at + Vector2(-44, -41), FONT, 17, Color("#f1e7c7"))
	else:
		_draw_river(RIVER)
		_draw_river(SOUTH_RIVER)
		for named in CENTRAL_REGIONS:
			_place_name(named[0], named[1] * size, NAME_FONT, 28, Color("#e5d8af"))
	for id in sites:
		var point := site_point(id) * size
		for prior in sites[id].get("prereqs", []):
			if sites.has(prior):
				_route(site_point(prior) * size, point, won.has(prior) and won.has(id))
	if not world:
		_route(QIN * size, site_point("Q01") * size, true)
		draw_circle(QIN * size, 7.0, Color("#5c3e29"), true, -1, true)
		draw_arc(QIN * size, 7.0, 0, TAU, 18, Color("#ffe1a0"), 1.8, true)
		_place_name("秦军前营", QIN * size + Vector2(-30, 24), FONT, 13, Color("#f9eac2"))
	_draw_compass()

func _draw_opening() -> void:
	var area := Rect2(Vector2(size.x * 0.25, size.y * 0.04), Vector2(size.x * 0.75, size.y * 0.93))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1c3335"))
	draw_texture_rect(CENTRAL_RELIEF, area, false, Color("#c5c9b3"))
	for line in [RIVER, SOUTH_RIVER]:
		var points := PackedVector2Array()
		for point in line:
			points.append(area.position + point * area.size)
		draw_polyline(points, Color("#567e7a"), 3.0, true)
	var capital := area.position + Vector2(0.248, 0.529) * area.size
	var xinzheng := area.position + Vector2(0.477, 0.498) * area.size
	_route(capital, xinzheng, true)
	for marker in [[capital, "咸阳"], [xinzheng, "新郑"]]:
		draw_circle(marker[0], 5.0, Color("#4f3823"), true, -1.0, true)
		draw_arc(marker[0], 5.0, 0, TAU, 18, Color("#f8dda0"), 1.2, true)
		_place_name(marker[1], marker[0] + Vector2(-14, 22), FONT, 17, Color("#fbeecc"))
	var nations := [["秦", Vector2(.188,.48)], ["韩", Vector2(.464,.415)], ["赵", Vector2(.544,.29)],
		["魏", Vector2(.622,.525)], ["楚", Vector2(.591,.76)], ["燕", Vector2(.77,.165)], ["齐", Vector2(.801,.39)]]
	for nation in nations:
		var at: Vector2 = area.position + nation[1] * area.size
		_place_name(nation[0], at, NAME_FONT, 32, Color("#ffd38d") if nation[0] == "秦" else Color("#f5e8ca"))
	_draw_compass()
	_place_name("战国七雄 · 方位示意", area.position + Vector2(40, area.size.y - 32), FONT, 16, Color("#e6d9b6"))

func _place_name(text: String, at: Vector2, typeface: Font, points: int, pigment: Color) -> void:
	draw_string_outline(typeface, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 4, Color("#3b3e30a8"))
	draw_string(typeface, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, pigment)

func _draw_river(waypoints: Array) -> void:
	var bends := Curve2D.new()
	bends.bake_interval = 3.0
	for index in range(waypoints.size()):
		var p: Vector2 = waypoints[index] * size
		var before: Vector2 = waypoints[maxi(0, index - 1)] * size
		var after: Vector2 = waypoints[mini(waypoints.size() - 1, index + 1)] * size
		var tangent := (after - before) * 0.18
		bends.add_point(p, -tangent, tangent)
	var path := bends.get_baked_points()
	draw_polyline(path, Color("#3f5751b8"), 5, true)
	draw_polyline(path, Color("#7eaa98"), 2.5, true)

func _draw_compass() -> void:
	var at := Vector2(size.x - 56, size.y - 53)
	draw_arc(at, 22, 0, TAU, 36, Color("#d7c5959c"), 1.0, true)
	draw_line(at - Vector2(24, 0), at + Vector2(24, 0), Color("#d7c59577"), 1.0, true)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0,-17), at + Vector2(5,6),
		at + Vector2(0,3), at + Vector2(-5,6)]), Color("#dac791"))
	draw_string(FONT, at + Vector2(-6, -29), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ddcea2"))

func _route(a: Vector2, b: Vector2, established: bool) -> void:
	if established:
		draw_line(a, b, Color("#674d2b"), 5.0, true)
		draw_line(a, b, Color("#f1d399"), 2.5, true)
	else:
		draw_dashed_line(a, b, Color("#eee6b887"), 1.6, 6.0, true, true)
