class_name ThirdPersonPalace
extends RainAudience
## A movable visible emperor and follow-camera, with the existing authoritative campaign.
signal question_requested(index: int)
signal advance_requested
var world: PalaceWorld
var world_view: SubViewport
var world_container: SubViewportContainer
var task_panel: Panel
var task_title: Label
var task_description: Label
var steps: Label
var interact_button: Button
var move_button: Button
var controls: Label
var leave_button: Button
var dialog_background: Panel
var dialog_open := false
var target_action := ""
var current_id := ""
var result_report: Control
var result_caption: Label
var result_image: TextureRect
var result_shown := false
var navigation: Dictionary = {}
var navigation_age := 0.0
var last_saved_position := Vector3.ZERO
var restore_navigation_pending := true
var mode := "walk"
var waypoint_description := ""
var diagnostics_age := 0.0
var message_age := 0.0
const NAV_PATH := "user://palace_navigation_v1.json"
const NAV_STORAGE := "qin.palace.v1"
const PLACE_NAMES := {"zhao":"赵明","meng":"蒙毅","yan":"严高","accounts":"账案","desk":"御案","terminal":"2076终端","door":"殿门"}

func _ready() -> void:
	super._ready()
	name = "ThirdPersonPalace"
	old_shot.hide()
	shot.hide()
	get_node("SubtitleShade").hide()
	root_layer.hide()
	world_container = SubViewportContainer.new()
	world_container.name = "PalaceViewport"
	world_container.size = BASE
	world_container.stretch = true
	world_container.stretch_shrink = 2
	world_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(world_container)
	move_child(world_container,0)
	world_view = SubViewport.new()
	world_view.size = Vector2i(1440,810)
	world_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	world_view.msaa_3d = Viewport.MSAA_DISABLED
	world_container.add_child(world_view)
	world = PalaceWorld.new()
	world_view.add_child(world)
	world.interaction_requested.connect(on_interaction)
	world_view.physics_object_picking = false
	dialog_background = Panel.new()
	dialog_background.name = "DialogueBackdrop"
	dialog_background.position = Vector2(30,565)
	dialog_background.size = Vector2(1380,222)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.025,0.04,0.05,0.94)
	bg.border_color = Color("#8b7755")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	dialog_background.add_theme_stylebox_override("panel",bg)
	dialog_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialog_background)
	move_child(dialog_background,world_container.get_index()+1)
	speaker.position = Vector2(59,577)
	speaker.size = Vector2(800,32)
	direction.position = Vector2(59,534)
	direction.size = Vector2(1285,28)
	caption.position = Vector2(59,615)
	caption.size = Vector2(1295,63)
	caption.add_theme_font_size_override("font_size",23)
	options.position = Vector2(59,687)
	options.size = Vector2(1050,98)
	leave_button = button_at(self,"先走动看看",Vector2(1193,736),Vector2(177,38),leave_conversation)
	task_panel = Panel.new()
	task_panel.position = Vector2(34,119)
	task_panel.size = Vector2(1372,75)
	task_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := bg.duplicate() as StyleBoxFlat
	box.bg_color = Color(0.025,0.045,0.055,0.91)
	task_panel.add_theme_stylebox_override("panel",box)
	add_child(task_panel)
	task_title = label_at(task_panel,"",Vector2(17,14),Vector2(455,50),21,GOLD)
	task_description = label_at(task_panel,"",Vector2(485,12),Vector2(860,53),18,TEXT)
	steps = label_at(self,"你：秦始皇     ① 接军报  →  ② 核粮数  →  ③ 下命令",Vector2(42,81),Vector2(1120,31),18,GOLD)
	controls = label_at(self,"WASD / 方向键移动   ·   按住右键转镜头   ·   滚轮远近   ·   点击地面行走",Vector2(42,765),Vector2(1190,30),17,TEXT)
	interact_button = button_at(self,"E · 交谈",Vector2(550,688),Vector2(340,52),request_interaction,true)
	interact_button.name = "PalaceInteract"
	move_button = button_at(self,"前往目标",Vector2(1170,682),Vector2(200,44),func(): world.walk_to_target())
	move_button.name = "WalkToTarget"
	# Evidence and free typing share the space below the objective, never behind it.
	prop.position.y = 211
	free_panel.position.y = 211
	tools_menu.position.y = 133
	build_result_report()
	examine_button.hide()
	continue_cue.hide()
	read_navigation()
	set_conversation(false)
	gui_input.connect(on_world_input)

