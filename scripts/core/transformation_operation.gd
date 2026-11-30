class_name TransformationOperation
extends RefCounted
## Deterministic material action, separate from advice and the authored verdict.
var kind:=""
var capabilities: Dictionary={}
var stance:="steady"
var state: Dictionary={}
var commands: Array=[]
var last_error:=""
const KINDS=["west","steppe","markets","monsoon","europe","americas","paradox"]
const TITLES={"west":"让粮真正抵达前营","steppe":"守住粮道与归附的人","markets":"让一份互市契约真正成立","monsoon":"让干净的水抵达营地","europe":"让不同城邦愿意共同签署","americas":"把船与人一起带到新洲","paradox":"决定谁能执行、谁能叫停"}
const EXECUTORS={"west":"蒙毅 · 粮队与工匠","steppe":"乌勒与边军校尉","markets":"沙赫与港口督运","monsoon":"蒙毅与营中医官","europe":"各城具名使节","americas":"远洋校尉","paradox":"具名地方官与2076"}

func start(region: String,inherited: Dictionary={},choice: String="steady") -> void:
 kind=region;capabilities=inherited.duplicate(true);stance=choice;commands=[]
 # JSON stores numbers as floats; capability identity must survive a real disk round trip.
 for value in capabilities.values():
  if value is Dictionary and value.has("quality"):value["quality"]=int(value["quality"])
 state={"kind":kind,"turn":0,"status":"planning","inspected":[],"forecast":false,"plan":{},"log":[],"events":[],"reason":"","quality":0,"capability":"","delivered":0,"people":100,"changes":{},"permission":choice=="delegate","expense":0,"seed":731}
 match kind:
  "west":state.merge({"grain":300,"workers":2,"route":"bridge","bridge":0,"escort":false,"contract":false,"progress":0,"convoys":3})
  "steppe":state.merge({"patrols":{},"reserve":"camp","pledge":false,"cargo":100,"raids":0,"intercepted":0,"families":100})
  "markets":state.merge({"port":"monopoly","price":2,"escort":false,"volume":80,"round":0,"accepted":false,"quote":"商帮按每份九钱报价，含仓储与海路护航。","credit":capabilities.has("verified_supply")})
  "monsoon":state.merge({"source":"river","boil":false,"isolate":false,"drain":"camp","fuel":6,"patients":34,"water":0,"stations":0,"cases":[34],"max_cases":34})
  "europe":state.merge({"autonomy":false,"trade":false,"garrison":true,"review":false,"votes":{},"signed":0,"pressure":0})
  "americas":state.merge({"course":"coast","water":8+(4 if capabilities.has("clean_water")else 0),"cargo":160,"sail":"heavy","stop":false,"leg":0,"position":0,"arrived":false})
  "paradox":state.merge({"rights":{"observe":"ai","advise":"ai","execute":"ai"if choice=="delegate"else"human","revoke":"ai"if choice=="delegate"else"human"},"auditors":capabilities.size(),"incidents":0,"handled":0,"unreviewed":0,"recalled":0,"latency":0,"recall_tested":false,"await_recall":false})

func action(id: String,value: String="") -> bool:
 if state.get("status","") in ["won","failed"]:return false
 var before:=state.duplicate(true)
 last_error=""
 var accepted:=apply(id,value)
 if accepted:commands.append({"id":id,"value":value})
 else:
  if state["log"].size()>before["log"].size():last_error=str(state["log"][-1])
  state=before
 return accepted

func note(text: String) -> void:
 state["log"].append(text)
 if state["log"].size()>12:state["log"].pop_front()

