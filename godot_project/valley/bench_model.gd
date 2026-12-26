extends Node2D
# Sculpted oak-and-iron 3D bench rendered with real shadows and unified valley
# time-of-day lighting. One metre spans 158 canvas units on this puppet.
const MODEL = preload("grove/woodland_bench.glb")
const OAK = preload("bench_oak.gdshader")
const BARK = preload("res://opening/midground/textures/bark_oak.png")
const GRAIN = preload("res://opening/midground/textures/terrain_forest_meadow.png")
const METRE = 158.
const YAW = 25.
const PITCH = 6.
const SHADE = Color(.065, .040, .052, .30)

var stage = preload("res://scripts/scenery_view.gd").new()
var picture = Sprite2D.new()
var lens = Camera3D.new()
var light = DirectionalLight3D.new()
var mats: Array[ShaderMaterial] = []
var scale_factor = 1.
var shadow = Node2D.new()
var contact = 0.
var last_loss := -1.
var _in_view := true

func build(world: Node, origin: Vector2, actor_scale: float):
	position = origin
	scale_factor = actor_scale
	scale = Vector2.ONE * scale_factor
	z_index = -3
	world.add_child(self)
	stage.size = Vector2i(720, 432)
	stage.transparent_bg = true
	stage.gui_disable_input = true
	stage.world_3d = World3D.new()
	stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	stage.msaa_3d = Viewport.MSAA_4X
	add_child(stage)
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = 1.35
	lens.near = .1
	lens.far = 12.
	lens.position = Vector3(0, .43, 4.)
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stage.add_child(lens)
	light.rotation_degrees = Vector3(-48, 38, 0)
	light.light_color = Color.WHITE
	light.light_energy = 1.0
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 10.
	light.shadow_bias = 0.015
	light.shadow_normal_bias = 0.6
	stage.add_child(light)
	var bench = MODEL.instantiate()
	bench.basis = Basis(Vector3.RIGHT, deg_to_rad(PITCH)) * Basis(Vector3.UP, deg_to_rad(YAW))
	stage.add_child(bench)
	mats.clear()
	var origin_m = Vector3(origin.x * .01, -origin.y * .01, 0.)
	for part in bench.find_children("*", "MeshInstance3D", true, false):
		var m = part.mesh.surface_get_material(0)
		var name_tag = String(part.name)
		var mat = ShaderMaterial.new()
		mat.shader = OAK
		mat.set_shader_parameter("bark_tex", BARK)
		mat.set_shader_parameter("grain_tex", GRAIN)
		mat.set_shader_parameter("world_origin", origin_m)
		mat.set_shader_parameter("pigment", m.albedo_color if m else Color("7e5337"))
		mat.set_shader_parameter("plank", name_tag.begins_with("Slat") or name_tag == "Checks")
		mat.set_shader_parameter("upright", name_tag.begins_with("Linden") or name_tag == "Twine")
		mat.set_shader_parameter("worn", name_tag == "Worn")
		mat.set_shader_parameter("iron", name_tag == "Iron")
		mat.set_shader_parameter("brass", name_tag == "Brass")
		mat.set_shader_parameter("tail", name_tag == "Ribbon")
		mat.set_shader_parameter("ribbon_hem", name_tag == "RibbonHem")
		mat.set_shader_parameter("moss", name_tag.begins_with("Lichen") or name_tag == "Ivy")
		part.material_override = mat
		mats.append(mat)
	picture.texture = stage.get_texture()
	picture.scale = Vector2.ONE * METRE * lens.size / stage.size.y
	picture.position.y = -lens.position.y * METRE + 4.
	add_child(picture)
	shadow.z_index = 1
	add_child(shadow)
	shadow.draw.connect(_contact)
	set_day_loss(0.)

func set_day_loss(loss: float, canopy_tex: Texture2D = null):
	if canopy_tex != null:
		for mat in mats:
			mat.set_shader_parameter("canopy", canopy_tex)
	if is_equal_approx(loss, last_loss) and canopy_tex == null:
		return
	last_loss = loss
	# Shift directional light from morning upper-left -> midday -> low warm west dusk -> cool moonlit angle
	light.rotation_degrees = preload("sky_direction.gd").angles(loss)
	for mat in mats:
		mat.set_shader_parameter("day_loss", loss)
	if not _in_view:
		stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()
	shadow.queue_redraw()

func sync_view(cam_x: float):
	var near = absf(cam_x - position.x) < 1900.
	if near != _in_view:
		_in_view = near
		stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if near else SubViewport.UPDATE_DISABLED

func _draw():
	var dim = 1. + .35 * smoothstep(.25, .75, maxf(0., last_loss))
	var col = Color(SHADE.r * .6, SHADE.g * .65, SHADE.b * .9, minf(.55, SHADE.a * dim))
	draw_set_transform(Vector2(-16, -2), -.03, Vector2(1., .112))
	for i in 5:
		draw_circle(Vector2.ZERO, 172. - i * 14., Color(col, .085 * dim))
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE)
	for x in [-.814, .814]:
		for z in [-.24, .24]:
			var base = Basis(Vector3.RIGHT, deg_to_rad(PITCH)) * Basis(Vector3.UP, deg_to_rad(YAW)) * Vector3(x, 0, z)
			draw_set_transform(Vector2(base.x * METRE, -base.y * METRE + 3.), -.035, Vector2(1., .24))
			draw_circle(Vector2.ZERO, 18., col)

func _contact():
	if contact <= 0.:
		return
	shadow.draw_set_transform(Vector2(-42, -68), -.045, Vector2(1., .122))
	for i in 4:
		shadow.draw_circle(Vector2.ZERO, 69. - i * 8., Color(SHADE, .17 * contact))
