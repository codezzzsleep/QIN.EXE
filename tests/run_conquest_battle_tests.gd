extends SceneTree

const Harness = preload("res://tests/conquest_test_harness.gd")
var failures := 0

func _initialize() -> void:
	var core := Harness.army_ready()
	var standard := Harness.battle(core, "Q01")
	var repeated := Harness.battle(core, "Q01")
	_finish(standard)
	_finish(repeated)
	_check("T-BTL-01 standard Q01 wins within 300 ticks (%d)" % standard.tick,
		standard.status == "won" and standard.tick <= 300)
	_check("T-BTL-03 deterministic equivalent parties", standard.export_save() == repeated.export_save())

	core.command("place_unit", {"slot": "FL", "unit_id": "u_arch_0"})
	var wrong := Harness.battle(core, "Q01")
	_finish(wrong)
	var archer: Dictionary = wrong.attacker.filter(func(unit): return unit.id == "u_arch_0")[0]
	var loss := 1.0 - float(archer.hp) / float(archer.max_hp)
	_check("T-BTL-02 exposed archer loses over half its health (%.0f%%)" % (loss * 100),
		wrong.status == "won" and loss > 0.5)

	var mutual := Harness.battle(core, "Q02")
	mutual.attacker = [mutual.attacker[0]]
	mutual.defender = [mutual.defender[0]]
	for unit in mutual.attacker + mutual.defender:
		unit.hp = 1
		unit.ready_at = 0
		unit.cooldown = int(unit.attack_ticks) - 1
	mutual.advance_tick()
	_check("T-BTL-04 both sides die on one tick, attacker loses", mutual.status == "lost"
		and mutual.attacker[0].hp == 0 and mutual.defender[0].hp == 0)

	var timeout := Harness.battle(core, "Q02")
	for unit in timeout.attacker + timeout.defender:
		unit.ready_at = 1801
	_finish(timeout)
	_check("T-BTL-05 timeout at tick 1800", timeout.tick == 1800 and timeout.status == "lost")

	var orders := Harness.battle(core, "Q02")
	for index in range(30):
		orders.advance_tick()
	var first := orders.issue_order("Q", "e_FL")
	var points := orders.cp
	var duplicate := orders.issue_order("Q", "e_FL")
	_check("T-BTL-06 duplicate focus does not deduct points", first.ok and not duplicate.ok and orders.cp == points)
	var before := orders._calc_damage(orders.defender[0], orders.attacker[0])
	var hold := orders.issue_order("E")
	var after := orders._calc_damage(orders.defender[0], orders.attacker[0])
	_check("T-BTL-07 hold reduces incoming damage to 75%", hold.ok and absf(after - before * 0.75) <= 1)
	_cavalry(core)
	_dense_formations()
	core.free()
	quit(failures)

func _finish(battle: BattleSim) -> void:
	while battle.status == "running":
		battle.advance_tick()

func _check(id: String, outcome: bool) -> void:
	print(("PASS " if outcome else "FAIL ") + id)
	if not outcome:
		failures += 1

func _cavalry(core: ConquestCore) -> void:
	var sim := Harness.battle(core, "Q03")
	var cavalry := {"id": "mounted", "slot": "FR", "type": "cavalry", "side": "attacker",
		"attack": 36, "type_bonus": {"archer": 1.2}}
	var archers: Dictionary = sim.defender.filter(func(unit): return unit.slot == "BR")[0]
	var plain := sim._calc_damage(cavalry, archers)
	var open := sim._pick_target(cavalry, sim.defender, [])
	_check("T-BTL-09 cavalry charges the same-column rear if its front is empty", open.id == archers.id)
	var front := {"id": "line", "slot": "FR", "hp": 440, "type": "infantry"}
	var guard := sim._pick_target(cavalry, sim.defender + [front], [])
	_check("T-BTL-10 cavalry does not bypass a defended column", guard.id == "line")
	sim.terrain = [{"slot": "FR", "effect": "forest"}]
	var forest_damage := sim._calc_damage(cavalry, archers)
	var forest := sim._pick_target(cavalry, sim.defender, [])
	_check("T-BTL-08 forest disables charge and reduces damage to 80%",
		forest.id != archers.id and absf(forest_damage - plain * 0.8) <= 1.0)

func _dense_formations() -> void:
	var board := ConquestTerrainAdapter.new()
	board.camp_view = false
	var view := ConquestBattleView.new()
	board.add_child(view)
	view.setup(board)
	var attacker := []
	var defender := []
	for side in ["attacker", "defender"]:
		var lineup: Array = attacker if side == "attacker" else defender
		for index in range(BattleSim.SLOTS.size()):
			lineup.append({"id": side + str(index), "slot": BattleSim.SLOTS[index],
				"type": "cavalry" if index % 2 == 0 else "siege", "side": side,
				"hp": 100, "max_hp": 100, "ready_at": 12})
	for compact in [false, true]:
		view.sync({"battle_id": "preview:" + str(compact), "attacker": attacker,
			"defender": defender, "compact": compact})
		_check("dense 6v6 fits between neighboring models and ranks in preview (%s)" % compact,
			view._groups.size() == 12 and _unobstructed(view, compact))
		view.sync({"battle_id": "clash:" + str(compact), "attacker": attacker, "defender": defender,
			"tick": 22, "escort": {"hp": 600, "arrived": false, "progress": 160}, "compact": compact})
		_check("dense 6v6 leaves room for the forward move and escort (%s)" % compact,
			_unobstructed(view, compact, true))
	view.sync({"battle_id": "victory:dense", "attacker": attacker})
	_check("six surviving cavalry and siege companies fit in the parade", _unobstructed(view, false))
	board.free()

func _unobstructed(view: ConquestBattleView, compact: bool, include_escort := false) -> bool:
	var bounds: Array[AABB] = []
	for group in view._groups.values():
		var pieces: MultiMeshInstance3D = group.pieces
		var mesh: MultiMesh = pieces.multimesh
		var model_bounds := mesh.mesh.get_aabb()
		var transforms := ConquestBattleView.company_transforms(model_bounds, group.kind, compact, group.friendly)
		for index in mesh.instance_count:
			var instance := transforms[index] if DisplayServer.get_name() == "headless" else mesh.get_instance_transform(index)
			bounds.append(group.root.transform * pieces.transform * instance * model_bounds)
	if include_escort:
		var wagon: MeshInstance3D = view._escort_wagon
		bounds.append(wagon.transform * wagon.mesh.get_aabb())
	for index in bounds.size():
		for other in range(index + 1, bounds.size()):
			if bounds[index].intersects(bounds[other]):
				print("Intersecting render bounds: ", bounds[index], " with ", bounds[other])
				return false
	return true
