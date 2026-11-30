class_name ConquestHUD
extends Control
## Main conquest UI. Builds all panels in code; calls conquest_core.command().
## Layout: top-bar resources | left-panel | center | right-panel

var core: ConquestCore
const CJK_FONT = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
var _data_cache: Dictionary = {}
var _battle_labels: Dictionary = {}
var _battle_focus_buttons: Dictionary = {}
var _battle_summary: Label
var _snap: Dictionary = {}  ## latest snapshot

## Persistent panel references
var _top_bar: HBoxContainer
var _left: VBoxContainer
var _center: VBoxContainer
var _right: VBoxContainer
var _status_label: Label
var _phase_label: Label
var _notice: Label
var _notice_timer: float = 0.0

func _ready() -> void:
	## Load data
	var data_text := FileAccess.get_file_as_string("res://data/conquest/conquest_data.json")
	var parsed: Variant = JSON.parse_string(data_text)
	if parsed is Dictionary:
		_data_cache = parsed
	theme = Theme.new()
	theme.default_font = CJK_FONT
	theme.default_font_size = 16

	## Create core as a child Node (needs _process)
	core = ConquestCore.new()
	core.load_data(_data_cache)
	core.state_changed.connect(_on_state_changed)
	core.battle_event.connect(_on_battle_event)
	core.battle_tick_signal.connect(_on_battle_tick)
	add_child(core)

	## Build top-level layout
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#1a1a1a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var vroot := VBoxContainer.new()
	vroot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(vroot)

	## Top resource bar
	_top_bar = HBoxContainer.new()
	_top_bar.custom_minimum_size = Vector2(0, 44)
	_top_bar.add_theme_constant_override("separation", 20)
	var tb_bg := StyleBoxFlat.new()
	tb_bg.bg_color = Color("#2a2015")
	_top_bar.add_theme_stylebox_override("panel", tb_bg)
	vroot.add_child(_top_bar)

	## Three-column middle
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vroot.add_child(cols)

	_left = VBoxContainer.new()
	_left.custom_minimum_size = Vector2(240, 0)
	_left.add_theme_constant_override("separation", 6)
	cols.add_child(_left)

	_center = VBoxContainer.new()
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(_center)

	_right = VBoxContainer.new()
	_right.custom_minimum_size = Vector2(240, 0)
	cols.add_child(_right)

	## Status bar
	_status_label = Label.new()
	_status_label.custom_minimum_size = Vector2(0, 28)
	vroot.add_child(_status_label)

	## Notice overlay
	_notice = Label.new()
	_notice.modulate = Color(1, 0.8, 0.4, 0)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_notice.position = Vector2(400, 100)
	add_child(_notice)

	## Start title
	_on_state_changed(core.snapshot())

func _process(delta: float) -> void:
	if _notice_timer > 0:
		_notice_timer -= delta
		_notice.modulate.a = clampf(_notice_timer * 2.0, 0.0, 1.0)

## ── Notifications ───────────────────────────────────────────────────────────

func _notify(text: String, duration: float = 3.0) -> void:
	_notice.text = text
	_notice_timer = duration
	_notice.modulate.a = 1.0

func _on_state_changed(snap: Dictionary) -> void:
	_snap = snap
	_refresh()

func _on_battle_event(events: Array) -> void:
	for e in events:
		if e.get("type") == "result":
			var status: String = e.get("status", "")
			_notify("⚔ " + ("胜利" if status == "won" else "失败"))

func _on_battle_tick(attacker: Array, defender: Array) -> void:
	if _snap.get("phase") != "battle" or not is_instance_valid(_battle_summary):
		return
	_battle_summary.text = "交战 %.1f 秒　军令 %d/%d" % [
		core.battle.tick / 10.0, core.battle.cp, BattleSim.CP_MAX]
	for units in [attacker, defender]:
		for unit in units:
			var label: Label = _battle_labels.get(unit.id)
			if label != null:
				label.text = "[%s] %s %d%% HP" % [unit.slot, unit.type,
					int(100.0 * unit.hp / maxi(1, unit.max_hp))]
			var focus: Button = _battle_focus_buttons.get(unit.id)
			if focus != null:
				focus.disabled = unit.hp <= 0

## ── Phase routing ───────────────────────────────────────────────────────────

