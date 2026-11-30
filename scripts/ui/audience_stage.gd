class_name AudienceStage
extends Control
## Separate foreground, people and architecture share one continuous audience.
var actors: Dictionary={}
var anchors: Dictionary={}
var background: TextureRect
var foreground: Control
var focus_actor:="zhao"
var chapter:="west"
var place:="command"
var known: Array=[]
var time:=0.0
var motion:=true
var suspended:=false
var exposed:=false
var camera_offset:=Vector2.ZERO
var advance:=0.0
var actor_names: Dictionary={}
var timber: ImageTexture

func _ready() -> void:
	name="LayeredImperialAudience";size=Vector2(1440,810);mouse_filter=Control.MOUSE_FILTER_IGNORE
	background=picture("res://assets/cinematic/palace.jpg",Vector2(-25,84),Vector2(1490,630))
	background.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.modulate=Color(.72,.75,.72)
	var floor:=Control.new();floor.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(floor);floor.draw.connect(draw_floor.bind(floor))
	foreground=Control.new();foreground.mouse_filter=Control.MOUSE_FILTER_IGNORE;foreground.draw.connect(draw_foreground.bind(foreground))

func picture(path: String,at: Vector2,dimensions: Vector2) -> TextureRect:
	var image:=TextureRect.new();image.texture=load(path);image.position=at;image.size=dimensions
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(image);return image

func configure(region: String,location: String,proofs: Array,reversal: bool,names: Dictionary) -> void:
	known=proofs.duplicate();actor_names=names
	var changed: bool=region!=chapter or location!=place or actors.is_empty() or reversal!=exposed
	chapter=region;place=location;exposed=reversal
	if changed:
		for actor in actors.values():actor.queue_free()
		actors.clear();anchors.clear()
		if foreground.is_inside_tree():remove_child(foreground)
		add_actor("emperor",Vector2(337,656),374)
		var witness: String={"west":"meng" if place=="grain" else "zhao","steppe":"steppe","markets":"merchant","monsoon":"meng","europe":"roman","americas":"navigator","paradox":"yan"}.get(chapter,"zhao")
		add_actor(witness,Vector2(1015,642),339)
		add_child(foreground)
	foreground.queue_redraw();queue_redraw()

func add_actor(id: String,feet: Vector2,height: float) -> void:
	var asset: String="zhao_exposed" if id=="zhao" and exposed else id
	var path: String="res://assets/audience/"+asset+".png"
	if not ResourceLoader.exists(path):return
	var texture: Texture2D=load(path)
	var dimensions:=Vector2(height*texture.get_width()/float(texture.get_height()),height)
	var actor:=picture(path,feet-Vector2(dimensions.x*.5,dimensions.y),dimensions)
	actor.pivot_offset=Vector2(dimensions.x*.5,dimensions.y)
	actors[id]=actor;anchors[id]=actor.position

func address(id: String) -> void:
	focus_actor=id

func _process(delta: float) -> void:
	if not is_visible_in_tree() or suspended:return
	if motion:time+=delta
	var cursor: Vector2=(get_local_mouse_position()/Vector2(1440,810)-Vector2(.5,.5)).clamp(Vector2(-.5,-.5),Vector2(.5,.5)) if motion else Vector2.ZERO
	var target:=Vector2(-12 if focus_actor=="emperor" else 10,-2) if motion else Vector2.ZERO
	camera_offset=camera_offset.lerp(target+cursor*7,minf(1,delta*2.5))
	advance=lerpf(advance,1 if exposed else 0,minf(1,delta*2))
	background.position=Vector2(-25,84)+camera_offset*.25
	for id in actors:
		var actor: TextureRect=actors[id]
		var active: bool=id==focus_actor
		var breath: float=sin(time*1.45+id.length())*.0018 if motion else 0
		var scale_value: float=1.025 if active and motion else 1.0
		actor.scale=actor.scale.lerp(Vector2(scale_value,scale_value+breath),minf(1,delta*4))
		var near:=Vector2(-26,17)*advance if id=="zhao" else Vector2.ZERO
		actor.position=anchors[id]+camera_offset*(1.15 if id=="emperor" else .65)+near
		actor.modulate=actor.modulate.lerp(Color.WHITE if active else Color(.73,.78,.76),minf(1,delta*3))
	queue_redraw()

