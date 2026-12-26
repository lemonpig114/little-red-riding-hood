extends Sprite2D
# Keep the measured orthographic view shared with the near water.
const SURVEY=preload("river.gd")
const ORIGIN=Vector2(20320,-320)
const SIZE=Vector2i(2560,720)
var view=preload("res://scripts/scenery_view.gd").new()
var sun=DirectionalLight3D.new()
var stone=ShaderMaterial.new()
var last_ray=Vector3.ZERO
var last_power=-1.
var last_warmth=-1.

func build():
	name="WagonBridge"
	position=ORIGIN
	centered=false
	z_index=-5
	view.size=SIZE
	view.world_3d=World3D.new()
	view.transparent_bg=true
	view.gui_disable_input=true
	view.positional_shadow_atlas_size=0
	view.msaa_3d=Viewport.MSAA_2X
	view.cache_when_idle=true
	view.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(view)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=SIZE.y*.01
	camera.near=1.
	camera.far=36.
	var right=SURVEY.RIGHT
	var up=SURVEY.UP
	var axes=Basis(right,up,right.cross(up)).orthonormalized()
	camera.transform=Transform3D(axes,axes*Vector3(0.,-.26,18.))
	view.add_child(camera)
	var bridge=MeshInstance3D.new()
	bridge.mesh=preload("bridge_mesh.res")
	stone.shader=preload("live_bridge.gdshader")
	stone.set_shader_parameter("pigment",ImageTexture.create_from_image(preload("bridge_paint.res")))
	bridge.material_override=stone
	view.add_child(bridge)
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=28.
	sun.shadow_bias=.018
	sun.shadow_normal_bias=.38
	sun.shadow_blur=1.18
	sun.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_ON
	view.add_child(sun)
	texture=view.get_texture()
	material=ShaderMaterial.new()
	material.shader=preload("bridge_border.gdshader")
	material.set_shader_parameter("shore_cut",ImageTexture.create_from_image(preload("bridge_visible.res")))
	hide()

func sync(s,dusk):
	var limit=s.get_viewport_rect().size.x*.5/s.cam.zoom.x
	var gap=absf(s.cam.position.x-21600.)-1280.-limit
	visible=gap<32.
	# Warm the 3D pipeline once during scene setup. No offscreen updates
	# during the approach, even when the sky clock is advancing.
	if not visible and last_power>=0.:return
	var day=s.daylight
	var direction=day.solar.view_to_sun
	var power=day.strength*day.solar.sunlight if day.enabled else 0.
	# Reuse subpixel sun steps. The longest rail shadows on the paving
	# move less than one texel over this angular interval.
	if last_ray.distance_squared_to(direction)<0.000001 and absf(last_power-power)<.002 and absf(last_warmth-dusk)<.003:return
	last_ray=direction
	last_power=power
	last_warmth=dusk
	sun.basis=Basis.looking_at(-direction,Vector3.UP)
	sun.reset_physics_interpolation()
	stone.set_shader_parameter("warmth",dusk)
	stone.set_shader_parameter("power",power)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
