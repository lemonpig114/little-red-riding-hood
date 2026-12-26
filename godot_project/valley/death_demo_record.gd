extends SceneTree

# Records a live 60fps Forward+ Vulkan + real AudioServer demo of the 3-beat death cinematic:
#   - Old Post Bridge twilight combat (hp=1, twilight+skirmish BGM active)
#   - Stitched Rabbit genuinely coils and pounces into Little Red for the lethal blow
#   - Beat 0 hard freeze & cracks -> Beat 1 slow-mo famed-blade shatter + chromatic dispersion
#     + explosive painterly crimson blood spray -> Beat 2 weighted kneel & long reverb aftermath
#   - Pocket watch rewind -> warm dawn respawn at the woodland rest bench

const DT := 1.0 / 60.0

func _initialize() -> void:
	run.call_deferred()


func _parse_arg(prefix: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback


func run() -> void:
	var save_root := _parse_arg("--save-root=", ProjectSettings.globalize_path("res://../exports/valley/death_audio/_iso_record"))
	var sm = SaveStore.get_inst()
	sm.set_storage_root(save_root)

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

	# Place Little Red on the Old Post Bridge facing right toward the Stitched Rabbit on her final life (hp=1)
	v.load_room(1, 0)
	v.hero.position = Vector2(4920.0, v.Portal.DECK_Y)
	v.hero._set_facing(1)
	v.hp = 1
	v.inv = 4.0
	v.show_time = 0.0
	v.basket_info = 0.0
	v._update_daylight(0.0, true)

	# Keep rabbit poised to the right while music & twilight atmosphere warm up off-camera
	var foe = v.mobs[0]
	foe.position = Vector2(5340.0, v.Portal.DECK_Y)
	foe.dir = -1
	foe.rabbit.change(foe.rabbit.WAIT, 1.5)
	v.follow(1.0)
	v.camera.reset_smoothing()

	# Warm up valley twilight+skirmish music cleanly before recording visible beat (so audio is rich from frame 0!)
	for _i in 95:
		v.inv = 0.0
		foe.position = Vector2(5360.0, v.Portal.DECK_Y)
		foe.rabbit.change(foe.rabbit.WAIT, 1.5)
		s.step(DT, 0.0, false)
	v.hero.modulate.a = 1.0

	# Let the player see ~0.9s of tense twilight bridge standoff (hero solid, zero blink!) before rabbit coils & pounces!
	for i in 85:
		v.inv = 0.0
		if i < 48:
			foe.position = Vector2(5320.0, v.Portal.DECK_Y)
			foe.dir = -1
			foe.rabbit.change(foe.rabbit.WAIT, 1.0)
		if i == 48:
			# Start the real Stitched Rabbit COIL -> POUNCE telegraph straight into Little Red!
			foe.position = Vector2(5205.0, v.Portal.DECK_Y)
			foe.dir = -1
			foe.rabbit.start = foe.position.x
			foe.rabbit.end = v.hero.position.x - 40.0
			foe.rabbit.change(foe.rabbit.COIL)
		s.step(DT, 0.0, false)
		await process_frame
		if v.rewind.active:
			break

	# Safety fallback in case pounce hits a few frames after i==85
	var wait_f := 0
	while not v.rewind.active and wait_f < 60:
		v.inv = 0.0
		s.step(DT, 0.0, false)
		await process_frame
		wait_f += 1
	assert(v.rewind.active, "Stitched Rabbit pounce should have triggered death rewind")
	print("RECORD: Lethal pounce hit! Running 3-beat death + pocket watch rewind...")

	# Record every single frame of the 3-beat death + full watch rewind!
	var death_frames := 0
	while v.rewind.active and death_frames < 560:
		s.step(DT, 0.0, false)
		await process_frame
		death_frames += 1
	print("RECORD: Respawned at dawn after ", death_frames, " frames. Recording dawn reveal...")

	# Record 2.4s of warm dawn reveal & exploration BGM returning at the woodland rest bench
	for _i in 144:
		s.step(DT, 0.0, false)
		await process_frame

	print("RECORD: Complete!")
	sm.clear_session()
	unload_current_scene()
	for _i in 3:
		await process_frame
	quit(0)
