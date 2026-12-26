extends CanvasLayer
class_name PauseMenu
## Clean in-game pause menu (ESC) supporting Resume, Save Now, Settings, Return to Title, and Quit.
## Properly saves safe resume position & time before returning to title or quitting.

signal resume_requested
signal save_requested
signal return_to_title_requested
signal quit_requested

var _dim: ColorRect
var _card: PanelContainer
var _settings: SettingsPanel
var _buttons: Array[Button] = []
var _status_label: Label
var _font: FontVariation


func _ready() -> void:
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var base: Font = load("res://title/fonts/NotoSerifSC-VF.ttf")
	_font = FontVariation.new()
	_font.base_font = base
	_font.variation_opentype = {&"wght": 340}
	_font.spacing_glyph = 3

	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.02, 0.055, 0.72)
	add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(360, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.036, 0.032, 0.075, 0.94)
	sb.border_color = Color(0.86, 0.78, 0.66, 0.24)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 30
	sb.content_margin_bottom = 28
	_card.add_theme_stylebox_override("panel", sb)
	center.add_child(_card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_card.add_child(col)

	var header := Label.new()
	header.text = "暂 停"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_override("font", _font)
	header.add_theme_font_size_override("font_size", 30)
	header.add_theme_color_override("font_color", Color("f4ece0"))
	col.add_child(header)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(0.86, 0.78, 0.66, 0.20)
	col.add_child(sep)

	var items := [
		["继续游玩", func(): close_menu()],
		["保存当前进度", func(): save_requested.emit()],
		["游戏设置", func(): _open_settings()],
		["返回主界面", func(): return_to_title_requested.emit()],
		["离开游戏", func(): quit_requested.emit()],
	]
	for item in items:
		var b := _make_btn(item[0], item[1])
		col.add_child(b)
		_buttons.append(b)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_override("font", _font)
	_status_label.add_theme_font_size_override("font_size", 17)
	_status_label.add_theme_color_override("font_color", Color("e8c99e"))
	col.add_child(_status_label)

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_close_settings)
	_dim.add_child(_settings)


func _make_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(260, 44)
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color("d4cec6"))
	b.add_theme_color_override("font_hover_color", Color("fff8ec"))
	b.add_theme_color_override("font_focus_color", Color("fff8ec"))
	var empty := StyleBoxEmpty.new()
	var hi := StyleBoxFlat.new()
	hi.bg_color = Color(0.96, 0.86, 0.72, 0.13)
	hi.set_corner_radius_all(3)
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", hi)
	b.add_theme_stylebox_override("focus", hi)
	b.add_theme_stylebox_override("pressed", hi)
	b.mouse_entered.connect(func(): b.grab_focus())
	b.pressed.connect(cb)
	return b


func open_menu() -> void:
	if visible:
		return
	visible = true
	_card.visible = true
	_settings.visible = false
	_status_label.text = ""
	get_tree().paused = true
	if not _buttons.is_empty():
		_buttons[0].grab_focus()


func close_menu() -> void:
	if not visible:
		return
	visible = false
	_settings.visible = false
	get_tree().paused = false
	resume_requested.emit()


func set_status(msg: String) -> void:
	_status_label.text = msg


func _open_settings() -> void:
	_card.visible = false
	_settings.visible = true
	_settings.focus_default()


func _close_settings() -> void:
	_settings.visible = false
	_card.visible = true
	if _buttons.size() >= 3:
		_buttons[2].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _settings.visible:
			_close_settings()
		else:
			close_menu()
