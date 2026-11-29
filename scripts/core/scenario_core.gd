class_name ScenarioCore
extends GameCore
## Authored scene facts and effects are authoritative; dialogue never executes.
signal scenario_changed(snapshot: Dictionary)
var script_data: Dictionary = {}
var state: Dictionary = {}

func start(data: Dictionary) -> void:
	script_data = data.duplicate(true)
	state = {"schema":2,"revision":0,"phase":"audience","scene_index":0,"grain":1400,"support":64,"control":0,"dependence":0,"promise":"none","scan_used":{},"known":[],"asked":{},"npc_knowledge":{},"dialogue":[],"draft":{},"operation_seq":0,"executed":{},"history":[],"support_history":[64],"ending":{},"last_action":""}
	_enter_scene()
	_emit()

func current_scene() -> Dictionary:
	return script_data["scenes"][int(state["scene_index"])].duplicate(true)

func _enter_scene() -> void:
	var scene := current_scene()
	state["known"] = scene["known"].duplicate()
	state["asked"] = {}
	state["dialogue"] = [{"speaker":script_data["actors"][scene["actor"]]["name"],"text":scene["opening"]}]
	state["draft"] = {}
	state["last_action"] = ""
	state["npc_knowledge"][scene["actor"]] = scene["known"].duplicate()

func _emit() -> void:
	state["revision"] += 1
	scenario_changed.emit(snapshot())

func snapshot() -> Dictionary:
	# Exact support, effect tables and unrevealed truths do not reach stage/model.
	if state.is_empty():
		return {}
	var copy := state.duplicate(true)
	copy.erase("support")
	copy.erase("support_history")
	copy.erase("npc_knowledge")
	copy["atmosphere"] = "steady" if int(state["support"]) >= 60 else "strained" if int(state["support"]) > 25 else "unrest"
	if state["phase"] != "ending":
		var visible: Array = []
		for entry in state["history"]:
			visible.append({"scene":entry["scene"],"title":entry["title"],"choice":entry["choice"],"result":entry["result"],"memory":entry["memory"],"cost":entry["cost"]})
		copy["history"] = visible
	return copy

func ask(question_id: String) -> Dictionary:
	if state["phase"] != "audience":
		return {"ok":false,"error":"诏令已经发出，请先看实战结果。"}
	var scene := current_scene()
	for question in scene["questions"]:
		if question["id"] == question_id:
			state["asked"][question_id] = true
			for id in question["reveals"]:
				if id not in state["known"]:
					state["known"].append(id)
				if id not in state["npc_knowledge"][scene["actor"]]:
					state["npc_knowledge"][scene["actor"]].append(id)
			state["dialogue"] = [{"speaker":"朕","text":question["label"]},{"speaker":script_data["actors"][scene["actor"]]["name"],"text":question["answer"]}]
			state["last_action"] = "question:"+question_id
			_emit()
			return {"ok":true,"reply":question["answer"]}
	return {"ok":false,"error":"这件事尚无可信凭据，可以先核对眼前的奏报。"}

func scan() -> Dictionary:
	var scene := current_scene()
	if state["phase"] != "audience" or state["scan_used"].has(scene["id"]):
		return {"ok":false,"error":"本幕视界已使用。仍可继续追问和查证。"}
	state["scan_used"][scene["id"]] = true
	state["dialogue"] = [{"speaker":"2076 · 视界","text":scene["scan"]}]
	state["last_action"] = "scan"
	_emit()
	return {"ok":true,"reply":scene["scan"],"verdict":scene["scan_verdict"]}

func present(evidence_id: String) -> Dictionary:
	if state["phase"] != "audience" or evidence_id not in state["known"]:
		return {"ok":false,"error":"只能出示已经取得的证据。"}
	var scene := current_scene()
	var ev: Dictionary = scene["evidence"][evidence_id]
	state["dialogue"] = [{"speaker":"朕","text":"将『%s』与奏报并列。请据实回答。" % ev["title"]},{"speaker":script_data["actors"][scene["actor"]]["name"],"text":str(ev["text"])+" 这份凭据应留在诏令旁，不能只取对自己有利的一句。"}]
	state["last_action"] = "evidence:"+evidence_id
	_emit()
	return {"ok":true}

