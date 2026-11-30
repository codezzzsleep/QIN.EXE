class_name ImperialTransformation
extends SevenCampaign
## Canonical character dilemmas and seven different material operations share a world.
var shell: Control
var mode:="title"
var world_view: SubViewport
var board: TransformationBoard
var world_image: TextureRect
var world_container: Control
var selected_site:=""
var focus_age:=0.0
var active_operation:=""
var audio_caption: Label
var demo_step:=0
var demo_active:=false
var latest_notice:=""
var selected_tool:=""
var dragging_tool:=false
var tool_label: Label
var court_movie: ChronicleMovie
var court_movie_region:=""
var video: ChronicleMovie
var site_buttons: Dictionary={}
var opening_page:=0
var scene_picture: TextureRect
var world_origin:=Vector2.ZERO
var last_large_subtitles:=false
const WORLD_RECT:=Rect2(24,222,988,446)
const COURT_ART:="res://assets/transformation/court.jpg"
const CAP_NAMES={"verified_supply":"可信签收网","cavalry":"归附骑兵","patrol_network":"边地巡防","trade_network":"互市航运网","clean_water":"清水转运制","civil_review":"具名地方复核","alliance_network":"地方盟约网","ocean_network":"跨洋补给网","human_governance":"人类守望链","machine_governance":"终端执行网"}
const OP_GOALS={"west":"送达至少210份粮，并保住护送队伍。","steppe":"三夜至少截住两次夜袭，保住70份补给。","markets":"在900钱预算内，让对方接受至少70份真实可运的补给合同。","monsoon":"运行四日，让发热人数降到14人以下，保有可饮水。","europe":"让三方中至少两方愿意签署能兑现的约。","americas":"船队抵达5格外的新洲，货物不少于65份，淡水不断。","paradox":"实际运行三轮警报，验证执行与撤回到底归谁。"}

func _ready() -> void:
 core=TransformationCampaign.new()
 super._ready()
 for node in [title_group,map_group,stage_group,ending_group]:node.hide()
 shell=group(canvas)
 shell.z_index=8
 for node in [overlay,preference_panel,desktop_options,music_controls,toast]:canvas.move_child(node,canvas.get_child_count()-1)
 world_view=SubViewport.new();world_view.name="WorldOfImperialOrders";world_view.size=Vector2i(926,460);world_view.own_world_3d=true;world_view.render_target_update_mode=SubViewport.UPDATE_DISABLED;world_view.msaa_3d=Viewport.MSAA_DISABLED;add_child(world_view)
 board=TransformationBoard.new();world_view.add_child(board)
 get_node("/root/GameConnection").configure_seven("transformation")
 soundtrack.settings_namespace="transformation";soundtrack.read_settings()
 preference_panel.storage_namespace="transformation";preference_panel.read();preference_panel.refresh()
 show_title()

func button(parent: Node,id: String,text: String,pos: Vector2,dimensions: Vector2,action: Callable,primary: bool=false) -> Button:
 var guarded:=func():
  if paused and modal.is_empty() and id not in ["home","pause","music","preferences","settings"]:return
  action.call()
 var value:=super.button(parent,id,text,pos,dimensions,guarded,primary)
 if dimensions.y<51:
  value.add_theme_font_size_override("font_size",16)
  for kind in ["normal","hover","pressed","focus","disabled"]:
   var style:=value.get_theme_stylebox(kind)as StyleBoxFlat
   style.content_margin_top=4;style.content_margin_bottom=4
 value.size=dimensions
 return value

func read_save() -> void:
 saved=read_record("user://transformation_campaign_v1.json","qin.transformation.campaign.v1")
func save_game() -> void:
 saved=core.export_save();saved["presentation"]={"mode":mode,"opening_page":opening_page};write_record("user://transformation_campaign_v1.json","qin.transformation.campaign.v1",saved)
func read_record(path: String,key: String) -> Dictionary:
 var text:=FileAccess.get_file_as_string(path)if FileAccess.file_exists(path)else""
 if OS.has_feature("web"):
  var raw=JavaScriptBridge.eval("localStorage.getItem(%s)||''"%JSON.stringify(key),true)
  if raw is String and not raw.is_empty():text=raw
 var value=JSON.parse_string(text)if not text.is_empty()else{}
 return value if value is Dictionary else{}
func write_record(path: String,key: String,value: Dictionary) -> void:
 var text:=JSON.stringify(value)
 if OS.has_feature("web"):JavaScriptBridge.eval("localStorage.setItem(%s,%s)"%[JSON.stringify(key),JSON.stringify(text)],true)
 var file:=FileAccess.open(path,FileAccess.WRITE)
 if file:file.store_string(text)

func current_court() -> String:
 if view.is_empty():return COURT_ART
 var region: String=core.chapter()["id"]
 var path: String="res://assets/transformation/"+region+".jpg"
 return path if ResourceLoader.exists(path)else COURT_ART

func clear_shell() -> void:
 if not is_instance_valid(shell):return
 if is_instance_valid(video):video.stop()
 clear(shell);world_image=null;audio_caption=null;scene_picture=null;site_buttons.clear()
 if is_instance_valid(world_view):world_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
 latest_notice=""
func header(kicker: String,title: String) -> void:
 panel_at(shell,Vector2.ZERO,BASE,Color("#0d181c"))
 text_at(shell,kicker,Vector2(32,24),Vector2(870,30),17,JADE)
 text_at(shell,title,Vector2(30,66),Vector2(1100,59),32,GOLD)
 button(shell,"home","御座",Vector2(1057,26),Vector2(80,39),show_title)
 button(shell,"music","音乐",Vector2(1145,26),Vector2(80,39),open_music)
 button(shell,"pause","继续"if paused else"暂停",Vector2(1233,26),Vector2(80,39),toggle_pause)
 button(shell,"preferences","设置",Vector2(1320,26),Vector2(88,39),open_settings)
func paragraph(text: String,at: Vector2,size_value: Vector2,font_size: int=22,color: Color=TEXT) -> Label:
 var label:=text_at(shell,text,at,size_value,font_size,color);label.size=size_value;label.clip_text=true;return label

