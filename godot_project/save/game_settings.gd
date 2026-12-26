extends Node
## Persistent user settings for audio, display, render quality and performance.
## Applies cleanly to Godot audio buses and DisplayServer (safely skipping window ops in headless).

signal settings_changed
signal quality_changed(low_quality: bool)

const DEFAULT_SETTINGS_PATH := "user://settings.cfg"
const FRAME_RATES: Array[int] = [30, 60, 120]
const DEFAULT_FRAME_RATE := 60
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]

var settings_path: String = DEFAULT_SETTINGS_PATH
var master_volume: float = 1.0
var music_volume: float = 0.85
var sfx_volume: float = 0.90
var fullscreen: bool = false
var resolution_index: int = 0 # 0=1280x720, 1=1600x900, 2=1920x1080
var frame_rate: int = DEFAULT_FRAME_RATE
var low_quality: bool = false
var vsync: bool = true
var show_fps := false
var show_memory := false
var performance_display := preload("res://title/performance_display.gd").new()

var _apply_display_on_boot: bool = false


func _ready() -> void:
	_check_cmdline_override()
	_ensure_buses()
	add_child(performance_display)
	load_settings()
	apply_audio()
	apply_frame_rate()
	apply_quality()
	if _apply_display_on_boot:
		apply_display()
	elif not vsync and DisplayServer.get_name() != "headless":
		# Raising the cap can disable sync without overriding the launch window.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func _check_cmdline_override() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save-root="):
			var root := arg.substr("--save-root=".length()).strip_edges()
			if not root.is_empty():
				if not root.ends_with("/") and not root.ends_with("\\"):
					root += "/"
				settings_path = root + "settings.cfg"


func _ensure_buses() -> void:
	for bus_name in [&"Music", &"SFX", &"Ambience"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")


func load_settings() -> void:
	var cfg := ConfigFile.new()
	frame_rate = DEFAULT_FRAME_RATE
	var err := cfg.load(settings_path)
	low_quality = is_same(cfg.get_value("display", "low_quality", false), true)
	show_fps = is_same(cfg.get_value("display", "show_fps", false), true)
	show_memory = is_same(cfg.get_value("display", "show_memory", false), true)
	performance_display.configure(show_fps, show_memory)
	if err != OK:
		_sync_display_state_from_window()
		return
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.85)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.90)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	resolution_index = clampi(int(cfg.get_value("display", "resolution_index", 0)), 0, RESOLUTIONS.size() - 1)
	var saved_rate: Variant = cfg.get_value("display", "frame_rate", DEFAULT_FRAME_RATE)
	if saved_rate is int and saved_rate in FRAME_RATES:
		frame_rate = saved_rate
	vsync = bool(cfg.get_value("display", "vsync", true))
	_apply_display_on_boot = bool(cfg.get_value("display", "user_customized", false))


func _sync_display_state_from_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	fullscreen = mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	var sz := DisplayServer.window_get_size()
	for i in RESOLUTIONS.size():
		if RESOLUTIONS[i] == sz:
			resolution_index = i
			break


func save_settings(mark_display_custom: bool = false) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "resolution_index", resolution_index)
	cfg.set_value("display", "frame_rate", frame_rate)
	cfg.set_value("display", "low_quality", low_quality)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "show_fps", show_fps)
	cfg.set_value("display", "show_memory", show_memory)
	performance_display.configure(show_fps, show_memory)
	if mark_display_custom:
		cfg.set_value("display", "user_customized", true)
	var parent_dir := settings_path.get_base_dir()
	if not parent_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent_dir))
	var err := cfg.save(settings_path)
	settings_changed.emit()
	return err == OK


func _linear_to_bus_db(v: float) -> float:
	if v <= 0.001:
		return -80.0
	return linear_to_db(clampf(v, 0.001, 1.0))


func apply_audio() -> void:
	_ensure_buses()
	_set_bus_level(&"Master", master_volume)
	_set_bus_level(&"Music", music_volume)
	_set_bus_level(&"SFX", sfx_volume)
	_set_bus_level(&"Ambience", sfx_volume)
	if AudioServer.get_bus_index(&"SFX_Dark") >= 0:
		_set_bus_level(&"SFX_Dark", sfx_volume)
	if AudioServer.get_bus_index(&"SFX_Ambience") >= 0:
		_set_bus_level(&"SFX_Ambience", sfx_volume)


func _set_bus_level(bus_name: StringName, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, _linear_to_bus_db(linear))


func apply_quality() -> void:
	RenderingServer.global_shader_parameter_set(&"low_quality", low_quality)
	quality_changed.emit(low_quality)


func apply_frame_rate() -> void:
	# Only cap rendering. Physics, animation clocks and hit windows keep their timing.
	Engine.max_fps = frame_rate


func cycle_frame_rate(step: int = 1) -> void:
	frame_rate = FRAME_RATES[posmod(FRAME_RATES.find(frame_rate) + step, FRAME_RATES.size())]
	apply_frame_rate()
	# Avoid a hidden lower cap on slower monitors. A subsequent explicit VSync
	# choice still wins, including after restart. Never resize the window here.
	if vsync and DisplayServer.get_name() != "headless":
		var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
		if hz > 0.0 and roundi(hz) < frame_rate:
			vsync = false
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	save_settings()


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var target := RESOLUTIONS[clampi(resolution_index, 0, RESOLUTIONS.size() - 1)]
		DisplayServer.window_set_size(target)
		var scr := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(scr)
		var pos := usable.position + (usable.size - target) / 2
		DisplayServer.window_set_position(pos.max(usable.position))


func get_resolution_label(idx: int = -1) -> String:
	var i := resolution_index if idx < 0 else clampi(idx, 0, RESOLUTIONS.size() - 1)
	var sz := RESOLUTIONS[i]
	return "%d × %d" % [sz.x, sz.y]
