extends CanvasLayer
class_name SFXAuditionPanel

## 游戏内实时音效试听与逐一切换面板（右上角可折叠，不遮挡操作区）
## 支持逐一切换：剑呼啸声 / 剑命中声 / 弹刀声 / 脚步与落地 / 冲刺与披风 / 墓室暗夜底噪
## 快捷键：M 展开/收起面板 | P 实机弹刀测试 | [ / ] 切剑呼啸 | , / . 切剑命中 | N 切弹刀

var _sfx: Node = null
var _parry_callback: Callable = Callable()
var _panel: PanelContainer = null
var _toggle_btn: Button = null
var _expanded: bool = true

var _row_labels: Dictionary = {}
var _row_count_labels: Dictionary = {}
var _dark_filter_btn: Button = null
var _reverb_btn: Button = null
var _save_btn: Button = null
var _save_flash_timer: float = 0.0


func setup(sfx_manager: Node, on_parry_test: Callable = Callable()) -> void:
	_sfx = sfx_manager
	_parry_callback = on_parry_test
	layer = 55
	_build_ui()
	refresh()


func _process(delta: float) -> void:
	if _save_flash_timer > 0.0:
		_save_flash_timer = maxf(_save_flash_timer - delta / maxf(Engine.time_scale, 0.05), 0.0)
		if _save_flash_timer <= 0.0 and _save_btn != null:
			_save_btn.text = "保存当前方案"
			_save_btn.modulate = Color(0.86, 0.94, 1.0, 1.0)


func _build_ui() -> void:
	# 右上角锚点容器，保证在任意窗口比例下都贴靠右上角
	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	anchor.offset_left = -560.0
	anchor.offset_top = 14.0
	anchor.offset_right = -18.0
	anchor.offset_bottom = 440.0
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 6)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(root_vbox)

	# 顶部折叠条
	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	top_bar.add_theme_constant_override("separation", 6)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(top_bar)

	var parry_quick := Button.new()
	parry_quick.text = "弹刀测试 [P]"
	parry_quick.custom_minimum_size = Vector2(118.0, 30.0)
	parry_quick.focus_mode = Control.FOCUS_NONE
	parry_quick.modulate = Color(1.0, 0.84, 0.56, 1.0)
	parry_quick.pressed.connect(_trigger_parry_test)
	top_bar.add_child(parry_quick)

	_toggle_btn = Button.new()
	_toggle_btn.text = "收起音效试听面板 [M]"
	_toggle_btn.custom_minimum_size = Vector2(174.0, 30.0)
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.pressed.connect(toggle_panel)
	top_bar.add_child(_toggle_btn)

	# 主面板
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.065, 0.09, 0.84)
	sb.border_color = Color(0.55, 0.22, 0.28, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	_panel.add_theme_stylebox_override("panel", sb)
	root_vbox.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "暗黑音效试听台  (边打木桩边切换 · 快捷键: [ ]呼啸  , .命中  N弹刀  P试弹)"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.95, 0.78, 0.80, 0.95))
	vbox.add_child(title)

	var cat_ids: Array[String] = ["whoosh", "hit", "parry", "footstep", "dash", "ambience"]
	if _sfx != null and _sfx.has_method("get_category_ids"):
		cat_ids = _sfx.get_category_ids()

	for cid in cat_ids:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		vbox.add_child(row)

		var name_lbl := Label.new()
		name_lbl.custom_minimum_size = Vector2(88.0, 26.0)
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", Color(0.86, 0.89, 0.96, 0.96))
		name_lbl.text = _sfx.get_category_title(cid) if (_sfx and _sfx.has_method("get_category_title")) else cid
		row.add_child(name_lbl)

		var prev_btn := Button.new()
		prev_btn.text = "<"
		prev_btn.custom_minimum_size = Vector2(28.0, 26.0)
		prev_btn.focus_mode = Control.FOCUS_NONE
		prev_btn.pressed.connect(func() -> void: _cycle(cid, -1))
		row.add_child(prev_btn)

		var val_lbl := Label.new()
		val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val_lbl.custom_minimum_size = Vector2(238.0, 26.0)
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val_lbl.clip_text = true
		val_lbl.add_theme_font_size_override("font_size", 13)
		val_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.82, 0.98))
		row.add_child(val_lbl)
		_row_labels[cid] = val_lbl

		var cnt_lbl := Label.new()
		cnt_lbl.custom_minimum_size = Vector2(40.0, 26.0)
		cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cnt_lbl.add_theme_font_size_override("font_size", 12)
		cnt_lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84, 0.9))
		row.add_child(cnt_lbl)
		_row_count_labels[cid] = cnt_lbl

		var next_btn := Button.new()
		next_btn.text = ">"
		next_btn.custom_minimum_size = Vector2(28.0, 26.0)
		next_btn.focus_mode = Control.FOCUS_NONE
		next_btn.pressed.connect(func() -> void: _cycle(cid, 1))
		row.add_child(next_btn)

		var play_btn := Button.new()
		play_btn.text = "试听"
		play_btn.custom_minimum_size = Vector2(52.0, 26.0)
		play_btn.focus_mode = Control.FOCUS_NONE
		play_btn.pressed.connect(func() -> void: _preview(cid))
		row.add_child(play_btn)

	# 底排：暗沉滤镜 / 哥特石室混响 / 保存当前方案
	var sep := HSeparator.new()
	vbox.add_child(sep)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vbox.add_child(foot)

	_dark_filter_btn = Button.new()
	_dark_filter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dark_filter_btn.custom_minimum_size = Vector2(0.0, 28.0)
	_dark_filter_btn.focus_mode = Control.FOCUS_NONE
	_dark_filter_btn.pressed.connect(_on_toggle_dark_filter)
	foot.add_child(_dark_filter_btn)

	_reverb_btn = Button.new()
	_reverb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reverb_btn.custom_minimum_size = Vector2(0.0, 28.0)
	_reverb_btn.focus_mode = Control.FOCUS_NONE
	_reverb_btn.pressed.connect(_on_toggle_reverb)
	foot.add_child(_reverb_btn)

	_save_btn = Button.new()
	_save_btn.text = "保存当前方案"
	_save_btn.custom_minimum_size = Vector2(114.0, 28.0)
	_save_btn.focus_mode = Control.FOCUS_NONE
	_save_btn.modulate = Color(0.86, 0.94, 1.0, 1.0)
	_save_btn.pressed.connect(_on_save_selection)
	foot.add_child(_save_btn)