func build_result_report() -> void:
	result_report = Control.new()
	result_report.size = BASE
	add_child(result_report)
	var dark := ColorRect.new()
	dark.color = Color(0.01,0.025,0.03,0.94)
	dark.size = BASE
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_report.add_child(dark)
	label_at(result_report,"诏令已执行 · 前线送回的战报",Vector2(67,35),Vector2(1250,46),29,GOLD)
	result_image = picture(result_report,"res://assets/rain_audience/bridge.jpg",Vector2(68,100),Vector2(1304,465))
	result_caption = label_at(result_report,"",Vector2(70,589),Vector2(1295,106),25,TEXT)
	button_at(result_report,"收起战报，回到皇帝身边",Vector2(440,722),Vector2(560,52),finish_report,true).name="ClosePalaceReport"
	result_report.hide()

func render(value: Dictionary, dramatic_core: RainAudienceCore) -> void:
	core = dramatic_core
	state = value
	if core.choice(selected).is_empty():selected=str(core.current_scene()["choices"][0]["id"])
	show()
	set_process(true)
	world.activate(true)
	if restore_navigation_pending:
		restore_navigation_pending = false
		if navigation.get("scene",-1) == int(state["scene_index"]):
			restore_navigation()
	var new_id := str(state["rain_night"]["beat"]) if core.active() else "scene%d:%s:%s:%s" % [int(state["scene_index"]),state["phase"],state.get("last_action",""),str(state["dialogue"][-1]).sha256_text()]
	var same := new_id == current_id
	current_id = new_id
	if same:
		if paper.visible:update_decree()
		return
	age=0
	paused=false
	pause_button.text="暂停"
	voice.stop()
	paper.hide()
	prop.hide()
	free_panel.hide()
	tools_menu.hide()
	result_report.hide()
	result_shown=false
	set_conversation(false)
	if core.active():
		render_rain()
	else:
		render_other_scene()
	if state.get("phase","")=="audience" and not state.get("draft",{}).is_empty():
		selected=state["draft"]["choice"]
		# A resumed reviewed decree remains reviewable, never silently executes.
		open_decree()
	world.trace()

func render_rain() -> void:
	var node := core.current_beat()
	get_node("AudienceHeading").text = "一  /  雨 夜 军 报"
	var received := current_id not in ["arrival","petition","guarantee"]
	steps.text="你：秦始皇    ✓ 接军报   →   ✓ 核粮数   →   ③ 回御案下令" if state.get("known",[]).has("west_road") else "你：秦始皇    ✓ 接军报   →   ② 查验粮数   →   ③ 回御案下令" if received else "你：秦始皇    ① 找赵明接军报   →   ② 核粮数   →   ③ 下命令"
	world.stage_discussion(state.get("known",[]).has("west_receipt") or current_id=="ledger")
	var actor_id: String = node["actor"]
	speaker.text = node.get("speaker",{"zhao":"赵明 · 西征少将","meng":"蒙毅 · 督运","terminal":"2076 · 量子视界"}[actor_id])
	caption.text = node["text"]
	direction.text = node.get("direction","")
	scene_hint.hide()
	prop_kind = str(node.get("prop",""))
	var target := "zhao"
	var task := "① 接军报 · 听清赵明要什么"
	var instruction := "你控制的是秦始皇。走到金色标记旁，按 E 与赵明交谈。"
	if current_id in ["interruption","ledger","road_offer","route"]:
		target = "accounts" if current_id in ["ledger","route"] else "meng"
		task="② 核粮数 · 找到奏报里的矛盾"
		instruction="走到账案查验签收簿。三百石发出，前营究竟收到多少？" if target=="accounts" else "蒙毅带来了另一份粮数。走到他身边，按 E 听他的凭据。"
	elif current_id in ["caught","public_admission","private_admission","price","responsibility"]:
		target="zhao" if actor_id=="zhao" else "meng"
		task="② 核粮数 · 让承办人负责"
		instruction="事情已查明。走近赵明，决定是公开核问，还是给他一次具名重报的机会。" if target=="zhao" else "蒙毅担心代价落到民户身上。靠近听完，再决定命令。"
	elif current_id=="terminal":
		target="terminal"
		task="③ 下命令 · 听取终端方案"
		instruction="去终端旁听方案。授权会改变谁有权发令，仍须你回御案盖玺。"
	elif current_id=="decision":
		target="desk"
		task="③ 下命令 · 回御案拟诏"
		instruction="走到御案，按 E 比较三道命令。先检视，再盖玺；只有盖玺才扣粮。"
	elif node.get("result",false):
		target="desk" if current_id not in ["reaction","closing"] else "zhao" if current_id=="reaction" else "meng"
		task="命令已发 · 看后果，听回报"
		instruction="诏令已经结算。走近标记阅读战报，重看与刷新都不会再扣粮。" if target=="desk" else "这道命令有人承担。走近听完承办人的回应，再进入下一幕。"
		if current_id not in ["reaction","closing"]:
			result_image.texture=load("res://assets/rain_audience/"+str(node["shot"])+".jpg")
			result_caption.text=node["text"]
	set_goal(target,task,instruction)
	build_actions(node)
	options.visible=false
	examine_button.hide()
	continue_cue.hide()
	if current_id != "arrival" and target!="desk" and world.can_interact():on_interaction(target)

