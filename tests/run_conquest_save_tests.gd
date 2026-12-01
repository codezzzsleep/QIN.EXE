extends SceneTree

const Harness = preload("res://tests/conquest_test_harness.gd")
var failures := 0

func _initialize() -> void:
	# Do not overwrite a player's save, even if this script is started without a test environment.
	if OS.get_environment("QIN_CONQUEST_TEST_SAVE") != OS.get_user_data_dir():
		push_error("Run with a disposable XDG_DATA_HOME and matching QIN_CONQUEST_TEST_SAVE directory.")
		quit(1)
		return
	_legacy_v2()
	var core := Harness.army_ready()
	core.command("manual_collect", {"facility_id": "farm_0"})
	Harness.advance(core, 19)
	var initial := core.export_state()
	var written := core.command("save")
	var restored := Harness.fresh()
	var loaded := restored.command("load")
	_check("T-SAV-01 actual camp file round trip", written.ok and loaded.ok
		and restored.export_state() == initial and restored.clock.paused)

	var launched := Harness.launch(core, "Q01", "save-battle")
	Harness.advance(core, 85)
	var tick := core.battle.tick
	var battle_write := core.command("save")
	var mid := restored.command("load")
	var same_tick := restored.battle.tick == tick
	restored.command("resume")
	Harness.advance(core, 400)
	Harness.advance(restored, 400)
	_check("T-SAV-02 halfway restore yields identical outcome and inventory", launched.ok and battle_write.ok
		and mid.ok and same_tick and restored.battle_result == core.battle_result
		and restored.economy.onhand == core.economy.onhand)

	core.command("save")
	var result_load := restored.command("load")
	var gold := restored.economy.available("money")
	restored._finish_battle()
	_check("T-SAV-03 first-win receipt survives reload without repeated rewards", result_load.ok
		and restored.map.first_wins.has("Q01") and restored.economy.available("money") == gold)

	var backup_before := FileAccess.get_file_as_string(ConquestCore.SAVE_PATH + ".bak")
	_write("{\"partial\":")
	var previous := restored.export_state()
	var broken := restored.command("load")
	_check("T-SAV-04 truncated save rejected, existing state and backup preserved", not broken.ok
		and restored.export_state() == previous
		and FileAccess.get_file_as_string(ConquestCore.SAVE_PATH + ".bak") == backup_before)

	var incompatible := core.export_state()
	incompatible.schema = 999
	_write(JSON.stringify(incompatible))
	var rejection := restored.command("load")
	_check("T-SAV-05 unsupported schema rejected without replacing file", not rejection.ok and "不兼容" in rejection.reason
		and FileAccess.get_file_as_string(ConquestCore.SAVE_PATH + ".bak") == backup_before)

	_check("T-SAV-06 previous snapshot can be explicitly restored", restored.command("load", {"backup": true}).ok)
	core.free()
	restored.free()
	quit(failures)

func _write(text: String) -> void:
	var file := FileAccess.open(ConquestCore.SAVE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _legacy_v2() -> void:
	var core := Harness.fresh()
	var legacy := core.export_state()
	legacy.erase("public_support")
	legacy.erase("next_domestic_order_tick")
	legacy.erase("last_domestic_order")
	var path: String = ConquestCore.LEGACY_SAVE_PATHS[0]
	var payload := JSON.stringify(legacy)
	var old_file := FileAccess.open(path, FileAccess.WRITE)
	old_file.store_string(JSON.stringify({"payload": payload, "sha256": payload.sha256_text()}))
	old_file.close()
	var original := FileAccess.get_file_as_string(path)
	var loaded := core.command("load")
	_check("T-SAV-07 v2 save restores default support and writes future saves separately",
		loaded.ok and core.public_support == ConquestCore.INITIAL_SUPPORT
		and core.next_domestic_order_tick == 0 and core.last_domestic_order.is_empty()
		and core.command("save").ok and FileAccess.get_file_as_string(path) == original)
	core.free()

func _check(id: String, outcome: bool) -> void:
	print(("PASS " if outcome else "FAIL ") + id)
	if not outcome:
		failures += 1
