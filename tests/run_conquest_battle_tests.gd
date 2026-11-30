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
