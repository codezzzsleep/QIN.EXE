class_name TransformationCampaign
extends SevenCampaignCore
## Canonical story owns decisions; replayed material operations own their execution.
const REINFORCE_COST:=60

func start(definition: Dictionary) -> void:
 super.start(definition)
func _emit() -> void:
 state.get_or_add("works",{});state.get_or_add("project_expenses",0)
 super._emit()

func inherited_capabilities() -> Dictionary:
 var result: Dictionary={}
 for event in state.get("history",[]):
  var work: Dictionary=state.get("works",{}).get(event.get("operation",""),{})
  if work.is_empty():continue
  var op:=TransformationOperation.new()
  if op.restore(work["current"]) and op.state["status"]=="won" and not op.state["capability"].is_empty():result[op.state["capability"]]={"region":event["scene"],"quality":op.state["quality"],"choice":event["choice_id"]}
 return result

func _settle(kind: String,scene_id: String,decree: Dictionary,id: String) -> Dictionary:
 var inherited:=inherited_capabilities()
 var event:=super._settle(kind,scene_id,decree,id)
 if kind=="main":
  var op:=TransformationOperation.new();op.start(scene_id,inherited,decree["id"])
  state.get_or_add("works",{})[id]={"current":op.export_save(),"failures":[],"expense":0}
 return event

func operation() -> TransformationOperation:
 var op:=TransformationOperation.new()
 if not state.get("history",[]).is_empty():
  var work: Dictionary=state.get("works",{}).get(state["history"][-1]["operation"],{})
  if not work.is_empty():op.restore(work["current"])
 return op

func operation_pending() -> bool:
 return state.get("phase","")=="result" and not operation().state.is_empty() and operation().state["status"]!="won"

func act(id: String,value: String="") -> Dictionary:
 if state.get("phase","")!="result":return fail("先正式颁下本关军令，才能执行。")
 var op:=operation()
 if op.state.is_empty() or not op.action(id,value):return fail(op.last_error if not op.last_error.is_empty()else"这一操作尚不能执行。核对现场、人手与当前阶段。")
 state["works"][state["history"][-1]["operation"]]["current"]=op.export_save();_emit();return {"ok":true}

func retry_operation() -> Dictionary:
 if state.get("phase","")!="result":return fail("当前没有待处置的执行现场。")
 var op:=operation()
 if op.state.get("status","")!="failed":return fail("只有实际失利后才能征发补救物资。")
 if state["grain"]<REINFORCE_COST:return fail("国库不足60石。此局此前的选择没有留下足够补救余地。")
 var work: Dictionary=state["works"][state["history"][-1]["operation"]]
 work["failures"].append(work["current"].duplicate(true));work["expense"]+=REINFORCE_COST
 op.start(op.kind,op.capabilities,op.stance);work["current"]=op.export_save()
 state["grain"]-=REINFORCE_COST;state["project_expenses"]=int(state.get("project_expenses",0))+REINFORCE_COST
 _emit();return {"ok":true}

func return_to_map() -> Dictionary:
 if operation_pending():return fail("命令仍未兑现。先完成当前行动或处理实际失利。")
 return super.return_to_map()

func world_record() -> Array:
 var result: Array=[]
 for event in state.get("history",[]):
  if event.get("kind","")!="main":continue
  var w: Dictionary=state.get("works",{}).get(event["operation"],{})
  if w.is_empty():continue
  var op:=TransformationOperation.new();op.restore(w["current"])
  result.append({"region":event["scene"],"capability":op.state.get("capability",""),"quality":op.state.get("quality",0),"reason":op.state.get("reason",""),"changes":op.state.get("changes",{}),"expense":w["expense"],"choice":event["choice_id"]})
 return result

func restore(definition: Dictionary,saved: Dictionary) -> bool:
 if not saved.get("works",{})is Dictionary:return false
 var inherited: Dictionary={};var expenses:=0;var count:=0
 for event in saved.get("history",[]):
  if event.get("kind","")!="main":continue
  count+=1
  var work=saved["works"].get(event.get("operation",""),{})
  if not work is Dictionary or not work.has("current") or not work.has("failures") or not work["failures"]is Array:return false
  if int(work.get("expense",-1))!=work["failures"].size()*REINFORCE_COST:return false
  expenses+=int(work["expense"])
  var attempts: Array=work["failures"].duplicate();attempts.append(work.get("current",{}))
  var last:=TransformationOperation.new()
  for i in range(attempts.size()):
   var op:=TransformationOperation.new()
   if not attempts[i]is Dictionary or not op.restore(attempts[i]):return false
   if op.kind!=event["scene"] or op.stance!=event["choice_id"] or op.capabilities!=inherited:return false
   if i<attempts.size()-1 and op.state["status"]!="failed":return false
   last=op
  if event!=saved["history"][-1] or saved.get("phase","")!="result":
   if last.state["status"]!="won":return false
  if last.state["status"]=="won" and not last.state["capability"].is_empty():inherited[last.state["capability"]]={"region":event["scene"],"quality":last.state["quality"],"choice":event["choice_id"]}
 if count!=saved["works"].size() or expenses!=int(saved.get("project_expenses",0)):return false
 var canonical:=saved.duplicate(true);canonical["grain"]=int(canonical.get("grain",-1))+expenses
 var validator:=SevenCampaignCore.new()
 if not validator.restore(definition,canonical) or int(saved["grain"])<0:return false
 data=definition.duplicate(true);state=saved.duplicate(true);campaign_changed.emit(snapshot());return true
