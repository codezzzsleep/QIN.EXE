class_name ContinuousExpedition
extends ImperialExpedition
## One continuous place for looking, reading, speaking and deciding.
var continuity: SceneContinuity
var foley: InteractionFoley
var conversation: Control
var spoken_text: Label
var spoken_actor: Label
var speech_wait: Label
var auto_button: Button
var world_signature:=""
var hidden_world: Array[CanvasItem]=[]
var in_world_dialogue:=false
var book_page:=0
var book_marks: Dictionary={}
var book_pause: Button
var last_score_context:="court"
var speech_length:=0.0
var actor_fade: Tween
var previous_actor: TextureRect
var scene_zoom:=1.0

func _ready() -> void:
	super._ready()
	foley=InteractionFoley.new();add_child(foley)
	conversation=group(canvas);conversation.z_index=14;conversation.hide()
	continuity=SceneContinuity.new();continuity.z_index=60;canvas.add_child(continuity)
	# Mouse priority follows sibling order, independent of drawing z_index.
	for node in [overlay,preference_panel,desktop_options,music_controls]:canvas.move_child(node,canvas.get_child_count()-1)
	canvas.move_child(continuity,canvas.get_child_count()-1)

func fade_view(seconds: float=.32) -> void:
	if not is_instance_valid(continuity):return
	continuity.enabled=not preference_panel.reduced_motion
	continuity.dissolve(seconds)

func explicit_pause() -> bool:
	if is_instance_valid(prologue) and prologue.visible:return prologue.paused
	if modal=="mission_pause":return true
	return modal_prior_pause if not modal.is_empty() else paused

func score_is_paused() -> bool:
	return explicit_pause() and modal!="music"

func score_has_speech() -> bool:
	if is_instance_valid(prologue) and prologue.visible:
		return prologue.narration.player.playing and not prologue.narration.player.stream_paused
	return super.score_has_speech()

func score_context() -> String:
	# Reading and previewing a decree keep the current bed and decoder position.
	if mode in ["loadout","mission"] or view.get("phase","")=="result":last_score_context="command"
	elif modal.is_empty() and not directing and mode=="explore":last_score_context="court"
	return last_score_context

func room_is_paused() -> bool:
	return muted or explicit_pause() or not stage_group.visible or not preference_panel.environment_enabled

func hide_world_controls() -> void:
	for node in play_layer.get_children():
		if node is TextureRect:continue
		if node is Line2D or node is Control and node.position.y>105:
			if node.visible:hidden_world.append(node);node.hide()

func restore_world_controls() -> void:
	for node in hidden_world:
		if is_instance_valid(node):node.show()
	hidden_world=[]

func show_exploration(place: String="") -> void:
	if directing or view.get("phase","")!="audience":return
	if not modal.is_empty():return
	var location: String=place if not place.is_empty() else (place_id if not place_id.is_empty() else chapter_play()["scenes"][0]["id"])
	var signature: String=str(view["run"])+":"+core.chapter()["id"]+":"+location
	var reuse: bool=signature==world_signature and is_instance_valid(scene_back) and scene_back.is_inside_tree()
	if is_instance_valid(conversation):conversation.hide()
	if reuse:
		restore_world_controls();mode="explore";play_layer.show()
		actions.hide();toolrow.hide();dialogue_scroll.hide();actor_label.hide()
		save_journey()
	else:
		fade_view(.42 if not world_signature.is_empty() else .28)
		if is_instance_valid(foley) and not muted and not explicit_pause():foley.cue("steps")
		hidden_world=[]
		super.show_exploration(place)
		world_signature=str(view["run"])+":"+core.chapter()["id"]+":"+place_id
	if is_instance_valid(scene_hint):
		scene_hint.text=scene_status()
	in_world_dialogue=false

func scene_status() -> String:
	if core.chapter()["id"]=="west":
		if place_id=="grain":return "粮帐里的人还在。问蒙毅，翻实收簿；看过的原件会留在案上。"
		if place_id=="road":return "桥与高地都在眼前。原件齐了，再决定让哪支队伍先行。"
		if view["reversal"]:return "赵明已经交代。你怎么问的，他记得；现在让军令走通。"
	return "眼前的人与物件仍在。随时查阅案卷，或接着问一句。"

