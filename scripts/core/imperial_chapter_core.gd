class_name ImperialChapterCore
extends GameCore
## A standalone chapter inside the GameCore boundary. All mutations, costs and
## consequences live here; the presentation only sends commands and reads copies.

signal chapter_changed(snapshot: Dictionary)

var chapter_data: Dictionary = {}
var world: Dictionary = {}


func start_chapter(data: Dictionary, stance: String = "inquiry") -> void:
	chapter_data = data.duplicate(true)
	world = {
		"schema": 1, "revision": 0, "phase": "council", "player": "秦始皇", "stance": stance,
		"grain": 1200, "home_support": 62, "front_support": 44, "days": 3,
		"known": ["ledger"], "visited": [], "asked": {}, "scans": 2,
		"active_npc": "envoy", "relations": {"general": 0, "minister": 0, "envoy": 0},
		"memories": {"general": [], "minister": [], "envoy": []},
		"dialogues": {"general": [], "minister": [], "envoy": []}, "journal": [],
		"draft": {}, "decree": {}, "operation_seq": 0, "executed": {}, "advice": {},
		"march_index": 0, "reports": [], "result": {}, "promise": "none",
		"control": "未控制", "care_done": false, "ending": {}, "last_notice": ""
	}
	var words := "先问清楚，后下诏" if stance == "inquiry" else "军机不可误，但粮数必须问明白"
	_journal("御座上的第一句话", "你说：『%s。』这句话会被在场的人记住。" % words)
	_remember("envoy" if stance == "inquiry" else "general", "陛下开朝时说：%s。" % words)
	visit("envoy")


func chapter_snapshot() -> Dictionary:
	return world.duplicate(true)


func chapter_brief() -> Dictionary:
	# Leads only reference evidence the player has actually obtained.
	if world["phase"] == "march":
		return {"title":"诏令正在执行", "text":"已阅 %d / 3 份军报。阅报会推进执行；国库不会再次扣除军粮。" % int(world["march_index"])}
	if world["phase"] == "aftermath":
		return {"title":"战果之后，处理承诺", "text":"谷口现状：%s。由你决定是否另拨 220 石，停止额外征发。" % str(world["control"])}
	if not _known("convoy_log"):
		return {"title":"先核对两份粮数", "text":"前批账面发出 1200 石，营中据报只收 720 石。先向使者索取凭据。", "label":"向乌衡核对签收 →", "npc":"envoy", "question":"shortage"}
	if not _known("bridge_report"):
		return {"title":"480 石没有抵达", "text":"签收簿确认了差额。它为何没到？追问粮车经过的道路。", "label":"向乌衡追问粮道 →", "npc":"envoy", "question":"road"}
	if not _known("audit_note"):
		return {"title":"让两份账当面对照", "text":"你已有签收簿与路报。把签收簿交给李斯，听他解释总账。", "label":"携签收簿召见李斯 →", "npc":"minister", "evidence":"convoy_log"}
	if not _known("limited_plan"):
		return {"title":"粮道已明，战机还在", "text":"你已分清发出数与实收数。问蒙恬，取谷口究竟需要多少粮。", "label":"向蒙恬询问最低补给 →", "npc":"general", "question":"minimum"}
	return {"title":"由你权衡三条路", "text":"抢战机、先修桥、遣使谈判。可听取人物方案，也可亲自拟诏；所有成本均在盖玺前列明。"}


