class_name ConquestCore
extends Node
## Orchestrator. All game state mutations go through command().
## Sub-modules own their state; ConquestCore owns phase and routing.

signal state_changed(snapshot: Dictionary)
signal battle_event(events: Array)
signal battle_tick_signal(attacker: Array, defender: Array)
signal camp_tick_signal()

const SCHEMA_VERSION := 1
const RULES_VERSION := "v1.0"
const SAVE_PATH := "user://conquest_v1.json"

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
var _prebattle_was_paused := false

const CAMP_COMMANDS := ["manual_collect", "collect_from", "build", "upgrade", "cancel_construction",
	"assign_workers", "start_production", "cancel_production", "base_gather", "emergency",
	"train", "restore_readiness", "fill_order", "toggle_auto_collect", "toggle_auto_produce"]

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
	_data = data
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
	_prebattle_was_paused = false
	clock.restore({})
	clock.resume()
	return {"ok": true}

## ── Main command dispatcher ─────────────────────────────────────────────────

func command(cmd: String, payload: Dictionary = {}) -> Dictionary:
	var result: Dictionary = _dispatch(cmd, payload)
	if result.get("ok", false):
		_emit()
	return result

func _dispatch(cmd: String, payload: Dictionary) -> Dictionary:
	if cmd in CAMP_COMMANDS and phase != "camp":
		return {"ok": false, "reason": "请回营处理这项事务"}
	match cmd:
		"start_new_game":
			return start_new_game()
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
		"toggle_auto_produce":
			if not economy.has_unlock("E2"):
				return {"ok": false, "reason": "先统一韩国并完成一批军资"}
			economy.auto_produce = not economy.auto_produce
			return {"ok": true}
		"train":
			return _cmd_train(payload.get("type", ""), payload.get("unit_id", ""))
		"place_unit":
			return army.place_unit(
				payload.get("unit_id", ""), payload.get("slot", ""), _open_slots)
		"clear_slot":
			army.clear_slot(payload.get("slot", ""))
			return {"ok": true}
		"assign_hero":
			return army.assign_hero(payload.get("hero_id", ""),
			                        economy._unlocks)
		"assign_advisor":
			return army.assign_advisor(payload.get("advisor_id", ""),
			                           economy._unlocks)
		"select_node":
			return _cmd_select_node(payload.get("node_id", ""))
		"start_battle":
			return _cmd_start_battle(payload.get("battle_id", ""))
		"issue_order":
			return _cmd_issue_order(
				payload.get("order", ""), payload.get("target_id", ""))
		"retreat":
			return _cmd_retreat()
		"acknowledge_result":
			return _cmd_ack_result()
		"integrate":
			return map.integrate(
				payload.get("node_id", ""), payload.get("method", "direct"))
		"restore_readiness":
			return army.restore_readiness(
				payload.get("unit_id", ""), economy, 100)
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
			return _load()
	return {"ok": false, "reason": "未知命令: " + cmd}

## ── Camp economy commands ──────────────────────────────────────────────────

func _cmd_collect(fid: String, sid: String) -> Dictionary:
	var facility := economy.get_facility(fid)
	var generated := sid.is_empty()
	if generated:
		sid = "manual_%d" % (_shipment_seq + 1)
	var result := logistics.dispatch(fid, economy.resource_at(facility),
		int(facility.get("local_buffer", 0)), economy, sid)
	if result.ok and generated:
		_shipment_seq += 1
	return result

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
			"unit_id": uid, "type": utype,
			"ticks_left": int(r.get("train_ticks", 50))
		}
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
	train_job = {"action": "emergency", "facility_id": barracks.id, "ticks_left": 200}
	return {"ok": true}

## ── World/battle commands ──────────────────────────────────────────────────

func _cmd_select_node(nid: String) -> Dictionary:
	if phase != "world":
		return {"ok": false, "reason": "先进入天下界面"}
	if not map.is_reachable(nid):
		return {"ok": false, "reason": "节点前置未完成"}
	var node_def: Dictionary = _data.get("nodes", {}).get(nid, {})
	if node_def.is_empty():
		return {"ok": false, "reason": "节点不存在"}
	## Check expedition cost
	var cost: Dictionary = node_def.get("expedition_cost", {})
	for res in cost:
		if economy.available(res) < int(cost[res]):
			return {"ok": false, "reason": "军需不足：" + res}
	current_node = nid
	phase = "prebattle"
	_prebattle_was_paused = clock.paused
	clock.pause()
	_open_slots = map.open_formation_slots()
	return {"ok": true, "node": node_def.get("name", nid)}