func _refresh() -> void:
	var phase: String = _snap.get("phase", "title")
	_update_top_bar()
	_clear_panels()
	_battle_labels.clear()
	_battle_focus_buttons.clear()
	_phase_label.text = "[ %s ]" % _phase_chinese(phase)
	match phase:
		"title":    _show_title()
		"camp":     _show_camp()
		"world":    _show_world()
		"prebattle":_show_prebattle()
		"battle":   _show_battle()
		"result":   _show_result()

func _phase_chinese(p: String) -> String:
	return {"title":"主菜单","camp":"营地","world":"天下","prebattle":"战前","battle":"交战","result":"结算"}.get(p, p)

func _clear_panels() -> void:
	for c in [_left, _center, _right]:
		for child in c.get_children():
			child.queue_free()

func _update_top_bar() -> void:
	for c in _top_bar.get_children():
		c.queue_free()
	if _snap.is_empty():
		return
	var eco: Dictionary = _snap.get("economy", {})
	var avail: Dictionary = eco.get("available", {})
	var cap: Dictionary = eco.get("warehouse_cap", {})
	for res_pair in [["food","粮"],["material","材"],["money","钱"],["supplies","军资"]]:
		var res: String = res_pair[0]; var label: String = res_pair[1]
		var l := Label.new()
		var a: int = int(avail.get(res, 0))
		var c_val: int = int(cap.get(res, 999))
		l.text = "%s %d/%d" % [label, a, c_val]
		l.add_theme_color_override("font_color", Color("#e8d090"))
		_top_bar.add_child(l)
	## Clock info
	var clk: Dictionary = _snap.get("clock", {})
	var clk_lbl := Label.new()
	clk_lbl.text = "Tick%d %dx%s" % [clk.get("tick",0), clk.get("speed",1),
	                                   " ⏸" if clk.get("paused",true) else ""]
	clk_lbl.add_theme_color_override("font_color", Color("#888"))
	_top_bar.add_child(clk_lbl)
	## Phase label
	_phase_label = Label.new()
	_phase_label.add_theme_color_override("font_color", Color("#aaa"))
	_top_bar.add_child(_phase_label)

## ── Title screen ────────────────────────────────────────────────────────────

func _show_title() -> void:
	if not _phase_label: return
	_add_label(_center, "QIN.EXE · 征服世界", Color("#e8c860"), 28)
	_add_label(_center, "秦始皇征服世界 V1.0", Color("#888"), 16)
	_add_spacer(_center, 20)
	_add_button(_center, "新征程", func(): _do("start_new_game"))
	_add_button(_center, "继续游戏", func(): _do("load"))

## ── Camp screen ─────────────────────────────────────────────────────────────

