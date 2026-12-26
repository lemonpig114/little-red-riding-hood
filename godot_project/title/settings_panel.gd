extends Control
class_name SettingsPanel
## Clean, understated settings panel shared between Title Screen and In-Game Pause Menu.
## Persists directly via GameSettings autoload.

signal closed
signal hover_moved
signal confirmed

var _font_light: FontVariation
var _rows: Array[Control] = []
var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _btn_window: Button
var _btn_res: Button
var _btn_fps: Button
var _btn_vsync: Button
var _btn_quality: Button
var _btn_show_fps: Button
var _btn_show_memory: Button
var _performance_preview: Label
var _btn_back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_font()
	_build_ui()
	refresh_values()
	visibility_changed.connect(_sync_preview)
	tree_exiting.connect(_set_preview.bind(false))
	_sync_preview()


func _sync_preview() -> void:
	_set_preview(is_visible_in_tree())


func _set_preview(active: bool) -> void:
	var gs := get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.performance_display.set_preview(_performance_preview, active)


func _build_font() -> void:
	var base: Font = load("res://title/fonts/NotoSerifSC-VF.ttf")
	_font_light = FontVariation.new()
	_font_light.base_font = base
	_font_light.variation_opentype = {&"wght": 340}
	_font_light.spacing_glyph = 2
	# Keep unusually tall font metrics from pushing the last rows into the hints.
	var trim := mini(0, floori((40.0 - _font_light.get_height(21)) * 0.5))
	_font_light.spacing_top = trim
	_font_light.spacing_bottom = trim


func _build_ui() -> void:
	var card := PanelContainer.new()
	card.anchor_left = 0.075
	card.anchor_top = 0.18
	card.anchor_right = 0.44
	card.anchor_bottom = 0.84
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.032, 0.078, 0.90)
	sb.border_color = Color(0.84, 0.76, 0.64, 0.22)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 28
	sb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", sb)
	add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var heading := HBoxContainer.new()
	vbox.add_child(heading)
	var header := Label.new()
	header.text = "游戏设置"
	header.add_theme_font_override("font", _font_light)
	header.add_theme_font_size_override("font_size", 28)
	header.add_theme_color_override("font_color", Color("f4ece0"))
	heading.add_child(header)
	_performance_preview = Label.new()
	_performance_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_performance_preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_performance_preview.add_theme_font_override("font", _font_light)
	_performance_preview.add_theme_font_size_override("font_size", 19)
	_performance_preview.add_theme_color_override("font_color", Color("e8c99e"))
	heading.add_child(_performance_preview)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(0.85, 0.78, 0.68, 0.20)
	vbox.add_child(sep)

	_add_slider_row(vbox, "master", "主音量")
	_add_slider_row(vbox, "music", "音乐音量")
	_add_slider_row(vbox, "sfx", "音效音量")

	_btn_window = _add_toggle_row(vbox, "显示模式", _on_toggle_fullscreen)
	_btn_res = _add_toggle_row(vbox, "窗口分辨率", _on_cycle_resolution)
	_btn_fps = _add_toggle_row(vbox, "帧率上限", _on_cycle_frame_rate)
	_btn_fps.gui_input.connect(_on_frame_rate_input)
	_btn_vsync = _add_toggle_row(vbox, "垂直同步", _on_toggle_vsync)
	_btn_quality = _add_toggle_row(vbox, "画质", _on_toggle_quality)
	_btn_show_fps = _add_toggle_row(vbox, "显示 FPS", _on_toggle_meter.bind(&"show_fps"))
	_btn_show_memory = _add_toggle_row(vbox, "显示内存", _on_toggle_meter.bind(&"show_memory"))
	for button in [_btn_quality, _btn_show_fps, _btn_show_memory]:
		button.gui_input.connect(_on_toggle_input.bind(button))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	_btn_back = _make_flat_button("返回   Esc")
	_btn_back.pressed.connect(_on_back_pressed)
	_btn_back.focus_entered.connect(func(): hover_moved.emit())
	_btn_back.mouse_entered.connect(func(): _btn_back.grab_focus())
	vbox.add_child(_btn_back)
	_rows.append(_btn_back)


