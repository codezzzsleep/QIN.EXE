class_name ChronicleDemo
extends Control
## A short non-authoritative example: dispatch, repair, move, arrival.
var age:=0.0
var active:=false
var reduced:=false
var cart: Texture2D
var caption: Label
var step:=0
const GOLD:=Color("#d7bd83")
func _ready() -> void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE;cart=load("res://assets/expedition/convoy.svg");draw.connect(paint)
 caption=Label.new();caption.position=Vector2(27,292);caption.size=Vector2(920,70);caption.add_theme_font_size_override("font_size",24);caption.add_theme_color_override("font_color",GOLD);caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(caption)
func _process(delta: float) -> void:
 if not is_visible_in_tree() or not active:return
 age+=delta;step=mini(3,int(age/2.5))
 caption.text=["① 点工匠，再点断桥：先让合适的人到场。","② 工匠搭好桥板，粮队仍停在安全的一岸。","③ 选中粮队，命令它过桥：车、人和粮一起移动。","④ 抵达才有回书。走错的代价会留在国库与史册。 "][step]
 queue_redraw()
func paint() -> void:
 draw_style_box(box(Color("#172c30")),Rect2(0,0,980,380))
 var a:=Vector2(180,178);var b:=Vector2(760,178)
 draw_colored_polygon(PackedVector2Array([Vector2(30,80),Vector2(870,80),Vector2(965,260),Vector2(90,260)]),Color("#777760"))
 draw_colored_polygon(PackedVector2Array([Vector2(435,80),Vector2(490,80),Vector2(565,260),Vector2(490,260)]),Color("#284d52"))
 draw_line(a,b,Color("#c0ac7e"),9,true)
 if age<4:draw_line(Vector2(455,178),Vector2(517,178),Color("#284d52"),16)
 else:
  for i in range(9):draw_line(Vector2(448+i*9,157),Vector2(448+i*9,202),Color("#cca36b"),6,true)
 var craft:=a.lerp(Vector2(465,160),clampf((age-.4)/2,0,1))
 for i in range(3):
  var p:=craft+Vector2(i*12,-15)
  draw_circle(p,5,Color("#bfa981"));draw_line(p+Vector2(0,7),p+Vector2(0,23),Color("#ac9471"),8,true)
 var p:=a.lerp(b,smoothstep(0,1,clampf((age-5)/2.5,0,1)))
 if cart!=null:draw_texture_rect(cart,Rect2(p-Vector2(54,43),Vector2(108,75)),false)
 draw_circle(a+Vector2(0,40),6,GOLD);draw_circle(b+Vector2(0,40),6,GOLD)
 # Visible demonstration cursor and selection pulse show where the command lands.
 var cursor:=Vector2(180,165).lerp(Vector2(468,166),clampf(age/2.2,0,1)) if step<2 else a.lerp(b,clampf((age-5)/2.5,0,1))
 var pulse:=5+sin(age*7)*2
 draw_arc(cursor,18+pulse,0,TAU,24,GOLD,2,true)
 draw_colored_polygon(PackedVector2Array([cursor,cursor+Vector2(3,24),cursor+Vector2(10,17),cursor+Vector2(22,16)]),Color("#efe6ce"))
 draw_line(b+Vector2(36,-5),b+Vector2(36,-60),GOLD,3,true)
 draw_colored_polygon(PackedVector2Array([b+Vector2(36,-60),b+Vector2(65,-52),b+Vector2(36,-41)]),Color("#142d30"))
func box(color: Color) -> StyleBoxFlat:
 var b:=StyleBoxFlat.new();b.bg_color=color;b.set_corner_radius_all(8);return b
