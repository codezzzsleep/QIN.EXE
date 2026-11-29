class_name ImperialParticipation
extends SevenCampaign
## Direct the player's words, the witness and the consequence without settling twice.
const PROGRESS := "user://participation_campaign_v1.json"
const PROGRESS_KEY := "qin.participation.campaign.v1"
const DIRECTION_SAVE := "user://participation_stage_v1.json"
const DIRECTION_KEY := "qin.participation.stage.v1"
var direction: Dictionary={}
var scene_record: Dictionary={}
var sequence: Array[Dictionary]=[]
var sequence_index:=0
var sequence_age:=0.0
var sequence_key:=""
var directing:=false
var report_ready:=false
var event_kind:=""
var event_id:=""
var initiated:=""
var scene_controls: Control
var scene_note: Label
var objective: Label
var trail: Label
var report_card: Control
var captured_line: Dictionary={}
var idle_line: Dictionary={}
var cue_art:=""
var cues: AudioStreamPlayer
var model_reply_voice:=false
var addressed_actor:=""

func _ready() -> void:
	direction=JSON.parse_string(FileAccess.get_file_as_string("res://data/participation_direction.json"))
	scene_record=read_record(DIRECTION_SAVE,DIRECTION_KEY)
	super._ready()
	get_node("/root/GameConnection").configure_seven("participation")
	soundtrack.settings_namespace="participation"
	soundtrack.volume_percent=75
	soundtrack.music_enabled=true
	soundtrack.read_settings()
	preference_panel.storage_namespace="participation"
	preference_panel.reduced_motion=false
	preference_panel.large_subtitles=false
	preference_panel.environment_enabled=true
	preference_panel.read()
	preference_panel.refresh()
	data["characters"].merge(direction["characters"],true)
	if FileAccess.file_exists("res://data/participation_voice_clips.json"):
		var additions: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/participation_voice_clips.json"))
		voice.manifest.get_or_add("clips",{}).merge(additions.get("clips",{}),true)
		voice.manifest.get_or_add("unavailable",{}).merge(additions.get("unavailable",{}),true)
	scene_controls=group(stage_group)
	scene_note=text_at(stage_group,"",Vector2(82,437),Vector2(1260,33),17,JADE)
	objective=text_at(stage_group,"",Vector2(82,192),Vector2(1250,44),19,GOLD)
	objective.add_theme_color_override("font_outline_color",Color.BLACK)
	objective.add_theme_constant_override("outline_size",4)
	trail=text_at(stage_group,"",Vector2(82,240),Vector2(1250,52),17,MUTED)
	trail.add_theme_color_override("font_outline_color",Color.BLACK)
	trail.add_theme_constant_override("outline_size",3)
	report_card=group(stage_group)
	report_card.hide()
	cues=AudioStreamPlayer.new()
	cues.volume_db=-13
	add_child(cues)
	stage_title.position=Vector2(82,85)
	stage_title.size=Vector2(1250,50)
	stage_title.add_theme_font_size_override("font_size",30)
	for child in title_group.get_children():
		if child is Label and child.text=="天下，等你落下最后一玺":child.text="朕的话，天下的回声"
		if child is Label and child.text.begins_with("你拥有未来"):
			child.text="粮车停在玉门之外，有人等你的军令。\n走近问，亲手查，让他看着你回应。\n你的话会出宫门，也会被前线的人记住。"

func button(parent: Node,id: String,text: String,pos: Vector2,dimensions: Vector2,action: Callable,primary: bool=false) -> Button:
	var wrapped:=action
	if id=="confront":wrapped=open_confrontation
	elif id.begins_with("question:") or id.begins_with("intent:") or id in ["scan","companion"]:
		wrapped=func():initiated=id;action.call()
	return super.button(parent,id,text,pos,dimensions,wrapped,primary)

func automatic_scene_enabled() -> bool:
	return false

func on_change(value: Dictionary) -> void:
	var prior:=view.duplicate(true)
	event_kind=""
	event_id=""
	if value["phase"]=="intro":event_kind="intro"
	elif value["phase"]=="reversal":event_kind="reversal"
	elif value["phase"]=="result":event_kind="result"
	elif value["phase"]=="audience":
		if initiated=="free_reply":event_kind="free_reply"
		elif initiated.begins_with("question:") or initiated.begins_with("intent:"):
			event_kind="question";event_id=initiated.get_slice(":",1)
		elif initiated=="scan":event_kind="scan"
		elif initiated=="companion":event_kind="companion"
		elif prior.get("phase","")=="audience" and value["known"]!=prior.get("known",[]):
			for id in value["known"]:
				if id not in prior.get("known",[]):event_kind="proof";event_id=id
		elif prior.get("phase","")=="audience" and value["dialogue"]!=prior.get("dialogue",[]):event_kind="question"
	initiated=""
	super.on_change(value)

