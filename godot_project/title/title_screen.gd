extends Control
class_name TitleScreen
## Main title screen for Little Red.
## Matches art/title/concepts_1223/little_red_candle_05.png (empty table, no saves)
## and little_red_candle_05_late.png (basket only, when active/focused slot met real grandmother).
##
## Features:
## - Borderless watercolor "读取旅程" view sharing the exact candlelit table & left whitespace:
##   zero dialogs, borders, cards, dividers, icons, or system focus frames; subtle ~0.2s crossfade
##   with line-by-line emergence, Roman numerals, location-aligned typography, skipped empty/unreadable slots,
##   and synchronized basket+shadow preview without shifting table or candle.
## - Isolated "新的旅程" 3-slot chooser with double-confirmation overwrite & cancel protection.
## - Shared candle blow-out entrance with persistent cross-scene theme music (TitleAudioBridge),
##   background threaded scene & heavy-texture pre-warming, and duplicate-confirm lock.

const STAGE_SIZE := Vector2(1920.0, 1080.0)
const MAIN_SCENE_DEFAULT := "res://opening/dawn.tscn"
const SLOT_NAMES := ["旅程一", "旅程二", "旅程三"]
const ROMAN_NUMERALS := ["Ⅰ", "Ⅱ", "Ⅲ"]

# Heavy runtime-loaded textures in opening/dawn.gd pre-warmed quietly on background thread during idle
const PREWARM_TEXTURES := [
	"res://opening/art/sky_air.png",
	"res://opening/art/sky_village.png",
	"res://opening/art/sky_field.png",
	"res://opening/art/sky_rotor.png",
	"res://opening/art/fork_lane0.png",
	"res://opening/art/fork_lane1.png",
	"res://opening/art/fork_rail.png",
	"res://opening/art/ford_copse.png",
	"res://opening/art/ford_hills.png",
	"res://opening/art/ford2_downs.png",
	"res://opening/art/ford_bank.png",
	"res://opening/art/ford_clouds.png",
	"res://opening/art/ford2_west.png",
	"res://opening/art/ford2_east.png",
	"res://opening/art/ford2_flow_base.png",
	"res://opening/art/ford2_span.png",
	"res://opening/art/cottage_shoulder.png",
	"res://opening/art/cottage_back_terrace.png",
	"res://opening/art/porch_lane.png",
	"res://opening/art/cottage_slope_front.png",
	"res://opening/art/bank1.png",
	"res://opening/art/bank2.png",
	"res://opening/art/bank3.png",
	"res://opening/art/bank4.png",
	"res://opening/art/bank5.png",
	"res://opening/art/tree_apple.png",
	"res://opening/art/tree_apple_leaf.png",
	"res://opening/art/tree_birch.png",
	"res://opening/art/tree_birch_leaf.png",
	"res://opening/art/tree_twin.png",
	"res://opening/art/tree_twin_leaf.png",
	"res://opening/art/tree_pasture_birch.png",
	"res://opening/art/tree_pasture_birch_leaf.png",
	"res://opening/art/east_lane.png",
	"res://opening/art/threshold_lane.png",
]

enum UIMode {
	MAIN,
	LOAD_SLOTS,
	NEW_SLOTS,
	CONFIRM_OVERWRITE,
	SETTINGS,
	TRANSITIONING,
}

var stage: TitleStage
var audio: TitleAudio

var _ui_layer: CanvasLayer
var _ui_frame: Control # Centered 16:9 safe UI container matching TitleStage scale (no stretching!)
var _title_label: Label # Persistent across MAIN and borderless LOAD_SLOTS (gently dims in LOAD_SLOTS)

var _main_group: Control
var _menu_buttons: Array[Button] = []
var _menu_actions: Array[String] = []
var _menu_enabled: Array[bool] = []
var _selected_glow: ColorRect
var _selected_glow_mat: ShaderMaterial
var _hint_label: Label
var _toast_label: Label

# --- Borderless "读取旅程" UI (strictly isolated from NEW_SLOTS!) ---
var _load_group: Control
var _load_header: Label
var _load_glow: ColorRect
var _load_glow_mat: ShaderMaterial
var _load_rows: Array[Dictionary] = [] # 3 slot row visual bundles
var _load_back_row: Control
var _load_back_label: Label
var _load_back_hit: Button
var _load_slot_infos: Array[Dictionary] = []
var _load_slot_loadable: Array[bool] = [false, false, false]
var _load_focus_idx: int = 0 # 0..2 = slots 1..3, 3 = "返回"
var _load_glow_pos_cur: Vector2 = Vector2(210.0, 412.0)
var _load_glow_pos_tgt: Vector2 = Vector2(210.0, 412.0)
var _load_glow_size_cur: Vector2 = Vector2(280.0, 56.0)
var _load_glow_size_tgt: Vector2 = Vector2(280.0, 56.0)
var _load_transition: float = 0.0 # 0 = MAIN visible, 1 = LOAD_SLOTS visible (~0.20s smooth crossfade)
var _load_transition_target: float = 0.0
var _load_line_clock: float = 0.0 # Drives gentle line-by-line emergence in LOAD_SLOTS
var _load_hover_guard_pos: Vector2 = Vector2(-9999.0, -9999.0)
var _load_hover_armed: bool = true

# --- Isolated "新的旅程" 3-slot drawer + overwrite double-confirmation ---
var _slot_panel: Control
var _slot_header: Label
var _slot_buttons: Array[Button] = []
var _slot_back_btn: Button
var _confirm_box: PanelContainer
var _confirm_msg: Label
var _confirm_yes_btn: Button
var _confirm_no_btn: Button

var _settings_panel: SettingsPanel
var _handoff_cover: ColorRect # ONLY becomes visible AFTER candle & ember are completely dead!

var _font_title: FontVariation
var _font_menu: FontVariation
var _font_hint: FontVariation
var _font_small: FontVariation
var _font_load_header: FontVariation
var _font_roman: FontVariation
var _font_load_loc: FontVariation
var _font_load_meta: FontVariation
var _font_load_date: FontVariation

var _mode: int = UIMode.MAIN
var _selected_idx: int = 0
var _pending_overwrite_slot: int = 0
var _transition_locked: bool = false
var _transition_from_load: bool = false
var _entrance_count: int = 0 # Instrumentation counter for duplicate-confirm regression checks
var _target_scene_path: String = MAIN_SCENE_DEFAULT
var _prewarm_timer: float = 0.35
var _prewarm_started: bool = false
var _prewarm_path: String = MAIN_SCENE_DEFAULT
var _prewarm_start_usec: int = 0
var _prewarm_done_ms: float = -1.0
var _prewarm_tex_queue: Array[String] = []
var _prewarm_tex_inflight: Array[String] = []
var _scene_load_requested: bool = false
var _handoff_waiting: bool = false
var _toast_timer: float = 0.0
var _glow_y_current: float = 430.0
var _glow_y_target: float = 430.0
var _input_cooldown_frames: int = 0


func _sm() -> SaveStore:
	return SaveStore.get_inst()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	DisplayServer.window_set_title("Little Red")
	get_tree().paused = false
	_sm().clear_session()

	# Seamless full-screen void behind centered 16:9 stage (prevents bars/stretch on ultrawide!)
	var full_void := ColorRect.new()
	full_void.name = "FullVoid"
	full_void.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	full_void.color = Color(0.0196, 0.0157, 0.0627, 1.0)
	full_void.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(full_void)

	stage = TitleStage.new()
	stage.name = "TitleStage"
	add_child(stage)

	audio = TitleAudio.new()
	audio.name = "TitleAudio"
	add_child(audio)

	stage.sim.ignite_strike.connect(_on_ignite_strike)
	stage.sim.ignite_flame_caught.connect(_on_ignite_flame_caught)
	stage.sim.blowout_extinguished.connect(audio.trigger_snuff)
	stage.sim.blowout_ready_to_handoff.connect(_on_blowout_ready_to_handoff)

	_build_fonts()
	_build_ui()
	_fit_ui_frame()
	_refresh_main_menu(true)
	_sync_fade_visuals()