func _add_slider_row(parent: VBoxContainer, key: String, title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = title
	lbl.custom_minimum_size = Vector2(128, 0)
	lbl.add_theme_font_override("font", _font_light)
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.add_theme_color_override("font_color", Color("d8d1c7"))
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 100.0
	sl.step = 5.0
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(180, 26)
	sl.focus_mode = Control.FOCUS_ALL
	sl.value_changed.connect(_on_slider_changed.bind(key))
	sl.focus_entered.connect(func(): hover_moved.emit())
	row.add_child(sl)
	_sliders[key] = sl
	_rows.append(sl)

	var val := Label.new()
	val.custom_minimum_size = Vector2(56, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_override("font", _font_light)
	val.add_theme_font_size_override("font_size", 19)
	val.add_theme_color_override("font_color", Color("efe3d0"))
	row.add_child(val)
	_value_labels[key] = val


func _add_toggle_row(parent: VBoxContainer, title: String, cb: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = title
	lbl.custom_minimum_size = Vector2(128, 0)
	lbl.add_theme_font_override("font", _font_light)
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.add_theme_color_override("font_color", Color("d8d1c7"))
	row.add_child(lbl)

	var b := _make_flat_button("")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	b.focus_entered.connect(func(): hover_moved.emit())
	b.mouse_entered.connect(func(): b.grab_focus())
	row.add_child(b)
	_rows.append(b)
	return b


func _make_flat_button(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(140, 38)
	b.add_theme_font_override("font", _font_light)
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", Color("cfc9c1"))
	b.add_theme_color_override("font_hover_color", Color("fff6e6"))
	b.add_theme_color_override("font_focus_color", Color("fff6e6"))
	b.add_theme_color_override("font_pressed_color", Color("ffe7c2"))
	var empty := StyleBoxEmpty.new()
	var hi := StyleBoxFlat.new()
	hi.bg_color = Color(0.95, 0.86, 0.72, 0.11)
	hi.set_corner_radius_all(3)
	hi.content_margin_left = 10
	hi.content_margin_right = 10
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", hi)
	b.add_theme_stylebox_override("focus", hi)
	b.add_theme_stylebox_override("pressed", hi)
	return b


func focus_default() -> void:
	refresh_values()
	if not _rows.is_empty():
		_rows[0].grab_focus()


func refresh_values() -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs == null:
		return
	(_sliders["master"] as HSlider).set_value_no_signal(roundf(gs.master_volume * 100.0))
	(_sliders["music"] as HSlider).set_value_no_signal(roundf(gs.music_volume * 100.0))
	(_sliders["sfx"] as HSlider).set_value_no_signal(roundf(gs.sfx_volume * 100.0))
	(_value_labels["master"] as Label).text = "%d%%" % roundi(gs.master_volume * 100.0)
	(_value_labels["music"] as Label).text = "%d%%" % roundi(gs.music_volume * 100.0)
	(_value_labels["sfx"] as Label).text = "%d%%" % roundi(gs.sfx_volume * 100.0)
	_btn_window.text = "全屏" if gs.fullscreen else "窗口"
	_btn_res.text = gs.get_resolution_label() + ("（全屏下自适应）" if gs.fullscreen else "")
	_btn_fps.text = "%d 帧/秒" % gs.frame_rate
	_btn_vsync.text = "开启" if gs.vsync else "关闭"
	_btn_quality.text = "低" if gs.low_quality else "高"
	_btn_show_fps.text = "开启" if gs.show_fps else "关闭"
	_btn_show_memory.text = "开启" if gs.show_memory else "关闭"


func _on_slider_changed(v: float, key: String) -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs == null:
		return
	var lin := clampf(v / 100.0, 0.0, 1.0)
	match key:
		"master": gs.master_volume = lin
		"music": gs.music_volume = lin
		"sfx": gs.sfx_volume = lin
	(_value_labels[key] as Label).text = "%d%%" % roundi(v)
	gs.apply_audio()
	gs.save_settings(false)


func _on_toggle_fullscreen() -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs == null:
		return
	gs.fullscreen = not gs.fullscreen
	gs.apply_display()
	gs.save_settings(true)
	refresh_values()
	confirmed.emit()


func _on_cycle_resolution() -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs == null:
		return
	gs.resolution_index = (gs.resolution_index + 1) % gs.RESOLUTIONS.size()
	if not gs.fullscreen:
		gs.apply_display()
	gs.save_settings(true)
	refresh_values()
	confirmed.emit()


func _on_frame_rate_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_btn_fps.accept_event()
		_on_cycle_frame_rate(-1 if event.is_action_pressed("ui_left") else 1)


func _on_cycle_frame_rate(step: int = 1) -> void:
	var gs := get_node_or_null("/root/GameSettings")
	if gs == null:
		return
	gs.cycle_frame_rate(step)
	refresh_values()
	confirmed.emit()


func _on_toggle_vsync() -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs == null:
		return
	gs.vsync = not gs.vsync
	gs.apply_display()
	gs.save_settings(true)
	refresh_values()
	confirmed.emit()


func _on_toggle_input(event: InputEvent, button: Button) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		button.accept_event()
		button.pressed.emit()


func _on_toggle_quality() -> void:
	var gs := get_node_or_null("/root/GameSettings")
	if gs == null:
		return
	gs.low_quality = not gs.low_quality
	gs.apply_quality()
	gs.save_settings()
	refresh_values()
	confirmed.emit()


func _on_toggle_meter(key: StringName) -> void:
	var gs := get_node_or_null("/root/GameSettings")
	if gs == null:
		return
	gs.set(key, not gs.get(key))
	gs.save_settings()
	refresh_values()
	confirmed.emit()


func _on_back_pressed() -> void:
	confirmed.emit()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_BACKSPACE:
			get_viewport().set_input_as_handled()
			closed.emit()
