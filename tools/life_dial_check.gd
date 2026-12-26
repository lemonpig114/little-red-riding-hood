extends SceneTree
## --path godot_project --resolution 1920x1080 --fixed-fps 60 --script ../tools/life_dial_check.gd -- survey --save-root=user://life_dial_check/
## Add --headless BEFORE --script to run only the gameplay assertions.

const DT := 1. / 60.
const OUT := "res://../exports/valley/life_dial/"
var scene
var valley
var capture := false
var output_dir := OUT

func _initialize():
	var args := OS.get_cmdline_user_args()
	if "survey" not in args or "--save-root=user://life_dial_check/" not in args:
		push_error("Use -- survey --save-root=user://life_dial_check/")
		quit(2)
		return
	run.call_deferred()

func advance(frames: int):
	for i in frames:
		await physics_frame
		scene.step(DT, 0., false)

func press(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	for down in [true, false]:
		event.pressed = down
		scene.spur.grove_input(event)

func shot(tag: String, detail := false):
	print(tag, " HP ", valley.hp, "/", valley.max_hp(), " winding ", valley.winding.charge,
			" light ", valley.daylight_loss)
	if not capture:
		return
	await RenderingServer.frame_post_draw
	var dial = valley.life_dial
	var hidden := tag in ["bench", "map", "night", "idle"]
	assert(dial.is_visible_in_tree() == (not hidden), tag + " dial visibility")
	if not hidden:
		assert(dial._hp == valley.hp and dial._charge == valley.winding.charge)
		assert(dial._max == valley.max_hp())
		if tag == "midnight":
			assert(is_equal_approx(dial._hand, TAU))
		elif tag in ["hp3", "hp2", "hp1", "max6_last", "q_chime"]:
			assert(is_equal_approx(dial._hand, TAU * (1. - float(valley.hp) / valley.max_hp())))
	var image := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(output_dir + tag)
	var error := image.save_png(path + ".png")
	assert(error == OK)
	if detail:
		var corner := image.get_region(Rect2i(0, 0, roundi(image.get_width() * .25), roundi(image.get_height() * .22)))
		error = corner.save_png(path + "_hud.png")
		assert(error == OK)

func run():
	capture = DisplayServer.get_name() != "headless"
	assert(SaveStore.get_inst().dev_isolated and not root.get_node("GameSettings").low_quality)
	if capture:
		if root.size != Vector2i(1920, 1080):
			output_dir += "%dx%d/" % [root.size.x, root.size.y]
		var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
		assert(error == OK)
	print("High quality / ", DisplayServer.get_name(), " / ", root.size)
	for capacity in [4, 5, 6]:
		var prev := 0.0
		for i in 101:
			var angle := preload("res://valley/life_dial.gd").hand_angle(i / 100.0, capacity)
			assert(angle > prev)
			prev = angle
		assert(is_equal_approx(prev, TAU))
	scene = preload("res://opening/dawn.tscn").instantiate()
	scene.auto_test = true
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	scene.morning.active = true
	scene.morning.drawn = true
	scene.spur.cut = true
	scene.spur.restore_grove(scene, 0, -1, Vector2(723, -3), 1)
	scene.curtain.hide()
	valley = scene.spur.valley
	valley.bench.restore(valley)
	await advance(15)
	assert(valley.bench.seated() and valley.bench.age > 4.)
	await shot("bench")

	valley.state.cleared.append(1)
	valley.load_room(1, 0)
	valley.hero.position = Vector2(5750., valley.Portal.DECK_Y - 2.)
	valley.show_time = 0.
	valley.basket_info = 0.
	var winding = valley.winding
	winding.charge = 140
	valley.follow(1.)
	valley.camera.reset_smoothing()
	await advance(35)
	assert(valley.ui.is_visible_in_tree() and valley.hero.is_on_floor() and valley.hp == 4)
	await shot("hp4", true)
	await advance(321)
	await shot("idle")
	for hp in [3, 2, 1]:
		valley.inv = 0.
		valley.hurt()
		await advance(12)
		if hp == 3: await shot("hit", true)
		await advance(63)
		assert(valley.hp == hp and is_equal_approx(valley.daylight_loss, (4 - hp) * .25))
		await shot("hp" + str(hp), hp == 1)

	press(KEY_M)
	await advance(2)
	assert(valley.map)
	await shot("map")
	press(KEY_M)
	assert(not valley.map)
	press(KEY_Q)
	await advance(roundi(winding.COMMIT / DT) - 1)
	assert(winding.active and valley.hp == 1 and winding.charge == 140)
	await shot("q_before", true)
	await advance(1)
	assert(valley.hp == 2 and winding.charge == 40)
	await shot("q_chime", true)
	await advance(38)
	assert(not winding.active)
	await shot("q_after")
	winding.charge = winding.CAPACITY
	press(KEY_Q)
	await advance(60)
	assert(winding.active and winding.elapsed < winding.COMMIT)
	valley.inv = 0.
	valley.hurt(-1, true)
	await advance(13)
	assert(not winding.active and valley.hp == 1 and winding.charge == winding.CAPACITY)
	await shot("interrupted")
	await advance(65)
	assert(is_equal_approx(valley.daylight_loss, .75))

	for points in [[13, 24, 40], [44, 50, 58]]:
		valley.state.taken.append_array(points)
		valley.hp = valley.max_hp()
		await advance(85)
		assert(valley.hp == (5 if points[0] == 13 else 6))
		await shot("max" + str(valley.hp), true)
	valley.hp = 1
	await advance(70)
	assert(is_equal_approx(valley.daylight_loss, .75))
	await shot("max6_last")
	valley.inv = 0.
	valley.hurt()
	await advance(10)
	await shot("midnight", true)
	await advance(86)
	assert(valley.hp == 0 and valley.rewind.active and not valley.ui.visible)
	await shot("night")
	unload_current_scene()
	for i in 5:
		await process_frame
	print("PASS life dial gameplay states", " and captures" if capture else " (headless)")
	quit()
