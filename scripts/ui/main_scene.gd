extends Control
## 《大秦：2076》2.5D 咸阳宫暗黑立体桌面与拟物手牌表现层（v3.2 · 国师秘技炸场与始皇密匣版）
## 严格遵循逻辑与表现分离：仅调用 GameCore 公开方法并订阅信号，不反向篡改核心状态。

var core := GameCore.new()
var _game_data: Dictionary = {}
var _lines_data: Dictionary = {}
var _tactical_mode: bool = true

# 调色板（玄黑 / 暗青铜 / 火把鎏金 / 赛博青 / 警报猩红）
const GOLD := Color("#f2c272")
const CYAN := Color("#4df3ff")
const SAGE := Color("#8ee3a1")
const VIOLET := Color("#d4a8ff")
const CRIMSON := Color("#ff4242")
const MUTED := Color("#a8b8ba")

# 精准对齐 bg_xianyang_desk.jpg 的归一化舞台坐标（随视差与分辨率自动锁死）
const UV_CAULDRON := Vector2(0.102, 0.455)
const UV_TORCH_L := Vector2(0.118, 0.165)
const UV_TORCH_R := Vector2(0.878, 0.165)
const UV_EMPEROR := Vector2(0.500, 0.275)
const UV_CRT := Vector2(0.850, 0.440)
const UV_XIANYANG := Vector2(0.655, 0.618)
const UV_ADVISORS: Array[Vector2] = [Vector2(0.305, 0.345), Vector2(0.695, 0.345)]
const UV_REGIONS := {
	"steppe": Vector2(0.618, 0.566),
	"west": Vector2(0.576, 0.598),
	"south_asia": Vector2(0.694, 0.678),
	"west_asia": Vector2(0.514, 0.646),
	"europe": Vector2(0.506, 0.575),
	"americas": Vector2(0.342, 0.656),
	"paradox_core": Vector2(0.585, 0.525),
}
const UV_HIDDEN := {
	"penglai": Vector2(0.726, 0.612),
	"dazexiang": Vector2(0.662, 0.640),
	"antarctica": Vector2(0.500, 0.778),
}
const HIDDEN_HINTS := {
	"penglai": "✦ 东海异常乱码 · 蓬莱仙岛(1行动)",
	"dazexiang": "✦ 大泽乡暗红火星 · 需名臣安抚(1行动)",
	"antarctica": "✦ 南极金属反光 · 时间舱(1刷新)",
}
const ACT_TITLES := {
	1: ["第一幕 · 始皇初望", "咸阳终端初启，六洲烽火未熄"],
	2: ["第二幕 · 铁骑西征", "跨时空军工入列，民心与霸业拉扯"],
	3: ["第三幕 · 寰宇决战", "始皇耐心告急，终局近在眼前"],
	4: ["终幕 · 2076 焚书协议", "历史修正率 100% — 未来终端已接管咸阳沙盘"],
}

# 贴图缓存
var _tex_bg: Texture2D
var _tex_card: Texture2D
var _tex_panel: Texture2D
var _tex_end_win: Texture2D
var _tex_end_tyrant: Texture2D
var _tex_end_lose: Texture2D
var _category_icons: Dictionary = {}
var _landmarks: Dictionary = {}

# 舞台与动画状态
var _stage: Control
var _bg_rect: TextureRect
var _stage_fx: Control
var _flash_rect: ColorRect
var _vignette_mat := ShaderMaterial.new()
var _holo_rects: Array[TextureRect] = []
var _holo_names: Array[Label] = []
var _bubbles: Array[PanelContainer] = []
var _bubble_labels: Array[Label] = []
var _bubble_timers: Array[float] = [0.0, 0.0]

var _anim_time: float = 0.0
var _parallax_cur := Vector2.ZERO
var _zoom_cur: float = 1.0
var _focus_offset_cur := Vector2.ZERO
var _shake_strength: float = 0.0
var _projectiles: Array[Dictionary] = []
var _pulses: Array[Dictionary] = []
var _embers: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _hp_ghost: Dictionary = {}
var _hitstop_timer: float = 0.0
var _emperor_glare_timer: float = 0.0
var _crt_glitch_timer: float = 0.0
var _hovered_prop: String = ""

# 拖拽甩牌状态（兼容点击与快捷键）
var _drag_slot: int = -1
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_active: bool = false


# 音频系统
var _audio_muted: bool = false
var _bgm_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _hover_player: AudioStreamPlayer
var _uprising_player: AudioStreamPlayer
var _bgm_ambient_stream: AudioStream
var _bgm_act3_stream: AudioStream
var _sfx_bank: Dictionary = {}

# 游戏交互状态
var _latest: Dictionary = {}
var _prev_morale: int = 60
var _prev_patience: int = 12
var _prev_act: int = 0
var _last_cards_sig: String = ""
var _hidden_triggered_count: int = 0
var _used_nuke: bool = false
var _selected: String = ""
var _hovered_region: String = ""
var _hovered_hidden: String = ""
var _pending_cheat_slot: int = -1
var _pending_replace_card_slot: int = -1

# UI 节点
var _hand_layer: Control
var _card_nodes: Array[Control] = []
var _card_base_pos: Array[Vector2] = []
var _card_base_rot: Array[float] = [-3.0, 0.0, 3.0]
var _popover: PanelContainer
var _pop_img: TextureRect
var _pop_art_holder: Control
var _pop_badge: Label
var _pop_title: Label
var _pop_sub: Label
var _pop_bar: ProgressBar
var _pop_desc: Label
var _pop_attack: Button
var _crt_status: Label
var _turn_hint := ""
var _btn_end_turn: Button
var _end_turn_guide: Panel
var _midgame_foreshadow_done: bool = false
var _midgame_foreshadow_timer: float = 0.0
var _lbl_act: Label
var _lbl_morale: Label
var _bar_morale: ProgressBar
var _lbl_conquest: Label
var _lbl_patience: Label
var _buffs_box: HBoxContainer
var _threat_label: Label
var _opening_preview: Label
var _lbl_ticker: Label
var _btn_refresh: Button
var _btn_fleet: Button
var _btn_mute: Button
var _btn_cancel_aim: Button
var _btn_pact: Button
var _secret_box: HBoxContainer
var _pact_panel: PanelContainer
var _pact_btn_a: Button
var _pact_btn_b: Button
var _hidden_box: HBoxContainer
var _act_banner: PanelContainer
var _act_banner_title: Label
var _act_banner_sub: Label
var _guide_bar: PanelContainer
var _guide_lbl: Label
var _guide_step: int = 0
var _story_curtain: Control
var _story_img: TextureRect
var _story_video: VideoStreamPlayer
var _story_kicker: Label
var _story_title: Label
var _story_body: Label
var _story_choice_box: HBoxContainer
var _story_pips: Array[Button] = []
var _story_echo: Label
var _story_bgm_db: float
var _story_idx: int = 0
var _story_tween: Tween
var _edict_tween: Tween
var _edict_panel: PanelContainer
var _edict_header: Label
var _edict_gag_badge: Label
var _edict_body: Label
var _edict_trivia: Label
var _guide_region := ""
var _banner_tween: Tween
var _cutin_tween: Tween
var _cutin_bar: PanelContainer
var _cutin_pic_l: TextureRect
var _cutin_pic_r: TextureRect
var _cutin_title: Label
var _cutin_sub: Label
var _meta_save: Dictionary = {"summoned": [], "endings": [], "wins": 0, "runs": 0, "best_grade": "", "tutorial_done": false, "cipher_0221": false, "legacy_edict": {}}
var _crt_modal: PanelContainer
var _crt_input: LineEdit
var _crt_msg: Label
var _forge_panel: PanelContainer
var _forge_name_edit: LineEdit
var _forge_choice: String = "legacy_strike"
var _forge_opt_btns: Dictionary = {}
var _btn_forge_legacy: Button
var _legacy_forged_this_loss: bool = false
var _title_curtain: Control
var _rules_panel: PanelContainer
var _log_panel: PanelContainer
var _log_text: Label
var _codex_panel: PanelContainer
var _codex_grid: GridContainer
var _codex_scroll: ScrollContainer
var _codex_tab_adv: Button
var _codex_tab_cheat: Button
var _codex_tab_lands: Button
var _codex_tab_graph: Button
var _codex_graph_wrap: VBoxContainer
var _codex_syn_filter: String = "all"
var _codex_syn_filter_btns: Dictionary = {}
var _codex_syn_view: String = "cards"
var _codex_syn_view_btn: Button
var _codex_syn_filter_bar: HBoxContainer
var _codex_syn_scroll: ScrollContainer
var _codex_syn_grid: GridContainer
var _codex_star_wrap: VBoxContainer
var _codex_star_canvas: Control
var _codex_star_title: Label
var _codex_star_desc: Label
var _codex_star_cheat_box: VBoxContainer
var _codex_star_cheat_pic: TextureRect
var _codex_star_cheat_lbl: Label
var _star_hover_id: String = ""
var _star_pin_id: String = ""
var _star_node_pos: Dictionary = {}
var _graph_tex_cache: Dictionary = {}
var _codex_mode: String = "advisors"
var _modal_shade: ColorRect
var _modal_layer := CanvasLayer.new()
var _event_panel: PanelContainer
var _event_img: TextureRect
var _event_title: Label
var _event_desc: Label
var _event_btn_a: Button
var _event_btn_b: Button
var _ending_panel: PanelContainer
var _ending_cg: TextureRect
var _ending_grade: Label
var _ending_title: Label
var _ending_desc: Label
var _ending_stats: Label
var _ending_ach: Label
var _hidden_panel: PanelContainer
var _hidden_img: TextureRect
var _hidden_title: Label
var _hidden_desc: Label
var _hidden_reward: Label
var _replace_panel: PanelContainer
var _replace_title: Label
var _replace_btn_0: Button
var _replace_btn_1: Button
var _debate_panel: PanelContainer
var _debate_pic_a: TextureRect
var _debate_pic_b: TextureRect
var _debate_name_a: Label
var _debate_name_b: Label
var _debate_quote_a: Label
var _debate_quote_b: Label
var _debate_btn_a: Button
var _debate_btn_b: Button


func _ready() -> void:
	theme = _build_theme()
	_game_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_data.json"))
	_lines_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/lines.json"))
	_tex_bg = load("res://assets/textures/bg_xianyang_desk.jpg")
	_tex_card = load("res://assets/textures/card_frame_obsidian.jpg")
	_tex_panel = load("res://assets/textures/panel_frame_bronze.jpg")
	_tex_end_win = load("res://assets/textures/ending_victory.jpg")
	_tex_end_tyrant = load("res://assets/textures/ending_tyrant.jpg")
	_tex_end_lose = load("res://assets/textures/ending_defeat.jpg")
	_category_icons = {
		"military": load("res://assets/icons/icon_military.jpg"),
		"livelihood": load("res://assets/icons/icon_livelihood.jpg"),
		"blacktech": load("res://assets/icons/icon_blacktech.jpg"),
	}
	for lid in ["xianyang", "steppe", "west", "south_asia", "west_asia", "europe", "americas", "paradox_core"]:
		var lp := "res://assets/landmarks/%s.jpg" % lid
		if ResourceLoader.exists(lp):
			_landmarks[lid] = load(lp)

	_init_embers()
	_setup_audio()
	_build_stage_and_ui()

	core.state_changed.connect(_on_state_changed)
	core.strike_performed.connect(_on_strike_performed)
	core.event_triggered.connect(_on_event_triggered)
	core.advisor_spoke.connect(_on_advisor_spoke)
	core.hidden_triggered.connect(_on_hidden_triggered)
	core.game_ended.connect(_on_game_ended)
	core.threat_interrupted.connect(_on_threat_interrupted)
	core.synergy_activated.connect(_on_synergy_activated)
	core.decree_completed.connect(_on_decree_completed)
	core.debate_triggered.connect(_on_debate_triggered)
	core.weakness_hit.connect(_on_weakness_hit)
	core.secret_card_gained.connect(_on_secret_card_gained)
	core.pact_made.connect(_on_pact_made)
	core.boss_phase_triggered.connect(_on_boss_phase_triggered)
	core.paradox_awakened.connect(_on_paradox_awakened)

	_load_meta_save()
	get_viewport().size_changed.connect(_layout_dynamic_elements)
	_restart(false)


func _build_theme() -> Theme:
	var th := Theme.new()
	if OS.has_feature("web"):
		# Browsers cannot access the desktop fonts used by SystemFont.
		var web_font := preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
		web_font.fallbacks = [preload("res://assets/fonts/NotoEmoji-Variable.ttf"), preload("res://assets/fonts/NotoSansSymbols2-Regular.ttf")]
		th.default_font = web_font
	else:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "SimHei", "Sans-Serif"])
		th.default_font = sf
	th.default_font_size = 15
	return th


func _init_embers() -> void:
	_embers.clear()
	var sources: Array[Vector2] = [UV_CAULDRON, UV_CAULDRON, UV_TORCH_L, UV_TORCH_R]
	for i in range(28):
		var src: Vector2 = sources[i % sources.size()]
		_embers.append({
			"src": src,
			"life": randf(),
			"speed": randf_range(0.16, 0.34),
			"drift": randf_range(-0.025, 0.025),
			"phase": randf() * TAU,
			"size": randf_range(1.4, 3.0),
		})


func _setup_audio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -6.5
	add_child(_bgm_player)
	if ResourceLoader.exists("res://assets/audio/bgm_ambient.wav"):
		_bgm_ambient_stream = load("res://assets/audio/bgm_ambient.wav")
	if ResourceLoader.exists("res://assets/audio/bgm_act3_drums.wav"):
		_bgm_act3_stream = load("res://assets/audio/bgm_act3_drums.wav")
	_bgm_player.stream = _bgm_ambient_stream
	_bgm_player.finished.connect(func():
		if not _audio_muted and _bgm_player.stream != null:
			_bgm_player.play()
	)
	if _bgm_player.stream != null:
		_bgm_player.play()

	_uprising_player = AudioStreamPlayer.new()
	_uprising_player.volume_db = -30.0
	add_child(_uprising_player)
	if ResourceLoader.exists("res://assets/audio/sfx_uprising_loop.wav"):
		_uprising_player.stream = load("res://assets/audio/sfx_uprising_loop.wav")
		_uprising_player.finished.connect(func():
			if not _audio_muted and _prev_morale < 40 and _uprising_player.stream != null:
				_uprising_player.play()
		)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)

	_hover_player = AudioStreamPlayer.new()
	_hover_player.volume_db = -12.0
	add_child(_hover_player)

	var names := {
		"click": "res://assets/audio/sfx_click.wav",
		"hover": "res://assets/audio/sfx_card_hover.wav",
		"chime": "res://assets/audio/sfx_turn_chime.wav",
		"strike": "res://assets/audio/sfx_strike.wav",
		"conquer": "res://assets/audio/sfx_conquer.wav",
		"summon": "res://assets/audio/sfx_summon.wav",
		"event": "res://assets/audio/sfx_event.wav",
		"victory": "res://assets/audio/sfx_victory.wav",
		"defeat": "res://assets/audio/sfx_defeat.wav",
	}
	for k in names.keys():
		if ResourceLoader.exists(names[k]):
			_sfx_bank[k] = load(names[k])


func _play_sfx(key: String) -> void:
	if _audio_muted or not _sfx_bank.has(key):
		return
	if key == "hover":
		_hover_player.stream = _sfx_bank[key]
		_hover_player.play()
	else:
		_sfx_player.stream = _sfx_bank[key]
		_sfx_player.play()


func _toggle_mute() -> void:
	if _bgm_player == null:
		return
	_audio_muted = not _audio_muted
	_btn_mute.text = "静音" if _audio_muted else "音效"
	if _audio_muted:
		_bgm_player.stop()
		_sfx_player.stop()
		_hover_player.stop()
		if _uprising_player:
			_uprising_player.stop()
	else:
		if _bgm_player.stream != null:
			_bgm_player.play()
		if _uprising_player and _uprising_player.stream != null and _prev_morale < 40:
			_uprising_player.play()


func _plaque_style(pad_x: int = 60, pad_y: int = 46) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = _tex_panel
	st.texture_margin_left = 86
	st.texture_margin_right = 86
	st.texture_margin_top = 64
	st.texture_margin_bottom = 64
	st.content_margin_left = pad_x
	st.content_margin_right = pad_x
	st.content_margin_top = pad_y
	st.content_margin_bottom = pad_y
	return st


func _flat_style(bg: Color, edge: Color, pad: int = 7, rad: int = 5) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = edge
	b.set_border_width_all(1)
	b.set_corner_radius_all(rad)
	for s in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		b.set_content_margin(s, pad)
	return b


func _label(parent: Control, text: String, sz: int, col: Color, shadow: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.modulate = col
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, cb: Callable, accent: Color = GOLD) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _flat_style(Color(0.055, 0.068, 0.08, 0.88), Color(0.36, 0.3, 0.2, 0.85), 7, 5))
	b.add_theme_stylebox_override("hover", _flat_style(Color(0.11, 0.14, 0.16, 0.96), accent, 7, 5))
	b.add_theme_stylebox_override("pressed", _flat_style(Color(0.04, 0.05, 0.06, 0.96), GOLD, 7, 5))
	b.add_theme_stylebox_override("disabled", _flat_style(Color(0.04, 0.05, 0.06, 0.55), Color(0.18, 0.18, 0.19, 0.45), 7, 5))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _screen_flash(col: Color, alpha: float = 0.45, dur: float = 0.42) -> void:
	if _flash_rect == null:
		return
	_flash_rect.color = Color(col.r, col.g, col.b, alpha)
	_flash_rect.visible = true
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_flash_rect, "color:a", 0.0, dur)
	tw.tween_callback(_flash_rect.hide)


