extends SceneTree
var passed:=0
var failed:=0
var all_caps={"verified_supply":{"region":"west","quality":2,"choice":"gold"},"cavalry":{"region":"steppe","quality":2,"choice":"gold"},"trade_network":{"region":"markets","quality":2,"choice":"gold"},"clean_water":{"region":"monsoon","quality":2,"choice":"gold"},"civil_review":{"region":"europe","quality":2,"choice":"gold"},"ocean_network":{"region":"americas","quality":2,"choice":"gold"}}
const SAFE={"west":["route:ridge","escort:yes","contract:yes"],"steppe":["patrol_north:watch","reserve:east","pledge:yes"],"markets":["port:alternate","price:4","volume:70","escort:yes"],"monsoon":["source:upstream","drain:downstream","isolate:yes"],"europe":["autonomy:yes","trade:yes","review:yes","garrison:no"],"americas":["course:trade_wind","sail:light","stop:yes"],"paradox":["right_execute:human","right_revoke:human"]}
const ALT={"west":["route:bridge","escort:yes"],"steppe":["patrol_north:watch","reserve:camp","pledge:yes"],"markets":["port:monopoly","price:6","volume:90","escort:yes"],"monsoon":["source:river","drain:camp","boil:yes","isolate:yes"],"europe":["autonomy:yes","review:yes","garrison:yes","trade:no"],"americas":["course:trade_wind","sail:heavy","stop:no"],"paradox":["right_execute:ai","right_revoke:ai"]}
const BAD={"west":["route:ridge","escort:no","contract:no"],"steppe":["reserve:camp"],"markets":["price:2","escort:no","volume:120"],"monsoon":["source:river","drain:camp","boil:no","isolate:no"],"europe":["autonomy:no","trade:no","review:no","garrison:yes"],"americas":["course:coast","sail:heavy","stop:no"],"paradox":["right_execute:human","right_revoke:human","right_advise:ai"]}
func _init():call_deferred("run")
func check(ok: bool,label: String):
 if ok:passed+=1
 else:failed+=1;printerr("FAIL: "+label)
func execute(op: TransformationOperation,settings: Array) -> void:
 op.action("inspect",op.sites()[0])
 for option in settings:op.action("configure",option)
 op.action("launch")
 for i in range(10):
  if op.state["status"]!="running":break
  op.action("recall") if op.state.get("await_recall",false) else op.action("advance")