func _show_camp() -> void:
	var eco: Dictionary = _snap.get("economy", {})
	var log_data: Dictionary = _snap.get("logistics", {})
	var arm: Dictionary = _snap.get("army", {})

	## Left: facilities
	_add_label(_left, "── 建筑 ──", Color("#c8b060"))
	for f in eco.get("facilities", []):
		var buf: int = int(f.get("local_buffer", 0))
		var txt := "[%s Lv%d] %d工组 本地:%d" % [f.type, f.level, f.workers, buf]
		_add_label(_left, txt, Color("#ccc"), 13)
		if buf > 0:
			var fid: String = f.id
			_add_button(_left, "▶ 运回", func():
				_do("collect_from", {"facility_id": fid,
				    "shipment_id": "manual_%s_%d" % [fid, Time.get_unix_time_from_system()]}), false, 13)
		## Worker controls
		var w: int = int(f.get("workers", 0))
		if eco.get("workers_free", 0) > 0 or w > 0:
			var row := HBoxContainer.new()
			var fid2: String = f.id
			var wi: int = w
			_add_button_to(row, "-", func():
				_do("assign_workers", {"facility_id": fid2, "count": maxi(0, wi-1)}), false, 12)
			var wl := Label.new(); wl.text = str(w)
			row.add_child(wl)
			_add_button_to(row, "+", func():
				_do("assign_workers", {"facility_id": fid2, "count": wi+1}), false, 12)
			_left.add_child(row)

	## Construction
	var constr: Dictionary = eco.get("construction", {})
	if not constr.is_empty():
		_add_label(_left,
			"施工中：%s (%d tick剩)" % [constr.get("type","?"), constr.get("ticks_left",0)],
			Color("#f0c060"), 13)

	## Build buttons
	_add_label(_left, "── 建造 ──", Color("#c8b060"))
	for ftype in ["farm","lumber","barracks","workshop","waystation","academy"]:
		var btn_txt := "建 " + str(ftype)
		var ft: String = ftype
		_add_button(_left, btn_txt,
			func(): _do("build", {"type": ft}), false, 13)

	## Right: units + shipments
	_add_label(_right, "── 部队 ──", Color("#c0a060"))
	for u in arm.get("units", []):
		_add_label(_right,
			"%s [%s] 整备:%d" % [u.id, u.type, u.readiness],
			Color("#bbb"), 12)
		if int(u.get("readiness", 100)) < 100:
			var uid: String = u.id
			_add_button(_right, "复整", func():
				_do("restore_readiness", {"unit_id": uid}), false, 12)

	_add_label(_right, "── 训练 ──", Color("#c0a060"))
	var train_job: Dictionary = arm.get("train_job", {})
	if not train_job.is_empty():
		_add_label(_right,
			"训练中：%s (%d)" % [train_job.get("type","?"), train_job.get("ticks_left",0)],
			Color("#f0c060"), 13)
	else:
		for utype in ["infantry","archer","cavalry","siege"]:
			var ut: String = utype
			_add_button(_right, "训 " + utype,
				func(): _do("train", {"type": ut}), false, 12)

	_add_label(_right, "── 物流 ──", Color("#c0a060"))
	for s in log_data.get("shipments", []):
		_add_label(_right,
			"%s→仓 %d(%s) %dtk" % [s.facility_id, s.amount, s.resource, s.ticks_left],
			Color("#999"), 12)
	var ac: bool = log_data.get("auto_collect", false)
	_add_button(_right, ("☑" if ac else "☐") + " 自动收储",
		func(): _do("toggle_auto_collect"))

	## Economy orders
	_add_label(_right, "── 订单 ──", Color("#c0a060"))
	for order in _get_data("economy_orders"):
		if not eco.get("unlocks",{}).has(order.get("unlock","")):
			continue
		var oid: String = order.id
		_add_button(_right, order.name,
			func(): _do("fill_order", {"order_id": oid}), false, 12)

	## Center: navigation
	_add_label(_center, "营地管理", Color("#e8c860"), 20)
	_add_spacer(_center, 10)
	_add_button(_center, "⚔ 进入天下（征战）",
		func(): _do("go_to_world"), true)
	_add_spacer(_center, 6)
	var clk: Dictionary = _snap.get("clock", {})
	var spd: int = int(clk.get("speed", 1))
	var paused: bool = bool(clk.get("paused", true))
	_add_button(_center, "⏸ 暂停" if not paused else "▶ 继续",
		func(): _do("resume" if paused else "pause"))
	_add_button(_center, "1× 速度" if spd == 1 else "2× 速度",
		func(): _do("set_speed", {"speed": 2 if spd==1 else 1}))
	_add_spacer(_center, 10)
	_add_button(_center, "💾 存档", func(): _do("save"))

## ── World map ───────────────────────────────────────────────────────────────

func _show_world() -> void:
	_add_label(_center, "── 天下 ──", Color("#e8c860"), 22)
	_add_spacer(_center, 8)
	var map_data: Dictionary = _snap.get("map", {})
	for nid in _get_data_dict("nodes"):
		var node_def: Dictionary = _get_data_dict("nodes")[nid]
		var owned: bool = map_data.get("owned",{}).has(nid)
		var won: bool = map_data.get("first_wins",{}).has(nid)
		var reachable: bool = _is_reachable_ui(nid, map_data)
		var color := Color("#888")
		if won: color = Color("#80c060")
		elif reachable: color = Color("#e8c860")
		var row := HBoxContainer.new()
		var info := "[%s] %s %s" % [nid, node_def.get("name","?"),
		                             "✓" if won else ("可达" if reachable else "🔒")]
		var lbl := Label.new()
		lbl.text = info; lbl.add_theme_color_override("font_color", color)
		row.add_child(lbl)
		if reachable and not owned:
			var n: String = nid
			_add_button_to(row, "出征", func(): _do("select_node", {"node_id": n}))
		elif owned and not map_data.get("integrated",{}).has(nid):
			var n: String = nid
			_add_button_to(row, "接入", func(): _do("integrate", {"node_id": n}))
		_center.add_child(row)
	_add_spacer(_center, 10)
	_add_button(_center, "← 回营", func(): _do("go_to_camp"))