func show_title() -> void:
 if not is_instance_valid(shell):return
 cancel_reply();voice.stop();paused=false;modal="";overlay.hide();mode="title";clear_shell()
 for n in [title_group,map_group,stage_group,ending_group]:n.hide()
 image_at(shell,current_court(),Vector2.ZERO,BASE)
 panel_at(shell,Vector2.ZERO,Vector2(735,810),Color(.025,.045,.05,.91))
 paragraph("大 秦 · 2 0 7 6",Vector2(65,99),Vector2(620,51),27,JADE)
 paragraph("未来给你一双眼。\n天下仍须你亲手改变。",Vector2(60,196),Vector2(650,160),43,GOLD)
 paragraph("你是已经统一六国的嬴政。\n2076可以分析道路、疫水和人的承诺。\n但它不能凭空造粮，也不能替你决定谁掌权。",Vector2(65,390),Vector2(600,151),23)
 button(shell,"new","开启新的天下 →",Vector2(65,590),Vector2(570,64),new_game,true)
 button(shell,"resume","继续朕的天下",Vector2(65,674),Vector2(275,51),resume_game).disabled=saved.is_empty()
 button(shell,"demo","看一次如何改变现场",Vector2(357,674),Vector2(278,51),show_demo)
 paragraph("统一之后：查明局势，组织人手，把未来的知识变成真正的路与制度。",Vector2(65,747),Vector2(620,43),17,JADE)
 button(shell,"conquest","⚔ 征服世界（疯狂水世界风格新模式）",Vector2(65,799),Vector2(570,45),_launch_conquest)
func new_game() -> void:
 soundtrack.unlock();voice.stop();opening_page=0;(core as TransformationCampaign).start(data);show_opening()
func _launch_conquest() -> void:
 get_tree().change_scene_to_file("res://scenes/conquest/conquest_main.tscn")
func resume_game() -> void:
 if saved.is_empty():new_game();return
 soundtrack.unlock()
 var presentation: Dictionary=saved.get("presentation",{}).duplicate(true)
 if not core.restore(data,saved):notify("这份进度未通过实际行动与费用核对，旧记录保留。");return
 if presentation.get("mode","")=="opening":opening_page=int(presentation.get("opening_page",0));show_opening()
 else:render()
func show_opening() -> void:
 mode="opening";clear_shell()
 var all: Array=[
  {"title":"六国归一，天下仍有未达的地方。","time":"公元前221年 · 咸阳 / 背景引入 1/3","clip":"unified","poster":"res://assets/expedition/unified_qin.jpg","actor":"meng","text":"六国的旗帜相继落下。你，嬴政，终于成为天下的始皇帝。可山河之外，还有你从未抵达的土地。","hint":"你已经拥有秦的军队、工匠和行政。接下来的难题，是让命令真正穿过山河。"},
  {"title":"一位来自2076的客人，站到了你的影子里。","time":"六国统一之后 · 架空历史由此开始 / 背景引入 2/3","clip":"","poster":COURT_ART,"actor":"terminal","text":"始皇帝，我来自二〇七六年。我能帮你寻找奏报之外的线索，计算远征的道路。但相信谁，把权力交给谁，仍要由你决定。","hint":"2076是未来分析终端。它读得到的，是你找到的原件与近场信息；它不能凭空变出粮、桥与人。"},
  {"title":"三百石，三日夺关？先让粮真正抵达。","time":"始皇三十八年 · 春 / 第一份奏报 3/3","clip":"broken_road","poster":"res://assets/expedition/yumen_bridge.jpg","actor":"meng","text":"报——西征少将赵明，殿外候旨。他要三百石粮，三日夺关。先听他说完，再问一句：九成送达，凭谁的实测？","hint":"第一目标：弄清旧图与实收的差别；再组织粮队，送达至少210份粮。修桥或商道，办法由你决定。"}]
 opening_page=clampi(opening_page,0,2);var beat: Dictionary=all[opening_page]
 header(beat["time"],beat["title"])
 video=ChronicleMovie.new();video.position=Vector2(30,145);video.size=Vector2(1380,423);shell.add_child(video);video.open(beat["clip"],beat["poster"])
 paragraph(beat["text"],Vector2(48,590),Vector2(1346,89),24)
 paragraph(beat["hint"],Vector2(48,687),Vector2(1346,47),19,JADE)
 play_line(beat)
 button(shell,"opening_skip","直赴玉门 · 跳过前情",Vector2(31,748),Vector2(443,47),func():begin_chapter(0))
 button(shell,"opening_enter","接下第一份奏报 →"if opening_page==2 else"继续这段前情 →",Vector2(493,748),Vector2(917,47),func():if opening_page<2:opening_page+=1;show_opening()
 else:begin_chapter(0),true)
 save_game()
func show_demo() -> void:
 active_operation=""
 mode="demo";clear_shell();header("操作示范 / 只演示，不扣粮、不授予凭据","先看现场，再部署，最后观察变化。")
 var op:=TransformationOperation.new();op.start("west");op.action("inspect","bridge");op.action("configure","route:bridge");op.action("configure","escort:yes");op.action("launch")
 attach_world();board.select_region(op);demo_step=0;demo_active=true;focus_age=0
 paragraph("① 点断桥，看到缺口与工期。\n② 让工匠先修桥，护卫保住谷口。\n③ 推进时间：桥板补齐后，粮车才真的过河。",Vector2(1040,213),Vector2(365,240),24)
 paragraph("你不会靠反复按“继续”过关。每一项部署都改变现场，也留下代价。",Vector2(1040,485),Vector2(365,142),22,JADE)
 button(shell,"demo_back","开始第一份奏报 →"if view.get("completed",[]).is_empty()and view.get("phase","")=="map"else"回到御座"if view.is_empty()else"回到朕的天下 →",Vector2(31,710),Vector2(1377,65),func():demo_active=false;if view.is_empty():show_title()
 elif view["phase"]=="map"and view["completed"].is_empty():begin_chapter(0)
 else:render(),true)

