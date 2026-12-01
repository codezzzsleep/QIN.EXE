class_name ConquestCore
extends Node
## Orchestrator. All game state mutations go through command().
## Sub-modules own their state; ConquestCore owns phase and routing.

signal state_changed(snapshot: Dictionary)
signal battle_event(events: Array)
signal battle_tick_signal(attacker: Array, defender: Array)
signal camp_tick_signal()
signal save_problem(reason: String)

const SCHEMA_VERSION := 1
const RULES_VERSION := "v1.0"
const SAVE_PATH := "user://conquest_court_v3.json"
const WEB_SAVE_KEY := "conquest_court_v3"
const LEGACY_SAVE_PATHS := ["user://conquest_royal_v2.json", "user://conquest_v1.json"]
const CourtScript = preload("res://scripts/conquest/conquest_lessons.gd")
const MERIT_RANKS := ["公士", "上造", "簪袅", "不更"]
const EXPRESS_GRAIN_COST := 6
const EXPRESS_GRAIN_TICKS := 24
const INITIAL_SUPPORT := 65
const GOVERNANCE_DELAY := 600
const DOMESTIC_ORDERS := {
	"relief": {"name": "开仓救济", "cost": {"food": 24}, "support": 12},
	"service": {"name": "减免徭役", "cost": {"money": 18}, "support": 8},
	"levy": {"name": "紧急征调", "gain": {"food": 12, "supplies": 6}, "support": -14}
}

## Sub-modules
var economy: CampEconomy
var logistics: Logistics
var army: ArmyRoster
var battle: BattleSim
var map: ConquestMap
var clock: SimClock

## Campaign state
var phase: String = "title"    ## title|camp|world|prebattle|battle|result
var current_node: String = ""  ## node being attacked
var expedition_snapshot: Dictionary = {}  ## cost paid for current battle
var pending_battle_id: String = ""
var battle_result: Dictionary = {}

## Han protection (first 2 losses in Q01/Q02 get refund)
var han_failures: Dictionary = {}  ## battle_id → true (refunded)
const HAN_PROTECTION_NODES := ["Q01", "Q02"]
const HAN_MAX_PROTECTION := 2

## Training job
var train_job: Dictionary = {}  ## The shared barracks action.
var _shipment_seq := 0
var _battle_seq := 0
var _settled: Dictionary = {}
var _receipts: Dictionary = {}
var _revision := 0
var _order_attempt: Dictionary = {}
var auto_orders_enabled := false
var tech_defs: Dictionary = {}
var research_queue: Dictionary = {}
var researched: Dictionary = {}
var unification_seen := false
var route_choice := ""
var scheme_choice := ""
var event_defs: Dictionary = {}
var event_jobs: Dictionary = {}
var completed_events: Dictionary = {}
var production_presets: Dictionary = {}
var port_office := ""
var detachments: Dictionary = {}
var detachment_receipts: Dictionary = {}
var royal_orders: Dictionary = {}
var merit_roll: Dictionary = {}
var public_support := INITIAL_SUPPORT
var next_domestic_order_tick := 0
var last_domestic_order := ""

const ROUTINES := {
	"patrol": {"name": "粮道巡护", "cost": {"food": 20, "supplies": 5},
		"ticks": 600, "reward": {"material": 30, "money": 20}},
	"port": {"name": "港路护运", "cost": {"food": 25, "supplies": 5},
		"ticks": 750, "reward": {"material": 20, "money": 35}}
}
var _manual_order_tick := -1
var _auto_save_count := 0
var _prebattle_was_paused := false

const CAMP_COMMANDS := ["manual_collect", "collect_from", "build", "upgrade", "cancel_construction",
	"assign_workers", "start_production", "cancel_production", "base_gather", "emergency",
	"train", "refit", "restore_readiness", "basic_drill", "cancel_barracks", "research", "production_policy", "fill_order", "toggle_auto_collect", "toggle_auto_produce",
	"issue_grain_warrant", "ratify_policy", "domestic_order"]

## Open slots (expand as campaign progresses)
var _open_slots: Array = ["FL", "FC", "BC"]

## Data
var _data: Dictionary = {}

## ── Lifecycle ───────────────────────────────────────────────────────────────

func _init() -> void:
	economy = CampEconomy.new()
	logistics = Logistics.new()
	army = ArmyRoster.new()
	battle = BattleSim.new()
	map = ConquestMap.new()
	clock = SimClock.new()
	clock.tick_fired.connect(_on_tick)

func _process(delta: float) -> void:
	if phase in ["camp", "world", "battle"]:
		clock.advance(delta)

func load_data(data: Dictionary) -> void:
	_data = _normalize_save(data.duplicate(true))
	data = _data
	tech_defs = _load_table("res://data/conquest/tech_data.json")
	event_defs = _load_table("res://data/conquest/events_data.json")
	economy.setup(data.get("initial_state", {}), data.get("facility_defs", {}))
	logistics.setup(data.get("transport", {}))
	army.setup(
		data.get("initial_state", {}),
		data.get("unit_defs", {}),
		data.get("hero_defs", {}),
		data.get("advisor_defs", {})
	)
	map.setup(data.get("nodes", {}))

func start_new_game() -> Dictionary:
	load_data(_data)  ## re-init from defaults
	phase = "camp"
	current_node = ""
	expedition_snapshot = {}
	pending_battle_id = ""
	battle_result = {}
	han_failures = {}
	train_job = {}
	_open_slots = ["FL", "FC", "BC"]
	_shipment_seq = 0
	_battle_seq = 0
	_settled.clear()
	_receipts.clear()
	_revision = 0
	_order_attempt.clear()
	_auto_save_count = 0
	auto_orders_enabled = false
	research_queue.clear()
	researched.clear()
	event_jobs.clear()
	completed_events.clear()
	production_presets.clear()
	port_office = ""
	detachments.clear()
	detachment_receipts.clear()
	royal_orders.clear()
	merit_roll.clear()
	public_support = INITIAL_SUPPORT
	next_domestic_order_tick = 0
	last_domestic_order = ""
	unification_seen = false
	route_choice = ""
	scheme_choice = ""
	economy.add_unlock("start")
	_refresh_camp_unlocks()
	_manual_order_tick = -1
	_prebattle_was_paused = false
	clock.restore({})
	clock.resume()
	return {"ok": true}

## ── Main command dispatcher ─────────────────────────────────────────────────

func command(cmd: String, payload: Dictionary = {}) -> Dictionary:
	var id := str(payload.get("command_id", ""))
	if not id.is_empty() and _receipts.has(id):
		return _receipts[id].duplicate(true)
	if payload.has("expected_revision") and int(payload.expected_revision) != _revision:
		return {"ok": false, "reason": "状态已更新，请查看最新情况"}
	var result := _dispatch(cmd, payload)
	if result.get("ok", false):
		if cmd not in ["save", "load"]:
			_revision += 1
		if not id.is_empty():
			_receipts[id] = result.duplicate(true)
		if cmd in ["start_battle", "retreat", "acknowledge_result", "integrate", "finish_unification",
				"issue_grain_warrant", "ratify_policy", "invest_merit", "domestic_order"]:
			_auto_save()
		_emit()
	return result

