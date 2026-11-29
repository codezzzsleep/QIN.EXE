class_name SevenCampaignCore
extends RefCounted
## The seven-chapter outline is authoritative; presentation and model replies cannot settle.
signal campaign_changed(snapshot: Dictionary)
const SCHEMA := 7
const OUTLINE := "52fbe01613758186f00c66745b8260dce47410c2"
var data: Dictionary = {}
var state: Dictionary = {}

func start(definition: Dictionary) -> void:
	data=definition.duplicate(true)
	state={"schema":SCHEMA,"outline":OUTLINE,"revision":0,"run":str(Time.get_unix_time_from_system()).sha256_text().left(12),"phase":"map","chapter":0,"completed":[],"grain":2400,"support":64,"support_curve":[64],"terminal":0,"iron":0,"known":[],"offered":[],"asked":[],"scans":{},"anomalies":[],"reversal":false,"companion":"","companion_used":false,"roster":[],"recruits":{},"hidden":{},"flags":{},"history":[],"executed":{},"operation_seq":0,"draft":{},"dialogue":[],"interlude":"","recruit":"","recruit_round":0,"recruit_score":0,"ending":{},"court_memory":[]}
	_emit()

func _emit() -> void:
	state["revision"]+=1
	campaign_changed.emit(snapshot())

func snapshot() -> Dictionary:
	var view:=state.duplicate(true)
	if view.is_empty():return view
	view["atmosphere"]="steady" if int(state["support"])>=60 else "strained" if int(state["support"])>30 else "unrest"
	if state["phase"]!="ending":
		view.erase("support")
		view.erase("support_curve")
		for event in view["history"]:
			for key in ["before","after","support","truth"]:event.erase(key)
	return view

func chapter() -> Dictionary:
	return data["chapters"][int(state["chapter"])].duplicate(true)

func valid_revision(revision: int) -> bool:
	return revision<0 or revision==int(state["revision"])

func fail(message: String) -> Dictionary:
	return {"ok":false,"error":message}

func mandatory_crisis() -> bool:
	return state["hidden"].get("daze","")=="available"

