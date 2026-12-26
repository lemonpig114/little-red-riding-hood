extends SceneTree
## --path godot_project --headless --script ../tools/fps_settings_check.gd -- --save-root=user://fps_settings_check/

const TEST_ROOT := "user://fps_settings_check/"
const Settings := preload("res://save/game_settings.gd")

var errors := 0
var quality_events: Array[bool] = []


func _record_quality(low: bool) -> void:
	quality_events.append(low)


func _verify_quality(panel: SettingsPanel, low: bool, fps: int) -> void:
	var gs := root.get_node("GameSettings")
	_check(gs.low_quality == low and panel._btn_quality.text == ("低" if low else "高"), "Wrong quality")
	_check(not quality_events.is_empty() and quality_events.back() == low, "Quality change did not reach listeners")
	var cfg := ConfigFile.new()
	_check(cfg.load(gs.settings_path) == OK and is_same(cfg.get_value("display", "low_quality", null), low),
			"Quality setting was not saved")
	_verify(panel, fps)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)


func _click(button: Button) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.pressed = down
		root.push_input(event, true)


func _verify(panel: SettingsPanel, fps: int) -> void:
	var gs := root.get_node("GameSettings")
	_check(Engine.max_fps == fps and gs.frame_rate == fps, "Wrong applied cap, expected %d" % fps)
	_check(panel._btn_fps.text == "%d 帧/秒" % fps, "Wrong label for %d" % fps)
	var cfg := ConfigFile.new()
	_check(cfg.load(gs.settings_path) == OK and cfg.get_value("display", "frame_rate", 0) == fps,
			"Frame rate %d did not persist" % fps)
	_check(is_equal_approx(cfg.get_value("audio", "music_volume", 0.0), 0.35), "Music setting lost")
	_check(not cfg.get_value("display", "user_customized", false), "Cap changed the startup window")


func _check_layout(panel: SettingsPanel) -> void:
	var bottom := 0.0
	var preview := panel._performance_preview
	_check(panel.get_global_rect().encloses(preview.get_global_rect()), "Preview outside settings")
	_check("FPS" in preview.text and "引擎内存" in preview.text, "Missing performance preview")
	_check(not root.get_node("GameSettings").performance_display._overlay.visible, "Duplicate preview")
	for row in panel._rows:
		var rect := row.get_global_rect()
		_check(panel.get_global_rect().encloses(rect) and rect.position.y >= bottom,
				"Clipped settings row %s in %s after y=%f" % [rect, panel.get_global_rect(), bottom])
		bottom = rect.end.y


func _check_overlay(fps: bool, memory: bool) -> void:
	var display = root.get_node("GameSettings").performance_display
	var label: Label = display._overlay
	_check(label.visible == (fps or memory), "Unexpected performance overlay visibility")
	_check(display._timer.is_stopped() == (not fps and not memory), "Incorrect sampling state")
	if label.visible:
		_check(("FPS" in label.text) == fps and ("引擎内存" in label.text) == memory, "Wrong readout: " + label.text)
		if memory:
			var units := "MiB" if OS.get_static_memory_usage() > 0 else "不可用"
			_check(units in label.text, "Missing memory units or unavailable state")