func on_change(value: Dictionary) -> void:
 view=value.duplicate(true)
 selected_companion=str(view.get("companion",""))
 if last_phase!=str(view["phase"]):phase_age=0;last_phase=str(view["phase"])
 if view["phase"] not in ["audience","interlude"]:
  modal="";seal_holding=false
  if is_instance_valid(overlay):overlay.hide()
 if is_instance_valid(shell):
  render()
  if modal in ["decree","hidden_decree"]:render_decree()
 save_game()

func render() -> void:
 if not is_instance_valid(shell)or view.is_empty():return
 if view["phase"]=="ending":show_ending();return
 if view["phase"]=="map":show_world();return
 if view["phase"]=="result":show_operation();return
 if view["phase"]in["recruit","recruit_result","interlude","interlude_result"]:show_optional();return
 show_court()
func begin_chapter(index: int) -> void:
 demo_active=false;voice.stop();perform(core.enter_chapter(index,selected_companion,int(view["revision"])))
func show_world() -> void:
 mode="world";clear_shell();var count: int=view["completed"].size()
 header("你的天下 / 已兑现%d道军令 / 国库%d石"%[count,view["grain"]],"你建立的东西，会跟着下一道军令走。")
 attach_world();board.show_empire((core as TransformationCampaign).world_record(),count)
 build_world_targets(count)
 var record: Array=(core as TransformationCampaign).world_record();var text:="第一份奏报正在等你。\n秦已有军队与工匠，尚缺可靠的远征签收网络。"
 if not record.is_empty():
  text="最近改变的现场\n\n"
  for entry in record.slice(maxi(0,record.size()-1)):
   text+=str(data["chapters"][TransformationOperation.KINDS.find(entry["region"])]["region"])+"\n"+CAP_NAMES.get(entry["capability"],"现场已处置")+"\n"+entry["reason"]+"\n\n"
 paragraph(text,Vector2(1040,178),Vector2(365,290),19)
 var row:=0
 for id in ["daze","penglai","antarctica"]:
  if view["hidden"].get(id,"")!="available":continue
  var hidden: String=id;button(shell,"hidden:"+hidden,data["interludes"][hidden]["title"],Vector2(1040,484+row*58),Vector2(365,49),func():perform(core.enter_interlude(hidden)),hidden=="daze");row+=1
 if count<7:button(shell,"chapter:"+str(count),"继续主线 · "+data["chapters"][count]["region"],Vector2(29,683),Vector2(1380,54),func():begin_chapter(count),true).disabled=core.mandatory_crisis()
 button(shell,"camp","招贤 / 选择随行名臣",Vector2(29,748),Vector2(681,48),open_camp)
 button(shell,"world_record","回顾已建的制度与能力",Vector2(729,748),Vector2(680,48),show_capabilities)
func build_world_targets(count: int) -> void:
 var offsets: Array=[Vector2(45,35),Vector2(38,-65),Vector2(-190,65),Vector2(38,60),Vector2(-190,-60),Vector2(-85,-45),Vector2(-170,45)]
 for i in range(7):
  var id:=str(i);var index:=i
  var b:=button(shell,"world_site:"+id,data["chapters"][i]["region"]+(" · 已建"if i<count else" · 当前"if i==count else" · 未达"),Vector2.ZERO,Vector2(204,35),func():if index==count and count<7:begin_chapter(index)
  else:show_capabilities(),i==count)
  b.add_theme_font_size_override("font_size",14);b.set_meta("map_offset",offsets[i]);site_buttons[id]=b
 update_targets()
func show_capabilities() -> void:
 show_modal("capabilities");panel_at(modal_panel,Vector2(110,70),Vector2(1220,670))
 text_at(modal_panel,"你亲手建立的天下",Vector2(150,110),Vector2(1130,49),30,GOLD)
 var scroll:=ScrollContainer.new();scroll.position=Vector2(151,186);scroll.size=Vector2(1130,450);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;modal_panel.add_child(scroll)
 var body:=""
 for entry in (core as TransformationCampaign).world_record():body+=CAP_NAMES.get(entry["capability"],"尚未完成")+" · "+entry["region"]+"\n"+entry["reason"]+"\n补救额外征粮%d石\n\n"%entry["expense"]
 if body.is_empty():body="还没有兑现的远征军令。先完成第一道粮运。"
 var label:=text_at(scroll,body,Vector2.ZERO,Vector2(1090,0),23);label.custom_minimum_size.x=1090
 button(modal_panel,"close_modal","回到天下",Vector2(150,665),Vector2(1130,49),close_modal,true)