func choice(choice_id: String) -> Dictionary:
	for option in current_scene()["choices"]:
		if option["id"] == choice_id:
			return option.duplicate(true)
	return {}

func assess(choice_id: String) -> Dictionary:
	var option := choice(choice_id)
	var errors: Array[String] = []
	if option.is_empty():
		return {"ok":false,"errors":["请选一项本幕可执行的诏令。"],"cost":0}
	for id in option["requires"]:
		if id not in state["known"]:
			errors.append("尚缺凭据："+str(current_scene()["evidence"][id]["title"]))
	if int(option["cost"]) > int(state["grain"]):
		errors.append("国库不足，无法支付这道诏令。")
	if int(option.get("min_dependence",0)) > int(state["dependence"]):
		errors.append("终端尚未取得两次地方执行权限，永久统合不能成立。")
	return {"ok":errors.is_empty(),"errors":errors,"cost":int(option["cost"]),"remaining":int(state["grain"])-int(option["cost"]),"promise":option.get("promise",false),"breaks_promise":option.get("break_promise",false) and state["promise"] == "pending"}

func propose(choice_id: String) -> Dictionary:
	if state["phase"] != "audience":
		return {"ok":false,"error":"本幕诏令已经执行。"}
	var evaluation := assess(choice_id)
	if not evaluation["ok"]:
		return {"ok":false,"error":"\n".join(evaluation["errors"])}
	state["operation_seq"] += 1
	state["draft"] = {"id":"scene-%s-%d" % [current_scene()["id"],int(state["operation_seq"])],"choice":choice_id,"revision":int(state["revision"])+1}
	_emit()
	return {"ok":true,"draft":state["draft"].duplicate(true)}

func confirm(operation_id: String, revision: int) -> Dictionary:
	if state["executed"].has(operation_id):
		return {"ok":true,"replayed":true}
	var draft: Dictionary = state["draft"]
	if state["phase"] != "audience" or draft.is_empty() or draft["id"] != operation_id:
		return {"ok":false,"error":"请先展诏并检视本幕草案。"}
	if int(state["revision"]) != revision or int(draft["revision"]) != revision:
		return {"ok":false,"error":"已有新证词，请重新检视草案后盖玺。"}
	var evaluation := assess(str(draft["choice"]))
	if not evaluation["ok"]:
		return {"ok":false,"error":"\n".join(evaluation["errors"])}
	var scene := current_scene()
	var option := choice(str(draft["choice"]))
	var before: int = state["support"]
	state["grain"] -= int(option["cost"])
	state["support"] = clampi(before+int(option["support"]),0,100)
	state["control"] += int(option["control"])
	state["dependence"] += int(option["dependence"])
	if option.get("promise",false):
		state["promise"] = "pending"
	if option.get("keep",false):
		state["promise"] = "kept" if state["promise"] == "pending" else "voluntary"
	if option.get("break_promise",false) and state["promise"] == "pending":
		state["promise"] = "broken"
	state["history"].append({"scene":scene["id"],"title":scene["title"],"choice":option["label"],"choice_id":option["id"],"cost":option["cost"],"before":before,"after":state["support"],"truth":scene["truth"],"result":option["result"],"memory":option["memory"],"scanned":state["scan_used"].has(scene["id"]),"evidence":state["known"].duplicate(),"transfer":option.get("transfer",false)})
	state["support_history"].append(state["support"])
	state["executed"][operation_id] = true
	state["phase"] = "result"
	_on_decree_executed()
	_emit()
	return {"ok":true,"replayed":false}

func _on_decree_executed() -> void:
	pass

