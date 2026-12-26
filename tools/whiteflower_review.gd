extends SceneTree
# Standardized mainline camera review, bidirectional seamless run check & frame-cost capture.
# Usage from godot_project:
#   Godot_console --audio-driver Dummy --windowed --resolution 1280x720 --path . --script ..\tools\whiteflower_review.gd --fixed-fps 60 -- survey <round_tag>
# Example round_tag: round1_greybox | round2_model | round3_final

var round_tag := "round1_greybox"
var out_dir := ""

func _initialize():
	var args := OS.get_cmdline_user_args()
	if "survey" not in args or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var idx := args.find("survey")
	if idx >= 0 and idx + 1 < args.size():
		round_tag = args[idx + 1]
	out_dir = "res://../exports/valley/whiteflower_pass/" + round_tag
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	go.call_deferred()

func snap_at(tag: String, v, px: float, measure: bool = false, facing: int = 1, hide_hud: bool = false):
	v.ui.visible = not hide_hud
	var py: float = v.Portal.DECK_Y if px < v.Portal.BRIDGE_END else v.Portal.pass_y(px)
	v.hero.position = Vector2(px, py - 1.0)
	v.hero.velocity = Vector2.ZERO
	v.hero._set_facing(facing)
	# Sync seamless room state to match position
	var expected_room := 1 if px < v.Portal.PASS_START else 2
	if v.room != expected_room:
		v.room = expected_room
		v.state.at = expected_room
		v.portal_exits()
	v.camera.position = v.hero.position + Vector2(facing * 168.0, -296.0)
	for j in 14:
		await physics_frame
		v.step(1.0 / 60.0, 0.0, false, false, false, false, false, false)
	var g = v.portal.vista.grove
	var pt: Vector2 = v.hero.position
	var proj: Vector2 = g.lens.unproject_position(Vector3(pt.x * 0.01, -pt.y * 0.01, 0.0))
	var err: float = (g.position + (proj - Vector2(g.view.size) * 0.5) * g.scale).distance_to(pt)
	var cost_txt := ""
	if measure:
		for k in 18:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for k in 45:
			await process_frame
		var ms := (Time.get_ticks_usec() - t0) / 45000.0
		var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		cost_txt = " ms=%.2f prims=%d draws=%d" % [ms, prims, draws]
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var save_path := ProjectSettings.globalize_path(out_dir + "/" + tag + ".jpg")
	img.save_jpg(save_path, 0.92)
	if round_tag == "round3_final" and tag in ["01_bridge_mid", "05_lookout_reveal", "06_flower_swale"]:
		var thumb := img.duplicate()
		thumb.resize(320, 180, Image.INTERPOLATE_LANCZOS)
		thumb.save_jpg(ProjectSettings.globalize_path(out_dir + "/thumb_" + tag + ".jpg"), 0.90)
	print("SHOT ", round_tag, " ", tag, " room=", v.room, " hero=", v.hero.position, " reg_err=", snappedf(err, 0.001), cost_txt)
	if err >= 0.15:
		push_error("Registration error too high: " + str(err))
		quit(3)

func go():
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:
		await process_frame
	var s = current_scene
	s.morning.active = true
	s.morning.drawn = true
	s.spur.cut = true
	# Isolated in-memory restore on Old Post Bridge (never touches formal saves)
	s.spur.restore_grove(s, 1, 0, Vector2(5050, -208), 1)
	s.set_physics_process(false)
	s.curtain.hide()
	var v = s.spur.valley
	v.set_physics_process(false)
	for m in v.mobs:
		if m.rabbit:
			m.rabbit.rest = 999.0

	# 1. Capture all 7 standardized same-camera viewpoints
	var views := [
		["01_bridge_mid", 5350.0, true, 1, false],
		["02_bridge_end", 6150.0, false, 1, false],
		["03_hollow", 7120.0, true, 1, false],
		["04_rock_shoulder", 7800.0, false, 1, false],
		["05_lookout_reveal", 8340.0, true, 1, false],
		["06_flower_swale", 9480.0, true, 1, false],
		["07_saddle_exit", 10920.0, false, 1, false],
		["08_no_hud_flower", 9480.0, false, 1, true],
	]
	for row in views:
		await snap_at(row[0], v, row[1], row[2], row[3], row[4])
	v.ui.visible = true

	# 2. Continuous bidirectional seamless traversal test: x=5400 -> 11160 -> 5400
	# Keep rabbit passive during pure traversal timing (combat is verified separately by rabbit_check & journey_check)
	for m in v.mobs:
		if m.rabbit:
			m.rabbit.rest = 999.0
	v.hero.position = Vector2(5400.0, -209.0)
	v.hero.velocity = Vector2.ZERO
	v.hero._set_facing(1)
	v.inv = 99.0
	v.room = 1
	v.state.at = 1
	v.portal_exits()
	v.camera.position = v.hero.position + Vector2(168.0, -296.0)
	v.camera.reset_smoothing()
	var prev_cam: Vector2 = v.camera.position
	var max_cam_jump := 0.0
	var max_foot_err := 0.0
	var max_shade := 0.0
	var entered_room2 := false
	var returned_room1 := false
	var saw_exit3 := false
	var reached_east := false
	var dir := 1.0
	for i in 2000:
		await physics_frame
		v.step(1.0 / 60.0, dir, false, false, false, false, false, false)
		var cam_d: float = v.camera.position.distance_to(prev_cam)
		max_cam_jump = maxf(max_cam_jump, cam_d)
		prev_cam = v.camera.position
		max_shade = maxf(max_shade, v.shade)
		if v.hero.is_on_floor() and v.hero.position.x >= v.Portal.BRIDGE_END:
			var expected_y: float = v.Portal.pass_y(v.hero.position.x)
			max_foot_err = maxf(max_foot_err, absf(v.hero.position.y - expected_y))
		if v.room == 2:
			entered_room2 = true
		if entered_room2 and v.prompt.contains("根盘口"):
			saw_exit3 = true
		if dir > 0.0 and v.hero.position.x >= 11140.0:
			reached_east = true
			dir = -1.0
		if dir < 0.0 and entered_room2 and v.room == 1 and v.hero.position.x <= 5500.0:
			returned_room1 = true
			break
	print("TRAVERSAL ", round_tag,
		" east=", reached_east, " room2=", entered_room2, " exit3=", saw_exit3,
		" back1=", returned_room1, " max_foot_err=", snappedf(max_foot_err, 0.01),
		" max_cam_step=", snappedf(max_cam_jump, 0.01), " max_shade=", max_shade)
	if not (reached_east and entered_room2 and saw_exit3 and returned_room1 and max_shade < 0.01 and max_foot_err < 5.0 and max_cam_jump < 45.0):
		push_error("Seamless bidirectional traversal check FAILED")
		quit(4)
		return
	print("PASS_REVIEW ", round_tag)
	quit(0)