func show_court() -> void:
 mode="court";clear_shell();var chapter:=core.chapter();var phase: String=view["phase"]
 if not is_instance_valid(court_movie):
  court_movie=ChronicleMovie.new();court_movie.position=Vector2(0,100);court_movie.size=Vector2(1010,568);court_movie.z_index=7;canvas.add_child(court_movie)
 court_movie.show()
 var clip: String="court_"+chapter["id"]
 if not FileAccess.file_exists("res://assets/chronicle/"+clip+".ogv"):clip=""
 if court_movie_region!=chapter["id"] or court_movie.clip.is_empty() and not clip.is_empty():
  court_movie_region=chapter["id"];court_movie.open(clip,current_court())
 panel_at(shell,Vector2.ZERO,Vector2(1440,100),Color("#0b161a"))
 paragraph(chapter["time"]+" / "+chapter["region"],Vector2(28,15),Vector2(1030,25),16,JADE)
 paragraph(TransformationOperation.TITLES[chapter["id"]],Vector2(26,48),Vector2(1040,49),29,GOLD)
 for i in range(3):
  button(shell,["home","music","preferences"][i],["御座","音乐","设置"][i],Vector2(1120+i*100,27),Vector2(90,39),[show_title,open_music,open_settings][i])
 panel_at(shell,Vector2(1010,100),Vector2(430,575),Color("#101e22"))
 paragraph("朕要改变的事",Vector2(1040,120),Vector2(365,28),17,GOLD)
 paragraph(OP_GOALS[chapter["id"]],Vector2(1040,158),Vector2(365,76),21,JADE)
 panel_at(shell,Vector2(27,675),Vector2(1386,62),Color(.025,.045,.05,.96))
 var line: Dictionary=view["dialogue"][-1]if not view["dialogue"].is_empty()else chapter["opening"]
 paragraph(data["characters"].get(line["actor"],{}).get("name",line["actor"]),Vector2(43,686),Vector2(155,28),19,GOLD)
 var speech:=ScrollContainer.new();speech.position=Vector2(208,681);speech.size=Vector2(1180,49);speech.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;shell.add_child(speech)
 var spoken:=text_at(speech,line["text"],Vector2.ZERO,Vector2(1150,0),25 if preference_panel.large_subtitles else 20);spoken.custom_minimum_size.x=1150
 play_line(line)
 if phase in ["intro","reversal"]:
  paragraph(chapter_cause(chapter["id"])if phase=="intro"else"当事人的回答已留下。原件和实际部署，仍然需要你亲自核对。",Vector2(1040,279),Vector2(365,232),21)
  button(shell,"continue_court","开始御前质询 →"if phase=="intro"else"继续追问与决断 →",Vector2(1036,547),Vector2(374,67),func():if phase=="intro":perform(core.finish_intro())
  else:perform(core.finish_reversal()),true)
  button(shell,"demo","重看如何亲手改变现场",Vector2(27,750),Vector2(1382,48),show_demo)
  return
 for i in range(chapter["questions"].size()):
  var q: Dictionary=chapter["questions"][i];var qid: String=q["id"]
  var b:=button(shell,"question:"+qid,("再问 · "if qid in view["asked"]else"")+q["label"],Vector2(1036,249+i*62),Vector2(374,54),func():perform(core.ask(qid,int(view["revision"]))))
  b.add_theme_font_size_override("font_size",16)
  for required in q.get("requires",[]):
   if required not in view["known"]:b.disabled=true
  if q.get("after_reversal",false)and not view["reversal"]:b.disabled=true
 var unread: Array=[]
 for proof in view["offered"]:
  if proof not in view["known"]:unread.append(proof)
 if not unread.is_empty():paragraph("呈到你面前的原件",Vector2(1040,453),Vector2(365,27),17,GOLD)
 for i in range(mini(unread.size(),3)):
  var id: String=unread[i];var b:=button(shell,"proof:"+id,"展开 · "+chapter["evidence"][id]["title"],Vector2(1036,490+i*51),Vector2(374,44),func():open_proof(id),true);b.add_theme_font_size_override("font_size",16)
 button(shell,"words","亲自开口",Vector2(26,750),Vector2(163,48),open_words)
 button(shell,"scan","2076视界",Vector2(201,750),Vector2(163,48),func():perform(core.scan(int(view["revision"])))).disabled=view["scans"].has(chapter["id"])
 button(shell,"evidence","原件与举证",Vector2(376,750),Vector2(185,48),open_evidence)
 button(shell,"confront","当面质询",Vector2(573,750),Vector2(185,48),func():perform(core.confront(int(view["revision"]),"firm"))).disabled=not core.can_confront()
 button(shell,"companion","名臣进言",Vector2(770,750),Vector2(163,48),func():perform(core.consult_companion(int(view["revision"])))).disabled=view["companion"].is_empty()or view["companion_used"]
 button(shell,"decree","展诏 · 选择要兑现的办法 →",Vector2(945,750),Vector2(466,48),open_decree,true)
 if chapter["id"]=="paradox":button(shell,"council","听在场名臣议权",Vector2(1036,638),Vector2(374,33),open_council)

func chapter_cause(id: String) -> String:
 return {"west":"统一六国以后，秦的征发体系走到陌生的远路。赵明凭旧图催军，实收簿却只有132份。先问清差额，再让粮抵达。","steppe":"西域粮路已经留下可靠签收。下一段经过草原，粮车的位置清楚了，夜里谁来袭、谁肯示警，仍要你决定怎样守。","markets":"守住边地以后，军队走到港口。秦的护航与签收有了价值，商人的船、仓与风险也是真实的。怎样让双方肯履约？","monsoon":"商路让补给穿过海港，也让人群和疫水连在一起。现在要把运输能力变成清水与隔离，才能为更远航程留下船和人。","europe":"清水和商运让驻军能够久留。可是长久的秩序要靠各方愿意执行的约；三方利益不同，刀兵无法替你写出共同承诺。","americas":"商路、清水与共同守望已经建立。现在把这些优势装上同一艘船：风带、载重与淡水会共同决定能否抵达新洲。","paradox":"天下网络已由你亲手建起。青铜台上的光纹，是2076要接管的权限链。它确实更快；最后要验证的是，人是否仍能叫停。"}.get(id,"")

func play_line(line: Dictionary) -> void:
 var signature: String=line["actor"]+"|"+line["text"]
 if signature!=line_signature:line_signature=signature;voice.say(line["actor"],line["text"])
func open_words() -> void:
 super.open_words()
 var draft:=read_record("user://transformation_words_v1.json","qin.transformation.words.v1")
 if draft.get("run","")==view.get("run","") and int(draft.get("chapter",-1))==int(view["chapter"]):free_words.text=str(draft.get("text",""))
 free_words.text_changed.connect(func(text: String):write_record("user://transformation_words_v1.json","qin.transformation.words.v1",{"run":view["run"],"chapter":view["chapter"],"text":text}))
func submit_words() -> void:
 if free_words.text.strip_edges().is_empty():return
 write_record("user://transformation_words_v1.json","qin.transformation.words.v1",{})
 super.submit_words()
func apply_preferences() -> void:
 super.apply_preferences()
 if is_instance_valid(shell) and last_large_subtitles!=preference_panel.large_subtitles:
  last_large_subtitles=preference_panel.large_subtitles
  if not view.is_empty():render()