func apply(id: String,value: String) -> bool:
 if id=="deploy":
  var order:=value.split("@",true,1)
  if order.size()!=2 or state["status"]!="planning":return false
  var settings:=deployment(order[0],order[1])
  if settings.is_empty():note("这支人手无法在此执行。先读现场，再决定派谁到哪里。");return false
  for setting in settings:
   if not apply("configure",setting):return false
  note("%s接令：%s → %s。"%[EXECUTORS[kind],tool_name(order[0]),site_name(order[1])]);return true
 if id=="replan":
  if state["status"]!="running" or kind not in ["steppe","monsoon","americas","paradox"] or kind=="paradox" and state["turn"]>=3:return false
  state["status"]="planning";note("前段损失与进展保留。下一段行动前，可以重新部署。");return true
 if id=="delegate":
  if not state["permission"] or state["status"]!="planning":return false
  if state["inspected"].size()<2:note("终端仍需要至少两份现场输入，不能把缺失信息当作事实。");return false
  var plans: Dictionary={"west":["route:bridge","escort:yes"],"steppe":["patrol_north:watch","reserve:east","pledge:yes"],"markets":["port:alternate","price:6","volume:70","escort:yes"],"monsoon":["source:upstream","drain:downstream","isolate:yes"],"europe":["autonomy:yes","trade:yes","review:yes","garrison:no"],"americas":["course:trade_wind","sail:light","stop:yes"],"paradox":["right_execute:ai","right_revoke:ai"]}
  for option in plans[kind]:apply("configure",option)
  note("你授予的地方调度权正在生效：2076已把部署交给执行者，仍须观察实际结果。");return true
 if id=="inspect":
  if value not in sites() or value in state["inspected"]:return false
  state["inspected"].append(value);note(observation(value));return true
 if id=="forecast":
  if state["forecast"]:return false
  state["forecast"]=true;note(prediction());return true
 if id=="configure":
  var parts:=value.split(":",true,1)
  if parts.size()!=2 or not options().has(parts[0]) or parts[1] not in options()[parts[0]]:return false
  if state["status"]!="planning":return false
  var key: String=parts[0];var v: String=parts[1]
  if kind=="americas" and key=="sail":
   if state["turn"]>0:note("船已离港，不能在海上凭空重装货物。仍可调整航线与停靠。");return false
   state["cargo"]=160 if v=="heavy"else 100
  if key in ["escort","contract","pledge","boil","isolate","autonomy","trade","garrison","review","stop"]:state[key]=v=="yes"
  elif key in ["price","volume"]:state[key]=int(v)
  elif key.begins_with("patrol_"):state["patrols"][key.trim_prefix("patrol_")]=v
  elif key.begins_with("right_"):state["rights"][key.trim_prefix("right_")]=v
  else:state[key]=v
  state["plan"][key]=v;note(configuration_label(key,v));return true
 if id=="launch":
  if state["status"]!="planning":return false
  if state["inspected"].is_empty():note("先亲自看一处现场，再让人执行。预测不会代替你观察。");return false
  if state["plan"].is_empty():note("先明确至少一项部署，不能让一串继续按钮替你下令。");return false
  if kind=="steppe" and state["patrols"].values().count("watch")>1:note("只有一支常备巡哨与一支预备骑兵，不能同时常驻两个谷口。");return false
  if kind=="europe" and int(state["autonomy"])+int(state["trade"])+int(state["review"])+int(state["garrison"])>3:note("朝廷只能承担三项长期承诺。请决定哪项权力或驻防可以让出。");return false
  if kind=="paradox":
   if stance=="delegate" and (state["rights"]["execute"]!="ai" or state["rights"]["revoke"]!="ai"):note("这道诏令是永久授权。执行与撤回需交给2076，才是在验证你刚才颁下的制度。");return false
   if stance!="delegate" and state["rights"]["revoke"]!="human":note("人类裁决的诏令必须保留具名停令权。终端可以建议，但不能自行取消人的撤回。");return false
  state["status"]="running";note("命令已交到具名执行者手中。现在推进一段，观察现场。");return true
 if id=="advance" and state["status"]=="running":
  if kind=="paradox" and state["turn"]>=3:return false
  state["turn"]+=1
  match kind:
   "west":tick_west()
   "steppe":tick_steppe()
   "markets":tick_markets()
   "monsoon":tick_monsoon()
   "europe":tick_europe()
   "americas":tick_americas()
   "paradox":tick_paradox()
  return true
 if id=="recall" and kind=="paradox" and state["status"]=="running":
  if state["rights"]["revoke"]!="human":note("撤回权已经交出，人主的停令没有进入执行链。");return false
  if state["recall_tested"] and state["unreviewed"]==0:return false
  state["recall_tested"]=true
  if state["unreviewed"]>0:
   state["recalled"]+=1;state["unreviewed"]-=1;note("具名撤回生效，一条未经核实的征发令被停下。")
  else:note("停令测试生效：地方执行者停止测试征发，原件与回信由人保管。")
  if state["turn"]>=3:resolve_paradox()
  return true
 return false

