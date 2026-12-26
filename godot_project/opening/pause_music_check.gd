extends SceneTree
## Headless verification for Ender Lilies-style continuous pause music across
## Whiteflower Valley (explore + skirmish + ESC pause + M map) and Act 1
## (Morning Meadow 6-stem strip, First Meeting, Second Morning Reunion/Chase, Vesper).

func _initialize() -> void:
	run.call_deferred()


func _step_dawn(s, frames: int, dt: float = 1.0 / 60.0) -> void:
	for i in frames:
		s.step(dt, 0.0, false)


func _tick_pause_node(node, frames: int, dt: float = 1.0 / 60.0) -> void:
	for i in frames:
		node.tick_pause(dt)


func run() -> void:
	var dt := 1.0 / 60.0
	var s = preload("res://opening/dawn.tscn").instantiate()
	s.auto_test = true
	root.add_child(s)
	await physics_frame

	# ------------------------------------------------------------------
	# 1. Act 1 Morning Meadow (6 live stems -> strip pizz/flute/strings, soften piano+harp)
	# ------------------------------------------------------------------
	var mm = s.morning_music
	assert(mm.process_mode == Node.PROCESS_MODE_ALWAYS, "MorningMusic must use PROCESS_MODE_ALWAYS")
	s.furthest = 4600.0
	s.time = 3.0
	_step_dawn(s, 180, dt)
	assert(mm.phase == mm.Phase.MEADOW and mm.started, "Meadow music should be active")
	for i in 6:
		assert(mm.players[i].playing, "All 6 meadow stems should be playing")
		assert(mm.players[i].volume_db > -10.0, "All 6 meadow stems should be audible at x=4600")

	s.pause_menu.open_menu()
	assert(paused, "PauseMenu.open_menu() must pause SceneTree")
	assert(mm.can_process(), "MorningMusic must still process while SceneTree is paused")
	# Let real process_frame advance pause_blend automatically under paused SceneTree!
	var pos_before: float = mm.players[0].get_playback_position()
	for i in 6:
		await process_frame
	assert(mm.pause_blend > 0.0, "MorningMusic._process must drive pause_blend while paused")
	_tick_pause_node(mm, 45, dt)
	assert(mm.pause_blend >= 0.99, "MorningMusic pause_blend must reach 1.0")
	for i in 6:
		assert(mm.players[i].playing, "All 6 meadow stems must keep playing while paused")
	# Stripped intense/busy stems: pizz(2), flute(4), strings(5)
	assert(mm.players[2].volume_db <= -79.0, "Meadow pizz must be stripped on pause")
	assert(mm.players[4].volume_db <= -79.0, "Meadow flute must be stripped on pause")
	assert(mm.players[5].volume_db <= -79.0, "Meadow strings must be stripped on pause")
	# Kept softened stems: pulse(0), melody(1), harp(3)
	assert(mm.players[0].volume_db < mm.LEVEL_DB - 3.5 and mm.players[0].volume_db > -16.0, "Meadow pulse should soften on pause")
	assert(mm.players[1].volume_db < mm.LEVEL_DB - 3.5 and mm.players[1].volume_db > -16.0, "Meadow melody should soften on pause")
	assert(mm.players[3].volume_db < mm.LEVEL_DB - 4.0 and mm.players[3].volume_db > -18.0, "Meadow harp should soften on pause")
	print("PASS 1: Morning Meadow pause strips pizz/flute/strings & softens piano+harp (pulse=", snappedf(mm.players[0].volume_db, 0.1), " dB, pos0=", snappedf(pos_before, 0.02), ")")

	s.pause_menu.close_menu()
	assert(not paused)
	_tick_pause_node(mm, 50, dt)
	assert(is_zero_approx(mm.pause_blend), "Meadow pause_blend must return to 0.0 on resume")
	for i in 6:
		assert(mm.players[i].volume_db > -8.0, "All 6 meadow stems must restore smoothly on resume")

	# ------------------------------------------------------------------
	# 2. Act 1 First Meeting (wolf_visit -> wolf_visit_pause)
	# ------------------------------------------------------------------
	mm.reset_for_travel(false)
	mm.advance(0.02, 50.0, 8000.0, false)
	assert(mm.phase == mm.Phase.VISIT and mm.visit.playing and mm.visit_pause.playing, "Visit & visit_pause must start in sync")
	assert(mm.visit.stream.loop_begin == mm.visit_pause.stream.loop_begin and mm.visit.stream.loop_end == mm.visit_pause.stream.loop_end, "Visit pause loop points must match exact sample count")
	s.pause_menu.open_menu()
	_tick_pause_node(mm, 45, dt)
	assert(mm.visit.volume_db <= -79.0 and mm.visit_pause.playing, "First meeting live stem should mute on pause")
	assert(absf(mm.visit_pause.volume_db - mm.LEVEL_DB) < 0.1, "First meeting pause stem should bloom to LEVEL_DB")
	s.pause_menu.close_menu()
	_tick_pause_node(mm, 50, dt)
	assert(absf(mm.visit.volume_db - mm.LEVEL_DB) < 0.1 and mm.visit_pause.volume_db <= -79.0, "First meeting live stem should restore cleanly")
	print("PASS 2: Act 1 First Meeting phase-locked pause crossfade")

	# ------------------------------------------------------------------
	# 3. Act 1 Second Morning Reunion & Wolf Chase (wolf_accel -> wolf_accel_pause)
	# ------------------------------------------------------------------
	s.first_return()
	var m_state = s.morning
	mm.reset_for_travel(false)
	mm.advance(0.02, 50.0, 8000.0, false, m_state)
	assert(mm.visit.stream == mm.reunion and mm.visit_pause.stream == mm.reunion_pause, "Reunion must bind reunion_pause")
	assert(mm.reunion.loop_begin == mm.reunion_pause.loop_begin and mm.reunion.loop_end == mm.reunion_pause.loop_end, "Reunion pause loop points must match")
	m_state.running = true
	mm.advance(0.02, 51.0, 9000.0, false, m_state)
	assert(mm.sprint.playing and mm.sprint_pause.playing, "Wolf chase sprint & sprint_pause must start together on beat")
	assert(mm.sprint.stream.loop_begin == mm.sprint_pause.stream.loop_begin and mm.sprint.stream.loop_end == mm.sprint_pause.stream.loop_end, "Wolf chase pause loop points must match")
	s.pause_menu.open_menu()
	_tick_pause_node(mm, 45, dt)
	assert(mm.sprint.volume_db <= -79.0 and mm.sprint_pause.playing, "Wolf chase drums/strings must mute on pause")
	assert(absf(mm.sprint_pause.volume_db - mm.LEVEL_DB) < 0.1, "Wolf chase felt piano+harp pause stem must bloom to LEVEL_DB")
	s.pause_menu.close_menu()
	_tick_pause_node(mm, 50, dt)
	assert(absf(mm.sprint.volume_db - mm.LEVEL_DB) < 0.1 and mm.sprint_pause.volume_db <= -79.0, "Wolf chase must restore seamlessly on resume")
	print("PASS 3: Second Morning Wolf Chase instrument-swap pause verified")

	# ------------------------------------------------------------------
	# 4. Act 1 Vesper (sunset -> sunset_pause)
	# ------------------------------------------------------------------
	mm.reset_for_travel(true)
	mm.advance(0.02, 80.0, 17600.0, true)
	for i in 20:
		mm.advance(0.02, 81.0, 17600.0, true)
	var vesp = mm.vesper
	assert(vesp.current == 1 and vesp.voices[1].playing and vesp.pause_voices[1].playing, "Vesper sunset & sunset_pause must run in sync")
	assert(vesp.voices[1].stream.loop_end == vesp.pause_voices[1].stream.loop_end, "Sunset pause loop length must match")
	s.pause_menu.open_menu()
	_tick_pause_node(mm, 45, dt)
	assert(vesp.voices[1].volume_db <= -79.0 and absf(vesp.pause_voices[1].volume_db - vesp.LEVEL_DB) < 0.1, "Sunset must crossfade into felt piano+harp pause stem")
	s.pause_menu.close_menu()
	_tick_pause_node(mm, 50, dt)
	assert(absf(vesp.voices[1].volume_db - vesp.LEVEL_DB) < 0.1 and vesp.pause_voices[1].volume_db <= -79.0, "Sunset must restore seamlessly on resume")
	print("PASS 4: Act 1 Vesper Sunset phase-locked pause crossfade")

	# ------------------------------------------------------------------
	# 5. Whiteflower Valley (embedded SubViewport: Skirmish + ESC Pause + M Map + Calm Pause)
	# ------------------------------------------------------------------
	s.travel.place(s, 15010.0, true)
	s.fork.departed = true
	s.morning.stop(s)
	mm.reset_for_travel(true)
	var r = s.spur
	r.test_blade = true
	r.cut = true
	r.new_grove(s)
	var v = r.valley
	await physics_frame
	assert(v.music.process_mode == Node.PROCESS_MODE_ALWAYS, "ValleyMusic must use PROCESS_MODE_ALWAYS")
	assert(v.music.explore_player.stream.loop_end == v.music.pause_player.stream.loop_end, "Valley pause stem must match explore loop sample count")
	# Engage bridge rabbit to bring skirmish strings to 100%
	v.hero.position = Vector2(v.Portal.EDGE + 320.0, v.Portal.DECK_Y - 3.0)
	_step_dawn(s, 180, dt)
	assert(v.music.base_blend >= 0.99 and v.music.skirmish_blend >= 0.98, "Valley explore + skirmish should be at full bloom")
	assert(v.music.explore_player.playing and v.music.skirmish_player.playing and v.music.pause_player.playing, "All 3 valley stems must play in sync")
	assert(v.music.pause_player.volume_db <= -79.0, "Valley pause stem must be silent during live gameplay")

	# 5a. ESC Pause during Bridge Rabbit combat (embedded SubViewport!)
	s.pause_menu.open_menu()
	assert(paused and v.music.can_process(), "ValleyMusic inside SubViewport must still process while SceneTree is paused")
	for i in 6:
		await process_frame
	assert(v.music.pause_blend > 0.0, "ValleyMusic._process must advance pause_blend even inside paused SubViewport")
	_tick_pause_node(v.music, 45, dt)
	assert(v.music.pause_blend >= 0.99, "Valley pause_blend must reach 1.0")
	assert(v.music.skirmish_blend >= 0.98, "Combat skirmish_blend state must stay frozen while paused")
	assert(v.music.explore_player.playing and v.music.skirmish_player.playing and v.music.pause_player.playing, "All 3 valley stems must remain playing while paused")
	assert(v.music.skirmish_player.volume_db <= -79.0, "Fast skirmish strings must be completely stripped on pause")
	assert(v.music.explore_player.volume_db <= -79.0, "Explore orchestral stem must crossfade out on pause")
	assert(absf(v.music.pause_player.volume_db - v.music.LEVEL_DB) < 0.1, "Valley felt-piano/harp/music-box pause stem must bloom to LEVEL_DB")

	# Verify GameSettings Music slider works live during pause without breaking pause mix!
	var gs = root.get_node_or_null("GameSettings")
	if gs != null:
		var old_vol: float = gs.music_volume
		gs.music_volume = 0.5
		gs.apply_audio()
		var idx := AudioServer.get_bus_index(&"Music")
		assert(idx >= 0 and AudioServer.get_bus_volume_db(idx) < -5.5, "Music slider must adjust Music bus cleanly while paused")
		assert(v.music.pause_player.playing and absf(v.music.pause_player.volume_db - v.music.LEVEL_DB) < 0.1, "Pause stem level must not fight Music bus")
		gs.music_volume = old_vol
		gs.apply_audio()

	# Resume from ESC pause -> skirmish & explore bloom right back in!
	s.pause_menu.close_menu()
	_tick_pause_node(v.music, 50, dt)
	assert(is_zero_approx(v.music.pause_blend))
	assert(absf(v.music.explore_player.volume_db - v.music.LEVEL_DB) < 0.15)
	assert(absf(v.music.skirmish_player.volume_db - v.music.LEVEL_DB) < 0.15)
	assert(v.music.pause_player.volume_db <= -79.0)
	print("PASS 5a: Whiteflower Valley ESC pause strips skirmish + swaps to pause stem & restores cleanly")

	# 5b. Valley Map (M key) also softens music Ender Lilies-style!
	v.map = true
	assert(v.music.is_pause_softened(), "Opening valley map (M) must trigger pause softening")
	_tick_pause_node(v.music, 45, dt)
	assert(v.music.pause_blend >= 0.99 and v.music.skirmish_player.volume_db <= -79.0 and absf(v.music.pause_player.volume_db - v.music.LEVEL_DB) < 0.1)
	v.map = false
	_tick_pause_node(v.music, 50, dt)
	assert(is_zero_approx(v.music.pause_blend) and absf(v.music.skirmish_player.volume_db - v.music.LEVEL_DB) < 0.15)
	print("PASS 5b: Whiteflower Valley Map (M) pause softening & restore verified")

	# ------------------------------------------------------------------
	# 6. Bedside cutscene remains paused with SceneTree (keeps dialogue sync intact)
	# ------------------------------------------------------------------
	assert(s.bedroom.process_mode == Node.PROCESS_MODE_INHERIT, "Bedside cutscene must stay PROCESS_MODE_INHERIT to preserve cue sync")
	print("PASS 6: Bedside cutscene stays synced with SceneTree pause")

	s.queue_free()
	await physics_frame
	print("ALL PAUSE MUSIC CHECKS PASSED")
	quit(0)