func _build_stage_and_ui() -> void:
	# 1. 2.5D 咸阳宫第一人称精绘桌景舞台
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	_bg_rect = TextureRect.new()
	_bg_rect.texture = _tex_bg
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_bg_rect)

	# 2. 两位名臣 2D 羽化全息投影（支持鼠标悬停查看常驻被动技能）
	var holo_shader: Shader = load("res://shaders/hologram_2d.gdshader")
	for i in range(2):
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(186, 186)
		tr.visible = false
		tr.mouse_filter = Control.MOUSE_FILTER_PASS
		tr.mouse_default_cursor_shape = Control.CURSOR_HELP
		var sm := ShaderMaterial.new()
		sm.shader = holo_shader
		tr.material = sm
		_stage.add_child(tr)
		_holo_rects.append(tr)

		var nl := _label(_stage, "", 13, CYAN)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.visible = false
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_holo_names.append(nl)

	# 3. 舞台自定义绘制层（始皇压迫光晕、烛火火星、鼎火脉动、沙盘印记点与血条、弹道、瞄准弧线）
	_stage_fx = Control.new()
	_stage_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_fx.draw.connect(_draw_stage_fx)
	_stage.add_child(_stage_fx)

	# 3b. 右侧复古赛博 CRT 屏幕内荧光读数
	_crt_status = _label(_stage, "", 12, Color("#88faff"))
	_crt_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crt_status.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 4. 电影感暗角 + 低民心猩红脉动滤镜 + 瞬时高光闪屏层
	var vig := ColorRect.new()
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_mat.shader = preload("res://shaders/vignette.gdshader")
	vig.material = _vignette_mat
	add_child(vig)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.visible = false
	add_child(_flash_rect)

	# 5. 名臣全息对白气泡
	for i in range(2):
		var bub := PanelContainer.new()
		bub.visible = false
		bub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bub.add_theme_stylebox_override("panel", _flat_style(Color(0.025, 0.065, 0.085, 0.92), CYAN, 9, 8))
		add_child(bub)
		var bl := _label(bub, "", 13, Color("#e0fdff"))
		bl.custom_minimum_size.x = 200
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bubbles.append(bub)
		_bubble_labels.append(bl)

	# 6. 地图就地实景建筑战区勘察牌（青铜雕花贴图 + 16:9 实景建筑大图）
	_popover = PanelContainer.new()
	_popover.visible = false
	_popover.add_theme_stylebox_override("panel", _plaque_style(36, 30))
	add_child(_popover)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	_popover.add_child(pv)
	var p_hdr := HBoxContainer.new()
	pv.add_child(p_hdr)
	_pop_title = _label(p_hdr, "", 16, GOLD)
	_pop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var p_close := _button(p_hdr, "✕", func(): _play_sfx("click"); _selected = ""; _popover.hide(), MUTED)
	p_close.custom_minimum_size = Vector2(28, 26)
	var img_wrap := PanelContainer.new()
	img_wrap.add_theme_stylebox_override("panel", _flat_style(Color(0.02, 0.03, 0.04, 0.95), Color(0.55, 0.43, 0.24, 0.8), 2, 4))
	pv.add_child(img_wrap)
	_pop_art_holder = Control.new()
	_pop_art_holder.custom_minimum_size = Vector2(316, 178)
	img_wrap.add_child(_pop_art_holder)
	_pop_img = TextureRect.new()
	_pop_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pop_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pop_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pop_art_holder.add_child(_pop_img)
	var badge_bg := PanelContainer.new()
	badge_bg.position = Vector2(8, 8)
	badge_bg.add_theme_stylebox_override("panel", _flat_style(Color(0.03, 0.04, 0.055, 0.86), GOLD, 5, 4))
	_pop_art_holder.add_child(badge_bg)
	_pop_badge = _label(badge_bg, "", 11, GOLD)
	_pop_sub = _label(pv, "", 12, CYAN)
	_pop_bar = ProgressBar.new()
	_pop_bar.custom_minimum_size = Vector2(316, 7)
	_pop_bar.show_percentage = false
	_pop_bar.add_theme_stylebox_override("background", _flat_style(Color(0.07, 0.09, 0.11, 0.92), Color.TRANSPARENT, 0, 3))
	_pop_bar.add_theme_stylebox_override("fill", _flat_style(CYAN, Color.TRANSPARENT, 0, 3))
	pv.add_child(_pop_bar)
	_pop_desc = _label(pv, "", 12, Color("#d4e1e2"))
	_pop_desc.custom_minimum_size.x = 316
	_pop_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pop_attack = _button(pv, "⚔ 常规进攻", func(): _play_sfx("click"); _result(core.conventional_attack(_selected)), GOLD)

	# 7. 底部中央扇形实体手牌层 + 悬停在手牌上方的 0 费金色国师秘技栏
	_hand_layer = Control.new()
	_hand_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hand_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand_layer)

	_secret_box = HBoxContainer.new()
	_secret_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_secret_box.offset_left = -260; _secret_box.offset_top = -272; _secret_box.offset_right = 212; _secret_box.offset_bottom = -230
	_secret_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_secret_box.add_theme_constant_override("separation", 10)
	add_child(_secret_box)

	# 8. 右下角 CRT 终端指令按键组
	var crt_cmds := VBoxContainer.new()
	crt_cmds.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	crt_cmds.offset_left = -224; crt_cmds.offset_top = -212; crt_cmds.offset_right = -18; crt_cmds.offset_bottom = -16
	crt_cmds.add_theme_constant_override("separation", 7)
	add_child(crt_cmds)

	_btn_cancel_aim = _button(crt_cmds, "✕ 取消瞄准 (Esc)", func(): _play_sfx("click"); _cancel_aim(), CRIMSON)
	_btn_cancel_aim.visible = false
	_btn_refresh = _button(crt_cmds, "", func(): _play_sfx("click"); _cancel_aim(); _result(core.refresh_terminal()), CYAN)
	_btn_fleet = _button(crt_cmds, "", func(): _play_sfx("click"); _cancel_aim(); _result(core.build_fleet()), GOLD)
	_btn_pact = _button(crt_cmds, "🔥 始皇密匣（限1次）", _open_pact_modal, CRIMSON)
	_btn_pact.add_theme_color_override("font_color", GOLD)
	_btn_end_turn = _button(crt_cmds, "结束本回合  ⏭", func(): _play_sfx("chime"); _cancel_aim(); _result(core.end_turn()), GOLD)
	_btn_end_turn.custom_minimum_size.y = 38
	_btn_end_turn.add_theme_color_override("font_color", GOLD)
	_end_turn_guide = Panel.new()
	_end_turn_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var guide_border := _flat_style(Color.TRANSPARENT, GOLD, 7, 0)
	guide_border.set_border_width_all(2)
	_end_turn_guide.add_theme_stylebox_override("panel", guide_border)
	_btn_end_turn.add_child(_end_turn_guide)
	_end_turn_guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_turn_guide.hide()

	# 9. 左上极简青铜状态牌 + 实时 Buff 徽章条 + 右上工具胶囊
	var top_plaque := PanelContainer.new()
	top_plaque.position = Vector2(14, 12)
	top_plaque.add_theme_stylebox_override("panel", _flat_style(Color(0.035, 0.045, 0.055, 0.82), Color(0.55, 0.43, 0.24, 0.65), 9, 7))
	add_child(top_plaque)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 14)
	top_plaque.add_child(th)
	_label(th, "大秦 · 2076", 16, GOLD)
	_lbl_act = _label(th, "", 13, Color.WHITE)
	_lbl_act.mouse_filter = Control.MOUSE_FILTER_STOP
	_lbl_act.tooltip_text = "按已统一大洲数推进幕次：0~1洲第1幕 · 2~3洲第2幕 · 4~5洲第3幕"
	var mbox := VBoxContainer.new()
	mbox.add_theme_constant_override("separation", 2)
	th.add_child(mbox)
	_lbl_morale = _label(mbox, "", 12, CYAN)
	_bar_morale = ProgressBar.new()
	_bar_morale.custom_minimum_size = Vector2(104, 6)
	_bar_morale.show_percentage = false
	_bar_morale.add_theme_stylebox_override("background", _flat_style(Color(0.08, 0.09, 0.11, 0.9), Color.TRANSPARENT, 0, 3))
	_bar_morale.add_theme_stylebox_override("fill", _flat_style(CYAN, Color.TRANSPARENT, 0, 3))
	mbox.add_child(_bar_morale)
	_lbl_conquest = _label(th, "", 13, GOLD)
	_lbl_patience = _label(th, "", 13, MUTED)

	var status_rows := VBoxContainer.new()
	status_rows.position = Vector2(14, 60)
	status_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_rows.add_theme_constant_override("separation", 4)
	add_child(status_rows)
	_buffs_box = HBoxContainer.new()
	_buffs_box.add_theme_constant_override("separation", 6)
	_buffs_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_rows.add_child(_buffs_box)
	_threat_label = _label(status_rows, "", 13, Color.WHITE, false)
	_threat_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_threat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threat_label.add_theme_color_override("font_color", Color("#ffb5aa"))
	_threat_label.add_theme_stylebox_override("normal", _flat_style(Color("#231419"), CRIMSON, 6, 5))
	_threat_label.hide()

	var util := HBoxContainer.new()
	util.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	util.offset_left = -436; util.offset_top = 12; util.offset_right = -14; util.offset_bottom = 44
	util.alignment = BoxContainer.ALIGNMENT_END
	util.add_theme_constant_override("separation", 6)
	add_child(util)
	_button(util, "图鉴(C)", _toggle_codex, GOLD)
	_button(util, "战录(L)", _toggle_logs, GOLD)
	_button(util, "简则(H)", _toggle_rules, CYAN)
	_btn_mute = _button(util, "音效", _toggle_mute, CYAN)
	_button(util, "⌘ 密令", _open_crt_cipher, CYAN)
	_button(util, "重开", func(): _play_sfx("click"); _restart(true), GOLD)

	# 10. 左下角轻量化战报与隐藏关入口
	var bot_left := VBoxContainer.new()
	bot_left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bot_left.offset_left = 16; bot_left.offset_top = -126; bot_left.offset_right = 330; bot_left.offset_bottom = -16
	bot_left.alignment = BoxContainer.ALIGNMENT_END
	bot_left.add_theme_constant_override("separation", 6)
	add_child(bot_left)
	_hidden_box = HBoxContainer.new()
	_hidden_box.add_theme_constant_override("separation", 6)
	bot_left.add_child(_hidden_box)
	var tick_box := PanelContainer.new()
	tick_box.add_theme_stylebox_override("panel", _flat_style(Color(0.03, 0.04, 0.05, 0.78), Color(0.35, 0.29, 0.2, 0.55), 8, 6))
	bot_left.add_child(tick_box)
	_lbl_ticker = _label(tick_box, "", 12, Color("#dde8e8"))
	_lbl_ticker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_opening_preview = _label(tick_box, "", 13, GOLD)
	_opening_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_opening_preview.hide()

	# 11. 三幕过场电影横幅
	_act_banner = PanelContainer.new()
	_act_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_act_banner.offset_left = -220; _act_banner.offset_top = 66; _act_banner.offset_right = 220; _act_banner.offset_bottom = 136
	_act_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_act_banner.add_theme_stylebox_override("panel", _flat_style(Color(0.03, 0.04, 0.055, 0.9), GOLD, 10, 6))
	_act_banner.visible = false
	add_child(_act_banner)
	var abv := VBoxContainer.new()
	abv.alignment = BoxContainer.ALIGNMENT_CENTER
	abv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_act_banner.add_child(abv)
	_act_banner_title = _label(abv, "", 20, GOLD)
	_act_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_act_banner_sub = _label(abv, "", 12, CYAN)
	_act_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# 11b. 首回合 4 步轻引导浮条（不遮挡操作，完成或点击跳过后自动隐藏）
	_guide_bar = PanelContainer.new()
	_guide_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_guide_bar.offset_left = -360; _guide_bar.offset_top = 144; _guide_bar.offset_right = 360; _guide_bar.offset_bottom = 182
	_guide_bar.add_theme_stylebox_override("panel", _flat_style(Color(0.05, 0.08, 0.10, 0.92), GOLD, 10, 6))
	_guide_bar.visible = false
	add_child(_guide_bar)
	var gh := HBoxContainer.new()
	gh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gh.add_theme_constant_override("separation", 10)
	_guide_bar.add_child(gh)
	_guide_lbl = _label(gh, "", 13, GOLD)
	_guide_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gskip := _button(gh, "跳过", func():
		_guide_bar.visible = false
		_meta_save["tutorial_done"] = true
		_save_meta_save()
	, MUTED)
	gskip.custom_minimum_size = Vector2(48, 24)

	# 12. 统一青铜雕花模态弹窗（事件 / 含CG终局档案 / 名臣替换 / 推演简则 / 战局实录）
	# Hand cards use local z_index for their fan and hover. Keep all dialogs above that canvas.
	_modal_layer.layer = 1
	add_child(_modal_layer)
	if OS.has_feature("web"):
		# CanvasLayer interrupts Control theme inheritance for its overlay roots.
		_modal_layer.child_entered_tree.connect(func(node: Node):
			if node is Control:
				node.theme = theme
		)
	_modal_shade = ColorRect.new()
	_modal_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_shade.color = Color(0.01, 0.015, 0.022, 0.78)
	_modal_shade.hide()
	_modal_layer.add_child(_modal_shade)

	# 11c. 羁绊 / 秘技双名臣立绘切入横幅（Cut-in，不拦截鼠标）
	_cutin_bar = PanelContainer.new()
	_cutin_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cutin_bar.offset_left = -360; _cutin_bar.offset_top = -76; _cutin_bar.offset_right = 360; _cutin_bar.offset_bottom = 76
	_cutin_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_bar.add_theme_stylebox_override("panel", _flat_style(Color(0.03, 0.04, 0.06, 0.94), GOLD, 12, 10))
	_cutin_bar.visible = false
	_modal_layer.add_child(_cutin_bar)
	var cih := HBoxContainer.new()
	cih.alignment = BoxContainer.ALIGNMENT_CENTER
	cih.add_theme_constant_override("separation", 18)
	cih.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_bar.add_child(cih)
	_cutin_pic_l = TextureRect.new()
	_cutin_pic_l.custom_minimum_size = Vector2(108, 108)
	_cutin_pic_l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_pic_l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cutin_pic_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cih.add_child(_cutin_pic_l)
	var civ := VBoxContainer.new()
	civ.alignment = BoxContainer.ALIGNMENT_CENTER
	civ.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	civ.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cih.add_child(civ)
	_cutin_title = _label(civ, "", 24, GOLD)
	_cutin_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cutin_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_sub = _label(civ, "", 13, Color("#e8f6f8"))
	_cutin_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cutin_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cutin_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_pic_r = TextureRect.new()
	_cutin_pic_r.custom_minimum_size = Vector2(108, 108)
	_cutin_pic_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_pic_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cutin_pic_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cih.add_child(_cutin_pic_r)

	_event_panel = _make_modal(Vector2(650, 520))
	var ev_box := VBoxContainer.new()
	ev_box.add_theme_constant_override("separation", 9)
	_event_panel.add_child(ev_box)
	_event_img = TextureRect.new()
	_event_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_event_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_event_img.custom_minimum_size = Vector2(520, 200)
	ev_box.add_child(_event_img)
	_label(ev_box, "突发急报  /  历史 × 科技", 12, CYAN)
	_event_title = _label(ev_box, "", 20, GOLD)
	_event_desc = _label(ev_box, "", 14, Color("#e4e9e9"))
	_event_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_event_btn_a = _button(ev_box, "", func(): _play_sfx("click"); _event_panel.hide(); core.resolve_event("A"), GOLD)
	_event_btn_b = _button(ev_box, "", func(): _play_sfx("click"); _event_panel.hide(); core.resolve_event("B"), CYAN)

	_ending_panel = _make_modal(Vector2(680, 595))
	var end_box := VBoxContainer.new()
	end_box.add_theme_constant_override("separation", 9)
	_ending_panel.add_child(end_box)
	_ending_cg = TextureRect.new()
	_ending_cg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ending_cg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ending_cg.custom_minimum_size = Vector2(540, 210)
	end_box.add_child(_ending_cg)
	var end_top := HBoxContainer.new()
	end_box.add_child(end_top)
	_label(end_top, "大秦终局史官档案", 12, CYAN).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ending_grade = _label(end_top, "", 20, GOLD)
	_ending_title = _label(end_box, "", 22, GOLD)
	_ending_desc = _label(end_box, "", 13, Color("#ebeaea"))
	_ending_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_stats = _label(end_box, "", 12, CYAN)
	_ending_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_ach = _label(end_box, "", 13, GOLD)
	_ending_ach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_ach.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var end_btns := HBoxContainer.new()
	end_btns.add_theme_constant_override("separation", 10)
	end_box.add_child(end_btns)
	_btn_forge_legacy = _button(end_btns, "📜 篆刻先师遗诏(带入下局)", _open_forge_modal, GOLD)
	_btn_forge_legacy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_forge_legacy.hide()
	var btn_re := _button(end_btns, "再启推演", func(): _play_sfx("chime"); _restart(true), GOLD)
	btn_re.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var btn_home := _button(end_btns, "返回主屏", func(): _play_sfx("click"); _show_title_curtain(), CYAN)
	btn_home.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# 12b. 2076 终端机密口令弹窗（牌桌微解谜）
	_crt_modal = _make_modal(Vector2(540, 340))
	var cm_box := VBoxContainer.new()
	cm_box.add_theme_constant_override("separation", 10)
	_crt_modal.add_child(cm_box)
	_label(cm_box, "> TERMINAL_2076 // ROOT_OVERRIDE_CONSOLE", 14, CYAN)
	var cm_sub := _label(cm_box, "输入 4 位历史校准秘钥以骇入底层权限。\n线索散落于【左侧青铜鼎铭文】与【藏经阁 · 九州舆图 · 咸阳宫碑文】。", 13, Color("#d4e4e6"))
	cm_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_crt_input = LineEdit.new()
	_crt_input.placeholder_text = "输入 4 位数字秘钥（如 ____）"
	_crt_input.max_length = 4
	_crt_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crt_input.add_theme_font_size_override("font_size", 24)
	_crt_input.add_theme_color_override("font_color", CYAN)
	_crt_input.add_theme_stylebox_override("normal", _flat_style(Color(0.02, 0.06, 0.08, 0.96), CYAN, 6, 8))
	_crt_input.text_submitted.connect(func(_t): _submit_crt_cipher())
	cm_box.add_child(_crt_input)
	_crt_msg = _label(cm_box, "> 等待输入历史校准秘钥……", 12, MUTED)
	_crt_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_crt_msg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cm_btns := HBoxContainer.new()
	cm_btns.add_theme_constant_override("separation", 10)
	cm_box.add_child(cm_btns)
	var cm_go := _button(cm_btns, "⚡ 执行骇入", _submit_crt_cipher, CYAN)
	cm_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cm_cl := _button(cm_btns, "关闭", func(): _play_sfx("click"); _crt_modal.hide(); _sync_modal_shade(), MUTED)
	cm_cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# 12c. 败局铸造【先师遗诏】弹窗（死亡卡跨局传承）
	_forge_panel = _make_modal(Vector2(600, 440))
	var fg_box := VBoxContainer.new()
	fg_box.add_theme_constant_override("separation", 10)
	_forge_panel.add_child(fg_box)
	_label(fg_box, "📜 败局铸卡  /  篆刻【先师遗诏】", 19, GOLD)
	var fg_desc := _label(fg_box, "虽败犹荣——将本局残存的意志篆刻为一枚 0 费【先师遗诏】，下一局开局自动置入秘技栏！", 13, Color("#e4e6e6"))
	fg_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_forge_name_edit = LineEdit.new()
	_forge_name_edit.placeholder_text = "为这枚遗诏命名（最多12字）"
	_forge_name_edit.max_length = 12
	_forge_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_forge_name_edit.add_theme_font_size_override("font_size", 18)
	_forge_name_edit.add_theme_color_override("font_color", GOLD)
	_forge_name_edit.add_theme_stylebox_override("normal", _flat_style(Color(0.06, 0.05, 0.03, 0.96), GOLD, 6, 6))
	fg_box.add_child(_forge_name_edit)
	_label(fg_box, "择取一项传世遗志：", 13, CYAN)
	var fg_specs := [
		["legacy_strike", "⚔ 破阵遗锋：0费对全体敌方造成 40 伤害，并回复 10 民心", CRIMSON],
		["legacy_morale", "🌿 万民遗泽：0费回复 30 民心，本回合行动 +1、刷新 +1", SAGE],
		["legacy_overclock", "⚡ 逆天改命：0费令下次攻击伤害 ×2、常规进攻 +1、免费重抽手牌", VIOLET],
	]
	for sp in fg_specs:
		var sid: String = sp[0]
		var b_opt := _button(fg_box, sp[1], func(): _select_forge_choice(sid), sp[2])
		_forge_opt_btns[sid] = b_opt
	var fg_btns := HBoxContainer.new()
	fg_btns.add_theme_constant_override("separation", 10)
	fg_box.add_child(fg_btns)
	var fg_ok := _button(fg_btns, "🔥 焚香篆刻 · 传于后世", _confirm_forge_legacy, GOLD)
	fg_ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fg_no := _button(fg_btns, "暂不篆刻", func(): _play_sfx("click"); _forge_panel.hide(); _ending_panel.show(); _sync_modal_shade(), MUTED)
	fg_no.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_hidden_panel = _make_modal(Vector2(650, 505))
	var h_box := VBoxContainer.new()
	h_box.add_theme_constant_override("separation", 9)
	_hidden_panel.add_child(h_box)
	_hidden_img = TextureRect.new()
	_hidden_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hidden_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hidden_img.custom_minimum_size = Vector2(520, 205)
	h_box.add_child(_hidden_img)
	_label(h_box, "✦ 守望秘境 · 隐藏奇观触发", 12, CYAN)
	_hidden_title = _label(h_box, "", 21, GOLD)
	_hidden_desc = _label(h_box, "", 13, Color("#e4eeee"))
	_hidden_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hidden_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hidden_reward = _label(h_box, "", 15, SAGE)
	_button(h_box, "收入囊中，继续推演", func(): _play_sfx("click"); _hidden_panel.hide(); _sync_modal_shade(), GOLD)

	_replace_panel = _make_modal(Vector2(590, 340))
	var rep_box := VBoxContainer.new()
	rep_box.add_theme_constant_override("separation", 10)
	_replace_panel.add_child(rep_box)
	_label(rep_box, "名臣席位已满（上限 2 位）", 12, CYAN)
	_replace_title = _label(rep_box, "", 19, GOLD)
	_label(rep_box, "请选择一位离场名臣：", 13, MUTED)
	_replace_btn_0 = _button(rep_box, "", _confirm_replace.bind(0), GOLD)
	_replace_btn_1 = _button(rep_box, "", _confirm_replace.bind(1), GOLD)
	_button(rep_box, "取消召唤", _cancel_replace, MUTED)

	_debate_panel = _make_modal(Vector2(690, 455))
	var db_box := VBoxContainer.new()
	db_box.add_theme_constant_override("separation", 10)
	_debate_panel.add_child(db_box)
	_label(db_box, "⚡ 朝堂争辩  /  在场名臣当庭争执，请陛下定夺", 12, CYAN)
	var db_cols := HBoxContainer.new()
	db_cols.add_theme_constant_override("separation", 16)
	db_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	db_box.add_child(db_cols)
	for side_idx in range(2):
		var col_p := PanelContainer.new()
		col_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_p.add_theme_stylebox_override("panel", _flat_style(Color(0.04, 0.055, 0.07, 0.9), GOLD if side_idx == 0 else CYAN, 10, 6))
		db_cols.add_child(col_p)
		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 6)
		col_p.add_child(cv)
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(86, 86)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(pic)
		var nm := _label(cv, "", 16, GOLD if side_idx == 0 else CYAN)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var qt := _label(cv, "", 12, Color("#ddeaea"))
		qt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		qt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		qt.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if side_idx == 0:
			_debate_pic_a = pic; _debate_name_a = nm; _debate_quote_a = qt
		else:
			_debate_pic_b = pic; _debate_name_b = nm; _debate_quote_b = qt
	_debate_btn_a = _button(db_box, "", func(): _play_sfx("click"); _debate_panel.hide(); core.resolve_debate("A"), GOLD)
	_debate_btn_b = _button(db_box, "", func(): _play_sfx("click"); _debate_panel.hide(); core.resolve_debate("B"), CYAN)

	_pact_panel = _make_modal(Vector2(650, 400))
	var p_box := VBoxContainer.new()
	p_box.add_theme_constant_override("separation", 10)
	_pact_panel.add_child(p_box)
	_label(p_box, "🔥 始皇密匣  /  打破规则的暗黑献祭（每局限 1 次）", 12, CRIMSON)
	_label(p_box, "「既入咸阳局，便须以代价换天命。」", 19, GOLD)
	var p_desc := _label(p_box, "高台阴影中的秦始皇向你推来一只玄黑密匣。你可以献祭自身根基，强行改写本局铁律：", 13, Color("#e2ecec"))
	p_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pact_btn_a = _button(p_box, "", func(): _play_sfx("event"); _pact_panel.hide(); _sync_modal_shade(); _result(core.make_emperor_pact("sacrifice")), CRIMSON)
	_pact_btn_b = _button(p_box, "B. 盗取天时：本局民心上限永久 -25 → 始皇耐心 +4 回合，并获赠 1 张 0 费金色国师秘技", func(): _play_sfx("event"); _pact_panel.hide(); _sync_modal_shade(); _result(core.make_emperor_pact("steal_time")), GOLD)
	_button(p_box, "合上密匣，暂不交易 (Esc)", func(): _play_sfx("click"); _pact_panel.hide(); _sync_modal_shade(), MUTED)

	_rules_panel = _make_modal(Vector2(650, 400))
	var r_box := VBoxContainer.new()
	r_box.add_theme_constant_override("separation", 9)
	_rules_panel.add_child(r_box)
	_label(r_box, "咸阳推演简则  /  30 秒上手", 12, CYAN)
	_label(r_box, "守万民之心，望千年未来", 20, GOLD)
	var r_txt := _label(r_box,
		"1. 民心既是血条也是货币：军事外挂降维平推但扣民心；民生科技回民心；民心归零立刻大泽乡起义失败。\n" +
		"2. 12 回合平定六洲：每回合拥有 2 次行动（买卡/召名臣/造楼船/探隐藏关）+ 1 次免费常规进攻。\n" +
		"3. 首回合高光福利：第 1 回合首次召唤【名臣】或拍出【无人机蜂群】免民心；点击沙盘发光点即可出兵，双击快攻。\n" +
		"4. 快捷键：1 / 2 / 3 选用手牌 · R 刷新终端 · C 卡牌图鉴 · L 战局实录 · H 规则简则 · Esc 取消瞄准。",
		13, Color("#e2ecec"))
	r_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r_txt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var r_btns := HBoxContainer.new()
	r_btns.add_theme_constant_override("separation", 10)
	r_box.add_child(r_btns)
	var r_ok := _button(r_btns, "明白了，继续推演", _toggle_rules, GOLD)
	r_ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r_tut := _button(r_btns, "重新开局并重播引导", func():
		_meta_save["tutorial_done"] = false
		_save_meta_save()
		_toggle_rules()
		_restart(false)
	, CYAN)
	r_tut.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_log_panel = _make_modal(Vector2(650, 450))
	var l_box := VBoxContainer.new()
	l_box.add_theme_constant_override("separation", 8)
	_log_panel.add_child(l_box)
	_label(l_box, "咸阳机要战录  /  最近 14 条结算记录", 12, CYAN)
	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	l_box.add_child(l_scroll)
	_log_text = _label(l_scroll, "", 13, Color("#ddeaea"), false)
	_log_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(l_box, "关闭战录 (L)", _toggle_logs, GOLD)

	_codex_panel = _make_modal(Vector2(960, 588))
	_codex_panel.add_theme_stylebox_override("panel", _plaque_style(64, 48))
	var c_box := VBoxContainer.new()
	c_box.add_theme_constant_override("separation", 10)
	_codex_panel.add_child(c_box)
	var c_hdr := HBoxContainer.new()
	c_hdr.add_theme_constant_override("separation", 10)
	c_box.add_child(c_hdr)
	_label(c_hdr, "咸阳藏经阁", 22, GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_tab_adv = _button(c_hdr, "👑 名臣(18)", func(): _play_sfx("click"); _codex_mode = "advisors"; _populate_codex(), GOLD)
	_codex_tab_graph = _button(c_hdr, "🕸 羁绊图谱(20)", func(): _play_sfx("click"); _codex_mode = "graph"; _populate_codex(), CYAN)
	_codex_tab_cheat = _button(c_hdr, "⚡ 外挂(12)", func(): _play_sfx("click"); _codex_mode = "cheats"; _populate_codex(), CYAN)
	_codex_tab_lands = _button(c_hdr, "🏛 舆图(7)", func(): _play_sfx("click"); _codex_mode = "landmarks"; _populate_codex(), GOLD)
	_button(c_hdr, "关闭 (C)", _toggle_codex, MUTED)
	_codex_scroll = ScrollContainer.new()
	_codex_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c_box.add_child(_codex_scroll)
	_codex_grid = GridContainer.new()
	_codex_grid.columns = 3
	_codex_grid.add_theme_constant_override("h_separation", 12)
	_codex_grid.add_theme_constant_override("v_separation", 12)
	_codex_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_scroll.add_child(_codex_grid)

	_codex_graph_wrap = VBoxContainer.new()
	_codex_graph_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_graph_wrap.add_theme_constant_override("separation", 8)
	_codex_graph_wrap.hide()
	c_box.add_child(_codex_graph_wrap)

	var top_ctrl := HBoxContainer.new()
	top_ctrl.add_theme_constant_override("separation", 8)
	_codex_graph_wrap.add_child(top_ctrl)
	_codex_syn_filter_bar = HBoxContainer.new()
	_codex_syn_filter_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_syn_filter_bar.add_theme_constant_override("separation", 8)
	top_ctrl.add_child(_codex_syn_filter_bar)
	var f_bar := _codex_syn_filter_bar
	for fspec in [
		["all", "全部 (20)", GOLD],
		["combat", "⚔ 战力", CRIMSON],
		["morale", "🌿 民心", SAGE],
		["tech", "⚡ 刷牌", CYAN],
		["cheat", "⚡ 外挂联动(6)", VIOLET],
		["ready", "★ 可凑", GOLD],
	]:
		var fid: String = fspec[0]
		var fb := _button(f_bar, fspec[1], func(): _play_sfx("click"); _codex_syn_filter = fid; _populate_synergy_atlas(), fspec[2])
		_codex_syn_filter_btns[fid] = fb

	_codex_syn_scroll = ScrollContainer.new()
	_codex_syn_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_syn_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_codex_graph_wrap.add_child(_codex_syn_scroll)
	_codex_syn_grid = GridContainer.new()
	_codex_syn_grid.columns = 2
	_codex_syn_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_syn_grid.add_theme_constant_override("h_separation", 12)
	_codex_syn_grid.add_theme_constant_override("v_separation", 12)
	_codex_syn_scroll.add_child(_codex_syn_grid)

	_codex_syn_view_btn = _button(top_ctrl, "🕸 切换星盘图谱", func():
		_play_sfx("click")
		_codex_syn_view = "star" if _codex_syn_view == "cards" else "cards"
		_populate_synergy_atlas()
	, GOLD)

	_codex_star_wrap = VBoxContainer.new()
	_codex_star_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_star_wrap.add_theme_constant_override("separation", 8)
	_codex_star_wrap.hide()
	_codex_graph_wrap.add_child(_codex_star_wrap)

	_codex_star_canvas = Control.new()
	_codex_star_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_star_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_star_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_codex_star_canvas.draw.connect(_draw_star_graph)
	_codex_star_canvas.gui_input.connect(_on_star_graph_input)
	_codex_star_wrap.add_child(_codex_star_canvas)

	var s_info := PanelContainer.new()
	s_info.custom_minimum_size = Vector2(0, 88)
	s_info.add_theme_stylebox_override("panel", _flat_style(Color(0.04, 0.055, 0.075, 0.95), GOLD, 10, 8))
	_codex_star_wrap.add_child(s_info)
	var sih := HBoxContainer.new()
	sih.add_theme_constant_override("separation", 12)
	s_info.add_child(sih)
	var siv := VBoxContainer.new()
	siv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	siv.add_theme_constant_override("separation", 4)
	sih.add_child(siv)
	_codex_star_title = _label(siv, "", 14, GOLD)
	_codex_star_desc = _label(siv, "", 12, Color("#e4f4f5"))
	_codex_star_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_codex_star_cheat_box = VBoxContainer.new()
	_codex_star_cheat_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_codex_star_cheat_box.add_theme_constant_override("separation", 2)
	_codex_star_cheat_box.hide()
	sih.add_child(_codex_star_cheat_box)
	var c_fr := PanelContainer.new()
	c_fr.add_theme_stylebox_override("panel", _flat_style(Color(0.04, 0.06, 0.09, 1.0), VIOLET, 2, 4))
	_codex_star_cheat_box.add_child(c_fr)
	_codex_star_cheat_pic = TextureRect.new()
	_codex_star_cheat_pic.custom_minimum_size = Vector2(52, 52)
	_codex_star_cheat_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_codex_star_cheat_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	c_fr.add_child(_codex_star_cheat_pic)
	_codex_star_cheat_lbl = _label(_codex_star_cheat_box, "", 11, VIOLET)
	_codex_star_cheat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# 13. 电影感开场主屏幕布
	_title_curtain = Control.new()
	_title_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(_title_curtain)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.015, 0.018, 0.025, 0.72)
	_title_curtain.add_child(shade)
	var tbox := PanelContainer.new()
	tbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	tbox.offset_left = -362; tbox.offset_top = -195; tbox.offset_right = 362; tbox.offset_bottom = 195
	tbox.add_theme_stylebox_override("panel", _plaque_style(64, 48))
	_title_curtain.add_child(tbox)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 12)
	tbox.add_child(tv)
	var k1 := _label(tv, "2026 OSGJ · 望秦社 · 主题「守·望」", 12, CYAN)
	k1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var k2 := _label(tv, "大秦：2076", 40, GOLD)
	k2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var k3 := _label(tv, "公元前 221 年，你携未来推演终端坠落咸阳宫。\n始皇立下 12 回合赌约：平定六洲、守住民心，成则封万世国师，败则斩首。", 13, Color("#d8e4e6"))
	k3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	k3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tbtns := HBoxContainer.new()
	tbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	tbtns.add_theme_constant_override("separation", 14)
	tv.add_child(tbtns)
	var b_start := _button(tbtns, "⚔ 入座推演", _enter_game, GOLD)
	b_start.custom_minimum_size = Vector2(160, 44)
	b_start.add_theme_font_size_override("font_size", 17)
	b_start.add_theme_color_override("font_color", GOLD)
	var b_codex := _button(tbtns, "📖 卡牌图鉴", func(): _play_sfx("click"); _enter_game(false); _toggle_codex(), GOLD)
	b_codex.custom_minimum_size = Vector2(132, 44)
	var b_story := _button(tbtns, "🎬 开场短剧", func(): _play_sfx("click"); _open_story_intro(false), CYAN)
	b_story.custom_minimum_size = Vector2(132, 44)
	var b_rules := _button(tbtns, "📜 推演简则", func(): _play_sfx("click"); _enter_game(false); _toggle_rules(), CYAN)
	b_rules.custom_minimum_size = Vector2(124, 44)

	# 14. 《造梦西游》式 3 格连环画开场故事短剧
	_story_curtain = Control.new()
	_story_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_story_curtain.hide()
	_modal_layer.add_child(_story_curtain)
	var st_bg := ColorRect.new()
	st_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	st_bg.color = Color(0.01, 0.014, 0.02, 0.92)
	_story_curtain.add_child(st_bg)
	var st_panel := PanelContainer.new()
	st_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	st_panel.offset_left = -430; st_panel.offset_top = -290; st_panel.offset_right = 430; st_panel.offset_bottom = 290
	st_panel.add_theme_stylebox_override("panel", _plaque_style(52, 40))
	_story_curtain.add_child(st_panel)
	var st_v := VBoxContainer.new()
	st_v.add_theme_constant_override("separation", 10)
	st_panel.add_child(st_v)
	var st_top := HBoxContainer.new()
	st_top.add_theme_constant_override("separation", 8)
	st_v.add_child(st_top)
	_story_kicker = _label(st_top, "前情提要", 12, CYAN)
	var p_names := ["① 天降终端", "② 民心博弈", "③ 名臣齐聚"]
	for pi in range(p_names.size()):
		var pb := _button(st_top, p_names[pi], func(): _play_sfx("click"); _story_echo.hide(); _story_idx = pi; _render_story_slide(), GOLD)
		_story_pips.append(pb)
	var sp_fill := Control.new()
	sp_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_top.add_child(sp_fill)
	_button(st_top, "跳过短剧 ⏭", _close_story_intro, MUTED)
	var st_frame := PanelContainer.new()
	st_frame.add_theme_stylebox_override("panel", _flat_style(Color(0.02, 0.03, 0.04, 1.0), GOLD, 3, 4))
	st_v.add_child(st_frame)
	var st_media := Control.new()
	st_media.custom_minimum_size = Vector2(740, 330)
	st_media.clip_contents = true
	st_frame.add_child(st_media)
	_story_img = TextureRect.new()
	_story_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_story_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_story_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	st_media.add_child(_story_img)
	_story_video = VideoStreamPlayer.new()
	_story_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_story_video.expand = true
	_story_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story_video.hide()
	_story_video.finished.connect(func():
		_story_video.hide()
	)
	st_media.add_child(_story_video)
	_story_title = _label(st_v, "", 20, GOLD)
	_story_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_body = _label(st_v, "", 14, Color("#e4f0f2"))
	_story_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_story_echo = _label(st_v, "", 12, CYAN)
	_story_echo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_echo.hide()
	_story_choice_box = HBoxContainer.new()
	_story_choice_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_story_choice_box.add_theme_constant_override("separation", 14)
	st_v.add_child(_story_choice_box)

	# 15. 敲秦始皇展开的「始皇帝大诏书」（含擦掉「奉天承运」历史冷知识搞笑演出）
	_edict_panel = _make_modal(Vector2(660, 360))
	var ed_v := VBoxContainer.new()
	ed_v.alignment = BoxContainer.ALIGNMENT_CENTER
	ed_v.add_theme_constant_override("separation", 10)
	_edict_panel.add_child(ed_v)
	var ed_sub := _label(ed_v, "══ 咸 阳 宫 御 旨 ══", 12, Color("#d4b46a"))
	ed_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edict_header = _label(ed_v, "奉天承运，皇帝诏曰——", 28, GOLD)
	_edict_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edict_gag_badge = _label(ed_v, "", 13, CRIMSON)
	_edict_gag_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edict_body = _label(ed_v, "", 16, Color("#f2efe6"))
	_edict_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edict_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_edict_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_edict_trivia = _label(ed_v, "", 12, CYAN)
	_edict_trivia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edict_trivia.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(ed_v, "领旨退下", _close_edict_scroll, GOLD)

	_layout_dynamic_elements()