func request_advice(npc_id: String) -> Dictionary:
	if world["phase"] != "council" or npc_definition(npc_id).is_empty():
		return {"ok":false, "error":"请在朝议中向在场人物议定方案。"}
	var options := default_order()
	var reply := ""
	var ready := true
	match npc_id:
		"general":
			_reveal("limited_plan")
			if not _known("bridge_report"):
				ready = false
				reply = "臣愿以六百石取谷口，至少要实收四百二十石。但粮道未经核实，急运预计只到三百三十石。请先问乌衡道路，再让臣把这份方案写进诏令。"
			else:
				options["condition"] = "verified" if _known("convoy_log") else "now"
				reply = "臣请领六百石，只取谷口、不追击。按已查明的高地路线，预计实收四百八十石，足够有限出征。用一日抢战机，另留二百二十石给战后民户。"
		"minister":
			_reveal("repair_estimate")
			options.merge({"route":"secure", "executor":"minister", "condition":"road"}, true)
			reply = "臣请先修桥，两日后再发六百石军粮。另拨一百二十石工粮，合计七百二十石；桥通后九成可达。失去突袭机会，换来可靠补给，战后仍付得起二百二十石。"
		"envoy":
			if not _known("tribal_letter"):
				ready = false
				reply = "臣可以用救冬粮换谷口通行，但不能替诸部凭空答应条件。请先问臣『北境诸部愿意谈吗』，取得对方来信，再议承办与减征。"
			else:
				options.merge({"route":"accord", "executor":"envoy", "amount":360}, true)
				reply = "臣愿带三百六十石救冬粮去谈，换取谷口关署与商路。请把战后不加征写入诏令，另留二百二十石兑现抚恤。若毁约，归附与臣的信誉都会动摇。"
	var request := "依你掌握的情况，给朕一份能办成的方案。"
	if npc_id == "general" and _known("bridge_report"):
		request = "乌衡的路报已查明旧桥损毁、可绕高地。请参照这份路报，给朕一份能办成的方案。"
		_remember(npc_id, "陛下议定方案时，交代了乌衡路报中的断桥与高地路线。")
	_say(npc_id, "朕", request)
	_say(npc_id, str(npc_definition(npc_id)["name"]), reply)
	if ready:
		if not world.has("advice"):
			world["advice"] = {}
		world["advice"][npc_id] = options.duplicate(true)
		_remember(npc_id, "陛下听过臣的%s方案。" % {"general":"有限出征", "minister":"修桥督运", "envoy":"救冬粮换归附"}[npc_id])
	_chapter_emit()
	return {"ok":true, "kind":"draft" if ready else "reply", "options":options, "message":"这是%s的建议，你仍可修改，盖玺后才执行。" % npc_definition(npc_id)["name"]}


func _chapter_emit() -> void:
	world["revision"] = int(world.get("revision", 0)) + 1
	chapter_changed.emit(chapter_snapshot())


func npc_definition(npc_id: String) -> Dictionary:
	for npc in chapter_data.get("npcs", []):
		if npc["id"] == npc_id:
			return npc.duplicate(true)
	return {}


func _known(evidence_id: String) -> bool:
	return evidence_id in world.get("known", [])


func _reveal(evidence_id: String) -> void:
	if not chapter_data.get("evidence", {}).has(evidence_id) or _known(evidence_id):
		return
	world["known"].append(evidence_id)
	var ev: Dictionary = chapter_data["evidence"][evidence_id]
	_journal("得证 · " + str(ev["title"]), str(ev["text"]))
	world["last_notice"] = "新证据入案：" + str(ev["title"])


func _journal(title: String, text: String) -> void:
	world["journal"].append({"title": title, "text": text})


func _remember(npc_id: String, text: String) -> void:
	if text not in world["memories"][npc_id]:
		world["memories"][npc_id].append(text)


func _say(npc_id: String, speaker: String, text: String) -> void:
	world["dialogues"][npc_id].append({"speaker": speaker, "text": text})


func visit(npc_id: String) -> Dictionary:
	var npc := npc_definition(npc_id)
	if npc.is_empty():
		return {"ok": false, "error": "此人不在本次朝议中。"}
	world["active_npc"] = npc_id
	if npc_id not in world["visited"]:
		world["visited"].append(npc_id)
		_say(npc_id, str(npc["name"]), str(npc["greeting"]))
		if not world["memories"][npc_id].is_empty():
			_say(npc_id, str(npc["name"]), "臣还记得，" + str(world["memories"][npc_id][0]))
	_chapter_emit()
	return {"ok": true}


