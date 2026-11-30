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
var _selected_unit := ""
var _target_id := ""
var _q_label: Label
var _e_label: Label
var _seen_order_hints: Dictionary = {}
var _field: SubViewportContainer
var _terrain: ConquestTerrainAdapter
var _convoys: ConquestLogisticsView
var _battle_view: ConquestBattleView
var _terrain_kind := ""
var _facility_names: Dictionary = {}
var _ceremony: ConquestUnificationScreen
var _objective_label: Label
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
	theme.set_stylebox("normal", "Button", _button_style(Color("#28332d"), Color("#56685a")))
	theme.set_stylebox("hover", "Button", _button_style(Color("#384b3e"), Color("#bfac7e")))
	theme.set_stylebox("pressed", "Button", _button_style(Color("#464333"), Color("#d4ba82")))
	theme.set_stylebox("disabled", "Button", _button_style(Color("#202722"), Color("#37423a")))
	for type in _get_data_dict("facility_defs"):
		_facility_names[type] = _get_data_dict("facility_defs")[type].name

	## Create core as a child Node (needs _process)
	core = ConquestCore.new()
	core.load_data(_data_cache)
	core.state_changed.connect(_on_state_changed)
	core.battle_event.connect(_on_battle_event)
	core.battle_tick_signal.connect(_on_battle_tick)
	core.camp_tick_signal.connect(_on_camp_tick)
	core.save_problem.connect(func(reason): _notify(reason))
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
	if _terrain_kind == "camp" and _snap.get("phase") == "camp" and is_instance_valid(_convoys):
		_convoys.sync(core.logistics.shipments, core.economy.facilities)
	if _notice_timer > 0:
		_notice_timer -= delta
		if _notice_timer <= 0:
			_status_label.text = ""

## ── Notifications ───────────────────────────────────────────────────────────

func _notify(text: String, duration: float = 3.0) -> void:
	_status_label.text = "  " + text
	_notice_timer = duration

func _on_state_changed(snap: Dictionary) -> void:
	if _snap.get("phase") != snap.phase:
		_selected_unit = ""
		_target_id = ""
	_snap = snap
	_refresh()

func _on_battle_event(events: Array) -> void:
	if is_instance_valid(_battle_view) and _terrain_kind == "battle":
		_battle_view.hit(events)
	for e in events:
		if e.get("type") == "result":
			var status: String = e.get("status", "")
			_notify("⚔ " + ("胜利" if status == "won" else "失败"))

func _on_battle_tick(attacker: Array, defender: Array) -> void:
	if _snap.get("phase") != "battle" or not is_instance_valid(_battle_summary):
		return
	_snap["clock"]["tick"] = core.clock.tick
	_clock_text()
	if is_instance_valid(_battle_view):
		_battle_view.sync({"battle_id": core.battle.battle_id, "tick": core.battle.tick,
			"attacker": attacker, "defender": defender, "escort": core.battle.escort})
	if is_instance_valid(_objective_label):
		if core.battle.has_gate:
			_objective_label.text = "城门 · %d/%d" % [core.battle.gate_hp, core.battle.gate_max_hp]
		if not core.battle.escort.is_empty():
			var escort := core.battle.escort
			_objective_label.text = "补给车队 · %d/%d · %d%%" % [
				int(escort.hp), int(escort.max_hp), int(escort.progress) / 4]
	_battle_summary.text = "交战 %.1f 秒　军令 %d/%d" % [
		core.battle.tick / 10.0, core.battle.cp, BattleSim.CP_MAX]
	if core.battle.orders_enabled:
		var battle := core.battle
		_q_label.text = "集火 · %.1f 秒" % (float(battle.order_q.get("ticks_left", 0)) / 10.0)
		_e_label.text = "坚守 · %.1f 秒" % (float(battle.order_e.get("ticks_left", 0)) / 10.0)
		var hints: Dictionary = _get_data_dict("nodes").get(_snap.current_node, {}).get("first_win_tutorial", {})
		for key in ["q", "e"]:
			var id := "%s:%s" % [_snap.current_node, key]
			if battle.tick >= int(hints.get("order_" + key + "_hint_tick", 9999)) and not _seen_order_hints.has(id):
				_seen_order_hints[id] = true
				_notify("可点目标旁的「集火」或按 Q" if key == "q" else "按 E 坚守可短暂降低己方承伤")
	for units in [attacker, defender]:
		for unit in units:
			var label: Label = _battle_labels.get(unit.id)
			if label != null:
				label.text = "[%s] %s %d%% HP" % [unit.slot, _unit_name(unit.type),
					int(100.0 * unit.hp / maxi(1, unit.max_hp))]
			var focus: Button = _battle_focus_buttons.get(unit.id)
			if focus != null:
				focus.disabled = not core.battle.can_focus(unit.id)
	_update_inventory()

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
		snap.research_queue.is_empty(), snap.researched,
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
		_update_regions()
	if _terrain_kind == "camp" and _snap.get("phase") == "camp":
		_sync_facilities()

