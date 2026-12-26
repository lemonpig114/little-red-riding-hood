extends SceneTree
## Captures real Vulkan 1280x720 and 1920x1080 screenshots of the redesigned borderless "读取旅程" UI:
## - Single save + 2 empty slots (load_single_<res>.png)
## - 3 full saves with long location names & candle rest lines (load_full3_<res>.png)
## - Backup / corrupt / unsupported-version states (load_states_<res>.png)
## - PauseMenu untouched verification (pause_untouched_<res>.png)
## - Real-time Vulkan AFTER transition profile (preload, swap, staged slices, restore, GPU warmup, reveal!)

const OUT_DIR := "C:/Users/11257/Documents/godotgame/小红帽/exports/title/verify/"
const ISO_DIR := "C:/Users/11257/Documents/godotgame/小红帽/exports/title/verify/iso_load_ui/"

var _tag: String = "1080"
var _do_profile: bool = false


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.substr("--tag=".length())
		elif arg == "--profile-transition":
			_do_profile = true
	call_deferred("_run")


func _clean_dir(p: String) -> void:
	DirAccess.make_dir_recursive_absolute(p)
	var d := DirAccess.open(p)
	if d:
		d.list_dir_begin()
		var f := d.get_next()
		while not f.is_empty():
			if not d.current_is_dir():
				d.remove(f)
			f = d.get_next()
		d.list_dir_end()