func run():
 for id in TransformationOperation.KINDS:
  var op:=TransformationOperation.new();op.start(id,all_caps)
  check(not op.action("launch"),id+": no blind continuation before seeing any actual site")
  var before:=op.state.duplicate(true);op.action("forecast")
  check(op.state["status"]=="planning" and op.state["turn"]==0,id+": future advice cannot execute or settle")
  check(not op.action("configure","invent:all"),id+": invented deployment rejected")
  execute(op,SAFE[id]);check(op.state["status"]=="won",id+": material strategy resolves the region")
  var restored:=TransformationOperation.new();check(restored.restore(op.export_save()) and JSON.stringify(restored.state)==JSON.stringify(op.state),id+": actual commands replay identical resources and changes")
  var end:=op.state.duplicate(true);check(not op.action("advance")and op.state==end,id+": completed outcome is not processed again")
  var alternate:=TransformationOperation.new();alternate.start(id,all_caps,"delegate"if id=="paradox"else"steady");execute(alternate,ALT[id]);check(alternate.state["status"]=="won",id+": second actual strategy can succeed")
  check(alternate.state!=op.state,id+": another strategy leaves a different material or institutional record")
  var bad:=TransformationOperation.new();bad.start(id,{} if id=="paradox"else all_caps);execute(bad,BAD[id]);check(bad.state["status"]=="failed",id+": materially bad strategy fails instead of silently completing")
  var forged:=op.export_save();forged["commands"].append({"id":"win","value":"all"});check(not TransformationOperation.new().restore(forged),id+": cannot invent a victory command")
 var main_port:=TransformationOperation.new();main_port.start("markets",all_caps);execute(main_port,ALT["markets"])
 check(main_port.state["reason"].contains("商帮主港")and not main_port.state["reason"].contains("替代港"),"contract acknowledgement names the port that actually accepted the goods")
 var rich:=TransformationOperation.new();rich.start("americas",all_caps);var poor:=TransformationOperation.new();poor.start("americas",{})
 check(rich.state["water"]>poor.state["water"],"clean-water institutions persist into actual ship endurance")
 var invalid:=TransformationOperation.new();invalid.start("steppe");invalid.action("inspect","north");invalid.action("configure","patrol_north:watch");invalid.action("configure","patrol_east:watch")
 check(not invalid.action("launch"),"one patrol cannot occupy both valleys at once")
 var c:=TransformationCampaign.new();var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/seven_campaign.json"));c.start(data);c.enter_chapter(0);c.finish_intro();c.propose("steady");var d: Dictionary=c.state["draft"].duplicate(true);c.confirm(d["id"],d["revision"])
 check(c.state["grain"]==2100 and c.operation_pending(),"formal decree is paid once and creates actual unresolved work")
 c.confirm(d["id"],d["revision"]);check(c.state["grain"]==2100 and c.state["works"].size()==1,"repeated seal creates neither another work nor another charge")
 check(not c.return_to_map()["ok"],"unexecuted formal order cannot advance the world")
 c.act("inspect","ridge")
 for p in BAD["west"]:c.act("configure",p)
 c.act("launch")
 for i in range(3):c.act("advance")
 check(c.operation().state["status"]=="failed" and c.state["grain"]==2100,"real deployment loss does not refund the decree")
 c.retry_operation();check(c.state["grain"]==2040 and c.state["project_expenses"]==60,"a failed deployment costs real60grain for replacement supplies")
 check(not c.retry_operation()["ok"] and c.state["grain"]==2040,"active replacement cannot be charged repeatedly")
 c.act("inspect","bridge");c.act("configure","route:bridge");c.act("configure","escort:yes");c.act("launch")
 for i in range(5):c.act("advance")
 check(c.operation().state["status"]=="won" and c.inherited_capabilities().has("verified_supply"),"human execution creates a reusable institution only after actual success")
 var save:=c.export_save();var reload:=TransformationCampaign.new();check(reload.restore(data,save)and JSON.stringify(reload.state)==JSON.stringify(save),"authored history and all material attempts restore exact real resources")
 var refund:=save.duplicate(true);refund["grain"]+=60;check(not TransformationCampaign.new().restore(data,refund),"replay rejects refunded rescue cost")
 var erased:=save.duplicate(true);erased["works"]={};check(not TransformationCampaign.new().restore(data,erased),"replay rejects erased obligations")
 c.return_to_map();check(c.state["phase"]=="map" and c.world_record().size()==1,"world only advances with its visible built capacity")
 # A fresh full campaign derives each next region's advantages from earned work.
 var full:=TransformationCampaign.new();full.start(data)
 for chapter in range(7):
  full.enter_chapter(chapter);full.finish_intro();full.propose("steady");var draft: Dictionary=full.state["draft"].duplicate(true);full.confirm(draft["id"],draft["revision"])
  var region: String=full.chapter()["id"];full.act("inspect",full.operation().sites()[0])
  for option in SAFE[region]:full.act("configure",option)
  full.act("launch")
  for i in range(10):
   if full.operation().state["status"]!="running":break
   full.act("recall"if full.operation().state.get("await_recall",false)else"advance")
  check(full.operation().state["status"]=="won","earned seven-region transformation: "+region)
  var recovered:=TransformationCampaign.new();check(recovered.restore(data,JSON.parse_string(JSON.stringify(full.export_save()))),"canonical and operational JSON/disk full-run restoration: "+region)
  full.return_to_map()
 check(full.state["phase"]=="ending"and full.state["completed"].size()==7,"distinct operations reach the original ordered ending")
 # Final sovereignty must match the actual order and require a tested stop chain.
 var sovereign:=TransformationOperation.new();sovereign.start("paradox",all_caps)
 sovereign.action("inspect","execute");sovereign.action("configure","right_revoke:ai")
 check(not sovereign.action("launch"),"human charter cannot silently become an irrevocable machine regime")
 sovereign.action("configure","right_revoke:human");sovereign.action("launch")
 for i in range(3):sovereign.action("advance")
 check(sovereign.state["status"]=="running"and sovereign.state["await_recall"],"three alerts do not substitute for a real human stop order")
 sovereign.action("recall");check(sovereign.state["status"]=="won"and sovereign.state["recall_tested"],"local acknowledgement validates the human control boundary")
 var partial:=TransformationOperation.new();partial.start("west");partial.action("inspect","bridge");partial.action("inspect","camp");partial.action("deploy","builders@bridge")
 check(not partial.estimate()["known"] and partial.state["turn"]==0,"unseen ridge cannot enter an omniscient numerical forecast")
 var patrol:=TransformationOperation.new();patrol.start("steppe");patrol.action("inspect","north");patrol.action("deploy","cavalry@camp");patrol.action("launch");patrol.action("advance")
 var lost: int=patrol.state["cargo"];patrol.action("replan");patrol.action("deploy","watch@east");patrol.action("launch");patrol.action("advance")
 check(patrol.state["cargo"]==lost and patrol.state["intercepted"]==1,"reactive patrol adjustment intercepts the next raid without refunding the first loss")
 var pact:=TransformationOperation.new();pact.start("europe",all_caps);execute(pact,["trade:yes","garrison:yes","review:no"])
 check(pact.state["status"]=="won"and pact.state["capability"]=="alliance_network","two-party alliance cannot invent a human review institution that was never promised")
 var loaded_ship:=TransformationOperation.new();loaded_ship.start("americas",all_caps);loaded_ship.action("inspect","trade_wind");loaded_ship.action("deploy","ship@trade_wind");loaded_ship.action("launch");loaded_ship.action("advance");loaded_ship.action("replan")
 check(not loaded_ship.action("configure","sail:light") and loaded_ship.state["cargo"]==160,"mid-ocean changes cannot create or reload cargo")
 var fresh:=TransformationCampaign.new();fresh.start(data);check(TransformationCampaign.new().restore(data,fresh.export_save()),"fresh unopened campaign also restores its exact initial budget")
 for final_id in ["steady","iron","delegate","gold"]:
  var campaign:=campaign_route(data,final_id)
  var expected: String={"steady":"guardian","iron":"tyrant","delegate":"machine","gold":"watcher"}[final_id]
  check(campaign.state["phase"]=="ending"and campaign.state["ending"]["code"]==expected,"material seven-region route reaches authored ending "+expected)
  check(TransformationCampaign.new().restore(data,JSON.parse_string(JSON.stringify(campaign.export_save()))),"material and authored ending both restore through JSON: "+expected)
 var uprising:=campaign_route(data,"uprising")
 check(uprising.state["ending"].get("code","")=="uprising"and uprising.world_record().size()==4,"failed Daze interlude retains four completed real operations before imperial collapse")
 print("Imperial transformation acceptance: %d passed, %d failed"%[passed,failed]);quit(0 if failed==0 else 1)