func _is_reachable_ui(nid: String, map_data: Dictionary) -> bool:
	var prereqs: Array = _get_data_dict("nodes").get(nid, {}).get("prereqs", [])
	for p in prereqs:
		if not map_data.get("owned",{}).has(p):
			return false
	return true

## ── Pre-battle ──────────────────────────────────────────────────────────────

func _show_prebattle() -> void:
	var nid: String = _snap.get("current_node", "")
	var node_def: Dictionary = _get_data_dict("nodes").get(nid, {})
	var arm: Dictionary = _snap.get("army", {})
	_add_label(_center, "战前：%s" % node_def.get("name", nid), Color("#e8c860"), 20)

	## Show enemy formation
	_add_label(_center, "── 敌阵 ──", Color("#e06060"))
	for e in node_def.get("enemy", []):
		_add_label(_center,
			"[%s] %s HP%d ATK%d ARM%d" % [e.slot, e.type, e.hp, e.attack, e.armor],
			Color("#e08080"), 13)

	## Player formation
	_add_label(_center, "── 我方编队 ──", Color("#80c0e0"))
	var open: Array = arm.get("open_slots", ["FL","FC","BC"])
	for slot in ["FL","FC","FR","BL","BC","BR"]:
		var uid: String = arm.get("formation", {}).get(slot, "")
		var row := HBoxContainer.new()
		var lbl := Label.new()
		var is_open: bool = slot in open
		lbl.text = "[%s] %s" % [slot, uid if uid != "" else ("空" if is_open else "🔒")]
		lbl.add_theme_color_override("font_color",
			Color("#80c0e0") if uid != "" else (Color("#999") if is_open else Color("#555")))
		row.add_child(lbl)
		if is_open and uid != "":
			var s: String = slot
			_add_button_to(row, "撤出", func(): _do("clear_slot", {"slot": s}))
		elif is_open:
			## Add unit buttons
			for u in arm.get("units", []):
				if int(u.get("readiness",0)) >= 60 \
				   and u.id not in arm.get("formation",{}).values():
					var uid2: String = u.id; var s2: String = slot
					_add_button_to(row, u.type,
						func(): _do("place_unit", {"unit_id": uid2, "slot": s2}))
		_center.add_child(row)

	## Expedition cost
	var cost: Dictionary = node_def.get("expedition_cost", {})
	var cost_txt := "出征消耗："
	for res in cost:
		cost_txt += "%s%d " % [res, cost[res]]
	_add_label(_center, cost_txt, Color("#f0c060"))

	_add_spacer(_center, 8)
	_add_button(_center, "⚔ 开战！",
		func(): _do("start_battle",
			{"battle_id": "b_%s_%d" % [nid, Time.get_unix_time_from_system()]}), true)
	_add_button(_center, "← 撤退", func(): _do("go_to_world"))

## ── Battle ───────────────────────────────────────────────────────────────────