func ask(npc_id: String, question_id: String, original: String = "") -> Dictionary:
	if world["phase"] != "council":
		return {"ok": false, "error": "诏令已经发出，请先看执行结果。"}
	var npc := npc_definition(npc_id)
	if npc.is_empty():
		return {"ok": false, "error": "此人不在本次朝议中。"}
	for question in npc.get("questions", []):
		if question["id"] != question_id:
			continue
		world["last_notice"] = ""
		_say(npc_id, "朕", original if not original.is_empty() else str(question["label"]))
		var requirement := str(question.get("requires", ""))
		if not requirement.is_empty() and not _known(requirement):
			_say(npc_id, str(npc["name"]), str(question["locked"]))
			_chapter_emit()
			return {"ok": true, "locked": true}
		var answer := str(question["answer"])
		var key := npc_id + ":" + question_id
		if world["asked"].has(key):
			answer = "陛下，臣的判断仍是如此。\n" + answer
		else:
			world["relations"][npc_id] += 1
		world["asked"][key] = true
		_say(npc_id, str(npc["name"]), answer)
		for evidence_id in question.get("reveals", []):
			_reveal(str(evidence_id))
		_chapter_emit()
		return {"ok": true, "answer": answer}
	return {"ok": false, "error": "可以先问眼前的粮数、粮道、战机或地方诉求。"}


func present(npc_id: String, evidence_id: String) -> Dictionary:
	if world["phase"] != "council" or not _known(evidence_id):
		return {"ok": false, "error": "只能在朝议中出示已经取得的证据。"}
	var npc := npc_definition(npc_id)
	if npc.is_empty():
		return {"ok": false, "error": "此人不在本次朝议中。"}
	var ev: Dictionary = chapter_data["evidence"][evidence_id]
	_say(npc_id, "朕", "把『%s』呈到案前。你如何解释？" % str(ev["title"]))
	var reply := "臣已看过。此证应与其他人的说法一同留档，不可只取对自己有利的一句。"
	if npc_id == "minister" and evidence_id == "convoy_log":
		reply = "这份逐车签收，臣无法用发出总账搪塞。四百八十石中的滞粮与借粮，臣会分别更正。臣曾把它们合写为在途，是臣失职。请陛下也看看民户的联名书。"
		_reveal("audit_note")
		_reveal("village_petition")
		_remember(npc_id, "陛下拿营中签收簿核对过臣的总账，要求按实收验粮。")
	elif npc_id == "general" and evidence_id == "bridge_report":
		reply = "有了这份路报，臣愿改走东侧高地。臣收回只催即刻发运的主张：诏令写明验粮，也能保住战机。只取谷口，四百二十石实收足矣。"
		_reveal("limited_plan")
		_remember(npc_id, "陛下出示断桥路报，臣据此改走高地，而不是坚持旧行军线。")
	elif npc_id == "envoy" and evidence_id == "village_petition":
		reply = "陛下愿意听到这些话，臣便愿再走一趟。北境首领曾给臣一封信：救冬粮与停止加征，可以换来谷口通行。请把承诺写进诏令，臣才有话带过去。"
		_reveal("tribal_letter")
		_remember(npc_id, "陛下亲自看过民户联名书，知道他们已交出了种粮。")
	elif evidence_id == "tribal_letter":
		reply = "信里的通行与归附不是无条件的。粮须送到，减征须兑现。若诏令只写胜利、不写对方的条件，下一封信就不会再来。"
	_remember(npc_id, "陛下曾出示『%s』。" % str(ev["title"]))
	_say(npc_id, str(npc["name"]), reply)
	world["relations"][npc_id] += 1
	_chapter_emit()
	return {"ok": true, "answer": reply}


func scan(npc_id: String) -> Dictionary:
	if world["phase"] != "council":
		return {"ok": false, "error": "当前请先处理已发出的诏令。"}
	if int(world["scans"]) <= 0:
		return {"ok": false, "error": "本次朝议的两次终端推演已用尽。仍可继续追问和出示证据。"}
	var npc := npc_definition(npc_id)
	if npc.is_empty():
		return {"ok": false, "error": "请先召见一人。"}
	world["scans"] -= 1
	_say(npc_id, "2076 · 终端", str(npc["scan"]))
	_journal("终端侧写 · " + str(npc["name"]), str(npc["scan"]))
	_chapter_emit()
	return {"ok": true}


