extends SceneTree
## Deterministic live-audio + Vulkan MovieWriter demo driver for Little Red.
## Supports 4 modes via --mode=<new|continue|load_preview|long_load_climax>:
##   - load_preview     : Borderless "读取旅程" open/close crossfade, empty-slot skip, basket+shadow preview, Esc return to "读取存档"
##   - new              : Quiet piano opening -> New Journey -> theme + candle snuff -> dark load -> 0.3s birds -> 1.5s reveal -> playable Dawn
##   - continue         : Open borderless "读取旅程", switch slots, confirm Slot 2 directly -> theme + candle snuff -> 0.3s birds -> 1.5s reveal -> playable Flower Hill
##   - long_load_climax : Dramatic climax of Little Red (~104s) + simulated +3.0s extra load -> theme stays at menu volume -> 0.3s birds -> 1.5s fade & reveal

var _mode: String = "new"
var _save_root: String = ""
var _extra_delay: float = 0.0
var _seek_theme: float = -1.0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			_mode = arg.substr("--mode=".length())
		elif arg.begins_with("--save-root="):
			_save_root = arg.substr("--save-root=".length())
		elif arg.begins_with("--simulate-load-delay="):
			_extra_delay = maxf(0.0, float(arg.substr("--simulate-load-delay=".length())))
		elif arg.begins_with("--seek-theme="):
			_seek_theme = float(arg.substr("--seek-theme=".length()))
	call_deferred("_run")


func _wait_sec(sec: float) -> void:
	var frames := roundi(sec * 30.0)
	for _i in frames:
		await process_frame


func _tap_key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	ev.echo = false
	Input.parse_input_event(ev)
	await process_frame
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


func _run() -> void:
	var sm := SaveStore.get_inst()
	if not _save_root.is_empty():
		sm.set_storage_root(_save_root)
	if _extra_delay > 0.0:
		sm.simulated_extra_load_sec = _extra_delay

	var gs := root.get_node_or_null("GameSettings")
	if gs == null:
		gs = preload("res://save/game_settings.gd").new()
		gs.name = "GameSettings"
		root.add_child(gs)
	gs.master_volume = 1.0
	gs.music_volume = 0.88
	gs.sfx_volume = 0.95
	gs.apply_audio()

	if _mode in ["continue", "load_preview", "long_load_climax"]:
		_seed_continue_slots(sm)

	var title: TitleScreen = preload("res://title/title_screen.tscn").instantiate()
	root.add_child(title)
	current_scene = title

	if _mode == "load_preview":
		# Skip dark boot to focus cleanly on the borderless Load Journey interaction & basket switching!
		await process_frame
		title.skip_ignition_for_test()
		await _wait_sec(2.0)
		# Move to "读取存档" (idx 2: 继续旅程 -> 新的旅程 -> 读取存档)
		await _tap_key(KEY_DOWN)
		await _wait_sec(0.45)
		await _tap_key(KEY_DOWN)
		await _wait_sec(0.55)
		await _tap_key(KEY_ENTER) # Smooth 0.2s fade into borderless "读取旅程" (defaults to Slot 2 -> basket ON!)
		await _wait_sec(1.4)
		await _tap_key(KEY_DOWN) # Skips empty Slot 3 -> lands cleanly on "返回"!
		await _wait_sec(0.95)
		await _tap_key(KEY_DOWN) # Wraps to Slot 1 -> basket & shadow smoothly fade OUT!
		await _wait_sec(1.5)
		await _tap_key(KEY_DOWN) # Back to Slot 2 -> basket & shadow smoothly fade IN!
		await _wait_sec(1.4)
		# Rapid switch demo (Slot 1 -> Slot 2 quickly -> settles cleanly on final focus!)
		await _tap_key(KEY_UP)
		await _wait_sec(0.20)
		await _tap_key(KEY_DOWN)
		await _wait_sec(1.2)
		# Return to Slot 1 (basket OFF), then press Esc -> restores MAIN with focus on "读取存档" & desktop basket ON!
		await _tap_key(KEY_UP)
		await _wait_sec(1.1)
		await _tap_key(KEY_ESCAPE)
		await _wait_sec(1.8)
		print("DEMO_LOAD_PREVIEW_DONE main_act=", title._menu_actions[title._selected_idx], " basket=", title.stage.basket_target_alpha)
		quit(0)
		return

	if _mode == "long_load_climax":
		# Showcase dramatic climax section (~104s of Little Red) + simulated +3.0s dark load!
		await process_frame
		title.skip_ignition_for_test()
		var seek_pos := _seek_theme if _seek_theme >= 0.0 else 104.0
		TitleAudioBridge.get_inst().seek_theme_for_test(seek_pos)
		await _wait_sec(4.5) # Let viewer hear the dramatic climax building before confirm!
		await _tap_key(KEY_ENTER) # Confirm Continue (Slot 2)
		print("DEMO_CLIMAX_ENTRANCE_COUNT=", title.get_entrance_count())
	elif _mode == "new":
		# Full dark -> lighter ignite -> quiet piano idle (~6.5s total) -> nav -> New Journey!
		await _wait_sec(6.6)
		await _tap_key(KEY_DOWN)
		await _wait_sec(0.55)
		await _tap_key(KEY_UP)
		await _wait_sec(0.55)
		await _tap_key(KEY_ENTER)
		await _tap_key(KEY_ENTER) # Duplicate-confirm lock test
		print("DEMO_NEW_ENTRANCE_COUNT=", title.get_entrance_count())
	else:
		# Continue via borderless "读取旅程" manual selection (verifies zero main-menu flash!)
		await process_frame
		title.skip_ignition_for_test()
		await _wait_sec(3.5)
		await _tap_key(KEY_DOWN) # 新的旅程
		await _wait_sec(0.45)
		await _tap_key(KEY_DOWN) # 读取存档
		await _wait_sec(0.50)
		await _tap_key(KEY_ENTER) # Open borderless "读取旅程" (Slot 2 focused, basket ON)
		await _wait_sec(1.1)
		await _tap_key(KEY_UP) # Slot 1 (basket OFF)
		await _wait_sec(1.2)
		await _tap_key(KEY_DOWN) # Slot 2 (basket ON)
		await _wait_sec(1.0)
		await _tap_key(KEY_ENTER) # Confirm directly from borderless Load View!
		print("DEMO_CONTINUE_ENTRANCE_COUNT=", title.get_entrance_count())

	# Wait for TitleScreen -> Dawn scene switch
	var guard := 0
	while current_scene == title and guard < 240:
		await process_frame
		guard += 1
	print("DEMO_HANDOFF_FRAMES=", guard, " (", snappedf(guard / 30.0, 0.01), "s)")

	# Wait until Dawn finishes staged init, GPU warmup, optional +3s load delay, 0.3s ambience lead, and 1.5s reveal!
	var live_guard := 0
	while live_guard < 420:
		await process_frame
		live_guard += 1
		if current_scene != null and current_scene != title and current_scene.has_method("is_entry_ready"):
			if current_scene._entry_phase == current_scene.EntryPhase.LIVE:
				break
	print("DEMO_LIVE_FRAMES=", live_guard, " (", snappedf(live_guard / 30.0, 0.01), "s)")

	# Walk right under live player control so viewer sees & hears smooth gameplay handoff!
	await _wait_sec(0.8)
	Input.action_press("move_right")
	await _wait_sec(3.2)
	Input.action_release("move_right")
	await _wait_sec(0.8)

	print("DEMO_RECORD_DONE mode=", _mode)
	quit(0)


