class_name ImperialSoundtrack
extends Node
## Playback only: existing Suno assets, voice priority, two-player scene/loop fades.
var manifest: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var tracks: Dictionary = {}
var requested := "court"
var current := ""
var active_index := 0
var outgoing_index := -1
var crossfade_age := 0.0
var crossfade_seconds := 2.0
var speech_duck_db := 6.0
var duck_amount := 0.0
var speaking := false
var paused := false
var muted := false
var unlocked := false
var diagnostics_age := 0.0
var volume_percent := 75.0
var music_enabled := true
var settings_namespace := ""
var web_music: JavaScriptObject
const SETTINGS_PATH := "user://audio_settings_v1.json"
const SETTINGS_STORAGE := "qin.audio.v1"

func _ready() -> void:
	manifest=JSON.parse_string(FileAccess.get_file_as_string("res://data/music.json"))
	crossfade_seconds=float(manifest["crossfade_seconds"])
	speech_duck_db=float(manifest["speech_duck_db"])
	volume_percent=float(manifest.get("default_volume_percent",75))
	read_settings()
	if OS.has_feature("web"):
		prepare_web_music()
		return
	for key in manifest["tracks"]:
		tracks[key]=load(str(manifest["tracks"][key]["path"])) as AudioStream
	for i in range(2):
		var player:=AudioStreamPlayer.new()
		player.name="ScoreChannel%d" % i
		player.volume_db=-80
		add_child(player)
		players.append(player)
		player.finished.connect(on_finished.bind(i))

func unlock() -> void:
	if unlocked:return
	unlocked=true
	if web_music!=null:web_music.unlock()
	start_track(requested)

func set_context(key: String) -> void:
	if not tracks.has(key):return
	requested=key
	if unlocked and current!=requested:start_track(requested)

func start_track(key: String, restart: bool=false) -> void:
	if not unlocked or not tracks.has(key):return
	if web_music!=null:
		if current==key and bool(web_music.playing(active_index)) and not restart:return
		var previous:=active_index
		var next:=1-active_index
		web_music.start(next,key,paused or muted)
		outgoing_index=previous if bool(web_music.playing(previous)) else -1
		active_index=next
		current=key
		crossfade_age=0
		apply_levels()
		return
	if current==key and players[active_index].playing and not restart:return
	var previous:=active_index
	var next:=1-active_index
	players[next].stop()
	players[next].stream=tracks[key]
	players[next].volume_db=-80
	players[next].play()
	players[next].stream_paused=paused or muted
	outgoing_index=previous if players[previous].playing else -1
	active_index=next
	current=key
	crossfade_age=0
	apply_levels()

func set_speaking(value: bool) -> void:
	speaking=value

func set_volume(value: float) -> void:
	volume_percent=clampf(value,0,100)
	apply_levels()
	write_settings()

func set_music_enabled(value: bool) -> void:
	music_enabled=value
	apply_levels()
	write_settings()

func read_settings() -> void:
	var raw:=FileAccess.get_file_as_string(settings_path()) if FileAccess.file_exists(settings_path()) else ""
	if OS.has_feature("web"):
		var browser: Variant=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem(%s)||''}catch(e){return ''}})()" % JSON.stringify(settings_storage()),true)
		if browser is String and not browser.is_empty():raw=browser
	var settings: Variant=JSON.parse_string(raw) if not raw.is_empty() else null
	if settings is Dictionary and int(settings.get("schema",0))==1:
		var saved_volume: Variant=settings.get("volume_percent",75)
		if (saved_volume is int or saved_volume is float) and is_finite(float(saved_volume)):
			volume_percent=clampf(float(saved_volume),0,100)
		if settings.get("music_enabled") is bool:music_enabled=settings["music_enabled"]