func present_beat() -> void:
	var remains_here: bool=event_kind in ["question","free_reply","proof","scan","companion","reversal"]
	if not remains_here:fade_view(.34)
	super.present_beat()
	if not is_instance_valid(conversation):return
	in_world_dialogue=remains_here
	if remains_here:
		# Keep the actual scene and its people; only the spoken intent changes.
		var running:=directing;directing=false
		show_exploration(place_id)
		directing=running;in_world_dialogue=true;mode="dialogue"
		play_layer.show();hide_world_controls();scene_controls.hide()
		show_conversation()
	else:
		conversation.hide()
		auto_button=button(scene_controls,"continuous_auto","演出连播 · 开" if journey.get("autoplay",true) else "演出连播 · 关",Vector2(83,654),Vector2(237,39),toggle_autoplay)
	var cue: Dictionary=sequence[sequence_index]
	speech_length=voice.player.stream.get_length() if voice.player.stream!=null and voice.player.playing else 0.0
	if remains_here:update_world_reaction(cue)
	save_journey()

func update_world_reaction(cue: Dictionary) -> void:
	if cue["actor"]!="zhao" or place_id!="command" or core.chapter()["id"]!="west":return
	var path: String=cue["art"]
	if not path.get_file().begins_with("zhao_"):return
	for node in play_layer.get_children():
		if node is TextureRect and node!=scene_back and node.texture!=null and node.texture.resource_path.contains("zhao_"):
			if node.texture.resource_path==path:return
			if actor_fade!=null and actor_fade.is_valid():actor_fade.kill()
			if is_instance_valid(previous_actor):previous_actor.queue_free()
			previous_actor=TextureRect.new();previous_actor.texture=node.texture
			previous_actor.position=node.position;previous_actor.size=node.size
			previous_actor.expand_mode=node.expand_mode;previous_actor.stretch_mode=node.stretch_mode
			previous_actor.material=node.material;previous_actor.mouse_filter=Control.MOUSE_FILTER_IGNORE
			play_layer.add_child(previous_actor);play_layer.move_child(previous_actor,node.get_index()+1)
			node.texture=load(path)
			actor_fade=node.create_tween();actor_fade.tween_property(previous_actor,"modulate:a",0.0,.38)
			actor_fade.tween_callback(previous_actor.queue_free)
			return

func show_conversation() -> void:
	clear(conversation)
	var cue: Dictionary=sequence[sequence_index]
	panel_at(conversation,Vector2(38,562),Vector2(1364,230),Color(.025,.042,.047,.94))
	spoken_actor=text_at(conversation,"秦始皇 · 你" if cue["actor"]=="emperor" else str(data["characters"].get(cue["actor"],{}).get("name",cue["actor"])),Vector2(70,580),Vector2(1250,34),22,GOLD)
	spoken_text=text_at(conversation,cue["text"],Vector2(70,626),Vector2(1290,91),25)
	spoken_text.size=Vector2(1290,91)
	auto_button=button(conversation,"continuous_auto","对白连播 · 开" if journey.get("autoplay",true) else "对白连播 · 关",Vector2(70,737),Vector2(221,40),toggle_autoplay)
	speech_wait=text_at(conversation,"听他说完，也可以空格继续。",Vector2(321,741),Vector2(650,33),17,JADE)
	button(conversation,"participation_next","继续听 →" if sequence_index<sequence.size()-1 else "接着由朕来 →",Vector2(1058,734),Vector2(309,47),next_beat,true)
	conversation.show()

func toggle_autoplay() -> void:
	journey["autoplay"]=not journey.get("autoplay",true);save_journey()
	if is_instance_valid(auto_button):auto_button.text="演出连播 · 开" if journey["autoplay"] else "演出连播 · 关"

func next_beat() -> void:
	if paused or not modal.is_empty():return
	if is_instance_valid(conversation):conversation.hide()
	super.next_beat()

func open_proof(id: String) -> void:
	if not core.chapter()["evidence"].has(id) or id not in view["offered"]:return
	book_page=0;book_marks={};modal_payload=id
	show_modal("proof");draw_book()
	if not muted and not explicit_pause():foley.cue("paper")