func interpret(text: String, npc_id: String) -> Dictionary:
	var clean := text.strip_edges()
	if clean.is_empty():
		return {"ok": false, "error": "写下你想问的话，或拟定一道具体诏令。"}
	if clean.length() > 400:
		return {"ok": false, "error": "请将这一道问题或诏令写在四百字以内。"}
	if world["phase"] != "council":
		return {"ok": false, "error": "军令已在路上。当前可以查看战报，再决定如何兑现承诺。"}
	if clean.trim_suffix("？").trim_suffix("?") in ["给朕一个方案", "给朕一份方案", "你来拟诏", "请拟方案", "你的方案"]:
		return request_advice(npc_id)
	# A finite, local interpretation path. It never invents world facts or silently
	# executes an order; executable intent always becomes an editable draft.
	if _contains_any(clean, ["出示", "呈上", "给他看", "给你看"]):
		for evidence_id in world["known"]:
			var evidence: Dictionary = chapter_data["evidence"][evidence_id]
			if str(evidence["title"]) in clean or (evidence_id=="convoy_log" and "签收簿" in clean) or (evidence_id=="bridge_report" and "路报" in clean):
				var presented := present(npc_id,str(evidence_id))
				presented["kind"] = "reply"
				return presented
		return {"ok":false,"error":"请先取得这份证据，再从案卷中出示；不能呈上尚未核实的材料。"}
	var questioning := _contains_any(clean,["为什么","为何","怎么","怎样","什么","要多少","多少粮","多少石","怎么看","吗","？","?"])
	if not questioning and _contains_any(clean, ["拨", "调", "出兵", "出征", "修桥", "谈判", "颁令", "下诏", "进军", "派兵", "发兵"]):
		var options := default_order()
		if _contains_any(clean, ["先修", "修桥", "修好", "修路", "稳粮道"]):
			options["route"] = "secure"
		elif _contains_any(clean, ["谈判", "归附", "通行", "遣使"]):
			options["route"] = "accord"
		if _contains_any(clean, ["蒙恬", "将军", "主将"]):
			options["executor"] = "general"
		elif _contains_any(clean, ["乌衡", "使者"]):
			options["executor"] = "envoy"
		elif _contains_any(clean, ["李斯", "廷尉"]):
			options["executor"] = "minister"
		if _contains_any(clean, ["一半", "半数", "半额"]):
			options["amount"] = int(world["grain"]) / 2
		elif _contains_any(clean, ["全部", "所有军粮", "全额"]):
			options["amount"] = int(world["grain"])
		else:
			var number := RegEx.new()
			number.compile("([0-9]{1,5})\\s*石")
			var found := number.search(clean)
			if found:
				options["amount"] = int(found.get_string(1))
			else:
				for pair in [["三百六十",360],["六百",600],["九百",900],["一千二百",1200]]:
					if str(pair[0]) in clean:
						options["amount"] = int(pair[1])
		if _contains_any(clean, ["核验", "验账", "验粮", "查清", "核查"]):
			options["condition"] = "verified"
		elif _contains_any(clean, ["桥通", "路通", "修好后"]):
			options["condition"] = "road"
		if _contains_any(clean, ["减征", "不再加征", "不加征", "抚恤", "补偿", "守诺"]):
			options["promise"] = true
		if _contains_any(clean, ["不抚恤", "不承诺", "无需补偿"]):
			options["promise"] = false
		return {"ok": true, "kind": "draft", "options": options, "message": "已整理为诏令草案。请核对数量、承办人与条件，盖玺后才会执行。"}
	if _contains_any(clean, ["承诺", "答应", "记得"]):
		var memories: Array = world["memories"].get(npc_id, [])
		var answer := "臣记得，" + str(memories[-1]) if not memories.is_empty() else "陛下尚未向臣颁下正式承诺。可以把战后抚恤与减征写进诏令，臣会记住。"
		_say(npc_id, "朕", clean)
		_say(npc_id, str(npc_definition(npc_id).get("name", "臣")), answer)
		_chapter_emit()
		return {"ok": true, "kind": "reply"}
	var npc := npc_definition(npc_id)
	for question in npc.get("questions", []):
		if _contains_any(clean, question.get("keywords", [])):
			var result := ask(npc_id, str(question["id"]), clean)
			result["kind"] = "reply"
			return result
	_say(npc_id, "朕", clean)
	_say(npc_id, str(npc.get("name", "臣")), "陛下，这件事臣尚不能给出可信判断。眼下能核对的是粮册、粮道、战机和民户的条件；也可以拟一道写明数量与承办人的诏令。")
	_chapter_emit()
	return {"ok": true, "kind": "unsupported"}