func tool_name(id: String) -> String:
 return {"builders":"工匠队","guard":"护卫队","merchant":"商队使者","watch":"常备巡哨","cavalry":"预备骑兵","families":"家属护送","intake":"取水工队","drain":"排污工队","medic":"医官与隔离","fuel":"煮水燃料","trade":"通商使者","review":"具名复核","envoy":"自治承诺","garrison":"驻防军","ship":"船队航图","human":"具名人臣","ai":"2076"}.get(id,id)

func deployment(tool: String,site: String) -> Array:
 if site not in sites():return []
 match kind:
  "west":
   if tool=="builders" and site=="bridge":return ["route:bridge"]
   if tool=="merchant" and site=="ridge":return ["route:ridge","contract:yes"]
   if tool=="guard" and site in ["bridge","ridge","camp"]:return ["escort:yes"]
  "steppe":
   if tool=="watch" and site in ["north","east"]:return ["patrol_north:none","patrol_east:none","patrol_"+site+":watch"]
   if tool=="cavalry":return ["reserve:"+site]
   if tool=="families" and site=="camp":return ["pledge:yes"]
  "markets":
   if tool=="merchant" and site in ["monopoly","alternate"]:return ["port:"+site]
   if tool=="guard" and site in ["monopoly","alternate"]:return ["escort:yes"]
  "monsoon":
   if tool=="intake" and site in ["upstream","camp"]:return ["source:"+("upstream"if site=="upstream"else"river")]
   if tool=="drain" and site in ["downstream","camp"]:return ["drain:"+site]
   if tool=="medic" and site=="camp":return ["isolate:yes"]
   if tool=="fuel" and site=="camp":return ["boil:yes"]
  "europe":
   if tool=="trade" and site=="ports":return ["trade:yes"]
   if tool=="review" and site=="senate":return ["review:yes"]
   if tool=="envoy" and site=="senate":return ["autonomy:yes"]
   if tool=="garrison" and site=="legions":return ["garrison:yes"]
  "americas":
   if tool=="ship" and site in ["coast","trade_wind"]:return ["course:"+site]
   if tool=="ship" and site=="island":return ["stop:yes"]
  "paradox":
   if tool in ["human","ai"]:return ["right_"+site+":"+tool]
 return []

func finish(ok: bool,reason: String,quality: int,capability: String="") -> void:
 state["status"]="won" if ok else "failed";state["reason"]=reason;state["quality"]=quality;state["capability"]=capability if ok else "";note(reason)

func tick_west() -> void:
 if state["route"]=="bridge" and state["bridge"]<2:
  state["bridge"]+=1;state["grain"]-=12;state["changes"]["bridge"]=state["bridge"]
  note("工匠补上第一段桥板，粮队在安全岸等待。" if state["bridge"]==1 else "桥板与承重验看完成。下一段才放行粮车。");return
 state["progress"]+=1
 var loss:=8
 if state["route"]=="ridge":loss=9 if state["contract"]else 47
 if not state["escort"] and state["progress"]==2:loss+=38;state["people"]-=12;note("谷口巡哨截住后车。没有护卫先行，粮袋与人都受损。")
 state["grain"]-=loss;state["delivered"]=maxi(0,state["grain"]);state["changes"]["road"]=state["progress"]
 note("粮队前进一段，实存%d份。"%state["grain"])
 if state["progress"]>=3:
  var ok: bool=state["grain"]>=210 and state["people"]>=75
  finish(ok,"前营亲自签收%d份。%s"%[state["grain"],"路与账第一次对得上。"if ok else"签收不足210份，军令尚未兑现。"],2 if state["route"]=="ridge" and state["contract"]else 1,"verified_supply")