func show_line(line: Dictionary) -> void:
	# Base render prepares controls; the director chooses when each voice begins.
	captured_line=line.duplicate(true)

func render_stage() -> void:
	super.render_stage()
	if not is_instance_valid(scene_controls):return
	report_card.hide()
	var key: String="%s:%d" % [str(view["run"]),int(view["revision"])]
	if key!=sequence_key:
		sequence_key=key
		directing=false
		report_ready=false
		var restoring: bool=scene_record.get("key","")==key
		if restoring:
			event_kind=scene_record.get("kind",event_kind)
			event_id=scene_record.get("id",event_id)
		sequence=build_sequence(event_kind,event_id)
		sequence_index=clampi(int(scene_record.get("index",0)) if restoring else 0,0,sequence.size())
		if sequence_index<sequence.size():
			directing=true
			present_beat()
		elif event_kind=="result":
			report_ready=true
			show_report()
		else:
			idle_line=captured_line.duplicate(true)
			super.show_line(idle_line)
	if directing:
		actions.hide();toolrow.hide()
	elif report_ready:show_report()
	else:show_idle()
	objective.text=objective_text()
	trail.text=memory_text()

func shot(id: String) -> String:
	var path: String="res://assets/participation/"+id+".jpg"
	return path if ResourceLoader.exists(path) else core.chapter()["image"]

func beat(actor: String,text: String,art: String,note: String="",next: String="继续听 →") -> Dictionary:
	return {"actor":actor,"text":text,"art":art,"note":note,"next":next}

func build_sequence(kind: String,id: String) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var chapter_data:=core.chapter()
	var chapter_id: String=chapter_data["id"]
	var config: Dictionary=direction["chapters"][chapter_id]
	var opening_art: String=shot(config["opening_shot"]) if not str(config["opening_shot"]).begins_with("res://") else config["opening_shot"]
	if kind=="intro":
		if chapter_id=="west":
			result.append(beat("historian",direction["opening"]["frontline"],shot("frontline_wait"),"玉门之外 · 等一道真正能抵达的军令","回到御前 →"))
			result.append(beat("emperor",direction["opening"]["emperor"],shot("emperor_address"),"你先开口 · 让他对你作答","听赵明如何作答 →"))
		elif not view["history"].is_empty():
			var last: Dictionary=view["history"][-1]
			result.append(beat("historian",str(last["result"]),opening_art,"上一道军令留下的回声","听眼前的人 →"))
		result.append(beat(chapter_data["opening"]["actor"],chapter_data["opening"]["text"],opening_art,"他的奏报 · 仍需你亲自查明","由朕开始问 →"))
	elif kind in ["question","free_reply"]:
		var lines: Array=view["dialogue"]
		for line in lines:
			var emperor: bool=line["actor"]=="emperor"
			var art: String=shot("emperor_question") if emperor else dialogue_art(line["actor"],chapter_id)
			var reply_beat:=beat(line["actor"],line["text"],art,"你的原话 · 他必须听见" if emperor else "他听见之后 · 看他怎样回应","听他回答 →" if emperor else "听清了，继续查问 →")
			reply_beat["dynamic"]=kind=="free_reply" and not emperor and model_reply_voice
			result.append(reply_beat)
	elif kind=="proof":
		var proof: Dictionary=chapter_data["evidence"].get(id,{})
		var presentation: Dictionary=config.get("proofs",{}).get(id,{})
		if presentation.has("question"):result.append(beat("emperor",presentation["question"],shot("emperor_question"),"你把凭据留在御前","看他接住这句话 →"))
		if not presentation.is_empty():result.append(beat(presentation["actor"],presentation["text"],shot(presentation["image"]),"已查明 · "+str(proof.get("title","凭据")),"凭据留下，朕继续问 →"))
		else:result.append(beat("historian",proof.get("text",""),chapter_data["image"],"原件入案 · "+str(proof.get("title","凭据")),"把凭据留在案上 →"))
	elif kind=="scan":
		result.append(beat("terminal",chapter_data["scan"]["text"],shot(config["reaction"]),"2076视界 · 本关仅此一次，判断仍在你手中","亲自核对这条线索 →"))
	elif kind=="companion":
		var line: Dictionary=view["dialogue"][-1]
		result.append(beat(line["actor"],line["text"],dialogue_art(line["actor"],chapter_id),"随行名臣 · 他将自己的名字放进建议里","朕听到了 →"))
	elif kind=="reversal":
		var approach:=current_approach()
		var treatment: Dictionary=direction["approaches"][approach]
		result.append(beat("emperor",treatment["line"],shot("emperor_question"),treatment["caption"],"让他亲口回应 →"))
		result.append(beat(chapter_data["reversal"]["actor"],chapter_data["reversal"]["text"],shot("zhao_confess") if chapter_id=="west" else shot(config["reaction"]),"凭据已经在场 · 他无法绕过这一问","听他如何记住这次问话 →"))
		if chapter_id=="west":
			var response: Dictionary=direction["west_responses"][approach]
			result.append(beat(response["actor"],response["text"],shot(response["image"]),"你的问法，留下了不同的回应","回到御案，由朕定令 →"))
	elif kind=="result":
		var event: Dictionary=view["history"][-1]
		var decree: String=event["choice_id"]
		result.append(beat("emperor","传朕诏令："+str(event["choice"])+"。",shot("emperor_decree"),"御玺已落 · 此令只结算这一次","让传令使接诏 →"))
		for key in ["courier","depart"]:
			var entry: Dictionary=direction["results"][key]
			result.append(beat(entry["actor"],entry["text"],shot(entry["image"]),"令出宫门" if key=="courier" else "驿路之上 · 命令正在抵达","跟着这道军令 →" if key=="courier" else "启封前线回书 →"))
		var outcome: String="res://assets/seven/outcomes/"+chapter_id+"_"+decree+".jpg"
		if chapter_id=="west":outcome=shot(direction["results"]["west"][decree]["image"])
		result.append(beat("historian",event["result"],resolve_art(outcome),"前线回书 · 这是你选定的那条路","再听一个身在其中的人 →" if chapter_id=="west" else "把回书留下 →"))
		if chapter_id=="west":
			var witness: Dictionary=direction["results"]["west"][decree]
			result.append(beat(witness["actor"],witness["text"],outcome,witness["headline"],"记下这道军令 →"))
	return result

