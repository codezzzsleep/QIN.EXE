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
var _numbers: Dictionary = {}
var _progress: Dictionary = {}
var _clock_label: Label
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
	core.camp_tick_signal.connect(_on_camp_tick)
	add_child(core)

	## Build top-level layout
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#151b19")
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

	_left = _column(cols, 285)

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
		if _notice_timer <= 0:
			_status_label.text = ""

## ── Notifications ───────────────────────────────────────────────────────────

func _notify(text: String, duration: float = 3.0) -> void:
	_status_label.text = "  " + text
	_notice_timer = duration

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
	_snap["clock"]["tick"] = core.clock.tick
	_clock_text()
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

func _column(parent: Container, width: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = width
	scroll.follow_focus = true
	parent.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5)
	scroll.add_child(rows)
	return rows

func _camp_shape(snap: Dictionary) -> Array:
	var eco: Dictionary = snap.economy
	return [eco.facilities.map(func(f): return [f.id, f.level, f.workers, int(f.local_buffer) > 0]),
		eco.unlocks, eco.construction.is_empty(), snap.army.train_job.is_empty(),
		snap.army.units.size(), snap.logistics.shipments.map(func(shipment): return shipment.id)]

func _on_camp_tick() -> void:
	var next := core.snapshot()
	var changed: bool = _snap.get("phase") == "camp" and _camp_shape(_snap) != _camp_shape(next)
	_snap = next
	if changed:
		_refresh()
	else:
		_clock_text()
		_update_inventory()
		_update_camp_progress()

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
		"camp":
			_show_camp()
			_update_camp_progress()
		"world":    _show_world()
		"prebattle":_show_prebattle()
		"battle":   _show_battle()
		"result":   _show_result()

func _phase_chinese(p: String) -> String:
	return {"title":"主菜单","camp":"营地","world":"天下","prebattle":"战前","battle":"交战","result":"结算"}.get(p, p)

func _clear_panels() -> void:
	_progress.clear()
	for column in [_left, _center, _right]:
		for child in column.get_children():
			column.remove_child(child)
			child.queue_free()

func _update_top_bar() -> void:
	for child in _top_bar.get_children():
		_top_bar.remove_child(child)
		child.queue_free()
	_numbers.clear()
	_add_label(_top_bar, "  QIN.EXE", Color("#e9c887"), 18)
	for resource in CampEconomy.RESOURCES:
		_numbers[resource] = _add_label(_top_bar, "", Color("#f0d6a1"), 17)
	_clock_label = _add_label(_top_bar, "", Color("#aabbb0"))
	_phase_label = _add_label(_top_bar, "", Color("#aabbb0"))
	for label in _top_bar.get_children():
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_update_inventory()
	_clock_text()

func _clock_text() -> void:
	var clock_state: Dictionary = _snap.get("clock", {})
	_clock_label.text = "%d 秒 · %d×%s" % [
		int(float(clock_state.get("tick", 0)) / 10.0), int(clock_state.get("speed", 1)),
		" · 暂停" if clock_state.get("paused", true) else ""]

func _update_inventory() -> void:
	var economy_state: Dictionary = _snap.get("economy", {})
	var available: Dictionary = economy_state.get("available", {})
	var capacity: Dictionary = economy_state.get("warehouse_cap", {})
	for resource in _numbers:
		var suffix := "/%d" % int(capacity[resource]) if capacity.has(resource) else ""
		_numbers[resource].text = "%s %d%s" % [_resource_name(resource), int(available.get(resource, 0)), suffix]

func _resource_name(resource: String) -> String:
	return {"food": "粮", "material": "材", "money": "钱", "supplies": "军资"}.get(resource, resource)

func _facility_name(type: String) -> String:
	return _get_data_dict("facility_defs").get(type, {}).get("name", type)

func _unit_name(type: String) -> String:
	return _get_data_dict("unit_defs").get(type, {}).get("name", type)

