extends SceneTree
# Real physics & visual verification for the 3 walkable mossy Dartmoor granite boulders at Stage 1 shoulder.
# Run from godot_project:
#   Godot_console --audio-driver Dummy --windowed --resolution 1280x720 --path . --fixed-fps 60 --script ..\tools\whiteflower_boulder_check.gd -- survey
const OUT_DIR = "res://../exports/valley/whiteflower_pass/boulders"

func _initialize():
	if "survey" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	go.call_deferred()

func snap(tag: String, v):
	for i in 10:
		await physics_frame
		v.step(1.0 / 60.0, 0.0, false, false, false, false, false, false)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(OUT_DIR + "/" + tag + ".jpg")
	root.get_texture().get_image().save_jpg(path, 0.92)
	print("BOULDER_SHOT ", tag, " hero=", v.hero.position, " on_floor=", v.hero.is_on_floor(), " support=", v.portal.support(v.hero))

func go():
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:
		await process_frame
	var s = current_scene
	s.morning.active = true
	s.morning.drawn = true
	s.spur.cut = true
	s.spur.restore_grove(s, 2, 1, Vector2(7380, -140), 1)
	s.set_physics_process(false)
	s.curtain.hide()
	var v = s.spur.valley
	v.set_physics_process(false)
	assert(v.portal != null and v.portal.boulders.size() == 3)

	# 1. Stand at the base path right in front of the forward boulders (verify smooth pass-through & framing)
	v.hero.position = Vector2(7740, v.Portal.pass_y(7740) - 1.0)
	v.hero.velocity = Vector2.ZERO
	v.hero._set_facing(1)
	v.camera.position = Vector2(7820, -560)
	v.camera.reset_smoothing()
	await snap("01_base_path", v)
	assert(v.hero.is_on_floor() and absf(v.hero.position.y - v.Portal.pass_y(7740)) < 3.0)

	# 2. Real physics jump from Hollow Exit (x=7400) onto Stone 1 (x=7465..7735, y=-332)
	v.hero.position = Vector2(7400, v.Portal.pass_y(7400) - 1.0)
	v.hero.velocity = Vector2.ZERO
	v.hero._set_facing(1)
	var landed1 := false
	for i in 120:
		await physics_frame
		var jump := (i == 6)
		var axis := 1.0 if i < 24 else 0.0
		v.step(1.0 / 60.0, axis, jump, false, false, false, false, false)
		if v.hero.is_on_floor() and v.portal.support(v.hero) == v.portal.boulders[0]:
			landed1 = true
			break
	print("TIER1 landed=", landed1, " pos=", v.hero.position)
	assert(landed1 and absf(v.hero.position.y - (-332.0)) < 3.0)
	await snap("02_on_stone1", v)

	# 3. Real physics jump from Stone 1 onto Tall Capstone Stone 2 (x=7670..7980, y=-488)
	var landed2 := false
	for i in 120:
		await physics_frame
		var jump := (i == 4)
		var axis := 1.0 if i < 28 else 0.0
		v.step(1.0 / 60.0, axis, jump, false, false, false, false, false)
		if v.hero.is_on_floor() and v.portal.support(v.hero) == v.portal.boulders[1]:
			landed2 = true
			break
	print("TIER2 landed=", landed2, " pos=", v.hero.position)
	assert(landed2 and absf(v.hero.position.y - (-488.0)) < 3.0)
	await snap("03_on_stone2_top", v)

	# 4. Walk/hop east from Stone 2 down onto Stone 3 (x=7880..8155, y=-396)
	var landed3 := false
	for i in 120:
		await physics_frame
		var axis := 1.0 if v.hero.position.x < 8020.0 else 0.0
		v.step(1.0 / 60.0, axis, false, false, false, false, false, false)
		if v.hero.is_on_floor() and v.portal.support(v.hero) == v.portal.boulders[2]:
			landed3 = true
			break
	print("TIER3 landed=", landed3, " pos=", v.hero.position)
	assert(landed3 and absf(v.hero.position.y - (-396.0)) < 3.0)
	await snap("04_on_stone3", v)

	# 5. Intentional S + Space drop-through from Stone 3 right back to the dirt slope below!
	var dropped := false
	for i in 60:
		await physics_frame
		v.step(1.0 / 60.0, 0.0, i == 0, false, false, false, false, false, i < 4)
		if v.hero.is_on_floor() and v.portal.support(v.hero) != v.portal.boulders[2] and absf(v.hero.position.y - v.Portal.pass_y(v.hero.position.x)) < 4.0:
			dropped = true
			break
	print("DROP_BACK dropped=", dropped, " pos=", v.hero.position)
	assert(dropped)

	print("PASS_BOULDER_CHECK all 3 walkable tiers + drop-through verified!")
	quit(0)