func open_proof(id: String) -> void:
 modal_payload=id;show_modal("proof");var proof: Dictionary=core.chapter()["evidence"][id]
 panel_at(modal_panel,Vector2(115,145),Vector2(1210,536),Color("#d5c19b"))
 text_at(modal_panel,proof["title"],Vector2(151,174),Vector2(1127,62),32,Color("#342b21"))
 text_at(modal_panel,proof["source"],Vector2(151,255),Vector2(1120,49),19,Color("#66513b"))
 var body:=text_at(modal_panel,proof["text"],Vector2(151,333),Vector2(1120,200),28,Color("#342b21"));body.size=Vector2(1120,200)
 button(modal_panel,"accept_proof","把这份原件留在案中",Vector2(469,704),Vector2(854,61),func():var id_copy:=modal_payload;close_modal();perform(core.inspect(id_copy,int(view["revision"]))),true)
 button(modal_panel,"close_modal","合上，尚不采信",Vector2(115,704),Vector2(327,61),close_modal)
func attach_world() -> void:
 world_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 world_view.size=Vector2i(WORLD_RECT.size)
 world_image=TextureRect.new();world_image.texture=world_view.get_texture();world_image.position=WORLD_RECT.position;world_image.size=WORLD_RECT.size;world_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;world_image.mouse_filter=Control.MOUSE_FILTER_STOP;shell.add_child(world_image);world_image.gui_input.connect(world_input)
func select_site(id: String) -> void:
 if mode=="world":
  if int(id)==view["completed"].size():begin_chapter(int(id))
  return
 if mode!="operation":return
 if not selected_tool.is_empty():deploy_tool(selected_tool,id);return
 selected_site=id
 var op: TransformationOperation=(core as TransformationCampaign).operation()
 if id not in op.state["inspected"]:perform((core as TransformationCampaign).act("inspect",id))
 else:show_operation()
func world_input(event: InputEvent) -> void:
 if paused or not modal.is_empty():return
 if event is InputEventMouseButton and event.pressed:
  if event.button_index==MOUSE_BUTTON_LEFT:
   var id:=board.pick(event.position)
   if not id.is_empty():select_site(id)
  elif event.button_index==MOUSE_BUTTON_WHEEL_UP:board.distance=maxf(9.5,board.distance-1);board.update_camera()
  elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:board.distance=minf(23,board.distance+1);board.update_camera()
 if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:board.orbit+=event.relative.x*.006;board.update_camera()

