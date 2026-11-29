class_name ImperialIntent
extends RefCounted
## Read-only suggestions. A suggestion is never permission to change the campaign.
const NEGATIONS := ["不要","先别","不许","不可","不能","暂不","并不","不想","不必","莫要","别","勿","不"]
const ORDERS := {
	"verify":["修桥","修粮道","等两日","等两天"],
	"rush":["今夜出兵","抢谷口","先取关","立即出兵"],
	"delegate":["交给2076","交2076","终端调度","授权终端","终端处置","终端接管"],
	"care":["停军治病","先治病","隔离病营","净水","先救人"],
	"march":["照常进军","继续进军","不准停军"],
	"honor":["停征归粮","归还种粮","兑现停征","公开更正奏报"],
	"crush":["继续加征","再征一轮","铁律稳住"],
	"charter":["逐城立约","保留人类裁决","自治约章"],
	"iron":["皇帝亲掌军政","铁律推进","朕亲掌军政"],
	"surrender":["永久授权","永久军政权","交出军政权"]
}
const QUESTION_WORDS := ["为什么","为何","什么区别","会怎样","会如何","多少","能不能","可不可以","是否"]

static func positive_hit(text: String,phrase: String) -> bool:
	if phrase.is_empty():return false
	var normalized:=text
	for separator in ["。","！","!","？","?","；",";","\n","而是","改为","但是","不过"]:
		normalized=normalized.replace(separator,"，")
	normalized=normalized.replace(",","，")
	for clause in normalized.split("，",false):
		var at:=clause.find(phrase)
		if at<0:continue
		var prefix:=clause.substr(maxi(0,at-9),mini(at,9))
		var suffix:=clause.substr(at+phrase.length(),4)
		var negative:=false
		for word in NEGATIONS:
			if word in prefix or suffix.begins_with(word):negative=true;break
		if not negative:return true
	return false

static func matches(text: String,aliases: Array) -> bool:
	for alias in aliases:
		if positive_hit(text,str(alias)):return true
	return false

static func suggest(text: String,core: RainAudienceCore) -> Array[Dictionary]:
	var clean:=text.strip_edges()
	var candidates: Array[Dictionary]=[]
	if clean.is_empty() or clean.length()>400 or core.state.get("phase","")!="audience":return candidates
	var scene:=core.current_scene()
	if core.active():
		var node:=core.current_beat()
		var actions: Array=node.get("actions",[])
		for i in range(actions.size()):
			var action: Dictionary=actions[i]
			var aliases: Array=action.get("verbs",[]).duplicate()
			aliases.append(action["label"])
			if action.get("treatment","")=="private":aliases.append_array(["重报","留体面","一次机会"])
			elif action.get("treatment","")=="public":aliases.append_array(["公开核问","当面交代"])
			if matches(clean,aliases):
				if node.get("prop","") in ["receipt","route"]:
					if candidates.is_empty():candidates.append({"kind":"proof","label":"先展开签收簿，亲自核对" if node["prop"]=="receipt" else "先展开新路报，亲自核对"})
				else:candidates.append({"kind":"action","index":i,"label":action["label"]})
	if not candidates.is_empty():return candidates
	if matches(clean,["扫描","启视界","开启视界","测谎"]):
		if not core.state["scan_used"].has(scene["id"]):candidates.append({"kind":"scan","label":"开启本幕一次的2076视界"})
		return candidates
	var is_question:=false
	for word in QUESTION_WORDS:
		if word in clean:is_question=true;break
	if not is_question:
		for i in range(scene["choices"].size()):
			var option: Dictionary=scene["choices"][i]
			var aliases: Array=ORDERS.get(option["id"],[]).duplicate()
			aliases.append(option["label"])
			if matches(clean,aliases):candidates.append({"kind":"decree","index":i,"label":"到御案检视："+str(option["label"])})
	if not candidates.is_empty():return candidates
	if not core.active():
		for i in range(scene["questions"].size()):
			var q: Dictionary=scene["questions"][i]
			if matches(clean,q["keywords"]):candidates.append({"kind":"question","index":i,"label":q["label"]})
	if candidates.is_empty() and matches(clean,["拟诏","下诏","展诏"]):candidates.append({"kind":"decree","label":"到御案比较三策，尚不颁布"})
	return candidates
