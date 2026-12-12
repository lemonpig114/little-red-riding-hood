extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("res://../art/black_wolf/v2/" + filename + ".png"))


func run() -> void:
	var scene := load("res://scenes/main.tscn").instantiate() as Node2D
	root.add_child(scene)
	current_scene = scene
	var wolf = scene.get_node("BlackWolf")
	var player = scene.get_node("Player")
	var camera = player.get_node("Camera2D")
	var origin: Vector2 = wolf.position
	var graphics := DisplayServer.get_name() != "headless"
	# Let the existing walker move out of the test area.
	await create_timer(1.9).timeout
	player.position.x = origin.x - 425.0
	player.reset_physics_interpolation()
	player._sfx_panel.toggle_panel()
	camera.offset.x = 216.0
	player._adjust_camera_zoom(0.30)
	camera.reset_smoothing()
	for i in 18:
		await process_frame
	if graphics:
		await snap("game")
	assert(wolf.is_alive() and wolf.infinite_hp)
	assert(wolf._hp == wolf.max_hp)
	assert(not player._apply_melee_hit(20, 108.0, -260.0, 10.0, 0.0, false, 0))
	assert(wolf.melee_contact(Rect2(origin + Vector2(-294, -166), Vector2(70, 50)), origin.x - 360, 51, 1).is_finite())
	assert(not wolf.melee_contact(Rect2(origin + Vector2(-290, -260), Vector2(54, 40)), origin.x - 360, -60, 1).is_finite())
	Input.action_press("attack")
	await physics_frame
	await physics_frame
	Input.action_release("attack")
	for i in 60:
		if not wolf._wounds.is_empty():
			break
		await physics_frame
	assert(not wolf._wounds.is_empty())
	if graphics:
		await create_timer(0.037).timeout
		await snap("game_hit")
	await create_timer(0.8).timeout
	assert(player._apply_melee_hit(999999, 178.0, -132.0, 56.0, -24.0, false, 0))
	assert(wolf._hp == wolf.max_hp and wolf.is_alive() and wolf._wounds.size() == 1)
	assert(wolf._wounds[0].pos.x < -210)
	for i in 16:
		await process_frame
	assert(player._apply_directional_melee_hit(2999, -26, 183, -138, 76, 30, true, 0.03, 5, 40, 1.0, Vector2.RIGHT))
	player._apply_pierce_burst_hit([10000, 20000, 40000], 244, -136, 56, 0)
	assert(wolf._pending_pops.size() == 2)
	for i in 4:
		wolf.take_hit(100000000, -1, 12.0, true, 0, wolf.global_position + Vector2(98,-150))
	await create_timer(1.25).timeout
	assert(wolf._hp == wolf.max_hp and wolf.is_alive() and wolf.position == origin)
	assert(wolf._pending_pops.is_empty() and not wolf._reacting)
	print("WOLF_OK ", wolf._hp, " ", wolf.position)
	scene.queue_free()
	await process_frame
	await process_frame
	if not graphics:
		# Fixed-step runs can finish before the audio mixer releases the ambience.
		OS.delay_msec(120)
		await process_frame
	quit()


