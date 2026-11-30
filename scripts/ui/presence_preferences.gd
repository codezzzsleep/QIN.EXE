class_name PresencePreferences
extends Control
signal close_requested
signal preferences_changed
var reduced_motion := false
var large_subtitles := false
var environment_enabled := true
var motion_button: Button
var subtitle_button: Button
var ambience_button: Button
var storage_namespace := "agency"
const SAVE := "user://agency_presence_preferences.json"
const STORAGE := "qin.agency.presence.preferences"

func _ready() -> void:
	size=Vector2(1440,810)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var wash:=ColorRect.new()
	wash.color=Color(0.02,0.03,0.035,0.94)
	wash.size=size
	add_child(wash)
	var title:=Label.new()
	title.text="让这场戏，按你的节奏来"
	title.position=Vector2(330,139)
	title.size=Vector2(790,80)
	title.add_theme_font_size_override("font_size",36)
	title.add_theme_color_override("font_color",Color("#dec28d"))
	add_child(title)
	var note:=Label.new()
	note.text="这些偏好只影响演出，不改变你的命令与人物记忆。"
	note.position=Vector2(330,232)
	note.size=Vector2(790,60)
	note.add_theme_font_size_override("font_size",20)
	add_child(note)
	motion_button=make_button(Vector2(330,325),func():reduced_motion=not reduced_motion;save();refresh())
	subtitle_button=make_button(Vector2(330,414),func():large_subtitles=not large_subtitles;save();refresh())
	ambience_button=make_button(Vector2(330,503),func():environment_enabled=not environment_enabled;save();refresh())
	var close_button:=make_button(Vector2(330,649),func():close_requested.emit())
	close_button.text="回到御前  Esc"
	read()
	refresh()
	hide()

func make_button(pos: Vector2,action: Callable) -> Button:
	var button:=Button.new()
	button.position=pos
	button.size=Vector2(790,61)
	button.add_theme_font_size_override("font_size",23)
	button.add_theme_color_override("font_color",Color("#dec28d"))
	for kind in ["normal","hover","pressed","focus"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("#182527") if kind=="normal" else Color("#354239")
		style.border_color=Color("#85714f")
		style.set_border_width_all(1)
		button.add_theme_stylebox_override(kind,style)
	button.pressed.connect(action)
	add_child(button)
	return button

func refresh() -> void:
	motion_button.text="镜头运动  关 · 稳定画面" if reduced_motion else "镜头运动  开 · 人物反应与推近"
	subtitle_button.text="字幕  加大" if large_subtitles else "字幕  标准"
	ambience_button.text="雨声与殿内环境  开" if environment_enabled else "雨声与殿内环境  关"
	preferences_changed.emit()

func read() -> void:
	var raw:=FileAccess.get_file_as_string(save_path()) if FileAccess.file_exists(save_path()) else ""
	if OS.has_feature("web"):
		var browser: Variant=JavaScriptBridge.eval("try{localStorage.getItem('%s')||''}catch(e){''}" % storage_key(),true)
		if browser is String and not browser.is_empty():raw=browser
	var value: Variant=JSON.parse_string(raw) if not raw.is_empty() else null
	if value is Dictionary:
		if value.get("reduced_motion") is bool:reduced_motion=value["reduced_motion"]
		if value.get("large_subtitles") is bool:large_subtitles=value["large_subtitles"]
		if value.get("environment_enabled") is bool:environment_enabled=value["environment_enabled"]

func save() -> void:
	var raw:=JSON.stringify({"schema":1,"reduced_motion":reduced_motion,"large_subtitles":large_subtitles,"environment_enabled":environment_enabled})
	if OS.has_feature("web"):JavaScriptBridge.eval("try{localStorage.setItem('%s',%s)}catch(e){}" % [storage_key(),JSON.stringify(raw)],true)
	else:
		var file:=FileAccess.open(save_path(),FileAccess.WRITE)
		if file:file.store_string(raw)

func save_path() -> String:
	if storage_namespace in ["participation","expedition","transformation"]:return "user://%s_presence_preferences.json" % storage_namespace
	return "user://seven_presence_preferences.json" if storage_namespace=="seven" else SAVE

func storage_key() -> String:
	if storage_namespace in ["participation","expedition","transformation"]:return "qin.%s.presence.preferences" % storage_namespace
	return "qin.seven.presence.preferences" if storage_namespace=="seven" else STORAGE

func _input(event: InputEvent) -> void:
	if not visible:return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:close_requested.emit()
		get_viewport().set_input_as_handled()