func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.content_margin_left = 9
	style.content_margin_right = 9
	return style

func _show_field(kind: String, height: float) -> void:
	if _terrain_kind != kind:
		if is_instance_valid(_field):
			_field.queue_free()
		_terrain_kind = kind
		_field = SubViewportContainer.new()
		_field.stretch = true
		var viewport := SubViewport.new()
		viewport.own_world_3d = true
		viewport.msaa_3d = Viewport.MSAA_DISABLED
		viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		_field.add_child(viewport)
		_terrain = ConquestTerrainAdapter.new()
		viewport.add_child(_terrain)
		_center.add_child(_field)
		_terrain.build_conquest(kind == "camp")
		if kind == "camp":
			_convoys = ConquestLogisticsView.new()
			_terrain.add_child(_convoys)
			_convoys.setup(_terrain)
		else:
			_battle_view = ConquestBattleView.new()
			_terrain.add_child(_battle_view)
			_battle_view.setup(_terrain)
	elif not _field.is_inside_tree():
		_center.add_child(_field)
	_field.custom_minimum_size.y = height
	if kind == "camp":
		_sync_facilities()

func _sync_facilities() -> void:
	_terrain.sync_facilities(core.economy.facilities, _facility_names)

func _preview_battle(node: Dictionary, roster: Dictionary) -> void:
	var attackers: Array = []
	var defenders: Array = []
	for slot in roster.formation:
		var unit := core.army.get_unit(roster.formation[slot])
		if not unit.is_empty():
			attackers.append({"id": unit.id, "type": unit.type, "slot": slot, "side": "attacker",
				"hp": 1, "max_hp": 1})
	for enemy in node.enemy:
		defenders.append({"id": "e_" + str(enemy.slot), "type": enemy.type, "slot": enemy.slot,
			"side": "defender", "hp": 1, "max_hp": 1})
	_battle_view.sync({"battle_id": "preview:" + str(_snap.current_node), "tick": 0,
		"attacker": attackers, "defender": defenders})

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
	_objective_label = null
	for column in [_left, _center, _right]:
		for child in column.get_children():
			column.remove_child(child)
			if child != _field:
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
	_add_button(_center, "新征程", _new_campaign, true)
	_add_button(_center, "继续游戏", func(): _do("load"))
	if FileAccess.file_exists(ConquestCore.SAVE_PATH + ".bak"):
		_add_button(_center, "恢复上一份备份", func(): _do("load", {"backup": true}))
	_add_button(_center, "返回大秦：2076", func():
		get_tree().change_scene_to_file("res://scenes/imperial_transformation.tscn"))

func _new_campaign() -> void:
	var has_save := FileAccess.file_exists(ConquestCore.SAVE_PATH)
	if OS.has_feature("web"):
		has_save = JavaScriptBridge.eval("(()=>{try{return !!localStorage.getItem('conquest_v1')}catch(e){return false}})()", true) == true
	if has_save:
		_confirm("开启新征程", "开始新战役后自动存档将更新本存档槽。", func(): _do("start_new_game"))
	else:
		_do("start_new_game")

