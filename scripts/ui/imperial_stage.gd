class_name ImperialStage
extends ImperialAgency
## A quiet stage for human decisions, with physical mandate slips and an imperial voice.
var desk: ImperialDesk
var decision_age := 0.0
var decision_delay := 0.38
var emperor_shot := false
var response_status: Label
var stage_diagnostics_age := 0.0

func _ready() -> void:
	super._ready()
	name="ImperialStage"
	remove_child(auto_button)
	menu.add_child(auto_button)
	auto_button.position=Vector2(14,228)
	auto_button.size=Vector2(237,38)
	menu.size.y=280
	var backdrop:=menu.get_child(0) as Control
	backdrop.size=menu.size
	open_words.text="朕亲自问  /"
	continue_cue.text=""
	response_status=label_at(self,"",Vector2(91,518),Vector2(1210,28),16,GOLD)
	response_status.hide()

func build_command_table() -> void:
	desk=ImperialDesk.new()
	add_child(desk)
	paper=desk
	decree_title=desk.title
	decree_facts=desk.facts
	paper_budget=desk.budget
	paper_warning=desk.warning
	decree_caption=desk.caption
	decree_map=desk.map
	route_buttons=desk.routes
	seal_button=desk.seal
	seal_progress=desk.progress
	desk.route_selected.connect(select_route)
	desk.review_requested.connect(seal)
	desk.seal_started.connect(begin_seal_hold)
	desk.seal_released.connect(end_seal_hold)
	desk.return_requested.connect(close_decree)

func update_decree() -> void:
	super.update_decree()
	var option:=core.choice(selected)
	var actor_id:=str(core.current_scene()["actor"])
	if selected in ["delegate","surrender"]:actor_id="terminal"
	var actor_name:=str(core.script_data["actors"][actor_id]["name"])
	desk.refresh_choices(core.current_scene()["choices"],selected,reviewed(),actor_name)
	if core.active():
		decree_title.text="这道军令，怎样出殿"
		decree_caption.text="选中简牍，再检视；只有你的御玺能让它发生。"
	else:
		decree_facts.text=str(option["description"])+"\n\n承办 · "+actor_name
		var assessed:=core.assess(selected)
		if assessed["promise"]:decree_facts.text+="\n\n承诺：下一幕停征，另还160石。"
		elif assessed["breaks_promise"]:decree_facts.text+="\n\n此令将违背已经盖玺的停征承诺。"
		elif option.get("transfer",false):decree_facts.text+="\n\n永久授权后，人类签署不再必要。"

func render_line() -> void:
	emperor_shot=false
	decision_age=0
	var defer_report: bool=state.get("phase","")=="result"
	var speech_enabled:=voice.enabled
	if defer_report:voice.enabled=false
	super.render_line()
	voice.enabled=speech_enabled
	if state.get("phase","")=="audience":
		# Let the reaction register before choices settle, without hiding the text.
		options.modulate.a=0
		if core.active() and current_id=="caught":
			response_status.text="赵明停住了。现在，他在等你怎样处置。"
		elif core.active() and current_id=="responsibility":
			response_status.text="两人都没有再说话。御案前，只剩你的决定。"
		else:response_status.text=""
		response_status.visible=not response_status.text.is_empty()
		if response_status.visible:direction.hide()

func build_choices() -> void:
	super.build_choices()
	if core!=null and core.active() and current_id in CONNECTIVE and state.get("phase","")=="audience":
		var actions: Array=core.current_beat().get("actions",[])
		if not actions.is_empty():next_line.text=str(actions[0]["label"])+"  →"
		next_line.position=Vector2(660,711)
		next_line.size=Vector2(443,51)
		continue_cue.text="奏对继续中  ·  可随时亲自开口"
	if core!=null and core.active() and current_id not in CONNECTIVE and state.get("phase","")=="audience":
		continue_cue.text="所有人都在等你开口。"
	if state.get("phase","")=="result":response_status.hide()

func choose(index: int) -> void:
	super.choose(index)
	if pending_index>=0:
		emperor_shot=true
		set_art("presence")
		speaker_portrait.hide()
		response_status.text="朕说——"
		response_status.show()
		action_quote.add_theme_font_size_override("font_size",34)

func begin_seal_hold() -> void:
	super.begin_seal_hold()
	desk.pressing=holding

func end_seal_hold() -> void:
	super.end_seal_hold()
	if is_instance_valid(desk):
		desk.pressing=false
		desk.press_fraction=0

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_instance_valid(desk):end_seal_hold()

func _process(delta: float) -> void:
	if not visible:return
	super._process(delta)
	if not paused and modal=="" and not menu.visible:decision_age+=delta
	var can_act:=not paused and pending_index<0 and departure_age<0 and not awaiting_reply
	if state.get("phase","")=="audience":
		options.modulate.a=clampf(decision_age/decision_delay,0,1)
		for child in options.get_children():
			if child is Button:child.disabled=not can_act or decision_age<0.12
		open_words.modulate.a=1 if free_panel.visible or open_words.is_hovered() else 0.72
		if pending_index>=0:caption.hide()
	if pending_index<0 and emperor_shot:
		emperor_shot=false
		response_status.hide()
	if modal!="" or state.get("phase","")=="result":response_status.hide()
	if paper.visible:
		desk.moving=not paused
		desk.pressing=holding
		desk.press_fraction=clampf(hold_age/0.9,0,1)
		seal_picture.hide()
	stage_diagnostics_age+=delta
	if OS.has_feature("web") and stage_diagnostics_age>=0.2:
		stage_diagnostics_age=0
		JavaScriptBridge.eval("window.qinStage=%s;" % JSON.stringify({"desk":paper.visible,"route":desk.selected_index,"reviewed":reviewed() if core!=null else false,"press":desk.press_fraction,"emperor":emperor_shot,"decision_age":decision_age}),true)