func draw_floor(node: Control) -> void:
	for feet in [Vector2(337,650),Vector2(1015,636)]:
		node.draw_set_transform(feet,0,Vector2(1,.18));node.draw_circle(Vector2.ZERO,88,Color(0,0,0,.34))
	node.draw_set_transform(Vector2.ZERO)

func draw_foreground(node: Control) -> void:
	# The desk occludes the half-length cutouts naturally, instead of fading a
	# rectangular photograph over another photograph of the same character.
	node.draw_colored_polygon(PackedVector2Array([Vector2(425,516),Vector2(1126,516),Vector2(1239,626),Vector2(351,626)]),Color("#4d3828"))
	node.draw_colored_polygon(PackedVector2Array([Vector2(351,626),Vector2(1239,626),Vector2(1239,642),Vector2(351,642)]),Color("#211d18"))
	if timber==null:
		var wood:=Image.create(256,64,false,Image.FORMAT_RGB8)
		for y in range(64):
			for x in range(256):
				var grain: float=sin(y*.68+sin(x*.035)*.9)*.07+sin(y*2.3+x*.008)*.025
				wood.set_pixel(x,y,Color(.19+grain,.125+grain*.6,.07+grain*.35))
		timber=ImageTexture.create_from_image(wood)
	node.draw_texture_rect(timber,Rect2(351,593,888,49),false)
	for i in range(9):node.draw_line(Vector2(435+i*77,522),Vector2(370+i*104,621),Color(.65,.47,.27,.2),1,true)
	node.draw_line(Vector2(425,516),Vector2(1126,516),Color("#b29154"),2,true)
	for x in [525,728,931]:
		node.draw_colored_polygon(PackedVector2Array([Vector2(x,537),Vector2(x+123,537),Vector2(x+142,588),Vector2(x-14,588)]),Color("#c5af7a"))
		for y in [550,561,572]:node.draw_line(Vector2(x+12,y),Vector2(x+102,y),Color(.28,.23,.15,.45),1,true)
	for i in range(mini(known.size(),3)):node.draw_circle(Vector2(621+i*203,548),5,Color("#7bc9af"))
	node.draw_rect(Rect2(414,572,54,36),Color("#85372a"))
	node.draw_colored_polygon(PackedVector2Array([Vector2(414,572),Vector2(426,560),Vector2(478,560),Vector2(468,572)]),Color("#bd9860"))
	node.draw_circle(Vector2(449,555),12,Color("#8c7851"))
	# Near pillars frame the shot and remain in front of actors and the floor.
	for x in [14,1381]:
		node.draw_rect(Rect2(x,92,44,539),Color("#231c19"))
		node.draw_rect(Rect2(x+7,92,6,539),Color(.55,.37,.22,.35))
		node.draw_rect(Rect2(x-8,602,60,25),Color("#49392a"))

func _draw() -> void:
	if not motion:return
	for i in range(12):
		var p:=Vector2(498+fmod(i*83.0+time*4,680),172+fmod(i*41.0-time*5+600,385))
		draw_circle(p,1.1,Color(.95,.8,.5,.2))
	if focus_actor=="terminal":
		var x: float=1150+sin(time*.7)*3
		draw_arc(Vector2(x,322),53,0,TAU,48,Color(.3,.9,.87,.7),2,true)
		draw_arc(Vector2(x,322),37,time*.3,time*.3+PI*1.65,40,Color(.3,.9,.87,.5),1.5,true)