func render_other_scene() -> void:
	world.stage_discussion(false)
	steps.text="你：秦始皇    走近人物交谈   →   查证凭据   →   回御案盖玺"
	var scene := core.current_scene()
	get_node("AudienceHeading").text = str(scene["kicker"])
	var id: String = scene["actor"]
	var person_id := id
	if state["phase"]=="result":
		set_goal("desk","命令已执行 · 回御案看战报","此幕已结算一次。走到御案查阅实际后果，再进入下一幕。")
		result_image.texture=load(scene["background"])
		result_caption.text=str(state["history"][-1]["result"])
		return
	set_goal(person_id,str(scene["title"])+" · 接见承办人","走到金色标记与人物交谈，查清凭据后，再回御案决定。")
	var message: Dictionary = state["dialogue"][-1]
	speaker.text=message["speaker"]
	caption.text=message["text"]
	direction.text="你控制秦始皇，人物会记得已经发生的事。"
	build_generic_actions()
	if world.can_interact():on_interaction(person_id)

func build_actions(node: Dictionary) -> void:
	super.build_actions(node)
	if is_instance_valid(dialog_background):
		dialog_background.position.y=565
		dialog_background.size.y=222
		speaker.position.y=577
		caption.position.y=615
		caption.size.y=63
		caption.add_theme_font_size_override("font_size",23)
		options.position.y=687
		for b in options.get_children():
			if b is Button:
				b.custom_minimum_size.y=37
				b.add_theme_font_size_override("font_size",19)
	if is_instance_valid(examine_button):examine_button.hide()

func show_evidence() -> void:
	free_panel.hide()
	super.show_evidence()
	world.blocked=prop.visible

func toggle_words() -> void:
	if paper.visible or result_report.visible:return
	prop.hide()
	super.toggle_words()
	world.blocked=free_panel.visible

func say_reply(actor: String,text: String) -> void:
	set_conversation(true)
	caption.text=text
	voice.say(actor,text)

func set_goal(id: String,title: String,description: String) -> void:
	target_action=id
	world.set_target(id)
	task_title.text=title
	waypoint_description=description
	task_description.text=description
	world.trace()

func show_message(text: String) -> void:
	message_age = 5.0
	task_description.text = text

func request_interaction() -> void:
	if world.can_interact():world.interact()
	else:world.walk_to_target()

func on_interaction(id: String) -> void:
	if id!=target_action or paused:return
	world.walking_to_click=false
	if core.active():
		var node := core.current_beat()
		if current_id=="arrival":
			action_requested.emit(0,int(state["revision"]))
			return
		if current_id=="decision":
			open_decree()
			return
		if node.get("result",false) and current_id not in ["reaction","closing"]:
			show_report()
			return
		set_conversation(true)
		if prop_kind in ["receipt","route"]:setup_prop(prop_kind)
		voice.say(str(node["actor"]),str(node["text"]))
	else:
		if id=="desk":
			if state["phase"]=="result":show_report()
			else:open_decree()
		else:
			set_conversation(true)
			var actor: String = core.current_scene()["actor"]
			voice.say(actor,caption.text)