func _dispatch(cmd: String, payload: Dictionary) -> Dictionary:
	if cmd in CAMP_COMMANDS and phase != "camp":
		return {"ok": false, "reason": "请回营处理这项事务"}
	match cmd:
		"start_new_game":
			if phase != "title":
				return {"ok": false, "reason": "先返回主菜单"}
			return start_new_game()
		"return_to_title":
			if phase != "title":
				var saved := _save()
				if not saved.ok:
					return saved
			phase = "title"
			clock.pause()
			return {"ok": true}
		"set_speed":
			clock.set_speed(int(payload.get("speed", 1)))
			return {"ok": true}
		"pause":
			clock.pause()
			return {"ok": true}
		"resume":
			if phase not in ["battle", "camp", "world"]:
				return {"ok": false, "reason": "当前阶段不能运行"}
			clock.resume()
			return {"ok": true}
		"manual_collect", "collect_from":
			return _cmd_collect(payload.get("facility_id", ""),
			                    payload.get("shipment_id", ""))
		"issue_grain_warrant":
			return _issue_grain_warrant(str(payload.get("order", "")))
		"ratify_policy":
			return _ratify_policy(str(payload.get("node_id", "")), str(payload.get("order", "")))
		"domestic_order":
			return _domestic_order(str(payload.get("order", "")))
		"invest_merit":
			return _invest_merit(str(payload.get("unit_id", "")))
		"build":
			return _cmd_build(payload.get("type", ""), payload.get("id", ""))
		"assign_workers":
			return economy.set_workers(
				payload.get("facility_id", ""), int(payload.get("count", 0)),
				bool(payload.get("immediate", false)))
		"start_production":
			return economy.start_production(payload.get("facility_id", ""))
		"cancel_production":
			return economy.cancel_production(payload.get("facility_id", ""))
		"upgrade":
			return economy.start_upgrade(payload.get("facility_id", ""))
		"cancel_construction":
			return economy.cancel_construction()
		"base_gather":
			return economy.gather_material()
		"emergency":
			return _cmd_emergency()
		"research":
			return _start_research(str(payload.get("tech_id", "")))
		"production_policy":
			var target := int(payload.get("target", 0))
			if not economy.has_unlock("E2") or target < 1:
				return {"ok": false, "reason": "请先取得军需配额并输入正数"}
			economy.production_target = target
			if payload.get("floor") is Dictionary:
				for resource in economy.production_floor:
					economy.production_floor[resource] = maxi(0, int(payload.floor.get(resource, economy.production_floor[resource])))
			return {"ok": true}
		"choose_route":
			return _choose_preparation(str(payload.get("route_id", "")), true)
		"choose_scheme":
			return _choose_preparation(str(payload.get("scheme_id", "")), false)
		"refit":
			return _cmd_refit(str(payload.get("unit_id", "")), str(payload.get("type", "")))
		"finish_unification":
			if not economy.has_unlock("empire"):
				return {"ok": false, "reason": "六国尚未统一"}
			unification_seen = true
			return {"ok": true}
		"toggle_auto_produce":
			if not economy.has_unlock("E2"):
				return {"ok": false, "reason": "先统一韩国并完成一批军资"}
			economy.auto_produce = not economy.auto_produce
			return {"ok": true}
		"train":
			return _cmd_train(payload.get("type", ""), payload.get("unit_id", ""))
		"place_unit":
			if phase not in ["camp", "prebattle"]:
				return {"ok": false, "reason": "当前无法调整编队"}
			return army.place_unit(
				payload.get("unit_id", ""), payload.get("slot", ""), _open_slots)
		"clear_slot":
			if phase not in ["camp", "prebattle"]:
				return {"ok": false, "reason": "当前无法调整编队"}
			army.clear_slot(payload.get("slot", ""))
			return {"ok": true}
		"assign_hero":
			if phase not in ["camp", "prebattle"]:
				return {"ok": false, "reason": "仅营地和战前可任命"}
			var id := str(payload.get("hero_id", ""))
			if detachments.values().any(func(job): return job.hero == id):
				return {"ok": false, "reason": "该主将正在副军任职"}
			return army.assign_hero(id, economy._unlocks)
		"assign_advisor":
			if phase not in ["camp", "prebattle"]:
				return {"ok": false, "reason": "仅营地和战前可任命"}
			var assigned := army.assign_advisor(payload.get("advisor_id", ""), economy._unlocks)
			if assigned.ok:
				scheme_choice = ""
			return assigned
		"select_node":
			return _cmd_select_node(payload.get("node_id", ""))
		"start_battle":
			return _cmd_start_battle(payload.get("battle_id", ""))
		"toggle_auto_orders":
			if not economy.has_unlock("G2"):
				return {"ok": false, "reason": "邯郸阵线首胜后开放自动军令"}
			auto_orders_enabled = not auto_orders_enabled
			return {"ok": true, "enabled": auto_orders_enabled}
		"issue_order":
			return _cmd_issue_order(
				payload.get("order", ""), payload.get("target_id", ""))
		"retreat":
			return _cmd_retreat()
		"acknowledge_result":
			return _cmd_ack_result(str(payload.get("destination", "camp")))
		"integrate":
			if phase != "world":
				return {"ok": false, "reason": "请在天下界面选择领地"}
			var id := str(payload.get("node_id", ""))
			var method := str(payload.get("method", "direct"))
			var integrated := map.integrate(id, method, economy, integration_discount(id))
			if integrated.ok:
				_change_support(integration_support(method))
			return integrated
		"toggle_route":
			if phase != "world" or not economy.has_unlock("G3"):
				return {"ok": false, "reason": "天下界面的帝国调配开放后可调整"}
			return map.toggle_route(str(payload.get("node_id", "")))
		"trigger_event":
			return _start_event(str(payload.get("event_id", "")))
		"production_preset":
			return _production_preset(int(payload.get("slot", 0)), bool(payload.get("store", false)))
		"appoint_port":
			return _appoint_port(str(payload.get("node_id", "")))
		"dispatch_detachment":
			return _send_detachment(payload)
		"recall_detachment":
			if not detachments.has(payload.get("id", "")):
				return {"ok": false, "reason": "任务不存在"}
			detachments[payload.id].recall = true
			return {"ok": true}
		"equip_module":
			return _equip_module(str(payload.get("unit_id", "")), str(payload.get("module", "")))
		"restore_readiness":
			return _cmd_recover(payload.get("unit_id", ""))
		"basic_drill":
			return _cmd_basic_drill()
		"cancel_barracks":
			return _cmd_cancel_barracks()
		"fill_order":
			return _cmd_fill_order(payload.get("order_id", ""))
		"toggle_auto_collect":
			if not logistics.auto_collect and not economy.has_unlock("L1"):
				return {"ok": false, "reason": "首胜前哨、两次手动入仓并给材场分配工组后开放"}
			logistics.auto_collect = not logistics.auto_collect
			return {"ok": true, "auto_collect": logistics.auto_collect}
		"go_to_world":
			if phase == "camp":
				phase = "world"
				return {"ok": true}
			if phase == "prebattle":
				phase = "world"
				current_node = ""
				if not _prebattle_was_paused:
					clock.resume()
				return {"ok": true}
			return {"ok": false, "reason": "当前不能进入天下"}
		"go_to_camp":
			if phase in ["world", "result"]:
				phase = "camp"
				clock.resume()
				return {"ok": true}
			return {"ok": false, "reason": "当前阶段不能回营"}
		"save":
			return _save()
		"load":
			return _load(bool(payload.get("backup", false)))
	return {"ok": false, "reason": "未知命令: " + cmd}

## ── Camp economy commands ──────────────────────────────────────────────────

func _cmd_collect(fid: String, sid: String, travel_ticks: int = 0) -> Dictionary:
	var facility := economy.get_facility(fid)
	var generated := sid.is_empty()
	if generated:
		sid = "manual_%d" % (_shipment_seq + 1)
	var result := logistics.dispatch(fid, economy.resource_at(facility),
		int(facility.get("local_buffer", 0)), economy, sid, false, travel_ticks)
	if result.ok and generated:
		_shipment_seq += 1
	return result