func _build_fonts() -> void:
	var base: Font = load("res://title/fonts/NotoSerifSC-VF.ttf")

	_font_title = FontVariation.new()
	_font_title.base_font = base
	_font_title.variation_opentype = {&"wght": 320}
	_font_title.spacing_glyph = 7

	_font_menu = FontVariation.new()
	_font_menu.base_font = base
	_font_menu.variation_opentype = {&"wght": 330}
	_font_menu.spacing_glyph = 5

	_font_hint = FontVariation.new()
	_font_hint.base_font = base
	_font_hint.variation_opentype = {&"wght": 300}
	_font_hint.spacing_glyph = 2

	_font_small = FontVariation.new()
	_font_small.base_font = base
	_font_small.variation_opentype = {&"wght": 340}
	_font_small.spacing_glyph = 1

	_font_load_header = FontVariation.new()
	_font_load_header.base_font = base
	_font_load_header.variation_opentype = {&"wght": 320}
	_font_load_header.spacing_glyph = 6

	_font_roman = FontVariation.new()
	_font_roman.base_font = base
	_font_roman.variation_opentype = {&"wght": 300}
	_font_roman.spacing_glyph = 0

	_font_load_loc = FontVariation.new()
	_font_load_loc.base_font = base
	_font_load_loc.variation_opentype = {&"wght": 340}
	_font_load_loc.spacing_glyph = 4

	_font_load_meta = FontVariation.new()
	_font_load_meta.base_font = base
	_font_load_meta.variation_opentype = {&"wght": 310}
	_font_load_meta.spacing_glyph = 2

	_font_load_date = FontVariation.new()
	_font_load_date.base_font = base
	_font_load_date.variation_opentype = {&"wght": 300}
	_font_load_date.spacing_glyph = 1


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "TitleUI"
	_ui_layer.layer = 10
	add_child(_ui_layer)

	_ui_frame = Control.new()
	_ui_frame.name = "SafeFrame1080p"
	_ui_frame.size = STAGE_SIZE
	_ui_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ui_frame)

	# Persistent Title: "Little Red" at exact ref position x=188, y=294 (gently dims in borderless LOAD_SLOTS)
	_title_label = Label.new()
	_title_label.name = "TitleLabel"
	_title_label.text = "Little Red"
	_title_label.position = Vector2(188.0, 294.0)
	_title_label.size = Vector2(360.0, 52.0)
	_title_label.add_theme_font_override("font", _font_title)
	_title_label.add_theme_font_size_override("font_size", 36)
	_title_label.add_theme_color_override("font_color", Color("ece9e4"))
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_frame.add_child(_title_label)

	# --- MAIN MENU GROUP (positioned to match little_red_candle_05.png / _05_late.png!) ---
	_main_group = Control.new()
	_main_group.name = "MainGroup"
	_main_group.size = STAGE_SIZE
	_main_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_frame.add_child(_main_group)

	# Soft warm-white aura behind selected menu item (zero border, zero box, zero icon!)
	_selected_glow = ColorRect.new()
	_selected_glow.name = "SelectedAura"
	_selected_glow.size = Vector2(246.0, 68.0)
	_selected_glow.position = Vector2(150.0, 412.0)
	_selected_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selected_glow_mat = ShaderMaterial.new()
	_selected_glow_mat.shader = preload("res://title/shaders/title_item_glow.gdshader")
	_selected_glow_mat.set_shader_parameter("strength", 1.0)
	_selected_glow_mat.set_shader_parameter("contract", 0.0)
	_selected_glow.material = _selected_glow_mat
	_main_group.add_child(_selected_glow)

	# --- BORDERLESS WATERCOLOR "读取旅程" VIEW (same left whitespace, zero panels/borders/cards!) ---
	_build_borderless_load_group()

	# Bottom-left key hints (ONLY ONE group at all times): exact ref x=92, y=964 (1920x1080)
	_hint_label = Label.new()
	_hint_label.name = "HintLabel"
	_hint_label.text = "↑↓ 选择      Enter 确认"
	_hint_label.position = Vector2(92.0, 964.0)
	_hint_label.size = Vector2(720.0, 38.0)
	_hint_label.add_theme_font_override("font", _font_hint)
	_hint_label.add_theme_font_size_override("font_size", 20)
	_hint_label.add_theme_color_override("font_color", Color("c4bfb8"))
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_frame.add_child(_hint_label)

	# Subtle inline status/error toast (bottom-left above key hints)
	_toast_label = Label.new()
	_toast_label.name = "ToastLabel"
	_toast_label.position = Vector2(92.0, 916.0)
	_toast_label.size = Vector2(760.0, 36.0)
	_toast_label.add_theme_font_override("font", _font_small)
	_toast_label.add_theme_font_size_override("font_size", 20)
	_toast_label.add_theme_color_override("font_color", Color("f2c89b"))
	_toast_label.modulate.a = 0.0
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_frame.add_child(_toast_label)

	# --- ISOLATED "新的旅程" 3-SLOT DRAWER (retains empty-slot picking & overwrite double confirm) ---
	_build_new_slot_panel()

	# --- SETTINGS PANEL (unchanged!) ---
	_settings_panel = SettingsPanel.new()
	_settings_panel.name = "SettingsPanel"
	_settings_panel.visible = false
	_settings_panel.closed.connect(_close_subpanel)
	_settings_panel.hover_moved.connect(func(): audio.play_move())
	_settings_panel.confirmed.connect(func(): audio.play_confirm())
	_ui_frame.add_child(_settings_panel)

	# --- POST-EXTINGUISH PROTECTIVE HANDOFF MASK (alpha=0 until candle & ember are 100% dead!) ---
	_handoff_cover = ColorRect.new()
	_handoff_cover.name = "PostExtinguishCover"
	_handoff_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_handoff_cover.color = Color(0.0196, 0.0157, 0.0627, 1.0)
	_handoff_cover.visible = false
	_handoff_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui_layer.add_child(_handoff_cover)


func _build_borderless_load_group() -> void:
	_load_group = Control.new()
	_load_group.name = "LoadJourneyGroup"
	_load_group.size = STAGE_SIZE
	_load_group.visible = false
	_load_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_frame.add_child(_load_group)

	# Identical soft warm-white glow shader gliding behind the focused location name (or "返回")
	_load_glow = ColorRect.new()
	_load_glow.name = "LoadSelectedAura"
	_load_glow.size = Vector2(280.0, 62.0)
	_load_glow.position = Vector2(210.0, 404.0)
	_load_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_glow_mat = ShaderMaterial.new()
	_load_glow_mat.shader = preload("res://title/shaders/title_item_glow.gdshader")
	_load_glow_mat.set_shader_parameter("strength", 0.0)
	_load_glow_mat.set_shader_parameter("contract", 0.0)
	_load_glow.material = _load_glow_mat
	_load_group.add_child(_load_glow)

	# Section header: "读取旅程" (clean Songti, no divider line, no box)
	_load_header = Label.new()
	_load_header.name = "LoadHeader"
	_load_header.text = "读取旅程"
	_load_header.position = Vector2(188.0, 362.0)
	_load_header.size = Vector2(300.0, 32.0)
	_load_header.add_theme_font_override("font", _font_load_header)
	_load_header.add_theme_font_size_override("font_size", 21)
	_load_header.add_theme_color_override("font_color", Color("b5afa7"))
	_load_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_group.add_child(_load_header)

	var empty_sb := StyleBoxEmpty.new()
	_load_rows.clear()
	for i in SaveStore.SLOT_COUNT:
		var slot_id := i + 1
		var row := Control.new()
		row.name = "LoadRow_%d" % slot_id
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_load_group.add_child(row)

		# Generous completely transparent hit region (ZERO box, ZERO border, ZERO system focus!)
		var hit := Button.new()
		hit.name = "LoadHit_%d" % slot_id
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.text = ""
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			hit.add_theme_stylebox_override(st, empty_sb)
		hit.mouse_entered.connect(_on_load_row_mouse_enter.bind(i))
		hit.pressed.connect(_on_load_row_click.bind(i))
		row.add_child(hit)

		var roman := Label.new()
		roman.name = "Roman_%d" % slot_id
		roman.text = ROMAN_NUMERALS[i]
		roman.position = Vector2(188.0, 2.0)
		roman.size = Vector2(48.0, 34.0)
		roman.add_theme_font_override("font", _font_roman)
		roman.add_theme_font_size_override("font_size", 24)
		roman.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(roman)

		var loc := Label.new()
		loc.name = "Location_%d" % slot_id
		loc.position = Vector2(246.0, 0.0)
		loc.size = Vector2(456.0, 36.0)
		loc.clip_text = true
		loc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		loc.add_theme_font_override("font", _font_load_loc)
		loc.add_theme_font_size_override("font_size", 26)
		loc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(loc)

		var meta := Label.new()
		meta.name = "Meta_%d" % slot_id
		meta.position = Vector2(246.0, 35.0)
		meta.size = Vector2(456.0, 25.0)
		meta.clip_text = true
		meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		meta.add_theme_font_override("font", _font_load_meta)
		meta.add_theme_font_size_override("font_size", 18)
		meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(meta)

		var date_lbl := Label.new()
		date_lbl.name = "Date_%d" % slot_id
		date_lbl.position = Vector2(246.0, 60.0)
		date_lbl.size = Vector2(456.0, 23.0)
		date_lbl.clip_text = true
		date_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		date_lbl.add_theme_font_override("font", _font_load_date)
		date_lbl.add_theme_font_size_override("font_size", 16)
		date_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(date_lbl)

		var rest_lbl := Label.new()
		rest_lbl.name = "Rest_%d" % slot_id
		rest_lbl.position = Vector2(246.0, 83.0)
		rest_lbl.size = Vector2(456.0, 22.0)
		rest_lbl.clip_text = true
		rest_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rest_lbl.add_theme_font_override("font", _font_load_date)
		rest_lbl.add_theme_font_size_override("font_size", 15)
		rest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(rest_lbl)

		_load_rows.append({
			"row": row,
			"hit": hit,
			"roman": roman,
			"loc": loc,
			"meta": meta,
			"date": date_lbl,
			"rest": rest_lbl,
			"base_y": 416.0 + i * 116.0,
			"loc_center_y": 18.0,
			"glow_w": 260.0,
		})

	# Clean borderless "返回" row below the 3 records
	_load_back_row = Control.new()
	_load_back_row.name = "LoadBackRow"
	_load_back_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_group.add_child(_load_back_row)

	_load_back_hit = Button.new()
	_load_back_hit.name = "LoadBackHit"
	_load_back_hit.flat = true
	_load_back_hit.focus_mode = Control.FOCUS_NONE
	_load_back_hit.text = ""
	_load_back_hit.position = Vector2(174.0, -4.0)
	_load_back_hit.size = Vector2(180.0, 44.0)
	_load_back_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		_load_back_hit.add_theme_stylebox_override(st, empty_sb)
	_load_back_hit.mouse_entered.connect(_on_load_row_mouse_enter.bind(3))
	_load_back_hit.pressed.connect(_on_load_row_click.bind(3))
	_load_back_row.add_child(_load_back_hit)

	_load_back_label = Label.new()
	_load_back_label.name = "LoadBackLabel"
	_load_back_label.text = "返回"
	_load_back_label.position = Vector2(188.0, 0.0)
	_load_back_label.size = Vector2(150.0, 36.0)
	_load_back_label.add_theme_font_override("font", _font_menu)
	_load_back_label.add_theme_font_size_override("font_size", 24)
	_load_back_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_back_row.add_child(_load_back_label)