func set_conversation(value: bool) -> void:
	dialog_open=value
	mode="talk" if value else "walk"
	task_description.text="正在交谈：点击下方一句话回应；按 Esc 或“先走动看看”回到行动。" if value else waypoint_description
	world.blocked=value
	dialog_background.visible=value
	for item in [speaker,caption,direction,options,leave_button]:item.visible=value
	direction.visible=value and core!=null and core.active()
	controls.visible=not value
	move_button.visible=not value
	interact_button.visible=not value
	if value:
		world.player.velocity=Vector3.ZERO
		world.walking_to_click=false
		world.destination_marker.hide()

func leave_conversation() -> void:
	voice.stop()
	prop.hide()
	set_conversation(false)

func build_generic_actions() -> void:
	dialog_background.position.y=475
	dialog_background.size.y=328
	speaker.position.y=488
	for c in options.get_children():
		options.remove_child(c)
		c.queue_free()
	for i in range(3):
		var index:=i
		var q: Dictionary=core.current_scene()["questions"][i]
		var b:=button_at(options,("✓ " if state["asked"].has(q["id"]) else "")+str(q["label"]),Vector2.ZERO,Vector2(1050,35),func():question_requested.emit(index))
		b.custom_minimum_size=Vector2(1050,35)
	var go:=button_at(options,"先回御案，比较命令的代价",Vector2.ZERO,Vector2(1050,35),func():leave_conversation();set_goal("desk","回御案 · 拟诏盖玺","走到御案按 E，核对命令和余粮，想好后再盖玺。"))
	go.custom_minimum_size=Vector2(1050,35)
	# CJK font metrics make these rows 44 pixels tall, even when the requested
	# minimum is smaller. Leave all four rows inside the 810-pixel design canvas.
	options.position.y=609
	caption.position.y=526
	caption.size.y=77
	caption.add_theme_font_size_override("font_size",22)
	direction.hide()

func open_decree() -> void:
	if not world.can_interact() and not state.get("draft",{}).is_empty():
		# Saved reviewed drafts remain reviewable after reload; movement never executes them.
		pass
	elif world.target_id!="desk" or not world.can_interact():
		leave_conversation()
		set_goal("desk","回御案 · 拟诏盖玺","先走到御案。只有你亲自检视并盖玺，命令才会执行。")
		return
	voice.stop()
	prop.hide()
	free_panel.hide()
	set_conversation(false)
	world.blocked=true
	mode="decree"
	task_panel.hide()
	interact_button.hide()
	move_button.hide()
	controls.hide()
	set_dialogue_visible(false)
	paper.show()
	update_decree()

func set_dialogue_visible(value: bool) -> void:
	if value:leave_conversation()
	else:
		for item in [speaker,caption,direction,options,leave_button,examine_button,continue_cue]:item.hide()

func choose(index: int) -> void:
	if paused or not dialog_open or paper.visible:return
	voice.stop()
	action_requested.emit(index,int(state["revision"]))

func show_report() -> void:
	voice.stop()
	set_conversation(false)
	world.blocked=true
	mode="report"
	result_report.show()
	if core.active():
		var node:=core.current_beat()
		voice.say(str(node["actor"]),str(node["text"]))

func finish_report() -> void:
	voice.stop()
	result_report.hide()
	set_conversation(false)
	if core.active():action_requested.emit(0,int(state["revision"]))
	else:advance_requested.emit()

func replay() -> void:
	if core==null or paper.visible:return
	if core.active():
		var node:=core.current_beat()
		voice.say(str(node["actor"]),str(node["text"]))
	else:voice.say(str(core.current_scene()["actor"]),caption.text)
	voice.player.stream_paused=muted or paused

func toggle_pause() -> void:
	paused=not paused
	pause_button.text="继续" if paused else "暂停"
	voice.player.stream_paused=paused or muted
	world.blocked=paused or mode!="walk"

func reset_navigation() -> void:
	navigation={}
	selected="verify"
	world.player.position=Vector3(0,0.05,7)
	world.yaw=0
	world.pitch=0.38
	world.walking_to_click=false
	current_id=""
	restore_navigation_pending=false
	world.update_camera(1)
	write_navigation()

