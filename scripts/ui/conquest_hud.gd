class_name ConquestHUD
extends Control
## Controls and inspectors for the live Conquest scene.

var core: ConquestCore
const CJK_FONT = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const TITLE_FONT = preload("res://assets/conquest/NotoSerifCJKsc-SemiBold-Conquest.otf")
const CampaignLessons = preload("res://scripts/conquest/conquest_lessons.gd")
const PAPER := Color("#f4e8d1")
const GOLD := Color("#e8c688")
const STONE := Color("#c1bba5")
const SLOT_NAMES := {"FL": "前左", "FC": "前中", "FR": "前右", "BL": "后左", "BC": "后中", "BR": "后右"}
var _data_cache: Dictionary = {}
var _battle_labels: Dictionary = {}
var _battle_focus_buttons: Dictionary = {}
var _battle_summary: Label
var _defender_panel: VBoxContainer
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
var _ceremony: ConquestUnificationScreen
var _objective_label: Label
var _score: ImperialSoundtrack
var _fps_label: Label
var _fps_elapsed := 0.0
var _show_fps := false
var _pan := Vector3.ZERO
var _zoom := ConquestTerrainAdapter.CAMP_ZOOM
var _stage: Control
var _scene_shade: TextureRect
var _pins: Control
var _pin_buttons: Dictionary = {}
var _pin_locations: Dictionary = {}
var _formation_pins: Dictionary = {}
var _roster_buttons: Dictionary = {}
var _heading_font: FontVariation
var _shipment_markers: Dictionary = {}
var _camp_tab := ""
var _camp_plot := ""
var _formation_tab := "编队"
var _field_scenario := ""
var _world_plot := ""
var _world_panel := ""
var _show_mainland := false
var _web_check := false
var _web_check_age := 0.0
var _last_action: Dictionary = {}

class ConquestScore extends ImperialSoundtrack:
	func settings_path() -> String:
		return "user://conquest_audio_v1.json"
	func settings_storage() -> String:
		return "qin.conquest.audio.v1"
var _snap: Dictionary = {}  ## latest snapshot

## Persistent panel references
var _top_bar: HBoxContainer
var _left: VBoxContainer
var _center: VBoxContainer
var _footer: HBoxContainer
var _status_label: Label
var _desk_notice: Label
var _phase_label: Label
var _notice_timer: float = 0.0
var _notice := ""

func _ready() -> void:
	## Load data
	var data_text := FileAccess.get_file_as_string("res://data/conquest/conquest_data.json")
	var parsed: Variant = JSON.parse_string(data_text)
	if parsed is Dictionary:
		_data_cache = parsed
	_heading_font = FontVariation.new()
	_heading_font.base_font = TITLE_FONT
	_heading_font.fallbacks = [CJK_FONT]
	theme = Theme.new()
	theme.default_font = CJK_FONT
	theme.default_font_size = 16
	theme.set_stylebox("normal", "Button", _button_style(Color("#292f29ed"), Color("#a790674e")))
	theme.set_stylebox("hover", "Button", _button_style(Color("#44493b"), Color("#d2b785")))
	theme.set_stylebox("pressed", "Button", _button_style(Color("#58604b"), Color("#e7ca91")))
	theme.set_stylebox("disabled", "Button", _button_style(Color("#2b2f299c"), Color("#9b9b755c")))
	theme.set_color("font_color", "Button", Color("#f1e8d1"))
	theme.set_color("font_hover_color", "Button", Color("#fff6df"))
	theme.set_color("font_disabled_color", "Button", Color("#9ca59b"))

	## Create core as a child Node (needs _process)
	core = ConquestCore.new()
	core.load_data(_data_cache)
	core.state_changed.connect(_on_state_changed)
	core.battle_event.connect(_on_battle_event)
	core.battle_tick_signal.connect(_on_battle_tick)
	core.camp_tick_signal.connect(_on_camp_tick)
	core.save_problem.connect(func(reason): _notify(reason))
	add_child(core)
	_score = ConquestScore.new()
	_score.name = "ConquestScore"
	add_child(_score)
	_show_fps = "--conquest-perf" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		_web_check = JavaScriptBridge.eval("new URLSearchParams(location.search).get('conquest-check')||''", true) == "1"

	## Build top-level layout
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#222c2a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_scene_shade = _make_scene_shade()
	_stage.add_child(_scene_shade)
	_pins = Control.new()
	_pins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_pins)
	_pins.draw.connect(_draw_formation_links)

	var vroot := VBoxContainer.new()
	vroot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vroot.offset_left = 22
	vroot.offset_top = 17
	vroot.offset_right = -22
	vroot.offset_bottom = -10
	vroot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vroot.add_theme_constant_override("separation", 15)
	add_child(vroot)

	## Top resource bar
	_top_bar = HBoxContainer.new()
	_top_bar.custom_minimum_size = Vector2(0, 44)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_theme_constant_override("separation", 8)
	vroot.add_child(_top_bar)

	## Command desk and playfield
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_theme_constant_override("separation", 14)
	vroot.add_child(cols)

	_left = _column(cols, 318)

	_center = VBoxContainer.new()
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(_center)

	_footer = HBoxContainer.new()
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.add_theme_constant_override("separation", 8)
	vroot.add_child(_footer)

	## Status bar
	_status_label = Label.new()
	_status_label.custom_minimum_size = Vector2(0, 22)
	_status_label.add_theme_color_override("font_color", Color("#fff0cf"))
	_status_label.add_theme_color_override("font_outline_color", Color("#182e2b"))
	_status_label.add_theme_constant_override("outline_size", 6)
	vroot.add_child(_status_label)

	## Start title
	_on_state_changed(core.snapshot())
	DisplayServer.window_set_title("大秦：2076 · 征讨世界")

func _process(delta: float) -> void:
	if _web_check:
		_web_check_age += delta
		if _web_check_age >= 0.25:
			_web_check_age = 0.0
			_publish_web_check()
	if _show_fps and is_instance_valid(_fps_label):
		_fps_elapsed += delta
		if _fps_elapsed >= 0.3:
			_fps_elapsed = 0.0
			_fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	if is_instance_valid(_field) and _field.is_inside_tree() and is_instance_valid(_terrain):
		var direction := Vector3(
			int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), 0,
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
		_pan += direction * delta * 7.0
		_pan.x = clampf(_pan.x, -7.0, 7.0)
		_pan.z = clampf(_pan.z, -5.0, 5.0)
		if direction != Vector3.ZERO:
			_terrain.set_view(_pan)
	if _terrain_kind == "camp" and _snap.get("phase") == "camp" and is_instance_valid(_convoys):
		_convoys.paused = core.clock.paused
		_convoys.sync(core.logistics.shipments, core.economy.facilities, delta)
		_position_shipments()
	if _snap.get("phase") in ["camp", "prebattle"] and is_instance_valid(_field):
		_position_pins()
	if _notice_timer > 0:
		_notice_timer -= delta
		if _notice_timer <= 0:
			_notice = ""
			_sync_notice()

## ── Notifications ───────────────────────────────────────────────────────────

func _notify(text: String, duration: float = 3.0) -> void:
	_notice = text
	_notice_timer = duration
	_sync_notice()

func _sync_notice() -> void:
	if is_instance_valid(_desk_notice):
		_desk_notice.text = _notice
		_desk_notice.visible = not _notice.is_empty()
		_status_label.text = ""
	else:
		_status_label.text = _notice

func _on_state_changed(snap: Dictionary) -> void:
	if _snap.get("phase") != snap.phase:
		_selected_unit = ""
		_target_id = ""
		_formation_tab = "编队"
		_notice = ""
		_notice_timer = 0.0
		if snap.phase == "title":
			_world_plot = ""
			_world_panel = ""
			_show_mainland = false
			_seen_order_hints.clear()
		elif snap.phase == "camp":
			_camp_tab = ""
			_camp_plot = ""
			if is_instance_valid(_terrain) and _terrain_kind == "camp":
				_pan = Vector3.ZERO
				_terrain.set_view(_pan)
	_snap = snap
	if is_instance_valid(_score):
		var track := "frontline" if snap.phase == "battle" else ("command" if snap.phase == "result" else "court")
		_score.set_context(track)
	_refresh()

func _notification(what: int) -> void:
	if not is_instance_valid(core) or core.phase == "title":
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not core.clock.paused:
		_do("pause")
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		core.command("save")

func _exit_tree() -> void:
	if is_instance_valid(_field) and _field.get_parent() == null:
		_field.free()

func _on_battle_event(events: Array) -> void:
	if is_instance_valid(_battle_view) and _terrain_kind == "battle":
		_battle_view.hit(events)
	for e in events:
		if e.get("type") == "result":
			_status_label.text = ""