func tick_steppe() -> void:
 var wave: int=state["turn"]
 var attacks: Array=["north","east","camp"]
 var at: String=attacks[(wave-1)%3]
 state["raids"]+=1
 var patrol: String=state["patrols"].get(at,"")
 var covered: bool=patrol=="watch" or state["reserve"]==at or capabilities.has("cavalry") and state["pledge"]
 if at=="camp" and state["pledge"]:covered=true;note("被保护的家属主动报来夜袭信号，斥候提前接应。")
 if covered:state["intercepted"]+=1;note("%s夜袭被截住。粮车没有改走惊慌中的岔路。"%site_name(at))
 else:state["cargo"]-=27;state["people"]-=12;note("%s的空档被突破，27份补给被焚。"%site_name(at))
 state["changes"][at]="guarded" if covered else "burned"
 if wave>=3:
  var ok: bool=state["cargo"]>=70 and state["intercepted"]>=2
  finish(ok,"三次夜袭截住%d次，保住%d份补给。%s"%[state["intercepted"],state["cargo"],"归附者愿意具名守望。"if ok and state["pledge"]else"巡防仍由秦军承担。"],2 if state["pledge"]else 1,"cavalry"if state["pledge"]else"patrol_network")

func tick_markets() -> void:
 state["round"]+=1
 var floor_price:=7 if state["port"]=="monopoly" else 5
 if state["escort"]:floor_price-=2
 if capabilities.has("verified_supply"):floor_price-=1
 var capacity:=130 if state["port"]=="monopoly"else 85
 if capabilities.has("cavalry")or capabilities.has("patrol_network"):capacity+=30
 var ok: bool=state["price"]>=floor_price and state["volume"]<=capacity and state["volume"]>=70 and state["price"]*state["volume"]<=900
 if ok:
  state["accepted"]=true;state["delivered"]=state["volume"];state["changes"]["port"]="open";finish(true,"商约已签：%d份，每份%d钱。%s护航，%s开始装货。"%[state["volume"],state["price"],"秦军"if state["escort"]else"商帮",site_name(state["port"])],2 if state["port"]=="alternate"else 1,"trade_network")
 else:
  state["quote"]="对方拒绝：%s"%("报价不足以覆盖运费与风险。"if state["price"]<floor_price else"承诺货量超过承载，或总价超过900钱预算。")
  finish(false,state["quote"]+"这不是一句强硬命令能变出的粮。",0)

func tick_monsoon() -> void:
 var clean: bool=state["source"]=="upstream" and state["drain"]=="downstream"
 if state["boil"] and state["fuel"]>0:state["fuel"]-=1;clean=true
 var spread:=12 if not clean else -7
 if state["isolate"]:spread-=6
 state["patients"]=clampi(state["patients"]+spread,0,100);state["cases"].append(state["patients"]);state["max_cases"]=maxi(state["max_cases"],state["patients"])
 state["water"]+=24 if clean else 0;state["people"]=100-state["patients"];state["changes"]["water"]="clean"if clean else"polluted";state["changes"]["camp"]="isolated"if state["isolate"]else"mixed"
 note("第%d日：新取水%s，发热%d人，剩余燃料%d份。"%[state["turn"],"可饮"if clean else"仍受污染",state["patients"],state["fuel"]])
 if state["patients"]>=75:finish(false,"疫水与混住让营地失去行动能力。改变水源与排污位置，再征发物资才能重做。",0)
 elif state["turn"]>=4:finish(state["patients"]<=14,"四日后发热%d人，清水储量%d份。%s"%[state["patients"],state["water"],"净水与隔离成为可复制的军制。"if state["patients"]<=14 else"好转仍不足以出海。"],2 if clean and state["isolate"]else 1,"clean_water")

func tick_europe() -> void:
 var names: Array=["senate","ports","legions"]
 var who: String=names[mini(state["turn"]-1,2)]
 var yes:=false
 match who:
  "senate":yes=state["autonomy"] and state["review"]
  "ports":yes=state["trade"] and (capabilities.has("trade_network")or not state["garrison"])
  "legions":yes=state["garrison"] or state["review"] and capabilities.has("cavalry")
 state["votes"][who]=yes
 if yes:state["signed"]+=1
 state["changes"][who]="signed"if yes else"refused"
 note("%s%s：%s"%[site_name(who),"签署"if yes else"拒绝",{"senate":"自治与复核必须写进约里。","ports":"贸易承诺要有能兑现的商路。","legions":"驻防或可信的共同安全缺一不可。"}[who]])
 if state["turn"]>=3:finish(state["signed"]>=2,"三方中%d方签署。%s"%[state["signed"],"协议有了能兑现的执行者。"if state["signed"]>=2 else"威压没有形成稳定的共同约束。"],2 if state["signed"]==3 else 1,"civil_review"if state["review"]else"alliance_network")