func _build_new_slot_panel() -> void:
	_slot_panel = Control.new()
	_slot_panel.name = "NewSlotPanel"
	_slot_panel.size = STAGE_SIZE
	_slot_panel.visible = false
	_slot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_frame.add_child(_slot_panel)

	var bg := PanelContainer.new()
	bg.position = Vector2(118.0, 224.0)
	bg.size = Vector2(564.0, 624.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.031, 0.028, 0.070, 0.88)
	sb.border_color = Color(0.84, 0.76, 0.64, 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 26
	sb.content_margin_bottom = 24
	bg.add_theme_stylebox_override("panel", sb)
	_slot_panel.add_child(bg)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	bg.add_child(col)

	_slot_header = Label.new()
	_slot_header.text = "新的旅程 · 选择槽位"
	_slot_header.add_theme_font_override("font", _font_menu)
	_slot_header.add_theme_font_size_override("font_size", 28)
	_slot_header.add_theme_color_override("font_color", Color("f4ece0"))
	col.add_child(_slot_header)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.85, 0.78, 0.68, 0.18)
	col.add_child(line)

	_slot_buttons.clear()
	for i in range(1, SaveStore.SLOT_COUNT + 1):
		var b := _make_new_slot_button(i)
		col.add_child(b)
		_slot_buttons.append(b)

	# Double-confirmation prompt for overwriting an existing/corrupt slot
	_confirm_box = PanelContainer.new()
	_confirm_box.visible = false
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.08, 0.045, 0.06, 0.96)
	csb.border_color = Color(0.92, 0.74, 0.56, 0.40)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(3)
	csb.content_margin_left = 18
	csb.content_margin_right = 18
	csb.content_margin_top = 14
	csb.content_margin_bottom = 14
	_confirm_box.add_theme_stylebox_override("panel", csb)
	col.add_child(_confirm_box)

	var ccol := VBoxContainer.new()
	ccol.add_theme_constant_override("separation", 10)
	_confirm_box.add_child(ccol)

	_confirm_msg = Label.new()
	_confirm_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_msg.add_theme_font_override("font", _font_small)
	_confirm_msg.add_theme_font_size_override("font_size", 19)
	_confirm_msg.add_theme_color_override("font_color", Color("f7dfc4"))
	ccol.add_child(_confirm_msg)

	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 24)
	ccol.add_child(crow)

	_confirm_no_btn = _make_drawer_button("取消")
	_confirm_no_btn.pressed.connect(_cancel_overwrite)
	_confirm_no_btn.focus_entered.connect(func(): audio.play_move())
	_confirm_no_btn.mouse_entered.connect(func(): _confirm_no_btn.grab_focus())
	crow.add_child(_confirm_no_btn)

	_confirm_yes_btn = _make_drawer_button("确认覆盖")
	_confirm_yes_btn.add_theme_color_override("font_color", Color("f0b79d"))
	_confirm_yes_btn.add_theme_color_override("font_hover_color", Color("ffdcc8"))
	_confirm_yes_btn.add_theme_color_override("font_focus_color", Color("ffdcc8"))
	_confirm_yes_btn.pressed.connect(_confirm_overwrite)
	_confirm_yes_btn.focus_entered.connect(func(): audio.play_move())
	_confirm_yes_btn.mouse_entered.connect(func(): _confirm_yes_btn.grab_focus())
	crow.add_child(_confirm_yes_btn)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)

	_slot_back_btn = _make_drawer_button("返回   Esc")
	_slot_back_btn.pressed.connect(_close_subpanel)
	_slot_back_btn.focus_entered.connect(func(): audio.play_move())
	_slot_back_btn.mouse_entered.connect(func(): _slot_back_btn.grab_focus())
	col.add_child(_slot_back_btn)