func _contains_any(text: String, candidates: Array) -> bool:
	for part in candidates:
		if str(part) in text:
			return true
	return false


func default_order() -> Dictionary:
	return {"route": "rush", "amount": 600, "executor": "general", "condition": "now", "promise": true}


func assess_order(options: Dictionary) -> Dictionary:
	var route := str(options.get("route", ""))
	var amount := int(options.get("amount", 0))
	var executor := str(options.get("executor", ""))
	var condition := str(options.get("condition", "now"))
	var pledge := bool(options.get("promise", false))
	var errors: Array[String] = []
	if route not in ["rush", "secure", "accord"]:
		errors.append("请选择本章支持的出征、修粮道或谈判归附。")
	if npc_definition(executor).is_empty():
		errors.append("请指定一名在场的承办人。")
	if amount <= 0:
		errors.append("调拨数量须大于零。")
	if condition not in ["now", "verified", "road"]:
		errors.append("这项执行条件尚不能落实，请重新选择。")
	if condition == "verified" and not _known("convoy_log"):
		errors.append("要按实收验粮，请先向使者取得逐车签收簿。")
	if condition == "road" and route != "secure":
		errors.append("桥通后执行，需要同时安排修桥与转运。")
	if route == "accord" and not _known("tribal_letter"):
		errors.append("尚未取得对方的条件，请先问使者是否愿意谈。")
	if route == "accord" and not pledge:
		errors.append("对方要求停止战后加征。没有这项正式承诺，协议不能成立。")
	var works := (120 if executor == "minister" else 180) if route == "secure" else 0
	var total := amount + works
	if total > int(world.get("grain", 0)):
		errors.append("诏令需要 %d 石，国库现有 %d 石。" % [total, int(world.get("grain", 0))])
	var ratio := 0.9 if route == "secure" else (0.85 if executor == "envoy" else 0.8) if _known("bridge_report") else 0.55
	var delivered := amount if route == "accord" else int(floor(float(amount) * ratio))
	var threshold := (360 if executor == "envoy" else 600) if route == "accord" else (420 if executor == "general" else 520)
	if route == "rush" and executor == "envoy" and condition == "verified":
		threshold = 480
	var success := amount >= threshold if route == "accord" else delivered >= threshold
	var risks: Array[String] = []
	if route == "rush" and not _known("bridge_report"):
		risks.append("粮道尚未核实，账面调拨可能无法足额送达。")
	if route != "accord" and _known("limited_plan"):
		risks.append("预计实收 %d 石；此承办人所需 %d 石。" % [delivered, threshold])
	if route == "secure":
		risks.append("修桥另耗 %d 石，使用两日；将失去突袭时机。" % works)
	if route == "accord":
		risks.append("协议以战后不加征为条件；若失信，归附会动摇。")
	if pledge and int(world.get("grain", 0)) - total < 220:
		risks.append("拨粮后不足 220 石，战后抚恤承诺将无法兑现。")
	return {"ok": errors.is_empty(), "errors": errors, "cost": total, "works": works, "delivered": delivered, "threshold": threshold, "success": success, "risks": risks, "days": 2 if route == "secure" else 1}


