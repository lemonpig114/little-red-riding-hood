extends SceneTree
## Complete Vulkan QA, 3D Proof Suite, Performance Benchmark, and Real-Time Gameplay Video Recorder
## for the Act I 3D Midground Rebuild.
## Usage:
##   ... --script res://../tools/dawn_midground_verify.gd -- proofs
##   ... --script res://../tools/dawn_midground_verify.gd -- bench
##   ... --script res://../tools/dawn_midground_verify.gd -- movie
var args := OS.get_cmdline_user_args()
var mode_proofs := "proofs" in args or args.is_empty()
var mode_bench := "bench" in args
var mode_movie := "movie" in args
var base_out := ProjectSettings.globalize_path("res://../exports/dawn/midground/")
var final_out := base_out + "final/"
var frames_out := base_out + "movie_frames/"
var _movie_frame := 0
var _movie_tick := 0

func _initialize() -> void:
	run.call_deferred()

func snap(path: String, label: String) -> void:
	for i in 3:
		RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	var err := img.save_png(path)
	if err != OK:
		push_error("Failed saving " + path)
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / (1024.0 * 1024.0)
	print("PROOF ", label, " draws=", draws, " tex_mib=", "%.2f" % vram)

func goto_stop(s, idx: int) -> void:
	s.travel.show()
	s.travel.choose(idx)
	while s.travel.loading:
		await process_frame
	for i in 14:
		await physics_frame

func walk_to_x(s, target_x: float) -> void:
	var dir := 1 if s.hero.position.x < target_x else -1
	if dir > 0:
		Input.action_press("move_right")
	else:
		Input.action_press("move_left")
	var n := 0
	while (target_x - s.hero.position.x) * dir > 2.0 and n < 1500:
		await physics_frame
		n += 1
	Input.action_release("move_right")
	Input.action_release("move_left")
	for i in 45:
		await physics_frame

func run() -> void:
	DirAccess.make_dir_recursive_absolute(final_out)
	change_scene_to_file("res://opening/dawn.tscn")
	await process_frame
	while not current_scene:
		await process_frame
	var s = current_scene

	if mode_bench:
		await run_bench(s)
	elif mode_movie:
		await run_movie(s)
	else:
		await run_proofs(s)

	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	for i in 4:
		await process_frame
	quit(0)


func run_bench(s) -> void:
	var samples: Array[float] = []
	var last_us := Time.get_ticks_usec()
	var peak_draws := 0
	var sum_draws := 0
	var spike_over_33 := 0
	Input.action_press("move_right")
	for step_i in 12000:
		await process_frame
		var now_us := Time.get_ticks_usec()
		var dt_ms := (now_us - last_us) / 1000.0
		last_us = now_us
		if not Input.is_action_pressed("move_right"):
			Input.action_press("move_right")
		var x: float = s.hero.position.x
		if x >= 15100.0 and x <= 23650.0:
			samples.append(dt_ms)
			if dt_ms > 33.33:
				spike_over_33 += 1
			var d := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			peak_draws = maxi(peak_draws, d)
			sum_draws += d
		if x >= s.END - 1.0 and absf(s.hero.velocity.x) < 0.1:
			break
	Input.action_release("move_right")
	samples.sort()
	var n := samples.size()
	var total := 0.0
	for v in samples:
		total += v
	var avg := total / maxf(1.0, float(n))
	var p50 := samples[int(n * 0.50)] if n > 0 else 0.0
	var p95 := samples[int(n * 0.95)] if n > 0 else 0.0
	var p99 := samples[int(n * 0.99)] if n > 0 else 0.0
	var mx := samples[n - 1] if n > 0 else 0.0
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / (1024.0 * 1024.0)
	var report := "MIDGROUND3D_BENCH samples=%d avg_ms=%.3f p50=%.3f p95=%.3f p99=%.3f max=%.3f spikes33=%d avg_draws=%.1f peak_draws=%d tex_mib=%.2f" % [
		n, avg, p50, p95, p99, mx, spike_over_33, float(sum_draws) / maxf(1.0, float(n)), peak_draws, vram
	]
	print(report)
	var f := FileAccess.open(base_out + "after_bench.txt", FileAccess.WRITE)
	f.store_line(report)
	f.close()


