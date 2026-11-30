class_name ConquestRouteMap
extends Control
## Abstract theatre map. Sites reflect victories without drawing modern borders.

const FONT = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const POINTS := [Vector2(.69,.48), Vector2(.56,.26), Vector2(.57,.65), Vector2(.44,.56),
	Vector2(.32,.37), Vector2(.77,.75), Vector2(.13,.58)]
const THEATRES := ["秦", "北方与中亚", "南亚河谷", "西亚与尼罗", "地中海", "季风岛链", "跨洋新洲"]
const LAND := [
	[Vector2(.23,.27),Vector2(.34,.16),Vector2(.57,.17),Vector2(.74,.24),
	 Vector2(.90,.32),Vector2(.83,.48),Vector2(.75,.50),Vector2(.75,.67),
	 Vector2(.82,.77),Vector2(.67,.79),Vector2(.59,.71),Vector2(.50,.67),
	 Vector2(.47,.82),Vector2(.36,.79),Vector2(.31,.70),Vector2(.33,.52),
	 Vector2(.26,.43)],
	[Vector2(.04,.26),Vector2(.15,.19),Vector2(.23,.34),Vector2(.18,.53),
	 Vector2(.12,.56),Vector2(.18,.72),Vector2(.13,.87),Vector2(.08,.67),Vector2(.04,.53)],
	[Vector2(.78,.72),Vector2(.84,.68),Vector2(.91,.72),Vector2(.95,.77),
	 Vector2(.91,.86),Vector2(.83,.82)]
]
var first_wins: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_EXPAND_FILL

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1e302e"))
	for outline in LAND:
		var vertices := PackedVector2Array()
		for point in outline:
			vertices.append(point * size)
		draw_colored_polygon(vertices, Color("#5c7258"))
		vertices.append(vertices[0])
		draw_polyline(vertices, Color("#899278"), 1.0, true)
	for index in range(POINTS.size()):
		var completed := first_wins.has("Q12") if index == 0 else first_wins.has("W%d03" % index)
		var from: Vector2 = POINTS[index] * size
		if index > 0:
			draw_line(POINTS[index - 1] * size, from, Color("#dabb7d") if completed else Color("#879482"), 2.0, true)
		draw_circle(from, 5.0, Color("#f0ca87") if completed else Color("#b1bdaf"))
		draw_string(FONT, from + Vector2(7, -7), THEATRES[index],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#eee7cb"))