func write_settings() -> void:
	var raw:=JSON.stringify({"schema":1,"volume_percent":volume_percent,"music_enabled":music_enabled})
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(()=>{try{localStorage.setItem(%s,%s)}catch(e){}})()" % [JSON.stringify(settings_storage()),JSON.stringify(raw)],true)
	var file:=FileAccess.open(settings_path(),FileAccess.WRITE)
	if file:file.store_string(raw)

func settings_path() -> String:
	if settings_namespace in ["participation","expedition","transformation"]:return "user://%s_audio_settings_v1.json" % settings_namespace
	if settings_namespace=="seven":return "user://seven_audio_settings_v1.json"
	return "user://agency_audio_settings_v1.json" if settings_namespace=="agency" else SETTINGS_PATH

func settings_storage() -> String:
	if settings_namespace in ["participation","expedition","transformation"]:return "qin.%s.audio.v1" % settings_namespace
	if settings_namespace=="seven":return "qin.seven.audio.v1"
	return "qin.agency.audio.v1" if settings_namespace=="agency" else SETTINGS_STORAGE

func set_paused(value: bool) -> void:
	if paused==value:return
	paused=value
	apply_pause()

func set_muted(value: bool) -> void:
	if muted==value:return
	muted=value
	apply_pause()

func apply_pause() -> void:
	if web_music!=null:
		web_music.pause(paused or muted)
		return
	for player in players:player.stream_paused=muted or paused

func _process(delta: float) -> void:
	if unlocked and not muted and not paused:
		var target:=1.0 if speaking else 0.0
		var response:=0.10 if speaking else 0.65
		duck_amount=lerpf(duck_amount,target,1-exp(-delta/response))
		crossfade_age=minf(crossfade_age+delta,crossfade_seconds)
		if outgoing_index>=0 and crossfade_age>=crossfade_seconds:
			if web_music!=null:web_music.stop(outgoing_index)
			else:players[outgoing_index].stop()
			outgoing_index=-1
		apply_levels()
		if web_music!=null:
			if bool(web_music.playing(active_index)) and outgoing_index<0 and crossfade_age>=crossfade_seconds:
				if float(web_music.position(active_index))>=float(web_music.duration(active_index))-crossfade_seconds:start_track(current,true)
		else:
			var active:=players[active_index]
			if active.playing and active.stream!=null and outgoing_index<0 and crossfade_age>=crossfade_seconds:
				if active.get_playback_position()>=active.stream.get_length()-crossfade_seconds:start_track(current,true)
	diagnostics_age+=delta
	if diagnostics_age>=0.25:
		diagnostics_age=0
		trace()

func apply_levels() -> void:
	if current.is_empty():return
	var user_gain:=linear_to_db(maxf(0.0001,volume_percent/100.0))
	if not music_enabled or volume_percent<=0:
		if web_music!=null:
			web_music.level(0,-80)
			web_music.level(1,-80)
		for player in players:player.volume_db=-80
		return
	var level:=float(manifest["tracks"][current]["volume_db"])+user_gain-speech_duck_db*duck_amount
	var blend:=clampf(crossfade_age/crossfade_seconds,0,1)
	if web_music!=null:
		web_music.level(active_index,level+linear_to_db(maxf(0.0001,sin(blend*PI*0.5))))
		if outgoing_index>=0:
			var outgoing_key: String=str(web_music.track(outgoing_index))
			var outgoing_level:=float(manifest["tracks"][outgoing_key]["volume_db"])+user_gain-speech_duck_db*duck_amount
			web_music.level(outgoing_index,outgoing_level+linear_to_db(maxf(0.0001,cos(blend*PI*0.5))))
		return
	players[active_index].volume_db=level+linear_to_db(maxf(0.0001,sin(blend*PI*0.5)))
	if outgoing_index>=0:
		var outgoing_key: String=current
		for key in tracks:
			if players[outgoing_index].stream==tracks[key]:outgoing_key=key;break
		var outgoing_level:=float(manifest["tracks"][outgoing_key]["volume_db"])+user_gain-speech_duck_db*duck_amount
		players[outgoing_index].volume_db=outgoing_level+linear_to_db(maxf(0.0001,cos(blend*PI*0.5)))

