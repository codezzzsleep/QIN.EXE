class_name LiveCampaignCore
extends SevenCampaignCore
## A sealed decree commits the campaign. Its field orders are real, replayable commands.
var field_data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/expedition_play.json"))["chapters"]
var next_crew: Array=["builders","guard"]

func propose(id: String,revision: int=-1) -> Dictionary:
 state["march_crew"]=next_crew.duplicate()
 return super.propose(id,revision)

func _settle(kind: String,scene_id: String,decree: Dictionary,id: String) -> Dictionary:
 var event:=super._settle(kind,scene_id,decree,id)
 if kind=="main":
  var stage:=ExpeditionMission.new()
  var crew: Array=["guard","builders"] if scene_id=="paradox" else state.get("march_crew",next_crew)
  stage.start(field_data[scene_id],decree["id"],crew)
  state.get_or_add("field_orders",{})[id]={"replay":stage.export_save(),"failures":[],"expense":0}
 return event

func field_mission() -> ExpeditionMission:
 var mission:=ExpeditionMission.new()
 if state.get("history",[]).is_empty():return mission
 var operation: String=state["history"][-1]["operation"]
 var order: Dictionary=state.get("field_orders",{}).get(operation,{})
 if not order.is_empty():mission.restore(field_data[chapter()["id"]],order["replay"])
 return mission

func field_pending() -> bool:
 return state.get("phase","")=="result" and not field_mission().state.is_empty() and field_mission().state["status"]!="won"

func field_act(kind: String,target: String,revision: int=-1) -> Dictionary:
 if not valid_revision(revision) or state.get("phase","")!="result":return fail("只有已盖玺的军令才能调度前线。")
 var mission:=field_mission()
 if mission.state.is_empty() or not mission.act(kind,target):return fail("这道调度无法执行。先核对道路、准备队与时机。")
 state["field_orders"][state["history"][-1]["operation"]]["replay"]=mission.export_save()
 _emit()
 return {"ok":true}

func reinforce(crew: Array,revision: int=-1) -> Dictionary:
 if not valid_revision(revision) or state.get("phase","")!="result":return fail("先核对前线回报。")
 var mission:=field_mission()
 if mission.state.get("status","")!="failed":return fail("当前没有待补救的失利。")
 if int(state["grain"])<75:return fail("国库不足75石，无法再征发一支补给队。可回御座重看此前的决策。")
 var fresh:=ExpeditionMission.new()
 if not fresh.start(field_data[chapter()["id"]],mission.state["stance"],crew):return fail("需要两支不同的准备队。")
 var order: Dictionary=state["field_orders"][state["history"][-1]["operation"]]
 order["failures"].append(mission.export_save());order["expense"]+=75;order["replay"]=fresh.export_save()
 state["grain"]-=75
 _emit()
 return {"ok":true}

func return_to_map() -> Dictionary:
 if field_pending():return fail("这道军令仍在前线。先完成调度，或者处理失利。")
 return super.return_to_map()

func restore(definition: Dictionary,saved_record: Dictionary) -> bool:
 if not saved_record.get("field_orders",{}) is Dictionary:return false
 if saved_record.has("march_crew"):
  var selection= saved_record["march_crew"]
  if not selection is Array or selection.size()!=2 or selection[0]==selection[1]:return false
  for id in selection:
   if id not in ExpeditionMission.KIT:return false
 var canonical:=saved_record.duplicate(true)
 var orders: Dictionary=saved_record.get("field_orders",{})
 var main_orders:=0
 for event in saved_record.get("history",[]):
  if event.get("kind","")=="main":main_orders+=1
 if orders.size()!=main_orders:return false
 var expenses:=0
 for operation in orders:
  var event: Dictionary={}
  for item in saved_record.get("history",[]):
   if item.get("operation","")==operation and item.get("kind","")=="main":event=item
  if event.is_empty():return false
  var order=orders[operation]
  if not order is Dictionary or not order.get("failures",[]) is Array:return false
  var attempts: Array=order["failures"].duplicate();attempts.append(order.get("replay",{}))
  for i in range(attempts.size()):
   var mission:=ExpeditionMission.new()
   if not attempts[i] is Dictionary or attempts[i].get("stance","")!=event.get("choice_id",""):return false
   if not field_data.has(event["scene"]) or not mission.restore(field_data[event["scene"]],attempts[i]):return false
   if i<attempts.size()-1 and mission.state["status"]!="failed":return false
   if operation!=saved_record["history"][-1]["operation"] or saved_record.get("phase","")!="result":
    if i==attempts.size()-1 and mission.state["status"]!="won":return false
  var cost: int=order["failures"].size()*75
  if int(order.get("expense",-1))!=cost:return false
  expenses+=cost
 canonical["grain"]=int(saved_record.get("grain",-1))+expenses
 # The base validates the authored story, nominal costs, permissions and histories.
 var validator:=SevenCampaignCore.new()
 if not validator.restore(definition,canonical):return false
 if int(saved_record.get("grain",-1))<0:return false
 data=definition.duplicate(true);state=saved_record.duplicate(true)
 next_crew=state.get("march_crew",["builders","guard"]).duplicate()
 campaign_changed.emit(snapshot())
 return true
