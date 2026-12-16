extends CanvasLayer
class_name PlayerDebugHUD

## 角色左上角单排精简测试工具栏与调试快捷键控制器（从 player.gd 拆出，保持主控制器纯粹）

const BLOOD_FX_SCRIPT := preload("res://scripts/blood_fx_manager.gd")

var _player: Node = null
var _hud_label: Label = null
var _slow_mo_btn: Button = null
var _zoom_reset_btn: Button = null
var _blood_burst_btn: Button = null
var _blood_shader_btn: Button = null
var _slash_style_btn: Button = null

var _legacy_blood_burst: bool = false
var _legacy_blood_shader: bool = false


func setup(player: Node) -> void:
	_player = player
	layer = 50

	_hud_label = Label.new()
	_hud_label.position = Vector2(24.0, 14.0)
	_hud_label.add_theme_font_size_override("font_size", 17)
	_hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_hud_label.add_theme_constant_override("shadow_offset_x", 1)
	_hud_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_hud_label)

	_slow_mo_btn = Button.new()
	_slow_mo_btn.position = Vector2(24.0, 44.0)
	_slow_mo_btn.custom_minimum_size = Vector2(178.0, 32.0)
	_slow_mo_btn.focus_mode = Control.FOCUS_NONE
	_slow_mo_btn.pressed.connect(_on_cycle_slow_mo)
	add_child(_slow_mo_btn)

	var zoom_out_btn := Button.new()
	zoom_out_btn.position = Vector2(210.0, 44.0)
	zoom_out_btn.custom_minimum_size = Vector2(34.0, 32.0)
	zoom_out_btn.focus_mode = Control.FOCUS_NONE
	zoom_out_btn.text = "-"
	zoom_out_btn.pressed.connect(func() -> void: _player._adjust_camera_zoom(-_player.CAM_ZOOM_STEP))
	add_child(zoom_out_btn)

	_zoom_reset_btn = Button.new()
	_zoom_reset_btn.position = Vector2(248.0, 44.0)
	_zoom_reset_btn.custom_minimum_size = Vector2(118.0, 32.0)
	_zoom_reset_btn.focus_mode = Control.FOCUS_NONE
	_zoom_reset_btn.pressed.connect(func() -> void: _player._reset_camera_zoom())
	add_child(_zoom_reset_btn)

	var zoom_in_btn := Button.new()
	zoom_in_btn.position = Vector2(370.0, 44.0)
	zoom_in_btn.custom_minimum_size = Vector2(34.0, 32.0)
	zoom_in_btn.focus_mode = Control.FOCUS_NONE
	zoom_in_btn.text = "+"
	zoom_in_btn.pressed.connect(func() -> void: _player._adjust_camera_zoom(_player.CAM_ZOOM_STEP))
	add_child(zoom_in_btn)

	_blood_burst_btn = Button.new()
	_blood_burst_btn.position = Vector2(416.0, 44.0)
	_blood_burst_btn.custom_minimum_size = Vector2(220.0, 32.0)
	_blood_burst_btn.focus_mode = Control.FOCUS_NONE
	_blood_burst_btn.pressed.connect(_toggle_blood_burst_mode)
	add_child(_blood_burst_btn)

	_blood_shader_btn = Button.new()
	_blood_shader_btn.position = Vector2(644.0, 44.0)
	_blood_shader_btn.custom_minimum_size = Vector2(236.0, 32.0)
	_blood_shader_btn.focus_mode = Control.FOCUS_NONE
	_blood_shader_btn.pressed.connect(_toggle_blood_shader_mode)
	add_child(_blood_shader_btn)

	_slash_style_btn = Button.new()
	_slash_style_btn.position = Vector2(888.0, 44.0)
	_slash_style_btn.custom_minimum_size = Vector2(190.0, 32.0)
	_slash_style_btn.focus_mode = Control.FOCUS_NONE
	_slash_style_btn.pressed.connect(_on_toggle_slash_style)
	add_child(_slash_style_btn)

	BLOOD_FX_SCRIPT.sync_style_mode(get_tree(), 2)
	BLOOD_FX_SCRIPT.sync_legacy_burst(_legacy_blood_burst)
	BLOOD_FX_SCRIPT.sync_legacy_shader(get_tree(), _legacy_blood_shader)
	refresh()