func _confirm(title_text: String, message: String, action: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = title_text
	dialog.dialog_text = message
	dialog.ok_button_text = "确认"
	dialog.cancel_button_text = "取消"
	add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		action.call())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var phase: String = _snap.get("phase", "")
	match event.keycode:
		KEY_SPACE:
			if phase in ["camp", "world", "battle"]:
				_do("resume" if _snap.clock.paused else "pause")
		KEY_E:
			if phase == "battle":
				_do("issue_order", {"order": "E"})
		KEY_Q:
			if phase == "battle" and core.battle.orders_enabled:
				var id := _target_id
				if id.is_empty():
					for unit in core.battle.defender:
						if core.battle.can_focus(unit.id):
							id = unit.id
							break
				_do("issue_order", {"order": "Q", "target_id": id})
		KEY_ESCAPE:
			if phase == "prebattle":
				_do("go_to_world")
			elif phase in ["camp", "world", "battle"]:
				_do("pause")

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

	if eco.facilities.any(func(f): return f.type == "academy"):
		_show_research()
	_add_label(_right, "部队", Color("#d8ba75"), 19)
	for unit in arm.units:
		_add_label(_right, "%s　整备 %d" % [_unit_name(unit.type), int(unit.readiness)])
		if int(unit.readiness) < 100:
			var id: String = unit.id
			_add_button(_right, "复整 " + _unit_name(unit.type), func(): _do("restore_readiness", {"unit_id": id}))
		if arm.train_job.is_empty() and unlocks.has("M3") and unit.type != "siege":
			var id: String = unit.id
			_add_button(_right, "换装攻城队 · " + _unit_name(unit.type),
				func(): _do("refit", {"unit_id": id, "type": "siege"}))
	_add_label(_right, "军营作业", Color("#d8ba75"), 17)
	if not arm.train_job.is_empty():
		_progress["barracks_job"] = _add_label(_right, "", Color("#e9bc65"))
		_add_button(_right, "取消军营作业", func(): _do("cancel_barracks"))
	elif eco.facilities.any(func(f): return f.type == "barracks"):
		for type in _get_data_dict("unit_defs"):
			var definition: Dictionary = _get_data_dict("unit_defs")[type]
			if definition.unlock != "start" and not unlocks.has(definition.unlock):
				continue
			var target: String = type
			_add_button(_right, "训练 %s · %s" % [_unit_name(type), _cost_text(definition.train_cost)],
				func(): _do("train", {"type": target}))
		_add_button(_right, "应急征集 · 20粮 10钱", func(): _do("emergency"))
		if arm.units.filter(func(unit): return unit.readiness >= 60).size() < 3 and arm.units.size() >= 3:
			_add_button(_right, "基础整训 · 20粮", func(): _do("basic_drill"))
	_add_label(_right, "运输与订单", Color("#d8ba75"), 17)
	for shipment in log_data.shipments:
		_progress[shipment.id] = _add_label(_right, "", Color("#b4cdbc"))
	if unlocks.has("L1"):
		_add_button(_right, "停用自动收储" if log_data.auto_collect else "启用粮官自动收储",
			func(): _do("toggle_auto_collect"))
	if unlocks.has("E2"):
		_add_button(_right, "暂停军资续作" if eco.auto_produce else "配额生产 · %d军资" % core.economy.production_target,
			func(): _do("toggle_auto_produce"))
		var quota := HBoxContainer.new()
		for amount in [40, 80, 120]:
			var target: int = amount
			_add_button(quota, "%d 军资" % target,
				func(): _do("production_policy", {"target": target}))
		_right.add_child(quota)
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
		goal = "在天下接入已攻取的地区，或整备部队继续出征。"
	if unlocks.has("empire"):
		goal = "六国已统一。整备远征军，向世界战区推进。"
	_add_label(_center, goal, Color("#e2e5d9"), 19)
	_show_field("camp", 330)
	_add_spacer(_center, 3)
	_add_button(_center, "进入天下（征战）", func(): _do("go_to_world"), true)
	var paused: bool = _snap.clock.paused
	var speed := int(_snap.clock.speed)
	_add_button(_center, "继续" if paused else "暂停", func(): _do("resume" if paused else "pause"))
	_add_button(_center, "1× 速度" if speed == 1 else "2× 速度",
		func(): _do("set_speed", {"speed": 2 if speed == 1 else 1}))
	_add_button(_center, "存档", func(): _do("save"))
	_add_button(_center, "存档并回主菜单", func(): _do("return_to_title"))