func toggle_panel() -> void:
	_expanded = not _expanded
	if _panel != null:
		_panel.visible = _expanded
	if _toggle_btn != null:
		_toggle_btn.text = "收起音效试听面板 [M]" if _expanded else "展开音效试听面板 [M]"


func _cycle(cid: String, step: int) -> void:
	if _sfx != null and _sfx.has_method("cycle_category"):
		_sfx.cycle_category(cid, step, true)
	refresh()


func _preview(cid: String) -> void:
	if cid == "parry":
		_trigger_parry_test()
		return
	if _sfx != null and _sfx.has_method("preview_category"):
		_sfx.preview_category(cid)


func _trigger_parry_test() -> void:
	if _parry_callback.is_valid():
		_parry_callback.call()
	elif _sfx != null and _sfx.has_method("preview_category"):
		_sfx.preview_category("parry")


func _on_toggle_dark_filter() -> void:
	if _sfx != null and _sfx.has_method("toggle_dark_filter"):
		_sfx.toggle_dark_filter()
	refresh()


func _on_toggle_reverb() -> void:
	if _sfx != null and _sfx.has_method("toggle_reverb"):
		_sfx.toggle_reverb()
	refresh()


func _on_save_selection() -> void:
	if _sfx != null and _sfx.has_method("save_selection"):
		_sfx.save_selection()
	if _save_btn != null:
		_save_btn.text = "已保存方案!"
		_save_btn.modulate = Color(0.62, 1.0, 0.72, 1.0)
		_save_flash_timer = 1.8


func cycle_shortcut(cid: String, step: int = 1) -> void:
	_cycle(cid, step)


func refresh() -> void:
	if _sfx == null:
		return
	for cid in _row_labels.keys():
		var lbl: Label = _row_labels[cid]
		if _sfx.has_method("get_current_label"):
			lbl.text = _sfx.get_current_label(cid)
		var cnt: Label = _row_count_labels.get(cid, null)
		if cnt != null and _sfx.has_method("get_category_progress_text"):
			cnt.text = _sfx.get_category_progress_text(cid)
	if _dark_filter_btn != null and _sfx.has_method("is_dark_filter_enabled"):
		var on: bool = _sfx.is_dark_filter_enabled()
		_dark_filter_btn.text = "低沉不刺耳滤镜: 开" if on else "低沉不刺耳滤镜: 关(原声)"
		_dark_filter_btn.modulate = Color(0.74, 0.94, 0.82, 1.0) if on else Color(0.95, 0.78, 0.72, 1.0)
	if _reverb_btn != null and _sfx.has_method("is_reverb_enabled"):
		var rv: bool = _sfx.is_reverb_enabled()
		_reverb_btn.text = "哥特石室微混响: 开" if rv else "哥特石室微混响: 关"
		_reverb_btn.modulate = Color(0.78, 0.88, 1.0, 1.0) if rv else Color(0.84, 0.84, 0.88, 0.85)