func _issue_grain_warrant(order: String) -> Dictionary:
	if royal_orders.has("Q01") or economy.has_unlock("first_collect"):
		return {"ok": false, "reason": "首道仓符已发"}
	if order not in ["routine", "express"]:
		return {"ok": false, "reason": "请定车程"}
	var express := order == "express"
	var cost := {"money": EXPRESS_GRAIN_COST} if express else {}
	if not economy.can_spend(cost):
		return {"ok": false, "reason": "公帑不足"}
	var result := _cmd_collect("farm_0", "", EXPRESS_GRAIN_TICKS if express else 0)
	if result.ok:
		economy.pay(cost)
		royal_orders["Q01"] = order
	return result

func _ratify_policy(id: String, order: String) -> Dictionary:
	if id != CourtScript.next_lesson(map.first_wins) or not CourtScript.COURT.has(id) or royal_orders.has(id):
		return {"ok": false, "reason": "此议已定或尚未提交"}
	if order not in ["fund", "retain"]:
		return {"ok": false, "reason": "请定廷议"}
	if id == "Q03" and order == "fund" and not map.integrated.has("Q02"):
		return {"ok": false, "reason": "须先接入韩地粮道"}
	if order == "fund" and not economy.pay(CourtScript.COURT[id].cost):
		return {"ok": false, "reason": "公帑不足"}
	royal_orders[id] = order
	return {"ok": true}

func domestic_order_status(id: String) -> Dictionary:
	var order: Dictionary = DOMESTIC_ORDERS.get(id, {})
	if order.is_empty():
		return {"ok": false, "reason": "没有这项政令"}
	if clock.tick < next_domestic_order_tick:
		return {"ok": false, "reason": "上道政令还在执行"}
	if support_delta(int(order.support)) == 0:
		return {"ok": false, "reason": "民心已满" if int(order.support) > 0 else "民心已降到底"}
	if not economy.can_spend(order.get("cost", {})):
		return {"ok": false, "reason": "库存不足"}
	for resource in order.get("gain", {}):
		if economy.dispatch_space(resource) < int(order.gain[resource]):
			return {"ok": false, "reason": "仓库没有足够空位"}
	return {"ok": true}

func _domestic_order(id: String) -> Dictionary:
	var check := domestic_order_status(id)
	if not check.ok:
		return check
	var order: Dictionary = DOMESTIC_ORDERS[id]
	economy.pay(order.get("cost", {}))
	economy.add(order.get("gain", {}))
	var delta := _change_support(int(order.support))
	next_domestic_order_tick = clock.tick + GOVERNANCE_DELAY
	last_domestic_order = id
	return {"ok": true, "support_delta": delta}

func _change_support(amount: int) -> int:
	var delta := support_delta(amount)
	public_support += delta
	return delta

func support_delta(amount: int) -> int:
	return clampi(public_support + amount, 0, 100) - public_support

func integration_support(method: String) -> int:
	return 4 if method == "local" else -2

func support_income_percent(delta := 0) -> int:
	var support := public_support + delta
	if support >= 75:
		return 120
	return 80 if support < 45 else 100

func recruitment_ticks(type: String) -> int:
	var base := int(_data.get("unit_defs", {}).get(type, {}).get("train_ticks", 50))
	return ceili(base * (200 - support_income_percent()) / 100.0)

func merit_offer(id: String) -> Dictionary:
	var record: Dictionary = merit_roll.get(id, {})
	var rank := int(record.get("rank", 0))
	if int(record.get("pending", 0)) <= 0 or rank >= MERIT_RANKS.size() or not army.is_free(id):
		return {}
	return {"name": MERIT_RANKS[rank], "money": 4 + 2 * rank}

func _invest_merit(id: String) -> Dictionary:
	if phase not in ["camp", "result"]:
		return {"ok": false, "reason": "请回廷议爵"}
	var offer := merit_offer(id)
	if offer.is_empty():
		return {"ok": false, "reason": "此队暂无待叙军功"}
	if not economy.pay({"money": offer.money}):
		return {"ok": false, "reason": "公帑不足"}
	merit_roll[id].rank += 1
	merit_roll[id].pending -= 1
	var unit := army.get_unit(id)
	army.restore_free(id, mini(100, int(unit.readiness) + 12))
	return {"ok": true, "rank": offer.name}

func _cmd_build(ftype: String, fid: String) -> Dictionary:
	if fid.is_empty():
		fid = ftype + "_" + str(economy.facilities.size())
	return economy.start_build(ftype, fid)

func _cmd_train(utype: String, uid: String) -> Dictionary:
	if uid.is_empty():
		uid = "u_" + utype + "_" + str(army.units.size())
	if not economy.has_facility("barracks"):
		return {"ok": false, "reason": "先建军营"}
	if not train_job.is_empty():
		return {"ok": false, "reason": "军营正在作业"}
	if not army.get_unit(uid).is_empty():
		return {"ok": false, "reason": "部队 ID 已使用"}
	var r := army.start_train(utype, economy, uid)
	if r.get("ok", false):
		train_job = {
			"unit_id": uid, "type": utype, "action": "train",
			"cost": _data.unit_defs[utype].train_cost.duplicate(),
			"ticks_left": recruitment_ticks(utype)
		}
		r.train_ticks = train_job.ticks_left
	return r

func _cmd_emergency() -> Dictionary:
	if not train_job.is_empty() or not economy.has_facility("barracks"):
		return {"ok": false, "reason": "需要空闲的军营"}
	var barracks: Dictionary = economy.facilities.filter(func(item): return item.type == "barracks")[0]
	if int(barracks.local_buffer) + 8 > int(barracks.local_cap):
		return {"ok": false, "reason": "军营本地仓满"}
	if not economy.pay({"food": 20, "money": 10}):
		return {"ok": false, "reason": "应急征集需要 20 粮和 10 钱"}
	barracks.output_reserved = 8
	train_job = {"action": "emergency", "facility_id": barracks.id, "ticks_left": 200,
		"cost": {"food": 20, "money": 10}}
	return {"ok": true}

func _cmd_recover(id: String) -> Dictionary:
	if not train_job.is_empty() or not economy.has_facility("barracks"):
		return {"ok": false, "reason": "需要空闲的军营"}
	var cost := army.readiness_cost(id)
	if cost.is_empty() or int(cost.food) == 0 or not army.is_free(id):
		return {"ok": false, "reason": "请选择需要复整的部队"}
	if not economy.pay(cost):
		return {"ok": false, "reason": "复整需要粮和军资，可先使用基础整训或应急征集"}
	var at_port := map.integrated.keys().any(func(node): return map.connected(node) and map.nodes[node].get("port", false))
	train_job = {"action": "recover", "targets": [id], "target": 100, "cost": cost,
		"ticks_left": 120 if economy.has_unlock("E6") and at_port else 200}
	return {"ok": true}

func _cmd_basic_drill() -> Dictionary:
	if not train_job.is_empty() or not economy.has_facility("barracks"):
		return {"ok": false, "reason": "需要空闲的军营"}
	var units := army.units.filter(func(unit): return army.is_free(unit.id))
	units.sort_custom(func(a, b): return a.readiness < b.readiness if a.readiness != b.readiness else a.id < b.id)
	if units.size() < 3 or units.filter(func(unit): return unit.readiness >= 60).size() >= 3:
		return {"ok": false, "reason": "至少拥有三队且当前无法编出三支整备≥60的部队时可整训"}
	if not economy.pay({"food": 20}):
		return {"ok": false, "reason": "整训需要20粮"}
	train_job = {"action": "recover", "targets": [units[0].id, units[1].id, units[2].id],
		"target": 60, "cost": {"food": 20}, "ticks_left": 200}
	return {"ok": true}

func _cmd_cancel_barracks() -> Dictionary:
	if train_job.is_empty():
		return {"ok": false, "reason": "军营没有作业"}
	economy.add(train_job.get("cost", {}), "barracks_refund")
	if train_job.get("action") == "emergency":
		economy.get_facility(train_job.facility_id).output_reserved = 0
	army.barracks_busy = false
	train_job = {}
	return {"ok": true}