func _input(event: InputEvent) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if event is InputEventKey and event.pressed:
		var k: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if not event.echo and (k == KEY_T or k == KEY_TAB or k == KEY_Q or (InputMap.has_action("slow_mo") and event.is_action_pressed("slow_mo"))):
			_on_cycle_slow_mo()
		elif k == KEY_EQUAL or k == KEY_KP_ADD:
			_player._adjust_camera_zoom(_player.CAM_ZOOM_STEP)
		elif k == KEY_MINUS or k == KEY_KP_SUBTRACT:
			_player._adjust_camera_zoom(-_player.CAM_ZOOM_STEP)
		elif not event.echo and (k == KEY_0 or k == KEY_KP_0):
			_player._reset_camera_zoom()
		elif not event.echo and k == KEY_G:
			_on_toggle_slash_style()
		elif not event.echo and k == KEY_B:
			_toggle_blood_burst_mode()
		elif not event.echo and k == KEY_V:
			_toggle_blood_shader_mode()
		elif not event.echo and (k == KEY_U or k == KEY_F):
			_player.trigger_quick_charged_finisher()
		elif not event.echo and k == KEY_P:
			_player._trigger_parry_test()
		elif not event.echo and k == KEY_M:
			if _player._sfx_panel and _player._sfx_panel.has_method("toggle_panel"):
				_player._sfx_panel.toggle_panel()
		elif not event.echo and k == KEY_BRACKETLEFT:
			if _player._sfx_panel and _player._sfx_panel.has_method("cycle_shortcut"):
				_player._sfx_panel.cycle_shortcut("whoosh", -1)
		elif not event.echo and k == KEY_BRACKETRIGHT:
			if _player._sfx_panel and _player._sfx_panel.has_method("cycle_shortcut"):
				_player._sfx_panel.cycle_shortcut("whoosh", 1)
		elif not event.echo and k == KEY_COMMA:
			if _player._sfx_panel and _player._sfx_panel.has_method("cycle_shortcut"):
				_player._sfx_panel.cycle_shortcut("hit", -1)
		elif not event.echo and k == KEY_PERIOD:
			if _player._sfx_panel and _player._sfx_panel.has_method("cycle_shortcut"):
				_player._sfx_panel.cycle_shortcut("hit", 1)
		elif not event.echo and k == KEY_N:
			if _player._sfx_panel and _player._sfx_panel.has_method("cycle_shortcut"):
				_player._sfx_panel.cycle_shortcut("parry", 1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_player._adjust_camera_zoom(_player.CAM_ZOOM_STEP)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_player._adjust_camera_zoom(-_player.CAM_ZOOM_STEP)


func _on_cycle_slow_mo() -> void:
	_player._cycle_slow_mo()
	refresh()


func _on_toggle_slash_style() -> void:
	_player._toggle_slash_style()
	refresh()


func _toggle_blood_burst_mode() -> void:
	_legacy_blood_burst = not _legacy_blood_burst
	BLOOD_FX_SCRIPT.sync_legacy_burst(_legacy_blood_burst)
	refresh()


func _toggle_blood_shader_mode() -> void:
	_legacy_blood_shader = not _legacy_blood_shader
	BLOOD_FX_SCRIPT.sync_legacy_shader(get_tree(), _legacy_blood_shader)
	refresh()


func refresh() -> void:
	if _player == null:
		return
	var idx: int = _player._slow_mo_index
	var s: float = _player.SLOW_MO_SCALES[idx]
	var speed_txt := "1.0x (正常)" if idx == 0 else ("%.2fx (慢放中)" % s)
	if _hud_label:
		_hud_label.text = "移动: A/D  跳: Space/W  挥剑: J/左键  蓄力大斩: 长按J或U/F  冲刺斩: 冲刺+J  慢放: T  爆血对比: B(贴图) / V(Shader)"
		_hud_label.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92, 0.82))
	if _slow_mo_btn:
		_slow_mo_btn.text = "慢放速度[T]: %s" % speed_txt
		_slow_mo_btn.modulate = Color(1.0, 0.55, 0.60, 1.0) if idx > 0 else Color(0.9, 0.92, 0.96, 0.9)
	if _zoom_reset_btn:
		var target_z: float = _player._cam_target_zoom
		var default_z: float = _player._cam_default_zoom
		_zoom_reset_btn.text = "镜头: %.2fx" % target_z
		var is_custom := absf(target_z - default_z) > 0.01
		_zoom_reset_btn.modulate = Color(0.75, 0.92, 1.0, 1.0) if is_custom else Color(0.9, 0.92, 0.96, 0.9)
	if _blood_burst_btn:
		_blood_burst_btn.text = "爆血图[B]: 旧原版锐刺" if _legacy_blood_burst else "爆血图[B]: 新水彩锐溅"
		_blood_burst_btn.modulate = Color(1.0, 0.72, 0.56, 1.0) if _legacy_blood_burst else Color(1.0, 0.56, 0.66, 1.0)
	if _slash_style_btn:
		var violet: bool = _player._violet_slash
		_slash_style_btn.text = "剑光 [G]  " + ("绯紫残月" if violet else "虹彩折射")
		_slash_style_btn.modulate = Color("e3b8ff" if violet else "c5edff")
	if _blood_shader_btn:
		_blood_shader_btn.text = "血Shader[V]: 旧三阶扁平" if _legacy_blood_shader else "血Shader[V]: 新水彩保真"
		_blood_shader_btn.modulate = Color(1.0, 0.78, 0.48, 1.0) if _legacy_blood_shader else Color(0.75, 0.92, 1.0, 1.0)