func _cmd_start_battle(bid: String) -> Dictionary:
	if phase != "prebattle":
		return {"ok": false, "reason": "先在战前界面确认"}
	if bid.is_empty():
		bid = "battle_" + current_node + "_" + str(Time.get_unix_time_from_system())
	var node_def: Dictionary = _data.get("nodes", {}).get(current_node, {})
	var min_u: int = int(node_def.get("min_units", 3))
	var check := army.can_deploy(min_u)
	if not check.get("ok", false):
		return check
	## Deduct expedition cost
	var cost: Dictionary = node_def.get("expedition_cost", {})
	if not economy.reserve(cost):
		return {"ok": false, "reason": "资源不足，无法出征"}
	economy.commit(cost)
	expedition_snapshot = {"node": current_node, "cost": cost.duplicate(),
	                        "battle_id": bid}
	pending_battle_id = bid
	## Hero/advisor defs
	var hero_def: Dictionary = {}
	if not army.hero_slot.is_empty():
		hero_def = _data.get("hero_defs", {}).get(army.hero_slot, {})
	var advisor_scheme: Dictionary = {}
	if not army.advisor_slot.is_empty():
		var adv: Dictionary = _data.get("advisor_defs", {}).get(army.advisor_slot, {})
		## For now pick first scheme as default
		var schemes: Dictionary = adv.get("schemes", {})
		if not schemes.is_empty():
			advisor_scheme = schemes.values()[0]
	battle.begin(bid, army.formation.duplicate(), node_def,
	             hero_def.get("passive", {}), advisor_scheme,
	             _data.get("unit_defs", {}), army)
	phase = "battle"
	clock.set_speed(1)
	clock.resume()
	return {"ok": true, "battle_id": bid}

func _cmd_issue_order(order: String, target_id: String) -> Dictionary:
	if phase != "battle":
		return {"ok": false, "reason": "战斗未进行"}
	return battle.issue_order(order, target_id)

func _cmd_retreat() -> Dictionary:
	if phase != "battle":
		return {"ok": false, "reason": "战斗未进行"}
	battle.retreat()
	clock.pause()
	_finish_battle()
	return {"ok": true}

func _cmd_ack_result() -> Dictionary:
	if phase != "result":
		return {"ok": false, "reason": "当前不在结算页"}
	phase = "camp"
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
			else:
				army.finish_train(train_job.unit_id, train_job.type)
			train_job = {}
	var arrived := logistics.tick(economy)
	if arrived.any(func(shipment): return not shipment.automatic and shipment.resource == "food"):
		economy.add_unlock("first_collect")
	economy.flush_pending()
	_refresh_camp_unlocks()
	logistics.auto_tick(economy, tick_num)
	map.tick_income(economy)
	if phase == "battle":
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
		_emit()

func _refresh_camp_unlocks() -> void:
	if logistics.manual_arrivals >= 2 and economy.has_unlock("first_win_Q01"):
		if economy.facilities.any(func(facility): return facility.type == "lumber" and int(facility.workers) > 0):
			economy.add_unlock("L1")
	if economy.has_unlock("first_win_Q02") and economy.has_unlock("supplies_batch"):
		economy.add_unlock("E2")

func _on_facility_built(info: Dictionary) -> void:
	match info.get("type", ""):
		"lumber":
			economy.add_unlock("lumber_built")
		"waystation":
			logistics.apply_waystation(int(info.level))
			economy.add_unlock("L2")

## ── Battle settlement ──────────────────────────────────────────────────────

