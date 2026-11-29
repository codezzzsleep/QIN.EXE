class_name SceneContinuity
extends Control
## A short dissolve from the actual last rendered view; the score lives elsewhere.
var surface: TextureRect
var fade: Tween
var active:=false
var progress:=1.0
var changes:=0
var enabled:=true

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(1440,810)
	surface=TextureRect.new();surface.size=size
	surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	surface.stretch_mode=TextureRect.STRETCH_SCALE
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(surface);hide()

func dissolve(seconds: float=.32) -> void:
	changes+=1
	if not enabled or DisplayServer.get_name()=="headless" or not is_visible_in_tree() and not get_parent().is_visible_in_tree():return
	var picture:=get_viewport().get_texture().get_image()
	if picture==null or picture.is_empty():return
	var canvas: Control=get_parent()
	var area:=Rect2i(canvas.get_global_rect())
	area=area.intersection(Rect2i(Vector2i.ZERO,picture.get_size()))
	if not area.has_area():return
	picture=picture.get_region(area)
	if fade!=null and fade.is_valid():fade.kill()
	surface.texture=ImageTexture.create_from_image(picture)
	surface.modulate=Color.WHITE;progress=0;active=true
	mouse_filter=Control.MOUSE_FILTER_STOP;show()
	fade=create_tween()
	fade.tween_property(surface,"modulate:a",0.0,seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.parallel().tween_property(self,"progress",1.0,seconds)
	fade.tween_callback(stop)

func stop() -> void:
	active=false;progress=1;mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()
	if is_instance_valid(surface):surface.texture=null