## ── World/battle commands ──────────────────────────────────────────────────

func _cmd_select_node(nid: String) -> Dictionary:
	if phase != "world":
		return {"ok": false, "reason": "先进入天下界面"}
	var blocked := node_block_reason(nid)
	if not blocked.is_empty():
		return {"ok": false, "reason": blocked}
	var node_def: Dictionary = _data.get("nodes", {}).get(nid, {})
	if node_def.is_empty():
		return {"ok": false, "reason": "节点不存在"}
	if map.owned.has(nid):
		return {"ok": false, "reason": "该节点已攻取"}
	route_choice = ""
	scheme_choice = ""
	current_node = nid
	phase = "prebattle"
	_prebattle_was_paused = clock.paused
	clock.pause()
	_open_slots = map.open_formation_slots()
	return {"ok": true, "node": node_def.get("name", nid)}

func deployment_status() -> Dictionary:
	if phase != "prebattle":
		return {"ok": false, "reason": "先在战前界面确认"}
	if not train_job.is_empty():
		for unit in army.units_in_formation():
			if unit.id in train_job.get("targets", []):
				return {"ok": false, "reason": "编队中有军营正在整备的部队"}
	return army.can_deploy(int(map.nodes.get(current_node, {}).get("min_units", 3)))

func _cmd_start_battle(bid: String) -> Dictionary:
	if not bid.is_empty() and (bid == pending_battle_id or _settled.has(bid)):
		return {"ok": true, "battle_id": bid, "duplicate": true}
	var check := deployment_status()
	if not check.ok:
		return check
	if bid.is_empty():
		bid = "battle_%s_%d" % [current_node, _battle_seq + 1]
	var preparation := expedition_plan()
	var cost: Dictionary = preparation.cost
	if not economy.pay(cost):
		return {"ok": false, "reason": "出征费用不足，请按战前清单补充"}
	var node_def: Dictionary = preparation.node
	_battle_seq += 1
	_order_attempt.clear()
	expedition_snapshot = {"node": current_node, "cost": cost.duplicate(), "battle_id": bid,
		"hero": army.hero_slot, "advisor": army.advisor_slot, "scheme": scheme_choice, "route": route_choice}
	pending_battle_id = bid
	battle.begin(bid, army.formation.duplicate(), node_def, _battle_modifiers(), preparation.scheme,
		_data.get("unit_defs", {}), army)
	phase = "battle"
	clock.set_speed(1)
	clock.resume()
	return {"ok": true, "battle_id": bid}

func _battle_modifiers(include_general := true) -> Dictionary:
	var hero_def: Dictionary = _data.get("hero_defs", {}).get(army.hero_slot, {}) if include_general else {}
	var modifiers: Dictionary = hero_def.get("passive", {}).duplicate()
	var hold: Dictionary = hero_def.get("order_bonus", {}).get("E", {})
	modifiers["hold_bonus_ticks"] = int(hold.get("duration_bonus", 0))
	modifiers["hold_infantry_armor"] = int(hold.get("infantry_armor_bonus", 0))
	modifiers["hold_cavalry_armor"] = int(hold.get("cavalry_armor_bonus", 0))
	modifiers["focus_cavalry_bonus"] = float(hero_def.get("order_bonus", {}).get("Q", {}).get("cavalry_attack_bonus", 0.0))
	modifiers["focus_siege_bonus"] = float(hero_def.get("order_bonus", {}).get("Q", {}).get("siege_work_bonus", 0.0))
	modifiers["unit_multiplier"] = 1.45 if economy.has_unlock("MIII") else (1.2 if economy.has_unlock("M4") else 1.0)
	return modifiers

func company_power(unit: Dictionary, include_general := false) -> int:
	var definition: Dictionary = _data.unit_defs.get(unit.type, {})
	return BattleSim.combat_value(BattleSim.entry_stats(definition, int(unit.readiness),
		_battle_modifiers(include_general), unit.type))

func formation_power() -> int:
	var power := 0
	for unit in army.units_in_formation():
		if army.is_free(unit.id) and int(unit.readiness) >= 60:
			power += company_power(unit, true)
	return power

func military_power() -> int:
	var power := 0
	for unit in army.units:
		power += company_power(unit)
	return power

func _cmd_issue_order(order: String, target_id: String) -> Dictionary:
	if phase != "battle":
		return {"ok": false, "reason": "战斗未进行"}
	_manual_order_tick = clock.tick + 1
	if not battle.orders_enabled:
		return {"ok": false, "reason": "前哨战后开放军令"}
	if clock.paused:
		if order not in ["Q", "E"]:
			return {"ok": false, "reason": "未知军令"}
		_order_attempt = {"order": order, "target": target_id}
		return {"ok": true, "queued": true}
	return battle.issue_order(order, target_id)

func _cmd_retreat() -> Dictionary:
	if phase != "battle":
		return {"ok": false, "reason": "战斗未进行"}
	battle.retreat()
	clock.pause()
	_finish_battle()
	return {"ok": true}

func _cmd_ack_result(destination: String) -> Dictionary:
	if phase != "result":
		return {"ok": false, "reason": "当前不在结算页"}
	if destination not in ["camp", "world"]:
		return {"ok": false, "reason": "请选择返回营地或天下"}
	phase = destination
	clock.resume()
	return {"ok": true}

## ── Fill economy order ─────────────────────────────────────────────────────

func _cmd_fill_order(order_id: String) -> Dictionary:
	for order in _data.get("economy_orders", []):
		if order.get("id") != order_id:
			continue
		var unlock: String = order.get("unlock", "")
		if not unlock.is_empty() and not economy.has_unlock(unlock):
			return {"ok": false, "reason": "订单尚未解锁"}
		var inp: Dictionary = order.get("input", {})
		if not economy.reserve(inp):
			return {"ok": false, "reason": "资源不足"}
		economy.commit(inp)
		economy.add(order.get("output", {}))
		return {"ok": true}
	return {"ok": false, "reason": "订单不存在"}

## ── Tick handler ───────────────────────────────────────────────────────────

func _on_tick(tick_num: int) -> void:
	var previous_phase := phase
	for facility in economy.facilities:
		economy.tick_production(facility)
	var construction := economy.tick_construction()
	if construction.get("finished", false):
		_on_facility_built(construction.facility)
	if not train_job.is_empty():
		train_job.ticks_left -= 1
		if int(train_job.ticks_left) <= 0:
			if train_job.get("action") == "emergency":
				var barracks := economy.get_facility(train_job.facility_id)
				barracks.local_buffer += 8
				barracks.output_reserved = 0
			elif train_job.get("action") == "recover":
				for id in train_job.targets:
					army.restore_free(id, int(train_job.target))
			elif train_job.get("action") == "refit":
				army.refit_unit(train_job.unit_id, train_job.type)
			else:
				army.finish_train(train_job.unit_id, train_job.type)
			train_job = {}
	var arrived := logistics.tick(economy)
	if arrived.any(func(shipment): return not shipment.automatic and shipment.resource == "food"):
		economy.add_unlock("first_collect")
	for shipment in arrived:
		if shipment.resource == "supplies" and economy.get_facility(shipment.facility_id).get("type") == "workshop":
			economy.add_unlock("workshop_supplies_delivered")
	economy.flush_pending()
	_refresh_camp_unlocks()
	logistics.auto_tick(economy, tick_num)
	map.tick_income(economy, logistics, support_income_percent())
	_tick_research()
	_tick_events()
	_tick_detachments()
	if phase == "battle":
		if not _order_attempt.is_empty():
			var order := battle.issue_order(_order_attempt.order, _order_attempt.target)
			if not order.ok:
				save_problem.emit(order.reason)
			_order_attempt.clear()
		elif auto_orders_enabled and _manual_order_tick != tick_num:
			_run_auto_order()
		var events := battle.advance_tick()
		if not events.is_empty():
			battle_event.emit(events)
		if battle.status in ["won", "lost", "retreated"]:
			clock.pause()
			_finish_battle()
		else:
			var frame := battle.snapshot()
			battle_tick_signal.emit(frame.attacker, frame.defender)
	else:
		camp_tick_signal.emit()
	if phase != previous_phase:
		_auto_save()
		_emit()
	elif tick_num % 100 == 0:
		_auto_save()

