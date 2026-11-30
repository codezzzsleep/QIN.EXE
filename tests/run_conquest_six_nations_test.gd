extends SceneTree

const Campaign = preload("res://tests/conquest_campaign_harness.gd")
const Rules = preload("res://tests/conquest_test_harness.gd")

func _initialize() -> void:
	var core := Campaign.found_camp()
	var won := Campaign.china(core, true)
	var complete := won and core.map.first_wins.size() == 12 and core.economy.has_unlock("empire")
	var inventory := core.economy.onhand.duplicate()
	core._finish_battle()
	complete = complete and inventory == core.economy.onhand and not core.unification_seen
	print("PASS S5 one first-win and unification entitlement" if complete else "FAIL S5 unification outcome")
	var capture := OS.get_environment("QIN_CONQUEST_TEST_SAVE")
	if complete and not capture.is_empty() and capture == OS.get_user_data_dir():
		complete = core.command("save").ok
	if complete:
		var acknowledged := core.command("finish_unification")
		complete = acknowledged.ok and core.unification_seen
	var battle := Rules.battle(core, "Q09")
	var cavalry: Dictionary = battle.defender[0]
	battle.tick = 101
	var guarded := battle._pick_target(cavalry, battle.attacker, battle.defender)
	var front: Dictionary = battle.attacker.filter(func(unit): return unit.slot == "FL")[0]
	front.hp = 0
	var exposed := battle._pick_target(cavalry, battle.attacker, battle.defender)
	var escorts: bool = guarded.id != "escort" and exposed.id == "escort"
	print("PASS S5 troops protect the escort at the left crossing" if escorts else "FAIL S5 escort protection")
	core.free()
	quit(0 if complete and escorts else 1)