func tick_americas() -> void:
 state["leg"]+=1
 var consumption:=2 if state["sail"]=="light"else 3
 if capabilities.has("clean_water"):consumption-=1
 state["water"]-=consumption
 var speed:=2 if state["course"]=="trade_wind"else 1
 if state["sail"]=="heavy" and state["leg"]in[2,4]:
  state["cargo"]-=50;state["people"]-=10;note("高载重船在风浪段吃水过深，后舱损失50份货物。")
 if state["stop"] and state["leg"]==2:
  state["water"]+=5+(3 if capabilities.has("trade_network")else 0);note("船队在补给岛停靠，前关的商约开始为远航供水。")
 else:state["position"]+=speed
 state["changes"]["ship"]=state["position"];note("航段%d：已行%d格，淡水%d份，货物%d份。"%[state["leg"],state["position"],state["water"],state["cargo"]])
 if state["water"]<0 or state["water"]==0 and state["position"]<5:finish(false,"淡水先于海岸耗尽。未来航图不能代替船上真正装下的水。",0)
 elif state["position"]>=5:finish(state["cargo"]>=65,"船队抵达新洲，带到%d份货物与%d名可用人手。此前的净水与商路在此兑现。"%[state["cargo"],state["people"]],2 if state["cargo"]>=90 else 1,"ocean_network")
 elif state["leg"]>=7:finish(false,"沿岸试探耗尽了可用航期，必须重新平衡航程与补给。",0)

func tick_paradox() -> void:
 state["incidents"]+=2 if state["rights"]["observe"]=="ai" else 1
 var ai: bool=state["rights"]["execute"]=="ai"
 var oversight: bool=state["rights"]["advise"]=="human" or capabilities.has("civil_review")
 if ai:
  state["handled"]+=2
  if state["turn"]==2 and not oversight:state["unreviewed"]+=1;note("终端越过具名核实，向一处未证实警报直接发出征发令。")
 else:
  state["handled"]+=1
  if state["rights"]["observe"]=="ai" and capabilities.size()<4 and not oversight:state["latency"]+=1
  note("本地具名复核用了时间，但未经证实的警报被留在建议层。")
 state["changes"]["execute"]="ai"if ai else"human"
 if state["turn"]>=3:
  if state["rights"]["revoke"]=="human" and not state["recall_tested"]:
   state["await_recall"]=true;note("三轮警报已经运行。请亲手发出停令，验证人是否真的能叫停执行。")
  else:resolve_paradox()

func resolve_paradox() -> void:
 state["await_recall"]=false
 if state["latency"]>1:finish(false,"本地复核网络尚未建立，连续警报超过了具名人手的处理速度。需要平衡观测、建议分流与执行权。",0)
 elif state["rights"]["execute"]=="ai" and state["rights"]["revoke"]=="ai":finish(true,"永久执行与撤回都归2076。命令更快，人的停令已不再是最终边界。",1,"machine_governance")
 elif state["unreviewed"]>0:finish(false,"有未经复核的执行命令仍在外部生效，停令没有全部抵达。",0)
 else:finish(true,"三轮警报已处理%d项；人类停令已经由地方执行者具名回信。最终权力仍有可验证的边界。"%state["handled"],2,"human_governance")

func options() -> Dictionary:
 match kind:
  "west":return {"route":["bridge","ridge"],"escort":["no","yes"],"contract":["no","yes"]}
  "steppe":return {"patrol_north":["none","watch"],"patrol_east":["none","watch"],"reserve":["camp","north","east"],"pledge":["no","yes"]}
  "markets":return {"port":["monopoly","alternate"],"price":["2","4","6","8"],"volume":["70","90","120"],"escort":["no","yes"]}
  "monsoon":return {"source":["river","upstream"],"drain":["camp","downstream"],"boil":["no","yes"],"isolate":["no","yes"]}
  "europe":return {"autonomy":["no","yes"],"trade":["no","yes"],"garrison":["yes","no"],"review":["no","yes"]}
  "americas":return {"course":["coast","trade_wind"],"sail":["heavy","light"],"stop":["no","yes"]}
  "paradox":return {"right_observe":["ai","human"],"right_advise":["ai","human"],"right_execute":["human","ai"],"right_revoke":["human","ai"]}
 return {}