func dialogue_art(actor: String,chapter_id: String) -> String:
	if actor=="emperor":return shot("emperor_question")
	if chapter_id=="west":
		if actor=="meng":return shot("meng_presents")
		if actor=="zhao":return shot("zhao_trusted" if view["reversal"] else "zhao_boast")
	var path: String=data["characters"].get(actor,{}).get("portrait","")
	if ResourceLoader.exists(path) and actor in view.get("roster",[]):return path
	return core.chapter()["image"]

func present_beat() -> void:
	var cue: Dictionary=sequence[sequence_index]
	sequence_age=0
	cue_art=str(cue["art"])
	stage_art.texture=load(resolve_art(cue_art))
	var holds_evidence: bool=cue_art in [shot("meng_presents"),shot("meng_witness")]
	actor_label.position.y=542 if holds_evidence else 480
	dialogue_scroll.position.y=590 if holds_evidence else 528
	portrait.hide()
	line_signature=""
	# Player-entered words are shown as spoken intent without an unbounded TTS POST.
	var key:=CharacterVoice.content_key(cue["actor"],cue["text"])
	if not voice.manifest.get("clips",{}).has(key) and not cue.get("dynamic",false):
		voice.stop()
		actor_label.text="秦始皇 · 你" if cue["actor"]=="emperor" else str(data["characters"].get(cue["actor"],{}).get("name",cue["actor"]))
		dialogue.text=cue["text"]
	else:
		super.show_line(cue)
		if cue["actor"]=="emperor":actor_label.text="秦始皇 · 你"
	idle_line=cue.duplicate(true)
	objective.hide();trail.hide();prompt.hide()
	scene_note.text=cue["note"]
	clear(scene_controls)
	button(scene_controls,"participation_next",cue["next"],Vector2(845,706),Vector2(513,63),next_beat,true)
	text_at(scene_controls,"%02d / %02d" % [sequence_index+1,sequence.size()],Vector2(83,720),Vector2(200,40),19,JADE)
	text_at(scene_controls,"空格继续 · 暂停时，所有人都等你",Vector2(270,720),Vector2(555,40),17,MUTED)
	scene_controls.show()
	actions.hide();toolrow.hide()
	write_direction()
	play_cue(sequence_index==0)

