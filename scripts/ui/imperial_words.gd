class_name ImperialWords
extends ImperialStage
## The player's words stay visible while they choose their concrete authored meaning.
var intent_panel: Control
var intent_quote: Label
var intent_choices: BoxContainer
var intent_plan: Array[Dictionary]=[]
var intent_revision := -1
var intent_beat := ""
var intent_was_paused := false
var last_words := ""
var intent_diagnostics_age := 0.0

func _ready() -> void:
	super._ready()
	name="ImperialWords"
	intent_panel=Control.new()
	intent_panel.size=BASE
	intent_panel.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(intent_panel)
	var wash:=ColorRect.new()
	wash.size=BASE
	wash.color=Color(0.015,0.02,0.025,0.3)
	intent_panel.add_child(wash)
	panel_at(intent_panel,Vector2(60,455),Vector2(1320,336),Color(0.025,0.04,0.045,0.98))
	label_at(intent_panel,"你刚才说",Vector2(88,475),Vector2(1210,30),18,GOLD)
	var scroll:=ScrollContainer.new()
	scroll.position=Vector2(88,518)
	scroll.size=Vector2(1255,65)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	intent_panel.add_child(scroll)
	intent_quote=label_at(scroll,"",Vector2.ZERO,Vector2(1235,0),25,TEXT)
	intent_quote.custom_minimum_size.x=1235
	intent_quote.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label_at(intent_panel,"现在，你要他怎样回应？",Vector2(88,596),Vector2(1255,27),17,GOLD)
	intent_choices=HBoxContainer.new()
	intent_choices.position=Vector2(88,638)
	intent_choices.size=Vector2(1255,73)
	intent_choices.add_theme_constant_override("separation",16)
	intent_panel.add_child(intent_choices)
	button_at(intent_panel,"先收回这句话",Vector2(1115,740),Vector2(228,37),close_intent)
	label_at(intent_panel,"你的决定，还握在你手里。",Vector2(88,746),Vector2(965,28),16,Color("#b4ada0"))
	intent_panel.hide()
	words.placeholder_text="照你的意思问：例如，不要当众责问，给他一次重报机会。"

func offer_words(text: String) -> bool:
	var plan:=ImperialIntent.suggest(text,core)
	if plan.is_empty():return false
	if pending_index>=0 or awaiting_reply:return true
	last_words=text
	intent_plan=plan
	intent_revision=int(state["revision"])
	intent_beat=current_id
	intent_was_paused=paused
	if not paused:toggle_pause()
	modal="intent"
	intent_quote.text="「 "+text+" 」"
	for child in intent_choices.get_children():
		intent_choices.remove_child(child)
		child.queue_free()
	for i in range(mini(plan.size(),3)):
		var index:=i
		var count:=mini(plan.size(),3)
		var width: float=(1255.0-float(count-1)*16.0)/float(count)
		var b:=button_at(intent_choices,str(plan[i]["label"]),Vector2.ZERO,Vector2(width,73),func():confirm_intent(index))
		b.custom_minimum_size=Vector2(width,73)
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size",20)
	intent_panel.show()
	trace_intent()
	return true

func close_intent() -> void:
	if not intent_panel.visible:return
	intent_panel.hide()
	modal=""
	if not intent_was_paused and paused:toggle_pause()
	intent_plan=[]
	trace_intent()

func confirm_intent(index: int) -> void:
	if not intent_panel.visible or index<0 or index>=intent_plan.size():return
	var suggestion:=intent_plan[index].duplicate(true)
	var current: bool=int(state["revision"])==intent_revision and current_id==intent_beat and state["phase"]=="audience"
	close_intent()
	if not current:
		show_message("眼前的奏对已经变了。先听清这一句，再决定。")
		return
	if paused:
		show_message("奏对仍在暂停。继续之后，你可以再开口。")
		return
	match suggestion["kind"]:
		"action":choose(int(suggestion["index"]))
		"proof":inspect_proof()
		"question":question_requested.emit(int(suggestion["index"]))
		"scan":scan_requested.emit()
		"decree":
			if suggestion.has("index"):select_route(int(suggestion["index"]))
			open_decree()
	trace_intent()

func render(value: Dictionary,dramatic_core: RainAudienceCore) -> void:
	if is_instance_valid(intent_panel) and intent_panel.visible:close_intent()
	super.render(value,dramatic_core)

func close() -> void:
	if is_instance_valid(intent_panel):intent_panel.hide()
	intent_plan=[]
	super.close()

func _unhandled_key_input(event: InputEvent) -> void:
	if intent_panel.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:close_intent()
		get_viewport().set_input_as_handled()
		return
	super._unhandled_key_input(event)

func _process(delta: float) -> void:
	super._process(delta)
	if not visible:return
	intent_diagnostics_age+=delta
	if intent_diagnostics_age>=0.2:
		intent_diagnostics_age=0
		trace_intent()

func trace_intent() -> void:
	if OS.has_feature("web") and is_instance_valid(intent_panel):
		var labels: Array=[]
		for suggestion in intent_plan:labels.append(suggestion["label"])
		JavaScriptBridge.eval("window.qinIntent=%s;" % JSON.stringify({"visible":intent_panel.visible,"words":last_words,"candidates":labels,"revision":intent_revision}),true)