func sites() -> Array:
 return {"west":["bridge","ridge","camp"],"steppe":["north","east","camp"],"markets":["monopoly","alternate","warehouse"],"monsoon":["upstream","camp","downstream"],"europe":["senate","ports","legions"],"americas":["coast","trade_wind","island"],"paradox":["observe","advise","execute","revoke"]}.get(kind,[])

func site_name(id: String) -> String:
 return {"bridge":"断桥","ridge":"高地商道","camp":"营地","north":"北谷烽燧","east":"东侧粮道","monopoly":"商帮主港","alternate":"替代港","warehouse":"仓储","upstream":"上游取水处","downstream":"下游排污口","senate":"元老院","ports":"港城","legions":"军团","coast":"沿岸航道","trade_wind":"信风航道","island":"补给岛","observe":"观测","advise":"建议","execute":"执行","revoke":"撤回"}.get(id,id)

func observation(id: String) -> String:
 var facts: Dictionary={
 "west":{"bridge":"桥面缺两段。工匠需两轮验修，粮队必须等待。","ridge":"高地道路可走商队。没有商约和熟路者，运输损耗很高。","camp":"前营最低需210份粮。账面的300份，尚有途中损失。"},
 "steppe":{"north":"北谷蹄印新，第一夜可能从这里来。","east":"东侧烽号第二夜换班，巡哨有空档。","camp":"家属在营中。给出可信保护，能换得本地人的预警。"},
 "markets":{"monopoly":"主港承载130份，索价包含自担护航风险。","alternate":"替代港承载85份，运费较低。已有骑兵/巡防可多接30份。","warehouse":"一次至少运70份才能维持前营；低价不能覆盖实际运输成本。"},
 "monsoon":{"upstream":"上游地势高，尚未被军营排污染入。","camp":"发热者仍与健卒同住；现有34人发热。","downstream":"排污若留在营边会回流取水处，煮水还要燃料。"},
 "europe":{"senate":"元老院要自治与具名复核，拒绝无限权力。","ports":"港城要真实商路；空口贸易承诺没有船来。","legions":"军团要驻防，或有可信共同安全的替代。"},
 "americas":{"coast":"沿岸每轮一格，航期更长。","trade_wind":"信风每轮两格；重载船遇浪会损货。","island":"第二段可停靠补水。既有商约可增加可得水量。"},
 "paradox":{"observe":"观测权决定谁收集输入，不等于执行权。","advise":"具名复核能力可以拦下未经验证的建议。","execute":"自动执行更快，也能把未核实数据直接变成征发。","revoke":"必须实际发一条停令，才能验证人主是否仍能撤回。"}}
 return str(facts.get(kind,{}).get(id,"这里还没有可靠的现场记录。"))

func prediction() -> String:
 var source: String="输入：%s。"%"、".join(state["inspected"].map(func(x):return site_name(x)))
 if state["inspected"].is_empty():return "2076：还没有现场输入。只能提供旧知识，不能把未知当作事实。"
 return source+{"west":"可比较修桥的工期与绕行损耗。巡哨风险仍需本地护卫处理。","steppe":"足迹与换班指向北→东的风险窗，营中预警是否可信取决于你给出的保护。","markets":"报价需覆盖港口承载与护航，替代港能削弱独占，但不能承诺超载。","monsoon":"降低接触污染与混住能让发热曲线下降；净水必须实际部署并持续运行。","europe":"三方利益不同，贸易网络和共同复核能让承诺具有兑现能力。","americas":"风带改变速度，载重影响损伤，停靠与既有净水能力决定续航。","paradox":"可模拟执行效率与停令链。我的建议不能替代你决定谁有最终权力。"}.get(kind,"")

