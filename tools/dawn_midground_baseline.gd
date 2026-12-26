extends SceneTree
## Capture unmodified Act I baseline stills + layer isolation shots + baseline performance stats.
var out := ProjectSettings.globalize_path("res://../exports/dawn/midground/baseline/")
var args := OS.get_cmdline_user_args()
var do_bench := "bench" in args

func _initialize() -> void:
	run.call_deferred()

func snap(label: String) -> void:
	for i in 2:
		RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	var err := img.save_png(out + label + ".png")
	if err != OK:
		push_error("Failed saving " + label)
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / (1024.0 * 1024.0)
	print("SNAP ", label, " draws=", draws, " tex_mib=", "%.2f" % vram)

func goto_stop(s, idx: int) -> void:
	s.travel.show()
	s.travel.choose(idx)
	while s.travel.loading:
		await process_frame
	for i in 12:
		await physics_frame

func walk_to_x(s, target_x: float) -> void:
	var dir := 1 if s.hero.position.x < target_x else -1
	if dir > 0:
		Input.action_press("move_right")
	else:
		Input.action_press("move_left")
	var n := 0
	while (target_x - s.hero.position.x) * dir > 2.0 and n < 1200:
		await physics_frame
		n += 1
	Input.action_release("move_right")
	Input.action_release("move_left")
	for i in 40:
		await physics_frame

func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://opening/dawn.tscn")
	await process_frame
	while not current_scene:
		await process_frame
	var s = current_scene

	if do_bench:
		# Continuous walk from house to east end measuring real wall-clock frame times across x15100..23650
		var samples: Array[float] = []
		var last_us := Time.get_ticks_usec()
		var peak_draws := 0
		var sum_draws := 0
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
		var report := "BASELINE_BENCH samples=%d avg_ms=%.3f p50=%.3f p95=%.3f p99=%.3f max=%.3f avg_draws=%.1f peak_draws=%d tex_mib=%.2f" % [
			n, avg, p50, p95, p99, mx, float(sum_draws) / maxf(1.0, float(n)), peak_draws, vram
		]
		print(report)
		var f := FileAccess.open(out + "baseline_bench.txt", FileAccess.WRITE)
		f.store_line(report)
		f.close()
	else:
		# 1. Capture key stops across Act I
		var stop_map := [
			[0, "00_home"],
			[2, "02_pasture"],
			[3, "03_forest_entry"],
			[4, "04_wolf_meet"],
			[6, "06_overlook"],
			[10, "10_flower_hill"],
			[11, "11_birch_woods"],
			[12, "12_first_river"],
			[13, "13_west_bridge"],
			[14, "14_bridge_center"],
			[15, "15_east_bridge"],
			[16, "16_east_end"],
		]
		var info_lines: PackedStringArray = []
		for item in stop_map:
			await goto_stop(s, item[0])
			info_lines.append("%s hero=%s cam=%s zoom=%s furthest=%.1f dusk=%.3f" % [
				item[1], str(s.hero.position), str(s.cam.position), str(s.cam.zoom),
				s.furthest, smoothstep(16900.0, 21100.0, s.furthest)
			])
			snap(item[1])

		# 2. Exact 01_forest.png spot: hero around x=18920
		await goto_stop(s, 11)
		await walk_to_x(s, 18915.0)
		info_lines.append("ref01_spot hero=%s cam=%s zoom=%s" % [str(s.hero.position), str(s.cam.position), str(s.cam.zoom)])
		snap("ref01_full")

		# Dissect layers at ref01_spot
		var bd = s.fork.hill.backdrop # [hills, downs, bank, sky]
		var hills_sp = bd[0][0]
		var downs_sp = bd[1][0]
		var bank_sp = bd[2][0]
		var sky_sp = bd[3][0]
		var bw = s.crossing.backwater

		# Hide foreground trees to inspect behind birches!
		var fg_trees := []
		for leaves in s.trees:
			var trunk = leaves.get_parent().get_parent()
			fg_trees.append(trunk)
			trunk.visible = false
		snap("ref01_no_fg_trees")

		# Hide bank (ford_bank) too -> see what's in downs + backwater + hills
		bank_sp.visible = false
		snap("ref01_no_bank")

		# Hide downs (ford2_downs) too -> see hills + sky + backwater
		downs_sp.visible = false
		snap("ref01_no_bank_no_downs")

		# Restore bank only (hide downs & hills & fg) -> isolate ford_bank!
		bank_sp.visible = true
		hills_sp.visible = false
		bw.visible = false
		snap("ref01_only_bank")

		# Restore downs only (hide bank & hills & fg) -> isolate ford2_downs!
		bank_sp.visible = false
		downs_sp.visible = true
		snap("ref01_only_downs")

		# Restore all
		hills_sp.visible = true
		bank_sp.visible = true
		downs_sp.visible = true
		bw.visible = true
		for t in fg_trees:
			t.visible = true

		# 3. Dissect layers at Bridge Center (stop 14)
		await goto_stop(s, 14)
		snap("bridge_full")
		for t in fg_trees:
			t.visible = false
		snap("bridge_no_fg_trees")
		bank_sp.visible = false
		snap("bridge_no_bank")
		downs_sp.visible = false
		snap("bridge_no_bank_no_downs")
		downs_sp.visible = true
		bank_sp.visible = true
		for t in fg_trees:
			t.visible = true

		# 4. Dissect layers at East Bridge (stop 15)
		await goto_stop(s, 15)
		for t in fg_trees:
			t.visible = false
		snap("east_no_fg_trees")
		bank_sp.visible = false
		snap("east_no_bank")
		bank_sp.visible = true
		for t in fg_trees:
			t.visible = true

		# 5. Also inspect 01_forest spot coordinates of backdrop planes!
		await goto_stop(s, 11)
		await walk_to_x(s, 18915.0)
		for bi in bd.size():
			var sp = bd[bi][0]
			info_lines.append("ref01 backdrop[%d] pos=%s scale=%s z=%d size=%s" % [
				bi, str(sp.position), str(sp.scale), sp.z_index, str(sp.texture.get_size())
			])
		await goto_stop(s, 14)
		for bi in bd.size():
			var sp = bd[bi][0]
			info_lines.append("bridge backdrop[%d] pos=%s scale=%s z=%d" % [
				bi, str(sp.position), str(sp.scale), sp.z_index
			])

		var f := FileAccess.open(out + "baseline_info.txt", FileAccess.WRITE)
		f.store_string("\n".join(info_lines) + "\n")
		f.close()
		print("\n".join(info_lines))

	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	for i in 4:
		await process_frame
	quit(0)