func _enter_game(play_intro: bool = true) -> void:
	if not _title_curtain.visible:
		return
	if play_intro and not bool(_meta_save.get("story_seen", false)):
		_open_story_intro(true)
		return
	_play_sfx("chime")
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_curtain, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func():
		_title_curtain.visible = false
		_title_curtain.modulate.a = 1.0
		_update_first_turn_guide(_latest)
		_show_act_banner(1)
		_animate_hand_deal()
	)


func _show_title_curtain() -> void:
	_title_curtain.modulate.a = 0.0
	_title_curtain.visible = true
	_restart(false)
	create_tween().tween_property(_title_curtain, "modulate:a", 1.0, 0.35)


func _toggle_rules() -> void:
	_play_sfx("click")
	_log_panel.hide()
	_codex_panel.hide()
	_rules_panel.visible = not _rules_panel.visible
	_sync_modal_shade()


func _toggle_logs() -> void:
	_play_sfx("click")
	_rules_panel.hide()
	_codex_panel.hide()
	_log_panel.visible = not _log_panel.visible
	if _log_panel.visible:
		var arr: Array = _latest.get("logs", [])
		var slice := arr.slice(maxi(0, arr.size() - 14), arr.size())
		_log_text.text = "\n".join(slice) if not slice.is_empty() else "暂无战局记录。"
	_sync_modal_shade()


func _toggle_codex() -> void:
	_play_sfx("click")
	_rules_panel.hide()
	_log_panel.hide()
	_codex_panel.visible = not _codex_panel.visible
	if _codex_panel.visible:
		_populate_codex()
	_sync_modal_shade()


func _populate_codex() -> void:
	_codex_scroll.scroll_vertical = 0
	for ch in _codex_grid.get_children():
		_codex_grid.remove_child(ch)
		ch.queue_free()
	_codex_tab_adv.modulate = GOLD if _codex_mode == "advisors" else MUTED
	_codex_tab_graph.modulate = GOLD if _codex_mode == "graph" else MUTED
	_codex_tab_cheat.modulate = CYAN if _codex_mode == "cheats" else MUTED
	_codex_tab_lands.modulate = GOLD if _codex_mode == "landmarks" else MUTED
	if _codex_mode == "graph":
		_codex_scroll.hide()
		_codex_graph_wrap.show()
		_populate_synergy_atlas()
		return
	_codex_graph_wrap.hide()
	_codex_scroll.show()
	if _codex_mode == "advisors":
		var idx := 1
		for adv in _game_data.get("advisors", []):
			var quote := ""
			var lines_for_adv: Variant = _lines_data.get("advisors", {}).get(adv["id"], {})
			if lines_for_adv is Dictionary:
				for k in lines_for_adv.keys():
					var arr: Variant = lines_for_adv[k]
					if arr is Array and not arr.is_empty():
						quote = "「%s」" % str(arr[0])
						break
			var collected: bool = adv["id"] in _meta_save.get("summoned", [])
			_codex_grid.add_child(_make_codex_card(
				adv["name"], "-%d" % int(adv["cost"]), "★已收录" if collected else "常驻",
				adv["skill"], quote, "- ★ 已收录 -" if collected else "- 玄黑名臣 -", "NO.%02d" % idx,
				GOLD if collected else CYAN, Color("#4a3614") if collected else Color("#24201a"), adv.get("portrait", "")
			))
			idx += 1
	elif _codex_mode == "landmarks":
		_codex_grid.add_child(_make_codex_card(
			"大秦 · 咸阳宫", "秦", "本营",
			"咸阳宫与万里长城：玄黑帝国龙兴之地，当前常规秦军战力 %d。" % int(_latest.get("conventional_power", 20)),
			"石碑残字：前 ??21 年天降终端，右上【⌘ 密令】可启权限", "- 帝国核心 -", "MAP.00",
			GOLD, Color("#3a2c16"), "res://assets/landmarks/xianyang.jpg"
		))
		var midx := 1
		for r in _latest.get("regions", _game_data.get("regions", [])):
			var conq: bool = bool(r.get("conquered", false))
			var kw := "已平定" if conq else ("守军%d" % int(r.get("hp", 0)))
			var badge := "秦" if conq else "%d" % int(r.get("hp", 0))
			var wk := core.get_region_weakness_info(r["id"])
			_codex_grid.add_child(_make_codex_card(
				r["name"], badge, kw,
				"%s。%s" % [str(r.get("landmark_name", r["coverage"])), r["reward"]],
				"🎯 " + str(wk["label"]), "- 九州舆图 -", "MAP.%02d" % midx,
				GOLD if conq else CYAN, Color("#352718") if conq else Color("#122d36"), r.get("landmark", "")
			))
			midx += 1
	else:
		var cidx := 1
		for ch_d in _game_data.get("cheats", []):
			var cat: String = ch_d["category"]
			var footer: String = {"military":"- 现代军事 -", "livelihood":"- 民生科技 -", "blacktech":"- 奇术黑科 -"}[cat]
			var footer_bg: Color = {"military":Color("#11313a"), "livelihood":Color("#1a3423"), "blacktech":Color("#2c1b3e")}[cat]
			var tint: Color = {"military":CYAN, "livelihood":SAGE, "blacktech":VIOLET}[cat]
			var kw := "限1次" if bool(ch_d.get("one_time", false)) else ("打击" if bool(ch_d.get("needs_target", false)) else "生效")
			var dm: int = int(ch_d["morale_delta"])
			var badge := ("%+d" % dm) if dm != 0 else "0"
			_codex_grid.add_child(_make_codex_card(
				ch_d["name"], badge, kw,
				ch_d["desc"], "", footer, "EXT.%02d" % cidx,
				tint, footer_bg, ch_d.get("art", "")
			))
			cidx += 1


func _make_codex_card(title: String, badge_txt: String, keyword: String, desc: String, quote: String, footer_title: String, code_no: String, tint: Color, footer_bg: Color, art_path: String) -> Control:
	# 仿《王者万象棋》竖版收藏卡排版：上方满幅高清插画+左上角徽章+底居中角色名 / 中部深哑光居中技能框 / 底部阵营彩条
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(264, 376)
	var outer_style := StyleBoxFlat.new()
	outer_style.bg_color = Color("#13171a")
	outer_style.border_color = Color(tint, 0.55)
	outer_style.set_border_width_all(2)
	outer_style.set_corner_radius_all(8)
	outer_style.shadow_color = Color(0, 0, 0, 0.5)
	outer_style.shadow_size = 6
	card.add_theme_stylebox_override("panel", outer_style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	card.add_child(vb)

	# 1. 上半部满幅插画区（216px 高）
	var art_box := Control.new()
	art_box.custom_minimum_size = Vector2(0, 216)
	art_box.clip_contents = true
	vb.add_child(art_box)

	if art_path != "" and ResourceLoader.exists(art_path):
		var pic := TextureRect.new()
		pic.texture = load(art_path)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art_box.add_child(pic)

	# 插画底部柔和暗化渐晕，衬托居中角色名
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.075, 0.09, 0.102, 0.0), Color(0.075, 0.09, 0.102, 0.96)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	var fade := TextureRect.new()
	fade.texture = gtex
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	fade.offset_top = -62
	art_box.add_child(fade)

	# 左上角圆形费用/印记徽章
	var b_wrap := PanelContainer.new()
	b_wrap.position = Vector2(10, 10)
	b_wrap.custom_minimum_size = Vector2(40, 40)
	var b_st := StyleBoxFlat.new()
	b_st.bg_color = Color(0.06, 0.08, 0.10, 0.84)
	b_st.border_color = Color(tint, 0.85)
	b_st.set_border_width_all(2)
	b_st.set_corner_radius_all(20)
	b_wrap.add_theme_stylebox_override("panel", b_st)
	art_box.add_child(b_wrap)
	var b_lbl := _label(b_wrap, badge_txt, 13, tint, false)
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# 插画底部正中央大号角色/卡牌名称
	var name_lbl := _label(art_box, title, 21, Color.WHITE, true)
	name_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_lbl.offset_top = -34
	name_lbl.offset_bottom = -6
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_constant_override("outline_size", 4)
	name_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.06, 0.95))

	# 2. 中部深色哑光居中技能介绍区
	var mid := PanelContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mid_st := StyleBoxFlat.new()
	mid_st.bg_color = Color("#13171a")
	mid_st.content_margin_left = 14
	mid_st.content_margin_right = 14
	mid_st.content_margin_top = 10
	mid_st.content_margin_bottom = 8
	mid.add_theme_stylebox_override("panel", mid_st)
	vb.add_child(mid)

	var mv := VBoxContainer.new()
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	mv.add_theme_constant_override("separation", 5)
	mid.add_child(mv)

	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.add_theme_font_size_override("normal_font_size", 13)
	rtl.add_theme_font_size_override("bold_font_size", 13)
	var hex := tint.to_html(false)
	rtl.text = "[center][b][color=#%s]✦ %s：[/color][/b][color=#e6eceb]%s[/color][/center]" % [hex, keyword, desc]
	mv.add_child(rtl)

	if not quote.is_empty():
		var q_lbl := _label(mv, quote, 11, MUTED, false)
		q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# 3. 底部阵营/分类彩色横幅条（左编号 · 中阵营名 · 右水印）
	var foot := PanelContainer.new()
	foot.custom_minimum_size = Vector2(0, 30)
	var f_st := StyleBoxFlat.new()
	f_st.bg_color = footer_bg
	f_st.corner_radius_bottom_left = 6
	f_st.corner_radius_bottom_right = 6
	f_st.content_margin_left = 10
	f_st.content_margin_right = 10
	foot.add_theme_stylebox_override("panel", f_st)
	vb.add_child(foot)

	var fh := HBoxContainer.new()
	foot.add_child(fh)
	var fl := _label(fh, code_no, 10, Color(1, 1, 1, 0.55), false)
	fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fc := _label(fh, footer_title, 13, tint, false)
	fc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fr := _label(fh, "QIN 2076", 10, Color(1, 1, 1, 0.45), false)
	fr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	return card


func _start_banner_animation() -> Tween:
	if _banner_tween:
		_banner_tween.kill()
	_act_banner.add_theme_stylebox_override("panel", _flat_style(Color(0.03, 0.04, 0.055, 0.9), GOLD, 10, 6))
	_act_banner_title.modulate = GOLD
	_banner_tween = _act_banner.create_tween()
	return _banner_tween


func _clear_presentations() -> void:
	if _banner_tween:
		_banner_tween.kill()
	if _cutin_tween:
		_cutin_tween.kill()
	_act_banner.hide()
	_cutin_bar.hide()

func _show_act_banner(act_num: int) -> void:
	if not ACT_TITLES.has(act_num):
		return
	var tw := _start_banner_animation()
	_act_banner_title.text = ACT_TITLES[act_num][0]
	_act_banner_sub.text = ACT_TITLES[act_num][1]
	_act_banner.visible = true
	_act_banner.modulate.a = 0.0
	tw.tween_property(_act_banner, "modulate:a", 1.0, 0.35)
	tw.tween_interval(1.7)
	tw.tween_property(_act_banner, "modulate:a", 0.0, 0.45)
	tw.tween_callback(_act_banner.hide)