func customary_method() -> String:
 return {"west":"秦已有仓储、工匠和征发。按旧图催车省下核查时间，却无法知道桥是否仍能承重；实地验修可靠，但要付等待和口粮。","steppe":"把兵分守各口最稳妥，但现有一支巡哨不能处处常驻。当地人的信号比增派一纸军令更快，保护承诺也必须兑现。","markets":"征发能快取一仓之粮，高价可换现有船运。前者会损害以后开港的意愿，后者持续消耗国库；商人也有承载与护航成本。","monsoon":"秦有医官与取水经验，问题是看不见混水如何回流。逐人救治仍会被新的污染抵消；煮水也不是免费，要一直有燃料。","europe":"驻军可以形成威慑，无法替代城邦履约。三方要求不同，一份强制统一口径的约可能没有共同执行者。","americas":"沿岸航行容易辨路，也更慢。既有船体和淡水储量不会因新海图增加，重载与续航必须共同计算。","paradox":"人类逐份签署能够问责，处理速度有限。终端合并观测更快，但把建议直接变成执行会把未核实数据一起放大。"}.get(kind,"")

func estimate() -> Dictionary:
 if state["inspected"].size()<2:return {"known":false,"text":"只有一处输入。先补足现场，再比较数量预测；未知风险仍然保留。"}
 if state["inspected"].size()<sites().size():return {"known":false,"text":"尚未复核："+"、".join(sites().filter(func(id):return id not in state["inspected"]).map(func(id):return site_name(id)))+"。可以先行动，但我不能替未见的现场担保精确结果。"}
 var trial:=TransformationOperation.new();trial.restore(export_save())
 if trial.state["plan"].is_empty():return {"known":false,"text":"尚未明确部署。请先选择人手、路线或承诺。"}
 if not trial.action("launch"):return {"known":true,"text":"当前部署无法启动："+trial.last_error}
 for i in range(10):
  if trial.state["status"]!="running":break
  if trial.state.get("await_recall",false):trial.action("recall")
  else:trial.action("advance")
 var visibility: String="已观察%d/%d处；未观察区域的风险仍未复核。"%[state["inspected"].size(),sites().size()]
 return {"known":true,"text":"当前部署模拟："+str(trial.state["reason"])+"\n"+visibility,"status":trial.state["status"],"turns":trial.state["turn"],"consequence":trial.state["changes"].duplicate(true)}

func configuration_label(key: String,value: String) -> String:
 return "%s：%s"%[key_name(key),value_name(value)]
func key_name(key: String) -> String:
 return {"route":"粮道","escort":"秦军护航","contract":"与商队订约","patrol_north":"北谷巡哨","patrol_east":"东侧巡哨","reserve":"预备骑兵","pledge":"保护归附者家属","port":"议约港口","price":"每份报价","volume":"合同货量","source":"取水位置","drain":"排污位置","boil":"燃料煮水","isolate":"分营隔离","autonomy":"地方自治","trade":"通商保障","garrison":"秦军驻防","review":"具名共同复核","course":"航线","sail":"载重","stop":"补给岛停靠","right_observe":"观测权","right_advise":"建议权","right_execute":"执行权","right_revoke":"撤回权"}.get(key,key)
func value_name(value: String) -> String:
 return {"yes":"施行","no":"不施行","none":"留空","watch":"部署巡哨","bridge":"修桥通粮","ridge":"商道绕行","camp":"营地","north":"北谷","east":"东侧","monopoly":"商帮主港","alternate":"替代港","river":"军营河段","upstream":"上游","downstream":"下游","coast":"沿岸航道","trade_wind":"信风航道","heavy":"重载","light":"轻载","ai":"2076","human":"具名人臣"}.get(value,value)

func export_save() -> Dictionary:return {"kind":kind,"stance":stance,"capabilities":capabilities.duplicate(true),"commands":commands.duplicate(true)}
func restore(record: Dictionary) -> bool:
 if record.get("kind","")not in KINDS or not record.get("commands",[])is Array or record.get("commands",[]).size()>800 or not record.get("capabilities",{})is Dictionary:return false
 start(record["kind"],record["capabilities"],record.get("stance","steady"))
 for command in record["commands"]:
  if not command is Dictionary or not command.get("id","")is String or not command.get("value","")is String or not action(command.get("id",""),command.get("value","")):return false
 return true
