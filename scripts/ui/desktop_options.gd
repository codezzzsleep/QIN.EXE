class_name DesktopOptions
extends Control
signal close_requested
signal online_changed(enabled: bool)
signal fullscreen_requested
const BASE := Vector2(1440,810)
var online_button: Button
var fullscreen_button: Button
var detail: Label

func _ready() -> void:
	size=BASE
	mouse_filter=Control.MOUSE_FILTER_STOP
	var wash:=ColorRect.new()
	wash.size=BASE
	wash.color=Color(0.015,0.025,0.03,0.91)
	add_child(wash)
	text_at("游玩设置",Vector2(350,145),Vector2(750,65),38,Color("#dec28d"))
	text_at("固定故事、人物配音和音乐，离线也能完整游玩。",Vector2(350,235),Vector2(750,70),23,Color("#eee5d3"))
	online_button=button_at("",Vector2(350,337),func():online_changed.emit(not get_node("/root/GameConnection").online_enabled))
	detail=text_at("",Vector2(350,417),Vector2(750,105),20,Color("#bfb5a3"))
	fullscreen_button=button_at("",Vector2(350,546),func():fullscreen_requested.emit();refresh())
	button_at("回到眼前的故事  Esc",Vector2(350,647),func():close_requested.emit())
	hide()

func text_at(text: String,pos: Vector2,dimensions: Vector2,font_size: int,color: Color) -> Label:
	var value:=Label.new()
	value.text=text
	value.position=pos
	value.size=dimensions
	value.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	value.add_theme_font_size_override("font_size",font_size)
	value.add_theme_color_override("font_color",color)
	value.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(value)
	return value

func button_at(text: String,pos: Vector2,action: Callable) -> Button:
	var value:=Button.new()
	value.text=text
	value.position=pos
	value.size=Vector2(750,59)
	value.add_theme_font_size_override("font_size",22)
	value.add_theme_color_override("font_color",Color("#dec28d"))
	for kind in ["normal","hover","pressed","focus"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("#182527") if kind=="normal" else Color("#304140")
		style.border_color=Color("#8b7350")
		style.set_border_width_all(1)
		value.add_theme_stylebox_override(kind,style)
	value.pressed.connect(action)
	add_child(value)
	return value

func refresh() -> void:
	online_button.text="AI人物问答   开" if get_node("/root/GameConnection").online_enabled else "AI人物问答   关 · 离线游玩"
	detail.text="亲自问话时，当前台词、已查明的凭据和你的问题会发往游戏服务。无需填写密钥；网络不可用时仍可继续原剧情。" if get_node("/root/GameConnection").online_enabled else "开启后可向人物自由提问，并听到对应配音。原剧情的明确选项始终可用；你的存档保留在本机。"
	fullscreen_button.text="退出全屏   F11" if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else "进入全屏   F11"

func _input(event: InputEvent) -> void:
	if not visible:return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:close_requested.emit()
		elif event.keycode==KEY_F11:fullscreen_requested.emit();refresh()
		get_viewport().set_input_as_handled()
