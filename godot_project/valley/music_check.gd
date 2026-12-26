extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func _step_dawn(s, frames: int, dt: float = 1.0 / 60.0) -> void:
	for i in frames:
		s.step(dt, 0.0, false)


func _step_valley(v, frames: int, dt: float = 1.0 / 60.0) -> void:
	for i in frames:
		v.step(dt, 0.0, false, false, false, false, false, false)


func run() -> void:
	var dt := 1.0 / 60.0

	# 1. Mainline Dawn -> Valley handoff (before & after briar cut)
	var s = preload("res://opening/dawn.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	var r = s.spur
	s.travel.place(s, 15010.0, true)
	s.fork.departed = true
	s.morning_music.reset_for_travel(true)
	_step_dawn(s, 45, dt)
	assert(s.morning_music._has_active_audio(), "Act 1 vesper music should be active on road")

	r.test_blade = true
	r.cut = false
	r.new_grove(s)
	var v = r.valley
	await physics_frame
	assert(not v.valley_music_active(), "Valley music must wait before briar is cut in mainline")
	_step_dawn(s, 60, dt)
	assert(not v.music.started and not v.music.explore_player.playing, "Valley music must stay silent before briar cut")
	assert(s.morning_music._has_active_audio(), "Act 1 music should continue undisturbed before briar cut")

	# Cut the briar!
	var thorn_mob = v.mobs[0]
	assert(thorn_mob.thorn, "Room 0 uncut should have thorn mob")
	thorn_mob.take_hit(10, 1, 0, false, null, null)
	assert(v.state.cut and v.valley_music_active(), "Cutting briar activates valley music")

	# Advance 3.0s: Act 1 music must yield cleanly to silence while valley explore fades in
	_step_dawn(s, 180, dt)
	assert(s.morning_music.valley_yield >= 1.0 and not s.morning_music._has_active_audio(), "Act 1 music must fully yield to silence")
	assert(v.music.started, "Valley music should have started")
	assert(v.music.explore_player.playing and v.music.skirmish_player.playing, "Both explore and skirmish stems must run in sync")
	assert(v.music.explore_player.bus == &"Music" and v.music.skirmish_player.bus == &"Music", "Valley music must route to Music bus")
	assert((v.music.explore_player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "Explore WAV must loop forward")
	assert((v.music.skirmish_player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "Skirmish WAV must loop forward")
	assert(v.music.base_blend >= 0.99, "Explore base blend should reach 1.0")
	assert(is_zero_approx(v.music.skirmish_blend), "Skirmish layer must remain silent in empty Room 0")
	assert(absf(v.music.explore_player.volume_db - v.music.LEVEL_DB) < 0.1, "Explore volume should settle at LEVEL_DB")
	assert(v.music.skirmish_player.volume_db <= -79.0, "Skirmish volume should be muted when calm")
	print("PASS 1: Briar cut handoff (morning_music yielded, explore=", v.music.explore_player.volume_db, " dB, skirmish=", v.music.skirmish_player.volume_db, " dB)")

	# 2. Approach Old Post Bridge Stitched Rabbit -> fast strings quietly fade in
	v.hero.position = Vector2(v.Portal.EDGE + 320.0, v.Portal.DECK_Y - 3.0)
	_step_dawn(s, 10, dt)
	var rabbits: Array = v.mobs.filter(func(m): return m.rabbit != null and m.is_alive())
	assert(v.room == 1 and rabbits.size() == 1, "Bridge rabbit should spawn in Room 1")
	var rabbit_mob = rabbits[0]
	assert(v.music.engaged, "Approaching bridge rabbit should engage skirmish layer")
	var mid_blend := 0.0
	_step_dawn(s, 60, dt)
	mid_blend = v.music.skirmish_blend
	assert(mid_blend > 0.25 and mid_blend < 0.85, "Skirmish layer should fade in gradually, got %f" % mid_blend)
	_step_dawn(s, 120, dt)
	assert(v.music.skirmish_blend >= 0.98, "Skirmish layer should reach full bloom during rabbit fight")
	assert(absf(v.music.skirmish_player.volume_db - v.music.LEVEL_DB) < 0.15, "Skirmish volume should match LEVEL_DB at full bloom")
	print("PASS 2: Bridge rabbit skirmish fade-in (mid=", snappedf(mid_blend, 0.01), " -> full=", snappedf(v.music.skirmish_blend, 0.01), ")")

	# 2b. Disengage without killing: walk onto Whiteflower Pass -> rabbit stops pursuing and skirmish fades back to calm
	v.hero.position = Vector2(v.Portal.PASS_START + 900.0, v.Portal.pass_y(v.Portal.PASS_START + 900.0) - 3.0)
	_step_dawn(s, 420, dt)
	assert(v.room == 2 and rabbit_mob.is_alive(), "Hero should be on Whiteflower Pass with rabbit still alive on bridge")
	assert(is_zero_approx(v.music.skirmish_blend) and not v.music.engaged, "Disengaging onto Whiteflower Pass must return smoothly to calm exploration")
	print("PASS 2b: Disengage onto Whiteflower Pass smoothly returns to calm exploration")

	# Re-engage bridge rabbit, then defeat it -> brief graceful hold, then slow retreat back to calm exploration
	v.hero.position = Vector2(rabbit_mob.position.x - 240.0, v.Portal.DECK_Y - 3.0)
	_step_dawn(s, 160, dt)
	assert(v.music.skirmish_blend >= 0.95, "Re-engaging bridge rabbit should bring skirmish back up")

	# 3. Defeat rabbit -> brief graceful hold, then slow retreat back to calm exploration
	rabbit_mob.take_hit(999, 1, 0, true, null, null)
	assert(not rabbit_mob.is_alive())
	_step_dawn(s, 20, dt)
	assert(v.music.skirmish_blend >= 0.99, "Skirmish should hold briefly after victory instead of cutting abruptly")
	_step_dawn(s, 120, dt)
	var retreating: float = v.music.skirmish_blend
	assert(retreating > 0.15 and retreating < 0.92, "Skirmish should gently retreat back to calm, got %f" % retreating)
	_step_dawn(s, 220, dt)
	assert(is_zero_approx(v.music.skirmish_blend) and not v.music.engaged, "Skirmish should fully fade out after combat")
	assert(v.music.explore_player.playing and v.music.base_blend >= 0.99, "Explore bed must stay continuous after combat")
	print("PASS 3: Post-victory skirmish fade-out (mid=", snappedf(retreating, 0.01), " -> calm=", v.music.skirmish_blend, ")")

	# 3b. Twilight (hp == 1) in combat -> twilight bed + skirmish + full combat pocketwatch;
	#     Post-combat (hp == 1) -> extra combat pocketwatch fades out cleanly with skirmish;
	#     Map pause in twilight -> swaps cleanly to pause.wav; Heal (hp -> 2) -> daylight explore restores!
	var ref_loop_end: int = (v.music.explore_player.stream as AudioStreamWAV).loop_end
	for p in v.music._all_players():
		assert(p.bus == &"Music", "All 5 valley stems must route to Music bus")
		var wav_s := p.stream as AudioStreamWAV
		assert(wav_s.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav_s.loop_end == ref_loop_end, "All 5 stems must lock to identical loop length")
	v.mobs.erase(rabbit_mob)
	v.world.remove_child(rabbit_mob)
	rabbit_mob.queue_free()
	v.ensure_bridge_rabbit(true)
	var twi_rabbits: Array = v.mobs.filter(func(m): return m.rabbit != null and m.is_alive())
	assert(twi_rabbits.size() == 1, "Refreshed bridge rabbit should spawn for twilight test")
	var twi_rabbit = twi_rabbits[0]
	v.hp = 1
	v.inv = 20.0
	v.hero.position = Vector2(twi_rabbit.position.x - 240.0, v.Portal.DECK_Y - 3.0)
	_step_dawn(s, 170, dt)
	assert(v.music.twilight_blend >= 0.99 and v.music.skirmish_blend >= 0.98, "Twilight + skirmish must both reach full bloom in 1-HP combat")
	assert(v.music.explore_player.volume_db <= -79.0, "Bright explore must crossfade out in twilight")
	assert(absf(v.music.twilight_player.volume_db - v.music.LEVEL_DB) < 0.15, "Twilight bed must sit at LEVEL_DB")
	assert(absf(v.music.skirmish_player.volume_db - v.music.LEVEL_DB) < 0.15, "Skirmish fast strings must stay crisp at LEVEL_DB in twilight combat")
	assert(absf(v.music.twilight_watch_player.volume_db - v.music.LEVEL_DB) < 0.15, "Combat pocketwatch layer must sound at LEVEL_DB in twilight combat")
	print("PASS 3b: Twilight combat mix verified (twilight + skirmish + combat watch active)")

	# Defeat rabbit while staying at hp == 1 -> combat watch layer fades completely out alongside skirmish!
	twi_rabbit.take_hit(999, 1, 0, true, null, null)
	_step_dawn(s, 360, dt)
	assert(v.music.twilight_blend >= 0.99 and is_zero_approx(v.music.skirmish_blend), "Should remain in calm twilight explore after kill")
	assert(absf(v.music.twilight_player.volume_db - v.music.LEVEL_DB) < 0.15, "Twilight bed must remain active after combat")
	assert(v.music.skirmish_player.volume_db <= -79.0 and v.music.twilight_watch_player.volume_db <= -79.0, "Extra combat pocketwatch ticks must fade completely out after combat")
	print("PASS 3c: Post-combat twilight drops extra combat pocketwatch cleanly")

	# Map pause while in twilight -> pause.wav replaces twilight cleanly, then restores!
	v.map = true
	for i in 45:
		v.music.tick_pause(dt)
	assert(v.music.pause_blend >= 0.99 and v.music.twilight_player.volume_db <= -79.0 and absf(v.music.pause_player.volume_db - v.music.LEVEL_DB) < 0.15, "Pause must cleanly soften twilight")
	v.map = false
	for i in 50:
		v.music.tick_pause(dt)
	assert(is_zero_approx(v.music.pause_blend) and absf(v.music.twilight_player.volume_db - v.music.LEVEL_DB) < 0.15, "Closing pause must restore twilight cleanly")

	# F-heal recovery (hp 1 -> 2) -> twilight smoothly fades back to bright explore!
	v.hp = 2
	_step_dawn(s, 150, dt)
	assert(is_zero_approx(v.music.twilight_blend), "Healing from hp=1 to hp=2 must clear twilight_blend")
	assert(absf(v.music.explore_player.volume_db - v.music.LEVEL_DB) < 0.15 and v.music.twilight_player.volume_db <= -79.0, "Bright explore must restore after healing")
	v.hp = v.max_hp()
	v.inv = 0.0
	print("PASS 3d: Twilight pause crossfade and F-heal recovery to daylight verified")

	# 4. Seamless room transitions (load_room) must never interrupt exploration loop
	var music_node = v.music
	v.load_room(3, 2)
	await physics_frame
	_step_dawn(s, 30, dt)
	assert(v.music == music_node and v.music.explore_player.playing and v.music.base_blend >= 0.99, "Room transition must keep valley music continuous")
	print("PASS 4: Cross-room continuity intact (room=", v.room, ")")

	# 5. Return up stairs to Act 1 road -> valley music stops cleanly and road music resumes
	v.load_room(0, 1)
	await physics_frame
	v.hero.position = Vector2(300.0, 0.0)
	r.close_grove(s)
	await physics_frame
	_step_dawn(s, 45, dt)
	assert(s.morning_music.valley_yield == 0.0 and s.morning_music._has_active_audio(), "Act 1 music should resume cleanly on road")
	print("PASS 5: Return to road cleanly hands BGM back to Act 1")

	s.queue_free()
	await physics_frame

	# 6. Standalone valley: Boss Room 34 ignores skirmish; regular enemy room triggers skirmish; TitleAudioBridge hold works
	var sv = preload("res://valley/valley.tscn").instantiate()
	sv.trial = true
	root.add_child(sv)
	await physics_frame
	sv.load_room(34, 32)
	await physics_frame
	assert(sv.mobs.size() == 1 and sv.mobs[0].boss, "Room 34 should spawn Flowering Stag boss in standalone valley")
	sv.hero.position = sv.mobs[0].position - Vector2(300.0, 0.0)
	_step_valley(sv, 180, dt)
	assert(sv.music.base_blend >= 0.99 and is_zero_approx(sv.music.skirmish_blend), "Stag boss must not falsely trigger normal skirmish layer")
	print("PASS 6a: Stag boss Room 34 excluded from skirmish layer")

	# Regular enemy room (Room 3; keep hero invulnerable during passive proximity test)
	sv.state.cut = true # Both the slope and the root bridge are beyond the briars.
	sv.load_room(3, 2)
	await physics_frame
	assert(sv.mobs.size() >= 1 and not sv.mobs[0].boss and not sv.mobs[0].thorn, "Room 3 should spawn regular valley enemies")
	sv.inv = 20.0
	sv.hero.position = sv.mobs[0].position - Vector2(220.0, 0.0)
	_step_valley(sv, 160, dt)
	assert(sv.music.skirmish_blend >= 0.95, "Regular valley enemy should fade skirmish layer in, got %f" % sv.music.skirmish_blend)
	print("PASS 6b: Regular enemy room triggers skirmish layer (", snappedf(sv.music.skirmish_blend, 0.01), ")")

	# TitleAudioBridge hold check
	var bridge := TitleAudioBridge.get_inst()
	await physics_frame
	bridge.begin_blowout()
	_step_valley(sv, 110, dt)
	assert(not sv.music.active and not sv.music.started, "TitleAudioBridge hold must keep valley music quiet")
	bridge.stop_all_immediately()
	_step_valley(sv, 160, dt)
	assert(sv.music.active and sv.music.started and sv.music.base_blend >= 0.95, "Valley music must fade in after TitleAudioBridge finishes")
	print("PASS 6c: TitleAudioBridge hold & release verified")

	sv.load_room(2, 1)
	sv.inv = 20.0
	sv.hero.position = sv.point(sv.CROW_HOME - 520.0)
	sv.follow(1.0)
	_step_valley(sv, 130, dt)
	assert(sv.mobs.any(func(m): return m.crow != null) and sv.music.engaged and sv.music.skirmish_blend >= 0.95)
	print("PASS 6d: Alert crow starts skirmish layer")

	sv.queue_free()
	await physics_frame
	print("ALL VALLEY MUSIC CHECKS PASSED")
	quit(0)