func _shot(fname: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(OUT_DIR + fname)
	print("SHOT_SAVED: ", OUT_DIR + fname, " (", img.get_width(), "x", img.get_height(), ")")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_clean_dir(ISO_DIR)
	var sm := SaveStore.get_inst()
	sm.set_storage_root(ISO_DIR)

	# --- Case A: Single save + 2 empty slots (matches exact typography example!) ---
	sm.start_new_journey(1)
	sm.active_data["resume"]["location_name"] = "风车牧场"
	sm.active_data["resume"]["time_of_day"] = "morning"
	sm.active_data["meta"]["playtime_seconds"] = 116.0 # 01:56
	sm.active_data["meta"]["updated_at_iso"] = "2026-12-23T23:54:00"
	sm.save_active("case_a")
	sm.clear_session()

	var title: TitleScreen = preload("res://title/title_screen.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await process_frame
	title.skip_ignition_for_test()
	for _i in 6:
		await process_frame

	title._open_slot_drawer(title.UIMode.LOAD_SLOTS)
	title.snap_load_transition_for_test()
	for _i in 4:
		await process_frame
	await _shot("load_single_%s.png" % _tag)

	# --- Case B: 3 full slots with long location names + candle rest lines + basket ON ---
	_clean_dir(ISO_DIR)
	sm.start_new_journey(1)
	sm.active_data["resume"]["location_name"] = "白花幽林 · 外婆家旧邮桥东侧林道"
	sm.active_data["resume"]["time_of_day"] = "dusk"
	sm.active_data["meta"]["playtime_seconds"] = 742.0
	sm.rest_at_candle(0, "白花幽林 · 荆棘缺口", Vector2(723, 0), 1)
	sm.active_data["resume"]["location_name"] = "白花幽林 · 外婆家旧邮桥东侧林道"
	sm.save_active("case_b1")

	sm.start_new_journey(2)
	sm.active_data["resume"]["location_name"] = "岔路花坡 · 白桦树影小径"
	sm.active_data["resume"]["time_of_day"] = "morning"
	sm.active_data["meta"]["playtime_seconds"] = 1528.0
	sm.rest_at_candle(1, "白花幽林 · 旧邮桥", Vector2(4110, -208), 1)
	sm.active_data["resume"]["location_name"] = "岔路花坡 · 白桦树影小径"
	sm.save_active("case_b2")
	sm.unlock_met_real_grandmother(2)

	sm.start_new_journey(3)
	sm.active_data["resume"]["location_name"] = "外婆家院前 · 侧院白布与篱笆"
	sm.active_data["resume"]["time_of_day"] = "night"
	sm.active_data["meta"]["playtime_seconds"] = 3915.0
	sm.rest_at_candle(34, "白花幽林 · 鹿眠谷石坛", Vector2(238, 0), 1)
	sm.active_data["resume"]["location_name"] = "外婆家院前 · 侧院白布与篱笆"
	sm.save_active("case_b3")
	sm.clear_session()

	title._open_slot_drawer(title.UIMode.LOAD_SLOTS)
	title._on_slot_focused(2) # Focus Slot 2 -> basket ON!
	title.stage.set_basket_visible(true, true)
	title.snap_load_transition_for_test()
	for _i in 4:
		await process_frame
	await _shot("load_full3_%s.png" % _tag)

	# --- Case C: Backup recoverable + Corrupt + Unsupported version ---
	if _tag == "1080":
		# Make Slot 1 recoverable backup (primary corrupt, .bak valid)
		var f1 := FileAccess.open(sm.slot_path(1), FileAccess.WRITE)
		f1.store_string("{CORRUPT_PRIMARY")
		f1.close()
		# Make Slot 2 completely corrupt (no backup)
		if FileAccess.file_exists(sm.backup_path(2)):
			DirAccess.remove_absolute(sm.backup_path(2))
		var f2 := FileAccess.open(sm.slot_path(2), FileAccess.WRITE)
		f2.store_string("GARBAGE_BYTES")
		f2.close()
		# Make Slot 3 unsupported future version
		var f3 := FileAccess.open(sm.slot_path(3), FileAccess.WRITE)
		f3.store_string('{"game_id":"little_red","schema_version":99,"slot_id":3,"checksum":"abc","data":{}}')
		f3.close()

		title._open_slot_drawer(title.UIMode.LOAD_SLOTS)
		title.stage.set_basket_visible(false, true)
		title.snap_load_transition_for_test()
		for _i in 4:
			await process_frame
		await _shot("load_states_1080.png")

	# --- Case D: Real-time Vulkan AFTER transition profile + PauseMenu untouched screenshot ---
	if _do_profile:
		_clean_dir(ISO_DIR)
		sm.start_new_journey(1)
		sm.active_data["resume"]["location_name"] = "岔路花坡"
		sm.active_data["resume"]["position"] = [16820.0, 8.0]
		sm.active_data["opening"]["furthest"] = 16985.0
		sm.active_data["opening"]["time"] = 96.0
		sm.active_data["opening"]["stranger"]["done"] = true
		sm.active_data["opening"]["fork"]["departed"] = true
		sm.active_data["opening"]["flowers_taken"] = [true, true, false, false]
		sm.save_active("prof_after")
		sm.clear_session()

		# Let background prewarm finish during title idle (just like a player spending ~5s on title!)
		var pw_guard := 0
		while (title._prewarm_done_ms < 0.0 or not title._prewarm_tex_queue.is_empty() or not title._prewarm_tex_inflight.is_empty()) and pw_guard < 420:
			await process_frame
			pw_guard += 1
		print("AFTER_PREWARM_WAIT_FRAMES=", pw_guard, " dawn_ms=", snappedf(title._prewarm_done_ms, 0.1), " cached_tex=", sm.prewarm_cache.size())

		title._close_subpanel()
		title.snap_load_transition_for_test()
		title._selected_idx = 0
		title._activate_main_selected()

		# Run real-time until Dawn finishes staged init, GPU warmup, 0.3s ambience lead, and 1.5s reveal!
		var g := 0
		while g < 600:
			await process_frame
			g += 1
			if current_scene != title and current_scene != null and current_scene.has_method("is_entry_ready"):
				if current_scene._entry_phase == current_scene.EntryPhase.LIVE:
					break
		# Capture untouched PauseMenu screenshot in live Dawn!
		if current_scene != null and current_scene != title:
			current_scene.pause_menu.open_menu()
			for _i in 4:
				await process_frame
			await _shot("pause_untouched_%s.png" % _tag)
			current_scene.pause_menu.close_menu()

	print("LOAD_UI_VERIFY_DONE tag=", _tag)
	quit(0)