func next_beat() -> void:
	if not directing or paused or not modal.is_empty():return
	sequence_index+=1
	if sequence_index<sequence.size():present_beat();return
	directing=false
	scene_controls.hide()
	write_direction()
	if view["phase"]=="intro":perform(core.finish_intro())
	elif view["phase"]=="reversal":perform(core.finish_reversal())
	elif view["phase"]=="result":report_ready=true;show_report()
	else:show_idle()

func show_idle() -> void:
	actions.show();toolrow.show();scene_controls.hide()
	stage_art.modulate=Color.WHITE
	actor_label.position.y=480
	dialogue_scroll.position.y=528
	if view["phase"]!="audience":
		objective.hide();trail.hide();prompt.show()
		scene_note.text=""
		return
	stage_art.texture=load(core.chapter()["image"])
	objective.show();prompt.hide()
	objective.position=Vector2(82,384)
	trail.hide()
	scene_note.text="留在御前的每句话，都可以再核对。"
	if not idle_line.is_empty():
		actor_label.text=str(data["characters"].get(idle_line["actor"],{}).get("name",idle_line["actor"]))+" · "+str(data["characters"].get(idle_line["actor"],{}).get("office",""))
		dialogue.text=idle_line["text"]
		dialogue.visible_characters=-1

func show_report() -> void:
	actions.hide();toolrow.hide();scene_controls.hide()
	clear(report_card)
	var event: Dictionary=view["history"][-1]
	panel_at(report_card,Vector2(70,334),Vector2(1300,365),Color(0.025,0.05,0.055,0.96))
	text_at(report_card,"这一玺，留下了什么",Vector2(108,363),Vector2(1225,60),33,GOLD)
	text_at(report_card,"军粮  %d → %d 石     ·     本令耗 %d 石" % [int(view["grain"])+int(event["cost"]),view["grain"],event["cost"]],Vector2(110,443),Vector2(1210,48),25,TEXT)
	text_at(report_card,str(event["memory"]),Vector2(110,513),Vector2(1210,99),25)
	if event.has("approach"):
		text_at(report_card,"他记住的问法 · "+str(direction["approaches"][event["approach"]]["caption"]),Vector2(110,610),Vector2(1205,34),19,GOLD)
	text_at(report_card,"令已存案 · 看过前线，再决定下一段路。",Vector2(110,657),Vector2(1205,30),17,JADE)
	button(report_card,"report_map","把这段回声，带回天下沙盘 →" if int(view["chapter"])<6 else "亲自读最后的史评 →",Vector2(70,722),Vector2(1300,60),func():report_card.hide();perform(core.return_to_map()),true)
	report_card.show()
	scene_note.text="前线回书已到 · 这一刻，可以再想一想"
	objective.hide();trail.hide();prompt.hide()
	dialogue_scroll.hide();actor_label.hide()

func current_approach() -> String:
	for memory in view.get("court_memory",[]):
		if int(memory["chapter"])==int(view["chapter"]):return memory["approach"]
	return "public"

func open_confrontation() -> void:
	if not core.can_confront():return
	show_modal("confrontation")
	var reaction:=image_at(modal_panel,shot(direction["chapters"][core.chapter()["id"]]["reaction"]),Vector2(790,95),Vector2(590,604))
	reaction.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	panel_at(modal_panel,Vector2(48,64),Vector2(710,690),Color(0.025,0.045,0.05,0.98))
	text_at(modal_panel,"凭据在手。\n接下来，怎么让他开口？",Vector2(83,98),Vector2(650,117),34,GOLD)
	text_at(modal_panel,"事实已经查明。\n他也会记得，你如何问这一句。",Vector2(85,237),Vector2(640,83),22)
	var i:=0
	for approach in ["public","private","firm"]:
		var key: String=approach
		var entry: Dictionary=direction["approaches"][key]
		button(modal_panel,"approach:"+key,entry["title"]+"\n"+entry["caption"],Vector2(84,347+i*106),Vector2(638,93),func():close_modal();perform(core.confront(int(view["revision"]),key)),i==0)
		i+=1
	button(modal_panel,"close_modal","先把这句话收回，再看看凭据",Vector2(84,687),Vector2(638,44),close_modal)
	text_at(modal_panel,"他在等你发话",Vector2(831,670),Vector2(505,47),24,JADE)