func _run() -> void:
	if not ("--save-root=" + TEST_ROOT) in OS.get_cmdline_user_args():
		push_error("Required: -- --save-root=" + TEST_ROOT)
		quit(1)
		return
	var gs := root.get_node_or_null("GameSettings")
	if gs == null:
		gs = Settings.new()
		gs.name = "GameSettings"
		root.add_child(gs)
	if gs.settings_path != TEST_ROOT + "settings.cfg":
		push_error("Refusing to use non-test settings")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_ROOT))
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", 0.35)
	_check(cfg.save(gs.settings_path) == OK, "Could not create legacy config")
	gs.quality_changed.connect(_record_quality)
	gs.low_quality = true
	gs.load_settings()
	gs.apply_frame_rate()
	gs.apply_quality()
	_check(not gs.low_quality and quality_events == [false], "Legacy settings should default to high quality")
	_check(gs.frame_rate == 60 and Engine.max_fps == 60, "Missing frame rate should default to 60")
	_check(not gs.show_fps and not gs.show_memory, "Legacy settings should default to no overlay")
	_check_overlay(false, false)
	var ticks := Engine.physics_ticks_per_second
	var title: TitleScreen = preload("res://title/title_screen.tscn").instantiate()
	# This test frees the title before starting a game, including after
	# --capture. Avoid quitting mid-load of the full Act I scene.
	title._prewarm_timer = INF
	root.add_child(title)
	title.stage.sim.reset_to_idle()
	title._open_settings()
	await process_frame
	await process_frame
	var panel := title._settings_panel
	_check_layout(panel)
	for i in 5:
		_key(KEY_DOWN)
	_check(panel._btn_fps.has_focus(), "Down navigation did not reach the frame rate")
	_key(KEY_RIGHT)
	_verify(panel, 120)
	if DisplayServer.get_name() != "headless":
		if "--capture" in OS.get_cmdline_user_args():
			# Wait for a complete FPS measurement before capturing the readout.
			await create_timer(1.6, true, false, true).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(TEST_ROOT + "title.png")
		var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
		print("Display Hz: ", hz, " / 120 FPS VSync: ", gs.vsync)
		if hz > 0.0 and roundi(hz) < 120:
			_check(not gs.vsync and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED,
					"Slower monitor still forces VSync")
	_key(KEY_ENTER)
	_verify(panel, 30)
	_key(KEY_LEFT)
	_verify(panel, 120)
	var sync_enabled: bool = gs.vsync
	_verify_quality(panel, false, 120)
	panel._btn_vsync.grab_focus()
	_key(KEY_DOWN)
	_check(panel._btn_quality.has_focus(), "Down navigation did not reach the quality button")
	_key(KEY_RIGHT)
	_verify_quality(panel, true, 120)
	_key(KEY_LEFT)
	_verify_quality(panel, false, 120)
	_key(KEY_ENTER)
	_verify_quality(panel, true, 120)
	_check(gs.vsync == sync_enabled, "Quality changed VSync")
	_key(KEY_DOWN)
	_check(panel._btn_show_fps.has_focus(), "Cannot navigate to FPS display")
	_key(KEY_RIGHT)
	_check(gs.show_fps and not gs.show_memory, "FPS toggle affected memory")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(gs.show_fps and gs.show_memory, "Memory toggle affected FPS")
	_key(KEY_LEFT)
	_check(gs.show_fps and not gs.show_memory, "Left arrow did not toggle memory")
	_key(KEY_RIGHT)
	_verify_quality(panel, true, 120)
	title.queue_free()
	await process_frame
	_check_overlay(true, true)

	# Recreate GameSettings to exercise the same boot path as a restart.
	gs.free()
	Engine.max_fps = 0
	gs = Settings.new()
	gs.name = "GameSettings"
	quality_events.clear()
	gs.quality_changed.connect(_record_quality)
	root.add_child(gs)
	_check_overlay(true, true)
	var menu := PauseMenu.new()
	root.add_child(menu)
	menu.open_menu()
	menu._open_settings()
	await process_frame
	await process_frame
	menu._settings._performance_preview.text = ""
	await create_timer(0.65, true, false, true).timeout
	_check_layout(menu._settings)
	_verify_quality(menu._settings, true, 120)
	_check(gs.vsync == sync_enabled, "VSync setting did not survive restart")
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(TEST_ROOT + "pause.png")
	_click(menu._settings._btn_fps)
	_verify_quality(menu._settings, true, 30)
	_click(menu._settings._btn_quality)
	_verify_quality(menu._settings, false, 30)
	_click(menu._settings._btn_fps)
	_verify_quality(menu._settings, false, 60)
	_check(paused and ticks == Engine.physics_ticks_per_second, "Pause or physics changed")
	_key(KEY_ESCAPE)
	_check(not menu._settings.visible and menu.visible and paused, "Esc should return to pause menu")
	_check_overlay(true, true)
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(TEST_ROOT + "overlay.png")
	for button in [menu._settings._btn_show_memory, menu._settings._btn_show_fps, menu._settings._btn_show_memory]:
		menu._open_settings()
		_click(button)
		_key(KEY_ESCAPE)
		_check_overlay(gs.show_fps, gs.show_memory)
	_check(not gs.show_fps and gs.show_memory, "Mouse toggle failed")
	menu.close_menu()
	_check_overlay(false, true)
	menu.queue_free()
	for invalid in [90, "120", null]:
		cfg.set_value("display", "frame_rate", invalid)
		cfg.set_value("display", "low_quality", invalid)
		cfg.set_value("display", "show_fps", invalid)
		cfg.set_value("display", "show_memory", invalid)
		cfg.save(gs.settings_path)
		gs.frame_rate = 120
		gs.low_quality = true
		gs.load_settings()
		_check_overlay(false, false)
		_check(not gs.low_quality, "Invalid quality should default to high")
		_check(gs.frame_rate == 60, "Invalid frame rate did not fall back to 60")
	await process_frame
	print("FPS SETTINGS: ", "PASS" if errors == 0 else "FAIL (%d)" % errors)
	quit(0 if errors == 0 else 1)