func select_companion(id: String,revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="map":return fail("先回到沙盘，再选择随行名臣。")
	if not id.is_empty() and id not in state["roster"]:return fail("这位名臣尚未入幕。")
	state["companion"]=id
	_emit()
	return {"ok":true}

func enter_chapter(index: int,companion: String="",revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="map":return fail("先回到沙盘，按眼前的局势行动。")
	if mandatory_crisis():return fail("大泽乡急报未决。先回应这场危机，再出征。")
	if index!=state["completed"].size() or index>=7:return fail("先完成眼前这一关，才能把玄旗插向下一板块。")
	if not companion.is_empty() and (index==0 or companion not in state["roster"]):return fail("这位名臣尚未入幕，不能随行。")
	state["chapter"]=index
	state["phase"]="intro"
	state["companion"]=companion
	state["companion_used"]=false
	state["known"]=chapter().get("known",[]).duplicate()
	state["offered"]=[]
	state["asked"]=[]
	state["draft"]={}
	state["reversal"]=false
	state["dialogue"]=[chapter()["opening"].duplicate(true)]
	_emit()
	return {"ok":true}

func finish_intro(revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="intro":return fail("眼前不是开场。")
	state["phase"]="audience"
	_emit()
	return {"ok":true}

func ask(id: String,revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="audience":return fail("先听清眼前的奏对。")
	for question in chapter()["questions"]:
		if question["id"]!=id:continue
		for required in question.get("requires",[]):
			if required not in state["known"]:return fail("先核对前一份凭据，再追问这件事。")
		if question.get("after_reversal",false) and not state["reversal"]:return fail("先把凭据摆到他面前，让他回应。")
		if id not in state["asked"]:state["asked"].append(id)
		for proof in question.get("reveals",[]):
			if proof not in state["offered"]:state["offered"].append(proof)
		state["dialogue"]=[{"actor":"emperor","text":question["label"]},{"actor":question["actor"],"text":question["text"]}]
		_invalidate_draft()
		_emit()
		return {"ok":true,"offered":question.get("reveals",[])}
	return fail("当前没有这条可核对的追问。")

func inspect(id: String,revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="audience":return fail("回到奏对后再查看凭据。")
	if id not in state["offered"] and id not in state["known"]:return fail("尚未取得这份凭据，不能凭空举证。")
	var proof: Dictionary=chapter()["evidence"].get(id,{})
	if proof.is_empty():return fail("这份凭据不属于当前战区。")
	if id not in state["known"]:
		state["known"].append(id)
		var anomaly_id: String=str(chapter()["id"])+":"+id
		if proof.get("anomaly",false) and anomaly_id not in state["anomalies"]:state["anomalies"].append(anomaly_id)
		_invalidate_draft()
		_emit()
	return {"ok":true,"proof":proof.duplicate(true)}

func scan(revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="audience":return fail("此刻不能使用视界。")
	var id: String=chapter()["id"]
	if state["scans"].has(id):return fail("本关视界已使用。仍可继续询问和举证。")
	state["scans"][id]=true
	var scan_data: Dictionary=chapter()["scan"]
	for proof in scan_data.get("reveals",[]):
		if proof not in state["offered"]:state["offered"].append(proof)
	state["dialogue"]=[{"actor":"terminal","text":scan_data["text"]}]
	_invalidate_draft()
	_emit()
	return {"ok":true,"offered":scan_data.get("reveals",[])}

func can_confront() -> bool:
	if state["phase"]!="audience" or state["reversal"]:return false
	for proof in chapter()["reversal_requires"]:
		if proof not in state["known"]:return false
	return true

func confront(revision: int=-1,approach: String="public") -> Dictionary:
	if not valid_revision(revision) or not can_confront():return fail("先实际查明足够凭据，再举证对质。")
	if approach not in ["public","private","firm"]:return fail("先决定如何让他回应眼前的凭据。")
	state.get_or_add("court_memory",[]).append({"chapter":int(state["chapter"]),"actor":chapter()["reversal"]["actor"],"approach":approach,"evidence":state["known"].duplicate()})
	state["phase"]="reversal"
	state["reversal"]=true
	state["dialogue"]=[chapter()["reversal"].duplicate(true)]
	for proof in chapter().get("reversal_offers",[]):
		if proof not in state["offered"]:state["offered"].append(proof)
	_invalidate_draft()
	_emit()
	return {"ok":true}

func finish_reversal() -> Dictionary:
	if state["phase"]!="reversal":return fail("当前没有待接续的反转。")
	state["phase"]="audience"
	_emit()
	return {"ok":true}

func consult_companion(revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="audience" or state["companion"].is_empty():return fail("本次没有随行名臣。")
	if state["companion_used"]:return fail("名臣的建议已呈上，可在案卷中重看。")
	var aid: Dictionary=chapter().get("adviser_help",{}).get(state["companion"],{})
	if aid.is_empty():aid={"text":data["advisers"][state["companion"]]["general"],"reveals":[]}
	state["companion_used"]=true
	state["dialogue"]=[{"actor":state["companion"],"text":aid["text"]}]
	for proof in aid.get("reveals",[]):
		if proof not in state["offered"]:state["offered"].append(proof)
	_invalidate_draft()
	_emit()
	return {"ok":true,"offered":aid.get("reveals",[])}

func golden_unlocked() -> bool:
	if int(state["chapter"])==6:
		return state["flags"].get("truth_key",false) and "zhugeliang" in state["roster"] and state["roster"].size()>=3 and "permissions" in state["known"] and "council" in state["known"]
	if int(state["chapter"])==5:
		return state["flags"].get("ocean_chart",false)
	var all_proofs:=true
	for proof in chapter()["gold_requires"]:
		if proof not in state["known"]:all_proofs=false
	var aid_ready: bool=state["companion_used"] and state["companion"] in chapter().get("gold_advisers",[])
	if int(state["chapter"])==1 and state["companion_used"] and state["companion"]=="huoqubing":aid_ready=true
	return all_proofs or aid_ready

func choice(id: String) -> Dictionary:
	for decree in chapter()["decrees"]:
		if decree["id"]==id:
			var value: Dictionary=decree.duplicate(true)
			if id=="gold" and state["companion"]=="huoqubing" and state["companion_used"] and chapter().has("cavalry_variant"):
				value.merge(chapter()["cavalry_variant"],true)
			return value
	return {}

func assess(id: String) -> Dictionary:
	var decree:=choice(id)
	if decree.is_empty():return fail("请选择本关已有的一道诏令。")
	var errors: Array[String]=[]
	if id=="gold" and not golden_unlocked():errors.append("金色破局尚未查明。继续取证，或请合适的随行名臣协助。")
	if int(decree["cost"])>int(state["grain"]):errors.append("国库不足以支付此令，先比较其他方案。")
	if decree.get("permanent",false) and int(state["terminal"])<2:errors.append("终端尚未取得两层地方权限，永久统合条件未成。")
	return {"ok":errors.is_empty(),"errors":errors,"cost":decree["cost"],"remaining":int(state["grain"])-int(decree["cost"])}

func propose(id: String,revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="audience":return fail("先回到本关奏对，再检视军令。")
	var assessment:=assess(id)
	if not assessment["ok"]:return fail("\n".join(assessment["errors"]))
	state["operation_seq"]+=1
	state["draft"]={"id":"%s:%s:%d" % [state["run"],chapter()["id"],state["operation_seq"]],"choice":id,"revision":int(state["revision"])+1}
	_emit()
	return {"ok":true,"draft":state["draft"].duplicate(true)}

func confirm(id: String,revision: int) -> Dictionary:
	if state["executed"].has(id):return {"ok":true,"replayed":true}
	var draft: Dictionary=state["draft"]
	if state["phase"]!="audience" or draft.is_empty() or draft.get("id","")!=id:return fail("先检视当前草案。")
	if not valid_revision(revision) or int(draft["revision"])!=revision:return fail("新的证词已到，请重新检视后盖玺。")
	var assessment:=assess(draft["choice"])
	if not assessment["ok"]:return fail("\n".join(assessment["errors"]))
	var decree:=choice(draft["choice"])
	var event:=_settle("main",chapter()["id"],decree,id)
	if state["companion"]=="huoqubing" and state["companion_used"] and draft["choice"]=="gold" and chapter().has("cavalry_variant"):event["tactic"]="lightning"
	event["chapter"]=int(state["chapter"])
	event["title"]=chapter()["title"]
	event["companion"]=state["companion"]
	event["companion_used"]=state["companion_used"]
	event["evidence"]=state["known"].duplicate()
	for memory in state.get("court_memory",[]):
		if int(memory["chapter"])==int(state["chapter"]):event["approach"]=memory["approach"]
	state["history"].append(event)
	state["completed"].append(chapter()["id"])
	state["phase"]="result"
	_emit()
	return {"ok":true,"replayed":false}

func _settle(kind: String,scene_id: String,decree: Dictionary,id: String) -> Dictionary:
	var before: int=state["support"]
	state["grain"]-=int(decree["cost"])
	state["support"]=clampi(before+int(decree.get("support",0)),0,100)
	state["support_curve"].append(state["support"])
	state["terminal"]+=int(decree.get("terminal",0))
	state["iron"]+=int(decree.get("iron",0))
	for flag in decree.get("flags",{}):state["flags"][flag]=decree["flags"][flag]
	state["executed"][id]=true
	return {"kind":kind,"scene":scene_id,"choice":decree["label"],"choice_id":decree["id"],"cost":decree["cost"],"support":decree.get("support",0),"terminal":decree.get("terminal",0),"iron":decree.get("iron",0),"before":before,"after":state["support"],"result":decree["result"],"memory":decree["memory"],"operation":id}

func return_to_map() -> Dictionary:
	if state["phase"]!="result":return fail("先看过这道命令造成的结果。")
	if int(state["chapter"])==6:
		_finish_ending()
	else:
		state["phase"]="map"
		_unlock_interludes()
	_emit()
	return {"ok":true}

func _unlock_interludes() -> void:
	var count: int=state["completed"].size()
	if count>=4 and state["flags"].get("ships_preserved",false) and not state["hidden"].has("penglai"):state["hidden"]["penglai"]="available"
	if count>=4 and count<=6 and (int(state["iron"])>=2 or int(state["support"])<40) and not state["hidden"].has("daze"):state["hidden"]["daze"]="available"
	if count>=6 and state["anomalies"].size()>=3 and not state["hidden"].has("antarctica"):state["hidden"]["antarctica"]="available"

func available_recruits() -> Array[String]:
	var result: Array[String]=[]
	for adviser in data["advisers"]:
		if int(data["advisers"][adviser]["after"])<=state["completed"].size() and adviser not in state["roster"] and adviser!="tanghe":result.append(adviser)
	return result

func enter_recruit(id: String) -> Dictionary:
	if state["phase"]!="map" or mandatory_crisis() or id not in available_recruits():return fail("此处招贤尚未开启，或急报需要先处置。")
	state["phase"]="recruit"
	state["recruit"]=id
	state["recruit_round"]=0
	state["recruit_score"]=0
	state["dialogue"]=[{"actor":id,"text":data["advisers"][id]["opening"]}]
	_emit()
	return {"ok":true}

func recruit_answer(index: int,revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="recruit":return fail("按眼前这轮君臣问答作答。")
	var adviser: Dictionary=data["advisers"][state["recruit"]]
	var round_data: Dictionary=adviser["rounds"][int(state["recruit_round"])]
	if index<0 or index>=round_data["choices"].size():return fail("请选择眼前的一句回应。")
	var answer: Dictionary=round_data["choices"][index]
	if answer.get("aligned",false):state["recruit_score"]+=1
	state["dialogue"]=[{"actor":state["recruit"],"text":answer["reply"]}]
	state["recruit_round"]+=1
	if int(state["recruit_round"])>=adviser["rounds"].size():
		var recruited: bool=int(state["recruit_score"])==adviser["rounds"].size()
		state["recruits"][state["recruit"]]="joined" if recruited else "awaiting"
		if recruited and state["recruit"] not in state["roster"]:state["roster"].append(state["recruit"])
		state["phase"]="recruit_result"
	_emit()
	return {"ok":true}

func leave_recruit() -> Dictionary:
	if state["phase"] not in ["recruit","recruit_result"]:return fail("此刻不在招贤问答。")
	state["phase"]="map"
	_emit()
	return {"ok":true}

func enter_interlude(id: String) -> Dictionary:
	if state["phase"]!="map" or state["hidden"].get(id,"")!="available":return fail("这段暗流尚未显现，或已处置。")
	if mandatory_crisis() and id!="daze":return fail("先回应大泽乡急报。")
	state["phase"]="interlude"
	state["interlude"]=id
	state["dialogue"]=[data["interludes"][id]["opening"].duplicate(true)]
	_emit()
	return {"ok":true}

func resolve_interlude(index: int,revision: int=-1) -> Dictionary:
	if not valid_revision(revision) or state["phase"]!="interlude":return fail("按当前插曲的局势作答。")
	var id: String=state["interlude"]
	var options: Array=data["interludes"][id]["choices"]
	if index<0 or index>=options.size():return fail("请选择眼前可做的事。")
	var option: Dictionary=options[index]
	if int(option["cost"])>int(state["grain"]):return fail("国库不足，比较其他处置。")
	var operation: String="%s:hidden:%s" % [state["run"],id]
	if state["executed"].has(operation):return fail("这段插曲已经结算。")
	state["history"].append(_settle("hidden",id,option,operation))
	state["hidden"][id]="resolved"
	for adviser in option.get("recruits",[]):
		if adviser not in state["roster"]:state["roster"].append(adviser)
	state["phase"]="interlude_result"
	if option.get("collapse",false):_finish_ending("uprising")
	_emit()
	return {"ok":true}

func leave_interlude() -> Dictionary:
	if state["phase"]!="interlude_result":return fail("先做出处置并看清后果。")
	state["phase"]="map"
	_emit()
	return {"ok":true}

func _finish_ending(forced: String="") -> void:
	var code:=forced
	if code.is_empty():
		var final: Dictionary=state["history"][-1]
		if int(state["support"])<=15:code="uprising"
		elif final["choice_id"]=="gold" and golden_unlocked():code="watcher"
		elif final["choice_id"]=="delegate":code="machine"
		elif final["choice_id"]=="iron" or int(state["support"])<60:code="tyrant"
		else:code="guardian"
	state["ending"]=data["endings"][code].duplicate(true)
	state["ending"]["code"]=code
	state["ending"]["curve"]=state["support_curve"].duplicate()
	state["phase"]="ending"

func dialogue_context() -> Dictionary:
	var actor: String=state["dialogue"][-1]["actor"] if not state["dialogue"].is_empty() else chapter()["actor"]
	var facts: Array=[]
	for id in state["known"]:facts.append(id)
	var encounters: Array=[]
	for memory in state.get("court_memory",[]):
		encounters.append({"chapter":data["chapters"][int(memory["chapter"])]["id"],"actor":memory["actor"],"approach":memory["approach"]})
	return {"campaign":"seven","chapter":chapter()["id"],"actor":actor,"evidence":facts,"asked":state["asked"].duplicate(),"reversal":state["reversal"],"companion":state["companion"],"revision":state["revision"],"encounters":encounters}

func record_reply(text: String,reply: String,actor: String,revision: int) -> bool:
	if state["phase"]!="audience" or not valid_revision(revision) or reply.strip_edges().is_empty() or reply.length()>600 or text.length()>400:return false
	if actor not in chapter()["actors"] and actor!=state["companion"]:return false
	state["dialogue"]=[{"actor":"emperor","text":text},{"actor":actor,"text":reply}]
	_invalidate_draft()
	_emit()
	return true

func _invalidate_draft() -> void:
	state["draft"]={}

func export_save() -> Dictionary:
	return state.duplicate(true)

func restore(definition: Dictionary,saved: Dictionary) -> bool:
	if saved.get("schema",0)!=SCHEMA or saved.get("outline","")!=OUTLINE:return false
	for key in ["revision","run","phase","chapter","completed","grain","support","support_curve","terminal","iron","known","offered","asked","scans","anomalies","reversal","companion","companion_used","roster","recruits","hidden","flags","history","executed","operation_seq","draft","dialogue","interlude","recruit","recruit_round","recruit_score","ending"]:
		if not saved.has(key):return false
	if saved["phase"] not in ["map","intro","audience","reversal","result","recruit","recruit_result","interlude","interlude_result","ending"]:return false
	if not saved["completed"] is Array or not saved["history"] is Array or not saved["executed"] is Dictionary:return false
	for key in ["known","offered","asked","anomalies","roster","support_curve","dialogue"]:
		if not saved[key] is Array:return false
	for key in ["scans","recruits","hidden","flags","draft","ending"]:
		if not saved[key] is Dictionary:return false
	if int(saved["chapter"])<0 or int(saved["chapter"])>=7 or saved["completed"].size()>7 or int(saved["grain"])<0 or int(saved["support"])<0 or int(saved["support"])>100:return false
	for i in range(saved["completed"].size()):
		if saved["completed"][i]!=definition["chapters"][i]["id"]:return false
	var main_count:=0
	var cost:=0
	var support:=64
	var terminal:=0
	var iron:=0
	var flags: Dictionary={}
	var seen: Dictionary={}
	for event in saved["history"]:
		if not event is Dictionary or not event.has("operation") or seen.has(event["operation"]) or not saved["executed"].has(event["operation"]):return false
		seen[event["operation"]]=true
		var expected: Dictionary={}
		if event.get("kind","")=="main":
			if main_count>=7 or event.get("scene","")!=definition["chapters"][main_count]["id"]:return false
			for option in definition["chapters"][main_count]["decrees"]:
				if option["id"]==event.get("choice_id",""):expected=option.duplicate(true)
			if event.get("tactic","")=="lightning":
				if event.get("companion","")!="huoqubing" or not definition["chapters"][main_count].has("cavalry_variant"):return false
				expected.merge(definition["chapters"][main_count]["cavalry_variant"],true)
			main_count+=1
		elif event.get("kind","")=="hidden" and definition["interludes"].has(event.get("scene","")):
			for option in definition["interludes"][event["scene"]]["choices"]:
				if option["id"]==event.get("choice_id",""):expected=option
		if expected.is_empty():return false
		for key in ["cost","support","terminal","iron"]:
			if int(event.get(key,0))!=int(expected.get(key,0)):return false
		cost+=int(event.get("cost",0))
		support=clampi(support+int(event.get("support",0)),0,100)
		terminal+=int(expected.get("terminal",0))
		iron+=int(expected.get("iron",0))
		for key in expected.get("flags",{}):flags[key]=expected["flags"][key]
	if main_count!=saved["completed"].size() or seen.size()!=saved["executed"].size() or int(saved["grain"])!=2400-cost or int(saved["support"])!=support:return false
	if int(saved["terminal"])!=terminal or int(saved["iron"])!=iron or saved["flags"]!=flags:return false
	if saved["support_curve"].size()!=saved["history"].size()+1:return false
	for id in saved["known"]:
		if not definition["chapters"][int(saved["chapter"])]["evidence"].has(id):return false
	for id in saved["roster"]:
		if not definition["advisers"].has(id):return false
	if saved["phase"]=="ending" and saved["ending"].get("code","") not in definition["endings"]:return false
	if not saved.get("court_memory",[]) is Array:return false
	for memory in saved.get("court_memory",[]):
		if not memory is Dictionary or int(memory.get("chapter",-1))<0 or int(memory.get("chapter",7))>int(saved["chapter"]) or memory.get("approach","") not in ["public","private","firm"]:return false
		if memory.get("actor","")!=definition["chapters"][int(memory["chapter"])]["reversal"]["actor"]:return false
	data=definition.duplicate(true)
	state=saved.duplicate(true)
	state.get_or_add("court_memory",[])
	campaign_changed.emit(snapshot())
	return true