func draw_book() -> void:
	clear(modal_panel)
	var id: String=modal_payload
	var proof: Dictionary=core.chapter()["evidence"][id]
	var left_color:=Color("#d8c7a3");var ink:=Color("#392e22")
	panel_at(modal_panel,Vector2(62,176),Vector2(904,512),Color("#372e23"))
	panel_at(modal_panel,Vector2(70,184),Vector2(438,496),left_color)
	panel_at(modal_panel,Vector2(513,184),Vector2(445,496),Color("#cfbc96"))
	text_at(modal_panel,"御前原件  /  "+str(proof["title"]),Vector2(98,208),Vector2(820,52),27,ink)
	var source_label:=text_at(modal_panel,proof["source"],Vector2(98,279),Vector2(375,65),17,Color("#6e573c"))
	source_label.size=Vector2(375,65)
	var original:=text_at(modal_panel,proof["text"],Vector2(98,363),Vector2(375,278),24,ink)
	original.size=Vector2(375,278)
	text_at(modal_panel,"朕亲自核对" if book_page==0 else "留在案上的批注",Vector2(545,280),Vector2(380,44),25,ink)
	if core.chapter()["id"]=="west" and id=="receipt":
		var values: Array=[["sent","发出",300],["received","实收",132],["needed","前营最低",210]]
		for i in range(values.size()):
			var key: String=values[i][0]
			var b:=button(modal_panel,"book_mark:"+key,("✓ " if book_marks.has(key) else "○ ")+str(values[i][1])+"    %d石" % values[i][2],Vector2(545,345+i*61),Vector2(380,50),func():book_marks[key]=true;draw_book();if not muted and not explicit_pause():foley.cue("chalk"),book_marks.has(key))
			b.add_theme_font_size_override("font_size",21)
		var finding: String="点账目逐项核对。发出，不等于送到。"
		if book_marks.size()==3:finding="途中相差168石。距离前营最低所需，还缺78石。"
		var note:=text_at(modal_panel,finding,Vector2(545,542),Vector2(380,82),22,ink);note.size=Vector2(380,82)
	else:
		var note: String="这份原件由"+str(proof["source"])+"留下。\n把它与人物的原话对照，再决定它能证明什么。"
		if book_page==1:note="原件不会替你决定。\n\n已读凭据可以放进案卷，与另一份原件并排举证。"
		var note_label:=text_at(modal_panel,note,Vector2(545,347),Vector2(380,245),23,ink);note_label.size=Vector2(380,245)
	button(modal_panel,"book_page","翻到批注页 →" if book_page==0 else "← 回原件页",Vector2(545,634),Vector2(380,35),func():book_page=1-book_page;draw_book();if not muted and not explicit_pause():foley.cue("page"))
	button(modal_panel,"accept_proof","把原件留在案上，让他回应 →" if id not in view["known"] else "原件仍在 · 合上回现场",Vector2(378,718),Vector2(588,57),func():close_modal();perform(core.inspect(id,int(view["revision"]))),true)
	button(modal_panel,"close_modal","轻轻合上",Vector2(62,718),Vector2(285,57),close_modal)
	book_pause=button(modal_panel,"book_pause","继续现场" if explicit_pause() else "暂停现场",Vector2(1095,89),Vector2(205,40),toggle_book_pause)
	text_at(modal_panel,"宫中声息仍在 · 原件由你亲自读",Vector2(63,112),Vector2(890,33),18,GOLD)

func toggle_book_pause() -> void:
	modal_prior_pause=not modal_prior_pause
	if is_instance_valid(book_pause):book_pause.text="继续现场" if explicit_pause() else "暂停现场"

func show_modal(kind: String) -> void:
	fade_view(.24)
	var keep_scene: bool=is_instance_valid(scene_back) and scene_back.is_inside_tree() and mode in ["explore","dialogue"]
	super.show_modal(kind)
	if keep_scene:
		play_layer.show();hide_world_controls()
	if is_instance_valid(conversation):conversation.hide()
	var shade:=overlay.get_child(0) as ColorRect
	if shade:shade.color=Color(.01,.02,.025,.38 if keep_scene else .75)
	canvas.move_child(overlay,canvas.get_child_count()-1)
	if is_instance_valid(continuity):canvas.move_child(continuity,canvas.get_child_count()-1)

func close_modal() -> void:
	var was: String=modal
	if not was.is_empty():fade_view(.24)
	super.close_modal()
	if was=="proof" and is_instance_valid(foley) and not muted and not explicit_pause():foley.cue("paper")
	if directing and in_world_dialogue and is_instance_valid(conversation):play_layer.show();conversation.show()

