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