func _show_research() -> void:
	_add_label(_right, "工学馆", Color("#d8ba75"), 19)
	if not _snap.research_queue.is_empty():
		_progress["research"] = _add_label(_right, "", Color("#e9bc65"))
		return
	for id in core.tech_defs.keys() + ["MIII"]:
		var check := core.research_status(id)
		if not check.ok:
			continue
		var chosen: String = id
		_add_button(_right, "%s · %s" % [check.tech.name, _cost_text(check.tech.cost)],
			func(): _do("research", {"tech_id": chosen}))
		_add_label(_right, check.tech.description, Color("#b5c9bc"), 13)
	for id in _snap.researched:
		if not _snap.economy.unlocks.has(id) and core.tech_defs.has(id):
			_add_label(_right, str(core.tech_defs[id].name) + " · 待试制", Color("#b5c9bc"), 13)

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
	if _progress.has("research"):
		var job: Dictionary = _snap.research_queue
		_progress.research.text = "%s · %.1f秒" % [job.name, float(job.ticks_left) / 10.0]
	for shipment in _snap.logistics.shipments:
		if _progress.has(shipment.id):
			_progress[shipment.id].text = "在途 %d%s · %.1f秒入仓" % [
				int(shipment.amount), _resource_name(shipment.resource), float(shipment.ticks_left) / 10.0]

## ── World map ───────────────────────────────────────────────────────────────

func _show_world() -> void:
	_add_label(_center, "天下 · 世界远征" if _snap.economy.unlocks.has("empire") else "天下 · 六国", Color("#ebc580"), 25)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 180
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_center.add_child(scroll)
	var entries := VBoxContainer.new()
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(entries)
	var map_state: Dictionary = _snap.map
	for id in _get_data_dict("nodes"):
		var definition: Dictionary = _get_data_dict("nodes")[id]
		var owned: bool = map_state.owned.has(id)
		var reachable: bool = core.map.is_reachable(id)
		var card := HBoxContainer.new()
		var name := "%s · %s" % [definition.year, definition.name]
		var info := _add_label(card, name, Color("#e2d2a6") if reachable else Color("#9a9d93"))
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var region: Dictionary = map_state.integrated.get(id, {})
		if not region.is_empty():
			_progress["region:" + id] = _add_label(card, "已安排接入", Color("#a3d4b2"))
		elif owned and definition.has("region_income"):
			var node_id: String = id
			_add_button(card, "仓驿直辖 · 20材 20钱", func():
				_do("integrate", {"node_id": node_id, "method": "direct"}))
			_add_button(card, "地方协作 · 10钱", func():
				_do("integrate", {"node_id": node_id, "method": "local"}))
		elif owned:
			_add_label(card, "已攻取", Color("#a3d4b2"))
		elif reachable:
			var node_id: String = id
			_add_button(card, "出征 · " + str(definition.name), func():
				_do("select_node", {"node_id": node_id}), true)
		else:
			_add_label(card, "尚未通路", Color("#9a9d93"))
		entries.add_child(card)
	_update_regions()
	_add_button(_center, "回营", func(): _do("go_to_camp"))
	if _snap.clock.paused:
		_add_button(_center, "继续模拟", func(): _do("resume"))
	_add_button(_center, "存档", func(): _do("save"))
	_add_button(_center, "存档并回主菜单", func(): _do("return_to_title"))

func _update_regions() -> void:
	if _snap.get("phase") != "world":
		return
	for id in _snap.map.integrated:
		if not _progress.has("region:" + id):
			continue
		var region: Dictionary = _snap.map.integrated[id]
		var ticks := int(region.get("setup_ticks", 0))
		_progress["region:" + id].text = "接入中 %.1f秒" % (ticks / 10.0) if ticks > 0 else (
			"已接入 · 每分钟 %d%s" % [int(region.amount), _resource_name(region.resource)])