func _make_modal(sz: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.offset_left = -sz.x * 0.5; p.offset_top = -sz.y * 0.5
	p.offset_right = sz.x * 0.5; p.offset_bottom = sz.y * 0.5
	p.add_theme_stylebox_override("panel", _plaque_style(64, 48))
	p.visible = false
	_modal_layer.add_child(p)
	return p


func _get_bg_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var scale_f := maxf(vp.x / 1280.0, vp.y / 720.0) * 1.045
	var sz := Vector2(1280.0, 720.0) * scale_f
	var origin := (vp - sz) * 0.5
	return Rect2(origin, sz)


func _uv_to_stage(uv: Vector2) -> Vector2:
	var r := _get_bg_rect()
	return r.position + Vector2(uv.x * r.size.x, uv.y * r.size.y)


func _layout_dynamic_elements() -> void:
	if _bg_rect == null:
		return
	var r := _get_bg_rect()
	_bg_rect.position = r.position
	_bg_rect.size = r.size
	_crt_status.position = _uv_to_stage(Vector2(0.798, 0.375))
	_crt_status.size = Vector2(138, 68)
	_layout_hand_cards()


func _process(delta: float) -> void:
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		_stage_fx.queue_redraw()
		return
	_anim_time += delta
	if _emperor_glare_timer > 0.0:
		_emperor_glare_timer = maxf(0.0, _emperor_glare_timer - delta)
	if _crt_glitch_timer > 0.0:
		_crt_glitch_timer = maxf(0.0, _crt_glitch_timer - delta)
	if _midgame_foreshadow_timer > 0.0:
		_midgame_foreshadow_timer = maxf(0.0, _midgame_foreshadow_timer - delta)
		if _midgame_foreshadow_timer <= 0.0 and not _latest.is_empty():
			_crt_status.modulate = Color.WHITE
			_crt_status.text = "TERMINAL_2076\n剩余行动点 %d\n剩余常规进攻 %d 次" % [int(_latest.get("actions_left", 0)), int(_latest.get("attack_left", 0))]
			_update_turn_hint(_latest)
	if _btn_end_turn != null and not _latest.is_empty():
		var turn_done := int(_latest.get("actions_left", 1)) <= 0 and (int(_latest.attack_left) <= 0 or bool(_latest.education_turn)) and not _modal_shade.visible and not _title_curtain.visible
		_end_turn_guide.visible = _guide_step == 4 and _guide_bar.visible and not _modal_shade.visible and not _title_curtain.visible
		if turn_done:
			var glow := 1.08 + 0.18 * (0.5 + 0.5 * sin(_anim_time * 6.5))
			_btn_end_turn.modulate = Color(glow, glow * 0.96, glow * 0.78, 1.0)
		else:
			_btn_end_turn.modulate = Color.WHITE
	var vp := get_viewport_rect().size
	if vp.x > 0 and vp.y > 0:
		var m := get_viewport().get_mouse_position()
		var norm := Vector2((m.x / vp.x) * 2.0 - 1.0, (m.y / vp.y) * 2.0 - 1.0).clamp(Vector2(-1, -1), Vector2(1, 1))
		_parallax_cur = _parallax_cur.lerp(Vector2(-norm.x * 13.0, -norm.y * 7.0), minf(1.0, delta * 5.0))

		var stage_m := (m - _stage.position) / maxf(0.5, _stage.scale.x)
		var found := ""
		var found_h := ""
		if not _modal_shade.visible and not _title_curtain.visible:
			var hvis_p: Dictionary = _latest.get("hidden_visible", {})
			for hid in UV_HIDDEN.keys():
				if bool(hvis_p.get(hid, false)) and _uv_to_stage(UV_HIDDEN[hid]).distance_to(stage_m) <= 22.0:
					found_h = hid
					break
			if found_h == "":
				if _uv_to_stage(UV_XIANYANG).distance_to(stage_m) <= 24.0:
					found = "xianyang"
				else:
					for r_item in _latest.get("regions", []):
						var rid: String = r_item["id"]
						if UV_REGIONS.has(rid) and _uv_to_stage(UV_REGIONS[rid]).distance_to(stage_m) <= (32.0 if rid == "paradox_core" else 26.0):
							found = rid
							break
		_hovered_region = found
		_hovered_hidden = found_h
		var found_prop := ""
		if found == "" and found_h == "" and not _modal_shade.visible and not _title_curtain.visible and not _drag_active:
			found_prop = _tabletop_prop_at(stage_m)
		_hovered_prop = found_prop

	# 拖拽中的卡牌实时跟随指针并带物理倾斜
	if _drag_active and _drag_slot >= 0 and _drag_slot < _card_nodes.size():
		var dn := _card_nodes[_drag_slot]
		var mpos := get_viewport().get_mouse_position()
		var card_info: Dictionary = _latest.terminal_cards[_drag_slot] if _drag_slot < _latest.get("terminal_cards", []).size() else {}
		var is_targeted: bool = (not card_info.is_empty()) and card_info.kind == "cheat" and bool(card_info.data.get("needs_target", false))
		if is_targeted:
			var anchor := _card_base_pos[_drag_slot] + Vector2(0, -48) if _drag_slot < _card_base_pos.size() else dn.position
			dn.position = dn.position.lerp(anchor, minf(1.0, delta * 18.0))
			dn.rotation_degrees = lerpf(dn.rotation_degrees, 0.0, minf(1.0, delta * 16.0))
			dn.scale = dn.scale.lerp(Vector2(1.1, 1.1), minf(1.0, delta * 16.0))
		else:
			var target_p := mpos - dn.size * 0.5
			var vx := target_p.x - dn.position.x
			dn.position = dn.position.lerp(target_p, minf(1.0, delta * 24.0))
			dn.rotation_degrees = lerpf(dn.rotation_degrees, clampf(vx * 0.25, -18.0, 18.0), minf(1.0, delta * 16.0))
			var ready_drop := mpos.y < vp.y * 0.72
			dn.scale = dn.scale.lerp(Vector2(1.12, 1.12) if ready_drop else Vector2(1.05, 1.05), minf(1.0, delta * 16.0))

	# 选中板块或咸阳时平滑推近镜头聚焦该大陆，取消选中时柔和拉回全景
	var target_zoom := 1.0
	var target_focus := Vector2.ZERO
	if _popover.visible and _selected != "" and not _modal_shade.visible and not _title_curtain.visible:
		var f_uv: Vector2 = UV_XIANYANG if _selected == "xianyang" else UV_REGIONS.get(_selected, Vector2(0.5, 0.5))
		target_zoom = 1.13
		var f_pt := _uv_to_stage(f_uv)
		target_focus = (vp * Vector2(0.36, 0.50)) - f_pt * target_zoom
		target_focus = target_focus.clamp(Vector2(-vp.x * 0.22, -vp.y * 0.16), Vector2(vp.x * 0.12, vp.y * 0.10))
	_zoom_cur = lerpf(_zoom_cur, target_zoom, minf(1.0, delta * 5.2))
	_focus_offset_cur = _focus_offset_cur.lerp(target_focus, minf(1.0, delta * 5.2))
	_stage.scale = Vector2(_zoom_cur, _zoom_cur)

	var shake := Vector2.ZERO
	if _shake_strength > 0.2:
		shake = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_strength
		_shake_strength = maxf(0.0, _shake_strength - delta * 26.0)
	_stage.position = _parallax_cur + _focus_offset_cur + shake

	for em in _embers:
		em["life"] = float(em["life"]) + delta * float(em["speed"])
		if float(em["life"]) >= 1.0:
			em["life"] = 0.0
			em["drift"] = randf_range(-0.028, 0.028)

	for i in range(2):
		var hp := _uv_to_stage(UV_ADVISORS[i])
		var bob := sin(_anim_time * 2.3 + float(i) * 1.7) * 5.0
		_holo_rects[i].position = hp - _holo_rects[i].size * 0.5 + Vector2(0.0, bob)
		_holo_names[i].position = Vector2(hp.x - 60.0, hp.y + 84.0 + bob * 0.4)
		_holo_names[i].size = Vector2(120.0, 22.0)
		if _bubble_timers[i] > 0.0:
			_bubble_timers[i] -= delta
			_bubbles[i].position = (hp + _stage.position + Vector2(-105.0, -135.0)).clamp(Vector2(14, 62), vp - Vector2(230, 180))
			if _bubble_timers[i] <= 0.0:
				_bubbles[i].visible = false

	for idx in range(_projectiles.size() - 1, -1, -1):
		var pr: Dictionary = _projectiles[idx]
		pr["t"] = float(pr["t"]) + delta / 0.24
		if float(pr["t"]) >= 1.0:
			_pulses.append({"pos": pr["end"], "col": pr["col"], "t": 0.0, "max_r": 108.0 if pr["big"] else 54.0})
			_spawn_sparks(pr["end"], pr["col"], 28 if pr["big"] else 14, 240.0 if pr["big"] else 155.0)
			if pr.get("triple", false):
				_pulses.append({"pos": pr["end"], "col": Color.WHITE, "t": -0.10, "max_r": 146.0})
				_spawn_sparks(pr["end"], GOLD, 36, 320.0)
			_projectiles.remove_at(idx)
	for idx in range(_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sparks[idx]
		sp["life"] = float(sp["life"]) + delta / float(sp["dur"])
		if float(sp["life"]) >= 1.0:
			_sparks.remove_at(idx)
		else:
			var vel: Vector2 = sp["vel"]
			vel.y += float(sp.get("grav", 220.0)) * delta
			sp["vel"] = vel
			sp["pos"] = Vector2(sp["pos"]) + vel * delta
	for r_gh in _latest.get("regions", []):
		var gid: String = r_gh["id"]
		var cur_hp := float(r_gh["hp"])
		if not _hp_ghost.has(gid) or float(_hp_ghost[gid]) < cur_hp:
			_hp_ghost[gid] = cur_hp
		else:
			_hp_ghost[gid] = lerpf(float(_hp_ghost[gid]), cur_hp, minf(1.0, delta * 3.4))
	for idx in range(_pulses.size() - 1, -1, -1):
		var pu: Dictionary = _pulses[idx]
		pu["t"] = float(pu["t"]) + delta / 0.54
		if float(pu["t"]) >= 1.0:
			_pulses.remove_at(idx)

	if _popover.visible and (_selected == "xianyang" or UV_REGIONS.has(_selected)):
		var f_uv: Vector2 = UV_XIANYANG if _selected == "xianyang" else UV_REGIONS[_selected]
		var sp := _uv_to_stage(f_uv) * _stage.scale.x + _stage.position
		var max_panel_height := vp.y - 62.0 - 236.0
		var chrome_height := _popover.get_combined_minimum_size().y - _pop_art_holder.custom_minimum_size.y
		var art_height := clampf(max_panel_height - chrome_height, 80.0, 178.0)
		if _pop_art_holder.custom_minimum_size.y != art_height:
			_pop_art_holder.custom_minimum_size.y = art_height
		_popover.reset_size()
		var px := clampf(sp.x + 32.0, 16.0, vp.x - _popover.size.x - 18.0)
		var py := clampf(sp.y - _popover.size.y * 0.5, 62.0, maxf(62.0, vp.y - _popover.size.y - 236.0))
		_popover.position = Vector2(px, py).round()

	_stage_fx.queue_redraw()


func _draw_stage_fx() -> void:
	if _latest.is_empty():
		return
	var morale: int = int(_latest.get("morale", 60))
	var patience: int = int(_latest.get("patience", 12))
	var low := morale < 40

	# 0. 高台秦始皇压迫感呼吸光晕 + 帝王瞳光（低民心/终幕/点击时骤亮）
	var epos := _uv_to_stage(UV_EMPEROR)
	var e_urgent := patience <= 3 or bool(_latest.get("paradox_phase", false))
	var e_col := CRIMSON if e_urgent else Color("#8f6b2e")
	var e_pulse := 0.5 + 0.5 * sin(_anim_time * (4.2 if e_urgent else 1.4))
	if e_urgent or low or _emperor_glare_timer > 0.0 or _hovered_prop == "emperor":
		var eye_col := CRIMSON if (e_urgent or low) else GOLD
		var eye_a := clampf((0.55 + 0.45 * e_pulse) if (e_urgent or low) else (0.95 if _emperor_glare_timer > 0.0 else 0.55), 0.25, 1.0)
		var eye_l := epos + Vector2(-9.5, -16.0)
		var eye_r := epos + Vector2(9.5, -16.0)
		_stage_fx.draw_circle(eye_l, 7.5, Color(eye_col, eye_a * 0.28))
		_stage_fx.draw_circle(eye_r, 7.5, Color(eye_col, eye_a * 0.28))
		_stage_fx.draw_circle(eye_l, 2.6, Color(eye_col, eye_a))
		_stage_fx.draw_circle(eye_r, 2.6, Color(eye_col, eye_a))
	if _crt_glitch_timer > 0.0:
		var crt_p := _uv_to_stage(UV_CRT)
		for gi in range(4):
			var gy := crt_p.y - 32.0 + float(gi) * 18.0 + randf_range(-4.0, 4.0)
			_stage_fx.draw_line(Vector2(crt_p.x - 52.0, gy), Vector2(crt_p.x + 52.0, gy), Color(CYAN, 0.55), 2.0)
	_stage_fx.draw_circle(epos, 78.0 + 14.0 * e_pulse, Color(e_col, 0.12 if e_urgent else 0.045))

	# 1. 左侧青铜鼎动态火光脉动 + 全场烛火飘散火星
	var cpos := _uv_to_stage(UV_CAULDRON)
	var flicker := 0.88 + 0.12 * sin(_anim_time * 7.5) + 0.07 * cos(_anim_time * 13.0)
	var fire_col := CRIMSON if low else Color("#ffae42")
	var fire_r := (36.0 + float(morale) * 0.42) * flicker
	_stage_fx.draw_circle(cpos, fire_r, Color(fire_col, 0.14))
	_stage_fx.draw_circle(cpos, fire_r * 0.55, Color(fire_col, 0.24))

	for em in _embers:
		var life: float = float(em["life"])
		var src: Vector2 = em["src"]
		var uv := src + Vector2(float(em["drift"]) * life + sin(_anim_time * 2.5 + float(em["phase"])) * 0.006, -life * 0.14)
		var alpha := sin(life * PI) * 0.72
		_stage_fx.draw_circle(_uv_to_stage(uv), float(em["size"]) * (1.0 - life * 0.4), Color(fire_col, alpha))

	# 2. 咸阳本土微缩宫殿地标 + 6 大板块微缩文明建筑剪影 + 受损迷你血条
	var cap := _uv_to_stage(UV_XIANYANG)
	var cap_hov := (_hovered_region == "xianyang" or _selected == "xianyang")
	_stage_fx.draw_circle(cap, (16.0 if cap_hov else 12.0) + 2.0 * sin(_anim_time * 3.0), Color(GOLD, 0.26 if cap_hov else 0.18))
	_draw_mini_landmark(cap, "xianyang", GOLD)
	if _latest.get("yongchang_lantern_lit", false):
		var fort := _uv_to_stage(Vector2(0.688, 0.629))
		_stage_fx.draw_circle(fort, 10.0 + 2.0 * sin(_anim_time * 2.5), Color(GOLD, 0.28))
		_stage_fx.draw_circle(fort, 4.0, GOLD)
		_stage_fx.draw_string(theme.default_font, fort + Vector2(9, 4), "永昌堡", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GOLD)
	if cap_hov:
		var ct := "大秦 · 咸阳宫"
		var csz := theme.default_font.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		_stage_fx.draw_string(theme.default_font, cap + Vector2(-csz.x * 0.5 + 1, -18), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0, 0, 0, 0.95))
		_stage_fx.draw_string(theme.default_font, cap + Vector2(-csz.x * 0.5, -19), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)

	var font := theme.default_font
	var active_aim_slot := _pending_cheat_slot
	if _drag_active and _drag_slot >= 0 and _drag_slot < _latest.terminal_cards.size():
		var dragged: Dictionary = _latest.terminal_cards[_drag_slot]
		active_aim_slot = _drag_slot if dragged.kind == "cheat" and dragged.data.needs_target else -1
	for r in _latest.regions:
		var rid: String = r["id"]
		if not UV_REGIONS.has(rid):
			continue
		var p := _uv_to_stage(UV_REGIONS[rid])
		var conquered: bool = bool(r["conquered"])
		var can_hit: bool = active_aim_slot >= 0 or core.can_attack_region(rid)
		var is_hov: bool = (rid == _hovered_region or rid == _selected)
		var is_boss_core: bool = (rid == "paradox_core")
		var col := GOLD if conquered else (CRIMSON if is_boss_core else (CYAN if can_hit else Color("#8f8370")))

		if conquered:
			var orig_uv: Vector2 = UV_REGIONS.get(r["prereq"], UV_XIANYANG)
			_stage_fx.draw_line(_uv_to_stage(orig_uv), p, Color(GOLD, 0.65), 2.0, true)
			_stage_fx.draw_circle(p, 38.0, Color(GOLD, 0.08))
			_stage_fx.draw_circle(p, 22.0, Color(GOLD, 0.15))
			_stage_fx.draw_circle(p, 9.5, Color(0.06, 0.05, 0.04, 0.94))
			_stage_fx.draw_arc(p, 11.0, 0.0, TAU, 24, GOLD, 2.0, true)
			_stage_fx.draw_string(font, p + Vector2(-6, 4), "秦", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GOLD)
		else:
			var pulse := 1.0 + 0.15 * sin(_anim_time * 4.5) if (can_hit or is_hov) else 1.0
			var rad := (13.0 if is_hov else 9.0) * pulse
			_stage_fx.draw_circle(p, rad + 4.0, Color(col, 0.16 if is_hov else 0.08))
			_stage_fx.draw_arc(p, rad, 0.0, TAU, 24, Color(col, 0.85), 2.0 if is_hov else 1.4, true)
			_draw_mini_landmark(p, rid, col)
			var thr: Dictionary = _latest.get("active_threat", {})
			if not thr.is_empty() and not bool(thr.get("interrupted", false)) and thr.get("region_id", "") == rid:
				var tpulse := 18.0 + 4.5 * sin(_anim_time * 7.5)
				_stage_fx.draw_arc(p, tpulse, 0.0, TAU, 28, CRIMSON, 2.4, true)

			# 受损板块自动显示极简迷你血条（一眼掌握战局）
			var hp: int = int(r["hp"])
			var max_hp: int = maxi(1, int(r["max_hp"]))
			var lock_hp: int = int(r.get("boss_lock_hp", 0))
			var has_lock_shield: bool = (lock_hp > 0 and not bool(r.get("phase2_triggered", false)))
			if is_boss_core:
				var glitch_r := 22.0 + 5.0 * sin(_anim_time * 9.0)
				_stage_fx.draw_circle(p, glitch_r, Color(CRIMSON, 0.22))
				_stage_fx.draw_arc(p, glitch_r + 4.0, 0.0, TAU, 32, CYAN, 1.8, true)
			if hp < max_hp or is_hov or has_lock_shield or is_boss_core:
				var bw := 48.0 if is_boss_core else 36.0
				var bx := p.x - bw * 0.5
				var by := p.y + rad + 5.0
				_stage_fx.draw_rect(Rect2(bx, by, bw, 5.0), Color(0.05, 0.07, 0.09, 0.92))
				var gh_hp := float(_hp_ghost.get(rid, float(hp)))
				if gh_hp > float(hp):
					_stage_fx.draw_rect(Rect2(bx, by, bw * clampf(gh_hp / float(max_hp), 0.0, 1.0), 5.0), Color(CRIMSON, 0.85))
				_stage_fx.draw_rect(Rect2(bx, by, bw * (float(hp) / float(max_hp)), 5.0), col)
				if has_lock_shield:
					var lx := bx + bw * (float(lock_hp) / float(max_hp))
					_stage_fx.draw_line(Vector2(lx, by - 2.0), Vector2(lx, by + 6.5), GOLD, 2.0)

			if is_hov or can_hit:
				var tag := "%s %d" % [r["name"], hp]
				var tag_col := GOLD if is_hov else Color("#d9f8ff")
				if is_hov:
					var est_dmg := 0
					if active_aim_slot >= 0 and active_aim_slot < _latest.terminal_cards.size():
						est_dmg = _card_damage(_latest.terminal_cards[active_aim_slot].data, hp)
					elif not _drag_active and not _latest.education_turn and core.can_attack_region(rid) and _latest.attack_left > 0:
						var eff_p := 1.0 if (rid == "south_asia" and bool(_latest.get("penicillin_turn", false))) else float(r.get("efficiency", 1.0))
						est_dmg = floori(eff_p * float(_latest.get("conventional_power", 15)))
					if est_dmg > 0:
						if has_lock_shield and (hp - est_dmg <= lock_hp):
							tag += " → 🛡锁血%d!" % lock_hp
							tag_col = CRIMSON
						elif est_dmg >= hp:
							tag += " → 💀一击攻克!"
							tag_col = GOLD
						else:
							tag += " → 约%d" % (hp - est_dmg)
				var tsize := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
				var tpos := p + Vector2(-tsize.x * 0.5, -rad - 8.0)
				_stage_fx.draw_string(font, tpos + Vector2(1, 1), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0, 0, 0, 0.95))
				_stage_fx.draw_string(font, tpos, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tag_col)

	# 3. 三大隐藏关异常微光点（支持沙盘直接悬停辨识与点击触发「望」）
	var hvis: Dictionary = _latest.get("hidden_visible", {})
	for hid in hvis.keys():
		if bool(hvis[hid]) and UV_HIDDEN.has(hid):
			var hp := _uv_to_stage(UV_HIDDEN[hid])
			var hcol := CRIMSON if hid == "dazexiang" else CYAN
			var is_hh: bool = hid == _hovered_hidden
			var hr := (10.5 if is_hh else 7.0) + 3.0 * sin(_anim_time * 6.0)
			_stage_fx.draw_circle(hp, hr, Color(hcol, 0.48 if is_hh else 0.32))
			_stage_fx.draw_arc(hp, hr + 4.0, 0.0, TAU, 20, GOLD if is_hh else hcol, 2.2 if is_hh else 1.6, true)
			if is_hh:
				var htag: String = HIDDEN_HINTS.get(hid, "✦ 异常微光 · 点击探索")
				var hsz := font.get_string_size(htag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
				var htp := hp + Vector2(-hsz.x * 0.5, -hr - 10.0)
				_stage_fx.draw_string(font, htp + Vector2(1, 1), htag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0, 0, 0, 0.95))
				_stage_fx.draw_string(font, htp, htag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)

	# 4. 飞行打击弹道与扩散冲击波
	for pr in _projectiles:
		var t: float = clampf(float(pr["t"]), 0.0, 1.0)
		var s: Vector2 = pr["start"]
		var e: Vector2 = pr["end"]
		var m: Vector2 = (s + e) * 0.5 + Vector2(0.0, -90.0)
		var cur := (1.0 - t) * (1.0 - t) * s + 2.0 * (1.0 - t) * t * m + t * t * e
		var trail_t := maxf(0.0, t - 0.18)
		var prev := (1.0 - trail_t) * (1.0 - trail_t) * s + 2.0 * (1.0 - trail_t) * trail_t * m + trail_t * trail_t * e
		_stage_fx.draw_line(prev, cur, pr["col"], 3.5, true)
		_stage_fx.draw_circle(cur, 7.0, pr["col"])

	for pu in _pulses:
		var t: float = float(pu["t"])
		if t < 0.0:
			continue
		t = clampf(t, 0.0, 1.0)
		var r_now: float = lerpf(8.0, float(pu["max_r"]), 1.0 - pow(1.0 - t, 2.0))
		var alpha: float = (1.0 - t) * 0.85
		_stage_fx.draw_arc(pu["pos"], r_now, 0.0, TAU, 32, Color(pu["col"], alpha), 3.0 * (1.0 - t) + 1.0, true)

	# 4a3. 新手指引动态金色指向箭头与目标高亮框（直观告诉新玩家“点哪里”）
	if _guide_step in [1, 2, 3] and _guide_bar.visible and not _modal_shade.visible and not _title_curtain.visible:
		var bob_y := sin(_anim_time * 7.5) * 7.0
		var vp_g := get_viewport_rect().size
		var pos: Vector2
		var caption: String
		if _guide_region != "" and (_guide_step == 2 or _pending_cheat_slot >= 0):
			var target := _uv_to_stage(UV_REGIONS[_guide_region])
			var radius := 26.0 + 5.0 * sin(_anim_time * 7.0)
			_stage_fx.draw_arc(target, radius, 0.0, TAU, 32, GOLD, 2.8, true)
			pos = target + Vector2(0, -radius - 12.0 + bob_y)
			caption = "▼ 点击战区使用手牌" if _pending_cheat_slot >= 0 else "▼ 选择战区，或双击进攻"
		else:
			var above_hand := Vector2(vp_g.x * 0.5, vp_g.y - 252.0 + bob_y)
			pos = _stage_fx.get_global_transform().affine_inverse() * above_hand
			caption = "▼ 选择标有「免费」的手牌" if _guide_step == 1 else "▼ 可继续出牌"
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var rect := Rect2(pos + Vector2(-width * 0.5 - 8, -19), Vector2(width + 16, 25))
		_stage_fx.draw_rect(rect, Color(0.10, 0.07, 0.02, 0.94))
		_stage_fx.draw_rect(rect, GOLD, false, 2.0)
		_stage_fx.draw_string(font, pos + Vector2(-width * 0.5, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)

	# 4b. 命中爆散火花粒子
	for sp in _sparks:
		var sl := clampf(float(sp["life"]), 0.0, 1.0)
		var sa := 1.0 - sl
		var sr := lerpf(float(sp.get("rad", 3.6)), 0.8, sl)
		var spos: Vector2 = sp["pos"]
		var svel: Vector2 = sp["vel"]
		_stage_fx.draw_line(spos, spos - svel * 0.025, Color(sp["col"], sa * 0.75), maxf(1.2, sr * 0.8), true)
		_stage_fx.draw_circle(spos, sr, Color(sp["col"], sa))

	# 4c. 活物桌面物件悬停微光提示
	if _hovered_prop != "":
		var p_pos := Vector2.ZERO
		var p_hint := ""
		var p_col := GOLD
		if _hovered_prop == "crt":
			p_pos = _uv_to_stage(UV_CRT)
			p_hint = "⚡ 点击终端：快捷刷新 (%d/3)" % int(_latest.get("refreshes_left", 0))
			p_col = CYAN
		elif _hovered_prop == "cauldron":
			p_pos = _uv_to_stage(UV_CAULDRON)
			p_hint = "🔥 点击青铜鼎：拨旺咸阳炉火"
			p_col = GOLD
		elif _hovered_prop == "emperor":
			p_pos = _uv_to_stage(UV_EMPEROR)
			p_hint = "👑 点击始皇：聆听大秦御旨"
			p_col = CRIMSON if (patience <= 3 or low) else GOLD
		elif _hovered_prop.begins_with("advisor_"):
			var ai := int(_hovered_prop.substr(8))
			if ai < UV_ADVISORS.size() and ai < _latest.get("advisors", []).size():
				p_pos = _uv_to_stage(UV_ADVISORS[ai])
				p_hint = "💬 点击【%s】：聆听建言" % _latest["advisors"][ai]["name"]
				p_col = CYAN
		if p_hint != "":
			var pr_rad := 34.0 + 4.0 * sin(_anim_time * 5.0)
			_stage_fx.draw_arc(p_pos, pr_rad, 0.0, TAU, 28, Color(p_col, 0.45), 1.8, true)
			var hsz2 := font.get_string_size(p_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			var hpos2 := p_pos + Vector2(-hsz2.x * 0.5, -pr_rad - 10.0)
			_stage_fx.draw_string(font, hpos2 + Vector2(1, 1), p_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0, 0, 0, 0.95))
			_stage_fx.draw_string(font, hpos2, p_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, p_col)

	# 5. 瞄准或拖拽指向卡动态战术弧线
	if active_aim_slot >= 0 and active_aim_slot < _card_nodes.size():
		var card_n := _card_nodes[active_aim_slot]
		var start_p := (card_n.position + Vector2(card_n.size.x * 0.5, 10.0) - _stage.position) / maxf(0.5, _stage.scale.x)
		var end_p := (get_viewport().get_mouse_position() - _stage.position) / maxf(0.5, _stage.scale.x)
		var snapped := false
		if _hovered_region != "" and UV_REGIONS.has(_hovered_region):
			end_p = _uv_to_stage(UV_REGIONS[_hovered_region])
			snapped = true
		var mid_p := (start_p + end_p) * 0.5 + Vector2(0.0, -70.0)
		var prev := start_p
		var lcol := GOLD if snapped else CYAN
		for step in range(1, 22):
			var t := float(step) / 21.0
			var q := (1.0 - t) * (1.0 - t) * start_p + 2.0 * (1.0 - t) * t * mid_p + t * t * end_p
			_stage_fx.draw_line(prev, q, Color(lcol, 0.88), 2.5, true)
			prev = q
		_stage_fx.draw_arc(end_p, 16.0 + 3.5 * sin(_anim_time * 8.0), 0.0, TAU, 28, lcol, 2.2, true)


func _draw_mini_landmark(p: Vector2, id: String, col: Color) -> void:
	var dark := Color(0.05, 0.05, 0.06, 0.92)
	match id:
		"xianyang":
			# 重檐咸阳宫殿剪影
			_stage_fx.draw_colored_polygon(PackedVector2Array([p + Vector2(-10, 3), p + Vector2(10, 3), p + Vector2(7, -2), p + Vector2(-7, -2)]), dark)
			_stage_fx.draw_colored_polygon(PackedVector2Array([p + Vector2(-12, -2), p + Vector2(12, -2), p + Vector2(0, -10)]), col)
			_stage_fx.draw_line(p + Vector2(-9, 3), p + Vector2(9, 3), col, 1.5)
		"steppe":
			# 匈奴苍狼王帐穹顶剪影
			_stage_fx.draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 4), p + Vector2(8, 4), p + Vector2(6, -2), p + Vector2(0, -8), p + Vector2(-6, -2)]), col)
			_stage_fx.draw_line(p + Vector2(0, -8), p + Vector2(0, -12), GOLD, 1.4)
		"west":
			# 玉门关城垛烽火台剪影
			_stage_fx.draw_rect(Rect2(p + Vector2(-8, -4), Vector2(16, 8)), col)
			_stage_fx.draw_rect(Rect2(p + Vector2(-8, -8), Vector2(4, 4)), col)
			_stage_fx.draw_rect(Rect2(p + Vector2(-2, -8), Vector2(4, 4)), col)
			_stage_fx.draw_rect(Rect2(p + Vector2(4, -8), Vector2(4, 4)), col)
		"south_asia":
			# 孔雀王朝大佛塔穹顶剪影
			_stage_fx.draw_circle(p + Vector2(0, 1), 6.5, col)
			_stage_fx.draw_rect(Rect2(p + Vector2(-8, 1), Vector2(16, 4)), col)
			_stage_fx.draw_line(p + Vector2(0, -5), p + Vector2(0, -10), GOLD, 1.6)
		"west_asia":
			# 双金字塔剪影
			_stage_fx.draw_colored_polygon(PackedVector2Array([p + Vector2(-10, 4), p + Vector2(2, 4), p + Vector2(-4, -8)]), col)
			_stage_fx.draw_colored_polygon(PackedVector2Array([p + Vector2(-1, 4), p + Vector2(10, 4), p + Vector2(4.5, -5)]), col.darkened(0.2))
		"europe":
			# 罗马斗兽场与石柱拱门剪影
			_stage_fx.draw_rect(Rect2(p + Vector2(-9, -4), Vector2(18, 8)), col)
			_stage_fx.draw_rect(Rect2(p + Vector2(-6, -1), Vector2(3, 5)), dark)
			_stage_fx.draw_rect(Rect2(p + Vector2(-1.5, -1), Vector2(3, 5)), dark)
			_stage_fx.draw_rect(Rect2(p + Vector2(3, -1), Vector2(3, 5)), dark)
		"americas":
			# 玛雅阶梯金字塔剪影
			_stage_fx.draw_rect(Rect2(p + Vector2(-9, 1), Vector2(18, 4)), col)
			_stage_fx.draw_rect(Rect2(p + Vector2(-6.5, -3), Vector2(13, 4)), col)
			_stage_fx.draw_rect(Rect2(p + Vector2(-4, -7), Vector2(8, 4)), col)
		"paradox_core":
			_stage_fx.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -11), p + Vector2(10, 0), p + Vector2(0, 11), p + Vector2(-10, 0)]), col)
			_stage_fx.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(5, 0), p + Vector2(0, 5), p + Vector2(-5, 0)]), CYAN)
		_:
			_stage_fx.draw_circle(p, 5.0, col)


