extends SceneTree
# Mainline baseline capture for Old Post Bridge -> Whiteflower Slope.
# Run from godot_project:
#   Godot_console --path . --script ../tools/whiteflower_baseline.gd --fixed-fps 60 -- survey
const OUT_DIR = "res://../exports/valley/whiteflower_pass/baseline"

func _initialize():
	if "survey" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	go.call_deferred()

func snap(tag: String, v, measure_fps: bool = false):
	for j in 12:
		await physics_frame
	if measure_fps:
		for k in 20:
			await process_frame
		var t0 = Time.get_ticks_usec()
		for k in 45:
			await process_frame
		var ms = (Time.get_ticks_usec() - t0) / 45000.0
		var prims = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var calls = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print("BASELINE_COST ", tag, " ms=", snappedf(ms, 0.01), " prims=", prims, " draws=", calls)
	await RenderingServer.frame_post_draw
	var path = ProjectSettings.globalize_path(OUT_DIR + "/" + tag + ".jpg")
	root.get_texture().get_image().save_jpg(path, 0.92)
	print("BASELINE_SHOT ", tag, " room=", v.room, " hero=", v.hero.position, " cam=", v.camera.position, " zoom=", v.camera.zoom)

func go():
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:
		await process_frame
	var s = current_scene
	s.morning.active = true
	s.morning.drawn = true
	s.spur.cut = true
	# Restore directly to Old Post Bridge (room 1) via isolated in-memory state (never writes formal save)
	s.spur.restore_grove(s, 1, 0, Vector2(5200, -208), 1)
	s.curtain.hide()
	var v = s.spur.valley
	# Keep bridge rabbit idle for clean framing if present
	for m in v.mobs:
		if m.rabbit:
			m.rabbit.rest = 999.0

	# 1. Bridge middle (x=5050), Bridge end (x=6100), Existing junction (x=6680)
	for row in [["01_bridge_mid", 5050.0, true], ["02_bridge_end", 6100.0, false], ["03_existing_junction", 6680.0, true]]:
		v.hero.position = Vector2(row[1], -208.0)
		v.hero.velocity = Vector2.ZERO
		v.hero._set_facing(1)
		v.camera.position = v.hero.position + Vector2(168, -296)
		v.follow(1.0)
		v.camera.reset_smoothing()
		await snap(row[0], v, row[2])

	# 2. Switch into existing Room 2 (Whiteflower Slope) via normal load_room(2, 1)
	v.load_room(2, 1)
	v.shade = 0.0
	print("ROOM2_INFO width=", v.width, " hills=", v.hills, " pads=", v.pads, " exits=", v.exits)
	for row in [["04_slope_foot", 420.0, true], ["05_slope_waist", 2320.0, false], ["06_slope_top", 4180.0, true]]:
		var px = row[1]
		v.hero.position = Vector2(px, v.floor_at(px) - 2.0)
		v.hero.velocity = Vector2.ZERO
		v.hero._set_facing(1)
		v.camera.position = v.hero.position + Vector2(168, -296)
		v.follow(1.0)
		v.camera.reset_smoothing()
		await snap(row[0], v, row[2])

	quit(0)