func advance() -> Dictionary:
	if state["phase"] != "result":
		return {"ok":false,"error":"先盖玺，让这一幕产生真实结果。"}
	if int(state["scene_index"]) == script_data["scenes"].size()-1:
		var last: Dictionary = state["history"][-1]
		var code := "guardian"
		if last["transfer"] and int(state["dependence"]) >= 2:
			code = "ascension"
		elif int(state["support"]) <= 25:
			code = "uprising"
		elif int(state["support"]) < 60 or state["promise"] == "broken":
			code = "tyrant"
		state["ending"] = script_data["endings"][code].duplicate(true)
		state["ending"]["code"] = code
		state["ending"]["curve"] = state["support_history"].duplicate()
		state["ending"]["review"] = state["history"].duplicate(true)
		state["phase"] = "ending"
	else:
		state["scene_index"] += 1
		state["phase"] = "audience"
		_enter_scene()
	_emit()
	return {"ok":true}

func local_reply(text: String) -> Dictionary:
	var clean := text.strip_edges()
	if state["phase"] != "audience" or clean.is_empty() or clean.length()>400:
		return {"ok":false,"error":"请在本幕奏对中输入四百字以内的质询。"}
	var scene := current_scene()
	for question in scene["questions"]:
		for keyword in question["keywords"]:
			if str(keyword) in clean:
				return ask(str(question["id"]))
	if "扫描" in clean or "测谎" in clean:
		return scan()
	if "下诏" in clean or "拟诏" in clean or "决定" in clean:
		return {"ok":true,"open_edict":true,"reply":"请展诏，核对承办、成本和条件，再由陛下盖玺。"}
	return {"ok":true,"free":true,"reply":"陛下，臣不能替尚未查明的事作保。请追问眼前的奏报、证据与代价；涉及执行，仍须由您展诏盖玺。"}

func record_reply(text: String, reply: String, expected_revision: int) -> bool:
	if state["phase"] != "audience" or int(state["revision"]) != expected_revision or reply.strip_edges().is_empty() or reply.length()>600:
		return false
	state["dialogue"] = [{"speaker":"朕","text":text},{"speaker":script_data["actors"][dialogue_context()["actor"]]["name"],"text":reply}]
	state["last_action"] = "free_reply"
	_emit()
	return true

func dialogue_context() -> Dictionary:
	var scene := current_scene()
	var facts: Array = []
	for id in state["known"]:
		if id in state["npc_knowledge"].get(scene["actor"],[]):
			facts.append(scene["evidence"][id])
	var memories: Array = []
	for event in state["history"]:
		memories.append(event["memory"])
	return {"scene_id":scene["id"],"actor":scene["actor"],"facts":facts,"memories":memories,"revision":state["revision"]}

func export_save() -> Dictionary:
	return state.duplicate(true)

func restore(data: Dictionary, saved: Dictionary) -> bool:
	if int(saved.get("schema",0)) != 2 or saved.get("phase","") not in ["audience","result","ending"]:
		return false
	for key in ["revision","scene_index","grain","support","control","dependence","promise","scan_used","known","asked","npc_knowledge","dialogue","draft","operation_seq","executed","history","support_history","ending","last_action"]:
		if not saved.has(key):
			return false
	if not saved["known"] is Array or not saved["history"] is Array or not saved["scan_used"] is Dictionary or not saved["executed"] is Dictionary:
		return false
	var index := int(saved["scene_index"])
	if index < 0 or index >= data["scenes"].size() or int(saved["grain"]) < 0 or int(saved["support"]) < 0 or int(saved["support"]) > 100:
		return false
	var expected := index+(0 if saved["phase"] == "audience" else 1)
	if saved["history"].size() != expected or saved["support_history"].size() != expected+1 or saved["executed"].size() != expected:
		return false
	if saved["phase"] == "ending" and (index != data["scenes"].size()-1 or saved["ending"].get("code","") not in data["endings"]):
		return false
	for id in saved["known"]:
		if id not in data["scenes"][index]["evidence"]:
			return false
	script_data = data.duplicate(true)
	state = saved.duplicate(true)
	scenario_changed.emit(snapshot())
	return true
