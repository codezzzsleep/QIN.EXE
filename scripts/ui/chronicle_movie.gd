class_name ChronicleMovie
extends Control
## Same clip in native Theora and browser HTML video, with a still fallback.
var poster: TextureRect
var player: VideoStreamPlayer
var clip:=""
var suspended:=false
var browser_active:=false
var timer:=0.0
var elapsed:=0.0
var motion:=true
var is_paused:=false

func _ready() -> void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE;clip_contents=true
 poster=TextureRect.new();poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;poster.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;poster.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(poster)
 player=VideoStreamPlayer.new();player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);player.expand=true;player.volume=0;player.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(player)

func open(id: String,image_path: String) -> void:
 stop();clip=id;elapsed=0;poster.texture=load(image_path)
 var path: String="res://assets/chronicle/"+id+".ogv"
 if not OS.has_feature("web") and FileAccess.file_exists(path):player.stream=load(path);player.play()

func stop() -> void:
 var stopping_clip:=clip
 clip="";browser_active=false
 if is_instance_valid(player):player.stop();player.stream=null
 if OS.has_feature("web"):
  JavaScriptBridge.eval("if(window.qinFilmVideo && window.qinFilmVideo.dataset.clip===%s){window.qinFilmVideo.pause();window.qinFilmVideo.remove();window.qinFilmVideo=null;}"%JSON.stringify(stopping_clip),true)

func _process(delta: float) -> void:
 var active: bool=is_visible_in_tree() and not clip.is_empty()
 if not active:
  if browser_active:stop()
  return
 if not is_paused:elapsed+=delta
 if not OS.has_feature("web"):
  player.set_anchors_preset(Control.PRESET_TOP_LEFT)
  player.size=Vector2(size.y*16.0/9.0,size.y);player.position=Vector2((size.x-player.size.x)*.5,0)
  player.paused=is_paused or suspended
  player.visible=not suspended
  return
 timer+=delta
 if timer<.15:return
 timer=0
 var r:=get_global_rect()
 # Control coordinates belong to the logical Godot viewport, not the canvas's
 # device-pixel backing store. Those differ on high-DPI and stretched windows.
 var viewport_size:=get_viewport_rect().size
 var values: Dictionary={"clip":clip,"x":r.position.x,"y":r.position.y,"w":r.size.x,"h":r.size.y,"vw":viewport_size.x,"vh":viewport_size.y,"paused":is_paused or suspended,"suspended":suspended}
 JavaScriptBridge.eval("""(function(c){let v=window.qinFilmVideo;if(!v||v.dataset.clip!==c.clip){if(v){v.pause();v.remove();}v=document.createElement('video');v.dataset.clip=c.clip;v.src=new URL('cinema/'+c.clip+'.mp4',location.href).href;v.muted=true;v.playsInline=true;v.preload='auto';v.style.cssText='position:fixed;z-index:5;pointer-events:none;object-fit:contain;background:#081011';v.onerror=()=>{v.style.visibility='hidden'};document.body.appendChild(v);window.qinFilmVideo=v;v.play().catch(()=>{});}let canvas=document.getElementById('canvas');let b=canvas.getBoundingClientRect();let sx=b.width/c.vw,sy=b.height/c.vh;v.style.visibility=(c.suspended||v.error||v.readyState<2)?'hidden':'visible';v.style.left=(b.left+c.x*sx)+'px';v.style.top=(b.top+c.y*sy)+'px';v.style.width=c.w*sx+'px';v.style.height=c.h*sy+'px';if(c.paused){v.pause()}else if(v.paused&&!v.ended){v.play().catch(()=>{})}window.qinFilm={clip:c.clip,time:v.currentTime,ready:v.readyState,paused:v.paused,ended:v.ended,error:!!v.error,logicalViewport:{w:c.vw,h:c.vh}};})(%s)""" % JSON.stringify(values),true)
 browser_active=true

func _exit_tree() -> void:stop()