func _input(event: InputEvent) -> void:
	if _drag_slot < 0:
		return
	if event is InputEventMouseMotion:
		if not _drag_active and event.position.distance_to(_drag_start_pos) >= 16.0:
			_drag_active = true
			_popover.hide()
			if _drag_slot < _card_nodes.size():
				_card_nodes[_drag_slot].z_index = 40
			_play_sfx("hover")
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var slot := _drag_slot
		var was_drag := _drag_active
		_drag_slot = -1
		_drag_active = false
		if was_drag:
			_finish_card_drag(slot, event.position)
			get_viewport().set_input_as_handled()


func _finish_card_drag(slot: int, drop_pos: Vector2) -> void:
	if slot < 0 or slot >= _latest.get("terminal_cards", []).size():
		_rebuild_hand_cards(false)
		return
	var card: Dictionary = _latest.terminal_cards[slot]
	var vp := get_viewport_rect().size
	if _modal_shade.visible or _title_curtain.visible or card.bought or _latest.actions_left <= 0:
		_rebuild_hand_cards(false)
		return
	var is_targeted: bool = card.kind == "cheat" and bool(card.data.get("needs_target", false))
	if is_targeted:
		var stage_pos := _stage.get_global_transform().affine_inverse() * drop_pos
		for region in _latest.regions:
			var rid: String = region.id
			if region.conquered or not UV_REGIONS.has(rid):
				continue
			var target := _uv_to_stage(UV_REGIONS[rid])
			if target.distance_to(stage_pos) <= (32.0 if rid == "paradox_core" else 26.0):
				_pending_cheat_slot = -1
				_play_sfx("click")
				_spawn_sparks(target, GOLD, 16, 170.0)
				_result(core.buy_cheat(slot, rid))
				return
		_rebuild_hand_cards(false)
	else:
		if drop_pos.y < vp.y * 0.72:
			_spawn_sparks(_uv_to_stage(UV_XIANYANG), GOLD if card.kind == "advisor" else CYAN, 22, 200.0)
			_use_card(slot)
			if _replace_panel.visible:
				_rebuild_hand_cards(false)
		else:
			_rebuild_hand_cards(false)


func _spawn_sparks(stage_pos: Vector2, col: Color, count: int = 16, speed: float = 180.0, grav: float = 220.0) -> void:
	for i in range(count):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(speed * 0.35, speed * 1.15)
		_sparks.append({
			"pos": stage_pos + Vector2(randf_range(-6, 6), randf_range(-6, 6)),
			"vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(0, -45.0),
			"col": col if randf() > 0.25 else Color.WHITE,
			"life": 0.0,
			"dur": randf_range(0.32, 0.62),
			"rad": randf_range(2.2, 4.4),
			"grav": grav,
		})


func _tabletop_prop_at(stage_pos: Vector2) -> String:
	for ai in range(mini(UV_ADVISORS.size(), _latest.advisors.size())):
		if _uv_to_stage(UV_ADVISORS[ai]).distance_to(stage_pos) <= 64.0:
			return "advisor_%d" % ai
	if _uv_to_stage(UV_CRT).distance_to(stage_pos) <= 68.0:
		return "crt"
	if _uv_to_stage(UV_CAULDRON).distance_to(stage_pos) <= 58.0:
		return "cauldron"
	if _uv_to_stage(UV_EMPEROR).distance_to(stage_pos) <= 62.0:
		return "emperor"
	return ""

func _interact_tabletop_prop(prop: String) -> void:
	if prop == "cauldron":
		_play_sfx("hover")
		var cp := _uv_to_stage(UV_CAULDRON)
		_spawn_sparks(cp + Vector2(0, -16), Color("#ff9c3b"), 28, 190.0, -140.0)
		_pulses.append({"pos": cp, "col": GOLD, "t": 0.0, "max_r": 72.0})
		_screen_flash(Color("#ff9c3b"), 0.14, 0.24)
		_lbl_ticker.text = "🔥 炉火映出鼎内青铜铭文：「统六合之岁，乃终端初代秘钥——【02??】」"
	elif prop == "emperor":
		_emperor_glare_timer = 3.0
		_shake_strength = maxf(_shake_strength, 6.5)
		var ep := _uv_to_stage(UV_EMPEROR)
		var urgent := int(_latest.get("patience", 12)) <= 3 or bool(_latest.get("paradox_phase", false))
		_spawn_sparks(ep, CRIMSON if urgent else GOLD, 22, 170.0, 40.0)
		_open_emperor_edict()
	elif prop == "crt":
		_crt_glitch_timer = 0.45
		var crt_p := _uv_to_stage(UV_CRT)
		_spawn_sparks(crt_p, CYAN, 18, 175.0, 80.0)
		if not _btn_refresh.disabled:
			_play_sfx("click")
			_cancel_aim()
			_result(core.refresh_terminal())
		else:
			_open_crt_cipher()
	elif prop.begins_with("advisor_"):
		var ai := int(prop.substr(8))
		var advs: Array = _latest.get("advisors", [])
		if ai >= 0 and ai < advs.size():
			var adv: Dictionary = advs[ai]
			_play_sfx("chime")
			var ap := _uv_to_stage(UV_ADVISORS[ai])
			_spawn_sparks(ap, CYAN if ai == 0 else GOLD, 16, 150.0, 60.0)
			if ai < _holo_rects.size():
				var hr := _holo_rects[ai]
				hr.pivot_offset = hr.size * 0.5
				var tw := hr.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(hr, "scale", Vector2(1.16, 0.90), 0.08)
				tw.tween_property(hr, "scale", Vector2(0.95, 1.08), 0.10)
				tw.tween_property(hr, "scale", Vector2.ONE, 0.12)
			var bucket := "low_morale" if int(_latest.get("morale", 60)) < 45 else "normal"
			var line := core._get_advisor_line(adv["id"], bucket)
			_on_advisor_spoke(adv["id"], adv["name"], line)


func _unhandled_input(event: InputEvent) -> void:
	if _story_curtain != null and _story_curtain.visible:
		if event.is_action_pressed("ui_cancel"):
			_close_story_intro()
			get_viewport().set_input_as_handled()

		return
	if _title_curtain.visible:
		if event.is_action_pressed("ui_accept"):
			_enter_game()
			get_viewport().set_input_as_handled()
		return
	if _rules_panel.visible and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_H)):
		_toggle_rules()
		get_viewport().set_input_as_handled()
		return
	if _log_panel.visible and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_L)):
		_toggle_logs()
		get_viewport().set_input_as_handled()
		return
	if _codex_panel.visible and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_C)):
		_toggle_codex()
		get_viewport().set_input_as_handled()
		return
	if _hidden_panel.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		_play_sfx("click"); _hidden_panel.hide(); _sync_modal_shade()
		get_viewport().set_input_as_handled()
		return
	if _pact_panel.visible and event.is_action_pressed("ui_cancel"):
		_play_sfx("click"); _pact_panel.hide(); _sync_modal_shade()
		get_viewport().set_input_as_handled()
		return
	if _replace_panel.visible and event.is_action_pressed("ui_cancel"):
		_cancel_replace()
		get_viewport().set_input_as_handled()
		return
	if _crt_modal != null and _crt_modal.visible and event.is_action_pressed("ui_cancel"):
		_crt_modal.hide(); _sync_modal_shade()
		get_viewport().set_input_as_handled()
		return
	if _edict_panel != null and _edict_panel.visible and event.is_action_pressed("ui_cancel"):
		_close_edict_scroll()
		get_viewport().set_input_as_handled()
		return
	if _forge_panel != null and _forge_panel.visible and event.is_action_pressed("ui_cancel"):
		_forge_panel.hide(); _ending_panel.show(); _sync_modal_shade()
		get_viewport().set_input_as_handled()
		return
	if _modal_shade.visible:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				if _latest.terminal_cards.size() > 0:
					_use_card(0)
					get_viewport().set_input_as_handled()
					return
			KEY_2:
				if _latest.terminal_cards.size() > 1:
					_use_card(1)
					get_viewport().set_input_as_handled()
					return
			KEY_3:
				if _latest.terminal_cards.size() > 2:
					_use_card(2)
					get_viewport().set_input_as_handled()
					return
			KEY_R:
				if not _btn_refresh.disabled:
					_play_sfx("click"); _cancel_aim(); _result(core.refresh_terminal())
					get_viewport().set_input_as_handled()
					return
			KEY_H:
				_toggle_rules()
				get_viewport().set_input_as_handled()
				return
			KEY_L:
				_toggle_logs()
				get_viewport().set_input_as_handled()
				return
			KEY_C:
				_toggle_codex()
				get_viewport().set_input_as_handled()
				return

	if event.is_action_pressed("ui_cancel"):
		if _pending_cheat_slot >= 0:
			_cancel_aim()
			get_viewport().set_input_as_handled()
		elif _popover.visible:
			_selected = ""
			_popover.hide()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var stage_m: Vector2 = (event.position - _stage.position) / maxf(0.5, _stage.scale.x)
		var hvis_c: Dictionary = _latest.get("hidden_visible", {})
		for hid in UV_HIDDEN.keys():
			if bool(hvis_c.get(hid, false)) and _uv_to_stage(UV_HIDDEN[hid]).distance_to(stage_m) <= 22.0:
				_play_sfx("click"); _cancel_aim(); _result(core.trigger_hidden(hid))
				get_viewport().set_input_as_handled()
				return
		if _pending_cheat_slot < 0 and _uv_to_stage(UV_XIANYANG).distance_to(stage_m) <= 24.0:
			_play_sfx("click")
			_selected = "xianyang"
			_refresh_popover()
			get_viewport().set_input_as_handled()
			return
		for r_item in _latest.get("regions", []):
			var rid: String = r_item["id"]
			if UV_REGIONS.has(rid) and _uv_to_stage(UV_REGIONS[rid]).distance_to(stage_m) <= (32.0 if rid == "paradox_core" else 26.0):
				_on_region_clicked(rid)
				get_viewport().set_input_as_handled()
				return
		var prop := _tabletop_prop_at(stage_m)
		if prop != "":
			_interact_tabletop_prop(prop)
			get_viewport().set_input_as_handled()
			return
		if _popover.visible and not _popover.get_global_rect().has_point(event.position):
			_selected = ""
			_popover.hide()


func _restart(show_banner: bool = true) -> void:
	_clear_presentations()
	_pending_cheat_slot = -1
	_pending_replace_card_slot = -1
	_selected = ""
	_hovered_region = ""
	_prev_morale = 60
	_prev_patience = 12
	_prev_act = 0
	_last_cards_sig = ""
	_hidden_triggered_count = 0
	_sparks.clear()
	_hp_ghost.clear()
	_hitstop_timer = 0.0
	_emperor_glare_timer = 0.0
	_crt_glitch_timer = 0.0
	_midgame_foreshadow_done = false
	_midgame_foreshadow_timer = 0.0
	_drag_slot = -1
	_drag_active = false
	_used_nuke = false
	_popover.hide()
	_ending_panel.hide()
	_event_panel.hide()
	_replace_panel.hide()
	_rules_panel.hide()
	_log_panel.hide()
	_codex_panel.hide()
	_hidden_panel.hide()
	_debate_panel.hide()
	_pact_panel.hide()
	_modal_shade.hide()
	for i in range(2):
		_bubbles[i].hide()
		_bubble_timers[i] = 0.0
	_legacy_forged_this_loss = false
	core.init_game(_game_data, _lines_data, false, -1, _tactical_mode)
	var leg: Variant = _meta_save.get("legacy_edict", {})
	if leg is Dictionary and not leg.is_empty() and leg.has("id"):
		core.inject_legacy_card(leg)
	if show_banner and not _title_curtain.visible:
		_show_act_banner(1)


func _sync_modal_shade() -> void:
	_modal_shade.visible = (
		_event_panel.visible
		or _ending_panel.visible
		or _replace_panel.visible
		or _rules_panel.visible
		or _log_panel.visible
		or _codex_panel.visible
		or (_crt_modal != null and _crt_modal.visible)
		or (_forge_panel != null and _forge_panel.visible)
		or (_edict_panel != null and _edict_panel.visible)
		or (_story_curtain != null and _story_curtain.visible)
		or _hidden_panel.visible
		or _debate_panel.visible
		or _pact_panel.visible
		or (not _latest.is_empty() and not _latest.get("pending_debate", {}).is_empty())
		or (not _latest.is_empty() and (not _latest.pending_event.is_empty() or _latest.game_over_code != ""))
	)


func _cards_signature(cards: Array) -> String:
	var parts := []
	for c in cards:
		parts.append("%s:%s" % [c.kind, c.data.id])
	return "|".join(parts)


func _on_state_changed(snap: Dictionary) -> void:
	var old_m := _prev_morale
	var old_p := _prev_patience
	var old_act := _prev_act
	var is_first := _latest.is_empty()
	_latest = snap
	_prev_morale = int(snap["morale"])
	_prev_patience = int(snap["patience"])
	_prev_act = int(snap["act"])
	_sync_modal_shade()

	if not is_first:
		var dm := _prev_morale - old_m
		var dp := _prev_patience - old_p
		if dm > 0:
			_pulses.append({"pos": _uv_to_stage(UV_XIANYANG), "col": GOLD, "t": 0.0, "max_r": 72.0})
			_spawn_float_text(_uv_to_stage(UV_XIANYANG), "+%d 民心" % dm, SAGE)
		if dp > 0:
			_pulses.append({"pos": _uv_to_stage(UV_XIANYANG), "col": CYAN, "t": 0.0, "max_r": 64.0})
			_spawn_float_text(_uv_to_stage(UV_XIANYANG) + Vector2(0, -28), "+%d 耐心" % dp, GOLD)
		if old_act > 0 and _prev_act > old_act and not snap.paradox_phase and not _title_curtain.visible:
			_play_sfx("chime")
			_show_act_banner(_prev_act)

	_lbl_act.text = "第 %d 回合 · 第 %d 幕" % [snap["turn"], snap["act"]]
	var low := _prev_morale < 40
	_lbl_morale.text = "%s民心 %d/%d" % ["⚠ " if low else "", _prev_morale, int(snap["morale_cap"])]
	_lbl_morale.modulate = CRIMSON if low else CYAN
	_bar_morale.max_value = int(snap["morale_cap"])
	_bar_morale.value = _prev_morale
	_bar_morale.add_theme_stylebox_override("fill", _flat_style(CRIMSON if low else CYAN, Color.TRANSPARENT, 0, 3))
	if bool(snap.get("paradox_phase", false)):
		var p_hp := 0
		for r_chk in snap["regions"]:
			if r_chk["id"] == "paradox_core":
				p_hp = int(r_chk["hp"])
		_lbl_conquest.text = "⚠ 焚书核心 %d/260" % p_hp
		_lbl_conquest.modulate = CRIMSON
	else:
		_lbl_conquest.text = "统一 %d/6" % int(snap["conquered_count"])
		_lbl_conquest.modulate = Color.WHITE
	_lbl_patience.text = "%s始皇耐心 %d" % ["⚠ " if _prev_patience <= 3 else "", _prev_patience]
	_lbl_patience.modulate = CRIMSON if _prev_patience <= 3 else MUTED
	if _midgame_foreshadow_timer <= 0.0:
		_crt_status.modulate = Color.WHITE
		_crt_status.text = "TERMINAL_2076\n剩余行动点 %d\n剩余常规进攻 %d 次" % [int(snap["actions_left"]), int(snap["attack_left"])]
	if bool(snap.get("tactical_mode", false)) and not bool(snap.get("paradox_phase", false)) and not _midgame_foreshadow_done and int(snap.get("conquered_count", 0)) == 3 and not _title_curtain.visible:
		_midgame_foreshadow_done = true
		_midgame_foreshadow_timer = 2.8
		_crt_glitch_timer = 2.4
		_shake_strength = maxf(_shake_strength, 5.5)
		_play_sfx("hover")
		_spawn_sparks(_uv_to_stage(UV_CRT), CRIMSON, 18, 170.0, 40.0)
		_crt_status.modulate = CRIMSON
		_crt_status.text = "ERR_2076 // 偏离52%\n静默覆写始皇权限…\n[焚书协议待命中]"
		_turn_hint = "⚠ [TERMINAL_2076] 历史偏离度 52%……正在静默写入底层校准协议……"
		_lbl_ticker.text = _turn_hint
	_vignette_mat.set_shader_parameter("danger_intensity", 1.0 if (low or bool(snap.get("paradox_phase", false))) else 0.0)

	# 声音作为玩法信息源：第三幕切换紧张战鼓；民心 < 40 时起义喧哗随 (40 - 民心) 线性放大
	if _bgm_player != null and not _audio_muted:
		var want_bgm: AudioStream = _bgm_act3_stream if (_prev_act >= 3 and _bgm_act3_stream != null) else _bgm_ambient_stream
		_bgm_player.volume_db = -6.5 if want_bgm == _bgm_ambient_stream else -14.0
		if want_bgm != null and _bgm_player.stream != want_bgm:
			_bgm_player.stream = want_bgm
			_bgm_player.play()
		_bgm_player.pitch_scale = 1.14 if bool(snap.get("paradox_phase", false)) else 1.0
	if _uprising_player != null and _uprising_player.stream != null:
		if low and not _audio_muted:
			var intensity := clampf(float(40 - _prev_morale) / 40.0, 0.0, 1.0)
			_uprising_player.volume_db = lerpf(-26.0, -7.0, intensity)
			if not _uprising_player.playing:
				_uprising_player.play()
		else:
			if _uprising_player.playing:
				_uprising_player.stop()

	_refresh_buff_pills(snap)
	_threat_label.hide()
	var threat: Dictionary = snap.get("active_threat", {})
	if not threat.is_empty() and not threat.get("interrupted", false) and snap.game_over_code == "":
		for region in snap.regions:
			if region.id == threat.region_id and not region.conquered:
				_threat_label.text = "⚠ %s · 攻打「%s」破招" % [threat.title, region.name]
				_threat_label.show()
				break

	# 更新两位全息名臣立绘及悬停技能提示
	var advs: Array = snap["advisors"]
	var meta_dirty := false
	var sum_list: Array = _meta_save.get("summoned", [])
	for a_rec in advs:
		if not (a_rec["id"] in sum_list):
			sum_list.append(a_rec["id"])
			meta_dirty = true
	if int(snap.get("turn", 1)) >= 2 and not bool(_meta_save.get("tutorial_done", false)):
		_meta_save["tutorial_done"] = true
		meta_dirty = true
	if meta_dirty:
		_meta_save["summoned"] = sum_list
		_save_meta_save()
	for i in range(2):
		if i < advs.size():
			var p_path: String = advs[i].get("portrait", "")
			if p_path != "" and ResourceLoader.exists(p_path):
				_holo_rects[i].texture = load(p_path)
			_holo_rects[i].tooltip_text = "【%s】常驻技能：%s" % [advs[i]["name"], advs[i]["skill"]]
			_holo_rects[i].visible = true
			_holo_names[i].text = "【%s】" % advs[i]["name"]
			_holo_names[i].visible = true
		else:
			_holo_rects[i].visible = false
			_holo_names[i].visible = false

	# 更新隐藏关快捷按钮
	for ch in _hidden_box.get_children():
		ch.queue_free()
	var hvis: Dictionary = snap["hidden_visible"]
	for hid in hvis.keys():
		if bool(hvis[hid]):
			var hname := str({"penglai":"蓬莱仙岛", "dazexiang":"大泽乡暗流", "antarctica":"南极时间舱"}.get(hid, hid))
			var hb := _button(_hidden_box, "✦ " + hname, func(): _play_sfx("click"); _cancel_aim(); _result(core.trigger_hidden(hid)), GOLD)
			hb.add_theme_color_override("font_color", GOLD)

	_update_first_turn_guide(snap)
	if _midgame_foreshadow_timer <= 0.0:
		_update_turn_hint(snap)

	var new_sig := _cards_signature(snap["terminal_cards"])
	var should_deal := (new_sig != _last_cards_sig) and not _title_curtain.visible
	_last_cards_sig = new_sig
	_rebuild_hand_cards(should_deal)
	_refresh_popover()


func _update_turn_hint(snap: Dictionary) -> void:
	var hint := ""
	if int(snap.actions_left) <= 0:
		if bool(snap.education_turn):
			hint = "📚 义务教育使本回合无法常规进攻。行动点已用完，可结束本回合。"
		elif int(snap.attack_left) > 0:
			hint = "⚔ 行动点已用完。还可常规进攻 %d 次，点击发光战区出兵。" % int(snap.attack_left)
		else:
			hint = "✓ 行动点和常规进攻均已用完，可点击右下角【结束本回合】。"
	elif bool(snap.free_hook_available):
		hint = "★ 首回合首次召唤名臣或使用无人机免民心。名臣持续生效，无人机立刻打击前线。"
	if hint != "":
		_lbl_ticker.text = hint
	elif _lbl_ticker.text == _turn_hint:
		_lbl_ticker.text = "点击沙盘发光点查看守军并出兵，按 1/2/3 快捷键可快速抬牌。"
	_turn_hint = hint


func _update_first_turn_guide(snap: Dictionary) -> void:
	if _guide_bar == null:
		return
	if bool(_meta_save.get("tutorial_done", false)) or _title_curtain.visible or int(snap.get("turn", 1)) > 1:
		_guide_bar.visible = false
		_guide_step = 0
		return
	_guide_region = ""
	var region_name := ""
	for region in snap.regions:
		if UV_REGIONS.has(region.id) and core.can_attack_region(region.id):
			_guide_region = region.id
			region_name = region.name
			break
	var free_cards := []
	for card in snap.terminal_cards:
		if not card.bought and (card.kind == "advisor" or card.data.id == "drone"):
			free_cards.append(card.data.name)
	if bool(snap.free_hook_available) and int(snap.actions_left) > 0 and not free_cards.is_empty():
		_guide_step = 1
		_guide_lbl.text = "引导 1/4 · 统一六洲，民心归零即败。首次使用%s免民心。" % "或".join(free_cards)
	elif int(snap.attack_left) > 0 and not bool(snap.education_turn) and _guide_region != "":
		_guide_step = 2
		_guide_lbl.text = "引导 2/4 · 点击【%s】，再点「常规进攻」。这次进攻不耗行动点。" % region_name
	elif int(snap.actions_left) > 0:
		_guide_step = 3
		_guide_lbl.text = "引导 3/4 · 还剩 %d 点行动，可继续出牌，也可提前结束本回合。" % int(snap.actions_left)
	else:
		_guide_step = 4
		_guide_lbl.text = "引导 4/4 · 行动和常规进攻已用完，点击右下角「结束本回合」。"
	_guide_bar.show()