func inspect_offered(c: TransformationCampaign) -> void:
 for id in c.state["offered"].duplicate():c.inspect(id)
func investigate_campaign(c: TransformationCampaign) -> void:
 c.scan();inspect_offered(c)
 for i in range(4):
  for q in c.chapter()["questions"]:c.ask(q["id"]);inspect_offered(c)
  if c.can_confront():c.confront();c.finish_reversal()
func campaign_route(definition: Dictionary,final_id: String) -> TransformationCampaign:
 var c:=TransformationCampaign.new();c.start(definition)
 for index in range(7):
  if c.mandatory_crisis():
   c.enter_interlude("daze");c.resolve_interlude(1 if final_id=="uprising"else 0)
   if c.state["phase"]=="ending":return c
   c.leave_interlude()
  if final_id=="gold":
   for who in c.available_recruits():c.enter_recruit(who);c.recruit_answer(0);c.recruit_answer(0);c.leave_recruit()
   for hidden in ["penglai","antarctica"]:
    if c.state["hidden"].get(hidden,"")=="available":c.enter_interlude(hidden);c.resolve_interlude(0);c.leave_interlude()
  c.enter_chapter(index);c.finish_intro();investigate_campaign(c)
  var chosen: String=final_id if index==6 else "iron"if final_id=="uprising"else"delegate"if final_id=="delegate"and index<2 else"gold"if c.golden_unlocked()else"steady"
  if not c.propose(chosen).get("ok",false):return c
  var draft: Dictionary=c.state["draft"].duplicate(true);c.confirm(draft["id"],draft["revision"])
  var kind: String=c.chapter()["id"];c.act("inspect",c.operation().sites()[0])
  for value in (ALT[kind]if kind=="paradox"and chosen=="delegate"else SAFE[kind]):c.act("configure",value)
  c.act("launch")
  for i in range(10):
   if c.operation().state["status"]!="running":break
   c.act("recall"if c.operation().state.get("await_recall",false)else"advance")
  if c.operation_pending():return c
  c.return_to_map()
 return c