func open_proof(id: String) -> void:
	super.open_proof(id)
	if core.chapter()["id"]!="west":return
	var proof: Dictionary=core.chapter()["evidence"][id]
	clear(modal_panel)
	image_at(modal_panel,shot("proof_receipt"),Vector2.ZERO,BASE).modulate=Color(0.48,0.48,0.48)
	panel_at(modal_panel,Vector2(94,160),Vector2(1250,458),Color("#d4bf99"))
	text_at(modal_panel,proof["title"],Vector2(132,190),Vector2(1150,56),36,Color("#382d1e"))
	text_at(modal_panel,proof["source"],Vector2(135,265),Vector2(1150,46),18,Color("#604d34"))
	text_at(modal_panel,proof["text"],Vector2(135,338),Vector2(1150,210),30,Color("#382d1e"))
	if id=="receipt":text_at(modal_panel,"发出 300 石    /    实收 132 石    /    前营最低需 210 石",Vector2(132,553),Vector2(1160,46),26,Color("#842e1d"))
	button(modal_panel,"accept_proof","看清了，摆到御前让他回应 →" if id not in view["known"] else "原件仍在，回到御前",Vector2(94,671),Vector2(1250,66),func():close_modal();perform(core.inspect(id,int(view["revision"]))),true)
	button(modal_panel,"close_modal","先收起",Vector2(1135,69),Vector2(210,49),close_modal)

func open_words() -> void:
	var retained: String=free_words.text if modal=="words" and is_instance_valid(free_words) else ""
	var retained_caret: int=free_words.caret_column if modal=="words" and is_instance_valid(free_words) else 0
	var actors: Array=core.chapter()["actors"].duplicate()
	if not view["companion"].is_empty() and view["companion"] not in actors:actors.append(view["companion"])
	if addressed_actor not in actors:addressed_actor=core.chapter()["actor"]
	show_modal("words")
	panel_at(modal_panel,Vector2(60,340),Vector2(1320,443))
	text_at(modal_panel,"朕要听你亲口说",Vector2(90,370),Vector2(1230,54),31,GOLD)
	for i in range(actors.size()):
		var actor_id: String=actors[i]
		var name: String=data["characters"][actor_id]["name"]
		button(modal_panel,"address:"+actor_id,"问 "+name,Vector2(90+i*318,446),Vector2(298,59),func():addressed_actor=actor_id;open_words(),actor_id==addressed_actor)
	free_words=LineEdit.new()
	free_words.position=Vector2(90,548)
	free_words.size=Vector2(1042,66)
	free_words.max_length=400
	free_words.placeholder_text="向"+str(data["characters"][addressed_actor]["name"])+"问你真正想问的那句话……"
	free_words.text=retained
	free_words.add_theme_font_size_override("font_size",24)
	modal_panel.add_child(free_words)
	free_words.caret_column=mini(retained_caret,retained.length())
	free_words.text_submitted.connect(func(_words: String):submit_words())
	button(modal_panel,"submit_words","朕问",Vector2(1150,548),Vector2(190,66),submit_words,true)
	button(modal_panel,"close_modal","先收回这句话",Vector2(90,696),Vector2(1250,50),close_modal)
	free_words.grab_focus()

func conversation_context() -> Dictionary:
	var context:=core.dialogue_context()
	if addressed_actor in core.chapter()["actors"] or addressed_actor==view["companion"]:context["actor"]=addressed_actor
	return context

func conversation_fallback() -> String:
	if conversation_context()["actor"]==view["dialogue"][-1]["actor"]:return super.conversation_fallback()
	return "此刻还没有足够凭据作新的保证。请先核对眼前的奏报。"

func objective_text() -> String:
	if view["phase"]=="result":return "令已颁下 · 亲自听完它抵达现场的回声"
	if core.chapter()["id"]=="west":
		if view["reversal"]:return "眼前的事 · 今日路报与高地商道，哪一条能让粮真正到达？"
		if "receipt" in view["known"]:return "眼前的事 · 粮只到一百三十二石，赵明的“九成”从何而来？"
		return "眼前的事 · 前营还在等粮，先问清捷报凭什么成立。"
	return "眼前的事 · "+str(core.chapter()["goal"] if core.chapter().has("goal") else core.chapter()["region"]+"的军令，仍等你亲自查明。")