func _finish_battle() -> void:
	var is_win: bool = battle.status == "won"
	var is_retreat: bool = battle.status == "retreated"
	var node_id: String = expedition_snapshot.get("node", current_node)

	## Apply readiness losses
	var losses := battle.loss_ratios()
	army.apply_battle_losses(losses, is_win)

	## Collect rewards on win
	var rewards: Dictionary = {}
	if is_win:
		rewards = map.record_win(node_id, economy, army)
		## Update open slots
		_open_slots = map.open_formation_slots()
		## Update unlocks from map
		var node_def: Dictionary = _data.get("nodes", {}).get(node_id, {})
		for u in node_def.get("unlock_on_win", []):
			economy.add_unlock(u)

	## Han chapter protection: refund on loss (not retreat)
	var protected: bool = false
	var total_han_failures: int = 0
	for _bid in han_failures:
		total_han_failures += 1

	if not is_win and not is_retreat \
	   and node_id in HAN_PROTECTION_NODES \
	   and total_han_failures < HAN_MAX_PROTECTION \
	   and not han_failures.has(pending_battle_id):
		han_failures[pending_battle_id] = true
		## Refund expedition cost
		var cost: Dictionary = expedition_snapshot.get("cost", {})
		economy.add(cost, "han_refund_" + pending_battle_id)
		## Restore participating units to readiness 100
		for u in army.units_in_formation():
			army.restore_readiness(u.id, economy, 100)
		protected = true

	battle_result = {
		"battle_id": pending_battle_id,
		"node_id": node_id,
		"status": battle.status,
		"rewards": rewards,
		"han_protected": protected,
		"losses": losses
	}
	phase = "result"

## ── Snapshot ───────────────────────────────────────────────────────────────

func snapshot() -> Dictionary:
	return {
		"phase": phase,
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
		"han_failures": han_failures.size()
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

func _save() -> Dictionary:
	var data: Dictionary = {
		"schema": SCHEMA_VERSION, "rules": RULES_VERSION,
		"phase": phase, "current_node": current_node,
		"pending_battle_id": pending_battle_id,
		"expedition_snapshot": expedition_snapshot.duplicate(true),
		"battle_result": battle_result.duplicate(true),
		"han_failures": han_failures.duplicate(),
		"train_job": train_job.duplicate(true),
		"shipment_seq": _shipment_seq,
		"open_slots": _open_slots.duplicate(),
		"economy": economy.export_save(),
		"logistics": logistics.export_save(),
		"army": army.export_save(),
		"battle": battle.export_save() if phase == "battle" else {},
		"map": map.export_save(),
		"clock": clock.export_save()
	}
	var json := JSON.stringify(data, "\t")
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not file:
		return {"ok": false, "reason": "写盘失败"}
	file.store_string(json)
	if OS.has_feature("web"):
		JavaScriptBridge.eval(
			"localStorage.setItem('conquest_v1',%s)" % JSON.stringify(json), true)
	return {"ok": true}

func _load() -> Dictionary:
	var text := ""
	if OS.has_feature("web"):
		var raw = JavaScriptBridge.eval(
			"localStorage.getItem('conquest_v1')||''", true)
		if raw is String: text = raw
	if text.is_empty() and FileAccess.file_exists(SAVE_PATH):
		text = FileAccess.get_file_as_string(SAVE_PATH)
	if text.is_empty():
		return {"ok": false, "reason": "没有存档"}
	var parsed = JSON.parse_string(text)
	if not parsed is Dictionary:
		return {"ok": false, "reason": "存档损坏"}
	if int(parsed.get("schema", 0)) != SCHEMA_VERSION:
		return {"ok": false, "reason": "存档版本不兼容"}
	phase = parsed.get("phase", "camp")
	current_node = parsed.get("current_node", "")
	pending_battle_id = parsed.get("pending_battle_id", "")
	expedition_snapshot = parsed.get("expedition_snapshot", {}).duplicate(true)
	battle_result = parsed.get("battle_result", {}).duplicate(true)
	han_failures = parsed.get("han_failures", {}).duplicate()
	train_job = parsed.get("train_job", {}).duplicate(true)
	_shipment_seq = int(parsed.get("shipment_seq", 0))
	_open_slots = parsed.get("open_slots", ["FL", "FC", "BC"]).duplicate()
	economy.restore(parsed.get("economy", {}))
	logistics.restore(parsed.get("logistics", {}))
	army.restore(parsed.get("army", {}))
	if phase == "battle" and not parsed.get("battle", {}).is_empty():
		battle.restore_save(parsed.get("battle", {}))
	map.restore(parsed.get("map", {}))
	clock.restore(parsed.get("clock", {}))
	_emit()
	return {"ok": true}
