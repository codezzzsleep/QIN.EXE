extends SceneTree
var passed:=0
var failed:=0
var definition: Dictionary

func _init() -> void:call_deferred("run")
func check(value: bool,label: String) -> void:
	if value:passed+=1
	else:
		failed+=1
		printerr("FAIL: "+label)

func inspect_all(core: SevenCampaignCore) -> void:
	for id in core.state["offered"].duplicate():core.inspect(id)

func investigate(core: SevenCampaignCore) -> void:
	core.scan()
	inspect_all(core)
	for step in range(6):
		for q in core.chapter()["questions"]:
			core.ask(q["id"])
			inspect_all(core)
		if core.can_confront():core.confront();core.finish_reversal()

func recruit_all(core: SevenCampaignCore) -> void:
	for id in core.available_recruits():
		core.enter_recruit(id)
		core.recruit_answer(0)
		core.recruit_answer(0)
		core.leave_recruit()

func settle(core: SevenCampaignCore,id: String) -> void:
	var proposal:=core.propose(id)
	check(proposal["ok"],"actual chapter can review "+id)
	if not proposal["ok"]:return
	var operation: String=core.state["draft"]["id"]
	core.confirm(operation,int(core.state["revision"]))
	var after:=core.export_save()
	var replay:=core.confirm(operation,int(core.state["revision"]))
	check(replay.get("replayed",false) and core.export_save()==after,"repeated seal never charges "+core.chapter()["id"]+" again")
	var restored:=SevenCampaignCore.new()
	check(restored.restore(definition,after) and restored.state["grain"]==after["grain"],"executed chapter restores without repeated settlement")
	core.return_to_map()

func run_route(final_choice: String,early_delegate: bool=false,truth: bool=false) -> SevenCampaignCore:
	var core:=SevenCampaignCore.new()
	core.start(definition)
	for index in range(7):
		if core.mandatory_crisis():
			core.enter_interlude("daze")
			core.resolve_interlude(0)
			core.leave_interlude()
		if truth:
			recruit_all(core)
			if core.state["hidden"].get("penglai","")=="available":core.enter_interlude("penglai");core.resolve_interlude(0);core.leave_interlude()
			if core.state["hidden"].get("antarctica","")=="available":core.enter_interlude("antarctica");core.resolve_interlude(0);core.leave_interlude()
		var companion: String="zhangqian" if index==2 and "zhangqian" in core.state["roster"] else "baqing" if index==3 and "baqing" in core.state["roster"] else "tanghe" if index==5 and "tanghe" in core.state["roster"] else "zhugeliang" if index==6 and "zhugeliang" in core.state["roster"] else ""
		check(core.enter_chapter(index,companion)["ok"],"sequential main chapter %d enters" % (index+1))
		check(core.state["phase"]=="intro" and core.state["grain"]>=0,"intro is present and has no resource effect")
		core.finish_intro()
		if not companion.is_empty():core.consult_companion();inspect_all(core)
		investigate(core)
		var chosen: String=final_choice if index==6 else "delegate" if early_delegate and index<2 else "gold"
		if chosen=="gold" and not core.golden_unlocked():chosen="steady"
		settle(core,chosen)
	return core

