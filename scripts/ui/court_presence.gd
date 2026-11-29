class_name CourtPresence
extends ImperialWords
## Same story, staged with a readable human reaction before each consequential answer.
const REACTION_ART := {
	"public_admission":"res://assets/court_presence/zhao_public.jpg",
	"private_admission":"res://assets/court_presence/zhao_private.jpg"
}
const REACTION_TIMES := {"caught":0.65,"public_admission":0.75,"private_admission":0.65,"responsibility":0.5,"reaction":0.55}
var preferences: PresencePreferences
var room_sound: AudioStreamPlayer
var reaction_remaining := 0.0
var reaction_total := 0.0
var reaction_id := ""
var lens_age := 0.0
var lens_focus := Vector2(0.5,0.3)
var lens_zoom := 1.02
var lens_from := 1.02
var preferences_was_paused := false
var presence_diagnostics_age := 0.0
var room_unlocked := false

func _ready() -> void:
	super._ready()
	name="CourtPresence"
	preferences=PresencePreferences.new()
	preferences.z_index=29
	add_child(preferences)
	preferences.close_requested.connect(close_preferences)
	preferences.preferences_changed.connect(apply_preferences)
	menu.size.y+=54
	(menu.get_child(0) as Control).size=menu.size
	button_at(menu,"演出偏好",Vector2(14,menu.size.y-52),Vector2(237,40),func():menu.hide();open_preferences())
	room_sound=AudioStreamPlayer.new()
	room_sound.name="RainOutsideCourt"
	room_sound.stream=load("res://assets/court_presence/rain_room.ogg")
	(room_sound.stream as AudioStreamOggVorbis).loop=true
	room_sound.volume_db=-18
	add_child(room_sound)
	apply_preferences()

func render_line() -> void:
	reaction_remaining=0
	super.render_line()
	lens_age=0
	if core.active() and REACTION_ART.has(current_id):
		set_art(str(REACTION_ART[current_id]))
		lens_focus=Vector2(0.46,0.31)
		lens_from=1.02
		lens_zoom=1.065
	elif core.active() and current_id in ["petition","confidence","guarantee","caught","reaction"]:
		lens_focus=Vector2(0.48,0.31)
		lens_from=1.015
		lens_zoom=1.055
	else:
		lens_focus=Vector2(0.5,0.37)
		lens_from=1.0
		lens_zoom=1.025
	if core.active() and state["phase"]=="audience" and REACTION_TIMES.has(current_id):
		reaction_total=float(REACTION_TIMES[current_id])
		reaction_remaining=reaction_total
		reaction_id=current_id
		voice.player.stream_paused=true
		auto_delay+=reaction_total
		options.modulate.a=0
	apply_preferences()

func render(value: Dictionary,dramatic_core: RainAudienceCore) -> void:
	super.render(value,dramatic_core)
	room_unlocked=true
	if not room_sound.playing:room_sound.play()
	sync_room()

func apply_preferences() -> void:
	if not is_instance_valid(preferences):return
	caption.add_theme_font_size_override("font_size",32 if preferences.large_subtitles else 28 if core!=null and core.active() else 24)
	if preferences.large_subtitles:
		subtitle_scroll.size.y=96
		subtitle_scroll.position.y=590
	else:
		subtitle_scroll.size.y=87
		subtitle_scroll.position.y=599
	if preferences.reduced_motion:
		reaction_remaining=0
		if transition!=null and transition.is_valid():transition.kill()
		shot.modulate.a=1
		voice.player.stream_paused=muted or paused or modal in ["proof","evidence","words"]
	sync_room()

func sync_room() -> void:
	if not is_instance_valid(room_sound):return
	room_sound.stream_paused=not visible or muted or paused or modal in ["words","proof","evidence","intent","chronicle","preferences"] or not preferences.environment_enabled
	room_sound.volume_db=-22 if modal=="decree" else -18

func finish_reaction() -> void:
	reaction_remaining=0
	voice.player.stream_paused=muted or paused or modal in ["proof","evidence","words"]

func continue_story() -> void:
	if reaction_remaining>0 and not paused and modal=="":
		finish_reaction()
		return
	super.continue_story()

func choose(index: int) -> void:
	if reaction_remaining>0:return
	super.choose(index)
	if pending_index>=0:
		lens_age=0
		lens_from=1.0
		lens_zoom=1.025
		lens_focus=Vector2(0.38,0.38)

func set_muted(value: bool) -> void:
	super.set_muted(value)
	if reaction_remaining>0:voice.player.stream_paused=true
	sync_room()

func toggle_pause() -> void:
	super.toggle_pause()
	if reaction_remaining>0:voice.player.stream_paused=true
	sync_room()

func open_preferences() -> void:
	if pending_index>=0 or awaiting_reply or modal!="":return
	preferences_was_paused=paused
	if not paused:toggle_pause()
	modal="preferences"
	preferences.show()

func close_preferences() -> void:
	if not preferences.visible:return
	preferences.hide()
	modal=""
	if not preferences_was_paused and paused:toggle_pause()
	apply_preferences()

func close() -> void:
	if is_instance_valid(room_sound):room_sound.stop()
	if is_instance_valid(preferences):preferences.hide()
	reaction_remaining=0
	super.close()

func _notification(what: int) -> void:
	super._notification(what)
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if visible and is_instance_valid(preferences) and not paused:toggle_pause()

func _process(delta: float) -> void:
	if not visible:return
	super._process(delta)
	var running:=not paused and modal=="" and not menu.visible and not awaiting_reply
	if running:
		lens_age+=delta
		if reaction_remaining>0:
			reaction_remaining=maxf(0,reaction_remaining-delta)
			if reaction_remaining==0:finish_reaction()
	if reaction_remaining>0:
		voice.player.stream_paused=true
		caption.visible=false
		options.modulate.a=0
		for child in options.get_children():
			if child is Button:child.disabled=true
		response_status.text="他没有立刻回答。"
		response_status.show()
	elif reaction_id==current_id and reaction_total>0:
		response_status.hide()
		caption.visible=pending_index<0
	var focus:=lens_focus
	var progress:=smoothstep(0,1,clampf(lens_age/6.0,0,1))
	var zoom:=lerpf(lens_from,lens_zoom,progress)
	if preferences.reduced_motion:zoom=1.0
	shot.scale=Vector2.ONE*zoom
	shot.position=-(BASE*(zoom-1))*focus
	frame.position=Vector2.ZERO
	sync_room()
	presence_diagnostics_age+=delta
	if OS.has_feature("web") and presence_diagnostics_age>=0.2:
		presence_diagnostics_age=0
		JavaScriptBridge.eval("window.qinCourt=%s;" % JSON.stringify({"visible":visible,"reaction":reaction_remaining,"reaction_id":reaction_id,"zoom":zoom,"lens_age":lens_age,"preferences":preferences.visible,"reduced_motion":preferences.reduced_motion,"large_subtitles":preferences.large_subtitles,"environment":preferences.environment_enabled,"room_playing":room_sound.playing,"room_paused":room_sound.stream_paused,"art":art}),true)

func draw_presence() -> void:
	if is_instance_valid(preferences) and preferences.reduced_motion:
		return
	super.draw_presence()