func _cost_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for resource in cost:
		if int(cost[resource]) > 0:
			parts.append("%d%s" % [int(cost[resource]), _resource_name(resource)])
	return " · ".join(parts) if not parts.is_empty() else "免费"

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
	var eco: Dictionary = _snap.economy
	var log_data: Dictionary = _snap.logistics
	var arm: Dictionary = _snap.army
	var unlocks: Dictionary = eco.unlocks
	_add_label(_left, "设施与工组", Color("#d8ba75"), 19)
	for facility in eco.facilities:
		var id: String = facility.id
		var type: String = facility.type
		var definition: Dictionary = _get_data_dict("facility_defs")[type]
		_progress[id] = _add_label(_left, "", Color("#d0d8d0"))
		if int(facility.local_buffer) > 0:
			_add_button(_left, "运回 · " + _facility_name(type),
				func(): _do("manual_collect", {"facility_id": id}))
		var limits: Array = definition.get("worker_slots", [])
		if not limits.is_empty():
			var row := HBoxContainer.new()
			var count := int(facility.workers)
			_add_button(row, "减少工组", func(): _do("assign_workers", {"facility_id": id, "count": count - 1})).disabled = count == 0
			_add_button(row, "分配工组", func(): _do("assign_workers", {"facility_id": id, "count": count + 1})).disabled = count >= int(limits[int(facility.level) - 1])
			_left.add_child(row)
		if definition.has("recipe"):
			_add_button(_left, "加工一批 · 3材 2钱", func(): _do("start_production", {"facility_id": id}))
			if int(facility.ticks_until_output) > 0:
				_add_button(_left, "取消加工", func(): _do("cancel_production", {"facility_id": id}))
		if unlocks.has("E2") and int(facility.level) < int(definition.get("max_level", 1)):
			_add_button(_left, "升级 · " + _facility_name(type), func(): _do("upgrade", {"facility_id": id}))
	var construction: Dictionary = eco.construction
	if not construction.is_empty():
		_progress["construction"] = _add_label(_left, "", Color("#e9bc65"))
		_add_button(_left, "撤销施工", func(): _do("cancel_construction"))
	_add_label(_left, "建设", Color("#d8ba75"), 18)
	for type in _get_data_dict("facility_defs"):
		var definition: Dictionary = _get_data_dict("facility_defs")[type]
		var unlock: String = definition.get("unlock_after", "")
		if type in ["basic_material", "office"] or definition.get("build_cost", []).is_empty():
			continue
		if not unlock.is_empty() and not unlocks.has(unlock):
			continue
		if type != "farm" and eco.facilities.any(func(f): return f.type == type):
			continue
		var selected_type: String = type
		_add_button(_left, "建%s · %s" % [_facility_name(type), _cost_text(definition.build_cost[0])],
			func(): _do("build", {"type": selected_type}))
	if unlocks.has("first_collect") and not unlocks.has("lumber_built"):
		_add_button(_left, "基础采料 · 20秒", func(): _do("base_gather"))

	_add_label(_right, "部队", Color("#d8ba75"), 19)
	for unit in arm.units:
		_add_label(_right, "%s　整备 %d" % [_unit_name(unit.type), int(unit.readiness)])
		if int(unit.readiness) < 100:
			var id: String = unit.id
			_add_button(_right, "复整 " + _unit_name(unit.type), func(): _do("restore_readiness", {"unit_id": id}))
	_add_label(_right, "军营作业", Color("#d8ba75"), 17)
	if not arm.train_job.is_empty():
		_progress["barracks_job"] = _add_label(_right, "", Color("#e9bc65"))
	elif eco.facilities.any(func(f): return f.type == "barracks"):
		for type in _get_data_dict("unit_defs"):
			var definition: Dictionary = _get_data_dict("unit_defs")[type]
			if definition.unlock != "start" and not unlocks.has(definition.unlock):
				continue
			var target: String = type
			_add_button(_right, "训练 %s · %s" % [_unit_name(type), _cost_text(definition.train_cost)],
				func(): _do("train", {"type": target}))
		_add_button(_right, "应急征集 · 20粮 10钱", func(): _do("emergency"))
	_add_label(_right, "运输与订单", Color("#d8ba75"), 17)
	for shipment in log_data.shipments:
		_progress[shipment.id] = _add_label(_right, "", Color("#b4cdbc"))
	if unlocks.has("L1"):
		_add_button(_right, "停用自动收储" if log_data.auto_collect else "启用粮官自动收储",
			func(): _do("toggle_auto_collect"))
	if unlocks.has("E2"):
		_add_button(_right, "暂停军资续作" if eco.auto_produce else "配额生产 · 40军资",
			func(): _do("toggle_auto_produce"))
	for order in _get_data("economy_orders"):
		if not unlocks.has(order.get("unlock", "")):
			continue
		var id: String = order.id
		_add_button(_right, "%s · %s → %s" % [order.name, _cost_text(order.input), _cost_text(order.output)],
			func(): _do("fill_order", {"order_id": id}))

	_add_label(_center, "东出前营", Color("#ebc580"), 25)
	_add_label(_center, "当前目标", Color("#a5c2ad"), 16)
	var goal := "把第一车粮运入仓。农庄有20粮待运。"
	if unlocks.has("first_collect"):
		goal = "建军营，训练第三支部队，备战东出前哨。"
	if unlocks.has("first_win_Q01"):
		goal = "准备军资与阵型，出征新郑。"
	if unlocks.has("first_win_Q02"):
		goal = "在天下接入韩地，让战果回到营地。"
	_add_label(_center, goal, Color("#e2e5d9"), 19)
	_add_spacer(_center, 20)
	_add_button(_center, "进入天下（征战）", func(): _do("go_to_world"), true)
	var paused: bool = _snap.clock.paused
	var speed := int(_snap.clock.speed)
	_add_button(_center, "继续" if paused else "暂停", func(): _do("resume" if paused else "pause"))
	_add_button(_center, "1× 速度" if speed == 1 else "2× 速度",
		func(): _do("set_speed", {"speed": 2 if speed == 1 else 1}))
	_add_button(_center, "存档", func(): _do("save"))

func _update_camp_progress() -> void:
	if _snap.get("phase") != "camp":
		return
	for facility in _snap.economy.facilities:
		var label: Label = _progress.get(facility.id)
		if label == null:
			continue
		var detail: String = facility.get("blocked_reason", "")
		if int(facility.ticks_until_output) > 0:
			detail = "%.1f秒后产出" % (float(facility.ticks_until_output) / 10.0)
		label.text = "%s Lv%d　%d工组　现场库存%d" % [
			_facility_name(facility.type), int(facility.level), int(facility.workers), int(facility.local_buffer)]
		if not detail.is_empty():
			label.text += "\n" + detail
	if _progress.has("construction"):
		var job: Dictionary = _snap.economy.construction
		_progress.construction.text = "在建 %s · %.1f秒" % [_facility_name(job.type), float(job.ticks_left) / 10.0]
	if _progress.has("barracks_job"):
		var job: Dictionary = _snap.army.train_job
		_progress.barracks_job.text = "作业中 · %.1f秒" % (float(job.ticks_left) / 10.0)
	for shipment in _snap.logistics.shipments:
		if _progress.has(shipment.id):
			_progress[shipment.id].text = "在途 %d%s · %.1f秒入仓" % [
				int(shipment.amount), _resource_name(shipment.resource), float(shipment.ticks_left) / 10.0]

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