func close() -> void:
	if is_instance_valid(world):
		if visible and world.active:write_navigation()
		world.activate(false)
	voice.stop()
	current_id=""
	set_process(false)
	hide()

func on_world_input(event: InputEvent) -> void:
	if visible and mode=="walk" and not paused:
		var adjusted:=event.duplicate() as InputEvent
		if adjusted is InputEventMouseButton:adjusted.position/=float(world_container.stretch_shrink)
		world.handle_mouse(adjusted)

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey:return
	if event.pressed and event.keycode==KEY_ESCAPE:
		if free_panel.visible:
			free_panel.hide()
			words.release_focus()
		elif tools_menu.visible:tools_menu.hide()
		elif prop.visible:prop.hide()
		elif paper.visible:
			paper.hide()
			leave_conversation()
		elif dialog_open:leave_conversation()
		elif result_report.visible:finish_report()
		else:toggle_pause()
		get_viewport().set_input_as_handled()
	elif world.handle_key(event):get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:return
	set_process(true)
	if not paused:age+=delta
	if message_age>0:
		message_age=maxf(0,message_age-delta)
		if message_age==0:task_description.text="正在交谈：点击下方一句话回应；按 Esc 或“先走动看看”回到行动。" if dialog_open else waypoint_description
	world.blocked=paused or mode!="walk" or paper.visible or free_panel.visible or tools_menu.visible
	task_panel.visible=mode not in ["decree","report"]
	world.input_enabled=not (get_viewport().gui_get_focus_owner() is LineEdit)
	var target_name: String=PLACE_NAMES.get(target_action,"目标")
	if world.can_interact():
		interact_button.text="E · 查阅战报" if state.get("phase","")=="result" and target_action=="desk" else "E · 拟诏盖玺" if target_action=="desk" else "E · 查看账案" if target_action=="accounts" else "E · 与%s交谈" % target_name
	else:
		interact_button.text="点击前往%s · %.0f步" % [target_name,world.player.position.distance_to(world.target_point(target_action))]
	options.modulate.a=1
	for b in options.get_children():
		if b is Button:b.disabled=paused
	if mode=="walk":
		interact_button.show()
		controls.show()
		move_button.show()
	navigation_age+=delta
	if navigation_age>1 and world.player.position.distance_to(last_saved_position)>0.3:
		navigation_age=0
		write_navigation()
	diagnostics_age+=delta
	if OS.has_feature("web") and diagnostics_age>0.2:
		diagnostics_age=0
		JavaScriptBridge.eval("window.qinThirdPerson=%s;" % JSON.stringify({"mode":mode,"target":target_action,"task":task_title.text,"instruction":task_description.text,"paper":paper.visible,"dialogue":dialog_open,"beat":current_id}),true)

func read_navigation() -> void:
	var raw:=FileAccess.get_file_as_string(NAV_PATH) if FileAccess.file_exists(NAV_PATH) else ""
	if OS.has_feature("web"):
		var browser: Variant=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem(%s)||'';}catch(e){return '';}})()" % JSON.stringify(NAV_STORAGE),true)
		if browser is String and not browser.is_empty():raw=browser
	var parsed: Variant=JSON.parse_string(raw) if not raw.is_empty() else null
	if parsed is Dictionary:navigation=parsed

func restore_navigation() -> void:
	var pos: Variant=navigation.get("position",[])
	if not pos is Array or pos.size()!=3:return
	var point:=Vector3(float(pos[0]),float(pos[1]),float(pos[2]))
	if point.is_finite() and absf(point.x)<10.8 and point.z>-14 and point.z<14:
		world.player.position=Vector3(point.x,0.05,point.z)
		world.yaw=float(navigation.get("yaw",0))
		world.update_camera(1)

func write_navigation() -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):return
	last_saved_position=world.player.position
	navigation={"schema":1,"scene":int(state.get("scene_index",0)),"position":[last_saved_position.x,last_saved_position.y,last_saved_position.z],"yaw":world.yaw}
	var raw:=JSON.stringify(navigation)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(()=>{try{localStorage.setItem(%s,%s);}catch(e){}})()" % [JSON.stringify(NAV_STORAGE),JSON.stringify(raw)],true)
	var file:=FileAccess.open(NAV_PATH,FileAccess.WRITE)
	if file:file.store_string(raw)
