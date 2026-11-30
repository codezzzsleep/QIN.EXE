class_name FutureSightOverlay
extends Control
## Diegetic light over the same Qin photograph; no replacement actor or AI video call.
var age:=0.0
var paused:=false
func _ready():mouse_filter=Control.MOUSE_FILTER_IGNORE;draw.connect(paint)
func _process(delta: float):
 if not paused:age+=delta;queue_redraw()
func paint():
 var w:=size.x;var h:=size.y
 var glow:=Color(.2,.76,.74,.07+sin(age*.7)*.025)
 draw_rect(Rect2(0,0,w,h),glow)
 var scan:=fmod(age*41,h)
 draw_line(Vector2(w*.12,scan),Vector2(w*.88,scan),Color(.33,.9,.87,.22),1.5,true)
 for i in range(9):
  var x:=w*(.2+i*.075)
  var y:=h*(.5+sin(i*.8+age*.17)*.12)
  var point:=Vector2(x,y)
  draw_arc(point,5,0,TAU,16,Color(.35,.9,.85,.45),1,true)
  if i>0:
   var last:=Vector2(w*(.2+(i-1)*.075),h*(.5+sin((i-1)*.8+age*.17)*.12))
   draw_line(last,point,Color(.35,.9,.85,.25),1,true)
 var start:=Vector2(w*.14,h*.16);var end:=Vector2(w*.86,h*.84)
 for p in [start,Vector2(end.x,start.y),end,Vector2(start.x,end.y)]:
  var dx: float=1 if p.x<w*.5 else -1;var dy: float=1 if p.y<h*.5 else -1
  draw_line(p,p+Vector2(dx*24,0),Color(.45,.95,.87,.65),2,true);draw_line(p,p+Vector2(0,dy*18),Color(.45,.95,.87,.65),2,true)