func _on_battle_tick(attacker: Array, defender: Array) -> void:
	if _snap.get("phase") != "battle" or not is_instance_valid(_battle_summary):
		return
	_snap["clock"]["tick"] = core.clock.tick
	_clock_text()
	if is_instance_valid(_battle_view):
		_battle_view.sync({"battle_id": core.battle.battle_id, "tick": core.battle.tick,
			"attacker": attacker, "defender": defender, "escort": core.battle.escort,
			"compact": _field.stretch_shrink == 3})
		_terrain.set_gate_open(core.battle.gate_hp <= 0)
	if is_instance_valid(_objective_label):
		if not core.battle.reinforcements.is_empty():
			_objective_label.text = "待抵达增援 · %d支" % core.battle.reinforcements.size()
		elif not core.battle.has_gate and core.battle.escort.is_empty():
			_objective_label.text = ""
		if core.battle.has_gate:
			_objective_label.text = "城门 · %d/%d" % [core.battle.gate_hp, core.battle.gate_max_hp]
		if not core.battle.escort.is_empty():
			var escort := core.battle.escort
			_objective_label.text = "补给车队 · %d/%d · %d%%" % [
				int(escort.hp), int(escort.max_hp), int(escort.progress) / 4]
	_battle_summary.text = "自动交战 · %.1f 秒" % (core.battle.tick / 10.0)
	if core.battle.orders_enabled:
		_battle_summary.text += " · 军令 %d/%d" % [core.battle.cp, BattleSim.CP_MAX]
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
			if not _battle_labels.has(unit.id) and unit.side == "defender":
				_defender_line(unit, core.battle.orders_enabled)
			var label: Label = _battle_labels.get(unit.id)
			if label != null:
				label.text = "%s  %d%%" % [_unit_name(unit.type),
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
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
		snap.research_queue.is_empty(), snap.researched, snap.completed_events, snap.event_jobs.keys(),
		snap.detachments.keys(),
		snap.army.units.size(), snap.logistics.shipments.map(func(shipment): return shipment.id)]

func _on_camp_tick() -> void:
	var next := core.snapshot()
	var changed: bool = _snap.get("phase") == "camp" and _camp_shape(_snap) != _camp_shape(next)
	if _snap.get("phase") == "world":
		changed = _world_shape(_snap) != _world_shape(next)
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

func _world_shape(snap: Dictionary) -> Array:
	var connections := []
	for id in snap.map.integrated:
		var region: Dictionary = snap.map.integrated[id]
		connections.append([id, int(region.get("setup_ticks", 0)) == 0, region.get("route_open", true)])
	return [connections, snap.economy.unlocks, snap.event_jobs.keys(), snap.completed_events,
		snap.researched, snap.detachments.keys()]

func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style

func _card(parent: Node, accent: Color = Color("#b59a62")) -> VBoxContainer:
	var card := PanelContainer.new()
	var surface := _button_style(Color("#202820f2"), Color("#c7ad7966"))
	surface.border_color = accent.darkened(0.18)
	surface.border_width_left = 2
	surface.border_width_right = 0
	surface.border_width_top = 0
	surface.border_width_bottom = 0
	surface.shadow_color = Color("#15190f5c")
	surface.shadow_size = 8
	surface.shadow_offset = Vector2(1, 4)
	surface.content_margin_top = 15
	surface.content_margin_bottom = 16
	surface.content_margin_left = 16
	surface.content_margin_right = 16
	card.add_theme_stylebox_override("panel", surface)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(card)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 9)
	card.add_child(stack)
	return stack

