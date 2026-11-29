class_name ImperialChronicle
extends Control
## A view of committed, public history. This class cannot execute or advance a turn.
signal close_requested
const BASE := Vector2(1440,810)
const GOLD := Color("#dec28d")
const TEXT := Color("#eee5d3")
var events: Array = []
var script_data: Dictionary = {}
var selected_index := -1
var rows: VBoxContainer
var heading: Label
var command: Label
var body: Label
var memory: Label
var cost: Label
var image: TextureRect
var detail: ScrollContainer
var empty: Label

func _ready() -> void:
	name="ImperialChronicle"
	size=BASE
	mouse_filter=Control.MOUSE_FILTER_STOP
	var background:=ColorRect.new()
	background.size=BASE
	background.color=Color("#0c1214")
	add_child(background)
	text_at(self,"御 前 史 册",Vector2(65,48),Vector2(900,50),32,GOLD)
	text_at(self,"不是后来发生了什么。是你让什么发生。",Vector2(67,112),Vector2(1040,34),19,TEXT)
	make_button(self,"合上史册  Esc",Vector2(1135,47),Vector2(235,49),func():close_requested.emit())
	rows=VBoxContainer.new()
	rows.position=Vector2(65,199)
	rows.size=Vector2(345,480)
	rows.add_theme_constant_override("separation",18)
	add_child(rows)
	image=TextureRect.new()
	image.position=Vector2(460,190)
	image.size=Vector2(910,241)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(image)
	heading=text_at(self,"",Vector2(482,213),Vector2(830,32),17,GOLD)
	command=text_at(self,"",Vector2(482,298),Vector2(830,94),31,TEXT)
	command.add_theme_color_override("font_shadow_color",Color.BLACK)
	command.add_theme_constant_override("shadow_offset_y",3)
	detail=ScrollContainer.new()
	detail.position=Vector2(480,466)
	detail.size=Vector2(875,255)
	detail.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(detail)
	var stack:=VBoxContainer.new()
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",20)
	detail.add_child(stack)
	body=text_at(stack,"",Vector2.ZERO,Vector2(835,0),23,TEXT)
	memory=text_at(stack,"",Vector2.ZERO,Vector2(835,0),19,GOLD)
	cost=text_at(self,"",Vector2(480,748),Vector2(875,30),16,Color("#a5a195"))
	empty=text_at(self,"第一道诏令，还在你的手中。\n\n盖玺之后，这里才会留下它改变的人和事。",Vector2(460,265),Vector2(840,210),30,TEXT)
	hide()

func text_at(parent: Node,text: String,pos: Vector2,dimensions: Vector2,font_size: int,color: Color) -> Label:
	var value:=Label.new()
	value.text=text
	value.position=pos
	value.size=dimensions
	value.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	value.mouse_filter=Control.MOUSE_FILTER_IGNORE
	value.add_theme_font_size_override("font_size",font_size)
	value.add_theme_color_override("font_color",color)
	parent.add_child(value)
	return value

func make_button(parent: Node,text: String,pos: Vector2,dimensions: Vector2,action: Callable) -> Button:
	var value:=Button.new()
	value.text=text
	value.position=pos
	value.size=dimensions
	value.custom_minimum_size=dimensions
	value.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	value.alignment=HORIZONTAL_ALIGNMENT_LEFT
	value.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	value.add_theme_font_size_override("font_size",20)
	value.add_theme_color_override("font_color",TEXT)
	for kind in ["normal","hover","pressed","focus"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("#192226") if kind=="normal" else Color("#29332f")
		style.border_color=Color("#6f6045") if kind=="normal" else GOLD
		style.border_width_left=3
		style.set_content_margin_all(16)
		value.add_theme_stylebox_override(kind,style)
	parent.add_child(value)
	value.pressed.connect(action)
	return value

func open_records(snapshot: Dictionary,data: Dictionary) -> void:
	events=snapshot.get("history",[]).duplicate(true)
	script_data=data
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for i in range(events.size()):
		var index:=i
		var event: Dictionary=events[i]
		make_button(rows,"%02d   %s\n\n%s" % [i+1,event["title"],event["choice"]],Vector2.ZERO,Vector2(345,115),func():select_record(index))
	var has_history:=not events.is_empty()
	empty.visible=not has_history
	for node in [image,heading,command,detail,cost]:node.visible=has_history
	selected_index=-1
	if has_history:select_record(events.size()-1)
	show()
	if has_history:rows.get_child(selected_index).grab_focus()

func select_record(index: int) -> void:
	if index<0 or index>=events.size():return
	selected_index=index
	var event: Dictionary=events[index]
	var scene: Dictionary={}
	for candidate in script_data.get("scenes",[]):
		if candidate["id"]==event["scene"]:scene=candidate;break
	var path:=str(scene.get("background","res://assets/presence/command_table.jpg"))
	if event["scene"]=="west":
		for option in scene.get("choices",[]):
			if option["label"]==event["choice"]:
				path="res://assets/rain_audience/household.jpg" if option["id"]=="rush" else "res://assets/agency/terminal_route.jpg" if option["id"]=="delegate" and ResourceLoader.exists("res://assets/agency/terminal_route.jpg") else "res://assets/rain_audience/bridge.jpg"
	if ResourceLoader.exists(path):image.texture=load(path)
	image.modulate=Color(0.5,0.5,0.5)
	heading.text="第 %d 道诏令   /   %s" % [index+1,event["title"]]
	command.text=str(event["choice"])
	body.text="已经发生\n"+str(event["result"])
	memory.text="他们记住了\n"+str(event["memory"])
	cost.text="此令实耗 %d 石。翻阅、重看不会再次执行。" % int(event["cost"])
	detail.scroll_vertical=0
	for i in range(rows.get_child_count()):rows.get_child(i).modulate=GOLD if i==index else Color.WHITE

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		close_requested.emit()
		get_viewport().set_input_as_handled()