func open_questions() -> void:
	show_modal("questions")
	var x:=640.0 if place_id=="command" and core.chapter()["id"]=="west" else 62.0
	panel_at(modal_panel,Vector2(x,126),Vector2(738,578),Color(.025,.043,.05,.96))
	text_at(modal_panel,"朕接着问你。",Vector2(x+32,157),Vector2(672,54),31,GOLD)
	var i:=0
	for item in core.chapter()["questions"]:
		var q: Dictionary=item
		var allowed: bool=not q.get("after_reversal",false) or view["reversal"]
		for requirement in q.get("requires",[]):
			if requirement not in view["known"]:allowed=false
		var b:=button(modal_panel,"question:"+q["id"],("再问 · " if q["id"] in view["asked"] else "")+q["label"],Vector2(x+32,235+i*96),Vector2(672,78),func():ask_at_scene(q["id"]),allowed)
		b.disabled=not allowed;b.add_theme_font_size_override("font_size",21);i+=1
	button(modal_panel,"questions_evidence","把呈上的原件翻给朕看",Vector2(x+32,548),Vector2(672,51),open_presented_evidence)
	button(modal_panel,"close_modal","先听到这里",Vector2(x+32,630),Vector2(672,43),close_modal)

func show_title() -> void:
	in_world_dialogue=false;world_signature="";hidden_world=[]
	if is_instance_valid(conversation):conversation.hide()
	if is_instance_valid(continuity):continuity.stop()
	super.show_title()

func open_loadout() -> void:
	fade_view(.38)
	if is_instance_valid(foley) and not muted and not explicit_pause():foley.cue("paper")
	if is_instance_valid(conversation):conversation.hide()
	world_signature="";hidden_world=[]
	super.open_loadout()

func start_mission() -> void:
	fade_view(.34)
	super.start_mission()

func accept_plan() -> void:
	fade_view(.32)
	super.accept_plan()

func render_map() -> void:
	if is_instance_valid(conversation):conversation.hide()
	world_signature="";hidden_world=[]
	fade_view(.38)
	super.render_map()

func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(conversation):return
	var active: bool=not explicit_pause()
	if not modal.is_empty() and active:
		motion_age+=delta
		if is_instance_valid(scene_material):scene_material.set_shader_parameter("scene_time",motion_age)
		if is_instance_valid(actor_material):actor_material.set_shader_parameter("scene_time",motion_age)
	if is_instance_valid(foley):foley.stream_paused=muted or explicit_pause()
	if directing and stage_group.visible and modal.is_empty() and journey.get("autoplay",true) and active and not free_pending and voice.status!="loading":
		var cue: Dictionary=sequence[sequence_index]
		var reading: float=maxf(2.2,float(str(cue["text"]).length())/7.5+.6)
		if sequence_age>maxf(reading,speech_length+.45) and not voice.player.playing:
			next_beat()
			return
	if not in_world_dialogue or not directing or not stage_group.visible:return
	dialogue_scroll.hide();actor_label.hide();scene_controls.hide()
	if not modal.is_empty():conversation.hide();return
	play_layer.show();conversation.show()
	if is_instance_valid(spoken_text):spoken_text.visible_characters=-1 if preference_panel.reduced_motion else int(sequence_age*47)+1
	if is_instance_valid(speech_wait):speech_wait.text="人物在说，你随时可以接话。" if voice.player.playing else "听完这一句，现场接着由你来。"

func _input(event: InputEvent) -> void:
	if is_instance_valid(continuity) and continuity.active:
		if event is InputEventKey and event.pressed and event.keycode not in [KEY_ESCAPE,KEY_F11]:get_viewport().set_input_as_handled();return
	super._input(event)

func trace() -> void:
	super.trace()
	if not OS.has_feature("web") or not is_instance_valid(conversation):return
	var controls: Dictionary={}
	collect_controls(conversation,controls)
	JavaScriptBridge.eval("window.qinContinuous=%s" % JSON.stringify({"world_dialogue":in_world_dialogue,"scene":world_signature,"autoplay":journey.get("autoplay",true),"book_page":book_page,"book_marks":book_marks,"explicit_pause":explicit_pause(),"transition":continuity.active if is_instance_valid(continuity) else false,"transition_progress":continuity.progress if is_instance_valid(continuity) else 1,"transitions":continuity.changes if is_instance_valid(continuity) else 0,"controls":controls}),true)