func _run_auto_order() -> void:
	if not battle.orders_enabled:
		return
	var threatened := battle.attacker.any(func(unit):
		return unit.slot in BattleSim.FRONT and unit.hp > 0 and unit.hp * 100 < unit.max_hp * 35)
	if threatened and battle.order_e.is_empty() and battle.cp >= 1:
		battle.issue_order("E")
	elif battle.cp == BattleSim.CP_MAX:
		var available := battle.defender.filter(func(unit): return battle.can_focus(unit.id))
		available.sort_custom(func(a, b): return a.hp < b.hp if a.hp != b.hp else a.id < b.id)
		for unit in available:
			if battle.order_q.get("target_id", "") != unit.id:
				battle.issue_order("Q", unit.id)
				break

func node_block_reason(id: String) -> String:
	if not map.is_reachable(id):
		return "前置据点尚未攻取"
	var node: Dictionary = map.nodes[id]
	var connection := str(node.get("connected_prereq", ""))
	if not connection.is_empty() and not map.connected(connection):
		return "等待前一战区核心据点接入"
	for id_required in node.get("required_facilities", []):
		if not economy.has_facility(id_required):
			return "需要 " + str(economy._defs.get(id_required, {}).get("name", id_required))
	for id_required in node.get("required_unlocks", []):
		if not economy.has_unlock(id_required):
			return "先完成远洋试航"
	return ""

func integration_discount(id: String) -> int:
	return 10 if id == "Q02" and completed_events.has("S01") else 0

func event_status(id: String) -> Dictionary:
	var definition: Dictionary = event_defs.get(id, {})
	if definition.is_empty():
		return {"ok": false, "reason": "未知短事件"}
	if completed_events.has(id) or event_jobs.has(id):
		return {"ok": false, "reason": "任务已经安排"}
	if not map.first_wins.has(definition.after):
		return {"ok": false, "reason": "下一阶段开放"}
	var required: String = definition.get("required_research", "")
	if not required.is_empty() and not researched.has(required):
		return {"ok": false, "reason": "先完成研究 " + required}
	for type in definition.get("required_facilities", []):
		if not economy.has_facility(type):
			return {"ok": false, "reason": "缺少船坞或海外仓"}
	if not economy.can_spend(definition.cost):
		return {"ok": false, "reason": "任务物资不足"}
	return {"ok": true, "event": definition}

func _start_event(id: String) -> Dictionary:
	if phase not in ["camp", "world"]:
		return {"ok": false, "reason": "请在营地或天下启动任务"}
	var check := event_status(id)
	if not check.ok:
		return check
	var definition: Dictionary = check.event
	economy.pay(definition.cost)
	if int(definition.ticks) == 0:
		_complete_event(id)
	else:
		event_jobs[id] = {"ticks_left": int(definition.ticks)}
	return {"ok": true, "event_id": id}

func _tick_events() -> void:
	for id in event_jobs.keys():
		event_jobs[id].ticks_left -= 1
		if int(event_jobs[id].ticks_left) <= 0:
			event_jobs.erase(id)
			_complete_event(id)

func _complete_event(id: String) -> void:
	completed_events[id] = true
	var unlock: String = event_defs[id].get("unlock_on_finish", "")
	if not unlock.is_empty():
		economy.add_unlock(unlock)
	if id == "S06":
		production_presets[1] = {"target": economy.production_target, "floor": economy.production_floor.duplicate()}
		economy.add({"money": 20}, "event_S06")

func _production_preset(slot: int, store: bool) -> Dictionary:
	if not economy.has_unlock("G6") or slot not in [1, 2] or phase != "camp":
		return {"ok": false, "reason": "取得天下会计后可在营地管理两套配额"}
	if store:
		production_presets[slot] = {"target": economy.production_target, "floor": economy.production_floor.duplicate()}
	elif production_presets.has(slot):
		economy.production_target = int(production_presets[slot].target)
		economy.production_floor = production_presets[slot].floor.duplicate()
	else:
		return {"ok": false, "reason": "配额未保存"}
	return {"ok": true}

func _appoint_port(id: String) -> Dictionary:
	if phase != "world" or not economy.has_unlock("hire_port") or not map.connected(id) or not map.nodes[id].get("port", false):
		return {"ok": false, "reason": "取得港务官后可委任到已接入港口"}
	if map.integrated.has(port_office):
		map.integrated[port_office].port_bonus = 0
	port_office = id
	map.integrated[id].port_bonus = 2
	return {"ok": true}

func _send_detachment(payload: Dictionary) -> Dictionary:
	if not economy.has_unlock("G5") or phase not in ["camp", "world"]:
		return {"ok": false, "reason": "副军委派尚未开放"}
	var id := str(payload.get("id", ""))
	if id.is_empty():
		return {"ok": false, "reason": "需要明确的副军任务 ID"}
	if detachment_receipts.has(id):
		return {"ok": true, "duplicate": true, "id": id}
	if detachments.size() >= 2:
		return {"ok": false, "reason": "最多两支副军并行"}
	var node := str(payload.get("node_id", ""))
	var template := str(payload.get("template", ""))
	var hero := str(payload.get("hero_id", ""))
	var ids: Array = payload.get("unit_ids", [])
	var def: Dictionary = ROUTINES.get(template, {})
	var person: Dictionary = _data.hero_defs.get(hero, {})
	if def.is_empty() or not map.connected(node) or (template == "port" and not map.nodes[node].get("port", false)):
		return {"ok": false, "reason": "选择已接入且支持此任务的据点"}
	if person.is_empty() or not economy.has_unlock(person.unlock) or army.hero_slot == hero:
		return {"ok": false, "reason": "需要一位空闲主将"}
	if detachments.values().any(func(job): return job.hero == hero):
		return {"ok": false, "reason": "该主将已有副军"}
	if ids.size() != 3 or ids[0] == ids[1] or ids[1] == ids[2] or ids[0] == ids[2]:
		return {"ok": false, "reason": "请选择三支不同的预备队"}
	for unit_id in ids:
		var unit := army.get_unit(unit_id)
		if unit.is_empty() or not army.is_free(unit_id) or int(unit.readiness) < 60 or unit_id in army.formation.values() or unit_id in train_job.get("targets", []):
			return {"ok": false, "reason": "不能委派阵内、整备不足或已占用的部队"}
	if not economy.pay(def.cost):
		return {"ok": false, "reason": "副军物资不足"}
	army.lock_detachment(ids, id)
	detachments[id] = {"id": id, "node": node, "template": template, "hero": hero,
		"units": ids.duplicate(), "elapsed": 0, "recall": false, "runs": clampi(int(payload.get("runs", 1)), 1, 3),
		"run": 1}
	detachment_receipts[id] = true
	return {"ok": true, "id": id}

func _tick_detachments() -> void:
	for id in detachments.keys():
		var job: Dictionary = detachments[id]
		var def: Dictionary = ROUTINES[job.template]
		job.elapsed += 1
		var complete := int(job.elapsed) >= int(def.ticks)
		var recalled := bool(job.recall) and int(job.elapsed) % 150 == 0
		if not complete and not recalled:
			continue
		var receipt := "detachment_%s_%d" % [id, int(job.run)]
		if complete:
			economy.add(def.reward, receipt)
		else:
			var refund := {}
			for resource in def.cost:
				refund[resource] = int(def.cost[resource]) - ceili(float(def.cost[resource]) * int(job.elapsed) / int(def.ticks))
			economy.add(refund, receipt + "_refund")
		army.release_detachment(job.units)
		var ready: bool = job.units.all(func(unit_id): return int(army.get_unit(unit_id).readiness) >= 60)
		var room := economy.dispatch_space("material") >= int(def.reward.get("material", 0))
		if complete and not recalled and int(job.runs) > 1 and ready and room and map.connected(job.node) and economy.pay(def.cost):
			army.lock_detachment(job.units, id)
			job.elapsed = 0
			job.runs -= 1
			job.run += 1
		else:
			detachments.erase(id)