func _show_battle() -> void:
	var btl: Dictionary = _snap.get("battle", {})
	_battle_summary = _add_label(_center,
		"交战 Tick%d CP%d/%d" % [btl.get("tick",0), btl.get("cp",0), btl.get("cp_max",3)],
		Color("#e8c060"), 18)

	## Attacker units
	_add_label(_left, "── 我方 ──", Color("#80c0e0"))
	for u in btl.get("attacker", []):
		var pct := int(float(u.hp) / float(maxi(1, u.max_hp)) * 100)
		_battle_labels[u.id] = _add_label(_left,
			"[%s] %s %d%% HP" % [u.slot, u.type, pct],
			Color("#80c0e0") if u.hp > 0 else Color("#555"), 13)

	## Defender units
	_add_label(_right, "── 敌方 ──", Color("#e08080"))
	for u in btl.get("defender", []):
		var pct := int(float(u.hp) / float(maxi(1, u.max_hp)) * 100)
		var row := HBoxContainer.new()
		_add_label_to(row,
			"[%s] %s %d%%" % [u.slot, u.type, pct],
			Color("#e08080") if u.hp > 0 else Color("#555"), 13)
		if u.hp > 0:
			var tid: String = u.id
			_battle_focus_buttons[u.id] = _add_button_to(row, "集火",
				func(): _do("issue_order", {"order": "Q", "target_id": tid}))
		row.add_child(Label.new())
		_right.add_child(row)

	if btl.get("has_gate", false):
		var ghp: int = btl.get("gate_hp", 0)
		var gmax: int = btl.get("gate_max_hp", 1)
		_add_label(_right,
			"城门 %d/%d" % [ghp, gmax], Color("#f0a060"))

	## Orders
	var order_q: Dictionary = btl.get("order_q", {})
	var order_e: Dictionary = btl.get("order_e", {})
	_add_label(_center,
		"集火: %s(%dtk)" % [order_q.get("target_id","无"), order_q.get("ticks_left",0)]
		if not order_q.is_empty() else "集火: 无", Color("#e0d080"))
	_add_label(_center,
		"坚守: %dtk" % order_e.get("ticks_left",0)
		if not order_e.is_empty() else "坚守: 无", Color("#80d0a0"))

	_add_button(_center, "[E] 坚守",
		func(): _do("issue_order", {"order": "E"}))
	_add_spacer(_center, 10)
	_add_button(_center, "撤退", func(): _do("retreat"))

	## Speed
	var clk: Dictionary = _snap.get("clock", {})
	var spd: int = int(clk.get("speed", 1))
	_add_button(_center, "1×" if spd==1 else "2×",
		func(): _do("set_speed", {"speed": 2 if spd==1 else 1}))

## ── Result ───────────────────────────────────────────────────────────────────

func _show_result() -> void:
	var res: Dictionary = _snap.get("battle_result", {})
	var status: String = res.get("status", "?")
	var color := Color("#80e060") if status == "won" else Color("#e06060")
	_add_label(_center,
		"── %s ──" % ("🏆 胜利" if status=="won" else "💀 失败"), color, 24)
	_add_label(_center, "节点: " + res.get("node_id", ""), Color("#ccc"))
	var rewards: Dictionary = res.get("rewards", {})
	if not rewards.is_empty():
		_add_label(_center, "首胜奖励：", Color("#e8c060"))
		for res_key in rewards:
			_add_label(_center, "  %s +%d" % [res_key, rewards[res_key]], Color("#f0d090"))
	if res.get("han_protected", false):
		_add_label(_center, "（韩章保护：已返还出征费）", Color("#80c0ff"))
	_add_spacer(_center, 10)
	_add_button(_center, "回营", func(): _do("acknowledge_result"), true)

## ── Helpers ─────────────────────────────────────────────────────────────────

func _do(cmd: String, payload: Dictionary = {}) -> void:
	var result: Dictionary = core.command(cmd, payload)
	if not result.get("ok", true if cmd == "resume" else false):
		_notify("⚠ " + result.get("reason", "操作失败"))
	elif result.get("ok", false) and cmd == "save":
		_notify("✓ 已保存")

func _add_label(parent: Node, text: String,
                color: Color = Color.WHITE, size: int = 14) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	if size != 14:
		l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	parent.add_child(l)
	return l

func _add_label_to(parent: Node, text: String,
                   color: Color = Color.WHITE, size: int = 14) -> Label:
	return _add_label(parent, text, color, size)

func _add_button(parent: Node, text: String, action: Callable,
                 primary: bool = false, size: int = 14) -> Button:
	var b := Button.new()
	b.text = text
	if size != 14:
		b.add_theme_font_size_override("font_size", size)
	if primary:
		b.add_theme_color_override("font_color", Color("#ffe060"))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _add_button_to(parent: Node, text: String, action: Callable,
                    primary: bool = false, size: int = 14) -> Button:
	return _add_button(parent, text, action, primary, size)

func _add_spacer(parent: Node, h: int) -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	parent.add_child(s)

func _get_data(key: String) -> Array:
	return _data_cache.get(key, [])

func _get_data_dict(key: String) -> Dictionary:
	return _data_cache.get(key, {})