func _show_prebattle() -> void:
	var node: Dictionary = _get_data_dict("nodes")[_snap.current_node]
	var roster: Dictionary = _snap.army
	var names := {"FL":"前左", "FC":"前中", "FR":"前右", "BL":"后左", "BC":"后中", "BR":"后右"}
	_add_label(_center, "战前 · " + str(node.name), Color("#ebc580"), 24)
	_add_label(_center, "先选部队，再选格位。弩队在前排遭近战时护甲降低10。", Color("#b5c9bc"), 16)
	_show_field("battle", 267)
	_preview_battle(node, roster)
	var grid := GridContainer.new()
	grid.columns = 3
	_center.add_child(grid)
	for slot in ArmyRoster.SLOTS:
		var id: String = roster.formation.get(slot, "")
		var unit := core.army.get_unit(id)
		var open: bool = slot in roster.open_slots
		var label := "%s\n%s" % [names[slot], _unit_name(unit.type) if not unit.is_empty() else ("空位" if open else "未开放")]
		var chosen: String = slot
		var button := _add_button(grid, label, func(): _choose_slot(chosen, id))
		button.custom_minimum_size = Vector2(100, 62)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = not open

	if node.has("scenario"):
		_add_label(_left, str(node.scenario), Color("#bebfaa"))
	_add_label(_left, "敌方编队", Color("#e8a690"), 19)
	for enemy in node.enemy:
		_add_label(_left, "%s · %s　耐久%d" % [names[enemy.slot], _unit_name(enemy.type), int(enemy.hp)])
	_add_label(_right, "可用部队", Color("#b5d6c0"), 19)
	for unit in roster.units:
		var id: String = unit.id
		var label := "%s · 整备%d%s" % [_unit_name(unit.type), int(unit.readiness), " · 已选" if id == _selected_unit else ""]
		var button := _add_button(_right, label, func():
			_selected_unit = id
			_refresh())
		button.disabled = int(unit.readiness) < 60
	_add_label(_right, "将领与谋士", Color("#d8ba75"), 16)
	for kind in ["hero", "advisor"]:
		for id in _get_data_dict(kind + "_defs"):
			var definition: Dictionary = _get_data_dict(kind + "_defs")[id]
			if not _snap.economy.unlocks.has(definition.unlock):
				continue
			var person: String = id
			var role: String = kind
			_add_button(_right, "%s · %s" % [definition.name, "已任命" if roster.get(kind + "_slot") == person else "任命"],
				func(): _do("assign_" + role, {role + "_id": person}))
	for key in node.get("routes", {}):
		var id: String = key
		_add_button(_left, str(node.routes[id].name) + (" · 已选" if _snap.route_choice == id else ""),
			func(): _do("choose_route", {"route_id": id}))
	var adviser: Dictionary = _get_data_dict("advisor_defs").get(roster.advisor_slot, {})
	for key in adviser.get("schemes", {}):
		var id: String = key
		var scheme: Dictionary = adviser.schemes[id]
		var name: String = {"supply_coord": "军需协调", "intake_plan": "接收预案",
			"scout": "先遣侦察", "break_formation": "破阵准备"}.get(id, id)
		_add_button(_right, name + " · " + _cost_text(scheme.cost) + (" · 已选" if _snap.scheme_choice == id else ""),
			func(): _do("choose_scheme", {"scheme_id": "" if _snap.scheme_choice == id else id}))
	_add_label(_center, "出征 · " + _cost_text(core.expedition_plan().cost), Color("#e7ba74"))
	_add_button(_center, "开战", func(): _do("start_battle"), true)
	_add_button(_center, "回天下", func(): _do("go_to_world"))

func _choose_slot(slot: String, current: String) -> void:
	if not _selected_unit.is_empty():
		var picked := _selected_unit
		_selected_unit = ""
		_do("place_unit", {"unit_id": picked, "slot": slot})
	elif not current.is_empty():
		_selected_unit = current
		_refresh()

## ── Battle ───────────────────────────────────────────────────────────────────

