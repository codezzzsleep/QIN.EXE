extends RefCounted
## Tests call the real command API and advance the same fixed clock as the game.

const DATA := "res://data/conquest/conquest_data.json"

static func fresh() -> ConquestCore:
	var core := ConquestCore.new()
	core.load_data(JSON.parse_string(FileAccess.get_file_as_string(DATA)))
	core.start_new_game()
	return core

static func advance(core: ConquestCore, ticks: int) -> void:
	for index in range(ticks):
		core.clock.advance(0.1)

static func build(core: ConquestCore, type: String, ticks: int) -> Dictionary:
	var result := core.command("build", {"type": type, "id": "test_" + type})
	advance(core, ticks)
	return result

static func collect(core: ConquestCore, id: String) -> Dictionary:
	var result := core.command("manual_collect", {"facility_id": id})
	advance(core, 40)
	return result

static func army_ready() -> ConquestCore:
	var core := fresh()
	collect(core, "farm_0")
	build(core, "barracks", 50)
	core.command("train", {"type": "infantry", "unit_id": "third"})
	advance(core, 50)
	core.command("place_unit", {"slot": "FC", "unit_id": "third"})
	return core

static func launch(core: ConquestCore, node: String, id: String) -> Dictionary:
	var world := core.command("go_to_world")
	if not world.ok:
		return world
	var selected := core.command("select_node", {"node_id": node})
	return core.command("start_battle", {"battle_id": id}) if selected.ok else selected

static func battle(core: ConquestCore, node: String) -> BattleSim:
	var sim := BattleSim.new()
	sim.begin("battle_observation", core.army.formation, core.map.nodes[node], {}, {},
		core._data.unit_defs, core.army)
	return sim

static func prepare(core: ConquestCore, node: String) -> Dictionary:
	var slots := core.map.open_formation_slots()
	var roster_size := core.army.units.size()
	var types := ["infantry", "archer"]
	for type in ["cavalry", "siege"]:
		if core.economy.has_unlock(core._data.unit_defs[type].unlock):
			types.append(type)
	for index in range(roster_size, slots.size()):
		var type: String = "infantry"
		if index == 3 and "cavalry" in types:
			type = "cavalry"
		elif index == 5 and "siege" in types:
			type = "siege"
		elif index == 4:
			type = "archer"
		var rate: int = core._data.unit_defs[type].train_ticks
		var trained := core.command("train", {"type": type})
		if not trained.ok:
			return trained
		advance(core, rate)
	# Reset the front and back into an understandable starting arrangement.
	var formation := {"FL": core.army.units[0].id, "FC": core.army.units[2].id, "BC": core.army.units[1].id}
	if "FR" in slots:
		formation.FR = core.army.units[3].id
	if "BL" in slots:
		formation.BL = core.army.units[4].id
	if "BR" in slots:
		formation.BR = core.army.units[5].id
	for slot in formation:
		var placed := core.command("place_unit", {"slot": slot, "unit_id": formation[slot]})
		if not placed.ok:
			return placed
	var heroid := "wangjian" if core.economy.has_unlock("node_Q03_start") else "neishiteng"
	if core.economy.has_unlock(core._data.hero_defs[heroid].unlock):
		core.command("assign_hero", {"hero_id": heroid})
	return {"ok": true, "node": node}

static func recover(core: ConquestCore) -> bool:
	for unit in core.army.units:
		if int(unit.readiness) >= 92:
			continue
		var result := core.command("restore_readiness", {"unit_id": unit.id})
		if not result.ok:
			return false
		advance(core, 200)
	return true

static func fight(core: ConquestCore, node: String, id: String) -> Dictionary:
	var started := launch(core, node, id)
	if not started.ok:
		return started
	if OS.get_environment("QIN_CONQUEST_TEST_CAPTURE") == node and OS.get_environment("QIN_CONQUEST_TEST_SAVE") == OS.get_user_data_dir():
		var captured := core.command("save")
		if not captured.ok:
			return captured
	while core.phase == "battle":
		if core.battle.orders_enabled and core.battle.tick % 20 == 0:
			if core.battle.cp >= 1 and core.battle.order_e.is_empty() and core.battle.tick >= 40:
				core.command("issue_order", {"order": "E"})
		advance(core, 1)
	return {"ok": core.battle.status == "won", "node": node, "tick": core.battle.tick,
		"reason": core.battle.result_reason, "stock": core.economy.onhand.duplicate()}
