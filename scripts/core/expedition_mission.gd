class_name ExpeditionMission
extends RefCounted
## A deterministic, replayable rehearsal. It never receives campaign authority.
var definition: Dictionary={}
var state: Dictionary={}
var commands: Array=[]
const KIT := ["builders","ropes","guard","medicine"]

func start(config: Dictionary,stance: String,loadout: Array) -> bool:
	if stance not in ["iron","steady","delegate","gold"] or loadout.size()!=2:return false
	if loadout[0]==loadout[1]:return false
	for id in loadout:
		if id not in KIT:return false
	definition=config.duplicate(true)
	var limits: Dictionary=config["stances"][stance]
	state={"chapter":config["id"],"stance":stance,"loadout":loadout.duplicate(),"node":"start","turn":0,"reserve":int(config.get("reserve",12)),"cargo":300,"people":100,"tools":{},"prepared":{},"scouted":[],"traded":[],"visited":["start"],"trail":["start"],"log":["军令尚未执行。先让这支队伍走通你选定的路。"],"status":"playing","reason":"","deadline":int(limits["deadline"]),"commands_used":0}
	for id in loadout:state["tools"][id]=2
	if config.get("kind","")=="circuit":
		state["links"]=range(config["edges"].size())
	commands=[]
	return true

func node(id: String) -> Dictionary:
	for item in definition.get("nodes",[]):
		if item["id"]==id:return item
	return {}

func neighbors(id: String) -> Array:
	var result: Array=[]
	for edge in definition["edges"]:
		if edge[0]==id:result.append(edge[1])
		elif edge[1]==id:result.append(edge[0])
	return result

func danger(id: String,turn: int) -> bool:
	var target:=node(id)
	return target.get("terrain","")=="watch" and (turn+int(target.get("offset",0)))%3==0

func note(value: String) -> void:
	state["log"].append(value)
	if state["log"].size()>8:state["log"].pop_front()

func act(kind: String,target: String="") -> bool:
	if state.get("status","")!="playing":return false
	if definition.get("kind","")=="circuit":return circuit_act(kind,target)
	var current: String=state["node"]
	var destination:=node(target)
	if kind=="move":
		if target not in neighbors(current):return false
	elif kind=="prepare":
		if target not in neighbors(current) and target!=current:return false
		var required: String={"bridge":"builders","rough":"ropes","watch":"guard","sick":"medicine","device":"guard"}.get(destination.get("terrain",""),"")
		if required.is_empty() or int(state["tools"].get(required,0))<1 or state["prepared"].has(target):return false
		state["tools"][required]-=1
		state["prepared"][target]=true
		note("%s先行：%s的风险得到处置。" % [kit_name(required),destination["name"]])
	elif kind=="scout":
		if target not in neighbors(current) or target in state["scouted"]:return false
		state["scouted"].append(target)
		note("斥候回报："+str(destination["detail"]))
	elif kind=="trade":
		if node(current).get("terrain","")!="market" or current in state["traded"]:return false
		state["cargo"]+=95;state["reserve"]-=1
		state["traded"].append(current)
		note("留下互保约与返程份额，获得95份补给；消耗额外1格行粮。")
	elif kind=="rest":
		if node(current).get("terrain","")!="water" or int(state["reserve"])>8:return false
		state["reserve"]+=4
		note("在驿站换水整队，补回4格行粮；时辰仍会推进。")
	elif kind!="wait":return false
	commands.append({"kind":kind,"target":target})
	state["commands_used"]+=1;state["turn"]+=1;state["reserve"]-=1
	if kind=="move":
		state["node"]=target;state["trail"].append(target)
		if target not in state["visited"]:state["visited"].append(target)
		var terrain: String=destination.get("terrain","plain")
		var protected: bool=state["prepared"].has(target)
		var cargo_loss:=0;var people_loss:=0
		if terrain=="bridge" and not protected:cargo_loss=100;people_loss=35
		elif terrain=="rough" and not protected:cargo_loss=40;people_loss=10
		elif terrain=="watch" and danger(target,int(state["turn"])) and not protected:cargo_loss=65;people_loss=25
		elif terrain=="sick" and not protected:cargo_loss=25;people_loss=25
		elif terrain=="device" and not protected:cargo_loss=50;people_loss=15
		state["cargo"]-=cargo_loss;state["people"]-=people_loss
		note("第%d刻 · 抵达%s%s" % [state["turn"],destination["name"],"，折损%d份补给，队伍损耗%d。" % [cargo_loss,people_loss] if cargo_loss+people_loss>0 else "，队伍与补给无损。"])
	elif kind=="wait":note("原地等一刻，避开下一段路的巡哨；行粮仍消耗1格。")
	if int(state["turn"])>int(state["deadline"]):fail("迟了一刻。约定窗口已过；重新安排路线与准备时机。")
	elif int(state["reserve"])<0:fail("行粮耗尽。取道驿站，或减少不必要的停留。")
	elif int(state["people"])<=0 or int(state["cargo"])<=0:fail("队伍已无法继续。先处置危险路段，再让人出发。")
	elif state["node"]=="goal":
		var limits: Dictionary=definition["stances"][state["stance"]]
		if limits.get("via","") not in state["visited"]:fail("军令约定的中途任务还没做完。先经过地图标出的必经地点，再抵达目标。")
		elif int(state["cargo"])<int(limits["cargo"]) or int(state["people"])<int(limits["people"]):fail("人到了，条件没到：需补给%d、队伍%d。你送达%d，保全%d。" % [limits["cargo"],limits["people"],state["cargo"],state["people"]])
		elif state["stance"]=="gold" and state["traded"].is_empty():fail("金色破局不能只绕过去：还缺一份双方真正接住的互保补给约。")
		else:
			state["status"]="won"
			state["reason"]="路线走通 · 补给%d / 队伍%d / 耗时%d刻" % [state["cargo"],state["people"],state["turn"]]
	return true

