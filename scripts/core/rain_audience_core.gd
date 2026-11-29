class_name RainAudienceCore
extends ScenarioCore
## Authored dramatic actions share the campaign's save/revision/settlement authority.
var drama: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rain_audience.json"))

func _enter_scene() -> void:
	super._enter_scene()
	if int(state["scene_index"]) == 0:
		state["rain_night"] = {"schema":1,"beat":"arrival","treatment":"uncommitted","visited":["arrival"]}
	elif int(state["scene_index"]) == 1 and state.has("rain_night"):
		var treatment: String = state["rain_night"].get("treatment","uncommitted")
		if drama["next_scene_replies"].has(treatment):
			state["dialogue"] = [{"speaker":"蒙毅","text":drama["next_scene_replies"][treatment]}]

func active() -> bool:
	return not state.is_empty() and int(state["scene_index"]) == 0 and state.has("rain_night")

func current_beat() -> Dictionary:
	if not active():
		return {}
	var node: Dictionary = drama["beats"][state["rain_night"]["beat"]].duplicate(true)
	if node.get("reaction",false):
		node["text"] = drama["treatments"][state["rain_night"]["treatment"]]["reaction"]
		node["actions"] = [{"label":"把这一页留在案卷里。","to":"closing"}]
	return node

func act(index: int, expected_revision: int) -> Dictionary:
	if not active() or int(state["revision"]) != expected_revision:
		return {"ok":false,"error":"眼前的奏对已变化，请按当前台词继续。"}
	var node := current_beat()
	var actions: Array = node.get("actions",[])
	if index < 0 or index >= actions.size():
		return {"ok":false,"error":"这不是眼前可做的动作。"}
	if node.get("result",false) != (state["phase"] == "result"):
		return {"ok":false,"error":"先核对当前诏令的状态。"}
	var action: Dictionary = actions[index]
	if action["to"] == "advance":
		return advance()
	var scene := current_scene()
	for id in action.get("reveals",[]):
		if id not in state["known"]:
			state["known"].append(id)
		if id not in state["npc_knowledge"][scene["actor"]]:
			state["npc_knowledge"][scene["actor"]].append(id)
	if action.has("question"):
		state["asked"][action["question"]] = true
	if action.has("treatment"):
		state["rain_night"]["treatment"] = action["treatment"]
	state["rain_night"]["beat"] = action["to"]
	if action["to"] not in state["rain_night"]["visited"]:
		state["rain_night"]["visited"].append(action["to"])
	state["last_action"] = "rain:"+str(action["to"])
	_emit()
	return {"ok":true}

func local_reply(text: String) -> Dictionary:
	if not active():
		return super.local_reply(text)
	var clean := text.strip_edges()
	if state["phase"] != "audience" or clean.is_empty() or clean.length() > 400:
		return {"ok":false,"error":"请在奏对中写下四百字以内的话。"}
	var node := current_beat()
	var actions: Array = node.get("actions",[])
	for i in range(actions.size()):
		for word in actions[i].get("verbs",[]):
			if word in clean:
				return act(i,int(state["revision"]))
	if "扫描" in clean or "视界" in clean:
		return scan()
	if "拟诏" in clean or "下诏" in clean or "决定" in clean:
		return {"ok":true,"open_edict":true}
	return {"ok":true,"free":true,"reply":str(node["text"])}

func dialogue_context() -> Dictionary:
	var context:=super.dialogue_context()
	if active():
		context["actor"]=current_beat()["actor"]
		context["beat"]=state["rain_night"]["beat"]
	return context

func _on_decree_executed() -> void:
	if not active():
		return
	var event: Dictionary = state["history"][-1]
	var choice_id: String = event["choice_id"]
	state["rain_night"]["beat"] = {"verify":"verified_road","rush":"rushed_fields","delegate":"delegated_road"}[choice_id]
	var treatment: String = state["rain_night"]["treatment"]
	event["treatment"] = treatment
	event["memory"] += " "+str(drama["treatments"][treatment]["memory"])
	event["execution"] = choice(choice_id).get("execution",{}).duplicate(true)
	state["relationships"] = {"zhao":{"treatment":treatment,"reporting":"sources_publicly_separated" if treatment == "public" else "personal_receipt_pledge" if treatment == "private" else "order_only"}}

func restore(data: Dictionary, saved: Dictionary) -> bool:
	var copy := saved.duplicate(true)
	if int(copy.get("scene_index",-1)) == 0 and not copy.has("rain_night"):
		# Older saves enter at their real evidence/draft/result position, never replay settlement.
		var beat_id := "decision" if copy.get("known",[]).has("west_road") or not copy.get("draft",{}).is_empty() else "road_offer" if copy.get("known",[]).has("west_receipt") else "arrival"
		if copy.get("phase","") == "result":
			beat_id = "reaction"
		copy["rain_night"] = {"schema":1,"beat":beat_id,"treatment":"uncommitted","visited":[beat_id],"legacy":true}
	if copy.has("rain_night"):
		var rain: Variant = copy["rain_night"]
		if not rain is Dictionary or int(rain.get("schema",0)) != 1 or rain.get("beat","") not in drama["beats"] or rain.get("treatment","") not in drama["treatments"] or not rain.get("visited",null) is Array:
			return false
		if int(copy.get("scene_index",-1)) == 0 and drama["beats"][rain["beat"]].get("result",false) != (copy.get("phase","") == "result"):
			return false
	return super.restore(data,copy)