func run_proofs(s) -> void:
	var fg_trees := []
	for leaves in s.trees:
		fg_trees.append(leaves.get_parent().get_parent())

	# 1. Capture all Act I stops (exact matching cameras to baseline!)
	var stops := [
		[0, "00_home"], [2, "02_pasture"], [3, "03_forest_entry"], [4, "04_wolf_meet"],
		[6, "06_overlook"], [10, "10_flower_hill"], [11, "11_birch_woods"], [12, "12_first_river"],
		[13, "13_west_bridge"], [14, "14_bridge_center"], [15, "15_east_bridge"], [16, "16_east_end"],
	]
	for item in stops:
		await goto_stop(s, item[0])
		snap(final_out + item[1] + ".png", item[1])

	# 2. Exact 01_forest.png Hero Spot (x=18915) + FULL 3D Evidence Suite!
	await goto_stop(s, 11)
	await walk_to_x(s, 18915.0)
	snap(final_out + "ref01_full.png", "ref01_full")

	# 2a. Proof: turning OFF 3D midground leaves ZERO duplicate 2D forest!
	s.midground.set_enabled(false)
	await physics_frame
	snap(final_out + "ref01_3d_disabled.png", "ref01_3d_disabled")
	s.midground.set_enabled(true)
	await physics_frame

	# 2b. Hide foreground birches -> full view of ALL 3D trees, meadow, shrubs & flowers behind them!
	for t in fg_trees:
		t.visible = false
	await physics_frame
	snap(final_out + "forest_no_fg_birches.png", "forest_no_fg_birches")

	# 2c. Orbit -20 deg & +20 deg, Clay, Wireframe, Object-ID, Linear Depth
	s.midground.set_debug(0, false, -20.0, 2.0, 6.5, true)
	await physics_frame
	snap(final_out + "forest_orbit_m20.png", "forest_orbit_m20")

	s.midground.set_debug(0, false, 20.0, 2.0, 6.5, true)
	await physics_frame
	snap(final_out + "forest_orbit_p20.png", "forest_orbit_p20")

	s.midground.set_debug(1, false, 0.0, 0.0, 6.5, true)
	await physics_frame
	snap(final_out + "forest_clay.png", "forest_clay")

	s.midground.set_debug(0, true, 0.0, 0.0, 6.5, true)
	await physics_frame
	snap(final_out + "forest_wireframe.png", "forest_wireframe")

	s.midground.set_debug(2, false, 0.0, 0.0, 6.5, true)
	await physics_frame
	snap(final_out + "forest_id.png", "forest_id")

	s.midground.set_debug(3, false, 0.0, 0.0, 6.5, true)
	await physics_frame
	snap(final_out + "forest_depth.png", "forest_depth")

	# 2d. Same camera, TWO distinct sun angles (high morning sun vs low golden sunset!)
	s.midground.set_debug(0, false, 0.0, 0.0, 6.5, false)
	s.midground.debug_sun_override = true
	s.midground.debug_sun_cast = Vector2(0.24, 0.11)
	s.midground.debug_sun_dusk = 0.0
	s.midground.debug_sun_late = 0.0
	await physics_frame
	snap(final_out + "forest_sun_morning.png", "forest_sun_morning")

	s.midground.debug_sun_cast = Vector2(0.95, 0.22)
	s.midground.debug_sun_dusk = 1.0
	s.midground.debug_sun_late = 0.35
	await physics_frame
	snap(final_out + "forest_sun_sunset.png", "forest_sun_sunset")

	# 2e. Shadow Calibration Rig (vertical 3m pole + flat pad on forest floor!)
	s.midground.debug_sun_override = false
	s.midground.add_calibration_rig(190.4, 1.35, 3.6)
	await physics_frame
	snap(final_out + "shadow_calibration.png", "shadow_calibration")
	if is_instance_valid(s.midground.debug_calibration_node):
		s.midground.debug_calibration_node.queue_free()

	for t in fg_trees:
		t.visible = true

	# 3. Grandma's Cottage & Three Old Oaks (Bridge Center, stop 14) + FULL 3D Evidence Suite!
	await goto_stop(s, 14)
	snap(final_out + "cottage_official.png", "cottage_official")

	s.midground.set_enabled(false)
	await physics_frame
	snap(final_out + "bridge_3d_disabled.png", "bridge_3d_disabled")
	s.midground.set_enabled(true)
	await physics_frame

	s.midground.set_debug(0, false, -20.0, 3.0, 22.8, false)
	await physics_frame
	snap(final_out + "cottage_orbit_m20.png", "cottage_orbit_m20")

	s.midground.set_debug(0, false, 20.0, 3.0, 22.8, false)
	await physics_frame
	snap(final_out + "cottage_orbit_p20.png", "cottage_orbit_p20")

	s.midground.set_debug(1, false, 0.0, 0.0, 22.8, false)
	await physics_frame
	snap(final_out + "cottage_clay.png", "cottage_clay")

	s.midground.set_debug(0, true, 0.0, 0.0, 22.8, false)
	await physics_frame
	snap(final_out + "cottage_wireframe.png", "cottage_wireframe")

	s.midground.set_debug(2, false, 0.0, 0.0, 22.8, false)
	await physics_frame
	snap(final_out + "cottage_id.png", "cottage_id")

	s.midground.set_debug(3, false, 0.0, 0.0, 22.8, false)
	await physics_frame
	snap(final_out + "cottage_depth.png", "cottage_depth")

	# Two distinct sun angles on Grandma's Cottage from exact same bridge camera!
	s.midground.set_debug(0, false, 0.0, 0.0, 22.8, false)
	s.midground.debug_sun_override = true
	s.midground.debug_sun_cast = Vector2(0.22, 0.10)
	s.midground.debug_sun_dusk = 0.0
	s.midground.debug_sun_late = 0.0
	await physics_frame
	snap(final_out + "cottage_sun_morning.png", "cottage_sun_morning")

	s.midground.debug_sun_cast = Vector2(0.92, 0.20)
	s.midground.debug_sun_dusk = 1.0
	s.midground.debug_sun_late = 0.25
	await physics_frame
	snap(final_out + "cottage_sun_sunset.png", "cottage_sun_sunset")

	s.midground.debug_sun_override = false
	s.midground.set_debug(0, false, 0.0, 0.0, 6.5, false)

	# 4. Continuous Walk (x=18100 -> 23650) + Dusk Return Walk (23650 -> 19050)
	#    Verifies zoom transitions, bank edges, hill toes, tree roots, sky gaps, far cottage parallax & sun invariance!
	await goto_stop(s, 10)
	await walk_to_x(s, 18100.0)
	var walk_marks := [
		[19350.0, "walk_19350_river"],
		[20650.0, "walk_20650_west_bridge"],
		[21550.0, "walk_21550_bridge_mid"],
		[22550.0, "walk_22550_east_bridge"],
		[23600.0, "walk_23600_east_end"],
	]
	for wm in walk_marks:
		await walk_to_x(s, float(wm[0]))
		snap(final_out + str(wm[1]) + ".png", str(wm[1]))
	var sun_dir_before: Vector3 = s.midground.sun_light.global_basis.z
	var dusk_before: float = smoothstep(16900.0, 21100.0, s.furthest)
	await walk_to_x(s, 21550.0)
	snap(final_out + "walk_return_21550_bridge.png", "walk_return_21550_bridge")
	await walk_to_x(s, 19050.0)
	var sun_dir_after: Vector3 = s.midground.sun_light.global_basis.z
	var dusk_after: float = smoothstep(16900.0, 21100.0, s.furthest)
	snap(final_out + "dusk_return_woods.png", "dusk_return_woods")
	var sun_dot := sun_dir_before.dot(sun_dir_after)
	print("DUSK_RETURN_CHECK dusk_before=%.3f dusk_after=%.3f sun_dot=%.6f hero_x=%.1f" % [
		dusk_before, dusk_after, sun_dot, s.hero.position.x
	])
	assert(dusk_after >= 0.999, "Dusk must persist when walking back!")
	assert(sun_dot > 0.999, "Sun direction must NOT flip when turning around!")
	print("ALL_PROOFS_PASS")


