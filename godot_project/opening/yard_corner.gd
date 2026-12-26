extends Sprite2D
# Camera centre follows the route, depth zero remains locked to the road.
var view=preload("res://scripts/scenery_view.gd").new()
var camera=Camera3D.new()
var key=DirectionalLight3D.new()
var bark=ShaderMaterial.new()
var ground=ShaderMaterial.new()
var fabric=ShaderMaterial.new()
const SIZE=Vector2i(2200,1220)
const ORIGIN=Vector2(26980,190)
var piv=Node3D.new()
var house=preload("granny_house.gd").new()
const CHAIR=Vector3(8.82,.24,.65)
const RACK=Vector3(11.46,.24,-1.7)


var forest=Sprite2D.new()
var rear=preload("res://scripts/scenery_view.gd").new()
var eye=Camera3D.new()
var autumn=ShaderMaterial.new()

func build_forest():
	forest.name="BeyondFence"
	forest.z_as_relative=false
	forest.z_index=-35
	add_child(forest)
	rear.size=SIZE/2
	rear.world_3d=World3D.new()
	rear.transparent_bg=true
	rear.gui_disable_input=true
	rear.positional_shadow_atlas_size=0
	rear.render_target_update_mode=SubViewport.UPDATE_DISABLED
	forest.add_child(rear)
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.far=64.
	rear.add_child(eye)
	var grove=MeshInstance3D.new()
	grove.mesh=preload("yard_forest.res")
	autumn.shader=preload("yard_forest.gdshader")
	grove.material_override=autumn
	rear.add_child(grove)
	forest.texture=rear.get_texture()

func build():
	name="OaksAndSideYard"
	z_as_relative=false
	z_index=-2
	view.size=SIZE
	view.msaa_3d=Viewport.MSAA_DISABLED
	view.world_3d=World3D.new()
	view.transparent_bg=true
	view.gui_disable_input=true
	view.positional_shadow_atlas_size=0
	view.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(view)
	view.add_child(piv)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=12.2
	camera.far=58.
	view.add_child(camera)
	key.shadow_enabled=true
	key.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance=44.
	key.shadow_normal_bias=.48
	key.shadow_blur=1.5
	view.add_child(key)
	texture=view.get_texture()
	build_bank()
	build_forest()
	piv.add_child(house)
	house.build()
	var crowns=MeshInstance3D.new()
	crowns.mesh=preload("garden_oaks.res")
	bark.shader=preload("oak.gdshader")
	crowns.material_override=bark
	piv.add_child(crowns)
	var chair=preload("porch_props.gd").new()
	piv.add_child(chair)
	chair.build()
	chair.position=CHAIR
	chair.scale=Vector3.ONE*1.16
	piv.add_child(chair.terrace())
	var logs=chair.woodpile()
	piv.add_child(logs)
	logs.position=Vector3(-5.43,.23,-.45)
	# Align the window, rocker, rope and well in the same order as the memory.
	var rack=preload("side_garden.gd").new()
	piv.add_child(rack)
	rack.position=RACK
	rack.name="SideGarden"
	for i in [-1,1]:
		var x=1.08+2.84*i
		rack.pole(Vector3(x,0,0),Vector3(x,3.7,0),.083,.068,Vector3(.49,.33,.24))
	for j in 16:
		var a=2.84*(j/8.-1.)
		var b=a+.355
		rack.pole(Vector3(1.08+a,3.34+.021*a*a,0),Vector3(1.08+b,3.34+.021*b*b,0),.016,.016,Vector3(.75,.59,.33))
	fabric=ShaderMaterial.new()
	fabric.shader=preload("res://courtyard/linen.gdshader")
	fabric.set_shader_parameter("linen",preload("res://assets/courtyard/linen.png"))
	var clear=Image.create(2,2,false,Image.FORMAT_RGBA8)
	clear.fill(Color.TRANSPARENT)
	fabric.set_shader_parameter("silhouette",ImageTexture.create_from_image(clear))
	rack.panel("Memory linen",Vector3(1.08,.1,0),4.62,3.24,fabric,55)
	for x in [-2.13,-.52,1.98]:
		var p=Vector3(1.08+x,3.34+.021*x*x,0.)
		rack.pole(p-Vector3(.018,.122,0),p+Vector3(.018,.102,0),.025,.019,Vector3(.67,.45,.30))
	for x in [-19.5,1.]:
		rack.trim(Vector3(x,-.17,-1.6),3.75,1.35,Vector4(.231,.615,.478,.374))
	rack.trim(Vector3(6.85,0.,-.12),2.45,2.39,Vector4(.719,.613,.28,.383))
	for i in 5:
		rack.trim(Vector3(-18.12+4.36*i,-.74,5.47),5.21,.72+.13*cos(i*4.),Vector4(.01,.319,.974,.269))
	for bed in [Vector3(-3.,1.57,2.64),Vector3(3.23,1.88,2.47),Vector3(5.8,1.98,2.87),Vector3(10.91,1.2,3.07)]:
		rack.trim(Vector3(bed.x,.08,bed.y)-RACK,bed.z,.86,Vector4(.29,.315,.6,.28))

	# First draw while the opening is still black.
	camera.position=Vector3(0.,3.,28.)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	hide()

func sync(s,t):
	var right=s.cam.position.x+s.get_viewport_rect().size.x*.5/s.cam.zoom.x
	visible=right>23500.
	rear.render_target_update_mode=SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	self_modulate.a=1. if right>25050. else 0.
	if right>25050.:view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	elif view.render_target_update_mode==SubViewport.UPDATE_ALWAYS:view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if not visible:return
	var x=s.cam.position.x
	var w=s.get_viewport_rect().size/s.cam.zoom
	var size=maxf(9.,maxf(w.y*.0103,w.x*.0103*SIZE.y/SIZE.x))
	camera.size=size
	scale=Vector2.ONE*100.*size/SIZE.y
	position=Vector2(x,s.cam.position.y)
	var yaw=clampf((x-26980.)*.000052,-.09,.045)
	var axes=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-.14)
	camera.transform=Transform3D(axes,Vector3((x-ORIGIN.x)*.01,(ORIGIN.y-position.y)*.01,0.)+axes.z*28.)
	eye.size=size
	forest.scale=Vector2.ONE*2.
	eye.transform=camera.transform
	eye.position.x-=(x-25400.)*.0019
	autumn.set_shader_parameter("sun",s.daylight.solar.view_to_sun)
	autumn.set_shader_parameter("seconds",t)
	key.basis=Basis.looking_at(-s.daylight.solar.view_to_sun,Vector3.UP)
	var power=s.daylight.strength if s.daylight.enabled else 0.
	house.set_power(power)
	ground.set_shader_parameter("power",power)
	bark.set_shader_parameter("power",power)
	bark.set_shader_parameter("seconds",t)
	fabric.set_shader_parameter("clock_time",t)
	fabric.set_shader_parameter("gust",.22+.15*sin(t*1.63))


# Shared sloping ground in metres. The main lane remains the player collider.
func surface_y(x):
	return .24+1.29*smoothstep(7.3,14.7,-x)

func build_bank():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 193:
		var x=-17.+i*.19
		for j in 17:
			var z=1.7-j*.51
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x,surface_y(x)+.021*sin(8.*x+z*3.),z))
			if j>0 and i>0:
				var n=i*17+j
				for k in [n-18,n-17,n,n-18,n,n-1]:st.add_index(k)
	var earth=MeshInstance3D.new()
	earth.mesh=st.commit()
	ground.shader=preload("yard_earth.gdshader")
	earth.material_override=ground
	earth.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piv.add_child(earth)