func show_operation() -> void:
 mode="operation";clear_shell();var op: TransformationOperation=(core as TransformationCampaign).operation();var chapter:=core.chapter()
 header("第%d/7道军令 / %s / 国库%d石 / 现场第%d轮"%[int(view["chapter"])+1,chapter["region"],view["grain"],op.state["turn"]],TransformationOperation.TITLES[op.kind])
 paragraph(OP_GOALS[op.kind],Vector2(32,124),Vector2(980,37),20,JADE)
 attach_world()
 if active_operation!=view["history"][-1]["operation"]or board.current==null or board.world_mode:
  active_operation=view["history"][-1]["operation"];selected_site="";selected_tool="";board.select_region(op)
 else:board.refresh(op)
 board.highlight(selected_site)
 panel_at(shell,Vector2(1028,166),Vector2(384,508),Color("#132227"))
 if op.state["status"]=="planning":
  draw_tools(op)
  if selected_site.is_empty():
   paragraph("点一处现场，先看它怎样运作。",Vector2(1046,184),Vector2(346,72),23,GOLD)
   paragraph("拖动上方人手到地点；也可先点人手，再点地点。

右键拖动转动沙盘，滚轮放大。",Vector2(1046,277),Vector2(346,152),20)
  else:
   paragraph(op.site_name(selected_site),Vector2(1046,181),Vector2(346,40),26,GOLD)
   paragraph(op.observation(selected_site),Vector2(1046,232),Vector2(346,112),20)
   var row:=0
   for tool in tools_for(op.kind):
    if op.deployment(tool,selected_site).is_empty():continue
    var id: String=tool
    var b:=button(shell,"deploy:"+id,"派"+op.tool_name(id)+"到这里",Vector2(1046,355+row*44),Vector2(346,38),func():deploy_tool(id,selected_site));b.add_theme_font_size_override("font_size",16);row+=1
  button(shell,"details","调整部署细节 / 收回人手",Vector2(1046,520),Vector2(346,39),open_plan_details)
  button(shell,"forecast","2076 · 对照旧法与当前预测",Vector2(1046,568),Vector2(346,39),show_prediction)
  button(shell,"launch","交给执行者 · 开始行动 →",Vector2(1046,616),Vector2(346,47),func():perform((core as TransformationCampaign).act("launch")),true).disabled=op.state["inspected"].is_empty()or op.state["plan"].is_empty()
 elif op.state["status"]=="running":
  paragraph("正在执行 · "+TransformationOperation.EXECUTORS[op.kind],Vector2(1046,181),Vector2(346,62),20,GOLD)
  paragraph(stats(op),Vector2(1046,265),Vector2(346,225),23)
  if op.kind in ["steppe","monsoon","americas","paradox"] and not op.state.get("await_recall",false):button(shell,"replan","保留当前进展 · 调整下一段部署",Vector2(1046,510),Vector2(346,43),func():perform((core as TransformationCampaign).act("replan")))
  if op.kind=="paradox":button(shell,"recall","亲手发出停令 · 核验撤回链",Vector2(1046,563),Vector2(346,43),func():perform((core as TransformationCampaign).act("recall")),op.state.get("await_recall",false))
  button(shell,"advance","推进一段 · 看现场变化 →",Vector2(1046,616),Vector2(346,47),func():perform((core as TransformationCampaign).act("advance")),true).disabled=op.state.get("await_recall",false)
 else:
  paragraph("已经改变了现场"if op.state["status"]=="won"else"这道命令没有兑现",Vector2(1046,186),Vector2(346,62),26,GOLD)
  paragraph(op.state["reason"],Vector2(1046,272),Vector2(346,205),22)
  if op.state["status"]=="won":button(shell,"report","带着这一变化继续天下 →",Vector2(1046,594),Vector2(346,65),func():perform(core.return_to_map()),true)
  else:button(shell,"retry","另征60石 · 带着教训重做",Vector2(1046,594),Vector2(346,65),func():active_operation="";perform((core as TransformationCampaign).retry_operation()),true).disabled=view["grain"]<60
  paragraph("留下："+CAP_NAMES.get(op.state["capability"],"本次损失与失败的记录"),Vector2(1046,501),Vector2(346,68),19,JADE)
 var summary:=deployment_summary(op)
 paragraph(summary,Vector2(33,681),Vector2(1370,28),17,JADE)
 panel_at(shell,Vector2(24,719),Vector2(1388,78),Color("#17272a"))
 var log: String="先点地点，看见原有条件。预测不会替你完成部署。"
 if not op.state["log"].is_empty():log="\n".join(op.state["log"].slice(maxi(0,op.state["log"].size()-2)))
 paragraph(log,Vector2(39,728),Vector2(1350,63),18)
 button(shell,"order_record","诏令与案卷",Vector2(857,26),Vector2(187,39),show_order_record)
 if op.state["permission"] and op.state["status"]=="planning":button(shell,"automate","已授权 · 2076自动部署",Vector2(1045,119),Vector2(364,35),func():perform((core as TransformationCampaign).act("delegate")))
 if not selected_tool.is_empty():paragraph("手中："+op.tool_name(selected_tool)+" · 点地点部署；Esc收回",Vector2(35,193),Vector2(970,25),16,GOLD)
 build_site_targets(op)

func deployment_summary(op: TransformationOperation) -> String:
 var parts: Array[String]=[]
 for key in op.options():
  var value: String=op.state["plan"].get(key,"")
  if value.is_empty():continue
  parts.append(op.configuration_label(key,value))
 return "已部署："+" / ".join(parts)if not parts.is_empty()else"人手尚未接令。先点现场，再派人手或商谈承诺。"
func tools_for(kind: String) -> Array:
 return {"west":["builders","guard","merchant"],"steppe":["watch","cavalry","families"],"markets":["merchant","guard"],"monsoon":["intake","drain","medic","fuel"],"europe":["envoy","trade","review","garrison"],"americas":["ship"],"paradox":["human","ai"]}.get(kind,[])
func tool_name(id: String) -> String:
 return TransformationOperation.new().tool_name(id)
func draw_tools(op: TransformationOperation) -> void:
 var available:=tools_for(op.kind)
 for i in range(available.size()):
  var id: String=available[i];var width:=minf(310,970.0/available.size())
  var b:=button(shell,"tool:"+id,op.tool_name(id)+" · 拖动部署",Vector2(31+i*width,171),Vector2(width-11,39),func():selected_tool=id;show_operation(),id==selected_tool)
  b.add_theme_font_size_override("font_size",15)
  b.button_down.connect(func():if not paused:selected_tool=id;dragging_tool=true)
func deploy_tool(tool: String,site: String) -> void:
 if paused or not modal.is_empty():return
 selected_site=site
 var result: Dictionary=(core as TransformationCampaign).act("deploy",tool+"@"+site)
 if result.get("ok",false):selected_tool="";dragging_tool=false;show_operation()
 else:perform(result)
func build_site_targets(op: TransformationOperation) -> void:
 for id in board.sites:
  var site: String=id
  var b:=button(shell,"site:"+site,op.site_name(site)+( " · 已察"if site in op.state["inspected"]else" · 察看"),Vector2.ZERO,Vector2(132 if op.kind=="paradox"else 181,34),func():select_site(site),site==selected_site)
  b.add_theme_font_size_override("font_size",15);site_buttons[site]=b
 for caption in board.captions.values():caption.visible=false
 update_targets()
func update_targets() -> void:
 if not is_instance_valid(world_image):return
 for id in site_buttons:
  var b: Button=site_buttons[id]
  if not is_instance_valid(b):continue
  var p: Vector2=board.camera.unproject_position(board.sites[id]+Vector3(0,2.0,0))
  var offset: Vector2=b.get_meta("map_offset",{"bridge":Vector2(-153,-25),"camp":Vector2(30,-47),"ridge":Vector2(-190,-40),"north":Vector2(-90,-47),"east":Vector2(-90,-47)}.get(id,Vector2(-b.size.x/2,-35)))
  b.position=WORLD_RECT.position+p+offset
  b.position.x=clampf(b.position.x,WORLD_RECT.position.x,WORLD_RECT.end.x-b.size.x)
  b.position.y=clampf(b.position.y,WORLD_RECT.position.y,WORLD_RECT.end.y-b.size.y)
func open_plan_details() -> void:
 var op: TransformationOperation=(core as TransformationCampaign).operation();show_modal("plan")
 panel_at(modal_panel,Vector2(115,86),Vector2(1210,640))
 text_at(modal_panel,"部署细节 / 每项改变都会留在现场",Vector2(152,117),Vector2(1120,48),28,GOLD)
 var row:=0
 for key in op.options():
  var k: String=key;var current: String=op.state["plan"].get(k,"")
  if current.is_empty():
   if k.begins_with("right_"):current=op.state["rights"][k.trim_prefix("right_")]
   elif k.begins_with("patrol_"):current=op.state["patrols"].get(k.trim_prefix("patrol_"),"none")
   elif op.state[k]is bool:current="yes"if op.state[k]else"no"
   else:current=str(op.state[k])
  text_at(modal_panel,op.key_name(k),Vector2(153,195+row*87),Vector2(260,40),21,TEXT)
  var values: Array=op.options()[k]
  for i in range(values.size()):
   var v: String=values[i];var b:=button(modal_panel,"configure:"+k+":"+v,op.value_name(v),Vector2(428+i*209,187+row*87),Vector2(196,52),func():close_modal();perform((core as TransformationCampaign).act("configure",k+":"+v));open_plan_details(),current==v);b.add_theme_font_size_override("font_size",18)
  row+=1
 button(modal_panel,"close_modal","回现场，观察部署 →",Vector2(153,650),Vector2(1123,51),close_modal,true)
func show_order_record() -> void:
 show_modal("order_record");panel_at(modal_panel,Vector2(150,98),Vector2(1140,613))
 var event: Dictionary=view["history"][-1]
 text_at(modal_panel,"已颁军令 · "+event["choice"],Vector2(190,135),Vector2(1057,58),28,GOLD)
 var scroll:=ScrollContainer.new();scroll.position=Vector2(190,220);scroll.size=Vector2(1050,380);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;modal_panel.add_child(scroll)
 var text: String="已付国库：%d石（只结算一次）\n具名执行：%s\n\n"%[event["cost"],TransformationOperation.EXECUTORS[core.chapter()["id"]]]
 for id in view["known"]:
  var proof: Dictionary=core.chapter()["evidence"][id];text+=proof["title"]+" / "+proof["source"]+"\n"+proof["text"]+"\n\n"
 var label:=text_at(scroll,text,Vector2.ZERO,Vector2(1010,0),23);label.custom_minimum_size.x=1010
 button(modal_panel,"close_modal","回到执行现场",Vector2(190,638),Vector2(1060,50),close_modal,true)

func show_prediction() -> void:
 var op: TransformationOperation=(core as TransformationCampaign).operation()
 if not op.state["forecast"]:(core as TransformationCampaign).act("forecast")
 op=(core as TransformationCampaign).operation();show_modal("forecast")
 panel_at(modal_panel,Vector2(130,90),Vector2(1180,640))
 text_at(modal_panel,"2076 / 未来的知识，仍需眼前的人兑现",Vector2(170,122),Vector2(1090,58),29,GOLD)
 var scroll:=ScrollContainer.new();scroll.position=Vector2(172,207);scroll.size=Vector2(1090,390);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;modal_panel.add_child(scroll)
 var text: String="原本可以怎样做\n"+op.customary_method()+"\n\n2076能多看见什么\n"+op.prediction()+"\n\n当前部署的推演\n"+op.estimate()["text"]
 var label:=text_at(scroll,text,Vector2.ZERO,Vector2(1050,0),23);label.custom_minimum_size.x=1050
 button(modal_panel,"close_modal","知道依据与未知，回去亲自部署 →",Vector2(172,647),Vector2(1090,51),close_modal,true)

func _input(event: InputEvent) -> void:
 if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and not selected_tool.is_empty():
  selected_tool="";dragging_tool=false;show_operation();get_viewport().set_input_as_handled();return
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and dragging_tool:
  dragging_tool=false
  var logical: Vector2=canvas.get_global_transform().affine_inverse()*event.position
  if WORLD_RECT.has_point(logical):
   var site:=board.pick(logical-WORLD_RECT.position)
   if not site.is_empty():deploy_tool(selected_tool,site);get_viewport().set_input_as_handled();return
 super._input(event)
func stats(op: TransformationOperation) -> String:
 var s:=op.state
 match op.kind:
  "west":return "粮队在途%d/3\n实存%d份\n桥板修复%d/2\n护送兵力%d"%[s["progress"],s["grain"],s["bridge"],s["people"]]
  "steppe":return "夜袭%d/3\n截住%d次\n保有%d份补给\n兵力%d"%[s["raids"],s["intercepted"],s["cargo"],s["people"]]
  "markets":return "报价%d钱/份\n货量%d份\n总价%d/900钱\n%s"%[s["price"],s["volume"],s["price"]*s["volume"],s["quote"]]
  "monsoon":return "第%d/4日\n发热%d人\n净水%d份\n燃料%d份"%[s["turn"],s["patients"],s["water"],s["fuel"]]
  "europe":return "已签署%d/3方\n\n自治、贸易、驻防和复核承诺，需要真正的执行者。"%s["signed"]
  "americas":return "航行%d/5格\n淡水%d份\n货物%d份\n兵力%d"%[s["position"],s["water"],s["cargo"],s["people"]]
  "paradox":return "警报%d/3轮\n已处理%d项\n未复核执行%d项\n撤回%d次\n等待%d轮"%[s["incidents"],s["handled"],s["unreviewed"],s["recalled"],s["latency"]]
 return ""

func show_optional() -> void:
 mode="optional";clear_shell();header("人、承诺与另一种可能","这一段经历，仍将进入你的天下。")
 var scene_art: String=data["advisers"][view["recruit"]]["portrait"]if view["phase"]in["recruit","recruit_result"]else data["interludes"][view["interlude"]]["image"]
 image_at(shell,scene_art,Vector2(28,160),Vector2(926,465)).stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 var line: Dictionary=view["dialogue"][-1];paragraph(data["characters"].get(line["actor"],{}).get("name",line["actor"]),Vector2(986,184),Vector2(410,42),25,GOLD);paragraph(line["text"],Vector2(985,253),Vector2(414,322),23);play_line(line)
 if view["phase"]=="recruit":
  var adviser: Dictionary=data["advisers"][view["recruit"]];var round_data: Dictionary=adviser["rounds"][view["recruit_round"]]
  paragraph(round_data["prompt"],Vector2(37,637),Vector2(1370,55),23)
  for i in range(round_data["choices"].size()):
   var index:=i;button(shell,"recruit_answer:"+str(i),round_data["choices"][i]["label"],Vector2(30+i*700,711),Vector2(679,68),func():perform(core.recruit_answer(index,int(view["revision"]))))
 elif view["phase"]=="recruit_result":button(shell,"leave_recruit","带着这段君臣之约回天下 →",Vector2(30,711),Vector2(1378,68),func():perform(core.leave_recruit()),true)
 elif view["phase"]=="interlude":
  var choices: Array=data["interludes"][view["interlude"]]["choices"]
  for i in range(choices.size()):
   var index:=i;button(shell,"hidden_choice:"+str(i),choices[i]["label"],Vector2(30+i*464,711),Vector2(450,68),func():open_hidden_decree(index))
 else:button(shell,"leave_hidden","记下这场暗流，回天下 →",Vector2(30,711),Vector2(1378,68),func():perform(core.leave_interlude()),true)
func show_ending() -> void:
 mode="ending";clear_shell();var ending: Dictionary=view["ending"];header("你亲自建立的天下 / 最终史评",ending["title"])
 attach_world();board.show_empire((core as TransformationCampaign).world_record(),7)
 panel_at(shell,Vector2(1028,166),Vector2(384,508),Color("#132227"))
 var scroll:=ScrollContainer.new();scroll.position=Vector2(1046,188);scroll.size=Vector2(346,448);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;shell.add_child(scroll)
 var body: String=(ending["subtitle"]+"\n\n"+ending["body"]).replace("。","\u2060。").replace("，","\u2060，")
 var summary:=text_at(scroll,body,Vector2.ZERO,Vector2(321,0),22);summary.custom_minimum_size.x=321
 paragraph("展开青史，查看这局的实际支出、失败与人物经历。",Vector2(33,694),Vector2(1350,34),20,JADE)
 button(shell,"ending_records","展开这局的青史与人物列传",Vector2(33,748),Vector2(913,48),show_final_records,true)
 button(shell,"ending_home","回到御座",Vector2(964,748),Vector2(440,48),show_title)
 var signature: String="ending:"+str(ending["code"])
 if line_signature!=signature:line_signature=signature;voice.say("historian",ending["body"])
func show_final_records() -> void:
 show_modal("final_records");panel_at(modal_panel,Vector2(70,54),Vector2(1300,707))
 text_at(modal_panel,"青史与列传 / 这一次天下怎样改变",Vector2(111,89),Vector2(1210,53),30,GOLD)
 var scroll:=ScrollContainer.new();scroll.position=Vector2(112,163);scroll.size=Vector2(1212,505);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;modal_panel.add_child(scroll)
 var text: String="民心由启程的64，走到了"+str(view.get("support",0))+"。\\n逐道军令："+" → ".join(view.get("support_curve",[]).map(func(x):return str(int(x))))+"\\n\\n"
 for event in view["history"]:
  text+=str(event.get("title",data["interludes"].get(event["scene"],{}).get("title",event["scene"])))+" / "+event["choice"]+"\\n国库支出%d石\\n"%event["cost"]
  if event["kind"]=="main":
   var op:=TransformationOperation.new();var work: Dictionary=(core as TransformationCampaign).state["works"][event["operation"]];op.restore(work["current"])
   text+=op.state["reason"]+"\\n留下："+CAP_NAMES.get(op.state["capability"],"尚未兑现")+" / 实际失利%d次 / 额外征粮%d石\\n\\n"%[work["failures"].size(),work["expense"]]
  else:text+=event["result"]+"\\n\\n"
 for id in view["roster"]:
  text+="列传 · "+data["advisers"][id]["name"]+" / "+data["advisers"][id]["office"]+"\\n"
  var trips: Array[String]=[]
  for event in view["history"]:
   if event.get("companion","")==id:trips.append(event["title"]+("具名进言"if event.get("companion_used",false)else"随行"))
  text+=("；".join(trips)if not trips.is_empty()else"在君臣问答中入幕，留在幕中候命。")+"\\n\\n"
 var label:=text_at(scroll,text.replace("\\n","\n"),Vector2.ZERO,Vector2(1164,0),23);label.custom_minimum_size.x=1164
 button(modal_panel,"close_modal","收起这一次天下",Vector2(112,696),Vector2(1210,44),close_modal,true)

func score_context() -> String:return "frontline"if mode=="operation"else"chronicle"if mode in ["title","opening","demo"]else"court"
func score_is_paused() -> bool:return paused and (modal.is_empty() or modal_prior_pause)
func room_is_paused() -> bool:return muted or paused and modal.is_empty() or mode not in ["court","optional"] or not preference_panel.environment_enabled
func automatic_scene_enabled() -> bool:return false
func _process(delta: float) -> void:
 super._process(delta)
 if is_instance_valid(shell):
  var pause_button:=shell.get_node_or_null("pause")as Button
  if pause_button!=null:pause_button.text="继续"if paused and modal.is_empty()else"暂停"
 update_targets()
 if is_instance_valid(court_movie):
  court_movie.visible=mode=="court";court_movie.is_paused=paused or preference_panel.reduced_motion;court_movie.suspended=not modal.is_empty()
 if is_instance_valid(board):board.paused=paused or not modal.is_empty();board.reduced_motion=preference_panel.reduced_motion
 if is_instance_valid(video):video.is_paused=paused or not modal.is_empty()
 if demo_active and mode=="demo" and not paused:
  focus_age+=delta
  if focus_age>1.8:
   focus_age=0;demo_step+=1
   if board.current.state["status"]=="running":board.current.action("advance");board.refresh(board.current)
   elif demo_step>8:demo_step=0;var op:=TransformationOperation.new();op.start("west");op.action("inspect","bridge");op.action("configure","route:bridge");op.action("configure","escort:yes");op.action("launch");board.select_region(op)
func trace() -> void:
 super.trace()
 if not OS.has_feature("web")or not is_instance_valid(shell):return
 var live: Dictionary={};collect_controls(shell,live)
 var op: TransformationOperation=(core as TransformationCampaign).operation()if not view.is_empty()else TransformationOperation.new()
 var sites: Dictionary={}
 if is_instance_valid(board)and is_instance_valid(world_image):
  for id in board.sites:
   var p: Vector2=board.camera.unproject_position(board.sites[id]+Vector3(0,.6,0));p=canvas.get_global_transform()*(WORLD_RECT.position+p)
   sites[id]={"x":p.x,"y":p.y}
 JavaScriptBridge.eval("window.qinTransformation=%s"%JSON.stringify({"mode":mode,"viewport":{"w":get_viewport_rect().size.x,"h":get_viewport_rect().size.y},"revision":view.get("revision",0),"words":free_words.text if modal=="words"and is_instance_valid(free_words)else"","controls":live,"sites":sites,"operation":op.state,"capabilities":(core as TransformationCampaign).inherited_capabilities()if not view.is_empty()else{},"world":(core as TransformationCampaign).world_record()if not view.is_empty()else[]}),true)
func collect_controls(node: Node,target: Dictionary) -> void:
 for child in node.get_children():
  if child is Button and child.is_visible_in_tree():
   var r: Rect2=child.get_global_rect();target[child.get_meta("action_id","")]={"x":r.get_center().x,"y":r.get_center().y,"w":r.size.x,"h":r.size.y,"text":child.text,"disabled":child.disabled}
  collect_controls(child,target)
