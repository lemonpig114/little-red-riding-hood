extends CanvasLayer
## One clock for the in-game readout and the shared settings preview.

var _overlay := Label.new()
var _preview: Label
var _timer := Timer.new()
var _show_fps := false
var _show_memory := false


func _ready() -> void:
	name = "PerformanceDisplay"
	layer = 90 # Above PauseMenu.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_overlay.add_theme_font_override("font", preload("res://title/fonts/NotoSerifSC-VF.ttf"))
	_overlay.add_theme_font_size_override("font_size", 20)
	_overlay.add_theme_color_override("font_color", Color("fff0d8"))
	_overlay.add_theme_color_override("font_outline_color", Color("09141ed9"))
	_overlay.add_theme_constant_override("outline_size", 5)
	add_child(_overlay)
	_overlay.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_overlay.offset_left = -520
	_overlay.offset_right = -24
	_overlay.offset_top = 10
	_timer.wait_time = 0.5
	_timer.ignore_time_scale = true
	_timer.timeout.connect(_refresh)
	add_child(_timer)
	_sync()


func configure(fps: bool, memory: bool) -> void:
	if _show_fps == fps and _show_memory == memory:
		return
	_show_fps = fps
	_show_memory = memory
	_sync()


func set_preview(label: Label, active: bool) -> void:
	if not active and _preview != label:
		return
	_preview = label if active else null
	_sync()


func _sync() -> void:
	_overlay.visible = _preview == null and (_show_fps or _show_memory)
	if not _overlay.visible and _preview == null:
		_timer.stop()
		return
	_refresh()
	if _timer.is_stopped():
		_timer.start()


func _refresh() -> void:
	var parts := PackedStringArray()
	if _preview or _show_fps:
		var fps := Engine.get_frames_per_second()
		parts.append("%d FPS" % roundi(fps) if fps > 0.0 else "— FPS")
	if _preview or _show_memory:
		# Godot tracks its own allocator, not the working set or system RAM.
		var bytes := OS.get_static_memory_usage()
		var amount := "%.1f MiB" % (bytes / 1048576.0) if bytes > 0 else "不可用"
		parts.append("引擎内存 " + amount)
	var target := _preview if _preview else _overlay
	target.text = "    ·    ".join(parts)
