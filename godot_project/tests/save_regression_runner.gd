extends SceneTree
## Multi-process regression runner for Little Red mainline save system & title screen.
## Invoked per-phase by tools/test_save_regression.py with:
##   -- --save-root=<isolated_dir> --phase=<1|2|3|4|5>

var _errors: Array[String] = []
var _phase: int = 1
var _save_root: String = ""


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="):
			_phase = int(arg.substr("--phase=".length()))
		elif arg.begins_with("--save-root="):
			_save_root = arg.substr("--save-root=".length())
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		push_error("ASSERT FAILED: " + msg)
		print("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _run() -> void:
	var sm := SaveStore.get_inst()
	if not _save_root.is_empty():
		sm.set_storage_root(_save_root)
	print("=== SAVE REGRESSION PHASE %d (root=%s) ===" % [_phase, sm.storage_root])
	match _phase:
		1: await _phase_1(sm)
		2: await _phase_2(sm)
		3: await _phase_3(sm)
		4: await _phase_4(sm)
		5: await _phase_5(sm)
		_: _check(false, "Unknown phase %d" % _phase)

	if _errors.is_empty():
		print("=== PHASE %d ALL PASSED ===" % _phase)
		quit(0)
	else:
		print("=== PHASE %d FAILED (%d errors) ===" % [_phase, _errors.size()])
		quit(2)


func _mount_dawn() -> Node:
	var dawn = preload("res://opening/dawn.tscn").instantiate()
	dawn.auto_test = true
	root.add_child(dawn)
	current_scene = dawn
	await process_frame
	await process_frame
	return dawn


func _phase_1(sm: SaveStore) -> void:
	# Clean isolated start: 0 valid saves, all baskets OFF
	_check(not sm.has_any_valid_save(), "Fresh root has no valid saves")
	for i in range(1, 4):
		_check(int(sm.inspect_slot(i).status) == SaveStore.SlotStatus.EMPTY, "Slot %d initially empty" % i)
		_check(not sm.should_show_title_basket(i), "Slot %d basket initially OFF" % i)

	# Record standalone valley save mtime if it exists (must NEVER be touched!)
	var standalone_path := ProjectSettings.globalize_path("user://whiteflowers_v1.json")
	var standalone_existed := FileAccess.file_exists(standalone_path)
	var standalone_mtime := FileAccess.get_modified_time(standalone_path) if standalone_existed else 0

	# Create Journey 1 in Slot 1
	var start_res := sm.start_new_journey(1)
	_check(start_res.ok, "Start new journey in Slot 1 succeeds")
	var dawn = await _mount_dawn()

	# Test init write protection
	sm.is_restoring = true
	var blocked := sm.save_active("should_skip")
	_check(bool(blocked.get("skipped", false)), "is_restoring blocks default-value overwrite")
	sm.is_restoring = false

	# Advance to Flower Hill, pick 2 flowers (beds 0 and 1), then enter old stone stairs
	dawn.furthest = 16985.0
	dawn.time = 82.0
	dawn.stranger.done = true
	dawn.stranger.sniffed = true
	dawn.fork.line = dawn.fork.LAST
	dawn.fork.flight = 12.0
	dawn.fork.passed = true
	dawn.fork.departed = true
	for i in [0, 1]:
		var fl = dawn.fork.hill.heads[i]
		dawn.fork.hill.taken[i] = true
		dawn.fork.hill.picked += 1
		fl.reparent(dawn.basket, false)
		fl.position = Vector2(-318.0 + i * 207.0, -259.0 - 64.0 * (i % 2))
		fl.scale = Vector2.ONE * 6.3
	dawn.spur.mode = dawn.spur.STAIRS_WALK
	dawn.spur.visits = 1
	dawn.hero.scale = dawn.spur.carry_scale
	dawn.hero.collision_mask = dawn.spur.WALK_LAYER
	dawn.hero.position = Vector2(14740.0, dawn.spur.height(14740.0) - 1.0)
	dawn.hero._set_facing(1)
	dawn.hero.velocity = Vector2.ZERO
	dawn.hero.move_and_slide()
	sm.active_data["meta"]["playtime_seconds"] = 186.0

	var save_res: Dictionary = dawn.save_bridge.save_current(dawn, "phase1_quit")
	_check(save_res.ok, "Slot 1 stairs + 2 flowers saved cleanly")
	_check(FileAccess.file_exists(sm.slot_path(1)), "slot_1.json exists on disk")

	# Verify standalone valley save untouched
	var after_exists := FileAccess.file_exists(standalone_path)
	if standalone_existed:
		_check(FileAccess.get_modified_time(standalone_path) == standalone_mtime, "Standalone whiteflowers_v1.json untouched")
	else:
		_check(not after_exists, "Standalone whiteflowers_v1.json was NOT created")

	dawn.queue_free()
	await process_frame


func _phase_2(sm: SaveStore) -> void:
	# Cross-process check of Slot 1
	var s1 := sm.inspect_slot(1)
	_check(int(s1.status) == SaveStore.SlotStatus.VALID, "Slot 1 valid across process restart")
	_check(str(s1.location_name) == "旧石阶", "Slot 1 location persisted as 旧石阶 (got %s)" % str(s1.location_name))
	_check(not sm.should_show_title_basket(1), "Slot 1 basket stays OFF")

	# Create Journey 2 in Slot 2: test first watch rewind, wolf-vs-grandmother distinction,
	# briar cut, candle rest vs time wait/revisit, boss retry vs leave vs normal death, exit != rest!
	var start2 := sm.start_new_journey(2)
	_check(start2.ok, "Start new journey in Slot 2 succeeds")
	var dawn = await _mount_dawn()

	# Act 1 bedside wolf-in-bed + first pocket-watch rewind
	dawn.furthest = dawn.END
	sm.active_data["progress"]["events"]["met_wolf_disguised_as_grandmother"] = true
	dawn.first_return()
	await process_frame
	_check(dawn.returned, "first_return() sets returned=true")
	_check(bool(sm.active_data["progress"]["events"].get("first_watch_rewind", false)), "first_watch_rewind recorded")
	_check(bool(sm.active_data["progress"]["events"].get("met_wolf_disguised_as_grandmother", false)), "wolf-in-bed flag recorded")
	_check(not bool(sm.active_data["progress"]["events"].get("met_real_grandmother", false)), "wolf-in-bed does NOT mark met_real_grandmother!")
	_check(not sm.should_show_title_basket(2), "Slot 2 basket STILL OFF after Act 1 bedside wolf-in-bed!")

	# Chase wolf, enter grove, draw silver sword, cut briar
	dawn.morning.running = true
	dawn.morning.drawn = true
	dawn.fork.departed = true
	dawn.fork.flight = 12.0
	dawn.spur.mode = dawn.spur.STAIRS_WALK
	dawn.hero.position = Vector2(dawn.spur.PASS_X, dawn.spur.height(dawn.spur.PASS_X) - 1.0)
	dawn.spur.new_grove(dawn)
	await process_frame
	var v = dawn.spur.valley
	_check(is_instance_valid(v), "Embedded valley created cleanly")
	v.state.cut = true
	dawn.on_valley_mainline_event("briar_cut", {"room": 0})
	_check(str(sm.active_data["world"]["time_of_day"]) == "dusk", "Briar cut transitions world time to dusk")

	# Rest at candle in Room 0 (荆棘缺口) during dusk
	dawn.on_valley_mainline_event("rest", {"room": 0, "pos": Vector2(723.0, 0.0), "facing": 1})
	_check(bool(sm.active_data["rest"]["has_rest"]), "Rest record populated")
	_check(int(sm.active_data["rest"]["room_id"]) == 0, "Rest room_id = 0")
	_check(str(sm.active_data["rest"]["time_of_day"]) == "dusk", "Rest time_of_day = dusk")

	# Wait to night -> MUST NOT overwrite rest.time_of_day!
	sm.wait_to_time_of_day("night")
	_check(str(sm.active_data["world"]["time_of_day"]) == "night", "World time advanced to night")
	_check(str(sm.active_data["rest"]["time_of_day"]) == "dusk", "Waiting to night did NOT overwrite rest.time_of_day")

	# Explore Room 4, pick collectible 40, open shortcut 23, drain sluice
	v.load_room(4, 3)
	await process_frame
	v.state.taken.append(40)
	v.state.open.append(23)
	v.state.dry = true
	dawn.on_valley_mainline_event("progress", {"reason": "test_collect_shortcut"})

	# Revisit dusk -> MUST NOT overwrite rest!
	sm.revisit_time_of_day("dusk")
	_check(bool(sm.active_data["world"]["is_revisiting_time"]), "Revisit flag set")
	_check(int(sm.active_data["rest"]["room_id"]) == 0 and str(sm.active_data["rest"]["time_of_day"]) == "dusk", "Revisit did NOT overwrite rest")

	# Wait back to night, enter Boss Room 34 -> temporary boss retry record at Room 34, rest untouched!
	sm.wait_to_time_of_day("night")
	v.load_room(34, 26)
	await process_frame
	_check(bool(sm.active_data["boss_retry"]["active"]), "Entering Room 34 created temporary boss_retry")
	_check(int(sm.active_data["boss_retry"]["room_id"]) == 34, "boss_retry room_id = 34")
	_check(str(sm.active_data["boss_retry"]["time_of_day"]) == "night", "boss_retry captured entry time night")
	_check(int(sm.active_data["rest"]["room_id"]) == 0, "boss_retry did NOT overwrite exploration rest")

	# Death during boss -> retries at boss door (Room 34, night)
	var boss_respawn := sm.resolve_death_respawn()
	_check(str(boss_respawn.mode) == "boss_retry" and int(boss_respawn.room_id) == 34 and str(boss_respawn.time_of_day) == "night", "Death in boss retries at boss door in original time")

	# Leave boss challenge -> clears boss_retry, restores normal rest!
	v.load_room(26, 34)
	await process_frame
	_check(not bool(sm.active_data["boss_retry"]["active"]), "Leaving Room 34 cleared boss_retry")

	# Normal death while world is in night -> rewinds to rest (Room 0, dusk!), preserving taken/open/dry/cut!
	var norm_respawn := sm.resolve_death_respawn()
	_check(str(norm_respawn.mode) == "rest" and int(norm_respawn.room_id) == 0 and str(norm_respawn.time_of_day) == "dusk", "Normal death rewinds to rest room 0 at dusk")
	_check(40 in sm.active_data["valley"]["taken"] and 23 in sm.active_data["valley"]["open"] and bool(sm.active_data["valley"]["dry"]), "Normal death preserves collectibles, shortcuts, and sluice")

	# Move to Room 1 (旧邮桥) on the actual bridge surface (right of Portal.EDGE=3880) so EXIT location (Room 1) != REST location (Room 0)!
	v.load_room(1, 0)
	await process_frame
	v.hero.position = Vector2(4280.0, -211.0)
	v.hero.velocity = Vector2.ZERO
	v.hero._set_facing(-1)
	for _s in 3:
		v.step(1.0 / 60.0, 0.0, false, false, false, false, false, false, false)
	sm.active_data["meta"]["playtime_seconds"] = 745.0
	var exit_save: Dictionary = dawn.save_bridge.save_current(dawn, "phase2_exit")
	_check(exit_save.ok, "Slot 2 saved at Room 1 (different from Rest Room 0)")
	_check(FileAccess.file_exists(sm.backup_path(2)), "slot_2.json.bak created after second verified write")

	# Unlock real grandmother meeting on Slot 2 ONLY (isolated test of callable persistent event)
	var unlock_res := sm.unlock_met_real_grandmother(2)
	_check(unlock_res.ok, "unlock_met_real_grandmother(2) succeeded")
	_check(sm.should_show_title_basket(2), "Slot 2 basket is now ON")
	_check(not sm.should_show_title_basket(1), "Slot 1 basket remains OFF (no cross-slot leak)")

	dawn.queue_free()
	await process_frame


func _phase_3(sm: SaveStore) -> void:
	# Fresh process booting TitleScreen!
	var title: TitleScreen = preload("res://title/title_screen.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await process_frame
	_check(title.stage.sim.mode == CandleSim.Mode.IGNITING, "Title boots into dark-to-lighter ignition sequence")
	title.skip_ignition_for_test()
	await process_frame

	_check(title._menu_actions.size() == 5 and title._menu_actions[0] == "continue", "Title shows 继续旅程 first when saves exist")
	_check(title._selected_idx == 0, "继续旅程 selected by default")
	_check(title.stage.basket_target_alpha > 0.5, "Main menu basket ON for most recent Slot 2")

	var candle_p0 := title.stage.candle_sprite.position
	var table_p0 := title.stage.table_sprite.position

	# Switch slot focus in Borderless Load View: Slot 1 -> basket OFF, Slot 2 -> basket ON, Slot 3 (empty) skipped!
	title._open_slot_drawer(title.UIMode.LOAD_SLOTS)
	await process_frame
	_check(title._load_focus_idx == 1, "LOAD_SLOTS defaults to most recent valid Slot 2 (idx 1)")
	title._move_load_selection(1) # From Slot 2 (idx 1), MUST skip empty Slot 3 (idx 2) and land on 返回 (idx 3)!
	_check(title._load_focus_idx == 3, "Keyboard skips empty Slot 3 and lands on 返回")
	title._move_load_selection(1) # Wraps to Slot 1 (idx 0)
	_check(title._load_focus_idx == 0, "Keyboard advances to valid Slot 1")
	_check(title.stage.basket_target_alpha < 0.1, "Focusing Slot 1 hides basket")
	# Mouse hover over empty Slot 3 (idx 2) MUST NOT steal focus or change basket!
	title._load_hover_armed = true
	title._input_cooldown_frames = 0
	title._on_load_row_mouse_enter(2)
	_check(title._load_focus_idx == 0 and title.stage.basket_target_alpha < 0.1, "Hovering empty Slot 3 does not highlight or change basket")
	title._on_slot_focused(2)
	_check(title.stage.basket_target_alpha > 0.9, "Focusing Slot 2 shows basket")
	_check(candle_p0.distance_to(title.stage.candle_sprite.position) < 0.001, "Candle never moved on slot switch")
	_check(table_p0.distance_to(title.stage.table_sprite.position) < 0.001, "Table never moved on slot switch")
	# Switch to Slot 1 (basket OFF), then return via Esc/_close_subpanel -> MUST restore desktop basket (ON) & focus on "读取存档"!
	title._on_slot_focused(1)
	_check(title.stage.basket_target_alpha < 0.1, "Preview switched to Slot 1 (basket OFF) before cancel")
	title._close_subpanel()
	await process_frame
	_check(title._mode == title.UIMode.MAIN, "Esc/Back returned from LOAD_SLOTS to MAIN")
	_check(title._menu_actions[title._selected_idx] == "load", "Returning from LOAD_SLOTS restores focus to 读取存档")
	_check(title.stage.basket_target_alpha > 0.9, "Returning from LOAD_SLOTS restores original desktop basket")

	# Overwrite Cancel check under isolated NEW_SLOTS: selecting occupied Slot 1 asks confirm; cancel does NOT blow out or write disk!
	var slot1_before := FileAccess.get_file_as_string(sm.slot_path(1))
	title._open_slot_drawer(title.UIMode.NEW_SLOTS)
	await process_frame
	title._on_slot_pressed(1)
	_check(title._mode == title.UIMode.CONFIRM_OVERWRITE, "Occupied Slot 1 requires double confirmation")
	title._cancel_overwrite()
	_check(title._mode == title.UIMode.NEW_SLOTS, "Cancel returned to NEW_SLOTS")
	_check(title.stage.sim.mode == CandleSim.Mode.IDLE, "Overwrite cancel did NOT blow out candle")
	_check(FileAccess.get_file_as_string(sm.slot_path(1)) == slot1_before, "Overwrite cancel did NOT modify slot_1.json")

	# Return to main menu, select Continue (idx 0, Slot 2), mash confirm 5 times -> only ONE entrance!
	title._close_subpanel()
	await process_frame
	title._selected_idx = 0
	title._activate_main_selected()
	for _k in 5:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ENTER
		ev.pressed = true
		title._unhandled_input(ev)
	_check(title.get_entrance_count() == 1, "Rapid repeated confirm triggered entrance strictly ONCE")
	_check(title.stage.sim.mode == CandleSim.Mode.BLOWING_OUT, "Candle blow-out started immediately")

	# Advance blowout cleanly until handoff completes into Dawn!
	var wait_frames := 0
	while current_scene == title and wait_frames < 360:
		title.stage.sim.advance(0.05)
		await process_frame
		wait_frames += 1

	_check(current_scene != title and current_scene != null, "TitleScreen handed off cleanly to gameplay scene")
	var bridge := TitleAudioBridge.peek_inst()
	_check(bridge != null and bridge.state in [TitleAudioBridge.State.BLOWOUT_AND_LOAD, TitleAudioBridge.State.GAMEPLAY_FADEOUT], "Persistent TitleAudioBridge survived scene handoff")
	if current_scene != null and current_scene != title:
		var dawn = current_scene
		dawn.auto_test = true
		var ready_guard := 0
		while not dawn.is_entry_ready() and ready_guard < 90:
			await process_frame
			ready_guard += 1
		_check(dawn.is_entry_ready(), "Dawn completed staged initialization and save restore cleanly")
		_check(dawn.spur.mode == dawn.spur.GROVE, "Continue restored directly into embedded valley GROVE")
		_check(is_instance_valid(dawn.spur.valley), "Embedded valley instance live")
		if is_instance_valid(dawn.spur.valley):
			var v = dawn.spur.valley
			_check(int(v.room) == 1, "Restored exact exit room 1 旧邮桥 (got %d)" % int(v.room))
			_check(int(v.state.rest) == 0, "Rest point preserved separately as Room 0 (got %d)" % int(v.state.rest))
			_check(bool(v.state.cut), "Briar cut preserved")
			_check(bool(v.state.dry), "Sluice drained preserved")
			_check(40 in v.state.taken, "Collectible 40 preserved")
			_check(23 in v.state.open, "Shortcut 23 preserved")
		_check(dawn.returned, "Opening returned flag preserved")
		_check(sm.has_event("met_real_grandmother"), "met_real_grandmother preserved across restart")


func _phase_4(sm: SaveStore) -> void:
	# Fresh process loading Slot 1 specifically!
	var load1 := sm.load_journey(1)
	_check(load1.ok, "load_journey(1) succeeded")
	var dawn = await _mount_dawn()
	_check(dawn.spur.mode == dawn.spur.STAIRS_WALK, "Slot 1 restored directly onto old stairs")
	_check(absf(dawn.hero.position.x - 14740.0) < 4.0, "Slot 1 stairs X preserved (got %.1f)" % dawn.hero.position.x)
	_check(dawn.fork.hill.picked == 2, "Slot 1 preserved 2 picked flowers (got %d)" % dawn.fork.hill.picked)
	_check(dawn.fork.hill.taken[0] and dawn.fork.hill.taken[1] and not dawn.fork.hill.taken[2], "Slot 1 preserved exact flower beds [0,1]")
	_check(not dawn.returned, "Slot 1 returned remains false")
	_check(not sm.has_event("met_real_grandmother"), "Slot 1 met_real_grandmother remains false")
	dawn.queue_free()
	await process_frame

	# Dev isolation check: direct Dawn launch with no slot NEVER touches formal saves
	sm.clear_session()
	var s1_before := FileAccess.get_file_as_string(sm.slot_path(1))
	var dev_dawn = await _mount_dawn()
	_check(not sm.is_formal_session(), "Direct standalone Dawn launch is NOT a formal save session")
	var dev_save: Dictionary = dev_dawn.save_bridge.save_current(dev_dawn, "dev_attempt")
	_check(bool(dev_save.get("skipped", false)), "Direct Dawn launch skips formal save write")
	_check(FileAccess.get_file_as_string(sm.slot_path(1)) == s1_before, "Slot 1 completely untouched by dev launch")
	dev_dawn.queue_free()
	await process_frame


func _phase_5(sm: SaveStore) -> void:
	# 1. Corrupt slot_2.json while keeping valid slot_2.json.bak -> must recover cleanly!
	var f2 := FileAccess.open(sm.slot_path(2), FileAccess.WRITE)
	f2.store_string("{TRUNCATED CORRUPT JSON...")
	f2.close()
	var info2 := sm.inspect_slot(2)
	_check(int(info2.status) == SaveStore.SlotStatus.RECOVERABLE_BACKUP, "Corrupt Slot 2 detected as RECOVERABLE_BACKUP")
	var rec2 := sm.load_journey(2, true)
	_check(rec2.ok and bool(rec2.get("recovered_from_backup", false)), "Slot 2 recovered cleanly from .bak")
	_check(int(rec2.data["resume"]["valley_room"]) == 1 and bool(rec2.data["valley"]["cut"]) and (40 in rec2.data["valley"]["taken"]), "Recovered Slot 2 previous-version backup data intact (room 1, cut, collectible 40)")
	_check(FileAccess.file_exists(sm.slot_path(2) + ".corrupt"), "Corrupt primary preserved as .corrupt")

	# 2. Simulated write failure preserves original valid Slot 2 on disk and emits save_failed!
	var s2_before := FileAccess.get_file_as_string(sm.slot_path(2))
	var fail_caught := [false]
	sm.save_failed.connect(func(_id, _msg): fail_caught[0] = true, CONNECT_ONE_SHOT)
	sm._force_write_fail_once = true
	var fail_res := sm.save_active("sim_write_fail")
	_check(not fail_res.ok, "Simulated write failure returned ok=false")
	_check(fail_caught[0], "save_failed signal emitted on write failure")
	_check(FileAccess.get_file_as_string(sm.slot_path(2)) == s2_before, "Original valid slot_2.json preserved intact on write failure")
	sm.clear_session()

	# 3. Unknown future schema version in Slot 3 -> refused cleanly, NO crash, NO silent overwrite!
	var future_txt := '{"game_id":"little_red","schema_version":99,"slot_id":3,"checksum":"abc","data":{}}'
	var f3 := FileAccess.open(sm.slot_path(3), FileAccess.WRITE)
	f3.store_string(future_txt)
	f3.close()
	var info3 := sm.inspect_slot(3)
	_check(int(info3.status) == SaveStore.SlotStatus.UNSUPPORTED_VERSION, "Future version v99 reported as UNSUPPORTED_VERSION")
	var load3 := sm.load_journey(3)
	_check(not load3.ok, "Future version v99 refused cleanly")
	_check(FileAccess.get_file_as_string(sm.slot_path(3)) == future_txt, "Future version file NOT silently overwritten")

	# 4. Unrecoverable corrupt Slot 1 (no backup) on TitleScreen -> error toast, NO crash, NO overwrite, menu/candle/input stay active!
	var bad1_txt := "NOT_JSON_AT_ALL_CORRUPTED_BYTES"
	if FileAccess.file_exists(sm.backup_path(1)):
		DirAccess.remove_absolute(sm.backup_path(1))
	var f1 := FileAccess.open(sm.slot_path(1), FileAccess.WRITE)
	f1.store_string(bad1_txt)
	f1.close()

	var title: TitleScreen = preload("res://title/title_screen.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await process_frame
	title.skip_ignition_for_test()
	title._open_slot_drawer(title.UIMode.LOAD_SLOTS)
	await process_frame
	# Slot 1 is CORRUPT, Slot 2 is VALID, Slot 3 is UNSUPPORTED_VERSION -> focus MUST land on Slot 2 (idx 1),
	# and keyboard down MUST skip Slot 3 directly to 返回 (idx 3)!
	_check(title._load_focus_idx == 1, "LOAD_SLOTS skips corrupt/unsupported slots and defaults to valid Slot 2")
	title._move_load_selection(1)
	_check(title._load_focus_idx == 3, "Keyboard skips unsupported Slot 3 and lands on 返回")
	title._load_hover_armed = true
	title._input_cooldown_frames = 0
	title._on_load_row_mouse_enter(0)
	_check(title._load_focus_idx == 3, "Hovering corrupt Slot 1 does not steal focus")
	title._on_slot_pressed(1)
	await process_frame
	_check(title._mode == title.UIMode.LOAD_SLOTS, "Failed load keeps Load Slots menu open")
	_check(title.stage.sim.mode == CandleSim.Mode.IDLE, "Failed load keeps candle lit and idle")
	_check(not title._transition_locked, "Failed load keeps input unlocked")
	_check(FileAccess.get_file_as_string(sm.slot_path(1)) == bad1_txt, "Corrupt slot_1.json NOT silently overwritten")
	title.queue_free()
	await process_frame