func _equip_module(id: String, module: String) -> Dictionary:
	if phase != "camp" or not army.is_free(id):
		return {"ok": false, "reason": "回营后调整空闲部队的装备"}
	var unit := army.get_unit(id)
	if unit.is_empty():
		return {"ok": false, "reason": "部队不存在"}
	if not module.is_empty():
		var expected: String = {"archer":"M5", "siege":"M6"}.get(unit.type, "")
		if module != expected or not economy.has_unlock(module):
			return {"ok": false, "reason": "请先完成对应试制"}
	army.equip_module(id, module)
	return {"ok": true}

func _load_table(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func research_status(id: String) -> Dictionary:
	var tech: Dictionary = tech_defs.get(id, {})
	if id == "MIII":
		tech = {"id": id, "name": "军制III", "tier": 2, "cost": {"material": 60, "money": 60},
			"research_ticks": 300, "unlock_after": "empire", "requires_facility": "academy",
			"requires": ["M4", "E4", "L3"], "effect": {}, "description": "基础耐久和攻击提升至145%"}
	if tech.is_empty():
		return {"ok": false, "reason": "未知科技"}
	if economy.has_unlock(id) or researched.has(id):
		return {"ok": false, "reason": "已研究"}
	if int(tech.tier) == 0:
		return {"ok": false, "reason": "随里程碑开放"}
	if not research_queue.is_empty():
		return {"ok": false, "reason": "已有研究排队"}
	if not economy.has_unlock(tech.unlock_after) or not economy.has_facility(tech.requires_facility):
		return {"ok": false, "reason": "缺少战役进度或工学馆"}
	for dependency in tech.requires:
		if not economy.has_unlock(dependency):
			return {"ok": false, "reason": "先完成科技 " + dependency}
	if not economy.can_spend(tech.cost):
		return {"ok": false, "reason": "研究物资不足"}
	return {"ok": true, "tech": tech}

func _start_research(id: String) -> Dictionary:
	var eligible := research_status(id)
	if not eligible.ok:
		return eligible
	var tech: Dictionary = eligible.tech
	economy.pay(tech.cost)
	research_queue = {"id": id, "name": tech.name,
		"ticks_left": int(tech.research_ticks), "trial": str(tech.effect.get("trial", ""))}
	return {"ok": true}

func _tick_research() -> void:
	if research_queue.is_empty():
		return
	research_queue.ticks_left -= 1
	if int(research_queue.ticks_left) > 0:
		return
	var id: String = research_queue.id
	researched[id] = true
	if research_queue.trial.is_empty():
		economy.add_unlock(id)
	research_queue = {}

func _refresh_camp_unlocks() -> void:
	if logistics.manual_arrivals >= 2 and economy.has_unlock("first_win_Q01"):
		if economy.facilities.any(func(facility): return facility.type == "lumber" and int(facility.workers) > 0):
			economy.add_unlock("routine_collection")
			economy.add_unlock("L1")
	if economy.has_unlock("first_win_Q02") and economy.has_unlock("supplies_batch"):
		economy.add_unlock("han_production")
		economy.add_unlock("E2")
	if economy.has_unlock("G4"):
		for backer in [["W103","hire_oasis"], ["W303","hire_river"], ["W403","hire_port"], ["W503","hire_ocean"]]:
			if map.first_wins.has(backer[0]):
				economy.add_unlock(backer[1])
	for id in tech_defs:
		var tech: Dictionary = tech_defs[id]
		if int(tech.tier) == 0 and economy.has_unlock(tech.unlock_after):
			economy.add_unlock(id)

func _choose_preparation(id: String, route: bool) -> Dictionary:
	if phase != "prebattle":
		return {"ok": false, "reason": "请在战前选择方案"}
	if route:
		if not id.is_empty() and not map.nodes[current_node].get("routes", {}).has(id):
			return {"ok": false, "reason": "路线不可用"}
		route_choice = id
	else:
		var advisor: Dictionary = _data.advisor_defs.get(army.advisor_slot, {})
		if not id.is_empty() and not advisor.get("schemes", {}).has(id):
			return {"ok": false, "reason": "当前谋士没有这项方案"}
		scheme_choice = id
	return {"ok": true}

func expedition_plan() -> Dictionary:
	var node: Dictionary = map.nodes.get(current_node, {}).duplicate(true)
	var route: Dictionary = node.get("routes", {}).get(route_choice, {})
	var cost: Dictionary = node.get("expedition_cost", {}).duplicate()
	if route.has("terrain"):
		node.terrain = route.terrain
	if current_node == "Q07" and completed_events.has("S04"):
		node.gate_hp = floori(float(node.gate_hp) * 0.75)
	if current_node == "Q09" and completed_events.has("S05"):
		node.escort_hp = ceili(float(node.escort_hp) * 1.2)
	if (current_node == "W203" and completed_events.has("S08")) or (current_node == "W503" and completed_events.has("S11")):
		node.terrain = []
	var advisor: Dictionary = _data.advisor_defs.get(army.advisor_slot, {})
	var scheme: Dictionary = advisor.get("schemes", {}).get(scheme_choice, {})
	if cost.has("food"):
		var raw := int(cost.food) + int(route.get("food_delta", 0))
		var modifier := 0.90 if economy.has_unlock("L3") and current_node != "Q01" and current_node != "Q02" else 1.0
		if scheme.get("effect") == "food_cost_pct" and (not scheme.has("regions") or int(node.get("region", 0)) in scheme.regions):
			modifier *= 1.0 + float(scheme.value)
		if current_node == "Q06" and completed_events.has("S03"):
			modifier *= 0.85
		if current_node in ["W401", "W402"] and completed_events.has("S09") and not (map.first_wins.has("W401") or map.first_wins.has("W402")):
			modifier *= 0.85
		var hero: Dictionary = _data.hero_defs.get(army.hero_slot, {})
		modifier *= 1.0 + float(hero.get("passive", {}).get("expedition_food_pct", 0.0))
		cost.food = ceili(raw * maxf(0.5, modifier))
	if scheme.get("effect") == "escort_hp_pct" and node.get("has_escort_target", false):
		node.escort_hp = ceili(float(node.escort_hp) * (1.0 + float(scheme.value)))
	for resource in scheme.get("cost", {}):
		cost[resource] = int(cost.get(resource, 0)) + int(scheme.cost[resource])
	if royal_orders.get(current_node) == "fund":
		var hearing: Dictionary = CourtScript.COURT.get(current_node, {})
		var offsets: Dictionary = hearing.get("offset", {})
		for resource in offsets:
			cost[resource] = maxi(0, int(cost.get(resource, 0)) - int(offsets[resource]))
		if node.get("has_gate", false):
			node.gate_hp = maxi(1, int(node.gate_hp) - int(hearing.get("gate_damage", 0)))
		if node.get("has_escort_target", false):
			node.escort_hp = int(node.escort_hp) + int(hearing.get("escort_bonus", 0))
	return {"node": node, "cost": cost, "scheme": scheme}

func _cmd_refit(id: String, type: String) -> Dictionary:
	if not economy.has_facility("barracks") or not train_job.is_empty():
		return {"ok": false, "reason": "需要空闲军营"}
	var unit := army.get_unit(id)
	var def: Dictionary = _data.unit_defs.get(type, {})
	if unit.is_empty() or not army.is_free(id) or type == unit.type or def.is_empty():
		return {"ok": false, "reason": "请选择不同且已经开放的兵种"}
	if def.unlock != "start" and not economy.has_unlock(def.unlock):
		return {"ok": false, "reason": "兵种尚未开放"}
	var cost := {}
	for resource in def.train_cost:
		cost[resource] = ceili(float(def.train_cost[resource]) / 2.0)
	if not economy.pay(cost):
		return {"ok": false, "reason": "换装物资不足"}
	train_job = {"action": "refit", "unit_id": id, "type": type, "targets": [id],
		"cost": cost, "ticks_left": int(def.train_ticks)}
	return {"ok": true}

func _on_facility_built(info: Dictionary) -> void:
	match info.get("type", ""):
		"lumber":
			economy.add_unlock("lumber_built")
		"barracks":
			economy.add_unlock("barracks_built")
		"academy":
			economy.add_unlock("academy_built")
		"waystation":
			logistics.apply_waystation(int(info.level))
			economy.add_unlock("L2")

## ── Battle settlement ──────────────────────────────────────────────────────

func _finish_battle() -> void:
	if pending_battle_id.is_empty() or _settled.has(pending_battle_id):
		return
	var is_win: bool = battle.status == "won"
	var is_retreat: bool = battle.status == "retreated"
	var node_id: String = expedition_snapshot.get("node", current_node)

	## Apply readiness losses
	var losses := battle.loss_ratios()
	army.apply_battle_losses(losses, is_win)

	## Collect rewards on win
	var rewards: Dictionary = {}
	if is_win:
		if not map.first_wins.has(node_id):
			for loss in losses:
				var id: String = loss.unit_id
				var record: Dictionary = merit_roll.get(id, {"rank": 0, "pending": 0})
				record.pending += 1
				merit_roll[id] = record
		rewards = map.record_win(node_id, economy, army)
		## Update open slots
		_open_slots = map.open_formation_slots()
		if node_id == "Q02" and not economy.has_facility("office"):
			economy.grant_facility("office", "office_0")
		## Update unlocks from map
		var node_def: Dictionary = _data.get("nodes", {}).get(node_id, {})
		for u in node_def.get("unlock_on_win", []):
			economy.add_unlock(u)

	## Han chapter protection: refund on loss (not retreat)
	var protected: bool = false
	var total_han_failures: int = 0
	total_han_failures = han_failures.size()

	if not is_win and not is_retreat \
	   and node_id in HAN_PROTECTION_NODES \
	   and total_han_failures < HAN_MAX_PROTECTION \
	   and not han_failures.has(pending_battle_id):
		han_failures[pending_battle_id] = true
		## Refund expedition cost
		var cost: Dictionary = expedition_snapshot.get("cost", {})
		economy.add(cost, "han_refund_" + pending_battle_id)
		## Restore participating units to readiness 100
		for loss in losses:
			army.restore_free(loss.unit_id, 100)
		protected = true

	battle_result = {
		"battle_id": pending_battle_id,
		"node_id": node_id,
		"status": battle.status,
		"rewards": rewards,
		"han_protected": protected,
		"reason": battle.result_reason,
		"losses": losses
	}
	if not is_win and not is_retreat and node_id in HAN_PROTECTION_NODES and not protected:
		battle_result["protection_exhausted"] = true
	_settled[pending_battle_id] = battle_result.duplicate(true)
	phase = "result"

## ── Snapshot ───────────────────────────────────────────────────────────────

func snapshot() -> Dictionary:
	return {
		"phase": phase,
		"revision": _revision,
		"current_node": current_node,
		"economy": {
			"onhand": economy.onhand.duplicate(),
			"reserved": economy.reserved.duplicate(),
			"available": economy.available_all(),
			"warehouse_cap": economy.warehouse_cap(),
			"incoming": economy.incoming.duplicate(),
			"auto_produce": economy.auto_produce,
			"facilities": economy.facility_snapshot(),
			"worker_total": economy.worker_total,
			"workers_free": economy.workers_free(),
			"construction": economy.construction_job.duplicate(true),
			"pending_delivery": economy.pending_delivery.duplicate(true),
			"unlocks": economy._unlocks.duplicate()
		},
		"logistics": {
			"shipments": logistics.shipments.duplicate(true),
			"auto_collect": logistics.auto_collect,
			"manual_arrivals": logistics.manual_arrivals,
			"auto_arrivals": logistics.auto_arrivals,
			"last_arrivals": logistics.last_arrivals.duplicate(true)
		},
		"army": {
			"units": army.units.duplicate(true),
			"formation": army.formation.duplicate(),
			"hero_slot": army.hero_slot,
			"advisor_slot": army.advisor_slot,
			"open_slots": _open_slots.duplicate(),
			"train_job": train_job.duplicate(true)
		},
		"map": {
			"owned": map.owned.duplicate(),
			"first_wins": map.first_wins.duplicate(),
			"integrated": map.integrated.duplicate(true)
		},
		"battle": battle.snapshot() if phase == "battle" else {},
		"battle_result": battle_result.duplicate(true),
		"clock": {"tick": clock.tick, "speed": clock.speed, "paused": clock.paused},
		"han_failures": han_failures.size(),
		"royal_orders": royal_orders.duplicate(), "merit_roll": merit_roll.duplicate(true),
		"public_support": public_support, "military_power": military_power(),
		"next_domestic_order_tick": next_domestic_order_tick, "last_domestic_order": last_domestic_order,
		"auto_orders_enabled": auto_orders_enabled,
		"research_queue": research_queue.duplicate(), "researched": researched.duplicate(),
		"unification_seen": unification_seen, "route_choice": route_choice, "scheme_choice": scheme_choice,
		"event_jobs": event_jobs.duplicate(true), "completed_events": completed_events.duplicate(),
		"production_presets": production_presets.duplicate(true), "port_office": port_office,
		"detachments": detachments.duplicate(true)
	}

func _emit() -> void:
	state_changed.emit(snapshot())

## ── Helper ─────────────────────────────────────────────────────────────────

func _facility_resource(fid: String) -> String:
	var f := economy.get_facility(fid)
	if f.is_empty(): return "food"
	var def: Dictionary = economy._defs.get(f.type, {})
	var out_def: Dictionary = def.get("output", def.get("recipe", {}).get("output", {}))
	return out_def.get("resource", "food")

## ── Save / Load ────────────────────────────────────────────────────────────

func export_state() -> Dictionary:
	return {
		"schema": SCHEMA_VERSION, "rules": RULES_VERSION,
		"content_version": str(_data.get("content_version", _data.get("schema", 1))),
		"revision": _revision, "phase": phase, "current_node": current_node,
		"pending_battle_id": pending_battle_id,
		"expedition_snapshot": expedition_snapshot.duplicate(true),
		"battle_result": battle_result.duplicate(true), "settled": _settled.duplicate(true),
		"receipts": _receipts.duplicate(true), "order_attempt": _order_attempt.duplicate(),
		"auto_orders_enabled": auto_orders_enabled, "manual_order_tick": _manual_order_tick,
		"research_queue": research_queue.duplicate(), "researched": researched.duplicate(),
		"unification_seen": unification_seen, "route_choice": route_choice, "scheme_choice": scheme_choice,
		"event_jobs": event_jobs.duplicate(true), "completed_events": completed_events.duplicate(),
		"production_presets": production_presets.duplicate(true), "port_office": port_office,
		"detachments": detachments.duplicate(true), "detachment_receipts": detachment_receipts.duplicate(),
		"royal_orders": royal_orders.duplicate(), "merit_roll": merit_roll.duplicate(true),
		"public_support": public_support, "next_domestic_order_tick": next_domestic_order_tick,
		"last_domestic_order": last_domestic_order,
		"han_failures": han_failures.duplicate(), "train_job": train_job.duplicate(true),
		"shipment_seq": _shipment_seq, "battle_seq": _battle_seq,
		"prebattle_was_paused": _prebattle_was_paused,
		"open_slots": _open_slots.duplicate(), "economy": economy.export_save(),
		"logistics": logistics.export_save(), "army": army.export_save(),
		"battle": battle.export_save() if phase == "battle" else {},
		"map": map.export_save(), "clock": clock.export_save()
	}

func _auto_save() -> void:
	if not is_inside_tree() or phase == "title":
		return
	var result := _save()
	if not result.ok:
		clock.pause()
		_auto_save_count += 1
		if _auto_save_count == 1:
			save_problem.emit(result.reason)
	else:
		_auto_save_count = 0

func _save() -> Dictionary:
	if phase == "title":
		return {"ok": false, "reason": "先开始一局再保存"}
	var payload := JSON.stringify(export_state())
	var text := JSON.stringify({"sha256": payload.sha256_text(), "payload": payload})
	if OS.has_feature("web"):
		JavaScriptBridge.eval(
			"(()=>{try{localStorage.setItem('%s',%s)}catch(e){}})()" %
			[WEB_SAVE_KEY, JSON.stringify(text)], true)
		if _read_save_text(false, false) != text:
			return {"ok": false, "reason": "浏览器存储不可写"}
		return {"ok": true}

	var file := FileAccess.open(SAVE_PATH + ".tmp", FileAccess.WRITE)
	if file == null:
		return {"ok": false, "reason": "写盘失败，已有存档仍可用"}
	file.store_string(text)
	file.flush()
	var failed := file.get_error() != OK
	file.close()
	if failed or not _parse_save(FileAccess.get_file_as_string(SAVE_PATH + ".tmp")).ok:
		return {"ok": false, "reason": "无法验证临时存档"}
	if FileAccess.file_exists(SAVE_PATH) and _parse_save(FileAccess.get_file_as_string(SAVE_PATH)).ok:
		if DirAccess.copy_absolute(SAVE_PATH, SAVE_PATH + ".bak") != OK:
			return {"ok": false, "reason": "无法保留上一份存档"}
	if DirAccess.rename_absolute(SAVE_PATH + ".tmp", SAVE_PATH) != OK:
		return {"ok": false, "reason": "无法更新存档，旧档仍可用"}
	return {"ok": true}

func _parse_save(text: String) -> Dictionary:
	if text.is_empty():
		return {"ok": false, "reason": "没有存档"}
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary:
		return {"ok": false, "reason": "存档损坏"}
	var saved: Dictionary = parser.data
	if saved.has("payload"):
		var raw: String = saved.get("payload", "")
		if raw.sha256_text() != saved.get("sha256", "") or parser.parse(raw) != OK or not parser.data is Dictionary:
			return {"ok": false, "reason": "存档校验失败"}
		saved = parser.data
	if int(saved.get("schema", 0)) != SCHEMA_VERSION or saved.get("rules", "") != RULES_VERSION:
		return {"ok": false, "reason": "存档版本不兼容"}
	var saved_phase: String = saved.get("phase", "")
	if saved_phase not in ["camp", "world", "prebattle", "battle", "result"]:
		return {"ok": false, "reason": "存档阶段无效"}
	for section in ["economy", "logistics", "army", "map", "clock"]:
		if not saved.get(section) is Dictionary or saved[section].is_empty():
			return {"ok": false, "reason": "存档缺少必要数据"}
	if saved_phase == "battle" and (not saved.get("battle") is Dictionary or saved.battle.is_empty()):
		return {"ok": false, "reason": "存档缺少当前战斗"}
	return {"ok": true, "state": _normalize_save(saved)}

func _normalize_save(value: Variant) -> Variant:
	if value is Dictionary:
		for key in value:
			value[key] = _normalize_save(value[key])
	elif value is Array:
		for index in range(value.size()):
			value[index] = _normalize_save(value[index])
	elif value is float and value == floorf(value):
		return int(value)
	return value

func has_saved_progress() -> bool:
	return not _read_save_text(false).is_empty()

func has_backup() -> bool:
	return not OS.has_feature("web") and not _read_save_text(true).is_empty()

func _read_save_text(use_backup: bool, include_legacy := true) -> String:
	if OS.has_feature("web"):
		var fallback := "||localStorage.getItem('conquest_royal_v2')||localStorage.getItem('conquest_v1')" if include_legacy else ""
		var raw: Variant = JavaScriptBridge.eval(
			"(()=>{try{return String(localStorage.getItem('%s')%s||'')}catch(e){return ''}})()" %
			[WEB_SAVE_KEY, fallback], true)
		return raw if raw is String else ""
	var suffix := ".bak" if use_backup else ""
	var path := SAVE_PATH + suffix
	if include_legacy and not FileAccess.file_exists(path):
		for legacy in LEGACY_SAVE_PATHS:
			if FileAccess.file_exists(legacy + suffix):
				return FileAccess.get_file_as_string(legacy + suffix)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

func _load(use_backup: bool = false) -> Dictionary:
	var text := _read_save_text(use_backup)
	var parsed := _parse_save(text)
	if not parsed.ok:
		parsed["backup_available"] = has_backup()
		return parsed
	_apply_save(parsed.state)
	return {"ok": true, "backup": use_backup}

func _apply_save(data: Dictionary) -> void:
	phase = data.phase
	current_node = data.get("current_node", "")
	pending_battle_id = data.get("pending_battle_id", "")
	expedition_snapshot = data.get("expedition_snapshot", {}).duplicate(true)
	battle_result = data.get("battle_result", {}).duplicate(true)
	han_failures = data.get("han_failures", {}).duplicate()
	train_job = data.get("train_job", {}).duplicate(true)
	_shipment_seq = int(data.get("shipment_seq", 0))
	_battle_seq = int(data.get("battle_seq", 0))
	_revision = int(data.get("revision", 0))
	_receipts = data.get("receipts", {}).duplicate(true)
	_settled = data.get("settled", {}).duplicate(true)
	_order_attempt = data.get("order_attempt", {}).duplicate()
	research_queue = data.get("research_queue", {}).duplicate()
	researched = data.get("researched", {}).duplicate()
	event_jobs = data.get("event_jobs", {}).duplicate(true)
	completed_events = data.get("completed_events", {}).duplicate()
	production_presets = {}
	for slot in data.get("production_presets", {}):
		production_presets[int(slot)] = data.production_presets[slot].duplicate(true)
	port_office = data.get("port_office", "")
	detachments = data.get("detachments", {}).duplicate(true)
	detachment_receipts = data.get("detachment_receipts", {}).duplicate()
	royal_orders = data.get("royal_orders", {}).duplicate()
	merit_roll = data.get("merit_roll", {}).duplicate(true)
	public_support = clampi(int(data.get("public_support", INITIAL_SUPPORT)), 0, 100)
	next_domestic_order_tick = maxi(0, int(data.get("next_domestic_order_tick", 0)))
	last_domestic_order = str(data.get("last_domestic_order", ""))
	unification_seen = bool(data.get("unification_seen", false))
	route_choice = data.get("route_choice", "")
	scheme_choice = data.get("scheme_choice", "")
	auto_orders_enabled = bool(data.get("auto_orders_enabled", false))
	_manual_order_tick = int(data.get("manual_order_tick", -1))
	_prebattle_was_paused = bool(data.get("prebattle_was_paused", false))
	_open_slots = data.get("open_slots", ["FL", "FC", "BC"]).duplicate()
	economy.restore(data.economy)
	logistics.restore(data.logistics)
	army.restore(data.army)
	map.restore(data.map)
	if phase == "battle":
		battle.restore_save(data.battle)
	clock.restore(data.clock)
