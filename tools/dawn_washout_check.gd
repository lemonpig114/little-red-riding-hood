extends SceneTree
## Real opening scene, normal launcher renderer; only camera changes for the
## explicitly labelled inspection close-up. No player or collision overrides.
const QA := "res://../exports/dawn/washout_refine/"
const TOP := 55.0
const PLATFORM_LEFT := 4910.0
const PLATFORM_RIGHT := 5630.0
const ASSET := "res://opening/art/washout.png"
var s: Node2D
var hero: CharacterBody2D
var trunk: Sprite2D
var pixels: Image
var errors: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func require(ok: bool, error: String) -> void:
	if not ok:
		errors.append(error)
		push_error(error)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func opening() -> void:
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:
		await process_frame
	s = current_scene
	hero = s.get("hero")
	trunk = null
	for child in s.get_children():
		if child is Sprite2D and child.texture and child.texture.resource_path == ASSET:
			trunk = child
			break
	require(trunk != null, "independent PNG is not hooked up to the actual scene")
	if trunk:
		pixels = trunk.texture.get_image()
		require(pixels.get_size() == Vector2i(1200, 450), "wrong sprite interface")
		require(trunk.position == Vector2(4870, -95), "unexpected sprite position")
		require(trunk.scale.is_equal_approx(Vector2.ONE * (2.0/3.0)), "unexpected sprite scale")
		require(trunk.material is ShaderMaterial and trunk.material.shader.resource_path == "res://opening/painted.gdshader",
			"actual sprite does not use painted.gdshader")
	await frames(8)


func to_x(x: float) -> bool:
	for i in 2800:
		if hero.position.x >= x:
			return true
		Input.action_press("move_right")
		await physics_frame
	require(false, "could not reach x=%.1f, got %s" % [x, hero.position])
	return false


func on_log() -> bool:
	return hero.is_on_floor() and absf(hero.position.y - TOP) < 2.1 		and hero.position.x > PLATFORM_LEFT - 5 and hero.position.x < PLATFORM_RIGHT + 5


func png(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw()
	var result := root.get_texture().get_image().save_png(ProjectSettings.globalize_path(QA + name + ".png"))
	require(result == OK, "screenshot save failed: " + name)


func visible_top(x: float) -> float:
	if not pixels:
		return INF
	var ux := clampi(roundi((x - trunk.position.x) / trunk.scale.x),0,pixels.get_width()-1)
	for y in range(206, 270):
		if pixels.get_pixel(ux, y).a > .74:
			return y * trunk.scale.y + trunk.position.y
	return INF


func foot(label: String) -> void:
	var x := hero.position.x
	var y := hero.position.y
	var top := visible_top(x)
	print("%s x=%.2f foot=%.2f sprite=%.2f delta=%.2f" % [label, x, y, top, top-y])
	require(on_log(), label + " was not grounded on the one-way platform")
	require(absf(top - TOP) <= 3.0, label + " sprite crest exceeds 3 world pixels from collision")
	require(absf(top - y) <= 3.0, label + " visible contact exceeds 3 world pixels from foot")


func close_comparison() -> void:
	var camera: Camera2D = s.get("cam")
	var old_position := camera.position
	var old_zoom := camera.zoom
	var actual: Texture2D = trunk.texture
	var captions: Control = s.get("captions")
	s.set("auto_test",true)
	captions.hide()
	camera.position = Vector2(5270, 16)
	camera.zoom = Vector2.ONE * 2.18
	camera.reset_physics_interpolation()
	camera.force_update_scroll()
	await process_frame
	await process_frame
	png("26_close")
	for v in ["10_model", "11_hybrid"]:
		var filename := ProjectSettings.globalize_path(QA + v + ".png")
		if FileAccess.file_exists(filename):
			var image := Image.load_from_file(filename)
			trunk.texture = ImageTexture.create_from_image(image)
			await process_frame
			await process_frame
			png("26_close_" + v)
	trunk.texture = actual
	camera.position = old_position
	camera.zoom = old_zoom
	camera.force_update_scroll()
	captions.show()
	s.set("auto_test",false)
	await physics_frame


func jump_route() -> void:
	await opening()
	if not trunk:
		return
	var worst := 0.0
	var worst_x := 0.0
	for x in range(int(PLATFORM_LEFT), int(PLATFORM_RIGHT)+1):
		var d := absf(visible_top(x) - TOP)
		if d > worst:
			worst = d
			worst_x = x
	print("crest: max alpha-edge error %.2f world px at x=%d" % [worst,worst_x])
	require(worst <= 3.0, "whole collision crest exceeds 3 world pixels")
	Input.action_press("move_right")
	if not await to_x(4670.0):
		return
	png("20_approach")
	if not await to_x(4710.0):
		return
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	var airborne := false
	var landed := false
	for i in 156:
		await physics_frame
		if not hero.is_on_floor() and hero.position.y < TOP - 2:
			airborne = true
		if airborne and on_log():
			landed = true
			break
	require(landed and hero.position.x < 5200.0, "no jump landing at the heavy left end")
	if not landed:
		return
	foot("left landing")
	png("21_left_landing")
	if OS.get_cmdline_user_args().has('motion'):
		if not await to_x(5080.0):
			return
		for i in 12:
			await frames(3)
			png('30_motion_%02d' % i)
	if not await to_x(5265.0):
		return
	Input.action_release("move_right")
	await frames(16)
	foot("stood in middle")
	png("22_middle_panorama")
	await close_comparison()
	Input.action_press("move_right")
	if not await to_x(5592.0):
		return
	Input.action_release("move_right")
	await frames(14)
	foot("stood at right end")
	png("23_right")
	Input.action_press("move_right")
	if not await to_x(5692.0):
		return
	Input.action_release("move_right")
	await frames(22)
	print("left log towards right bank x=%.2f y=%.2f" % [hero.position.x, hero.position.y])
	require(hero.is_on_floor() and absf(hero.position.y - s.call("floor_at",hero.position.x)) < 3.0,
		"could not dismount right onto the road")


func lower_route() -> void:
	await opening()
	Input.action_press("move_right")
	if not await to_x(5290.0):
		return
	var expected: float = s.call("floor_at",hero.position.x)
	print("ditch bottom x=%.2f foot=%.2f road=%.2f" % [hero.position.x,hero.position.y,expected])
	require(hero.is_on_floor() and absf(hero.position.y - expected) < 2.0 and hero.position.y > 170,
		"lower path did not pass beneath the log")
	png("24_ditch")
	if not await to_x(5710.0):
		return
	Input.action_release("move_right")
	await frames(20)
	print("climbed out on lower route x=%.2f y=%.2f" % [hero.position.x,hero.position.y])
	require(hero.is_on_floor(), "lower path could not reach the right bank")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(QA))
	await jump_route()
	Input.action_release("move_right")
	Input.action_release("jump")
	await lower_route()
	Input.action_release("move_right")
	for sound in [s.get("birds"),s.get("foot")]:
		sound.stop()
	unload_current_scene()
	for i in 8:
		await process_frame
	print("WASHOUT ", "PASS" if errors.is_empty() else "FAIL ", errors)
	quit(0 if errors.is_empty() else 1)

