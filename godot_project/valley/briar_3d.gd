extends Node2D
# Sculpted 3D wild dog-rose briar hedge & persistent sheared root-mounds loaded
# from Blender (grove/portal_briar.glb) and synced to Whiteflower Valley's
# canopy and day/dusk/night lighting. Each cane pivots at its own sword-cut plane.
const MODEL = preload("grove/portal_briar.glb")
const SHADER = preload("briar_wood.gdshader")
const BARK = preload("res://opening/midground/textures/bark_oak.png")
const GRAIN = preload("res://opening/midground/textures/terrain_forest_meadow.png")

var view = preload("res://scripts/scenery_view.gd").new()
var sun = DirectionalLight3D.new()
var wood = ShaderMaterial.new()
var canes: Array = []
var chips: Array = []
var rng = RandomNumberGenerator.new()
var age = -1.
var clock = 0.
var open = false
var last_loss := -1.
var _in_view := true

func build(cut):
	open = cut
	rng.seed = 384691
	view.size = Vector2i(896, 960)
	view.transparent_bg = true
	view.gui_disable_input = true
	view.world_3d = World3D.new()
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)

	var cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 960.
	cam.position = Vector3(0, 386, 1000)
	cam.near = 10.
	cam.far = 2200.
	view.add_child(cam)
	cam.reset_physics_interpolation()

	sun.rotation_degrees = Vector3(-42, 34, 0)
	sun.light_color = Color.WHITE
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 1750.
	sun.shadow_bias = 0.032
	sun.shadow_normal_bias = 1.2
	view.add_child(sun)

	wood.shader = SHADER
	wood.set_shader_parameter("bark_tex", BARK)
	wood.set_shader_parameter("grain_tex", GRAIN)
	wood.set_shader_parameter("world_origin", Vector3(position.x * .01, -position.y * .01, 0.))
	wood.set_shader_parameter("unit_to_metre", 0.01)
	wood.set_shader_parameter("is_hoist", false)

	var picture = Sprite2D.new()
	picture.texture = view.get_texture()
	picture.position.y = -386.
	add_child(picture)

	var scene_root = MODEL.instantiate()
	view.add_child(scene_root)
	canes.clear()
	chips.clear()

	var cane_map: Dictionary = {}
	var chip_map: Dictionary = {}
	for part in scene_root.find_children("*", "MeshInstance3D", true, false):
		part.material_override = wood
		var nm = String(part.name)
		if nm.begins_with("Cane_"):
			var idx = int(nm.substr(5))
			cane_map[idx] = part
		elif nm.begins_with("Chip_"):
			var cidx = int(nm.substr(5))
			chip_map[cidx] = part

	for i in 7:
		if cane_map.has(i):
			var cane: MeshInstance3D = cane_map[i]
			if cut:
				cane.queue_free()
			else:
				cane.set_meta("base", cane.position)
				canes.append(cane)

	for i in 18:
		if chip_map.has(i):
			var chip: MeshInstance3D = chip_map[i]
			if cut:
				chip.queue_free()
			else:
				chip.position = Vector3(rng.randf_range(-116., 113.), rng.randf_range(99., 332.), 105.)
				chip.visible = false
				chips.append(chip)

	set_day_loss(0.)

func set_day_loss(loss: float, canopy_tex: Texture2D = null):
	if canopy_tex != null:
		wood.set_shader_parameter("canopy", canopy_tex)
	if is_equal_approx(loss, last_loss) and canopy_tex == null:
		return
	last_loss = loss
	sun.rotation_degrees = preload("sky_direction.gd").angles(loss)
	wood.set_shader_parameter("day_loss", loss)
	if not _in_view:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func sync_view(cam_x: float):
	var near = absf(cam_x - position.x) < 1950. or age >= 0.
	if near != _in_view:
		_in_view = near
		view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if near else SubViewport.UPDATE_DISABLED

func sever():
	age = 0.
	_in_view = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	for chip in chips:
		chip.visible = true

func advance(dt):
	if open:
		return
	clock += dt
	if age >= 0.:
		age += dt
	for i in canes.size():
		var stem = canes[i]
		var u = smoothstep(.013 * i, .37 + .013 * i, age)
		var base: Vector3 = stem.get_meta("base")
		var side = signf(base.x) if absf(base.x) > 0.1 else 1.
		# Clear the lane with a brief recoil, then drop into the verge in depth.
		stem.position = base + Vector3(side * 76. * u, 34. * sin(PI * u) - 46. * u * u, -90. * u)
		stem.rotation.z = .008 * sin(clock * 1.6 + i * 3.4) - side * u * (.52 + i * .04)
		stem.rotation.x = u * (1.07 if i % 2 else -1.18)
		stem.scale = Vector3.ONE * maxf(.001, 1. - smoothstep(.54, 1., u))
	if age < 0.:
		return
	for i in chips.size():
		var chip = chips[i]
		chip.position += Vector3((i - 8) * 36., 176. - i * 9. - 2450. * age, 0.) * dt
		chip.rotation.z += dt * (i - 9) * 1.8
		chip.rotation.y += dt * 8.
		chip.scale = Vector3.ONE * maxf(.001, 1. - smoothstep(.28, .56, age))
	if age >= .56:
		open = true
		age = -1.
		for piece in canes + chips:
			piece.queue_free()
		canes.clear()
		chips.clear()

func _draw():
	var dim = 1. + .35 * smoothstep(.25, .75, maxf(0., last_loss))
	var col = Color(.07, .08, .10, minf(.46, .22 * dim))
	for s in [-1, 1]:
		for i in 6:
			draw_set_transform(Vector2(142 * s, 2), .022 * s, Vector2(1., .12))
			draw_circle(Vector2.ZERO, 154. - i * 17., Color(col, .08 * dim))
	draw_set_transform(Vector2.ZERO)