func memory_text() -> String:
	if view.get("court_memory",[]).is_empty():return ""
	var memory: Dictionary=view["court_memory"][-1]
	return "他记住了 · "+str(direction["approaches"][memory["approach"]]["memory"])

func render_map() -> void:
	super.render_map()
	if not view["history"].is_empty():
		var event: Dictionary=view["history"][-1]
		map_caption.text="回书已入案 · "+str(event["choice"])+"    国库 %d 石" % int(view["grain"])
	if is_instance_valid(report_card):report_card.hide()

func on_reply(id: int,reply: String,source: String) -> void:
	model_reply_voice=source=="model"
	initiated="free_reply"
	super.on_reply(id,reply,source)
	initiated=""

func show_title() -> void:
	directing=false
	sequence_key=""
	if is_instance_valid(scene_controls):scene_controls.hide()
	if is_instance_valid(report_card):report_card.hide()
	super.show_title()

func render_ending() -> void:
	if is_instance_valid(report_card):report_card.hide()
	super.render_ending()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE and directing and modal.is_empty():
		next_beat();get_viewport().set_input_as_handled();return
	super._input(event)

func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(scene_controls):return
	if directing and stage_group.visible:
		if not paused and modal.is_empty():sequence_age+=delta
		stage_art.texture=load(resolve_art(cue_art))
		stage_art.modulate=Color.WHITE*minf(1.0,0.68+sequence_age*1.8)
		portrait.hide()
		dialogue_scroll.show();actor_label.show()
		dialogue.visible_characters=-1 if preference_panel.reduced_motion else int(sequence_age*48)+1
		var zoom:=1.0 if preference_panel.reduced_motion else 1.012+minf(sequence_age*0.0018,0.024)
		stage_art.scale=Vector2.ONE*zoom
		stage_art.position=-(BASE*(zoom-1))*Vector2(0.5,0.28)
		actions.hide();toolrow.hide()
	elif report_ready and stage_group.visible:
		dialogue_scroll.hide();actor_label.hide()
	if is_instance_valid(cues):
		var freeze: bool=muted or paused or not modal.is_empty()
		if cues.stream_paused!=freeze:cues.stream_paused=freeze

func play_cue(impact: bool) -> void:
	if not is_instance_valid(cues) or muted:return
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=22050
	var raw:=PackedByteArray()
	var length:=0.16 if impact else 0.07
	for i in range(int(22050*length)):
		var t:=float(i)/22050
		var wave: float=(sin(t*TAU*(135 if impact else 420))+sin(t*TAU*73)*0.3)*exp(-t*45)*0.2
		var sample:=int(wave*32767)
		raw.append(sample&255);raw.append((sample>>8)&255)
	stream.data=raw;cues.stream=stream;cues.play()

func read_record(path: String,key: String) -> Dictionary:
	var raw:=FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	if OS.has_feature("web"):
		var value: Variant=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem(%s)||''}catch(e){return ''}})()" % JSON.stringify(key),true)
		if value is String and not value.is_empty():raw=value
	var parsed: Variant=JSON.parse_string(raw) if not raw.is_empty() else null
	return parsed if parsed is Dictionary else {}

func write_record(path: String,key: String,value: Dictionary) -> void:
	var raw:=JSON.stringify(value)
	if OS.has_feature("web"):JavaScriptBridge.eval("try{localStorage.setItem(%s,%s)}catch(e){}" % [JSON.stringify(key),JSON.stringify(raw)],true)
	var file:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file:file.store_string(raw);file.close();DirAccess.rename_absolute(path+".tmp",path)

func read_save() -> void:
	saved=read_record(PROGRESS,PROGRESS_KEY)

func save_game() -> void:
	saved=core.export_save()
	write_record(PROGRESS,PROGRESS_KEY,saved)

func write_direction() -> void:
	scene_record={"key":sequence_key,"kind":event_kind,"id":event_id,"index":sequence_index}
	write_record(DIRECTION_SAVE,DIRECTION_KEY,scene_record)

func trace() -> void:
	super.trace()
	if not OS.has_feature("web"):return
	JavaScriptBridge.eval("window.qinParticipation=%s" % JSON.stringify({"directing":directing,"kind":event_kind,"index":sequence_index,"count":sequence.size(),"report_ready":report_ready,"art":cue_art,"objective":objective.text if is_instance_valid(objective) else "","memory":memory_text() if not view.is_empty() else ""}),true)
