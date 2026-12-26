extends SceneTree

const DT := 1.0 / 60.0

func _initialize() -> void:
	run.call_deferred()


func _step_dawn(s, frames: int) -> void:
	for _i in frames:
		s.step(DT, 0.0, false)


func _capture(tag: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for _i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var out := ProjectSettings.globalize_path("res://../exports/valley/death_audio/")
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out + tag + ".png")


func run() -> void:
	var sm = SaveStore.get_inst()
	sm.set_storage_root(ProjectSettings.globalize_path("res://../exports/valley/death_audio/test_" + str(OS.get_process_id())))
	var s = preload("res://opening/dawn.tscn").instantiate()
	s.auto_test = true
	root.add_child(s)
	current_scene = s
	await physics_frame

	var start = sm.start_new_journey(1)
	assert(start.ok)
	sm.consume_pending_load()
	s.morning.active = true
	s.morning.drawn = true
	s.spur.cut = true
	s.spur.restore_grove(s, 0, -1, Vector2(723.0, -3.0), 1)
	s.curtain.hide()
	var v = s.spur.valley
	v.bench.commit(v)

	# 1. Verify all 8 death WAV streams loaded cleanly on SFX bus
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	assert(sfx_bus >= 0, "SFX bus must exist")
	assert(v.rewind.DEATH_SFX.size() == 8, "Expected 8 death WAV tracks")
	for key in v.rewind.DEATH_SFX:
		var p: AudioStreamPlayer = v.rewind.death_players.get(key)
		assert(is_instance_valid(p) and p.stream != null, "Missing death SFX stream for %s" % key)
		assert(p.bus == &"SFX", "Death SFX %s must route to SFX bus" % key)
		assert(p.process_mode == Node.PROCESS_MODE_INHERIT, "Death SFX %s must pause with tree" % key)
	print("PASS 1: All 8 death WAV streams loaded on SFX bus")

	# 2. Grounded combat death on Old Post Bridge (stone) from hp == 1 twilight skirmish
	v.load_room(1, 0)
	v.hero.position = Vector2(4910.0, v.Portal.DECK_Y - 3.0)
	v.hero._set_facing(1)
	v.hp = 1
	v.inv = 5.0
	_step_dawn(s, 180)
	assert(v.music.started and v.music.base_blend >= 0.99, "Valley music should be fully active before death")
	assert(v.music.skirmish_blend >= 0.95 and v.music.twilight_blend >= 0.95, "Bridge hp==1 combat should engage skirmish + twilight")

	v.inv = 0.0
	v.hurt(-1)
	assert(v.hp == 0 and v.rewind.active)
	# Must vacuum-duck BGM immediately without hard-cut
	assert(v.music.death_fading and v.music.started and v.music.base_blend < 0.60, "BGM must vacuum-duck smoothly on fatal freeze")
	assert(v.rewind.sfx_log.size() == 1 and v.rewind.sfx_log[0][1] == "crack", "Hairline crack must fire immediately on freeze")
	assert(v.rewind.death_players["crack"].playing, "Crack player must be playing")

	var frames := 0
	var saw_chroma_peak := 0.0
	var saw_linger_chroma := 0.0
	var saw_freeze_pose := -1.0
	while v.rewind.active and frames < 560:
		s.step(DT, 0.0, false)
		frames += 1
		if frames == 5:
			saw_freeze_pose = v.rewind.pose_age
			assert(is_zero_approx(saw_freeze_pose), "Pose must stay frozen during Beat 0")
			await _capture("shot_01_freeze")
		if frames == 15:
			saw_chroma_peak = float(v.paper.get_shader_parameter("death_chroma"))
			assert(saw_chroma_peak > 0.65, "Chromatic shockwave must peak on slow-mo burst, got %f" % saw_chroma_peak)
			assert(v.rewind.pose_age > 0.0 and v.rewind.pose_age < 0.08, "Slow-mo pose must crawl gently after freeze")
			await _capture("shot_02_shatter_burst")
		if frames == 30:
			await _capture("shot_02b_blood_shards")
		if frames == 78:
			await _capture("shot_03_slowmo_kneel")
		if frames == 124:
			saw_linger_chroma = float(v.paper.get_shader_parameter("death_chroma"))
			assert(saw_linger_chroma > 0.12, "Subtle prism chromatic aura must still linger past 2.05s, got %f" % saw_linger_chroma)
			await _capture("shot_04_linger_210s")
		if frames == 70:
			assert(not v.music.death_fading and not v.music.started, "BGM fade must finish cleanly by ~1.1s")
	assert(frames in [521, 522, 523, 524, 525, 526], "Total 3-beat death+watch duration must stay 521-526 frames, got %d" % frames)

	var keys: Array = v.rewind.sfx_log.map(func(row): return row[1])
	assert(keys == ["crack", "shatter_burst", "bridge", "knee1_stone", "knee2"], "Expected exact 3-beat bridge cue order, got %s" % str(keys))
	assert(absf(float(v.rewind.sfx_log[1][0]) - 0.14) < 0.03, "Shatter burst timing mismatch")
	assert(absf(float(v.rewind.sfx_log[2][0]) - 0.72) < 0.03, "Bridge cue timing mismatch")
	assert(float(v.rewind.sfx_log[3][0]) > 1.05 and float(v.rewind.sfx_log[3][0]) < 1.50, "Slow-mo first knee timing mismatch")
	assert(float(v.rewind.sfx_log[4][0]) > float(v.rewind.sfx_log[3][0]) + 0.15, "Second knee must follow first knee")
	# All paper death uniforms must reset cleanly to 0 on watch/respawn
	for u in ["death_freeze", "death_wave", "death_chroma", "death_drain"]:
		assert(is_zero_approx(float(v.paper.get_shader_parameter(u))), "Paper uniform %s must reset to 0" % u)
	for p in v.rewind.death_players.values():
		assert(not p.playing, "All death SFX players must stop cleanly on dawn respawn")
	for p in v.rewind.players.values():
		assert(not p.playing, "All watch players must stop cleanly on dawn respawn")
	_step_dawn(s, 60)
	assert(v.music.started and not v.music.death_fading and v.music.base_blend > 0.35, "Explore music must resume cleanly after dawn respawn")
	print("PASS 2: Bridge 3-beat death cues ", keys, " frames=", frames, " peak_ca=", snappedf(saw_chroma_peak, 0.01), " linger_ca=", snappedf(saw_linger_chroma, 0.01))

	# 3. Grounded grass death in Room 0 -> verifies surface-aware knee1_grass
	v.load_room(0, -1)
	v.hero.position = Vector2(723.0, v.floor_at(723.0) - 3.0)
	_step_dawn(s, 10)
	v.hp = 1
	v.inv = 0.0
	v.hurt(1)
	for _i in 110:
		s.step(DT, 0.0, false)
	var grass_keys: Array = v.rewind.sfx_log.map(func(row): return row[1])
	assert(grass_keys == ["crack", "shatter_burst", "bridge", "knee1_grass", "knee2"], "Expected grass surface cues, got %s" % str(grass_keys))
	while v.rewind.active:
		s.step(DT, 0.0, false)
	print("PASS 3: Room 0 grass death cues ", grass_keys)

	# 4. Mid-air death on bridge -> freeze in mid-air, shatter burst, slow-mo landing, then kneel
	v.load_room(1, 0)
	v.hero.position = Vector2(4910.0, v.Portal.DECK_Y - 140.0)
	v.hero.velocity = Vector2(0.0, -40.0)
	v.hp = 1
	v.inv = 0.0
	v.hurt(-1)
	assert(not v.rewind.grounded and v.rewind.sfx_log.size() == 1 and v.rewind.sfx_log[0][1] == "crack")
	for _i in 160:
		s.step(DT, 0.0, false)
	var air_keys: Array = v.rewind.sfx_log.map(func(row): return row[1])
	assert(air_keys[0] == "crack" and air_keys[1] == "shatter_burst" and "knee1_stone" in air_keys and "knee2" in air_keys and "bridge" in air_keys, "Expected mid-air 3-beat cues, got %s" % str(air_keys))
	while v.rewind.active:
		s.step(DT, 0.0, false)
	print("PASS 4: Mid-air bridge death cues ", air_keys)

	sm.clear_session()
	unload_current_scene()
	for _i in 4:
		await process_frame
	print("ALL 3-BEAT DEATH AUDIO & VFX CHECKS PASSED")
	quit(0)