func propose_order(options: Dictionary) -> Dictionary:
	if world["phase"] != "council":
		return {"ok": false, "error": "本章的远征诏令已经发出。"}
	var assessment := assess_order(options)
	if not assessment["ok"]:
		return {"ok": false, "error": "\n".join(assessment["errors"])}
	world["operation_seq"] += 1
	var draft := options.duplicate(true)
	draft["id"] = "first-edict-%d" % int(world["operation_seq"])
	draft["assessment"] = assessment
	draft["revision"] = int(world["revision"]) + 1
	world["draft"] = draft
	_chapter_emit()
	return {"ok": true, "draft": draft.duplicate(true)}


func confirm_order(operation_id: String, revision: int) -> Dictionary:
	if world["executed"].has(operation_id):
		return {"ok": true, "replayed": true}
	var draft: Dictionary = world["draft"]
	if world["phase"] != "council" or draft.is_empty() or draft.get("id", "") != operation_id:
		return {"ok": false, "error": "这份草案已不在御案上，请重新拟诏。"}
	if revision != int(world["revision"]) or revision != int(draft["revision"]):
		return {"ok": false, "error": "朝议有了新信息。请重新检视草案，再盖玺。"}
	var assessment := assess_order(draft)
	if not assessment["ok"]:
		return {"ok": false, "error": "\n".join(assessment["errors"])}
	world["grain"] -= int(assessment["cost"])
	world["days"] -= int(assessment["days"])
	world["decree"] = draft.duplicate(true)
	world["decree"]["assessment"] = assessment
	world["executed"][operation_id] = true
	world["phase"] = "march"
	world["promise"] = "pending" if draft.get("promise", false) else "none"
	for npc_id in ["general", "minister", "envoy"]:
		_remember(npc_id, "陛下在远征诏令中%s。" % ("承诺战后拨二百二十石抚恤，并停止加征" if draft.get("promise", false) else "未承诺战后抚恤"))
	_journal("玺印落定 · 诏令已发", "%s承办，调拨 %d 石，另耗工粮 %d 石。%s" % [npc_definition(str(draft["executor"]))["name"], int(draft["amount"]), int(assessment["works"]), "战后抚恤与减征已写入正式承诺。" if draft.get("promise", false) else "未写入战后抚恤承诺。"])
	_make_reports(draft, assessment)
	_chapter_emit()
	return {"ok": true, "replayed": false}


func _make_reports(order: Dictionary, assessment: Dictionary) -> void:
	var route := str(order["route"])
	var executor := str(npc_definition(str(order["executor"]))["name"])
	var good := bool(assessment["success"])
	if route == "accord":
		world["reports"] = [
			{"day":"第一日 · 谷口", "title":"使者带着粮与承诺出发", "text":"%s将 %d 石救冬粮送到谷口。那封减征承诺，与粮车一起被诸部首领逐字核对。" % [executor,int(order["amount"])]},
			{"day":"第二日 · 盟席", "title":"对方也有要守住的人", "text":"首领问：『今日收了秦粮，来年会不会失去自己的种粮？』%s将盖玺的诏令展开，留下一份交给对方保存。" % executor},
			{"day":"第三日 · 关署", "title":"关门打开了" if good else "使者停在了关外", "text":"诸部同意接受秦关署，谷口升起玄旗。归附已成，但约定的减征还等着你兑现。" if good else "承办人未能用这批粮满足协商条件。对方收回通行许可，归附未能成立。"}
		]
	else:
		world["reports"] = [
			{"day":"第一日 · 渭北", "title":"先把账面上的粮，变成路上的粮", "text":"%s%s。%d 石军粮最终有 %d 石送抵前营。%s" % [executor,"督办修桥，两日后粮车重新过河" if route=="secure" else "按诏令向谷口推进",int(order["amount"]),int(assessment["delivered"]),"你查明的断桥与高地路线，此刻改变了运输的结果。" if _known("bridge_report") else "未被核实的粮道，让许多粮车陷在盐泽。"]},
			{"day":"第二报 · 阴山南麓", "title":"战机的价格", "text":"突袭窗口已经过去。幸而修好的桥能继续运粮，士卒带着可靠补给稳步推进。" if route=="secure" else "秦军赶在封雪前发起突袭。沿途牲畜被征用，火把照着田埂，也照着百姓紧闭的门。"},
			{"day":"第三报 · 谷口", "title":"玄旗立于北境" if good else "军令到了，粮没有到", "text":"军队取得谷口，控制河套入口。第一处战区真实纳入你的疆域，但领土的颜色还不能替百姓过冬。" if good else "实收粮秣只有 %d 石，少于此番行动所需的 %d 石。军队被迫撤回，谷口仍在诸部手中。" % [int(assessment["delivered"]),int(assessment["threshold"])]}
		]
	world["result"] = {"success":good,"route":route,"delivered":int(assessment["delivered"]),"threshold":int(assessment["threshold"])}