func _refresh_buff_pills(snap: Dictionary) -> void:
	for ch in _buffs_box.get_children():
		ch.queue_free()
	var items := []
	if int(snap["conventional_power"]) > 20:
		items.append(["⚔ 秦军战力 %d" % int(snap["conventional_power"]), GOLD])
	if bool(snap["sea_unlocked"]):
		items.append(["🌊 远洋通航", CYAN])
	if int(snap["cyber_burn_turns"]) > 0:
		items.append(["🔒 民心锁死 %d回合" % int(snap["cyber_burn_turns"]), VIOLET])
	if int(snap["loan_remaining"]) > 0:
		items.append(["⏳ 贷款偿还 %d回合" % int(snap["loan_remaining"]), CRIMSON])
	if bool(snap["penicillin_turn"]):
		items.append(["💊 南亚效率 1.0", SAGE])
	if bool(snap["education_turn"]):
		items.append(["📚 义务教育·本回禁攻", GOLD])
	var dec: Dictionary = snap.get("active_decree", {})
	if not dec.is_empty():
		if bool(dec.get("done", false)):
			items.append(["✔ %s已成" % dec["title"], SAGE, dec["reward"]])
		else:
			items.append(["📜 %s：%s" % [dec["title"], dec["goal"]], GOLD, "赏赐：" + dec["reward"]])
	for syn in snap.get("active_synergies", []):
		items.append(["✦ 羁绊·%s" % syn["name"], GOLD, syn["desc"]])
	if int(snap.get("debate_next_mil_bonus", 0)) > 0:
		items.append(["⚔ 铁血之议 +%d伤" % int(snap["debate_next_mil_bonus"]), CRIMSON, "本回合下张军事外挂附加伤害"])
	if bool(snap.get("secret_overclock_active", false)):
		items.append(["⚡ 乾坤借势 ×2伤害", GOLD, "本回合下次进攻或军事外挂伤害翻倍"])
	if bool(snap.get("pact_free_hand_turn", false)):
		items.append(["🔥 焚鼎献祭·全牌0费", CRIMSON, "本回合所有手牌免民心消耗"])
	for it in items:
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_STOP if it.size() >= 3 else Control.MOUSE_FILTER_IGNORE
		if it.size() >= 3:
			pill.tooltip_text = str(it[2])
		pill.add_theme_stylebox_override("panel", _flat_style(Color(0.04, 0.055, 0.07, 0.86), Color(it[1], 0.8), 5, 5))
		_buffs_box.add_child(pill)
		var lbl := _label(pill, it[0], 11, it[1])
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _rebuild_hand_cards(animate_deal: bool = false) -> void:
	_clear_opening_preview()
	_drag_active = false
	_drag_slot = -1
	for n in _card_nodes:
		n.queue_free()
	_card_nodes.clear()
	_card_base_pos.clear()

	_btn_cancel_aim.visible = _pending_cheat_slot >= 0
	_btn_refresh.text = "刷新终端 %d/3 (−%d)" % [_latest.refreshes_left, core.get_refresh_cost()]
	if _latest.yongchang_free_refresh:
		_btn_refresh.text = "守堡赠礼 · 免费刷新一次"
	_btn_refresh.disabled = (_latest.refreshes_left <= 0 and not _latest.yongchang_free_refresh) or _latest.overheat_no_refresh
	_btn_fleet.text = "渡海航线已通" if _latest.sea_unlocked else "强征造楼船 (−%d)" % core.get_fleet_cost()
	_btn_fleet.disabled = _latest.sea_unlocked or _latest.actions_left <= 0
	var pact_done: bool = bool(_latest.get("pact_used", false))
	_btn_pact.text = "🔥 密匣已启" if pact_done else "🔥 始皇密匣（逆天改命）"
	_btn_pact.disabled = pact_done
	for ch in _secret_box.get_children():
		ch.queue_free()
	var scards: Array = _latest.get("secret_cards", [])
	for si in range(scards.size()):
		var sc: Dictionary = scards[si]
		var sc_name: String = sc["name"]
		var sc_desc: String = sc["desc"]
		var sb := _button(_secret_box, "★ 0费秘技 · %s" % sc_name, func():
			_play_sfx("chime")
			_cancel_aim()
			var res := core.cast_secret_card(si)
			if res.get("ok", false):
				var cast_id: String = str(res.get("secret_id", ""))
				if cast_id.begins_with("legacy_"):
					_meta_save["legacy_edict"] = {}
					_save_meta_save()
					_show_cutin("📜 传世遗诏 · %s" % sc_name, sc_desc, GOLD)
				elif cast_id == "secret_cipher_key":
					_show_cutin("🔑 传国密钥 · 破壁", sc_desc, CYAN)
				else:
					_show_cutin("★ 国师秘技 · %s" % sc_name, sc_desc, GOLD)
			_result(res)
		, GOLD)
		sb.add_theme_stylebox_override("normal", _flat_style(Color(0.16, 0.11, 0.04, 0.94), GOLD, 8, 6))
		sb.add_theme_color_override("font_color", GOLD)
		sb.tooltip_text = sc["desc"]

	for i in range(_latest.terminal_cards.size()):
		var cnode := _create_tactile_card(i)
		_hand_layer.add_child(cnode)
		_card_nodes.append(cnode)
	_layout_hand_cards()
	if animate_deal:
		_animate_hand_deal()


func _animate_hand_deal() -> void:
	var origin := _uv_to_stage(UV_CRT) + _stage.position - Vector2(90, 90)
	for i in range(_card_nodes.size()):
		if i >= _card_base_pos.size():
			break
		var n := _card_nodes[i]
		var target_pos := _card_base_pos[i]
		var target_rot := _card_base_rot[i]
		n.position = origin
		n.scale = Vector2(0.35, 0.35)
		n.rotation_degrees = 18.0
		n.modulate.a = 0.0
		var tw := n.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(float(i) * 0.065)
		tw.tween_property(n, "position", target_pos, 0.28)
		tw.parallel().tween_property(n, "scale", Vector2.ONE, 0.28)
		tw.parallel().tween_property(n, "rotation_degrees", target_rot, 0.28)
		tw.parallel().tween_property(n, "modulate:a", 1.0, 0.16)


func _layout_hand_cards() -> void:
	if _card_nodes.is_empty():
		return
	var vp := get_viewport_rect().size
	var card_sz := Vector2(186.0, 226.0)
	var gap := 16.0
	var count := _card_nodes.size()
	var total_w := float(count) * card_sz.x + float(count - 1) * gap
	var start_x := (vp.x - total_w) * 0.5 - 24.0
	var base_y := vp.y - card_sz.y + 6.0
	_card_base_pos.clear()
	for i in range(count):
		var arch_y := absf(float(i) - 1.0) * 8.0
		var pos := Vector2(start_x + float(i) * (card_sz.x + gap), base_y + arch_y)
		_card_base_pos.append(pos)
		var n := _card_nodes[i]
		n.size = card_sz
		n.pivot_offset = card_sz * 0.5
		var lifted: bool = (i == _pending_cheat_slot)
		n.position = pos + (Vector2(0, -28) if lifted else Vector2.ZERO)
		n.rotation_degrees = 0.0 if lifted else _card_base_rot[i]
		n.z_index = 12 if lifted else i


func _create_tactile_card(slot: int) -> Control:
	var card: Dictionary = _latest.terminal_cards[slot]
	var data: Dictionary = card.data
	var advisor: bool = card.kind == "advisor"
	var kind: String = "名臣" if advisor else {"military":"军事", "livelihood":"民生", "blacktech":"奇术"}[data.category]
	var tint: Color = {"军事":CYAN, "民生":SAGE, "奇术":VIOLET, "名臣":GOLD}[kind]
	var is_free: bool = (not card.bought) and bool(_latest.get("free_hook_available", false)) and (advisor or data.id == "drone")
	var delta := -core.get_effective_advisor_cost(data) if advisor else core.get_effective_cheat_delta(data)
	if delta < 0 and _latest.cyber_burn_turns > 0:
		delta = 0
	var is_corrupted: bool = (not card.bought) and bool(_latest.get("paradox_phase", false)) and (slot == int(_latest.get("corrupted_slot", -1)))
	if is_corrupted:
		delta -= 10
	var badge := "★ 免费" if (is_free and not is_corrupted) else ("已部署" if card.bought else (("⚠ 污染 %+d" % delta) if is_corrupted else ("%+d" % delta if delta != 0 else "免耗")))
	var disabled: bool = card.bought or _latest.actions_left <= 0 or (data.id == "education" and _latest.attack_left <= 0)
	var active: bool = (slot == _pending_cheat_slot)

	var root := Control.new()
	root.custom_minimum_size = Vector2(186, 226)

	var frame := TextureRect.new()
	frame.texture = _tex_card
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.modulate = Color(1.25, 0.52, 0.52, 1.0) if is_corrupted else (Color(1.18, 1.12, 1.0, 1.0) if (active or is_free) else (Color(0.55, 0.55, 0.58, 0.72) if disabled else Color.WHITE))
	root.add_child(frame)

	var rim := ColorRect.new()
	rim.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	rim.offset_left = 18; rim.offset_top = 12; rim.offset_right = -18; rim.offset_bottom = 15
	rim.color = CRIMSON if is_corrupted else (GOLD if is_free else tint)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rim)

	var body := VBoxContainer.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 18; body.offset_top = 19; body.offset_right = -18; body.offset_bottom = -16
	body.add_theme_constant_override("separation", 4)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body)

	var top_r := HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(top_r)
	var kl := _label(top_r, "[%d] %s" % [slot + 1, kind], 11, tint)
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bl := _label(top_r, badge, 13, GOLD if is_free else (SAGE if delta > 0 else (CRIMSON if delta < 0 else MUTED)))
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var art_tex: Texture2D = null
	if advisor and ResourceLoader.exists(data.get("portrait", "")):
		art_tex = load(data["portrait"])
	elif not advisor and ResourceLoader.exists(data.get("art", "")):
		art_tex = load(data["art"])
	elif not advisor and _category_icons.has(data.category):
		art_tex = _category_icons[data.category]
	if art_tex != null:
		var pframe := PanelContainer.new()
		pframe.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pframe.add_theme_stylebox_override("panel", _flat_style(Color(0.03, 0.04, 0.05, 0.9), Color(tint, 0.7), 2, 4))
		body.add_child(pframe)
		var pr := TextureRect.new()
		pr.texture = art_tex
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.custom_minimum_size = Vector2(66, 66)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pframe.add_child(pr)

	var tl := _label(body, data.name, 16, Color.WHITE)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if is_free and not disabled:
		var f_hint := "★ 长线常驻增益" if advisor else "★ 立刻速推前线"
		var fl := _label(body, f_hint, 11, GOLD)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var desc: String = data.skill if advisor else data.desc
	if not advisor and data.needs_target:
		var punch := "秒杀任意板块" if data.id == "nuke_seal" or (data.id == "drone" and core.has_advisor("huoqubing")) else "%d 战力打击" % _card_damage(data, 0)
		desc = punch + (" · 通航" if data.id == "ironclad" else "")
	var dl := _label(body, desc, 11, MUTED)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if disabled:
		body.modulate = Color(0.62, 0.64, 0.68, 0.80)
		if not card.bought:
			var why := "⛔ 本回合已进攻·禁买" if (data.id == "education" and _latest.attack_left <= 0) else "⛔ 行动点已尽"
			var stamp := PanelContainer.new()
			stamp.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			stamp.offset_left = 14; stamp.offset_top = 55; stamp.offset_right = -14; stamp.offset_bottom = 79
			stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stamp.add_theme_stylebox_override("panel", _flat_style(Color(0.14, 0.05, 0.06, 0.94), CRIMSON, 4, 2))
			root.add_child(stamp)
			var wl := _label(stamp, why, 11, Color("#ffb8b8"))
			wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			wl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var hit := Button.new()
	hit.flat = true
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.disabled = disabled
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.button_down.connect(func():
		if not disabled and not _modal_shade.visible and not _title_curtain.visible:
			_drag_slot = slot
			_drag_start_pos = get_viewport().get_mouse_position()
			_drag_active = false
	)
	hit.pressed.connect(_use_card.bind(slot))
	hit.mouse_entered.connect(func():
		if not disabled and slot < _card_base_pos.size():
			_show_opening_preview(data)
			_play_sfx("hover")
			root.z_index = 20
			var tw := root.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(root, "position", _card_base_pos[slot] + Vector2(0, -32), 0.14)
			tw.parallel().tween_property(root, "rotation_degrees", 0.0, 0.14)
			tw.parallel().tween_property(root, "scale", Vector2(1.07, 1.07), 0.14)
	)
	hit.mouse_exited.connect(func():
		_clear_opening_preview()
		if slot != _pending_cheat_slot and slot < _card_base_pos.size():
			root.z_index = slot
			var tw := root.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(root, "position", _card_base_pos[slot], 0.14)
			tw.parallel().tween_property(root, "rotation_degrees", _card_base_rot[slot], 0.14)
			tw.parallel().tween_property(root, "scale", Vector2.ONE, 0.14)
	)
	root.add_child(hit)
	return root


func _clear_opening_preview() -> void:
	_opening_preview.hide()
	_lbl_ticker.show()


func _show_opening_preview(data: Dictionary) -> void:
	if not _latest.tactical_mode or not _latest.free_hook_available or _modal_shade.visible or _title_curtain.visible:
		return
	if data.id == "shangyang":
		_opening_preview.text = "任用商鞅 · 秦军战力 %d → %d，民心上限 %d → %d。" % [core.get_conventional_power(), core.get_conventional_power(true), core.get_morale_cap(), core.get_morale_cap(true)]
	elif data.id == "drone":
		var steppe := core._find_region("steppe")
		if steppe.is_empty() or steppe.conquered:
			_opening_preview.text = "出动蜂群 · 选择未占领战区，立即打击守军。"
		else:
			var hp := int(steppe.hp)
			var threat: Dictionary = _latest.active_threat
			var interrupt: bool = threat.get("region_id", "") == "steppe" and not bool(threat.get("interrupted", false))
			_opening_preview.text = "若打北方草原 · 守军 %d → %d%s。" % [hp, maxi(0, hp - _card_damage(data, hp)), "，打断敌军意图" if interrupt else ""]
	else:
		return
	_opening_preview.show()
	_lbl_ticker.hide()


func _card_damage(data: Dictionary, hp: int) -> int:
	if data.id == "nuke_seal" or (data.id == "drone" and core.has_advisor("huoqubing")):
		return hp
	return int(data.damage) * (2 if core.has_advisor("caocao") else 1)


func _use_card(slot: int) -> void:
	if _modal_shade.visible or _title_curtain.visible:
		return
	var card: Dictionary = _latest.terminal_cards[slot]
	if card.bought or _latest.actions_left <= 0:
		return
	_play_sfx("click")
	if card.kind == "cheat" and card.data.needs_target:
		_pending_cheat_slot = -1 if _pending_cheat_slot == slot else slot
		_popover.hide()
		_rebuild_hand_cards(false)
		return
	_pending_cheat_slot = -1
	if card.kind == "advisor":
		if core.advisors.size() >= 2:
			_open_replace_dialog(slot, card.data)
		else:
			var res := core.summon_advisor(slot, -1)
			if res.get("ok", false):
				_play_sfx("summon")
				_pulses.append({"pos": _uv_to_stage(UV_XIANYANG), "col": CYAN, "t": 0.0, "max_r": 64.0})
			_result(res)
	else:
		var res := core.buy_cheat(slot)
		if res.get("ok", false):
			_play_sfx("summon")
			if card.data.id == "cyber_burn":
				_screen_flash(VIOLET, 0.32, 0.38)
				_pulses.append({"pos": _uv_to_stage(UV_XIANYANG), "col": VIOLET, "t": 0.0, "max_r": 74.0})
				_spawn_float_text(_uv_to_stage(UV_XIANYANG), "民心锁死 2 回合", VIOLET)
			elif card.data.id == "rice":
				_screen_flash(GOLD, 0.22, 0.35)
			elif card.data.id == "ak47" or card.data.id == "cement_road":
				_pulses.append({"pos": _uv_to_stage(UV_XIANYANG), "col": GOLD, "t": 0.0, "max_r": 70.0})
				_spawn_float_text(_uv_to_stage(UV_XIANYANG), "秦军常规战力强化！", GOLD)
		_result(res)


func _open_replace_dialog(card_slot: int, incoming: Dictionary) -> void:
	_pending_replace_card_slot = card_slot
	_replace_title.text = "召唤【%s】入列" % incoming["name"]
	var a0: Dictionary = _latest.advisors[0]
	var a1: Dictionary = _latest.advisors[1]
	_replace_btn_0.text = "替换 1 号席：%s（%s）" % [a0["name"], str(a0["skill"]).substr(0, 18)]
	_replace_btn_1.text = "替换 2 号席：%s（%s）" % [a1["name"], str(a1["skill"]).substr(0, 18)]
	_replace_panel.show()
	_sync_modal_shade()


func _confirm_replace(idx: int) -> void:
	_play_sfx("click")
	var slot := _pending_replace_card_slot
	_pending_replace_card_slot = -1
	_replace_panel.hide()
	_sync_modal_shade()
	if slot >= 0:
		var res := core.summon_advisor(slot, idx)
		if res.get("ok", false):
			_play_sfx("summon")
		_result(res)


func _cancel_replace() -> void:
	_play_sfx("click")
	_pending_replace_card_slot = -1
	_replace_panel.hide()
	_sync_modal_shade()


func _cancel_aim() -> void:
	if _pending_cheat_slot != -1:
		_pending_cheat_slot = -1
		_rebuild_hand_cards(false)


func _on_region_clicked(id: String) -> void:
	if _modal_shade.visible or _title_curtain.visible:
		return
	_play_sfx("click")
	if _pending_cheat_slot >= 0:
		var slot := _pending_cheat_slot
		_pending_cheat_slot = -1
		var res := core.buy_cheat(slot, id)
		if not res.get("ok", false):
			_pending_cheat_slot = slot
			_result(res)
		_rebuild_hand_cards(false)
		return
	if _selected == id and _popover.visible and core.can_attack_region(id) and _latest.attack_left > 0 and not _latest.education_turn:
		_result(core.conventional_attack(id))
		return
	_selected = id
	_refresh_popover()


func _refresh_popover() -> void:
	_popover.hide()
	if _selected == "" or _pending_cheat_slot >= 0 or _latest.is_empty():
		return
	if _selected == "xianyang":
		_popover.show()
		_pop_img.texture = _landmarks.get("xianyang", null)
		_pop_title.text = "大秦 · 咸阳本土"
		_pop_badge.text = "◆ 帝国龙兴之地 · 玄黑本营"
		_pop_badge.modulate = GOLD
		_pop_sub.text = "咸阳宫与万里长城 · 常规秦军战力 %d" % int(_latest.conventional_power)
		_pop_bar.max_value = int(_latest.morale_cap)
		_pop_bar.value = int(_latest.morale)
		_pop_bar.add_theme_stylebox_override("fill", _flat_style(GOLD, Color.TRANSPARENT, 0, 3))
		var adv_list := []
		for a in _latest.get("advisors", []):
			adv_list.append(a["name"])
		_pop_desc.text = "在场名臣：%s\n渡海航线：%s · 已统一 %d/6 大洲" % [
			"、".join(adv_list) if not adv_list.is_empty() else "暂无（可从下方手牌召唤）",
			"已打通" if bool(_latest.sea_unlocked) else "未开通",
			int(_latest.conquered_count)
		]
		_pop_attack.hide()
		return

	for r in _latest.regions:
		if r["id"] != _selected:
			continue
		_popover.show()
		var ltex: Texture2D = _landmarks.get(r["id"], null)
		if ltex == null and r.has("landmark") and ResourceLoader.exists(str(r["landmark"])):
			ltex = load(str(r["landmark"]))
		_pop_img.texture = ltex if ltex != null else _landmarks.get("xianyang", null)
		var lm_name: String = str(r.get("landmark_name", r["coverage"]))
		_pop_title.text = "%s · %s" % [r["name"], "已归玄黑" if r["conquered"] else "守军 %d/%d" % [int(r["hp"]), int(r["max_hp"])]]
		_pop_bar.max_value = int(r["max_hp"])
		_pop_bar.value = int(r["max_hp"]) if r["conquered"] else int(r["hp"])
		_pop_bar.add_theme_stylebox_override("fill", _flat_style(GOLD if r["conquered"] else CYAN, Color.TRANSPARENT, 0, 3))
		if r["conquered"]:
			_pop_badge.text = "◆ 大秦郡县已设 · 归入玄黑"
			_pop_badge.modulate = GOLD
			_pop_sub.text = "%s（%s）" % [lm_name, r["coverage"]]
			_pop_desc.text = r["reward"]
			_pop_attack.hide()
		else:
			var ready := core.can_attack_region(r["id"])
			var eff := 1.0 if r["id"] == "south_asia" and _latest.penicillin_turn else float(r["efficiency"])
			var dmg := floori(eff * _latest.conventional_power)
			_pop_badge.text = "⚔ 敌境实景侦查 · 常规效率 %d%%" % int(round(eff * 100.0))
			_pop_badge.modulate = CYAN
			var wk := core.get_region_weakness_info(r["id"])
			var thr2: Dictionary = _latest.get("active_threat", {})
			var thr_note := ""
			if not thr2.is_empty() and not bool(thr2.get("interrupted", false)) and thr2.get("region_id", "") == r["id"]:
				thr_note = "\n⚠ 敌军意图【%s】：%s（攻击即破招+5民心）" % [thr2["title"], thr2["desc"]]
			var lock_note := ""
			var l_hp := int(r.get("boss_lock_hp", 0))
			if l_hp > 0 and not bool(r.get("phase2_triggered", false)):
				lock_note = "\n🛡 锁血二阶段：HP 降至 %d 触发反扑（抵消溢出伤害）" % l_hp
			_pop_sub.text = "%s\n🎯 %s%s%s" % [lm_name, wk["label"], lock_note, thr_note]
			_pop_attack.show()
			_pop_attack.text = "⚔ 常规进攻 (−%d 战力)" % dmg
			_pop_attack.disabled = not ready or _latest.attack_left <= 0 or _latest.education_turn
			if not ready:
				_pop_desc.text = "需先开通渡海航线（造楼船或跨海铁甲舰）。" if r["requires_sea"] else "需先攻克前置板块。"
			elif _latest.education_turn:
				_pop_desc.text = "本回合已推行义务教育，无法常规进攻。"
			elif _latest.attack_left <= 0:
				_pop_desc.text = "本回合常规进攻已用完，下一回合恢复。"
			else:
				_pop_desc.text = "%s（再次点击据点也可直接出兵）" % r["reward"]


func _spawn_float_text(stage_pos: Vector2, text: String, col: Color, big: bool = false) -> void:
	var fsize := 28 if big else 22
	var lbl := _label(_stage, text, fsize, col)
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.04, 0.96))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.position = stage_pos + Vector2(-48.0 + randf_range(-16.0, 16.0), -32.0)
	lbl.scale = Vector2(0.42, 0.42)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "scale", Vector2(1.32, 1.32) if big else Vector2(1.18, 1.18), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "position:y", lbl.position.y - (56.0 if big else 44.0), 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.12)
	tw.tween_interval(0.32)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.28)
	tw.tween_callback(lbl.queue_free)


func _result(res: Dictionary) -> void:
	if not res.get("ok", false):
		_lbl_ticker.text = "⚠ " + str(res.get("error", "操作未完成"))


func _on_strike_performed(region_id: String, damage: int, source: String, conquered: bool) -> void:
	var is_nuke := damage >= 500 or source.find("玉玺") >= 0
	if is_nuke:
		_used_nuke = true
	_play_sfx("conquer" if conquered else "strike")
	_shake_strength = 24.0 if is_nuke else (13.0 if conquered else 6.5)
	if is_nuke:
		_hitstop_timer = 0.075
		_screen_flash(GOLD, 0.60, 0.48)
	elif conquered:
		_hitstop_timer = 0.055
		_screen_flash(GOLD, 0.26, 0.30)
	if UV_REGIONS.has(region_id):
		var target := _uv_to_stage(UV_REGIONS[region_id])
		_projectiles.append({"start": _uv_to_stage(UV_XIANYANG), "end": target, "col": GOLD if (conquered or is_nuke) else CYAN, "t": 0.0, "big": conquered or is_nuke, "triple": is_nuke})
		var region: Dictionary = _latest.regions.filter(func(r): return r.id == region_id)[0]
		var loss := mini(damage, int(region.hp))
		_spawn_float_text(target, "−%d%s" % [loss, " ★攻克!" if conquered else ""], GOLD if (conquered or is_nuke) else CYAN, conquered or is_nuke or loss >= 45)
		_lbl_ticker.text = "%s 命中【%s】−%d · %s" % [source, region.name, loss, "已染玄黑！" if conquered else "守军剩余 %d" % (int(region.hp) - loss)]
	if conquered:
		_popover.hide()


func _on_advisor_spoke(aid: String, advisor_name: String, line: String) -> void:
	var idx := 0
	var advs: Array = _latest.get("advisors", [])
	for i in range(advs.size()):
		if advs[i].get("id", "") == aid:
			idx = i
			break
	if idx < _bubbles.size():
		_bubble_labels[idx].text = "【%s】「%s」" % [advisor_name, line]
		_bubbles[idx].visible = true
		_bubble_timers[idx] = 4.8
	_lbl_ticker.text = "【%s】「%s」" % [advisor_name, line]


func _on_hidden_triggered(hidden_id: String, reward_text: String) -> void:
	_hidden_triggered_count += 1
	_play_sfx("summon")
	_screen_flash(CYAN, 0.28, 0.38)
	_pulses.append({"pos": _uv_to_stage(UV_XIANYANG), "col": GOLD, "t": 0.0, "max_r": 74.0})
	_popover.hide()
	var h_info: Dictionary = {}
	for h in _game_data.get("hidden_levels", []):
		if h["id"] == hidden_id:
			h_info = h
			break
	var h_art: String = h_info.get("art", "")
	if h_art != "" and ResourceLoader.exists(h_art):
		_hidden_img.texture = load(h_art)
	_hidden_title.text = str(h_info.get("name", hidden_id))
	_hidden_desc.text = str(h_info.get("story", "你在沙盘边缘发掘出一处尘封的跨时空秘境。"))
	_hidden_reward.text = "✦ 秘境收获：%s" % reward_text
	_hidden_panel.show()
	_sync_modal_shade()
	_lbl_ticker.text = "✦ 隐藏关【%s】：%s" % [_hidden_title.text, reward_text]


