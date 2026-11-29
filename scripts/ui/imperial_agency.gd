class_name ImperialAgency
extends CinematicPresence
## Experimental direction, sharing the original core and byte-identical writer data.
const WORLD_SHOTS := {
	"verified_road":{"art":"res://assets/rain_audience/bridge.jpg","where":"两日后 · 西征粮道","step":"粮车到了"},
	"verified_cost":{"art":"res://assets/agency/valley_wait.jpg","where":"两日后 · 谷口外的高地","step":"也有没能留下的"},
	"rushed_fields":{"art":"res://assets/agency/valley_taken.jpg","where":"当夜 · 西征谷口","step":"军令到了"},
	"rushed_cost":{"art":"res://assets/rain_audience/household.jpg","where":"同一夜 · 沿途民户","step":"代价也到了"},
	"delegated_road":{"art":"res://assets/agency/terminal_route.jpg","where":"当夜 · 终端调度的粮道","step":"指令先于复核"},
	"delegated_cost":{"art":"res://assets/agency/unsigned_receipt.jpg","where":"同一夜 · 驿站","step":"少了一道人的签名"},
	"reaction":{"art":"res://assets/rain_audience/zhao_doubt.jpg","where":"回到咸阳 · 御前复命","step":"他会记住，你怎样待他"},
	"closing":{"art":"res://assets/presence/presence.jpg","where":"咸阳 · 又一份急报","step":"命令之后，天下仍在往前"}
}
var chronicle: ImperialChronicle
var chronicle_button: Button
var order_thread: Label
var location_label: Label
var world_step: Label
var chapter_wash: ColorRect
var world_age := 0.0
var world_key := ""
var pending_world_voice := false
var world_actor := ""
var world_text := ""
var chronicle_was_paused := false
var agency_diagnostics_age := 0.0

func _init() -> void:
	departure_seconds=2.7
	preferences_storage="qin.agency.director.auto"

func _ready() -> void:
	super._ready()
	name="ImperialAgency"
	chapter.size.x=670
	chronicle_button=button_at(self,"史册  0",Vector2(741,29),Vector2(112,38),open_chronicle)
	chronicle_button.name="OpenChronicle"
	order_thread=label_at(self,"",Vector2(65,112),Vector2(950,76),23,GOLD)
	order_thread.add_theme_color_override("font_shadow_color",Color.BLACK)
	order_thread.add_theme_constant_override("shadow_offset_y",3)
	location_label=label_at(self,"",Vector2(88,455),Vector2(1100,44),31,TEXT)
	world_step=label_at(self,"",Vector2(91,414),Vector2(1100,30),16,GOLD)
	for label in [order_thread,location_label,world_step]:label.hide()
	chapter_wash=ColorRect.new()
	chapter_wash.size=BASE
	chapter_wash.color=Color.BLACK
	chapter_wash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	chapter_wash.hide()
	add_child(chapter_wash)
	chronicle=ImperialChronicle.new()
	chronicle.z_index=30
	add_child(chronicle)
	chronicle.close_requested.connect(close_chronicle)

func render(value: Dictionary,dramatic_core: RainAudienceCore) -> void:
	super.render(value,dramatic_core)
	chronicle_button.text="史册  %d" % state.get("history",[]).size()
	if state["phase"]!="result":
		for label in [order_thread,location_label,world_step]:label.hide()
		world_key=""
		pending_world_voice=false
	trace_agency()

func render_line() -> void:
	direction.show()
	super.render_line()
	if state.get("phase","")!="result":return
	var id:=str(state.get("rain_night",{}).get("beat","")) if core.active() else str(core.current_scene()["id"])+":"+str(state.get("draft",{}).get("choice",""))
	var entry: Dictionary=WORLD_SHOTS.get(id,{})
	if entry.is_empty():
		entry={"where":str(core.current_scene()["title"]),"step":"这道诏令，正在成为现实"}
	var path:=str(entry.get("art",""))
	if not path.is_empty() and ResourceLoader.exists(path):set_art(path)
	location_label.text=str(entry["where"])
	world_step.text=str(entry["step"])
	order_thread.text="你颁下的诏令\n"+str(state["history"][-1]["choice"])
	for label in [order_thread,location_label,world_step]:label.show()
	direction.hide()
	if id!=world_key:
		world_key=id
		world_age=0
		pending_world_voice=true
		world_actor=str(core.current_beat()["actor"] if core.active() else core.current_scene()["actor"])
		world_text=caption.text
		voice.stop()
		auto_delay+=1.1