func advance_march() -> Dictionary:
	if world["phase"] != "march":
		return {"ok": false, "error": "当前没有待阅的军报。"}
	var index := int(world["march_index"])
	var report: Dictionary = world["reports"][index]
	_journal(str(report["title"]), str(report["text"]))
	world["march_index"] = index + 1
	if index == 2:
		var route := str(world["result"]["route"])
		if bool(world["result"]["success"]):
			world["control"] = "协议归附" if route == "accord" else "军事控制"
		world["home_support"] -= 12 if route == "rush" else 4
		world["front_support"] += -8 if route == "rush" else 9
		world["phase"] = "aftermath"
		world["active_npc"] = "envoy"
		var pledge := "臣记得您在诏令中答应：战后拨二百二十石，并停止额外征发。如今他们等的，是粮车，不是另一句安慰。" if world["promise"] == "pending" else "陛下没有在诏令里承诺抚恤。但沿途民户仍要过冬，您还可以决定如何处理这份后果。"
		_say("envoy", "乌衡", pledge)
		_remember("envoy", "臣从谷口回朝，亲自请求陛下处理沿途民户的战后处境。")
	_chapter_emit()
	return {"ok": true, "report": report.duplicate(true)}


func resolve_aftermath(keep: bool) -> Dictionary:
	if world["phase"] != "aftermath":
		return {"ok": false, "error": "这份战后决定已经结算。"}
	if keep and int(world["grain"]) < 220:
		return {"ok": false, "error": "国库只剩 %d 石，无法拨出 220 石。此前的调拨挤掉了兑现承诺的余地。" % int(world["grain"])}
	var promised: bool = world["promise"] == "pending"
	world["care_done"] = keep
	if keep:
		world["grain"] -= 220
		world["home_support"] = mini(100, int(world["home_support"]) + 14)
		world["front_support"] = mini(100, int(world["front_support"]) + 22)
		world["promise"] = "kept" if promised else "voluntary"
		if world["result"]["success"]:
			world["control"] = "稳定整合"
		_journal("粮车抵达 · 承诺已兑现", "二百二十石送入民户，额外征发停止。人们第一次在一份军令的末尾，看见了自己的名字。")
		_remember("envoy", "陛下把答应的二百二十石送到了，并停止加征。臣愿再替陛下走一趟。")
	else:
		world["home_support"] = maxi(0, int(world["home_support"]) - (14 if promised else 5))
		world["front_support"] = maxi(0, int(world["front_support"]) - (22 if promised else 8))
		world["promise"] = "broken" if promised else "none"
		if world["result"]["route"] == "accord" and promised and world["result"]["success"]:
			world["control"] = "归附动摇"
		_journal("御案上的第二次决定", "抚恤没有拨出。%s" % ("乌衡带回了那份盖过玺、却未被兑现的约定。" if promised else "地方仍在等待一个明确的安置。"))
		_remember("envoy", "陛下没有兑现减征与抚恤的承诺。对方会记得那份有玺印的诏书。" if promised else "陛下取得战果，却没有安排地方过冬。")
	_make_ending()
	world["phase"] = "ending"
	_chapter_emit()
	return {"ok": true, "ending": world["ending"].duplicate(true)}