func _on_event_triggered(ev: Dictionary) -> void:
	_play_sfx("event")
	_popover.hide()
	var e_art: String = ev.get("art", "")
	if e_art != "" and ResourceLoader.exists(e_art):
		_event_img.texture = load(e_art)
	_event_title.text = ev["title"]
	_event_desc.text = ev["desc"]
	_event_btn_a.text = "A. %s" % ev["option_a"]["label"]
	_event_btn_b.text = "B. %s" % ev["option_b"]["label"]
	_event_panel.show()
	_sync_modal_shade()


func _on_game_ended(code: String, data: Dictionary) -> void:
	_clear_presentations()
	# GameCore emits game_ended before the last state_changed notification.
	var final_state := core.get_snapshot()
	var final_morale := int(final_state.morale)
	var final_turn := int(final_state.turn)
	var won := code.begins_with("win_")
	var is_sage := (code == "win_sage")
	_play_sfx("victory" if is_sage else "defeat")
	_screen_flash(GOLD if is_sage else CRIMSON, 0.42, 0.5)
	_selected = ""
	_popover.hide()
	if code == "win_sage":
		_ending_cg.texture = _tex_end_win
	elif code == "win_tyrant":
		_ending_cg.texture = _tex_end_tyrant
	else:
		_ending_cg.texture = _tex_end_lose

	var grade := "C · 历史回响"
	var broke_paradox: bool = bool(final_state.get("paradox_defeated", false))
	if code == "win_sage" and broke_paradox:
		grade = "S+ · 破壁万世"
	elif code == "win_sage" and final_morale >= 80:
		grade = "S · 盛世千古"
	elif code == "win_sage":
		grade = "A · 守望大同"
	elif code == "win_tyrant":
		grade = "B · 赛博霸业"

	var adv_names := []
	for a in final_state.advisors:
		adv_names.append(a["name"])
	var roster := "、".join(adv_names) if not adv_names.is_empty() else "孤身推演"

	_ending_grade.text = "评级 %s" % grade
	_ending_title.text = "%s" % data.get("title", "终局")
	_ending_desc.text = "%s" % data.get("prompt", "")
	_ending_stats.text = "本局战报：历时 %d 回合 · 统一 %d/6 洲 · 终局民心 %d · 隐藏探索 %d 次\n在场名臣：%s" % [
		final_turn,
		int(final_state.conquered_count),
		final_morale,
		_hidden_triggered_count,
		roster,
	]
	var achs := []
	if code == "win_sage" and final_morale >= 80:
		achs.append("🏆 万民归心")
	if won and final_turn <= 8:
		achs.append("⚡ 闪电一统")
	if _hidden_triggered_count >= 1:
		achs.append("🔍 守望秘境")
	if won and core.has_advisor("tanghe"):
		achs.append("🏯 筑城守望(汤和)")
	if _used_nuke:
		achs.append("☢ 核平天下")
	if won and broke_paradox:
		achs.append("⚡ 破壁国师(击碎2076焚书协议)")
	if bool(final_state.get("cipher_0221_used", false)):
		achs.append("🔑 破译天机(0221)")
	if won and adv_names.size() >= 2:
		achs.append("👑 不朽双壁")
	_ending_ach.text = "本局解锁勋章：" + ("  ".join(achs) if not achs.is_empty() else "尚无勋章（下次试试触发隐藏关或带名臣通关！）")
	_meta_save["runs"] = int(_meta_save.get("runs", 0)) + 1
	if won:
		_meta_save["wins"] = int(_meta_save.get("wins", 0)) + 1
	var end_list: Array = _meta_save.get("endings", [])
	if not (code in end_list):
		end_list.append(code)
	if won and broke_paradox and not ("paradox_cleared" in end_list):
		end_list.append("paradox_cleared")
	_meta_save["endings"] = end_list
	var rank_order := {"": 0, "C · 历史回响": 1, "B · 赛博霸业": 2, "A · 守望大同": 3, "S · 盛世千古": 4, "S+ · 破壁万世": 5}
	if int(rank_order.get(grade, 0)) > int(rank_order.get(str(_meta_save.get("best_grade", "")), 0)):
		_meta_save["best_grade"] = grade
	_save_meta_save()
	if _btn_forge_legacy != null:
		_btn_forge_legacy.visible = not won
		_btn_forge_legacy.disabled = _legacy_forged_this_loss
		_btn_forge_legacy.text = "✓ 遗诏已篆刻(下局生效)" if _legacy_forged_this_loss else "📜 篆刻先师遗诏(带入下局)"
	_ending_panel.show()
	_sync_modal_shade()


func _on_threat_interrupted(region_id: String, reward_text: String) -> void:
	_play_sfx("chime")
	_screen_flash(GOLD, 0.24, 0.3)
	if UV_REGIONS.has(region_id):
		_spawn_float_text(_uv_to_stage(UV_REGIONS[region_id]) + Vector2(0, -32), "⚡ 破招打断! +5民心", GOLD)
	_lbl_ticker.text = "⚡ %s" % reward_text


func _on_synergy_activated(synergy_name: String, desc: String) -> void:
	_play_sfx("chime")
	_screen_flash(GOLD, 0.32, 0.38)
	_show_cutin("✦ 名臣羁绊共鸣 · %s" % synergy_name, desc, GOLD)


func _show_cutin(title: String, sub: String, accent: Color) -> void:
	if _cutin_bar == null:
		return
	var advs: Array = core.advisors
	_cutin_pic_l.visible = advs.size() >= 1
	_cutin_pic_r.visible = advs.size() >= 2
	if advs.size() >= 1 and ResourceLoader.exists(advs[0].get("portrait", "")):
		_cutin_pic_l.texture = load(advs[0]["portrait"])
	if advs.size() >= 2 and ResourceLoader.exists(advs[1].get("portrait", "")):
		_cutin_pic_r.texture = load(advs[1]["portrait"])
	_cutin_title.text = title
	_cutin_title.modulate = accent
	_cutin_sub.text = sub
	_cutin_bar.add_theme_stylebox_override("panel", _flat_style(Color(0.03, 0.04, 0.06, 0.95), accent, 12, 10))
	_cutin_bar.visible = true
	_cutin_bar.modulate.a = 0.0
	_cutin_bar.scale = Vector2(1.18, 0.82)
	_cutin_bar.pivot_offset = _cutin_bar.size * 0.5
	if _cutin_tween:
		_cutin_tween.kill()
	_cutin_tween = _cutin_bar.create_tween()
	var tw := _cutin_tween
	tw.tween_property(_cutin_bar, "modulate:a", 1.0, 0.14)
	tw.parallel().tween_property(_cutin_bar, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.65)
	tw.tween_property(_cutin_bar, "modulate:a", 0.0, 0.28)
	tw.parallel().tween_property(_cutin_bar, "scale", Vector2(0.92, 0.92), 0.28)
	tw.tween_callback(_cutin_bar.hide)


func _load_meta_save() -> void:
	var path := "user://save.json"
	if not FileAccess.file_exists(path):
		return
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		for k in parsed.keys():
			_meta_save[k] = parsed[k]


func _save_meta_save() -> void:
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_meta_save, "	"))
		f.close()


func _on_decree_completed(title: String, reward_text: String) -> void:
	_play_sfx("victory")
	_screen_flash(GOLD, 0.3, 0.38)
	_lbl_ticker.text = "👑 完成始皇【%s】！赏赐：%s" % [title, reward_text]


func _on_weakness_hit(region_id: String, bonus_text: String) -> void:
	if UV_REGIONS.has(region_id):
		_spawn_float_text(_uv_to_stage(UV_REGIONS[region_id]) + Vector2(0, -56), "⚡ 弱点暴击 %s" % bonus_text, GOLD)


func _on_boss_phase_triggered(region_id: String, title: String, desc: String) -> void:
	_play_sfx("event")
	_screen_flash(CRIMSON, 0.42, 0.45)
	_hitstop_timer = 0.07
	_shake_strength = maxf(_shake_strength, 16.0)
	if UV_REGIONS.has(region_id):
		_spawn_sparks(_uv_to_stage(UV_REGIONS[region_id]), CRIMSON, 32, 260.0)
	if UV_REGIONS.has(region_id):
		_spawn_float_text(_uv_to_stage(UV_REGIONS[region_id]) + Vector2(0, -48), "⚠ 锁血二阶段 · %s" % title, CRIMSON)
	var tw := _start_banner_animation()
	_act_banner_title.text = "⚠ 锁血二阶段 · %s" % title
	_act_banner_sub.text = desc
	_act_banner.visible = true
	_act_banner.modulate.a = 0.0
	tw.tween_property(_act_banner, "modulate:a", 1.0, 0.22)
	tw.tween_interval(2.6)
	tw.tween_property(_act_banner, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_act_banner.hide)
	_lbl_ticker.text = "⚠ 【%s】%s" % [title, desc]


func _on_paradox_awakened(info: Dictionary) -> void:
	# 第一拍：伪造金色「六洲已定 · 万世太平」胜利横幅（1.35秒）
	_play_sfx("victory")
	_screen_flash(GOLD, 0.45, 0.45)
	var tw := _start_banner_animation()
	_act_banner.add_theme_stylebox_override("panel", _flat_style(Color(0.08, 0.06, 0.02, 0.95), GOLD, 10, 6))
	_act_banner_title.modulate = GOLD
	_act_banner_title.text = "👑 六洲已定 · 大秦万世太平"
	_act_banner_sub.text = "恭喜国师！六大洲尽归玄黑，史官正在篆刻终局盛世档案……"
	_act_banner.visible = true
	_act_banner.modulate.a = 0.0
	tw.tween_property(_act_banner, "modulate:a", 1.0, 0.22)
	tw.tween_interval(1.15)
	# 第二拍：画面乱码撕裂、红闪剧震、始皇猩红双瞳苏醒！
	tw.tween_callback(func():
		_play_sfx("event")
		_hitstop_timer = 0.09
		_emperor_glare_timer = 5.0
		_crt_glitch_timer = 2.4
		_shake_strength = 28.0
		_screen_flash(CRIMSON, 0.72, 0.65)
		_spawn_sparks(_uv_to_stage(UV_REGIONS["paradox_core"]), CRIMSON, 48, 320.0, 80.0)
		_spawn_sparks(_uv_to_stage(UV_CRT), CYAN, 30, 240.0, 60.0)
		_act_banner.add_theme_stylebox_override("panel", _flat_style(Color(0.14, 0.02, 0.03, 0.96), CRIMSON, 10, 6))
		_act_banner_title.modulate = CRIMSON
		_act_banner_title.text = "█▓▒░ ERR_2076 :: 历史修正率 100% ░▒▓█"
		_act_banner_sub.text = "检测到非法时空干涉——伪装终局已终止，强制启动【2076 焚书协议】！"
	)
	tw.tween_interval(1.15)
	# 第三拍：锁定清晰战术简报，正式进入终幕 Boss 决战
	tw.tween_callback(func():
		_act_banner_title.text = "⚠ 终幕 · 2076 焚书协议"
		_act_banner_sub.text = "未来终端核心(260血·130锁血)现身沙盘中央！刷新可净化红色污染牌，击毁核心方能真通关！"
	)
	tw.tween_interval(3.4)
	tw.tween_property(_act_banner, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func():
		_act_banner.hide()
		_act_banner.add_theme_stylebox_override("panel", _flat_style(Color(0.03, 0.04, 0.055, 0.9), GOLD, 10, 6))
		_act_banner_title.modulate = GOLD
	)
	_lbl_ticker.text = "⚠ 【终幕·2076焚书协议】击毁中央终端核心(260血)！刷新终端可净化红色污染手牌，本回合攻击核心可使反噬减半！"


func _on_debate_triggered(debate: Dictionary) -> void:
	_play_sfx("event")
	_popover.hide()
	var a0: Dictionary = debate["advisor_a"]
	var a1: Dictionary = debate["advisor_b"]
	if ResourceLoader.exists(a0.get("portrait", "")):
		_debate_pic_a.texture = load(a0["portrait"])
	if ResourceLoader.exists(a1.get("portrait", "")):
		_debate_pic_b.texture = load(a1["portrait"])
	_debate_name_a.text = "【%s】" % a0["name"]
	_debate_name_b.text = "【%s】" % a1["name"]
	_debate_quote_a.text = "「%s」" % debate["option_a"]["quote"]
	_debate_quote_b.text = "「%s」" % debate["option_b"]["quote"]
	_debate_btn_a.text = "A. %s" % debate["option_a"]["label"]
	_debate_btn_b.text = "B. %s" % debate["option_b"]["label"]
	_debate_panel.show()
	_sync_modal_shade()


func _open_pact_modal() -> void:
	if _modal_shade.visible or _title_curtain.visible or bool(_latest.get("pact_used", false)):
		return
	_play_sfx("event")
	_popover.hide()
	var advs: Array = _latest.get("advisors", [])
	if not advs.is_empty():
		_pact_btn_a.text = "A. 焚鼎献祭：牺牲【%s】→ 本回合全部手牌 0 民心消耗，且行动 +1" % advs[0]["name"]
	else:
		_pact_btn_a.text = "A. 焚鼎献祭：献祭 20 民心 → 本回合全部手牌 0 民心消耗，且行动 +1"
	_pact_panel.show()
	_sync_modal_shade()


func _on_secret_card_gained(card: Dictionary) -> void:
	_play_sfx("victory")
	_screen_flash(GOLD, 0.34, 0.4)
	var tw := _start_banner_animation()
	_act_banner_title.text = "★ 天降 0 费国师秘技 · %s" % card["name"]
	_act_banner_sub.text = card["desc"]
	_act_banner.visible = true
	_act_banner.modulate.a = 0.0
	tw.tween_property(_act_banner, "modulate:a", 1.0, 0.28)
	tw.tween_interval(2.2)
	tw.tween_property(_act_banner, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_act_banner.hide)


func _on_pact_made(title: String, desc: String) -> void:
	_screen_flash(CRIMSON, 0.42, 0.45)
	_shake_strength = 12.0
	_lbl_ticker.text = "🔥 始皇密匣【%s】：%s" % [title, desc]


func _open_crt_cipher() -> void:
	if _crt_modal == null or _title_curtain.visible:
		return
	_play_sfx("click")
	_cancel_aim()
	_popover.hide()
	_crt_input.text = ""
	_crt_msg.modulate = CYAN
	_crt_msg.text = "> 等待输入 4 位历史校准秘钥……"
	_crt_modal.show()
	_sync_modal_shade()
	_crt_input.grab_focus()


func _submit_crt_cipher() -> void:
	var code := _crt_input.text.strip_edges()
	var res := core.redeem_crt_cipher(code)
	if res.get("ok", false):
		_play_sfx("chime")
		_crt_glitch_timer = 0.9
		_screen_flash(CYAN, 0.45, 0.45)
		_spawn_sparks(_uv_to_stage(UV_CRT), CYAN, 32, 240.0, 60.0)
		_crt_modal.hide()
		_sync_modal_shade()
		if str(res.get("code", "")) == "0221":
			_meta_save["cipher_0221"] = true
			_save_meta_save()
		_show_cutin("🔑 " + str(res.get("title", "骇入成功")), str(res.get("msg", "")), CYAN)
		_lbl_ticker.text = "🔑 " + str(res.get("msg", ""))
	else:
		_play_sfx("event")
		_crt_glitch_timer = 0.5
		_shake_strength = maxf(_shake_strength, 8.0)
		_crt_msg.modulate = CRIMSON
		_crt_msg.text = "> " + str(res.get("error", "ACCESS DENIED"))


func _open_forge_modal() -> void:
	if _forge_panel == null or _legacy_forged_this_loss:
		return
	_play_sfx("chime")
	var advs: Array = _latest.get("advisors", [])
	var default_name := "%s·绝笔遗诏" % str(advs[0]["name"]) if not advs.is_empty() else "咸阳国师·遗诏"
	_forge_name_edit.text = default_name.substr(0, 12)
	_select_forge_choice("legacy_strike")
	_ending_panel.hide()
	_forge_panel.show()
	_sync_modal_shade()


func _select_forge_choice(choice_id: String) -> void:
	_play_sfx("hover")
	_forge_choice = choice_id
	for k in _forge_opt_btns.keys():
		var btn: Button = _forge_opt_btns[k]
		btn.modulate = Color(1.25, 1.18, 0.95, 1.0) if k == choice_id else Color(0.65, 0.68, 0.72, 0.85)


func _confirm_forge_legacy() -> void:
	var cname := _forge_name_edit.text.strip_edges()
	if cname == "":
		cname = "咸阳国师·遗诏"
	var desc_map := {
		"legacy_strike": "0费对全体敌方造成 40 伤害，并回复 10 民心",
		"legacy_morale": "0费回复 30 民心，本回合行动 +1、刷新 +1",
		"legacy_overclock": "0费令下次攻击伤害 ×2、常规进攻 +1、免费重抽手牌",
	}
	_meta_save["legacy_edict"] = {
		"id": _forge_choice,
		"name": cname,
		"desc": desc_map.get(_forge_choice, "先师传世遗诏"),
	}
	_save_meta_save()
	_legacy_forged_this_loss = true
	_play_sfx("victory")
	_screen_flash(GOLD, 0.45, 0.45)
	_spawn_sparks(_uv_to_stage(UV_XIANYANG), GOLD, 36, 250.0, 50.0)
	_forge_panel.hide()
	_btn_forge_legacy.disabled = true
	_btn_forge_legacy.text = "✓ 遗诏已篆刻(下局生效)"
	_ending_panel.show()
	_sync_modal_shade()
	_show_cutin("📜 遗诏已成 · %s" % cname, "下一局开局将自动置入秘技栏（0费可用）！", GOLD)


const SYNERGY_GRAPH_DEFS := [
	{"id": "wolong_jianxiong", "name": "卧龙奸雄", "cat": "combat", "core": "zhugeliang", "partners": ["caocao"], "desc": "每回合首张军事卡免曹操额外代价且伤害 +20"},
	{"id": "bianfa_shuangbi", "name": "变法双璧", "cat": "tech", "core": "shangyang", "partners": ["wanganshi"], "desc": "解除商鞅 80 民心上限锁，每回合行动点 +1"},
	{"id": "silu_shuili", "name": "丝路水利", "cat": "morale", "core": "zhangqian", "partners": ["libing"], "desc": "丝路红利提升至 +12/回合，买民生卡本回合秦军战力 +10"},
	{"id": "bingxian_guanjun", "name": "兵仙冠军", "cat": "combat", "core": "hanxin", "partners": ["huoqubing"], "desc": "韩信每回合突袭升至 40 伤，破城返还 1 次免费常规进攻"},
	{"id": "wanjia_denghuo", "name": "万家灯火", "cat": "morale", "core": "tanghe", "any_partner": true, "desc": "回合结束民心 ≥60 时，自动对最弱前线造成 10 点王道感化伤"},
	{"id": "silu_danshang", "name": "丝路丹商", "cat": "morale", "core": "baqing", "partners": ["zhangqian"], "desc": "每回合额外 +5 民心且刷新终端永久免费"},
	{"id": "wushuang_zhanshen", "name": "无双战神", "cat": "combat", "core": "fuhao", "partners": ["huoqubing", "hanxin"], "desc": "常规进攻伤害 ×1.4，破招打断时额外反击 20 点伤害"},
	{"id": "yishi_shouwang", "name": "衣食守望", "cat": "morale", "core": "huangdaopo", "partners": ["libing", "tanghe"], "desc": "回合开始民心 ≥65 时，额外 +5 民心并补 1 次免费刷新"},
	{"id": "juedai_shuangjiao", "name": "绝代双骄", "cat": "combat", "core": "mulan", "partners": ["huoqubing", "fuhao"], "desc": "每次常规进攻命中额外回复 +4 民心"},
	{"id": "qiankun_xinzheng", "name": "乾坤新政", "cat": "tech", "core": "wuzetian", "partners": ["shangyang", "wanganshi"], "desc": "所有外挂消耗再降 20%，且解除 80 民心上限锁"},
	{"id": "jinxiu_wenmai", "name": "锦绣文脉", "cat": "tech", "core": "liqingzhao", "partners": ["zhugeliang", "huangdaopo"], "desc": "终端刷新免费，触发隐藏关额外奖励 +10 民心"},
	{"id": "hujia_guihan", "name": "胡笳归汉", "cat": "tech", "core": "caiwenji", "partners": ["caocao", "zhangqian"], "desc": "终端刷新免费，每次刷新额外回复 +6 民心"},
	{"id": "jinguo_bingxian", "name": "巾帼兵仙", "cat": "combat", "core": "fanlihua", "partners": ["hanxin", "mulan"], "desc": "破城立刻返还 1 次免费常规进攻，韩信突袭额外 +15 伤"},
	{"id": "qianqiu_lantai", "name": "千秋兰台", "cat": "tech", "core": "banzhao", "partners": ["liqingzhao", "caiwenji"], "desc": "偶数回合获赠 1 张【始皇密匣】0费秘策，施放秘策额外 +6 民心"},
]


const CHEAT_COMBO_DEFS := [
	{"id": "combo_huoqubing_drone", "name": "封狼蜂群", "adv": "huoqubing", "cheat": "drone", "desc": "霍去病坐镇时，【无人机蜂群】直接秒杀任意常规板块（无视剩余血量）！"},
	{"id": "combo_liqingzhao_edu", "name": "文心兴学", "adv": "liqingzhao", "cheat": "education", "desc": "李清照坐镇时，买【义务教育】不封锁常规进攻，且额外再回复 +15 民心！"},
	{"id": "combo_caocao_mil", "name": "枭雄重火", "adv": "caocao", "cheat": "ak47", "desc": "曹操坐镇时，所有军事外挂（含 AK-47 兵马俑/卫星重炮）战力全部翻倍！"},
	{"id": "combo_libing_live", "name": "天府丰穰", "adv": "libing", "cheat": "rice", "desc": "李冰坐镇时，所有民生科技（杂交水稻/青霉素/水泥直道等）回复民心翻倍！"},
	{"id": "combo_huangdaopo_live", "name": "巧织济世", "adv": "huangdaopo", "cheat": "penicillin", "desc": "黄道婆坐镇时，所有民生科技额外 +10 民心，且买卡本回合常规秦军战力 +8！"},
	{"id": "combo_zhugeliang_mil", "name": "卧龙节流", "adv": "zhugeliang", "cheat": "artillery", "desc": "诸葛亮坐镇时，所有军事外挂（含卫星制导重炮/无人机蜂群）民心消耗减半！"},
]


func _get_cheat_tex(ch_d: Dictionary) -> Texture2D:
	var cid: String = "cheat_" + str(ch_d["id"])
	if not _graph_tex_cache.has(cid) and ResourceLoader.exists(ch_d.get("art", "")):
		_graph_tex_cache[cid] = load(ch_d["art"])
	return _graph_tex_cache.get(cid, null)


func _make_mini_cheat_chip(ch_d: Dictionary) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _flat_style(Color(0.05, 0.04, 0.08, 1.0), VIOLET, 2, 4))
	vb.add_child(frame)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(52, 52)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.texture = _get_cheat_tex(ch_d)
	frame.add_child(tr)
	var nm := _label(vb, ch_d["name"], 12, VIOLET)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.tooltip_text = "【%s】%s" % [ch_d["name"], ch_d["desc"]]
	return vb


func _get_adv_tex(adv: Dictionary) -> Texture2D:
	var aid: String = adv["id"]
	if not _graph_tex_cache.has(aid) and ResourceLoader.exists(adv.get("portrait", "")):
		_graph_tex_cache[aid] = load(adv["portrait"])
	return _graph_tex_cache.get(aid, null)


func _make_mini_portrait_chip(adv: Dictionary, deployed: bool, collected: bool) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	var frame := PanelContainer.new()
	var bcol := GOLD if deployed else (Color("#8f7848") if collected else Color("#4a5860"))
	frame.add_theme_stylebox_override("panel", _flat_style(Color(0.04, 0.05, 0.07, 1.0), bcol, 2, 4))
	vb.add_child(frame)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(52, 52)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.texture = _get_adv_tex(adv)
	frame.add_child(tr)
	var nm := _label(vb, adv["name"], 12, GOLD if deployed else Color("#e6f0f0"))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.tooltip_text = "【%s】（-%d民心）%s" % [adv["name"], int(adv["cost"]), adv["skill"]]
	return vb


func _atlas_partners(sg: Dictionary) -> Array:
	if not sg.get("any_partner", false):
		return sg["partners"]
	var ids := []
	for advisor in _game_data.advisors:
		if advisor.id != sg.core:
			ids.append(advisor.id)
	return ids


