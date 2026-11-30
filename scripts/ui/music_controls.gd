class_name MusicControls
extends Control
signal close_requested
signal preview_requested(track: String)
signal global_sound_requested
var music: ImperialSoundtrack
var volume: HSlider
var percentage: Label
var enabled_button: Button
var sound_button: Button
var now_playing: Label
var tracks: Array[Button] = []
var update_age := 0.0
var volume_dragging := false
var track_keys: Array[String]=["court","command"]
const GOLD:=Color("#dec28d")
const TEXT:=Color("#eee5d3")

func _ready() -> void:
	name="MusicControls"
	size=Vector2(1440,810)
	var dark:=ColorRect.new()
	dark.size=size
	dark.color=Color(0.005,0.012,0.015,0.78)
	add_child(dark)
	dark.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:close_requested.emit())
	var panel:=Panel.new()
	panel.position=Vector2(360,134)
	panel.size=Vector2(720,610)
	var background:=StyleBoxFlat.new()
	background.bg_color=Color("#102025")
	background.border_color=Color("#867152")
	background.set_border_width_all(1)
	background.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel",background)
	add_child(panel)
	text_at(panel,"音乐与试听",Vector2(34,24),Vector2(530,44),30,GOLD)
	make_button(panel,"关闭",Vector2(585,27),Vector2(100,42),func():close_requested.emit())
	now_playing=text_at(panel,"",Vector2(34,91),Vector2(650,42),21,TEXT)
	text_at(panel,"音乐音量",Vector2(34,149),Vector2(450,32),20,GOLD)
	percentage=text_at(panel,"",Vector2(575,149),Vector2(105,32),22,GOLD)
	volume=HSlider.new()
	volume.position=Vector2(34,198)
	volume.size=Vector2(650,40)
	volume.min_value=0
	volume.max_value=100
	volume.step=5
	volume.focus_mode=Control.FOCUS_ALL
	panel.add_child(volume)
	volume.drag_started.connect(func():volume_dragging=true)
	volume.drag_ended.connect(func(_changed: bool):volume_dragging=false)
	volume.value_changed.connect(func(value: float):
		if is_instance_valid(music):music.set_volume(value)
		percentage.text="%d%%" % roundi(value))
	enabled_button=make_button(panel,"",Vector2(34,259),Vector2(312,48),func():music.set_music_enabled(not music.music_enabled);refresh())
	sound_button=make_button(panel,"",Vector2(368,259),Vector2(316,48),func():global_sound_requested.emit();refresh())
	text_at(panel,"试听配乐",Vector2(34,336),Vector2(650,32),20,GOLD)
	for key in ["court","command"]:
		var id: String=key
		var index:=tracks.size()
		tracks.append(make_button(panel,"",Vector2(34+index*334,386),Vector2(316,58),func():preview_requested.emit(id);refresh()))
	text_at(panel,"试听时故事暂停；关闭后回到原来的场景。",Vector2(34,549),Vector2(650,32),17,Color("#b7b7aa"))
	hide()

func text_at(parent: Node,value: String,pos: Vector2,dimensions: Vector2,font_size: int,color: Color) -> Label:
	var label:=Label.new()
	label.text=value
	label.position=pos
	label.size=dimensions
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func make_button(parent: Node,value: String,pos: Vector2,dimensions: Vector2,callback: Callable) -> Button:
	var b:=Button.new()
	b.text=value
	b.position=pos
	b.size=dimensions
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_color_override("font_color",TEXT)
	b.add_theme_color_override("font_hover_color",GOLD)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var normal:=StyleBoxFlat.new()
	normal.bg_color=Color("#192e32")
	normal.border_color=Color("#7b6b52")
	normal.set_border_width_all(1)
	normal.set_content_margin_all(6)
	b.add_theme_stylebox_override("normal",normal)
	var hover:=normal.duplicate() as StyleBoxFlat
	hover.bg_color=Color("#2b4144")
	b.add_theme_stylebox_override("hover",hover)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func open(value: ImperialSoundtrack) -> void:
	music=value
	for key in music.manifest["tracks"]:
		if key in track_keys:continue
		var id: String=key
		var i:=tracks.size();track_keys.append(id)
		tracks.append(make_button(get_child(1),"",Vector2(34+(i%2)*334,386+int(i/2)*77),Vector2(316,58),func():preview_requested.emit(id);refresh()))
	volume.set_value_no_signal(music.volume_percent)
	refresh()
	show()
	volume.grab_focus()

func refresh() -> void:
	if not is_instance_valid(music):return
	percentage.text="%d%%" % roundi(music.volume_percent)
	var note: String="尚未播放"
	if music.muted:note="全部声音已静音"
	elif not music.music_enabled:note="音乐已关闭"
	elif music.volume_percent<=0:note="音乐音量为 0%"
	elif music.current!="":note="正在播放 · "+str(music.manifest["tracks"][music.current]["title"])
	now_playing.text=note
	enabled_button.text="音乐 开  ·  点击关闭" if music.music_enabled else "音乐 关  ·  点击开启"
	sound_button.text="全部声音已静音 · 点击恢复" if music.muted else "全部声音 开  ·  点击静音"
	for i in range(tracks.size()):
		var key: String=track_keys[i]
		var label: String={"court":"朝堂","command":"御案发令","chronicle":"天下未安 · 新序曲","frontline":"军令在途 · 前线"}.get(key,key)
		tracks[i].text=("● " if music.current==key else "试听 · ")+label
	if not volume_dragging and not is_equal_approx(volume.value,music.volume_percent):volume.set_value_no_signal(music.volume_percent)

func _process(delta: float) -> void:
	if not visible:return
	update_age+=delta
	if update_age>0.25:
		update_age=0
		refresh()

func _input(event: InputEvent) -> void:
	if not visible:return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		close_requested.emit()
		get_viewport().set_input_as_handled()

func _unhandled_key_input(_event: InputEvent) -> void:
	if visible:get_viewport().set_input_as_handled()