func run() -> void:
	definition=JSON.parse_string(FileAccess.get_file_as_string("res://data/seven_campaign.json"))
	check(definition["chapters"].size()==7 and definition["endings"].size()==5 and definition["interludes"].size()==3,"exact outline chapter/interlude/ending counts")
	var core:=SevenCampaignCore.new()
	core.start(definition)
	check(not core.enter_chapter(1)["ok"] and core.state["phase"]=="map","cannot skip directly to the second continent")
	check(not core.enter_chapter(0,"zhangqian")["ok"],"cannot take an unrecruited adviser on the first expedition")
	core.enter_chapter(0)
	core.finish_intro()
	var before:=core.export_save()
	check(not core.inspect("trade")["ok"] and core.export_save()==before,"unoffered proof cannot be invented")
	check(not core.assess("gold")["ok"],"golden mandate is hidden until real evidence")
	check(not core.ask("trade")["ok"],"cannot bypass the first proof chain")
	core.ask("grain")
	check("receipt" in core.state["offered"] and "receipt" not in core.state["known"],"hearing a fact offers a document but does not inspect it")
	core.inspect("receipt")
	check(not core.can_confront(),"receipt alone does not replace the required future-view contradiction")
	core.scan()
	core.inspect("scan")
	check(core.can_confront(),"real receipt and scan allow authored reversal")
	before=core.export_save()
	check(not core.scan()["ok"] and core.export_save()==before,"one scan per chapter is enforced")
	core.confront()
	check(core.state["phase"]=="reversal" and core.state["grain"]==2400,"reversal has no automatic resource settlement")
	core.finish_reversal()
	core.ask("road");core.inspect("road");core.ask("trade");core.inspect("trade")
	check(core.golden_unlocked(),"trading-route chain unlocks the exact first golden solution")
	core.propose("gold")
	var draft: Dictionary=core.state["draft"].duplicate(true)
	var rev: int=core.state["revision"]
	core.ask("grain")
	check(not core.confirm(draft["id"],rev)["ok"] and core.state["grain"]==2400,"new testimony invalidates an old seal rather than spending grain")
	settle(core,"gold")
	check(core.state["completed"]==["west"] and core.available_recruits()==["zhangqian"],"first region lights only the correct recruitment")
	core.enter_recruit("zhangqian")
	core.recruit_answer(1);core.recruit_answer(1);core.leave_recruit()
	check("zhangqian" not in core.state["roster"],"recruit dialogue failure does not silently add an adviser")
	core.enter_recruit("zhangqian");core.recruit_answer(0);core.recruit_answer(0);core.leave_recruit()
	check(core.state["roster"]==["zhangqian"] and not core.enter_recruit("zhangqian")["ok"],"two aligned recruitment replies add one adviser exactly once")
	var guardian:=run_route("steady")
	check(guardian.state["ending"]["code"]=="guardian","human charter and public trust reach the guardian ending")
	var tyrant:=run_route("iron")
	check(tyrant.state["ending"]["code"]=="tyrant","final personal iron rule reaches the black-dragon ending")
	var machine:=run_route("delegate",true)
	check(machine.state["terminal"]>=2 and machine.state["ending"]["code"]=="machine","multiple real authorizations plus final transfer reach QIN.EXE")
	var watcher:=run_route("gold",false,true)
	check(watcher.state["flags"].get("truth_key",false) and "zhugeliang" in watcher.state["roster"] and watcher.state["ending"]["code"]=="watcher","Antarctic truth and recruited advisers reach the hidden true ending")
	check(watcher.state["flags"].get("ocean_chart",false) and "tanghe" in watcher.state["roster"],"Penglai really recruits Tang He and returns to the main route")
	check(watcher.state["completed"].size()==7 and watcher.state["roster"].size()==6,"all seven continents and all five plus one advisers are actually delivered")
	var iron_core:=SevenCampaignCore.new();iron_core.start(definition)
	for i in range(4):
		iron_core.enter_chapter(i);iron_core.finish_intro();settle(iron_core,"iron")
	check(iron_core.mandatory_crisis() and not iron_core.enter_chapter(4)["ok"],"repeated strong attacks force the Daze crisis before further conquest")
	iron_core.enter_interlude("daze");iron_core.resolve_interlude(1)
	check(iron_core.state["phase"]=="ending" and iron_core.state["ending"]["code"]=="uprising" and iron_core.state["completed"].size()==4,"failed crisis can end the empire before global completion")
	var save:=watcher.export_save();var loaded:=SevenCampaignCore.new()
	check(loaded.restore(definition,save) and loaded.state["ending"]["code"]=="watcher","full recruited/hidden true-ending save restores")
	var corrupt:=save.duplicate(true);corrupt["grain"]+=100
	check(not loaded.restore(definition,corrupt),"corrupt grain balance is rejected")
	corrupt=save.duplicate(true);corrupt["completed"].reverse()
	check(not loaded.restore(definition,corrupt),"corrupt out-of-order conquest is rejected")
	corrupt=save.duplicate(true);corrupt["history"].append(corrupt["history"][0])
	check(not loaded.restore(definition,corrupt),"duplicate settlement history is rejected")
	corrupt=save.duplicate(true);corrupt["terminal"]+=1
	check(not loaded.restore(definition,corrupt),"unearned terminal authority cannot be restored")
	corrupt=save.duplicate(true);corrupt["flags"]["truth_key"]=false
	check(not loaded.restore(definition,corrupt),"saved truth flags must match actual interlude choices")
	check(not guardian.snapshot().get("ending",{}).is_empty(),"ending finally exposes its authored conclusion")
	var fresh:=SevenCampaignCore.new();fresh.start(definition)
	check(not fresh.snapshot().has("support") and not fresh.snapshot().has("support_curve"),"hidden support and curve stay hidden before the final reveal")
	print("Seven chapter campaign acceptance: %d passed, %d failed" % [passed,failed])
	quit(0 if failed==0 else 1)