func _populate_synergy_atlas() -> void:
	var is_star := (_codex_syn_view == "star")
	_codex_syn_view_btn.text = "🗂 切换卡片视图" if is_star else "🕸 切换星盘图谱"
	_codex_syn_filter_bar.visible = not is_star
	_codex_syn_scroll.visible = not is_star
	_codex_star_wrap.visible = is_star
	if is_star:
		_refresh_star_graph_info()
		_codex_star_canvas.queue_redraw()
		return
	_codex_syn_scroll.scroll_vertical = 0
	for ch in _codex_syn_grid.get_children():
		_codex_syn_grid.remove_child(ch)
		ch.queue_free()
	for k in _codex_syn_filter_btns.keys():
		var fb: Button = _codex_syn_filter_btns[k]
		fb.modulate = Color(1.2, 1.15, 0.95, 1.0) if k == _codex_syn_filter else Color(0.62, 0.66, 0.70, 0.85)

	var adv_map := {}
	for a in _game_data.get("advisors", []):
		adv_map[a["id"]] = a
	var active_syn_ids := {}
	for s in _latest.get("active_synergies", []):
		active_syn_ids[s["id"]] = true
	var sum_list: Array = _meta_save.get("summoned", [])

	# 智能排序：本局已激活(2) > 差1人可凑(1) > 其余(0)
	var items := []
	for sg in SYNERGY_GRAPH_DEFS:
		var is_act := active_syn_ids.has(sg["id"])
		var has_core := core.has_advisor(sg["core"])
		var has_part := false
		for pid in _atlas_partners(sg):
			if core.has_advisor(pid):
				has_part = true
		var near := (not is_act) and (has_core or has_part)
		if _codex_syn_filter == "ready" and not (is_act or near):
			continue
		if _codex_syn_filter == "cheat":
			continue
		if _codex_syn_filter in ["combat", "morale", "tech"] and sg["cat"] != _codex_syn_filter:
			continue
		var prio := 2 if is_act else (1 if near else 0)
		items.append({"sg": sg, "act": is_act, "near": near, "prio": prio})
	items.sort_custom(func(a, b): return int(a["prio"]) > int(b["prio"]))

	var cheat_map := {}
	for ch_d in _game_data.get("cheats", []):
		cheat_map[ch_d["id"]] = ch_d
	var cheat_items := []
	if _codex_syn_filter in ["all", "cheat", "ready"]:
		for cc in CHEAT_COMBO_DEFS:
			var dep_c := core.has_advisor(cc["adv"])
			if _codex_syn_filter == "ready" and not dep_c:
				continue
			cheat_items.append({"cc": cc, "dep": dep_c})
	cheat_items.sort_custom(func(a, b): return int(a["dep"]) > int(b["dep"]))

	if items.is_empty() and cheat_items.is_empty():
		var empty_lbl := _label(_codex_syn_grid, "当前阵容暂无可凑搭配，点击「全部 (20)」查看配队指南。", 14, MUTED)
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return

	var cat_info := {
		"combat": ["⚔ 战力破阵", CRIMSON],
		"morale": ["🌿 民心经营", SAGE],
		"tech": ["⚡ 刷牌秘技", CYAN],
	}

	for it in items:
		var sg: Dictionary = it["sg"]
		var is_act: bool = it["act"]
		var near: bool = it["near"]
		var c_meta: Array = cat_info.get(sg["cat"], ["✦ 羁绊", GOLD])
		var border_c: Color = GOLD if is_act else (CYAN if near else Color("#4a4232"))
		var bg_c: Color = Color(0.11, 0.085, 0.035, 0.96) if is_act else (Color(0.04, 0.075, 0.095, 0.95) if near else Color(0.045, 0.052, 0.065, 0.94))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _flat_style(bg_c, border_c, 12, 8))
		_codex_syn_grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		card.add_child(vb)

		# 顶栏：羁绊名 + 流派 + 状态标签
		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 8)
		vb.add_child(hdr)
		var ttl := _label(hdr, "✦ 【%s】" % sg["name"], 16, GOLD if is_act else Color("#f4e8c8"))
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(hdr, c_meta[0], 11, c_meta[1])
		var st_txt := "★ 已激活" if is_act else ("⚡ 差1人可凑" if near else "未激活")
		var st_col := GOLD if is_act else (CYAN if near else MUTED)
		_label(hdr, st_txt, 12, st_col)

		# 中栏：清晰大图头像连线展示（核心名臣 ━━✦━━ 搭档名臣）
		var pair_row := HBoxContainer.new()
		pair_row.alignment = BoxContainer.ALIGNMENT_CENTER
		pair_row.add_theme_constant_override("separation", 10)
		vb.add_child(pair_row)
		var core_id: String = sg["core"]
		if adv_map.has(core_id):
			pair_row.add_child(_make_mini_portrait_chip(adv_map[core_id], core.has_advisor(core_id), core_id in sum_list))
		var link_lbl := _label(pair_row, "━━ ✦ ━━", 13, GOLD if is_act else CYAN)
		link_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var partners: Array = _atlas_partners(sg)
		if sg.get("any_partner", false):
			var deployed_partners := partners.filter(func(id): return core.has_advisor(id))
			if deployed_partners.is_empty():
				_label(pair_row, "任意其他名臣", 12, MUTED)
			partners = deployed_partners
		for pi in range(partners.size()):
			if pi > 0:
				var or_lbl := _label(pair_row, "或", 12, MUTED)
				or_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var pid: String = partners[pi]
			if adv_map.has(pid):
				pair_row.add_child(_make_mini_portrait_chip(adv_map[pid], core.has_advisor(pid), pid in sum_list))

		# 底栏：高对比度效果说明
		var desc_lbl := _label(vb, sg["desc"], 12, Color("#e4f2f2"))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# 追加 6 组「名臣 × 跨时空外挂」专属联动卡片
	for cit in cheat_items:
		var cc: Dictionary = cit["cc"]
		var dep_c: bool = cit["dep"]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c_bg := Color(0.08, 0.045, 0.12, 0.96) if dep_c else Color(0.05, 0.045, 0.075, 0.94)
		var c_bc := VIOLET if dep_c else Color("#5e487a")
		card.add_theme_stylebox_override("panel", _flat_style(c_bg, c_bc, 12, 8))
		_codex_syn_grid.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		card.add_child(vb)
		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 8)
		vb.add_child(hdr)
		var ttl := _label(hdr, "⚡ 【%s】" % cc["name"], 16, VIOLET if dep_c else Color("#e6d4ff"))
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(hdr, "名臣×外挂", 11, CYAN)
		_label(hdr, "★ 已就绪" if dep_c else "专属联动", 12, GOLD if dep_c else MUTED)
		var pair_row := HBoxContainer.new()
		pair_row.alignment = BoxContainer.ALIGNMENT_CENTER
		pair_row.add_theme_constant_override("separation", 14)
		vb.add_child(pair_row)
		if adv_map.has(cc["adv"]):
			pair_row.add_child(_make_mini_portrait_chip(adv_map[cc["adv"]], dep_c, cc["adv"] in sum_list))
		var lk := _label(pair_row, "━━ ⚡ ━━", 13, VIOLET if dep_c else CYAN)
		lk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if cheat_map.has(cc["cheat"]):
			pair_row.add_child(_make_mini_cheat_chip(cheat_map[cc["cheat"]]))
		var dl := _label(vb, cc["desc"], 12, Color("#ebe8f8"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _compute_star_layout(sz: Vector2) -> void:
	_star_node_pos.clear()
	var c := sz * 0.5
	var rx_in := minf(sz.x * 0.22, 178.0)
	var ry_in := minf(sz.y * 0.25, 82.0)
	var rx_out := minf(sz.x * 0.43, 355.0)
	var ry_out := minf(sz.y * 0.41, 136.0)
	var inner_ids := ["zhugeliang", "libing", "zhangqian", "wanganshi", "hanxin", "huoqubing"]
	var outer_ids := ["caocao", "caiwenji", "banzhao", "liqingzhao", "huangdaopo", "tanghe", "baqing", "wuzetian", "shangyang", "fanlihua", "mulan", "fuhao"]
	for i in range(inner_ids.size()):
		var ang := -PI * 0.5 + TAU * (float(i) / float(inner_ids.size()))
		_star_node_pos[inner_ids[i]] = c + Vector2(cos(ang) * rx_in, sin(ang) * ry_in)
	for i in range(outer_ids.size()):
		var ang := -PI * 0.58 + TAU * (float(i) / float(outer_ids.size()))
		_star_node_pos[outer_ids[i]] = c + Vector2(cos(ang) * rx_out, sin(ang) * ry_out)


func _on_star_graph_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var found := ""
		for aid in _star_node_pos.keys():
			if Vector2(_star_node_pos[aid]).distance_to(event.position) <= 26.0:
				found = aid
				break
		if found != _star_hover_id:
			_star_hover_id = found
			if found != "":
				_play_sfx("hover")
			_refresh_star_graph_info()
			_codex_star_canvas.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var hit_id := ""
		for aid in _star_node_pos.keys():
			if Vector2(_star_node_pos[aid]).distance_to(event.position) <= 26.0:
				hit_id = aid
				break
		_play_sfx("click")
		_star_pin_id = "" if (hit_id == "" or hit_id == _star_pin_id) else hit_id
		_refresh_star_graph_info()
		_codex_star_canvas.queue_redraw()


func _refresh_star_graph_info() -> void:
	if _codex_star_title == null:
		return
	var focus_id := _star_pin_id if _star_pin_id != "" else _star_hover_id
	var active_syns: Array = _latest.get("active_synergies", [])
	var active_syn_ids := {}
	for s in active_syns:
		active_syn_ids[s["id"]] = true
	var adv_map := {}
	for a in _game_data.get("advisors", []):
		adv_map[a["id"]] = a
	if _codex_star_cheat_box != null:
		_codex_star_cheat_box.hide()
	if focus_id == "" or not adv_map.has(focus_id):
		var col_cnt: int = _meta_save.get("summoned", []).size()
		_codex_star_title.text = "✦ 玄黑羁绊星盘 · 已收录 %d/18 位名臣 · 本局激活 %d/14 组羁绊" % [col_cnt, active_syns.size()]
		_codex_star_desc.text = "悬停或点击任意名臣头像，清晰高亮其搭档光丝并在下方查看完整羁绊与绝配外挂（右上可随时切回两列卡片视图）。"
		return
	var adv: Dictionary = adv_map[focus_id]
	var deployed := core.has_advisor(focus_id)
	var collected: bool = focus_id in _meta_save.get("summoned", [])
	var tag_txt := ("⚔本局在阵" if deployed else ("★已收录" if collected else "未收录"))
	_codex_star_title.text = "【%s】（-%d民心 · %s）  %s" % [adv["name"], int(adv["cost"]), tag_txt, adv["skill"]]
	var lines := []
	for sg in SYNERGY_GRAPH_DEFS:
		var partners := []
		if sg["core"] == focus_id:
			for pid in _atlas_partners(sg):
				if adv_map.has(pid):
					partners.append(adv_map[pid]["name"])
		elif focus_id in _atlas_partners(sg) and adv_map.has(sg["core"]):
			partners.append(adv_map[sg["core"]]["name"])
		if not partners.is_empty():
			if sg.get("any_partner", false) and focus_id == sg.core:
				partners = ["任意其他名臣"]
			var act_mark := " [★已激活]" if deployed and active_syn_ids.has(sg["id"]) else ""
			lines.append("✦ 【%s】%s（搭档：%s）→ %s" % [sg["name"], act_mark, " / ".join(partners), sg["desc"]])
	for cc in CHEAT_COMBO_DEFS:
		if cc["adv"] == focus_id:
			lines.append("⚡ 绝配外挂【%s】→ %s" % [cc["name"], cc["desc"]])
			if _codex_star_cheat_box != null:
				for ch_d in _game_data.get("cheats", []):
					if ch_d["id"] == cc["cheat"]:
						_codex_star_cheat_pic.texture = _get_cheat_tex(ch_d)
						_codex_star_cheat_lbl.text = "⚡ " + ch_d["name"]
						_codex_star_cheat_box.show()
						break
	_codex_star_desc.text = "\n".join(lines) if not lines.is_empty() else "暂无关联羁绊。"


func _draw_star_graph() -> void:
	var sz := _codex_star_canvas.size
	if sz.x < 40.0 or sz.y < 40.0:
		return
	_compute_star_layout(sz)
	var c := sz * 0.5
	var font := theme.default_font

	_codex_star_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.025, 0.032, 0.044, 0.96))
	_codex_star_canvas.draw_arc(c, minf(sz.x * 0.43, 355.0) * 0.55, 0.0, TAU, 48, Color(GOLD, 0.16), 1.2, true)
	_codex_star_canvas.draw_arc(c, minf(sz.y * 0.43, 142.0), 0.0, TAU, 48, Color(CYAN, 0.13), 1.0, true)
	_codex_star_canvas.draw_line(Vector2(c.x - 160, c.y), Vector2(c.x + 160, c.y), Color(GOLD, 0.08), 1.0)
	_codex_star_canvas.draw_line(Vector2(c.x, c.y - 110), Vector2(c.x, c.y + 110), Color(GOLD, 0.08), 1.0)
	var ctr_txt := "玄黑星盘"
	var csz := font.get_string_size(ctr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	_codex_star_canvas.draw_string(font, c + Vector2(-csz.x * 0.5, 4), ctr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(GOLD, 0.40))

	var focus_id := _star_pin_id if _star_pin_id != "" else _star_hover_id
	var active_syn_ids := {}
	for s in _latest.get("active_synergies", []):
		active_syn_ids[s["id"]] = true
	var focus_partners := {}

	# 仅绘制干净发光弧线，不在画布上叠放遮挡头像的浮标（羁绊详情全部清晰呈现在下方卡片）
	for sg in SYNERGY_GRAPH_DEFS:
		var a_id: String = sg["core"]
		for b_id in _atlas_partners(sg):
			var is_act: bool = active_syn_ids.has(sg.id) and core.has_advisor(a_id) and core.has_advisor(b_id)
			if not _star_node_pos.has(a_id) or not _star_node_pos.has(b_id):
				continue
			var p0: Vector2 = _star_node_pos[a_id]
			var p1: Vector2 = _star_node_pos[b_id]
			var is_rel: bool = focus_id != "" and (a_id == focus_id or b_id == focus_id)
			if is_rel:
				focus_partners[a_id] = true
				focus_partners[b_id] = true
			var mid := (p0 + p1) * 0.5
			var bend := (mid - c).normalized() * 18.0 if mid.distance_to(c) > 6.0 else Vector2(0, -18.0)
			var ctrl := mid + bend
			var col := GOLD if (is_act or is_rel) else CYAN
			var alpha := 0.94 if is_rel else (0.90 if is_act else (0.10 if focus_id != "" else 0.30))
			var w := 3.0 if (is_rel or is_act) else 1.4
			var prev := p0
			for st in range(1, 13):
				var t := float(st) / 12.0
				var q := (1.0 - t) * (1.0 - t) * p0 + 2.0 * (1.0 - t) * t * ctrl + t * t * p1
				_codex_star_canvas.draw_line(prev, q, Color(col, alpha), w, true)
				prev = q

	# 高亮清晰的 18 位名臣头像节点（未聚焦也保持清晰可读）
	var sum_list: Array = _meta_save.get("summoned", [])
	for adv in _game_data.get("advisors", []):
		var aid: String = adv["id"]
		if not _star_node_pos.has(aid):
			continue
		var pos: Vector2 = _star_node_pos[aid]
		var is_focus := (aid == focus_id)
		var is_partner := focus_partners.has(aid)
		var is_dep := core.has_advisor(aid)
		var is_col := aid in sum_list
		var dim := (focus_id != "" and not is_focus and not is_partner)
		var box_s := 48.0 if is_focus else (42.0 if (is_partner or is_dep) else 38.0)
		var rect := Rect2(pos - Vector2(box_s, box_s) * 0.5, Vector2(box_s, box_s))
		var border_col := GOLD if (is_focus or is_dep) else (CYAN if is_partner else (Color("#b5985f") if is_col else Color("#6a7680")))
		if is_focus or is_dep:
			_codex_star_canvas.draw_circle(pos, box_s * 0.72, Color(GOLD, 0.26))
		_codex_star_canvas.draw_rect(rect.grow(2.5), Color(border_col, 0.58 if dim else 1.0))
		_codex_star_canvas.draw_rect(rect, Color(0.04, 0.05, 0.06, 1.0))
		var tex := _get_adv_tex(adv)
		if tex != null:
			_codex_star_canvas.draw_texture_rect(tex, rect, false, Color(1, 1, 1, 0.62 if dim else 1.0))
		if is_col:
			_codex_star_canvas.draw_string(font, rect.position + Vector2(box_s - 10, 10), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(GOLD, 0.65 if dim else 1.0))
		var nm: String = adv["name"]
		var nsz := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var npos := Vector2(pos.x - nsz.x * 0.5, pos.y + box_s * 0.5 + 12.0)
		var n_alpha := 0.62 if dim else 1.0
		_codex_star_canvas.draw_string(font, npos + Vector2(1, 1), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, n_alpha))
		_codex_star_canvas.draw_string(font, npos, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(GOLD if (is_focus or is_dep) else (CYAN if is_partner else Color("#ecf4f5")), n_alpha))


const STORY_SLIDES := [
	{
		"img": "res://assets/story/intro_01.jpg",
		"video": "res://assets/video/intro_01.ogv",
		"kicker": "第一幕（1 / 3）",
		"title": "公元前 221 年 · 咸阳宫天降 2076 量子全息终端",
		"body": "咸阳宫深夜，时空裂隙撕开穹顶，一座 2076 悬浮量子全息终端伴随青金光环降临在始皇帝案前。\n始皇凝视着你：「天降异器，国师敢接此十二回合一统六洲之约否？」",
		"choices": [
			{"label": "⚡ 伸手触碰 2076 量子终端（进入第二幕）", "echo": "青色数据流涌入掌心，咸阳沙盘已接入 2076 推演系统！", "col": "cyan"},
		],
	},
	{
		"img": "res://assets/story/intro_02.jpg",
		"video": "res://assets/video/intro_02.ogv",
		"kicker": "第二幕（2 / 3）",
		"title": "军火降维平推，但每一发都在燃烧万民之心",
		"body": "无人机蜂群与卫星重炮能撕碎强敌，但【民心既是你的血条，也是你的货币】——民心归零即刻起义败北。\n终端发来校准提问：若前线告急而民心将倾，你更信哪一条治国铁律？",
		"choices": [
			{"label": "⚔ 雷霆军工：先破敌再安民", "echo": "终端校准：铁血破局倾向。切记——民心跌破 40 将响起大泽乡警报！", "col": "gold"},
			{"label": "🏮 守民为本：保万家灯火长明", "echo": "终端校准：仁政守望倾向。切记——始皇耐心仅有十二回合！", "col": "cyan"},
		],
	},
	{
		"img": "res://assets/story/intro_03.jpg",
		"video": "res://assets/video/intro_03.ogv",
		"kicker": "第三幕（3 / 3）",
		"title": "十八位跨时空名臣齐聚 · 守万民之心，望千年未来",
		"body": "诸葛亮、武则天、花木兰、汤和、班昭等十八位历史名臣化作全息虚影听你调遣，十四组羁绊蓄势待发。\n只是小心右侧那座 2076 全息终端——当你以为大功告成时，它或许另有打算。",
		"choices": [
			{"label": "👑 正式入座咸阳 · 开启首回合推演", "echo": "", "col": "gold"},
		],
	},
]

var _story_enter_after: bool = false


func _open_story_intro(enter_game_after: bool) -> void:
	if _story_curtain == null:
		return
	_story_enter_after = enter_game_after
	_story_idx = 0
	_title_curtain.hide()
	_story_curtain.show()
	_sync_modal_shade()
	_story_echo.hide()
	if _bgm_player != null:
		_story_bgm_db = _bgm_player.volume_db
		_bgm_player.volume_db = -26.0
	_render_story_slide()


func _render_story_slide() -> void:
	var sl: Dictionary = STORY_SLIDES[_story_idx]
	_story_kicker.text = sl["kicker"]
	_story_title.text = sl["title"]
	_story_body.text = sl["body"]
	for i in range(_story_pips.size()):
		_story_pips[i].modulate = GOLD if i == _story_idx else MUTED
	for button in _story_choice_box.get_children():
		_story_choice_box.remove_child(button)
		button.queue_free()
	for choice in sl.choices:
		var caption: String = choice.label
		if _story_idx == STORY_SLIDES.size() - 1 and not _story_enter_after:
			caption = "返回主屏"
		var button := _button(_story_choice_box, caption, _choose_story_option.bind(str(choice.echo)), CYAN if choice.col == "cyan" else GOLD)
		button.custom_minimum_size = Vector2(240, 38)
	_story_choice_box.get_child(0).grab_focus()
	if _story_tween:
		_story_tween.kill()
	_story_video.stop()
	_story_video.hide()
	_story_img.texture = load(sl.img)
	_story_img.show()
	_story_img.modulate.a = 1.0
	_story_img.scale = Vector2.ONE
	if ResourceLoader.exists(sl.video):
		var video := load(sl.video) as VideoStream
		if video != null:
			_story_video.stream = video
			_story_video.volume = 0.0 if _audio_muted else 1.0
			_story_video.play()
			if _story_video.is_playing():
				_story_video.show()
				return
	_story_img.modulate.a = 0.0
	_story_img.scale = Vector2(1.04, 1.04)
	_story_img.pivot_offset = _story_img.size * 0.5
	_story_tween = _story_img.create_tween()
	_story_tween.tween_property(_story_img, "modulate:a", 1.0, 0.35)
	_story_tween.parallel().tween_property(_story_img, "scale", Vector2.ONE, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _choose_story_option(echo_text: String) -> void:
	_play_sfx("chime")
	if not echo_text.is_empty():
		_story_echo.text = "✦ " + echo_text
		_story_echo.show()
		_lbl_ticker.text = _story_echo.text
	if _story_idx < STORY_SLIDES.size() - 1:
		_story_idx += 1
		_render_story_slide()
	else:
		_close_story_intro()


func _close_story_intro() -> void:
	_play_sfx("chime")
	_story_curtain.hide()
	if _bgm_player != null:
		_bgm_player.volume_db = _story_bgm_db
	_story_video.stop()
	_story_video.hide()
	if _story_tween:
		_story_tween.kill()
	_title_curtain.show()
	_sync_modal_shade()
	if not _meta_save.get("story_seen", false) and (_story_enter_after or _story_idx == STORY_SLIDES.size() - 1):
		_meta_save["story_seen"] = true
		_save_meta_save()
	if _story_enter_after:
		_enter_game(false)


func _open_emperor_edict() -> void:
	if _edict_panel == null or _edict_panel.visible:
		return
	_play_sfx("chime")
	_popover.hide()
	_edict_header.text = "奉天承运，皇帝诏曰——"
	_edict_header.modulate = GOLD
	_edict_gag_badge.text = ""
	_edict_body.text = "「国师，接旨……」"
	_edict_trivia.text = ""
	_edict_panel.show()
	_sync_modal_shade()
	_edict_panel.pivot_offset = _edict_panel.size * 0.5
	_edict_panel.scale = Vector2(0.08, 0.96)
	_edict_tween = _edict_panel.create_tween()
	_edict_tween.tween_property(_edict_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_edict_tween.tween_interval(0.75)
	_edict_tween.tween_callback(func():
		if not _edict_panel.visible:
			return
		_play_sfx("event")
		_shake_strength = maxf(_shake_strength, 8.0)
		_edict_gag_badge.text = "🖌 史官急忙冲出来把「奉天承运」擦掉了！！"
		_edict_header.text = "【始皇帝制曰】"
		_edict_header.modulate = Color("#ffd97d")
		var emp_lines := [
			"「朕乃三皇五帝之后，与天齐尊，不奉天承运！六合之内，何处未染玄黑，便向何处亮剑！」",
			"「国师，朕给你的十二回合，可不是让你在咸阳殿上观火的——速以名臣羁绊破敌！」",
			"「朕于前二二一年一统天下……若汝能破右上角【⌘ 密令】，便赐汝破壁之权！」",
		]
		if bool(_latest.get("paradox_phase", false)):
			emp_lines = ["「2076 终端竟敢反噬大秦？朕不奉天承运，更不奉未来机器！国师，给朕轰碎它！」"]
		elif int(_latest.get("morale", 60)) < 40:
			emp_lines = ["「民心已动摇！速行民生安抚，否则大泽乡之火将焚尽咸阳！」"]
		var pick: String = emp_lines[randi() % emp_lines.size()]
		_edict_body.text = pick
		_edict_trivia.text = "📚 历史冷知识：「奉天承运，皇帝诏曰」始于明太祖朱元璋；秦始皇自认德兼三皇、功过五帝，秦朝诏书从不称奉天承运，只称「制曰 / 诏曰」！"
		_lbl_ticker.text = "【始皇帝制曰】%s" % pick
	)


func _close_edict_scroll() -> void:
	if _edict_panel == null or not _edict_panel.visible:
		return
	_play_sfx("click")
	_edict_tween.kill()
	_edict_panel.hide()
	_sync_modal_shade()
