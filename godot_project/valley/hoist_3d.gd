extends Node2D
# Sculpted 3D weathered oak & braided hemp rope hoist spanning the Room 0 rock
# cleft (x = 2837..2977), replacing the old flat 2D draw_line hoist.
const MODEL = preload("grove/portal_hoist.glb")
const SHADER = preload("briar_wood.gdshader")
const BARK = preload("res://opening/midground/textures/bark_oak.png")
const GRAIN = preload("res://opening/midground/textures/terrain_forest_meadow.png")

var view = preload("res://scripts/scenery_view.gd").new()
var sun = DirectionalLight3D.new()
var mat = ShaderMaterial.new()
var drop_rope: MeshInstance3D
var last_loss := -1.
var _in_view := true

func build(rope_open: bool):
	position = Vector2(2905., 275.)
	view.size = Vector2i(384, 560)
	view.transparent_bg = true
	view.gui_disable_input = true
	view.world_3d = World3D.new()
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)

	var cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 560.
	cam.position = Vector3(0, -65, 600)
	cam.near = 10.
	cam.far = 1400.
	view.add_child(cam)
	cam.reset_physics_interpolation()

	sun.rotation_degrees = Vector3(-44, 34, 0)
	sun.light_color = Color.WHITE
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 1200.
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	view.add_child(sun)

	mat.shader = SHADER
	mat.set_shader_parameter("bark_tex", BARK)
	mat.set_shader_parameter("grain_tex", GRAIN)
	mat.set_shader_parameter("world_origin", Vector3(position.x * .01, -position.y * .01, 0.))
	mat.set_shader_parameter("unit_to_metre", 0.01)
	mat.set_shader_parameter("is_hoist", true)

	var picture = Sprite2D.new()
	picture.texture = view.get_texture()
	picture.position.y = 65.
	add_child(picture)

	var scene_root = MODEL.instantiate()
	view.add_child(scene_root)
	for part in scene_root.find_children("*", "MeshInstance3D", true, false):
		part.material_override = mat
		if String(part.name) == "DropRope":
			drop_rope = part
			drop_rope.visible = rope_open

	set_day_loss(0.)

func set_rope_open(rope_open: bool):
	if is_instance_valid(drop_rope) and drop_rope.visible != rope_open:
		drop_rope.visible = rope_open
		if not _in_view:
			view.render_target_update_mode = SubViewport.UPDATE_ONCE

func set_day_loss(loss: float, canopy_tex: Texture2D = null):
	if canopy_tex != null:
		mat.set_shader_parameter("canopy", canopy_tex)
	if is_equal_approx(loss, last_loss) and canopy_tex == null:
		return
	last_loss = loss
	sun.rotation_degrees = preload("sky_direction.gd").angles(loss)
	mat.set_shader_parameter("day_loss", loss)
	if not _in_view:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE

func sync_view(cam_x: float):
	var near = absf(cam_x - position.x) < 1750.
	if near != _in_view:
		_in_view = near
		view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if near else SubViewport.UPDATE_DISABLED