func on_finished(index: int) -> void:
	if index==active_index and unlocked:start_track(requested,true)

func trace() -> void:
	if not OS.has_feature("web"):return
	var channels:=[]
	if web_music!=null:channels=JSON.parse_string(str(web_music.snapshot()))
	for player in players:
		channels.append({"playing":player.playing,"paused":player.stream_paused,"db":player.volume_db,"position":player.get_playback_position(),"track":str(player.stream.resource_path) if player.stream!=null else ""})
	JavaScriptBridge.eval("window.qinScore=%s;" % JSON.stringify({"context":requested,"track":current,"title":manifest.get("tracks",{}).get(current,{}).get("title",""),"unlocked":unlocked,"speaking":speaking,"duck":duck_amount,"muted":muted,"paused":paused,"music_enabled":music_enabled,"volume_percent":volume_percent,"crossfade":crossfade_age,"channels":channels}),true)

func _exit_tree() -> void:
	if web_music!=null:web_music.dispose()
	for player in players:
		player.stop()
		player.stream=null

func prepare_web_music() -> void:
	# HTML media elements stream the bundled compressed tracks. Godot's Web
	# sample backend copies full PCM buffers when resumed; its single-threaded
	# stream backend cannot reliably produce output in this export template.
	JavaScriptBridge.eval("""(()=>{
if(window.qinMediaScore)window.qinMediaScore.dispose();
const context=new (window.AudioContext||window.webkitAudioContext)(),urls={},channels=[];let disposed=false;
for(let i=0;i<2;i++){
 const audio=new Audio();audio.preload='auto';const gain=context.createGain();gain.gain.value=0;
 const source=context.createMediaElementSource(audio);source.connect(gain);gain.connect(context.destination);
 channels.push({audio,gain,source,key:'',db:-80,active:false});
}
window.qinMediaScore={
 load(key,encoded,path){const raw=atob(encoded),bytes=new Uint8Array(raw.length);for(let i=0;i<raw.length;i++)bytes[i]=raw.charCodeAt(i);urls[key]={url:URL.createObjectURL(new Blob([bytes],{type:'audio/ogg'})),path};},
 unlock(){context.resume();},
 start(i,key,paused){const c=channels[i];c.audio.pause();c.audio.src=urls[key].url;c.audio.currentTime=0;c.key=key;c.active=true;c.gain.gain.value=0;if(!paused)c.audio.play().catch(()=>{});},
 playing(i){return channels[i].active;},
 position(i){return channels[i].audio.currentTime;},
 duration(i){return Number.isFinite(channels[i].audio.duration)?channels[i].audio.duration:1000000;},
 track(i){return channels[i].key;},
 stop(i){const c=channels[i];c.audio.pause();c.active=false;c.gain.gain.value=0;},
 pause(value){for(const c of channels)if(c.active){if(value)c.audio.pause();else c.audio.play().catch(()=>{});}},
 level(i,db){channels[i].db=db;channels[i].gain.gain.value=db<=-79?0:Math.pow(10,db/20);},
 snapshot(){return JSON.stringify(channels.map(c=>({playing:c.active,paused:c.audio.paused,db:c.db,position:c.audio.currentTime,track:c.key?urls[c.key].path:'',error:c.audio.error?.code||0})));},
 dispose(){if(disposed)return;disposed=true;for(const c of channels){c.audio.pause();c.audio.removeAttribute('src');c.audio.load();c.source.disconnect();c.gain.disconnect();}for(const item of Object.values(urls))URL.revokeObjectURL(item.url);context.close().catch(()=>{});}
};})()""",true)
	web_music=JavaScriptBridge.get_interface("qinMediaScore")
	for key in manifest["tracks"]:
		var path: String=manifest["tracks"][key]["path"]
		tracks[key]=path
		web_music.load(key,Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(path.get_basename()+".stream")),path)