func _rec_step(n_ticks: int) -> void:
	for i in n_ticks:
		await physics_frame
		_movie_tick += 1
		if _movie_tick % 2 == 0:
			RenderingServer.force_draw()
			var img := root.get_texture().get_image()
			img.save_png(frames_out + "f_%04d.png" % _movie_frame)
			_movie_frame += 1


func run_movie(s) -> void:
	## Continuous real-time Vulkan gameplay capture (30 fps = every 2nd 60Hz physics tick):
	## Birch woods (walk, stop, jump) -> tree gaps showing river -> west bridge -> bridge center
	## (Grandma's cottage & 3 oaks) -> east bridge -> turn around & return onto bridge in sunset!
	DirAccess.make_dir_recursive_absolute(frames_out)
	await goto_stop(s, 11) # x=18580 (Birch Woods!)
	_movie_frame = 0
	_movie_tick = 0

	# 1. Walk right into 01_forest.png spot (x=18580 -> 18940)
	Input.action_press("move_right")
	while s.hero.position.x < 18940.0 and _movie_tick < 400:
		await _rec_step(1)
	Input.action_release("move_right")
	# 2. Stop & admire forest wind + shadows + jump!
	await _rec_step(45)
	Input.action_press("jump")
	await _rec_step(8)
	Input.action_release("jump")
	await _rec_step(52)

	# 3. Walk right through birch woods -> river glimpses -> west bridge -> bridge center -> east bridge (x=22650)!
	Input.action_press("move_right")
	while s.hero.position.x < 22650.0 and _movie_tick < 2200:
		if not Input.is_action_pressed("move_right"):
			Input.action_press("move_right")
		await _rec_step(1)
	Input.action_release("move_right")
	await _rec_step(55)

	# 4. Turn around and walk LEFT back onto the bridge center (showing Grandma's house & sunset persistence!)
	Input.action_press("move_left")
	while s.hero.position.x > 21450.0 and _movie_tick < 2800:
		if not Input.is_action_pressed("move_left"):
			Input.action_press("move_left")
		await _rec_step(1)
	Input.action_release("move_left")
	await _rec_step(50)
	print("MOVIE_FRAMES_SAVED count=", _movie_frame, " final_x=", s.hero.position.x)