func _show_battle() -> void:
	var btl: Dictionary = _snap.get("battle", {})
	_show_field("battle", 310)
	_battle_summary = _add_label(_center,
		"交战 Tick%d CP%d/%d" % [btl.get("tick",0), btl.get("cp",0), btl.get("cp_max",3)],
		Color("#e8c060"), 18)

	## Attacker units
	_add_label(_left, "── 我方 ──", Color("#80c0e0"))
	for u in btl.get("attacker", []):
		var pct := int(float(u.hp) / float(maxi(1, u.max_hp)) * 100)
		_battle_labels[u.id] = _add_label(_left,
			"[%s] %s %d%% HP" % [u.slot, _unit_name(u.type), pct],
			Color("#80c0e0") if u.hp > 0 else Color("#555"), 13)

	## Defender units
	_add_label(_right, "── 敌方 ──", Color("#e08080"))
	for u in btl.get("defender", []):
		var pct := int(float(u.hp) / float(maxi(1, u.max_hp)) * 100)
		var row := HBoxContainer.new()
		_add_label_to(row,
			"[%s] %s %d%%" % [u.slot, _unit_name(u.type), pct],
			Color("#e08080") if u.hp > 0 else Color("#555"), 13)
		if u.hp > 0 and btl.orders_enabled:
			var tid: String = u.id
			_battle_focus_buttons[u.id] = _add_button_to(row, "集火",
				func():
					_target_id = tid
					_do("issue_order", {"order": "Q", "target_id": tid}))
		row.add_child(Label.new())
		_right.add_child(row)

	if btl.get("has_gate", false) or not btl.get("escort", {}).is_empty():
		_objective_label = _add_label(_right, "", Color("#f0a060"))

	if btl.orders_enabled:
		_q_label = _add_label(_center, "集火", Color("#e0d080"))
		_e_label = _add_label(_center, "坚守", Color("#80d0a0"))
		_add_button(_center, "E · 坚守", func(): _do("issue_order", {"order": "E"}))
		if _snap.economy.unlocks.has("G2"):
			_add_button(_left, "停用自动军令" if _snap.auto_orders_enabled else "启用自动军令",
				func(): _do("toggle_auto_orders"))
	_add_button(_center, "撤退", func(): _confirm("撤退", "撤退保留已付军资并结算整备损耗。", func(): _do("retreat")))
	var paused: bool = _snap.clock.paused
	_add_button(_center, "继续交战" if paused else "暂停交战", func(): _do("resume" if paused else "pause"))
	if _snap.map.first_wins.has("Q01"):
		var speed := int(_snap.clock.speed)
		_add_button(_center, "%d× 速度" % speed, func(): _do("set_speed", {"speed": 2 if speed == 1 else 1}))
	_add_button(_center, "存档", func(): _do("save"))
	_add_button(_center, "存档并回主菜单", func(): _do("return_to_title"))
	_on_battle_tick(btl.attacker, btl.defender)

## ── Result ───────────────────────────────────────────────────────────────────

func _show_result() -> void:
	var res: Dictionary = _snap.get("battle_result", {})
	var status: String = res.get("status", "?")
	var color := Color("#80e060") if status == "won" else Color("#e06060")
	_add_label(_center,
		"── %s ──" % ("🏆 胜利" if status=="won" else "💀 失败"), color, 24)
	var node: Dictionary = _get_data_dict("nodes").get(res.get("node_id", ""), {})
	_add_label(_center, str(node.get("name", "")), Color("#e2d2a6"), 20)
	var rewards: Dictionary = res.get("rewards", {})
	if not rewards.is_empty():
		_add_label(_center, "首胜奖励：", Color("#e8c060"))
		for res_key in rewards:
			_add_label(_center, "  %s +%d" % [_resource_name(res_key), int(rewards[res_key])], Color("#f0d090"))
	if res.get("han_protected", false):
		_add_label(_center, "韩章保护已返还出征费和全部参战整备", Color("#80c0ff"))
	if res.get("protection_exhausted", false):
		_add_label(_center, "韩章保护已用尽。回营后可整训或征集军资。", Color("#edb591"))
	if status != "won":
		_add_label(_center, str(res.get("reason", "撤回营地")) + "。检查损耗最大的一列和前排配置。", Color("#edb591"))
	if res.get("node_id") == "Q05" and status == "won":
		_add_label(_center, "李信加入 · 骑兵机动与集火增益", Color("#bce1bf"))
	_add_label(_right, "本场损耗", Color("#d8ba75"), 17)
	for loss in res.get("losses", []):
		var unit := core.army.get_unit(loss.unit_id)
		if not unit.is_empty():
			_add_label(_right, "%s · 耐久损失%d%% · 剩余整备%d" % [
				_unit_name(unit.type), roundi(float(loss.loss_ratio) * 100), int(unit.readiness)])
	_add_spacer(_center, 10)
	_add_button(_center, "回营", func(): _do("acknowledge_result"), true)
	if status == "won" and res.get("node_id") == "Q12" and not _snap.unification_seen:
		call_deferred("_show_unification")

func _show_unification() -> void:
	if is_instance_valid(_ceremony) or _snap.get("phase") != "result" or _snap.unification_seen:
		return
	_ceremony = ConquestUnificationScreen.new()
	_ceremony.finished.connect(func():
		_ceremony.queue_free()
		_ceremony = null
		_do("finish_unification"))
	add_child(_ceremony)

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