func _make_new_slot_button(slot_id: int) -> Button:
	var b := Button.new()
	b.name = "SlotButton_%d" % slot_id
	b.custom_minimum_size = Vector2(490.0, 108.0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_override("font", _font_small)
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", Color("d8d1c7"))
	b.add_theme_color_override("font_hover_color", Color("fff7ea"))
	b.add_theme_color_override("font_focus_color", Color("fff7ea"))
	b.add_theme_color_override("font_pressed_color", Color("ffe7c2"))

	var norm := StyleBoxFlat.new()
	norm.bg_color = Color(0.055, 0.050, 0.105, 0.52)
	norm.border_color = Color(0.84, 0.76, 0.64, 0.12)
	norm.set_border_width_all(1)
	norm.set_corner_radius_all(3)
	norm.content_margin_left = 18
	norm.content_margin_right = 18
	norm.content_margin_top = 12
	norm.content_margin_bottom = 12

	var hi := norm.duplicate() as StyleBoxFlat
	hi.bg_color = Color(0.18, 0.14, 0.16, 0.62)
	hi.border_color = Color(0.96, 0.85, 0.68, 0.45)

	b.add_theme_stylebox_override("normal", norm)
	b.add_theme_stylebox_override("hover", hi)
	b.add_theme_stylebox_override("focus", hi)
	b.add_theme_stylebox_override("pressed", hi)
	b.focus_entered.connect(_on_slot_focused.bind(slot_id))
	b.mouse_entered.connect(func():
		if _mode == UIMode.NEW_SLOTS:
			b.grab_focus()
	)
	b.pressed.connect(_on_slot_pressed.bind(slot_id))
	return b


func _make_drawer_button(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(124.0, 38.0)
	b.add_theme_font_override("font", _font_small)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color("cfc8bf"))
	b.add_theme_color_override("font_hover_color", Color("fff7ea"))
	b.add_theme_color_override("font_focus_color", Color("fff7ea"))
	var empty := StyleBoxEmpty.new()
	var hi := StyleBoxFlat.new()
	hi.bg_color = Color(0.95, 0.86, 0.72, 0.12)
	hi.set_corner_radius_all(3)
	hi.content_margin_left = 10
	hi.content_margin_right = 10
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", hi)
	b.add_theme_stylebox_override("focus", hi)
	b.add_theme_stylebox_override("pressed", hi)
	return b


static func _format_dotted_date(iso: String) -> String:
	if iso.is_empty():
		return "--"
	# "2026-12-23T23:54:10" -> "2026.12.23  23:54"
	var clean := iso.replace("T", " ")
	var date_part := clean.left(10).replace("-", ".")
	var time_part := clean.substr(11, 5) if clean.length() >= 16 else ""
	if time_part.is_empty():
		return date_part
	return "%s  %s" % [date_part, time_part]


func _refresh_main_menu(immediate_basket: bool = false, preserve_action: String = "") -> void:
	for b in _menu_buttons:
		b.queue_free()
	_menu_buttons.clear()
	_menu_actions.clear()
	_menu_enabled.clear()

	var has_valid := _sm().has_any_valid_save()
	var recent_slot := _sm().get_most_recent_valid_slot()

	# Exact menu list & vertical coordinates locked to little_red_candle_05.png / _05_late.png!
	var entries: Array = []
	if has_valid:
		entries.append(["继续旅程", "continue", true])
	entries.append(["新的旅程", "new", true])
	entries.append(["读取存档", "load", has_valid])
	entries.append(["游戏设置", "settings", true])
	entries.append(["离开游戏", "quit", true])

	var base_y := 412.0 if has_valid else 432.0
	var step_y := 72.0 if has_valid else 74.0

	for i in entries.size():
		var item: Array = entries[i]
		var label_txt: String = item[0]
		var act: String = item[1]
		var enabled: bool = item[2]

		var b := Button.new()
		b.name = "MenuBtn_" + act
		b.text = label_txt
		b.flat = true
		b.position = Vector2(204.0, base_y + i * step_y)
		b.size = Vector2(220.0, 48.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
		b.disabled = not enabled

		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, empty)

		b.add_theme_font_override("font", _font_menu)
		b.add_theme_font_size_override("font_size", 28)
		b.add_theme_color_override("font_disabled_color", Color("5e5b5d"))
		b.mouse_entered.connect(_on_main_hover.bind(i))
		b.pressed.connect(_on_main_click.bind(i))
		_main_group.add_child(b)

		_menu_buttons.append(b)
		_menu_actions.append(act)
		_menu_enabled.append(enabled)

	_selected_idx = 0 # Default: "继续旅程" when saves exist, else "新的旅程"
	if not preserve_action.is_empty():
		for i in _menu_actions.size():
			if _menu_actions[i] == preserve_action and _menu_enabled[i]:
				_selected_idx = i
				break
	_update_main_selection_visuals(true)
	_preview_basket_state(_sm().should_show_title_basket(recent_slot), immediate_basket)
	_sync_fade_visuals()


func _preview_basket_state(want_basket: bool, immediate: bool = false) -> void:
	var cur := stage.basket_target_alpha > 0.5
	if immediate or want_basket != cur:
		stage.set_basket_visible(want_basket, immediate)


func _update_main_selection_visuals(snap_glow: bool = false) -> void:
	for i in _menu_buttons.size():
		var b := _menu_buttons[i]
		if not _menu_enabled[i]:
			b.add_theme_color_override("font_color", Color("5e5b5d"))
			b.add_theme_color_override("font_hover_color", Color("5e5b5d"))
			continue
		var is_sel := (i == _selected_idx)
		var col := Color("fff8ec") if is_sel else Color("c7c3bd")
		b.add_theme_color_override("font_color", col)
		b.add_theme_color_override("font_hover_color", Color("fff8ec"))
		b.add_theme_color_override("font_pressed_color", Color("fff8ec"))
	if _selected_idx >= 0 and _selected_idx < _menu_buttons.size():
		var b := _menu_buttons[_selected_idx]
		_glow_y_target = b.position.y + b.size.y * 0.5 - _selected_glow.size.y * 0.5
		if snap_glow:
			_glow_y_current = _glow_y_target
			_selected_glow.position.y = _glow_y_current


func _is_ignition_input_locked() -> bool:
	return stage.sim.mode == CandleSim.Mode.IGNITING and stage.sim.ignite_t < 1.38


func _on_main_hover(idx: int) -> void:
	if _mode != UIMode.MAIN or _transition_locked or _is_ignition_input_locked() or _input_cooldown_frames > 0:
		return
	if idx < 0 or idx >= _menu_enabled.size() or not _menu_enabled[idx]:
		return
	if idx != _selected_idx:
		_selected_idx = idx
		_update_main_selection_visuals(false)
		audio.play_move()


func _on_main_click(idx: int) -> void:
	if _mode != UIMode.MAIN or _transition_locked or _is_ignition_input_locked() or _input_cooldown_frames > 0:
		return
	if idx < 0 or idx >= _menu_enabled.size() or not _menu_enabled[idx]:
		return
	_selected_idx = idx
	_update_main_selection_visuals(false)
	_activate_main_selected()


func _move_main_selection(delta: int) -> void:
	if _menu_buttons.is_empty():
		return
	var n := _menu_buttons.size()
	var next := _selected_idx
	for _step in n:
		next = posmod(next + delta, n)
		if _menu_enabled[next]:
			break
	if next != _selected_idx:
		_selected_idx = next
		_update_main_selection_visuals(false)
		audio.play_move()


func _activate_main_selected() -> void:
	if _transition_locked or _mode != UIMode.MAIN:
		return
	if _selected_idx < 0 or _selected_idx >= _menu_actions.size():
		return
	if not _menu_enabled[_selected_idx]:
		return
	var action := _menu_actions[_selected_idx]
	match action:
		"continue":
			var slot_id := _sm().get_most_recent_valid_slot()
			if slot_id <= 0:
				_show_toast("未找到可继续的有效旅程")
				audio.play_cancel()
				_refresh_main_menu(false)
				return
			audio.play_confirm()
			_begin_load_entrance(slot_id)
		"new":
			audio.play_confirm()
			if not _sm().has_any_occupied_or_corrupt_slot():
				_begin_new_entrance(1)
			else:
				_open_slot_drawer(UIMode.NEW_SLOTS)
		"load":
			audio.play_confirm()
			_open_slot_drawer(UIMode.LOAD_SLOTS)
		"settings":
			audio.play_confirm()
			_open_settings()
		"quit":
			audio.play_confirm()
			get_tree().quit()


# ==============================================================================
# BORDERLESS "读取旅程" VIEW (LOAD_SLOTS) & ISOLATED "新的旅程" DRAWER (NEW_SLOTS)
# ==============================================================================

func _open_slot_drawer(drawer_mode: int) -> void:
	_confirm_box.visible = false
	_pending_overwrite_slot = 0
	_settings_panel.visible = false
	_input_cooldown_frames = 2

	if drawer_mode == UIMode.LOAD_SLOTS:
		_mode = UIMode.LOAD_SLOTS
		_slot_panel.visible = false
		_load_group.visible = true
		_load_transition_target = 1.0
		_load_line_clock = 0.0
		_load_hover_armed = false
		_load_hover_guard_pos = get_viewport().get_mouse_position()
		_hint_label.text = "↑↓ 选择      Enter 载入      Esc 返回"
		_populate_borderless_load_rows()

		# Default focus: most recent loadable slot; if none loadable, focus "返回" safely!
		var recent := _sm().get_most_recent_valid_slot()
		var default_idx := 3
		if recent >= 1 and recent <= SaveStore.SLOT_COUNT and _load_slot_loadable[recent - 1]:
			default_idx = recent - 1
		else:
			for i in SaveStore.SLOT_COUNT:
				if _load_slot_loadable[i]:
					default_idx = i
					break
		# Silent initial focus (no duplicate move SFX on top of confirm!)
		_set_load_focus(default_idx, false, true)
	else:
		_mode = UIMode.NEW_SLOTS
		_load_group.visible = false
		_load_transition = 0.0
		_load_transition_target = 0.0
		_main_group.visible = false
		_slot_panel.visible = true
		_slot_header.text = "新的旅程 · 选择槽位"
		_hint_label.text = "↑↓ 选择槽位      Enter 确认      Esc 返回"
		_populate_slot_buttons()

		var empty := _sm().get_first_empty_slot()
		var focus_slot := empty if empty > 0 else 1
		_slot_buttons[focus_slot - 1].grab_focus()
		_on_slot_focused(focus_slot)


func _populate_borderless_load_rows() -> void:
	_load_slot_infos = _sm().list_slots()
	var y_cursor := 416.0

	for i in SaveStore.SLOT_COUNT:
		var info: Dictionary = _load_slot_infos[i]
		var st := int(info.status)
		var bundle: Dictionary = _load_rows[i]
		var row: Control = bundle["row"]
		var hit: Button = bundle["hit"]
		var roman: Label = bundle["roman"]
		var loc: Label = bundle["loc"]
		var meta: Label = bundle["meta"]
		var date_lbl: Label = bundle["date"]
		var rest_lbl: Label = bundle["rest"]

		row.position = Vector2(0.0, y_cursor)
		bundle["base_y"] = y_cursor

		var is_loadable := (st == SaveStore.SlotStatus.VALID or st == SaveStore.SlotStatus.RECOVERABLE_BACKUP)
		_load_slot_loadable[i] = is_loadable

		var row_h := 40.0
		var gap := 24.0

		match st:
			SaveStore.SlotStatus.VALID:
				var loc_name := str(info.get("location_name", "家门口"))
				var tod := str(info.get("time_of_day_label", "清晨"))
				var pt := SaveStore.format_playtime(float(info.get("playtime_seconds", 0.0)))
				var saved := _format_dotted_date(str(info.get("updated_at_iso", "")))
				var rest_loc := str(info.get("rest_location_name", ""))
				var rest_tod := str(info.get("rest_time_of_day_label", "黄昏"))

				loc.text = loc_name
				loc.add_theme_font_size_override("font_size", 26)
				meta.text = "%s · %s" % [tod, pt]
				meta.visible = true
				date_lbl.text = saved
				date_lbl.visible = true
				if not rest_loc.is_empty():
					rest_lbl.text = "烛台  %s · %s" % [rest_loc, rest_tod]
					rest_lbl.visible = true
					row_h = 108.0
				else:
					rest_lbl.text = ""
					rest_lbl.visible = false
					row_h = 86.0
				gap = 26.0
				hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				var tw := minf(_font_load_loc.get_string_size(loc_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x, 456.0)
				bundle["text_w"] = tw
				bundle["glow_w"] = clampf(tw + 116.0, 210.0, 490.0)
				bundle["loc_center_y"] = 18.0

			SaveStore.SlotStatus.RECOVERABLE_BACKUP:
				var loc_b := str(info.get("location_name", "家门口"))
				var tod_b := str(info.get("time_of_day_label", "清晨"))
				var pt_b := SaveStore.format_playtime(float(info.get("playtime_seconds", 0.0)))
				var saved_b := _format_dotted_date(str(info.get("updated_at_iso", "")))
				var rest_b := str(info.get("rest_location_name", ""))
				var rest_tod_b := str(info.get("rest_time_of_day_label", "黄昏"))

				loc.text = loc_b
				loc.add_theme_font_size_override("font_size", 26)
				meta.text = "%s · %s · 从备份恢复" % [tod_b, pt_b]
				meta.visible = true
				date_lbl.text = saved_b
				date_lbl.visible = true
				if not rest_b.is_empty():
					rest_lbl.text = "烛台  %s · %s" % [rest_b, rest_tod_b]
					rest_lbl.visible = true
					row_h = 108.0
				else:
					rest_lbl.text = ""
					rest_lbl.visible = false
					row_h = 86.0
				gap = 26.0
				hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				var tw_b := minf(_font_load_loc.get_string_size(loc_b, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x, 456.0)
				bundle["text_w"] = tw_b
				bundle["glow_w"] = clampf(tw_b + 116.0, 210.0, 490.0)
				bundle["loc_center_y"] = 18.0

			SaveStore.SlotStatus.EMPTY:
				# Single low-brightness line only!
				loc.text = "尚未启程"
				loc.add_theme_font_size_override("font_size", 22)
				meta.visible = false
				date_lbl.visible = false
				rest_lbl.visible = false
				row_h = 40.0
				gap = 24.0
				hit.mouse_default_cursor_shape = Control.CURSOR_ARROW

			SaveStore.SlotStatus.UNSUPPORTED_VERSION:
				loc.text = "版本不兼容"
				loc.add_theme_font_size_override("font_size", 22)
				meta.text = "存档版本高于当前游戏"
				meta.visible = true
				date_lbl.visible = false
				rest_lbl.visible = false
				row_h = 62.0
				gap = 24.0
				hit.mouse_default_cursor_shape = Control.CURSOR_ARROW

			_:
				loc.text = "记录已损毁"
				loc.add_theme_font_size_override("font_size", 22)
				meta.text = "文件损坏且无可用备份"
				meta.visible = true
				date_lbl.visible = false
				rest_lbl.visible = false
				row_h = 62.0
				gap = 24.0
				hit.mouse_default_cursor_shape = Control.CURSOR_ARROW

		row.size = Vector2(720.0, row_h)
		hit.position = Vector2(174.0, -6.0)
		hit.size = Vector2(536.0, row_h + 12.0)
		roman.position.y = 2.0 if is_loadable else 0.0
		y_cursor += row_h + gap

	_load_back_row.position = Vector2(0.0, minf(y_cursor + 12.0, 848.0))
	_load_back_row.size = Vector2(360.0, 42.0)
	_update_load_visuals(true)


func _set_load_focus(idx: int, play_sfx: bool, snap_glow: bool = false) -> void:
	if idx < 0 or idx > 3:
		return
	if idx < 3 and not _load_slot_loadable[idx]:
		return
	var changed := (idx != _load_focus_idx)
	_load_focus_idx = idx
	_update_load_visuals(snap_glow)
	if play_sfx and changed:
		audio.play_move()
	if idx >= 0 and idx < SaveStore.SLOT_COUNT and _load_slot_loadable[idx]:
		_preview_basket_state(_sm().should_show_title_basket(idx + 1), false)


func _update_load_visuals(snap_glow: bool = false) -> void:
	for i in SaveStore.SLOT_COUNT:
		var info: Dictionary = _load_slot_infos[i] if i < _load_slot_infos.size() else {"status": SaveStore.SlotStatus.EMPTY}
		var st := int(info.get("status", SaveStore.SlotStatus.EMPTY))
		var bundle: Dictionary = _load_rows[i]
		var roman: Label = bundle["roman"]
		var loc: Label = bundle["loc"]
		var meta: Label = bundle["meta"]
		var date_lbl: Label = bundle["date"]
		var rest_lbl: Label = bundle["rest"]
		var is_sel := (_load_focus_idx == i and _load_slot_loadable[i])

		match st:
			SaveStore.SlotStatus.VALID:
				roman.add_theme_color_override("font_color", Color("fff6e6") if is_sel else Color("8b857e"))
				loc.add_theme_color_override("font_color", Color("fff9ee") if is_sel else Color("c9c3bb"))
				meta.add_theme_color_override("font_color", Color("cfc8be") if is_sel else Color("9e9890"))
				date_lbl.add_theme_color_override("font_color", Color("9e9890") if is_sel else Color("7c7770"))
				rest_lbl.add_theme_color_override("font_color", Color("baaa96") if is_sel else Color("8c7f70"))
			SaveStore.SlotStatus.RECOVERABLE_BACKUP:
				roman.add_theme_color_override("font_color", Color("ffeac4") if is_sel else Color("9a8870"))
				loc.add_theme_color_override("font_color", Color("fff6e4") if is_sel else Color("dbc9af"))
				meta.add_theme_color_override("font_color", Color("f0c98e") if is_sel else Color("c9a673"))
				date_lbl.add_theme_color_override("font_color", Color("a79b8b") if is_sel else Color("82796e"))
				rest_lbl.add_theme_color_override("font_color", Color("c0aa8f") if is_sel else Color("918270"))
			SaveStore.SlotStatus.EMPTY:
				roman.add_theme_color_override("font_color", Color("4a474b"))
				loc.add_theme_color_override("font_color", Color("5b575b"))
			_:
				roman.add_theme_color_override("font_color", Color("735554"))
				loc.add_theme_color_override("font_color", Color("9e726d"))
				meta.add_theme_color_override("font_color", Color("765956"))

	var back_sel := (_load_focus_idx == 3)
	_load_back_label.add_theme_color_override("font_color", Color("fff9ee") if back_sel else Color("ada79f"))

	if _load_focus_idx >= 0 and _load_focus_idx < SaveStore.SLOT_COUNT and _load_slot_loadable[_load_focus_idx]:
		var b: Dictionary = _load_rows[_load_focus_idx]
		var tw: float = float(b.get("text_w", 140.0))
		var gw: float = float(b["glow_w"])
		var gh := 60.0
		var gx := 246.0 + tw * 0.5 - gw * 0.5
		var gy: float = float(b["base_y"]) + float(b["loc_center_y"]) - gh * 0.5
		_load_glow_size_tgt = Vector2(gw, gh)
		_load_glow_pos_tgt = Vector2(gx, gy)
	else:
		var gh := 56.0
		var gy := _load_back_row.position.y + 18.0 - gh * 0.5
		_load_glow_size_tgt = Vector2(184.0, gh)
		_load_glow_pos_tgt = Vector2(126.0, gy)

	if snap_glow:
		_load_glow_pos_cur = _load_glow_pos_tgt
		_load_glow_size_cur = _load_glow_size_tgt
		_load_glow.position = _load_glow_pos_cur
		_load_glow.size = _load_glow_size_cur


func _move_load_selection(delta: int) -> void:
	# Strictly skip EMPTY, CORRUPT, and UNSUPPORTED_VERSION slots; cycle across loadable slots + "返回" (idx 3).
	var selectable: Array[int] = []
	for i in SaveStore.SLOT_COUNT:
		if _load_slot_loadable[i]:
			selectable.append(i)
	selectable.append(3) # "返回" is ALWAYS selectable so user can safely exit even when 0 slots are loadable!

	var pos := selectable.find(_load_focus_idx)
	if pos < 0:
		pos = 0
	var next_idx := selectable[posmod(pos + delta, selectable.size())]
	# Disarm static mouse hover until pointer physically moves, preventing key/mouse fighting!
	_load_hover_armed = false
	_load_hover_guard_pos = get_viewport().get_mouse_position()
	_set_load_focus(next_idx, true, false)


func _on_load_row_mouse_enter(idx: int) -> void:
	if _mode != UIMode.LOAD_SLOTS or _transition_locked or _input_cooldown_frames > 0:
		return
	if not _load_hover_armed:
		return
	# Passing over EMPTY / CORRUPT / UNSUPPORTED slots must NEVER highlight, play SFX, or alter basket!
	if idx < 3 and not _load_slot_loadable[idx]:
		return
	if idx != _load_focus_idx:
		_set_load_focus(idx, true, false)


func _on_load_row_click(idx: int) -> void:
	if _mode != UIMode.LOAD_SLOTS or _transition_locked or _input_cooldown_frames > 0:
		return
	if idx == 3:
		_close_subpanel()
		return
	if idx < 0 or idx >= SaveStore.SLOT_COUNT or not _load_slot_loadable[idx]:
		return
	_set_load_focus(idx, false, false)
	_activate_load_selected()


func _activate_load_selected() -> void:
	if _mode != UIMode.LOAD_SLOTS or _transition_locked:
		return
	if _load_focus_idx == 3:
		_close_subpanel()
		return
	if _load_focus_idx < 0 or _load_focus_idx >= SaveStore.SLOT_COUNT:
		return
	if not _load_slot_loadable[_load_focus_idx]:
		return
	_on_slot_pressed(_load_focus_idx + 1)


func _populate_slot_buttons() -> void:
	# Populates ONLY the isolated NEW_SLOTS drawer!
	var slots := _sm().list_slots()
	for i in slots.size():
		var info: Dictionary = slots[i]
		var st := int(info.status)
		var b := _slot_buttons[i]
		var title_line: String = str(SLOT_NAMES[i])
		var detail_line := ""
		var col := Color("d8d1c7")

		match st:
			SaveStore.SlotStatus.EMPTY:
				title_line += "   ·   空槽位"
				detail_line = "可开始一段新的旅程"
				col = Color("d8d1c7")
			SaveStore.SlotStatus.VALID:
				var loc := str(info.get("location_name", "家门口"))
				var tod := str(info.get("time_of_day_label", "清晨"))
				var pt := SaveStore.format_playtime(float(info.get("playtime_seconds", 0.0)))
				var saved := _format_dotted_date(str(info.get("updated_at_iso", "")))
				title_line += "   ·   %s   %s" % [loc, tod]
				detail_line = "%s   ·   %s" % [pt, saved]
				var rest_loc := str(info.get("rest_location_name", ""))
				if not rest_loc.is_empty():
					detail_line += "\n烛台：%s %s" % [rest_loc, str(info.get("rest_time_of_day_label", "黄昏"))]
				col = Color("eae3d8")
			SaveStore.SlotStatus.RECOVERABLE_BACKUP:
				var loc_b := str(info.get("location_name", "家门口"))
				var tod_b := str(info.get("time_of_day_label", "清晨"))
				var pt_b := SaveStore.format_playtime(float(info.get("playtime_seconds", 0.0)))
				var saved_b := _format_dotted_date(str(info.get("updated_at_iso", "")))
				title_line += "   ·   主档损坏（可从备份恢复）"
				detail_line = "%s %s   ·   %s   ·   %s" % [loc_b, tod_b, pt_b, saved_b]
				col = Color("f2cfa0")
			SaveStore.SlotStatus.UNSUPPORTED_VERSION:
				title_line += "   ·   版本不兼容"
				detail_line = str(info.get("error", "存档版本高于当前游戏"))
				col = Color("c98b85")
			_:
				title_line += "   ·   存档已损坏"
				detail_line = str(info.get("error", "文件损坏且无可用备份"))
				col = Color("c98b85")

		b.text = title_line + "\n" + detail_line
		b.add_theme_color_override("font_color", col)


func _on_slot_focused(slot_id: int) -> void:
	if _transition_locked:
		return
	if _mode == UIMode.LOAD_SLOTS:
		var idx := slot_id - 1
		if idx >= 0 and idx < SaveStore.SLOT_COUNT and _load_slot_loadable[idx]:
			_set_load_focus(idx, true, false)
		return
	audio.play_move()
	_preview_basket_state(_sm().should_show_title_basket(slot_id), false)


func _on_slot_pressed(slot_id: int) -> void:
	if _transition_locked:
		return
	var info := _sm().inspect_slot(slot_id)
	var st := int(info.status)

	if _mode == UIMode.NEW_SLOTS:
		if st == SaveStore.SlotStatus.EMPTY:
			audio.play_confirm()
			_begin_new_entrance(slot_id)
		else:
			audio.play_confirm()
			_ask_overwrite_confirm(slot_id, info)
	elif _mode == UIMode.LOAD_SLOTS:
		if st == SaveStore.SlotStatus.VALID or st == SaveStore.SlotStatus.RECOVERABLE_BACKUP:
			audio.play_confirm()
			_begin_load_entrance(slot_id)
		elif st == SaveStore.SlotStatus.EMPTY:
			return
		else:
			audio.play_cancel()
			_show_toast("无法读取：%s" % str(info.get("error", "存档已损坏")))


func _ask_overwrite_confirm(slot_id: int, info: Dictionary) -> void:
	_mode = UIMode.CONFIRM_OVERWRITE
	_pending_overwrite_slot = slot_id
	var st := int(info.status)
	if st == SaveStore.SlotStatus.VALID or st == SaveStore.SlotStatus.RECOVERABLE_BACKUP:
		_confirm_msg.text = "确认覆盖 %s（%s · %s）？\n原有旅程进度将被替换，取消不会改动存档。" % [
			SLOT_NAMES[slot_id - 1],
			str(info.get("location_name", "")),
			SaveStore.format_playtime(float(info.get("playtime_seconds", 0.0))),
		]
	else:
		_confirm_msg.text = "确认清空并覆盖损坏槽位 %s？" % SLOT_NAMES[slot_id - 1]
	_confirm_box.visible = true
	_confirm_no_btn.grab_focus() # Default safely to Cancel!


func _cancel_overwrite() -> void:
	if _mode != UIMode.CONFIRM_OVERWRITE:
		return
	audio.play_cancel()
	var prev_slot := clampi(_pending_overwrite_slot, 1, SaveStore.SLOT_COUNT)
	_pending_overwrite_slot = 0
	_confirm_box.visible = false
	_mode = UIMode.NEW_SLOTS
	_slot_buttons[prev_slot - 1].grab_focus()


func _confirm_overwrite() -> void:
	if _mode != UIMode.CONFIRM_OVERWRITE or _transition_locked:
		return
	var slot_id := _pending_overwrite_slot
	_pending_overwrite_slot = 0
	_confirm_box.visible = false
	if slot_id < 1 or slot_id > SaveStore.SLOT_COUNT:
		_close_subpanel()
		return
	audio.play_confirm()
	_begin_new_entrance(slot_id)


func _open_settings() -> void:
	_mode = UIMode.SETTINGS
	_main_group.visible = false
	_load_group.visible = false
	_load_transition = 0.0
	_load_transition_target = 0.0
	_slot_panel.visible = false
	_settings_panel.visible = true
	_hint_label.text = "↑↓ 选择      ←→ 调节      Enter 切换      Esc 返回"
	_settings_panel.focus_default()


func _close_subpanel() -> void:
	if _transition_locked:
		return
	var prev_mode := _mode
	audio.play_cancel()
	_confirm_box.visible = false
	_pending_overwrite_slot = 0
	_slot_panel.visible = false
	_settings_panel.visible = false
	_main_group.visible = true
	_mode = UIMode.MAIN
	_input_cooldown_frames = 2
	_hint_label.text = "↑↓ 选择      Enter 确认"

	var restore_act := ""
	if prev_mode == UIMode.LOAD_SLOTS:
		restore_act = "load"
		_load_transition_target = 0.0
	elif prev_mode == UIMode.NEW_SLOTS or prev_mode == UIMode.CONFIRM_OVERWRITE:
		restore_act = "new"
		_load_group.visible = false
		_load_transition = 0.0
		_load_transition_target = 0.0
	elif prev_mode == UIMode.SETTINGS:
		restore_act = "settings"
		_load_group.visible = false
		_load_transition = 0.0
		_load_transition_target = 0.0

	_refresh_main_menu(false, restore_act)


# ==============================================================================
# SHARED CANDLE BLOWOUT & PERSISTENT-AUDIO SCENE HANDOFF
# ==============================================================================

func _begin_new_entrance(slot_id: int) -> void:
	if _transition_locked:
		return
	var res := _sm().start_new_journey(slot_id)
	if not res.ok:
		audio.play_cancel()
		_show_toast("创建新旅程失败：%s" % str(res.get("error", "写入错误")))
		return
	_preview_basket_state(false, false)
	_start_shared_blowout(MAIN_SCENE_DEFAULT, false)


func _begin_load_entrance(slot_id: int) -> void:
	if _transition_locked:
		return
	var from_load := (_mode == UIMode.LOAD_SLOTS)
	var res := _sm().load_journey(slot_id, true)
	if not res.ok:
		audio.play_cancel()
		_show_toast("读取存档失败：%s" % str(res.get("error", "存档无效")))
		if from_load:
			_populate_borderless_load_rows()
		else:
			_populate_slot_buttons()
		return
	var target := str(res.data.get("resume", {}).get("scene", MAIN_SCENE_DEFAULT))
	if target.is_empty() or not ResourceLoader.exists(target):
		target = MAIN_SCENE_DEFAULT
	_preview_basket_state(_sm().should_show_title_basket(slot_id), false)
	_start_shared_blowout(target, from_load)


func _start_shared_blowout(scene_path: String, from_load: bool) -> void:
	if _transition_locked:
		return
	_transition_locked = true
	_transition_from_load = from_load
	_entrance_count += 1
	_mode = UIMode.TRANSITIONING
	_target_scene_path = scene_path
	_handoff_waiting = false

	# Keep the active text layer visible so ONLY that view smoothly fades out over 0.0..0.4s (zero menu flash!)
	_slot_panel.visible = false
	_settings_panel.visible = false
	if from_load:
		_main_group.visible = false
		_load_group.visible = true
	else:
		_load_group.visible = false
		_main_group.visible = true

	# Mark staged entry so Dawn amortizes heavy initialization behind the dark curtain!
	_sm().staged_entry_requested = true
	_sm().transition_profile = {
		"confirm_usec": Time.get_ticks_usec(),
		"prewarm_already_done": _prewarm_done_ms >= 0.0,
		"prewarm_ms": _prewarm_done_ms,
		"prewarmed_tex_count": _sm().prewarm_cache.size(),
	}

	if _prewarm_started and _target_scene_path == _prewarm_path:
		_scene_load_requested = true
	else:
		_prewarm_start_usec = Time.get_ticks_usec()
		_scene_load_requested = (ResourceLoader.load_threaded_request(_target_scene_path) == OK)
		if _scene_load_requested and _target_scene_path == _prewarm_path:
			_prewarm_started = true

	stage.sim.trigger_blowout()
	audio.begin_blowout()


func _on_ignite_strike() -> void:
	audio.play_lighter_strike()


func _on_ignite_flame_caught() -> void:
	audio.begin_theme_after_ignite()


func _on_blowout_ready_to_handoff() -> void:
	# Candle & ember are now 100% extinguished (pitch black).
	# Engage protective dark mask while finalizing scene switch; persistent theme keeps playing!
	_handoff_cover.visible = true
	_handoff_waiting = true


func _try_complete_handoff() -> void:
	var packed: PackedScene = null
	if _scene_load_requested:
		var st := ResourceLoader.load_threaded_get_status(_target_scene_path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			if _prewarm_done_ms < 0.0 and _prewarm_start_usec > 0:
				_prewarm_done_ms = float(Time.get_ticks_usec() - _prewarm_start_usec) / 1000.0
				_sm().transition_profile["prewarm_ms"] = _prewarm_done_ms
			packed = ResourceLoader.load_threaded_get(_target_scene_path) as PackedScene
		else:
			_scene_load_requested = false
	if packed == null:
		packed = ResourceLoader.load(_target_scene_path) as PackedScene
	if packed == null:
		_recover_from_handoff_failure("目标场景加载失败：%s" % _target_scene_path)
		return

	_handoff_waiting = false
	# Stop ONLY title-local SFX; persistent TitleAudioBridge theme survives cleanly!
	audio.prepare_for_scene_handoff()
	var t_inst := Time.get_ticks_usec()
	var err := get_tree().change_scene_to_packed(packed)
	_sm().transition_profile["scene_swap_call_ms"] = float(Time.get_ticks_usec() - t_inst) / 1000.0
	if err != OK:
		_recover_from_handoff_failure("场景切换失败 (code %d)" % err)


func _recover_from_handoff_failure(msg: String) -> void:
	_handoff_waiting = false
	_transition_locked = false
	_transition_from_load = false
	_handoff_cover.visible = false
	_mode = UIMode.MAIN
	_load_group.visible = false
	_load_transition = 0.0
	_load_transition_target = 0.0
	_sm().clear_session()
	stage.sim.reset_to_idle()
	audio.recover_after_error()
	_main_group.visible = true
	_main_group.modulate.a = 1.0
	_hint_label.modulate.a = 1.0
	_refresh_main_menu(false)
	_show_toast(msg)


func _show_toast(msg: String, duration: float = 3.8) -> void:
	_toast_label.text = msg
	_toast_timer = duration
	_toast_label.modulate.a = 1.0


func _fit_ui_frame() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var k := minf(vp.x / STAGE_SIZE.x, vp.y / STAGE_SIZE.y)
	_ui_frame.scale = Vector2.ONE * k
	_ui_frame.position = (vp - STAGE_SIZE * k) * 0.5


func _tick_background_prewarm(dt: float) -> void:
	if not _prewarm_started:
		if stage.sim.mode == CandleSim.Mode.IGNITING:
			return
		_prewarm_timer -= dt
		if _prewarm_timer <= 0.0:
			_prewarm_started = true
			if ResourceLoader.exists(_prewarm_path):
				_prewarm_start_usec = Time.get_ticks_usec()
				ResourceLoader.load_threaded_request(_prewarm_path)
				for tex_p in PREWARM_TEXTURES:
					if ResourceLoader.exists(tex_p):
						_prewarm_tex_queue.append(tex_p)
		return

	# Check if dawn.tscn background load finished; once ready, stagger heavy texture pre-warms (4 in-flight)
	if _prewarm_done_ms < 0.0:
		var st := ResourceLoader.load_threaded_get_status(_prewarm_path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_prewarm_done_ms = float(Time.get_ticks_usec() - _prewarm_start_usec) / 1000.0
		return

	# Drain completed texture loads into SaveStore.prewarm_cache
	var still_loading: Array[String] = []
	for p in _prewarm_tex_inflight:
		var tst := ResourceLoader.load_threaded_get_status(p)
		if tst == ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(p)
			if res != null:
				_sm().prewarm_cache.append(res)
		elif tst == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			still_loading.append(p)
	_prewarm_tex_inflight = still_loading

	while _prewarm_tex_inflight.size() < 4 and not _prewarm_tex_queue.is_empty():
		var next_p: String = _prewarm_tex_queue.pop_front()
		if ResourceLoader.load_threaded_request(next_p) == OK:
			_prewarm_tex_inflight.append(next_p)


func _sync_fade_visuals() -> void:
	if _mode == UIMode.TRANSITIONING:
		var fade := stage.sim.ui_fade
		var contract := stage.sim.selection_contract
		_title_label.visible = true
		_title_label.modulate = (Color("8e8984") if _transition_from_load else Color("ece9e4"))
		_title_label.modulate.a = fade
		_hint_label.modulate.a = fade
		_toast_label.modulate.a = minf(_toast_label.modulate.a, fade)
		if _transition_from_load:
			_load_group.visible = fade > 0.002
			_load_group.modulate.a = fade
			_load_glow_mat.set_shader_parameter("strength", fade)
			_load_glow_mat.set_shader_parameter("contract", contract)
			_selected_glow_mat.set_shader_parameter("strength", 0.0)
		else:
			for b in _menu_buttons:
				b.modulate.a = 1.0
			_main_group.visible = fade > 0.002
			_main_group.modulate.a = fade
			_selected_glow_mat.set_shader_parameter("strength", fade)
			_selected_glow_mat.set_shader_parameter("contract", contract)
			_load_glow_mat.set_shader_parameter("strength", 0.0)
		return

	var show_title := (_mode == UIMode.MAIN or _mode == UIMode.LOAD_SLOTS)
	_title_label.visible = show_title

	if stage.sim.mode == CandleSim.Mode.IGNITING:
		var tf := stage.sim.title_fade
		var uf := stage.sim.ui_fade
		_title_label.modulate = Color(1.0, 1.0, 1.0, tf)
		_main_group.visible = true
		_main_group.modulate.a = 1.0
		for b in _menu_buttons:
			b.modulate.a = uf
		_hint_label.modulate.a = uf
		_selected_glow_mat.set_shader_parameter("strength", uf if _mode == UIMode.MAIN else 0.0)
		_selected_glow_mat.set_shader_parameter("contract", 0.0)
		_load_glow_mat.set_shader_parameter("strength", 0.0)
		return

	# Smooth ~0.20s crossfade between MAIN and borderless LOAD_SLOTS (with gentle line-by-line emergence!)
	var t_load := smoothstep(0.0, 1.0, _load_transition)
	var main_a := 1.0 - smoothstep(0.0, 0.72, _load_transition)
	var load_a := smoothstep(0.22, 1.0, _load_transition)

	# Keep "Little Red" visible & gently dim it in LOAD_SLOTS
	var title_col := Color("ece9e4").lerp(Color("8a8580"), t_load)
	_title_label.modulate = Color(title_col.r, title_col.g, title_col.b, 1.0)
	_hint_label.modulate.a = 1.0

	if _mode == UIMode.MAIN or _mode == UIMode.LOAD_SLOTS:
		_main_group.visible = main_a > 0.004
		_main_group.modulate.a = main_a
		for b in _menu_buttons:
			b.modulate.a = 1.0
		_selected_glow_mat.set_shader_parameter("strength", main_a)
		_selected_glow_mat.set_shader_parameter("contract", 0.0)

		_load_group.visible = load_a > 0.004 or _mode == UIMode.LOAD_SLOTS
		_load_group.modulate.a = 1.0
		if _load_group.visible:
			if _mode == UIMode.LOAD_SLOTS:
				# Gentle staggered line-by-line emergence when entering "读取旅程"
				_load_header.modulate.a = smoothstep(0.04, 0.22, _load_line_clock) * load_a
				for i in _load_rows.size():
					var row_node: Control = _load_rows[i]["row"]
					var st_t := 0.08 + i * 0.055
					row_node.modulate.a = smoothstep(st_t, st_t + 0.18, _load_line_clock) * load_a
				_load_back_row.modulate.a = smoothstep(0.24, 0.42, _load_line_clock) * load_a
				var glow_a := smoothstep(0.14, 0.34, _load_line_clock) * load_a
				_load_glow_mat.set_shader_parameter("strength", glow_a)
			else:
				# Smooth reverse fade-out when returning to MAIN
				_load_header.modulate.a = load_a
				for i in _load_rows.size():
					(_load_rows[i]["row"] as Control).modulate.a = load_a
				_load_back_row.modulate.a = load_a
				_load_glow_mat.set_shader_parameter("strength", load_a)
			_load_glow_mat.set_shader_parameter("contract", 0.0)
	else:
		_main_group.visible = false
		_load_group.visible = false
		_selected_glow_mat.set_shader_parameter("strength", 0.0)
		_load_glow_mat.set_shader_parameter("strength", 0.0)


func _process(dt: float) -> void:
	_fit_ui_frame()
	if _input_cooldown_frames > 0:
		_input_cooldown_frames -= 1

	_tick_background_prewarm(dt)

	# Smoothly glide the soft white aura behind the selected menu item
	_glow_y_current = lerpf(_glow_y_current, _glow_y_target, 1.0 - exp(-dt * 16.0))
	_selected_glow.position.y = _glow_y_current

	# Smoothly glide borderless Load aura
	var gl_k := 1.0 - exp(-dt * 16.0)
	_load_glow_pos_cur = _load_glow_pos_cur.lerp(_load_glow_pos_tgt, gl_k)
	_load_glow_size_cur = _load_glow_size_cur.lerp(_load_glow_size_tgt, gl_k)
	_load_glow.position = _load_glow_pos_cur
	_load_glow.size = _load_glow_size_cur

	# ~0.20s smooth crossfade between MAIN and LOAD_SLOTS
	if not is_equal_approx(_load_transition, _load_transition_target):
		_load_transition = move_toward(_load_transition, _load_transition_target, dt / 0.20)
	if _mode == UIMode.LOAD_SLOTS:
		_load_line_clock = minf(_load_line_clock + dt, 1.0)
		if not _load_hover_armed:
			var mp := get_viewport().get_mouse_position()
			if mp.distance_to(_load_hover_guard_pos) >= 3.0:
				_load_hover_armed = true

	_sync_fade_visuals()

	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - dt)
		if _toast_timer < 0.6:
			_toast_label.modulate.a = _toast_timer / 0.6
		else:
			_toast_label.modulate.a = 1.0

	if _handoff_waiting:
		_try_complete_handoff()


func _unhandled_input(event: InputEvent) -> void:
	if _transition_locked or _is_ignition_input_locked():
		if event is InputEventKey or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return

	if _mode == UIMode.LOAD_SLOTS and event is InputEventMouseMotion:
		if not _load_hover_armed and (event as InputEventMouseMotion).position.distance_to(_load_hover_guard_pos) >= 3.0:
			_load_hover_armed = true
		return

	if not (event is InputEventKey) or not event.pressed or event.echo:
		return

	var key: int = event.keycode
	match _mode:
		UIMode.MAIN:
			if key == KEY_UP or key == KEY_W:
				get_viewport().set_input_as_handled()
				_move_main_selection(-1)
			elif key == KEY_DOWN or key == KEY_S:
				get_viewport().set_input_as_handled()
				_move_main_selection(1)
			elif key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
				get_viewport().set_input_as_handled()
				_activate_main_selected()
		UIMode.LOAD_SLOTS:
			if key == KEY_UP or key == KEY_W:
				get_viewport().set_input_as_handled()
				_move_load_selection(-1)
			elif key == KEY_DOWN or key == KEY_S:
				get_viewport().set_input_as_handled()
				_move_load_selection(1)
			elif key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
				get_viewport().set_input_as_handled()
				_activate_load_selected()
			elif key == KEY_ESCAPE or key == KEY_BACKSPACE:
				get_viewport().set_input_as_handled()
				_close_subpanel()
		UIMode.CONFIRM_OVERWRITE:
			if key == KEY_ESCAPE or key == KEY_BACKSPACE:
				get_viewport().set_input_as_handled()
				_cancel_overwrite()
		UIMode.NEW_SLOTS:
			if key == KEY_ESCAPE or key == KEY_BACKSPACE:
				get_viewport().set_input_as_handled()
				_close_subpanel()


# --- Programmatic helpers for automated verification & inspection ---
func set_ui_visible_for_test(vis: bool) -> void:
	_ui_layer.visible = vis


func skip_ignition_for_test() -> void:
	stage.sim.reset_to_idle()
	stage._push_uniforms()
	audio.start_idle_audio()
	_sync_fade_visuals()


func snap_load_transition_for_test() -> void:
	_load_transition = _load_transition_target
	_load_line_clock = 1.0
	_load_glow_pos_cur = _load_glow_pos_tgt
	_load_glow_size_cur = _load_glow_size_tgt
	_load_glow.position = _load_glow_pos_cur
	_load_glow.size = _load_glow_size_cur
	_sync_fade_visuals()


func get_entrance_count() -> int:
	return _entrance_count