func reachable(blocked: String="") -> Array:
	var visited: Array=["start"]
	var cursor:=0
	while cursor<visited.size():
		var current: String=visited[cursor];cursor+=1
		if current==blocked:continue
		for i in state.get("links",[]):
			var edge: Array=definition["edges"][int(i)]
			if edge[0]==current and edge[1]!=blocked and edge[1] not in visited:visited.append(edge[1])
	return visited

func circuit_act(kind: String,target: String) -> bool:
	if kind=="toggle":
		if not target.is_valid_int():return false
		var index:=int(target)
		if index<0 or index>=definition["edges"].size():return false
		if index in state["links"]:state["links"].erase(index)
		else:state["links"].append(index)
		note("切换一条权限线。橙线接通，灰线断开；所有通路都算数。")
	elif kind=="submit":
		var network:=reachable()
		if "goal" not in network:fail("执行席没有收到任何授权，军令无法落地。")
		elif state["stance"]=="delegate":
			if "unlimited" not in network:fail("你选的是永久接管，却没有接通最高权限。重新决定你真正愿意交出去的范围。")
			elif "human" in network:fail("这份永久接管安排仍同时声称有人类复核。两套最终决定者互相冲突；先明确权力归谁。")
			else:state["status"]="won";state["reason"]="永久最高权限已接通 · 人类复核已离线。这是你将要承担的选择。"
		elif "unlimited" in network:fail("仍有一条旁路抵达永久最高权。承诺可撤回，不能与这条线同时存在。")
		elif "goal" in reachable("human"):fail("至少一条执行通路绕过了具名复核。把旁路找出来。")
		elif "goal" in reachable("revoke"):fail("至少一条执行通路绕过了撤回权限。只留下按钮不等于真的可以撤回。")
		elif state["stance"]=="gold" and "archive" not in network:fail("原件仍由同一个终端掌管。独立存档的那条路还没接通。")
		else:state["status"]="won";state["reason"]="每条执行通路均经过人类复核与撤回，永久最高权限被隔离。"
	else:return false
	state["turn"]+=1;commands.append({"kind":kind,"target":target});state["commands_used"]+=1
	return true

func fail(reason: String) -> void:
	state["status"]="failed";state["reason"]=reason

func kit_name(id: String) -> String:
	return {"builders":"工匠","ropes":"绳索队","guard":"护卫","medicine":"医官"}.get(id,id)

func export_save() -> Dictionary:
	return {"schema":1,"chapter":state["chapter"],"stance":state["stance"],"loadout":state["loadout"].duplicate(),"commands":commands.duplicate(true)}

func restore(config: Dictionary,record: Dictionary) -> bool:
	if record.get("chapter","")!=config.get("id","") or record.get("schema",0)!=1:return false
	if not record.get("loadout") is Array or not record.get("commands") is Array or record["commands"].size()>64:return false
	var replay:=ExpeditionMission.new()
	if not replay.start(config,str(record.get("stance","")),record["loadout"]):return false
	for command in record["commands"]:
		if not command is Dictionary or not command.get("kind") is String or not command.get("target") is String:return false
		if not replay.act(command["kind"],command["target"]):return false
	definition=replay.definition;state=replay.state;commands=replay.commands
	return true