func _make_ending() -> void:
	var good := bool(world["result"]["success"])
	var route := str(world["result"]["route"])
	var title := "雪落阴山"
	var subtitle := "一份没有送达的军粮，截断了你的第一道远征诏令。"
	var code := "supply_failure"
	if good and bool(world["care_done"]):
		code = route + "_kept"
		title = {"rush":"铁骑破晓", "secure":"粮道先行", "accord":"不战而定"}[route]
		subtitle = {"rush":"你赶上了战机，也让回家的路有粮可循。", "secure":"你放弃一次突袭，换来一条能长久通行的路。", "accord":"诸部在约定里归附，也在兑现里相信你。"}[route]
	elif good:
		code = "unkept_conquest"
		title = "一城易取，人心未归"
		subtitle = "玄旗已经升起，关门后的沉默却没有变成支持。"
	var causal: Array[String] = []
	if route == "accord":
		causal.append("诸部来信明确了救冬粮与减征条件；你以 %d 石换取谈判。" % int(world["decree"]["amount"]))
	elif route == "secure":
		causal.append("你用两日与 %d 石工粮修通旧桥，军粮九成送抵前营。" % int(world["decree"]["assessment"]["works"]))
	elif _known("bridge_report"):
		causal.append("你追问了粮道，断桥路报改变了运输预估与实际送达。")
	else:
		causal.append("你未核实断桥，账面调拨与军中实收之间留下了缺口。")
	causal.append("%s承办：调拨 %d 石，%s。" % [npc_definition(str(world["decree"]["executor"]))["name"],int(world["decree"]["amount"]),"取得谷口的控制或归附" if good else "因补给或协商条件不足而受挫"])
	causal.append("你兑现了抚恤，控制转为整合。" if bool(world["care_done"]) and good else "你安排了战后抚恤，虽败仍保留了再来一次的信任。" if bool(world["care_done"]) else "你未处理抚恤，旧承诺与地方压力进入下一章。")
	world["ending"] = {"code":code,"title":title,"subtitle":subtitle,"causal":causal,"epilogue":"乌衡说：『%s』" % str(world["memories"]["envoy"][-1]),"next":"下一方向 · 沿着新粮道，望向更远的天下。" if good else "下一次，你会先去问谁？"}
	world["ending"]["people"] = [
		{"name":"蒙恬", "text":"军粮未足，臣不愿再拿人命填补缺口。" if not good else "这次抢下谷口，臣也记得沿途付出的代价。" if route == "rush" else "你让我等来的，是补给与一条回家的路。" if route == "secure" else "不必攻城便得谷口，臣的兵也能回家。"},
		{"name":"李斯", "text":"你拿签收核过臣的账，臣会继续分清发出与实收。" if _known("audit_note") else "旧账仍未核清，下一次调粮不可再只看总数。"},
		{"name":"乌衡", "text":"答应的粮到了，臣愿再替陛下走一趟。" if world["promise"] == "kept" else "你未曾许诺，却仍给民户留下了过冬粮。" if world["promise"] == "voluntary" else "那份有玺印却未兑现的承诺，臣会记得。" if world["promise"] == "broken" else "谷口的消息之外，民户仍在等一车过冬粮。"}
	]


func export_chapter_save() -> Dictionary:
	return world.duplicate(true)


func restore_chapter_save(data: Dictionary, saved: Dictionary) -> bool:
	if int(saved.get("schema", 0)) != 1 or saved.get("phase", "") not in ["council","march","aftermath","ending"]:
		return false
	for key in ["revision","grain","known","dialogues","memories","executed","active_npc","decree","reports","march_index","result","promise","home_support","front_support","days","ending"]:
		if not saved.has(key):
			return false
	if typeof(saved["known"]) != TYPE_ARRAY or typeof(saved["dialogues"]) != TYPE_DICTIONARY or int(saved["grain"]) < 0:
		return false
	chapter_data = data.duplicate(true)
	world = saved.duplicate(true)
	chapter_changed.emit(chapter_snapshot())
	return true