func _make_scene_shade() -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.16, 0.69, 0.89, 1.0])
	gradient.colors = PackedColorArray([Color("#1a221d93"), Color("#1a221d00"), Color("#1a221d00"),
		Color("#1a221d22"), Color("#1a221d84")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 256
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return shade

func _show_field(kind: String, height: float, immerse: bool = false) -> void:
	var parent: Control = _stage if immerse else _center
	if _terrain_kind != kind:
		if is_instance_valid(_field):
			if _field.get_parent() != null:
				_field.get_parent().remove_child(_field)
			_field.queue_free()
		_terrain_kind = kind
		_field_scenario = ""
		_pan = Vector3.ZERO
		_zoom = ConquestTerrainAdapter.CAMP_ZOOM if kind == "camp" else ConquestTerrainAdapter.BATTLE_ZOOM
		_field = SubViewportContainer.new()
		_field.stretch = true
		_field.mouse_filter = Control.MOUSE_FILTER_STOP
		_field.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_field.gui_input.connect(_on_stage_input)
		var viewport := SubViewport.new()
		viewport.own_world_3d = true
		viewport.msaa_3d = Viewport.MSAA_DISABLED
		viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		_field.add_child(viewport)
		_terrain = ConquestTerrainAdapter.new()
		viewport.add_child(_terrain)
		parent.add_child(_field)
		_terrain.build_conquest(kind == "camp")
		if kind == "camp":
			_convoys = ConquestLogisticsView.new()
			_terrain.add_child(_convoys)
			_convoys.setup(_terrain)
		else:
			_battle_view = ConquestBattleView.new()
			_terrain.add_child(_battle_view)
			_battle_view.setup(_terrain)
	elif _field.get_parent() != parent:
		if _field.get_parent() != null:
			_field.get_parent().remove_child(_field)
		parent.add_child(_field)
	if immerse:
		_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_stage.move_child(_field, 0)
		_stage.move_child(_pins, -1)
		_stage.show()
		var renderer := RenderingServer.get_video_adapter_name().to_lower()
		if kind == "battle" and (OS.has_feature("web") or "llvmpipe" in renderer):
			var dense: bool = _snap.phase == "battle" and _snap.battle.attacker.size() + _snap.battle.defender.size() >= 9
			_field.stretch_shrink = 3 if dense else 1
			_terrain.set_battle_detail(dense)
	_field.custom_minimum_size.y = height
	_terrain.camera.h_offset = -2.7 if kind == "battle" else 0.0
	if kind == "camp":
		_sync_facilities()

func _sync_facilities() -> void:
	_terrain.sync_facilities(core.economy.facilities, core.economy.construction_job)

func _on_stage_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if _snap.phase == "result":
			return
		_zoom = clampf(_zoom + (-1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.2), 12.0, 26.0)
		_terrain.camera.size = _zoom
	elif event.button_index == MOUSE_BUTTON_LEFT and _snap.get("phase") == "camp":
		var found := ""
		var distance := 66.0
		for id in _pin_locations:
			var point: Vector3 = _pin_locations[id] - Vector3.UP * 0.85
			var gap := _screen_at(point).distance_to(event.position)
			if gap < distance:
				found = id
				distance = gap
		if not found.is_empty():
			_select_plot(found)

func _screen_at(point: Vector3) -> Vector2:
	var view := _field.get_child(0) as SubViewport
	return _terrain.camera.unproject_position(point) * _field.size / Vector2(view.size)

func _position_pins() -> void:
	var view := _field.get_child(0) as SubViewport
	if view.size.x < 2 or view.size.y < 2:
		return
	var bounds := Rect2(Vector2(10, 61), _stage.size - Vector2(20, 121))
	for id in _pin_buttons:
		var pin: Button = _pin_buttons[id]
		var point := _screen_at(_pin_locations[id])
		pin.position = point - Vector2(pin.size.x / 2.0, pin.size.y)
		pin.visible = bounds.has_point(point)
	for slot in _formation_pins:
		var pin: Button = _formation_pins[slot]
		var at := _battle_view.slot_point(slot, true) + Vector3(-2.29, 0.12, 0.18)
		var point := _screen_at(at)
		pin.position = point - Vector2(pin.size.x / 2.0, pin.size.y * 0.56)
		pin.visible = bounds.has_point(point)
	if not _formation_pins.is_empty():
		_pins.queue_redraw()

func _draw_formation_links() -> void:
	for slot in _formation_pins:
		var button: Button = _formation_pins[slot]
		if button.visible and not button.disabled:
			var from := button.position + Vector2(button.size.x + 2.0, button.size.y * 0.58)
			var to := _screen_at(_battle_view.slot_point(slot, true) + Vector3(-1.08, 0.065, 0.21))
			_pins.draw_line(from, to, Color("#e3cd91bb"), 1.35, true)
			_pins.draw_circle(to, 2.5, Color("#e3cd91bb"))

func _position_shipments() -> void:
	var view := _field.get_child(0) as SubViewport
	if view.size.x < 2 or view.size.y < 2:
		return
	for shipment in _snap.logistics.shipments:
		var marker: PanelContainer = _shipment_markers.get(shipment.id)
		var point := _convoys.wagon_position(shipment.id)
		if marker == null or point == Vector3.ZERO:
			continue
		var label := marker.get_child(0) as Label
		label.text = _shipment_text(shipment)
		marker.position = _screen_at(point + Vector3(0, 0.14, 1.11)) - Vector2(marker.size.x * 0.5, 0)
		marker.visible = Rect2(Vector2(14, 65), _stage.size - Vector2(28, 143)).has_point(marker.position)

func _camp_pin(id: String, name: String, point: Vector3, primary: bool) -> void:
	var button := _add_button(_pins, name, func(): _select_plot(id), primary, 15)
	var border := Color("#ddbd80") if primary else Color("#b0bb9966")
	var normal := _button_style(Color("#e3c287") if primary else Color("#27342ced"), border)
	normal.content_margin_left = 15
	normal.content_margin_right = 15
	button.add_theme_stylebox_override("normal", normal)
	button.size = button.get_combined_minimum_size()
	_pin_buttons[id] = button
	_pin_locations[id] = point

func _select_plot(id: String) -> void:
	var target := CampaignLessons.next_lesson(_snap.map.first_wins)
	var order := _camp_order(target, _snap.economy, _snap.army, _snap.logistics)
	var is_guided_plot: bool = order.get("plot", "") == id
	_camp_tab = "" if is_guided_plot else "plot"
	_camp_plot = "" if is_guided_plot else id
	_refresh()

func _configure_field_battle(node: Dictionary, gate_alive: bool) -> void:
	var id := str(_snap.current_node)
	var scenario := id + ":" + str(_snap.route_choice)
	if scenario == _field_scenario:
		return
	_field_scenario = scenario
	_terrain.configure_battle(node, gate_alive, id)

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
	_stage.hide()
	var left := _left.get_parent() as ScrollContainer
	left.custom_minimum_size.x = 430 if phase == "title" else 318
	_battle_labels.clear()
	_battle_focus_buttons.clear()
	_phase_label.text = _phase_chinese(phase)
	match phase:
		"title":    _show_title()
		"camp":
			_show_camp()
			_update_camp_progress()
		"world":    _show_world()
		"prebattle":_show_prebattle()
		"battle":   _show_battle()
		"result":   _show_result()
	if is_instance_valid(_desk_notice):
		_desk_notice.get_parent().move_child(_desk_notice, -1)
	_sync_notice()

func _phase_chinese(p: String) -> String:
	return {"title":"主菜单","camp":"营地","world":"天下","prebattle":"战前","battle":"交战","result":"结算"}.get(p, p)

func _clear_panels() -> void:
	_progress.clear()
	_objective_label = null
	_desk_notice = null
	_pin_buttons.clear()
	_pin_locations.clear()
	_formation_pins.clear()
	_roster_buttons.clear()
	_shipment_markers.clear()
	for column in [_left, _center, _footer, _pins]:
		for child in column.get_children():
			column.remove_child(child)
			if child != _field:
				child.queue_free()

func _update_top_bar() -> void:
	for child in _top_bar.get_children():
		_top_bar.remove_child(child)
		child.queue_free()
	_numbers.clear()
	var title: bool = _snap.get("phase") == "title"
	var emperor: bool = _snap.get("economy", {}).get("unlocks", {}).has("empire")
	emperor = emperor and (_snap.phase != "result" or _snap.unification_seen)
	var role := "秦始皇" if emperor else "秦王政"
	var mark := _chip("大秦  ·  2076" if title else role, PAPER, 18)
	mark.add_theme_font_override("font", _heading_font)
	if not title:
		var resource_colors := {"food": Color("#eac984"), "material": Color("#d4dfb4"),
			"money": Color("#efdba2"), "supplies": Color("#d6ccc3")}
		for resource in CampEconomy.RESOURCES:
			_numbers[resource] = _chip("", resource_colors[resource], 16)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(gap)
	if _snap.get("phase") in ["camp", "world"]:
		var in_camp: bool = _snap.phase == "camp"
		_add_button(_top_bar, "营地", func(): _travel("camp"), in_camp, 16)
		_add_button(_top_bar, "天下", func(): _travel("world"), not in_camp, 16)
	_clock_label = _chip("", Color("#c7dbcd"), 14)
	_clock_label.get_parent().visible = not title
	_phase_label = _chip("", Color("#c7dbcd"), 14)
	_phase_label.get_parent().visible = _snap.get("phase") in ["prebattle", "battle", "result"]
	if _show_fps:
		_fps_label = _chip("FPS %d" % Engine.get_frames_per_second(), Color("#bbdcb4"), 14)
	_add_button(_top_bar, "音乐", _music_settings)
	_update_inventory()
	_clock_text()

func _chip(text: String, color: Color, points: int) -> Label:
	var cell := PanelContainer.new()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _button_style(Color("#262d25ed"), Color("#b9a57c55"))
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	cell.add_theme_stylebox_override("panel", style)
	_top_bar.add_child(cell)
	var label := _add_label(cell, text, color, points)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label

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
	_show_field("camp", 0.0, true)
	_pan = Vector3(-3.6, 0, -0.6)
	_terrain.set_view(_pan)
	_add_spacer(_left, 80)
	_opening_text("战国末年  ·  公元前230年", 16, GOLD)
	_opening_text("秦王政东出", 52, PAPER, true)
	_add_spacer(_left, 8)
	_opening_text("你是秦王政。你要结束诸侯割据，韩国挡在秦军东进的路上。先夺前哨，粮车才能开到新郑城下。", 18, PAPER)
	_opening_text("来自2076年的参谋可以分析军情。攻哪一处、调多少兵，由你下令。", 17, PAPER)
	_add_spacer(_left, 14)
	var entries := HBoxContainer.new()
	entries.add_theme_constant_override("separation", 9)
	_left.add_child(entries)
	_add_button(entries, "开启征程", _new_campaign, true, 18)
	if core.has_saved_progress():
		_add_button(entries, "继续游戏", func(): _do("load"), false, 18)
	if FileAccess.file_exists(ConquestCore.SAVE_PATH + ".bak"):
		_add_button(_left, "恢复上一份备份", func(): _do("load", {"backup": true}))

func _opening_text(text: String, points: int, tone: Color, heading: bool = false) -> void:
	var label := _headline(_left, text, points, tone) if heading else _add_label(_left, text, tone, points)
	label.add_theme_color_override("font_outline_color", Color("#101a15"))
	label.add_theme_constant_override("outline_size", 8 if heading else 6)

func _travel(destination: String) -> void:
	if core.phase != destination:
		_do("go_to_" + destination)

func _desk(context: String, heading: String, detail: String = "") -> VBoxContainer:
	var pane := _card(_left)
	_add_label(pane, context, GOLD, 14)
	_headline(pane, heading, 26)
	if not detail.is_empty():
		_add_label(pane, detail, PAPER, 15)
	_desk_notice = _add_label(pane, "", GOLD, 14)
	_desk_notice.hide()
	return pane

func _lesson_context(node_id: String) -> String:
	var lesson: Dictionary = CampaignLessons.LESSONS.get(node_id, {})
	if not lesson.is_empty():
		var index := CampaignLessons.LESSONS.keys().find(node_id) + 1
		return "六国 %d/12  ·  %s" % [index, lesson.skill]
	var node: Dictionary = _get_data_dict("nodes").get(node_id, {})
	return "远征  ·  " + str(node.get("chapter", "军令"))

func _desk_tabs(panel: VBoxContainer, tabs: Array[String], selected: String, on_pick: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	panel.add_child(row)
	for tab in tabs:
		var button := _add_button(row, tab, on_pick.bind(tab), tab == selected)
		button.size_flags_horizontal = SIZE_EXPAND_FILL

func _music_settings() -> void:
	_score.unlock()
	var menu := PopupPanel.new()
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(260, 110)
	menu.add_child(content)
	_add_label(content, "音乐音量", Color("#e5d2a4"), 18)
	var gain := HSlider.new()
	gain.max_value = 100
	gain.value = _score.volume_percent
	gain.value_changed.connect(_score.set_volume)
	content.add_child(gain)
	var switch := CheckButton.new()
	switch.text = "播放音乐"
	switch.button_pressed = _score.music_enabled
	switch.toggled.connect(_score.set_music_enabled)
	content.add_child(switch)
	_add_button(content, "关闭", menu.hide)
	add_child(menu)
	menu.popup_hide.connect(menu.queue_free)
	menu.popup_centered()

func _new_campaign() -> void:
	var has_save := core.has_saved_progress()
	if _web_check:
		_last_action = {"action": "new_menu", "requires_confirmation": has_save}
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
		KEY_F11:
			if not OS.has_feature("web"):
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			if phase == "prebattle":
				var slot: String = ArmyRoster.SLOTS[event.keycode - KEY_1]
				if slot in _snap.army.open_slots:
					_choose_slot(slot, str(_snap.army.formation.get(slot, "")))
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
	var army: Dictionary = _snap.army
	var deliveries: Dictionary = _snap.logistics
	var unlocks: Dictionary = eco.unlocks
	_show_field("camp", 0.0, true)

	var target := CampaignLessons.next_lesson(_snap.map.first_wins)
	var order := _camp_order(target, eco, army, deliveries)
	var tab := "军令" if _camp_tab.is_empty() or _camp_tab == "plot" else _camp_tab
	var focus_plot: String = order.get("plot", "") if _camp_tab.is_empty() else _camp_plot
	var task := _desk(_lesson_context("Q02" if order.get("map_node") == "Q02" else target),
		str(order.title) if tab == "军令" else tab, str(order.detail) if tab == "军令" else "")
	if _snap.clock.paused:
		_add_button(task, "继续模拟", func(): _do("resume"), true)
	_desk_tabs(task, ["军令", "营建", "军备", "粮道"], tab, _select_camp_tab)

	for shipment in deliveries.shipments:
		var marker := PanelContainer.new()
		marker.add_theme_stylebox_override("panel", _button_style(Color("#293b2eed"), Color("#c2c79c85")))
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var details := _add_label(marker, "", Color("#f2ecc8"), 15)
		details.autowrap_mode = TextServer.AUTOWRAP_OFF
		_pins.add_child(marker)
		marker.hide()
		_shipment_markers[shipment.id] = marker
	for facility in eco.facilities:
		var id: String = facility.id
		var type: String = facility.type
		var elevation: float = {"farm": 0.79, "warehouse": 3.19, "lumber": 1.86}.get(type, 2.08)
		var point := _terrain.facility_point(id) + Vector3.UP * elevation
		var priority: bool = id == focus_plot
		_camp_pin(id, _facility_name(type), point, priority)
	if unlocks.has("first_collect") and not unlocks.has("barracks_built"):
		var building: bool = eco.construction.get("type", "") == "barracks"
		_camp_pin("@barracks", "军营施工中" if building else "军营空地",
			_terrain.plot_point("barracks") + Vector3.UP * 0.9, true)
	_position_pins()

	match tab:
		"营建": _show_build_menu(task, eco)
		"军备": _show_camp_army(task, eco, army)
		"粮道":
			_show_camp_supply(task, eco, deliveries)
			_show_detachments(task)
		_:
			if not focus_plot.is_empty():
				_show_camp_plot(task, eco, army, focus_plot, _camp_tab.is_empty())
			elif order.has("build"):
				if eco.construction.is_empty():
					_build_button(task, order.build)
				else:
					_show_construction(task)
			elif order.has("shipment"):
				_progress[order.shipment] = _add_label(task, "", GOLD, 15)
			else:
				var node: String = order.get("map_node", target)
				var action: String = order.get("action", "展开远征地图")
				_add_button(task, action, _open_map.bind(node), true)
				_show_lesson_preparation(task, target, eco)
	_add_session_controls()

func _camp_order(target: String, eco: Dictionary, army: Dictionary, deliveries: Dictionary) -> Dictionary:
	var unlocks: Dictionary = eco.unlocks
	if target.is_empty():
		return {"title": "远征营地", "detail": "军粮、部队、粮道都由你安排。准备好后，选一条远征路线。"}
	if target == "Q01":
		if not unlocks.has("first_collect"):
			for shipment in deliveries.shipments:
				if shipment.resource == "food":
					return {"title": "粮车在途", "detail": "等粮车到仓，这批粮才可动用。", "shipment": shipment.id}
			return {"title": "令农庄运粮", "detail": "韩军挡住东出粮道。先把第一车粮送进仓，再集结能夺下前哨的三队兵。", "plot": "farm_0"}
		if not unlocks.has("barracks_built"):
			return {"title": "征建军营", "detail": "首车粮已入仓。营里只有两队兵，建起军营才能补齐第三队。", "plot": "@barracks"}
		if army.units.size() < 3:
			for facility in eco.facilities:
				if facility.type == "barracks":
					return {"title": "集结第三队", "detail": "补一队步阵，和原来的步阵一起护住后排弩队。", "plot": facility.id}
	if target == "Q02":
		if not core.economy.has_facility("workshop"):
			return {"title": "开设军需坊", "detail": "用前哨所得的材料备战新郑。军需坊能把材和钱加工成军资。", "build": "workshop"}
		if not unlocks.has("workshop_supplies_delivered"):
			for facility in eco.facilities:
				if facility.type != "workshop":
					continue
				for shipment in deliveries.shipments:
					if shipment.facility_id == facility.id:
						return {"title": "军资已装车", "detail": "车到仓后，这批军资就能带去新郑。", "shipment": shipment.id}
				if int(facility.local_buffer) > 0 and core.economy.dispatch_space("supplies") > 0:
					return {"title": "将军资运回仓库", "detail": "这批成品还在军需坊，派车运回就能用于出征。", "plot": facility.id}
				if not unlocks.has("supplies_batch"):
					return {"title": "备好新郑军资", "detail": "先派一个工组，再用材和钱加工军资。", "plot": facility.id}
	if target == "Q03" and not _snap.map.integrated.has("Q02"):
		return {"title": "把韩地接入粮道", "detail": "新郑已归秦。接入韩地后，每分钟会送来一批粮。", "map_node": "Q02", "action": "接入韩地"}
	var lesson: Dictionary = CampaignLessons.LESSONS[target]
	var node_name: String = _get_data_dict("nodes")[target].name
	return {"title": "备战" + node_name, "detail": lesson.brief, "action": "查看" + node_name}

func _show_lesson_preparation(panel: VBoxContainer, target: String, eco: Dictionary) -> void:
	match target:
		"Q04":
			if not core.economy.has_facility("waystation") and eco.construction.is_empty():
				_build_button(panel, "waystation", false)
		"Q05", "Q06":
			_add_button(panel, "查看整备" if target == "Q05" else "军营换装攻城队", _select_camp_tab.bind("军备"))

func _select_camp_tab(tab: String) -> void:
	_camp_tab = "" if tab == "军令" else tab
	_camp_plot = ""
	_refresh()

func _open_map(node_id: String) -> void:
	_world_plot = node_id
	_world_panel = ""
	_show_mainland = node_id.begins_with("Q")
	_travel("world")

func _show_camp_plot(panel: VBoxContainer, eco: Dictionary, army: Dictionary, plot_id: String, guided: bool) -> void:
	if plot_id == "@barracks":
		for facility in eco.facilities:
			if facility.type == "barracks":
				plot_id = facility.id
				break
	if plot_id == "@barracks":
		if not guided:
			_add_label(panel, "军营空地", GOLD, 20)
		if not eco.construction.is_empty():
			_show_construction(panel)
		else:
			_build_button(panel, "barracks")
		return

	var facility := core.economy.get_facility(plot_id)
	if facility.is_empty():
		return
	var id: String = facility.id
	var type: String = facility.type
	var definition: Dictionary = _get_data_dict("facility_defs")[type]
	if int(facility.local_buffer) > 0:
		var label := "运粮入仓" if type == "farm" else "派车运回"
		_add_button(panel, label, func(): _do("manual_collect", {"facility_id": id}), true)
	if guided and type == "farm":
		_progress[id] = _add_label(panel, "", STONE, 15)
		return
	if type == "warehouse":
		_add_label(panel, "粮车抵达后，货物才计入上方库存。", Color("#cbd9c9"), 15)
	var limits: Array = definition.get("worker_slots", [])
	if not limits.is_empty() and (not guided or (type == "workshop" and int(facility.workers) == 0)):
		var row := HBoxContainer.new()
		panel.add_child(row)
		var count := int(facility.workers)
		if not guided:
			_add_button(row, "减少工组", func(): _do("assign_workers", {"facility_id": id, "count": count - 1})).disabled = count == 0
		_add_button(row, "分配工组", func(): _do("assign_workers", {"facility_id": id, "count": count + 1}), guided).disabled = count >= int(limits[int(facility.level) - 1])
	if definition.has("recipe"):
		var processing: bool = int(facility.get("output_reserved", 0)) > 0
		if not guided or (int(facility.workers) > 0 and not processing and int(facility.local_buffer) == 0):
			_add_button(panel, "加工军资 · %s" % _cost_text(definition.recipe.input),
				func(): _do("start_production", {"facility_id": id}), guided)
		if processing:
			_add_button(panel, "取消加工", func(): _do("cancel_production", {"facility_id": id}))
	if eco.unlocks.has("E2") and int(facility.level) < int(definition.get("max_level", 1)):
		_add_button(panel, "升级设施", func(): _do("upgrade", {"facility_id": id}))
	if type == "barracks":
		_show_camp_army(panel, eco, army, guided)
	if type == "academy":
		_show_research(panel)
	_progress[id] = _add_label(panel, "", STONE, 15)

func _show_construction(panel: VBoxContainer) -> void:
	_progress["construction"] = _add_label(panel, "", Color("#f4cf89"), 15)
	_add_button(panel, "撤销施工", func(): _do("cancel_construction"))

func _build_button(panel: VBoxContainer, type: String, primary := true) -> void:
	var definition: Dictionary = _get_data_dict("facility_defs")[type]
	_add_button(panel, "建%s · %s" % [_facility_name(type), _cost_text(definition.build_cost[0])],
		func(): _do("build", {"type": type}), primary)

func _show_build_menu(panel: VBoxContainer, eco: Dictionary) -> void:
	_add_label(panel, "营地建设", Color("#fae1aa"), 22)
	if not eco.construction.is_empty():
		_show_construction(panel)
		return
	for type in _get_data_dict("facility_defs"):
		var definition: Dictionary = _get_data_dict("facility_defs")[type]
		var unlock: String = definition.get("unlock_after", "")
		if type in ["basic_material", "office"] or definition.get("build_cost", []).is_empty():
			continue
		if not unlock.is_empty() and not eco.unlocks.has(unlock):
			continue
		if type != "farm" and core.economy.has_facility(type):
			continue
		_build_button(panel, type)
	if eco.unlocks.has("first_collect") and not eco.unlocks.has("lumber_built"):
		_add_button(panel, "基础采料 · 20秒", func(): _do("base_gather"))
	for facility in eco.facilities:
		var id: String = facility.id
		_add_button(panel, "查看 " + _facility_name(facility.type), func(): _select_plot(id))

func _show_camp_army(panel: VBoxContainer, eco: Dictionary, arm: Dictionary, guided := false) -> void:
	if not guided:
		_add_label(panel, "军营与部队", GOLD, 19)
	var unlocks: Dictionary = eco.unlocks
	if not arm.train_job.is_empty():
		_progress["barracks_job"] = _add_label(panel, "", Color("#f5d391"), 15)
		_add_button(panel, "取消军营作业", func(): _do("cancel_barracks"))
	elif core.economy.has_facility("barracks"):
		for type in _get_data_dict("unit_defs"):
			var definition: Dictionary = _get_data_dict("unit_defs")[type]
			if definition.unlock != "start" and not unlocks.has(definition.unlock):
				continue
			if guided and type != "infantry":
				continue
			var chosen: String = type
			_add_button(panel, "训练%s · %s" % [_unit_name(type), _cost_text(definition.train_cost)],
				func(): _do("train", {"type": chosen}), chosen == "infantry" and arm.units.size() < 3)
		if not guided:
			_add_button(panel, "应急征集 · 20粮 10钱", func(): _do("emergency"))
		if arm.units.filter(func(unit): return unit.readiness >= 60).size() < 3 and arm.units.size() >= 3:
			_add_button(panel, "基础整训 · 20粮", func(): _do("basic_drill"))
	for unit in arm.units:
		var id: String = unit.id
		_add_label(panel, "%s  整备%d%s" % [_unit_name(unit.type), int(unit.readiness),
			" · 副军" if not core.army.is_free(id) else ""])
		var module: String = {"archer":"M5", "siege":"M6"}.get(unit.type, "")
		if not module.is_empty() and unlocks.has(module) and core.army.is_free(id):
			var equipped: bool = unit.get("module", "") == module
			var target_module := "" if equipped else module
			_add_button(panel, "撤下试制模块" if equipped else ("装配连弩" if module == "M5" else "装配雷炮"),
				func(): _do("equip_module", {"unit_id": id, "module": target_module}))
		if int(unit.readiness) < 100:
			_add_button(panel, "复整 " + _unit_name(unit.type), func(): _do("restore_readiness", {"unit_id": id}))
		if arm.train_job.is_empty() and unlocks.has("M3") and unit.type != "siege":
			_add_button(panel, "换装攻城队 · " + _unit_name(unit.type),
				func(): _do("refit", {"unit_id": id, "type": "siege"}))
	if core.economy.has_facility("academy") and _camp_tab == "军备":
		_show_research(panel)

func _show_camp_supply(panel: VBoxContainer, eco: Dictionary, delivery: Dictionary) -> void:
	_add_label(panel, "运输与订单", Color("#fae1aa"), 22)
	var unlocks: Dictionary = eco.unlocks
	if unlocks.has("L1"):
		_add_button(panel, "停用自动收储" if delivery.auto_collect else "启用粮官自动收储",
			func(): _do("toggle_auto_collect"))
	if unlocks.has("E2"):
		_add_button(panel, "暂停军资续作" if eco.auto_produce else "配额生产 · %d军资" % core.economy.production_target,
			func(): _do("toggle_auto_produce"))
		var quota := HBoxContainer.new()
		for amount in [40, 80, 120]:
			var target: int = amount
			_add_button(quota, str(target), func(): _do("production_policy", {"target": target}))
		panel.add_child(quota)
	if unlocks.has("G6"):
		for slot in [1, 2]:
			var id: int = slot
			_add_button(panel, "保存配额 %d" % id, func(): _do("production_preset", {"slot": id, "store": true}))
			if _snap.production_presets.has(id):
				_add_button(panel, "套用配额 %d · %d军资" % [id, int(_snap.production_presets[id].target)],
					func(): _do("production_preset", {"slot": id}))
	for order in _get_data("economy_orders"):
		if not unlocks.has(order.get("unlock", "")):
			continue
		var id: String = order.id
		_add_button(panel, "%s · %s → %s" % [order.name, _cost_text(order.input), _cost_text(order.output)],
			func(): _do("fill_order", {"order_id": id}))

func _footer_gap() -> void:
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.add_child(gap)

func _add_session_controls(running := true, allow_speed := true) -> void:
	_footer_gap()
	if running:
		var paused: bool = _snap.clock.paused
		_add_button(_footer, "继续" if paused else "暂停", func(): _do("resume" if paused else "pause"))
		if allow_speed:
			var speed := int(_snap.clock.speed)
			_add_button(_footer, "%d×" % speed, func(): _do("set_speed", {"speed": 2 if speed == 1 else 1}))
	_add_button(_footer, "存档", func(): _do("save"))
	_add_button(_footer, "主菜单", func(): _do("return_to_title"))

func _show_research(panel: VBoxContainer) -> void:
	_add_label(panel, "工学馆", Color("#d8ba75"), 19)
	if not _snap.research_queue.is_empty():
		_progress["research"] = _add_label(panel, "", Color("#e9bc65"))
		return
	for id in core.tech_defs.keys() + ["MIII"]:
		var check := core.research_status(id)
		if not check.ok:
			continue
		var chosen: String = id
		_add_button(panel, "%s · %s" % [check.tech.name, _cost_text(check.tech.cost)],
			func(): _do("research", {"tech_id": chosen}))
		_add_label(panel, check.tech.description, Color("#b5c9bc"), 13)
	for id in _snap.researched:
		if not _snap.economy.unlocks.has(id) and core.tech_defs.has(id):
			_add_label(panel, str(core.tech_defs[id].name) + " · 待试制", Color("#b5c9bc"), 13)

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
	_update_detachments()
	for shipment in _snap.logistics.shipments:
		if _progress.has(shipment.id):
			_progress[shipment.id].text = _shipment_text(shipment)

func _shipment_text(shipment: Dictionary) -> String:
	return "%d%s在途 · %.1f秒" % [int(shipment.amount),
		_resource_name(shipment.resource), float(shipment.ticks_left) / 10.0]

## ── World map ───────────────────────────────────────────────────────────────

func _show_world() -> void:
	var imperial: bool = _snap.economy.unlocks.has("empire")
	var overseas := imperial and not _show_mainland
	var entries := {}
	for id in _get_data_dict("nodes"):
		if id.begins_with("W") == overseas:
			entries[id] = _get_data_dict("nodes")[id]
	if not entries.has(_world_plot):
		_world_plot = "" if overseas else CampaignLessons.next_lesson(_snap.map.first_wins)

	_headline(_center, "天下 · 远征路线" if overseas else "天下 · 秦与六国", 28)
	var atlas := ConquestAtlas.new()
	atlas.sites = entries
	atlas.won = _snap.map.first_wins
	atlas.world = overseas
	_center.add_child(atlas)
	for id in entries:
		var node_id: String = id
		var selected := node_id == _world_plot
		var owned: bool = _snap.map.owned.has(node_id)
		var reachable := core.node_block_reason(node_id).is_empty()
		var title: String = entries[id].name
		var show_name := selected or node_id == "Q02" or (overseas and reachable and not owned)
		var chip := title if show_name else ("▣" if owned else ("◇" if reachable else "·"))
		var button := _add_button(atlas, chip, _select_site.bind(node_id), selected, 14)
		button.tooltip_text = "%s · %s" % [title, "已攻取" if owned else ("可出征" if reachable else "尚未解锁")]
		if not selected:
			var tint := Color("#d3c087") if reachable or owned else Color("#91815e")
			var paper := Color("#6c5838") if reachable or owned else Color("#313d32")
			var pin_style := _button_style(paper, tint)
			pin_style.content_margin_left = 6
			pin_style.content_margin_right = 6
			pin_style.content_margin_top = 2
			pin_style.content_margin_bottom = 2
			button.add_theme_stylebox_override("normal", pin_style)
		button.size = button.get_combined_minimum_size()
		atlas.resized.connect(func():
			button.position = atlas.site_point(node_id) * atlas.size - button.size / 2.0)
		button.position = atlas.site_point(node_id) * atlas.size - button.size / 2.0

	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 20)
	_center.add_child(legend)
	_add_label(legend, "▣  已攻取", GOLD, 13).autowrap_mode = TextServer.AUTOWRAP_OFF
	_add_label(legend, "◇  可出征", Color("#f1e0b2"), 13).autowrap_mode = TextServer.AUTOWRAP_OFF
	_add_label(legend, "·  尚未解锁", STONE, 13).autowrap_mode = TextServer.AUTOWRAP_OFF
	var site: Dictionary = entries.get(_world_plot, {})
	var context := _lesson_context(_world_plot) if not site.is_empty() else ("远征" if overseas else "六国")
	var desk := _desk(context, str(site.get("name", "选择远征路线" if overseas else "秦与六国")))
	var tabs: Array[String] = ["据点"]
	if not _snap.map.first_wins.is_empty():
		tabs.append("战事")
	if _snap.economy.unlocks.has("G5"):
		tabs.append("副军")
	if tabs.size() > 1:
		_desk_tabs(desk, tabs, _world_panel if not _world_panel.is_empty() else "据点", _select_world_tab)
	match _world_panel:
		"战事": _show_events(desk)
		"副军": _show_detachments(desk)
		_:
			if site.is_empty():
				_show_reachable_sites(desk, entries)
			else:
				_show_world_site(desk, _world_plot, site)
	_update_regions()
	if imperial:
		_add_button(desk, "查看六国" if overseas else "查看远征", func():
			_show_mainland = not _show_mainland
			_world_plot = ""
			_world_panel = ""
			_refresh())
	_add_session_controls()

func _select_world_tab(tab: String) -> void:
	_world_panel = "" if tab == "据点" else tab
	_refresh()

func _select_site(id: String) -> void:
	_world_plot = id
	_world_panel = ""
	_refresh()

func _show_reachable_sites(panel: VBoxContainer, entries: Dictionary) -> void:
	var count := 0
	for id in entries:
		if _snap.map.owned.has(id) or not core.node_block_reason(id).is_empty():
			continue
		var node_id: String = id
		var node: Dictionary = entries[id]
		_add_button(panel, "%s · %s" % [node.name, _cost_text(node.expedition_cost)], _select_site.bind(node_id))
		count += 1
	if count == 0:
		_add_label(panel, "选择地图上的据点，可查看战果或出征条件。", PAPER, 15)

func _show_world_site(panel: VBoxContainer, id: String, node: Dictionary) -> void:
	_add_label(panel, "%s · %s" % [node.chapter, node.year], STONE, 14)
	var region: Dictionary = _snap.map.integrated.get(id, {})
	if not region.is_empty():
		_progress["region:" + id] = _add_label(panel, "已安排接入", Color("#a3d4b2"))
		var next := CampaignLessons.next_lesson(_snap.map.first_wins)
		if id == "Q02" and next == "Q03":
			_add_button(panel, "查看山口先遣", _select_site.bind(next), true)
		if _snap.economy.unlocks.has("G3"):
			_add_button(panel, "停运" if region.get("route_open", true) else "复运",
				func(): _do("toggle_route", {"node_id": id}))
		if node.get("port", false) and _snap.economy.unlocks.has("hire_port"):
			_add_button(panel, "港务官已就任" if _snap.port_office == id else "任命港务官",
				func(): _do("appoint_port", {"node_id": id}))
		return
	if _snap.map.owned.has(id):
		_add_label(panel, "已攻取", Color("#a6ddae"))
		if node.has("region_income"):
			var discount := core.integration_discount(id)
			_show_integration(panel, id, "direct", "仓驿直辖", discount)
			_show_integration(panel, id, "local", "地方协作", discount)
		return
	var blocked := core.node_block_reason(id)
	if not blocked.is_empty():
		_add_label(panel, blocked, Color("#dbc28d"))
		return
	var lesson: Dictionary = CampaignLessons.LESSONS.get(id, {})
	var briefing: String = lesson.get("brief", node.get("scenario", ""))
	if not briefing.is_empty():
		_add_label(panel, briefing, PAPER, 15)
	_add_label(panel, "守军 %d 队   基础军需 %s" % [node.enemy.size(), _cost_text(node.expedition_cost)], GOLD, 15)
	var missing := _shortfall(node.expedition_cost, _snap.economy.available)
	if not missing.is_empty():
		_add_label(panel, "按基础费用还缺 " + _cost_text(missing), Color("#edb591"), 14)
	_add_button(panel, "进入布阵", func(): _do("select_node", {"node_id": id}), true)

func _show_integration(panel: VBoxContainer, id: String, method: String, name: String, discount: int) -> void:
	var offer := core.map.integration_offer(id, method, discount)
	_add_button(panel, name + " · " + _cost_text(offer.cost),
		func(): _do("integrate", {"node_id": id, "method": method}))
	_add_label(panel, "%d%s/分钟   %d秒接入" % [
		int(offer.amount), _resource_name(offer.resource), int(offer.setup_ticks) / 10], PAPER, 14)

func _shortfall(cost: Dictionary, available: Dictionary) -> Dictionary:
	var missing := {}
	for resource in cost:
		var gap := int(cost[resource]) - int(available.get(resource, 0))
		if gap > 0:
			missing[resource] = gap
	return missing

func _update_regions() -> void:
	if _snap.get("phase") != "world":
		return
	for id in _snap.map.integrated:
		if not _progress.has("region:" + id):
			continue
		var region: Dictionary = _snap.map.integrated[id]
		var ticks := int(region.get("setup_ticks", 0))
		_progress["region:" + id].text = "回流已暂停" if not region.get("route_open", true) else (
			"补给线 %.1f秒后开通" % (ticks / 10.0) if ticks > 0 else (
				"每分钟%d%s" % [int(region.amount) + int(region.get("port_bonus", 0)), _resource_name(region.resource)]))
	for id in _snap.event_jobs:
		if _progress.has("event:" + id):
			_progress["event:" + id].text = "%s · %.1f秒" % [
				core.event_defs[id].name, float(_snap.event_jobs[id].ticks_left) / 10.0]
	_update_detachments()

func _show_events(panel: VBoxContainer) -> void:
	for key in core.event_defs:
		var id: String = key
		var definition: Dictionary = core.event_defs[id]
		if not _snap.map.first_wins.has(definition.after):
			continue
		if _snap.completed_events.has(id):
			_add_label(panel, str(definition.name) + " · 已完成", Color("#a3d4b2"), 13)
		elif _snap.event_jobs.has(id):
			_progress["event:" + id] = _add_label(panel, "", Color("#f0d090"), 13)
		else:
			_add_button(panel, str(definition.name) + " · " + _cost_text(definition.cost),
				func(): _do("trigger_event", {"event_id": id}))
			_add_label(panel, definition.description, Color("#b5c9bc"), 13)

func _show_detachments(panel: VBoxContainer) -> void:
	if not _snap.economy.unlocks.has("G5"):
		return
	_add_label(panel, "副军委派", Color("#d8ba75"), 18)
	for id in _snap.detachments:
		var task: String = id
		_progress["detachment:" + task] = _add_label(panel, "", Color("#d0d8ce"))
		_add_button(panel, "下一检查点召回", func(): _do("recall_detachment", {"id": task}))
	var available := []
	for unit in _snap.army.units:
		if core.army.is_free(unit.id) and unit.readiness >= 60 and unit.id not in _snap.army.formation.values():
			available.append(unit.id)
	var heroes := []
	for id in _get_data_dict("hero_defs"):
		var person: Dictionary = _get_data_dict("hero_defs")[id]
		if _snap.economy.unlocks.has(person.unlock) and id != _snap.army.hero_slot and not _snap.detachments.values().any(func(job): return job.hero == id):
			heroes.append(id)
	if available.size() < 3 or heroes.is_empty():
		_add_label(panel, "需三支空闲预备队与一位空闲主将。", Color("#b5c9bc"), 13)
		return
	var troops := available.slice(0, 3)
	var hero: String = heroes[0]
	for id in _snap.map.integrated:
		var node: String = id
		if not core.map.connected(node):
			continue
		for option in ["patrol", "port"]:
			var template: String = option
			if template == "port" and not core.map.nodes[node].get("port", false):
				continue
			var definition: Dictionary = ConquestCore.ROUTINES[template]
			_add_button(panel, "%s · %s" % [definition.name, core.map.nodes[node].name], func():
				_confirm("副军委派", "%s率三队出发。花费 %s，回报 %s。" % [
					_get_data_dict("hero_defs")[hero].name, _cost_text(definition.cost), _cost_text(definition.reward)],
					func(): _do("dispatch_detachment", {"id": "task_%s_%d" % [node, Time.get_ticks_msec()],
						"node_id": node, "template": template, "hero_id": hero, "unit_ids": troops})))

func _update_detachments() -> void:
	for id in _snap.detachments:
		if not _progress.has("detachment:" + id):
			continue
		var job: Dictionary = _snap.detachments[id]
		var def: Dictionary = ConquestCore.ROUTINES[job.template]
		_progress["detachment:" + id].text = "%s · %.1f秒%s" % [
			def.name, (int(def.ticks) - int(job.elapsed)) / 10.0, " · 已请求召回" if job.recall else ""]

func _show_prebattle() -> void:
	var target: String = _snap.current_node
	var plan := core.expedition_plan()
	var node: Dictionary = plan.node
	var roster: Dictionary = _snap.army
	_show_field("battle", 0.0, true)
	_configure_field_battle(node, node.get("has_gate", false))
	_terrain.show_victory(false, _pan)
	var lesson: Dictionary = CampaignLessons.LESSONS.get(target, {})
	var desk := _desk(_lesson_context(target), "布阵 · " + str(node.name), lesson.get("brief", ""))
	var troops := core.army.units_in_formation().size()
	_add_label(desk, "已上阵 %d 队   军需 %s" % [troops, _cost_text(plan.cost)], GOLD, 15)
	var missing := _shortfall(plan.cost, _snap.economy.available)
	if not missing.is_empty():
		_add_label(desk, "还缺 " + _cost_text(missing), Color("#edb591"), 14)
	var deploy_check := core.deployment_status()
	if not deploy_check.ok:
		_add_label(desk, deploy_check.reason, STONE, 14)
	var actions := HBoxContainer.new()
	desk.add_child(actions)
	_add_button(actions, "回天下", func(): _do("go_to_world"))
	var launch := _add_button(actions, "开战", func(): _do("start_battle"), deploy_check.ok and missing.is_empty())
	launch.disabled = not deploy_check.ok or not missing.is_empty()

	var tabs: Array[String] = ["编队", "敌情"]
	if _snap.economy.unlocks.has("first_win_Q01"):
		tabs.append("任命")
	_desk_tabs(desk, tabs, _formation_tab, _select_formation_tab)
	_preview_battle(node, roster)
	for slot in ArmyRoster.SLOTS:
		var id: String = roster.formation.get(slot, "")
		var unit := core.army.get_unit(id)
		var open: bool = slot in roster.open_slots
		var label := "%s  %s" % [SLOT_NAMES[slot], _unit_name(unit.type) if not unit.is_empty() else ("空位" if open else "锁定")]
		var chosen: String = slot
		var button := _formation_button(_pins, label, id, chosen, func(): _choose_slot(chosen, id))
		button.add_theme_font_size_override("font_size", 14)
		button.custom_minimum_size = Vector2(82, 36)
		button.disabled = not open
		button.size = button.get_combined_minimum_size()
		_formation_pins[slot] = button
	_position_pins()
	match _formation_tab:
		"敌情": _show_scouting(desk, node)
		"任命": _show_officers(desk, roster)
		_: _show_deployment(desk, roster)
	_select_formation_unit(_selected_unit)
	_add_session_controls(false)

func _select_formation_tab(tab: String) -> void:
	_formation_tab = tab
	_refresh()

func _show_scouting(panel: VBoxContainer, node: Dictionary) -> void:
	if node.has("scenario") and not CampaignLessons.LESSONS.has(_snap.current_node):
		_add_label(panel, str(node.scenario), STONE, 15)
	if _snap.current_node == "Q03" and _snap.completed_events.has("S02"):
		_add_label(panel, "斥候已确认 · 林道抑制中列骑兵，右后排是弩队。", Color("#a3d4b2"), 13)
	if node.get("has_gate", false):
		_add_label(panel, "城门耐久 %d" % int(node.gate_hp), GOLD, 15)
	if node.get("has_escort_target", false):
		_add_label(panel, "车队耐久 %d" % int(node.escort_hp), GOLD, 15)
	for enemy in node.enemy:
		_add_label(panel, "%s · %s   耐久%d" % [SLOT_NAMES[enemy.slot], _unit_name(enemy.type), int(enemy.hp)], Color("#e3d1bf"), 14)

func _show_deployment(panel: VBoxContainer, roster: Dictionary) -> void:
	if _snap.current_node == "Q01" and core.army.units_in_formation().size() < 3:
		_add_label(panel, "选待命步阵，到前中阵位报到。", PAPER, 14)
	var plan := core.expedition_plan()
	for key in plan.node.get("routes", {}):
		var id: String = key
		var route: Dictionary = plan.node.routes[id]
		_add_button(panel, str(route.name) + (" · 已选" if _snap.route_choice == id else ""),
			func(): _do("choose_route", {"route_id": id}), _snap.route_choice == id)
	var placements := {}
	for slot in roster.formation:
		placements[roster.formation[slot]] = SLOT_NAMES[slot]
	for unit in roster.units:
		var id: String = unit.id
		var label := "%s · 整备%d · %s" % [_unit_name(unit.type), int(unit.readiness), placements.get(id, "待上阵")]
		var button := _formation_button(panel, label, id, "", _select_formation_unit.bind(id))
		button.size_flags_horizontal = SIZE_FILL
		button.add_theme_font_size_override("font_size", 15)
		button.disabled = int(unit.readiness) < 60 or not core.army.is_free(id)
		_roster_buttons[id] = button

func _show_officers(panel: VBoxContainer, roster: Dictionary) -> void:
	for kind in ["hero", "advisor"]:
		for id in _get_data_dict(kind + "_defs"):
			var definition: Dictionary = _get_data_dict(kind + "_defs")[id]
			if not _snap.economy.unlocks.has(definition.unlock):
				continue
			var person: String = id
			var role: String = kind
			_add_button(panel, "%s · %s" % [definition.name, "已任命" if roster.get(kind + "_slot") == person else "任命"],
				func(): _do("assign_" + role, {role + "_id": person}))
	var adviser: Dictionary = _get_data_dict("advisor_defs").get(roster.advisor_slot, {})
	for key in adviser.get("schemes", {}):
		var id: String = key
		var scheme: Dictionary = adviser.schemes[id]
		var name: String = {"supply_coord": "军需协调", "intake_plan": "接收预案",
			"scout": "先遣侦察", "break_formation": "破阵准备"}.get(id, scheme.get("name", id))
		_add_button(panel, name + " · " + _cost_text(scheme.cost) + (" · 已选" if _snap.scheme_choice == id else ""),
			func(): _do("choose_scheme", {"scheme_id": "" if _snap.scheme_choice == id else id}))

func _formation_button(parent: Node, text_value: String, id: String, slot: String, clicked: Callable) -> ConquestFormationButton:
	var button := ConquestFormationButton.new()
	if OS.has_feature("web"):
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	button.text = text_value
	button.unit_id = id
	button.slot = slot
	button.accept_unit = func(unit_id: String, target: String):
		_select_formation_unit("")
		_do("place_unit", {"unit_id": unit_id, "slot": target})
	button.pressed.connect(clicked)
	parent.add_child(button)
	return button

func _choose_slot(slot: String, current: String) -> void:
	if not _selected_unit.is_empty():
		var picked := _selected_unit
		_select_formation_unit("")
		_do("place_unit", {"unit_id": picked, "slot": slot})
	elif not current.is_empty():
		_select_formation_unit(current)

func _select_formation_unit(id: String) -> void:
	_selected_unit = id
	for unit_id in _roster_buttons:
		var button: Button = _roster_buttons[unit_id]
		if unit_id == id:
			button.add_theme_stylebox_override("normal", _button_style(Color("#676248"), GOLD))
		else:
			button.remove_theme_stylebox_override("normal")
	for slot in _formation_pins:
		var button: Button = _formation_pins[slot]
		var active := not button.disabled and not id.is_empty()
		var edge := GOLD if active else Color("#b3c6a48e")
		button.add_theme_stylebox_override("normal", _button_style(Color("#3a412dec"), edge))
	var roster: Dictionary = _snap.army
	_battle_view.show_pads(ArmyRoster.SLOTS, roster.formation, roster.open_slots, id)

## ── Battle ───────────────────────────────────────────────────────────────────

func _show_battle() -> void:
	var btl: Dictionary = _snap.get("battle", {})
	var node: Dictionary = core.expedition_plan().node
	_show_field("battle", 0.0, true)
	_configure_field_battle(node, int(btl.get("gate_hp", 0)) > 0)
	_terrain.show_victory(false, _pan)
	_battle_view.paused = _snap.clock.paused
	var command := _desk(_lesson_context(_snap.current_node), str(node.name))
	_battle_summary = _add_label(command, "自动交战", Color("#e4d1ae"), 15)
	if btl.get("has_gate", false) or not btl.get("escort", {}).is_empty() or int(btl.get("reinforcements_left", 0)) > 0:
		_objective_label = _add_label(command, "", Color("#f0a060"))
	if btl.orders_enabled:
		_add_button(command, "坚守", func(): _do("issue_order", {"order": "E"}), true)
		var orders := HBoxContainer.new()
		command.add_child(orders)
		_q_label = _add_label(orders, "集火", GOLD)
		_e_label = _add_label(orders, "坚守", Color("#80d0a0"))
		_q_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_e_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_defender_panel = VBoxContainer.new()
	command.add_child(_defender_panel)
	_add_label(_defender_panel, str(node.chapter) + "军", Color("#ffba99"), 18)
	for unit in btl.defender:
		_defender_line(unit, btl.orders_enabled)
	_add_label(command, "秦军", Color("#9be4c8"), 16)
	var ranks := HFlowContainer.new()
	command.add_child(ranks)
	for unit in btl.attacker:
		var label := _add_label(ranks, "", Color("#d8e6d8"), 14)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_battle_labels[unit.id] = label
	if btl.orders_enabled and _snap.economy.unlocks.has("G2"):
		_add_button(command, "停用自动军令" if _snap.auto_orders_enabled else "启用自动军令",
			func(): _do("toggle_auto_orders"))
	_add_button(command, "撤退", func(): _confirm("撤退", "撤退保留已付军资并结算整备损耗。", func(): _do("retreat")))
	_add_session_controls(true, _snap.map.first_wins.has("Q01"))
	_on_battle_tick(btl.attacker, btl.defender)

func _defender_line(unit: Dictionary, orders: bool) -> void:
	var row := HBoxContainer.new()
	var label := _add_label(row, "", Color("#e5aa96"), 13)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_battle_labels[unit.id] = label
	if orders:
		var id: String = unit.id
		_battle_focus_buttons[id] = _add_button(row, "集火", func():
			_target_id = id
			_do("issue_order", {"order": "Q", "target_id": id}))
	_defender_panel.add_child(row)

## ── Result ───────────────────────────────────────────────────────────────────

func _show_result() -> void:
	var res: Dictionary = _snap.get("battle_result", {})
	var status: String = res.get("status", "?")
	var id: String = res.get("node_id", "")
	if status == "won" and id == "W603":
		_show_world_end()
	var node: Dictionary = _get_data_dict("nodes").get(id, {})
	_show_field("battle", 0.0, true)
	_configure_field_battle(node, status != "won" and node.get("has_gate", false))
	_battle_view.paused = true
	_terrain.show_victory(status == "won", _pan)
	if status == "won":
		_show_winning_companies(res)
	var headline := {"won": "攻取成功", "lost": "交战失利", "retreated": "已撤军"}.get(status, "战果") as String
	var briefing := _desk(_lesson_context(id), headline + " · " + str(node.get("name", "")))
	var rewards: Dictionary = res.get("rewards", {})
	if status == "won":
		_add_label(briefing, "已纳入秦地", Color("#a9c6a1"), 14)
	if not rewards.is_empty():
		var spoils := HFlowContainer.new()
		spoils.add_theme_constant_override("h_separation", 8)
		spoils.add_theme_constant_override("v_separation", 6)
		briefing.add_child(spoils)
		for resource in rewards:
			var yield_plate := PanelContainer.new()
			yield_plate.add_theme_stylebox_override("panel", _button_style(Color("#383724"), Color("#9c825e")))
			var amount := _add_label(yield_plate, "+%d %s" % [int(rewards[resource]), _resource_name(resource)], GOLD, 17)
			amount.autowrap_mode = TextServer.AUTOWRAP_OFF
			spoils.add_child(yield_plate)
	var lesson: Dictionary = CampaignLessons.LESSONS.get(id, {})
	if status == "won":
		if not lesson.is_empty():
			_add_label(briefing, lesson.result, Color("#d8edcd"), 15)
		elif node.has("region_income"):
			_add_label(briefing, "接入该地后，这里的物资会持续运回营地。", Color("#d8edcd"), 15)
	if res.get("han_protected", false):
		_add_label(briefing, "韩章保护已返还出征费和全部参战整备", Color("#aed8eb"))
	if res.get("protection_exhausted", false):
		_add_label(briefing, "韩章保护已用尽。回营后可整训或征集军资。", Color("#edb591"))
	if status != "won":
		_add_label(briefing, str(res.get("reason", "撤回营地")) + "。检查损耗最大的一列和前排配置。", Color("#edb591"))
	var can_integrate: bool = status == "won" and node.has("region_income") and core.map.can_integrate(id)
	if status == "won" and id == "Q12":
		_add_button(briefing, "展开远征地图", _result_to_map.bind(""), true)
	elif can_integrate:
		var name: String = "韩地" if id == "Q02" else str(node.name)
		_add_button(briefing, "接入" + name, _result_to_map.bind(id), true)
	var return_label := "回营开设军需坊" if status == "won" and id == "Q01" else "回营整备"
	_add_button(briefing, return_label, func(): _do("acknowledge_result"), not can_integrate and id != "Q12")
	_add_label(briefing, "本场损耗", Color("#dfc58f"), 16)
	for loss in res.get("losses", []):
		var unit := core.army.get_unit(loss.unit_id)
		if not unit.is_empty():
			_add_label(briefing, "%s · 耐久损失%d%% · 整备%d" % [
				_unit_name(unit.type), roundi(float(loss.loss_ratio) * 100), int(unit.readiness)])
	if status == "won" and id == "Q12" and not _snap.unification_seen:
		call_deferred("_show_unification")

func _result_to_map(node_id: String) -> void:
	_world_plot = node_id
	_world_panel = ""
	_show_mainland = node_id.begins_with("Q")
	_do("acknowledge_result", {"destination": "world"})

func _show_winning_companies(result: Dictionary) -> void:
	var survivors: Array = []
	var slots := {}
	for slot in _snap.army.formation:
		slots[_snap.army.formation[slot]] = slot
	for loss in result.get("losses", []):
		if float(loss.loss_ratio) >= 1.0:
			continue
		var unit := core.army.get_unit(loss.unit_id)
		if not unit.is_empty():
			survivors.append({"id": unit.id, "type": unit.type, "slot": slots.get(unit.id, "FC"),
				"side": "attacker", "hp": 1, "max_hp": 1})
	_battle_view.sync({"battle_id": "victory:" + str(result.get("battle_id", "")), "attacker": survivors})

func _show_world_end() -> void:
	_add_label(_center, "帝国终章", Color("#f4d596"), 31)
	_add_label(_center, "天下版图 · 六国与六个世界战区", Color("#d7f0dc"), 18)
	_route_map(222)
	var connected := 0
	for id in ["W103","W203","W303","W403","W503","W603"]:
		if core.map.connected(id):
			connected += 1
	_add_label(_center, "主线胜利 %d/30　世界核心已接入 %d/6" % [
		_snap.map.first_wins.size(), connected], Color("#ecd6a4"), 17)
	_add_label(_center, "模拟用时 %d 分钟　短事件 %d/12" % [
		int(float(_snap.clock.tick) / 600.0), _snap.completed_events.size()], Color("#c9ddcc"), 15)

func _route_map(height: float) -> void:
	var atlas := ConquestRouteMap.new()
	atlas.first_wins = _snap.map.first_wins
	atlas.custom_minimum_size.y = height
	_center.add_child(atlas)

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
	if _web_check:
		_last_action = {"action": cmd, "ok": result.get("ok", false), "reason": result.get("reason", "")}
	if result.get("ok", false) and cmd in ["start_new_game", "load"]:
		_score.unlock()
	if not result.get("ok", false):
		_notify("⚠ " + result.get("reason", "操作失败"))
	elif result.get("ok", false) and cmd == "save":
		_notify("✓ 已保存")

func _publish_web_check() -> void:
	var controls: Dictionary = {}
	_visible_controls(self, controls)
	var frame := {"phase": core.phase, "food": core.economy.available("food"), "tick": core.clock.tick,
		"paused": core.clock.paused, "viewport": [get_viewport_rect().size.x, get_viewport_rect().size.y],
		"controls": controls, "action": _last_action, "formation": core.army.formation,
		"units": core.army.units.size(), "node": core.current_node, "wins": core.map.first_wins.keys()}
	JavaScriptBridge.eval("window.qinConquestCheck=" + JSON.stringify(frame), true)

func _visible_controls(root: Node, result: Dictionary) -> void:
	for child in root.get_children():
		if child is Button and child.is_visible_in_tree() and not child.disabled:
			var center: Vector2 = child.get_global_rect().get_center()
			result[child.text] = [center.x, center.y]
		if child is Control or child is Window:
			_visible_controls(child, result)

func _headline(parent: Node, text: String, size: int, tone: Color = PAPER) -> Label:
	var title := _add_label(parent, text, tone, size)
	title.add_theme_font_override("font", _heading_font)
	return title

func _add_label(parent: Node, text: String,
                color: Color = Color.WHITE, size: int = 14) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func _add_label_to(parent: Node, text: String,
                   color: Color = Color.WHITE, size: int = 14) -> Label:
	return _add_label(parent, text, color, size)

func _add_button(parent: Node, text: String, action: Callable,
                 primary: bool = false, size: int = 14) -> Button:
	var b := Button.new()
	# The browser may cancel the release event after focusing a freshly rebuilt button.
	if OS.has_feature("web"):
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.text = text
	if parent is VBoxContainer:
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	if size != 14:
		b.add_theme_font_size_override("font_size", size)
	if primary:
		b.add_theme_stylebox_override("normal", _button_style(Color("#dfbd7d"), Color("#f0d49b")))
		b.add_theme_stylebox_override("hover", _button_style(Color("#f3d8a1"), Color("#fff0c6")))
		b.add_theme_color_override("font_color", Color("#342b20"))
		b.add_theme_color_override("font_hover_color", Color("#342b20"))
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