func show_moment() -> void:
	# Dispatch comes before the report. Do not announce the outcome at the seal.
	moment.text="你的军令，已出殿"
	outcome.text=str(state["history"][-1]["choice"])
	moment_age=departure_seconds
	moment.show()
	outcome.show()

func build_choices() -> void:
	super.build_choices()
	if state.get("phase","")=="result":
		open_words.hide()
		if core.active() and next_line.visible:
			var actions: Array=core.current_beat().get("actions",[])
			if not actions.is_empty():next_line.text=str(actions[0]["label"])+"  →"
			next_line.position=Vector2(88,706)
			next_line.size=Vector2(770,55)
			continue_cue.text="命令已经执行。你可以停下来，看清它改变了什么。"
		elif not core.active():
			options.get_child(0).text="让这份回报入案  ·  宣下一人 →" if int(state["scene_index"])<3 else "合上最后一份回报  ·  看帝国的终局 →"
	else:
		next_line.position=Vector2(935,716)
		next_line.size=Vector2(168,44)

func choose(index: int) -> void:
	if departure_age>=0 or chronicle.visible:return
	super.choose(index)

func continue_story() -> void:
	if departure_age>=0 or chronicle.visible:return
	super.continue_story()

func toggle_words() -> void:
	if chronicle.visible or state.get("phase","")!="audience":return
	super.toggle_words()

func open_chronicle() -> void:
	if chronicle.visible or pending_index>=0 or awaiting_reply or modal!="":return
	chronicle_was_paused=paused
	if not paused:toggle_pause()
	modal="chronicle"
	chronicle.open_records(state,core.script_data)
	trace_agency()

func close_chronicle() -> void:
	if not chronicle.visible:return
	chronicle.hide()
	modal=""
	if not chronicle_was_paused and paused:toggle_pause()
	chronicle_button.grab_focus()
	trace_agency()

func reset_navigation() -> void:
	super.reset_navigation()
	world_key=""
	world_age=0
	pending_world_voice=false

func close() -> void:
	if is_instance_valid(chronicle):chronicle.hide()
	pending_world_voice=false
	super.close()

func _unhandled_key_input(event: InputEvent) -> void:
	if chronicle.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:close_chronicle()
		get_viewport().set_input_as_handled()
		return
	super._unhandled_key_input(event)

func _process(delta: float) -> void:
	if not visible:return
	super._process(delta)
	if state.is_empty():return
	var is_result: bool=state["phase"]=="result"
	if is_result and departure_age<0 and not paused and modal=="":
		world_age+=delta
		if pending_world_voice and world_age>=1.0:
			pending_world_voice=false
			voice.say(world_actor,world_text)
	if is_result:
		if departure_age>=0:
			for node in [caption,speaker,options,next_line,order_thread,location_label,world_step]:node.hide()
		else:
			moment.hide()
			outcome.hide()
			caption.visible=world_age>=0.7
			speaker.visible=world_age>=0.7
			order_thread.show()
			location_label.modulate.a=clampf(world_age/0.65,0,1)
			world_step.modulate.a=location_label.modulate.a
			location_label.show()
			world_step.show()
			chapter_wash.color.a=maxf(0,0.7-world_age*1.7)
			chapter_wash.visible=chapter_wash.color.a>0
	else:
		chapter_wash.hide()
		for label in [order_thread,location_label,world_step]:label.hide()
	agency_diagnostics_age+=delta
	if agency_diagnostics_age>=0.2:
		agency_diagnostics_age=0
		trace_agency()

func trace_agency() -> void:
	if OS.has_feature("web") and is_instance_valid(chronicle):
		JavaScriptBridge.eval("window.qinAgency=%s;" % JSON.stringify({"visible":visible,"world_key":world_key,"world_age":world_age,"departure":departure_age,"chronicle":chronicle.visible,"records":chronicle.events.size(),"selected_record":chronicle.selected_index,"location":location_label.text,"order":order_thread.text,"caption_visible":caption.visible,"experimental":true}),true)