func _seed_continue_slots(sm: SaveStore) -> void:
	# Slot 1: Morning meadow, has NOT met real grandmother (empty table preview)
	sm.start_new_journey(1)
	sm.active_data["resume"]["location_name"] = "风车牧场"
	sm.active_data["resume"]["time_of_day"] = "morning"
	sm.active_data["resume"]["position"] = [4580.0, 20.0]
	sm.active_data["opening"]["furthest"] = 4580.0
	sm.active_data["opening"]["time"] = 24.0
	sm.active_data["meta"]["playtime_seconds"] = 185.0
	sm.save_active("demo_seed_1")

	# Slot 2: Flower Hill with 2 picked flowers + candle rest record + met real grandmother (basket ON!)
	sm.start_new_journey(2)
	sm.active_data["resume"]["location_name"] = "岔路花坡"
	sm.active_data["resume"]["time_of_day"] = "dusk"
	sm.active_data["resume"]["position"] = [16820.0, 8.0]
	sm.active_data["opening"]["furthest"] = 16985.0
	sm.active_data["opening"]["time"] = 96.0
	sm.active_data["opening"]["cue"] = 19
	sm.active_data["opening"]["cue_age"] = 10.0
	sm.active_data["opening"]["stranger"]["done"] = true
	sm.active_data["opening"]["stranger"]["sniffed"] = true
	sm.active_data["opening"]["stranger"]["sniff"] = 2.0
	sm.active_data["opening"]["fork"]["line"] = 14
	sm.active_data["opening"]["fork"]["flight"] = 12.0
	sm.active_data["opening"]["fork"]["passed"] = true
	sm.active_data["opening"]["fork"]["departed"] = true
	sm.active_data["opening"]["flowers_taken"] = [true, true, false, false]
	sm.active_data["meta"]["playtime_seconds"] = 842.0
	sm.rest_at_candle(0, "白花幽林 · 荆棘缺口", Vector2(723.0, 0.0), 1)
	sm.active_data["resume"]["location_name"] = "岔路花坡"
	sm.active_data["resume"]["time_of_day"] = "dusk"
	sm.save_active("demo_seed_2")
	sm.unlock_met_real_grandmother(2)
	sm.clear_session()
