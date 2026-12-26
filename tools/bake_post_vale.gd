# From godot_project run Godot --script ../tools/bake_post_vale.gd
# Orthographic creek-bank study. Positive Y up, +Z towards the viewer.
extends SceneTree
var rng=RandomNumberGenerator.new()
var noise=FastNoiseLite.new()
var mesh=SurfaceTool.new()

func _initialize():
	bake.call_deferred()

func triangle(a,b,c,col):
	mesh.set_color(col.srgb_to_linear())
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.add_vertex(c)

func stone(pos,r,angle):
	var prev=[]
	var last_colors=[]
	for i in 53:
		var ring=[]
		var colors=[]
		var v=-PI*.5+i*PI/52.
		for j in 84:
			var a=TAU*j/84.
			var n=Vector3(cos(v)*cos(a),sin(v),cos(v)*sin(a))
			var q=n.sign()*Vector3(pow(abs(n.x),.69),pow(abs(n.y),.69),pow(abs(n.z),.69))
			var p=(q*r).rotated(Vector3.BACK,angle)+pos
			var rough=noise.get_noise_3dv(p)
			p+=n*(rough*28.+noise.get_noise_3dv(p*3.)*6.)
			ring.append(p)
		if not ring.is_empty():
			for j in 84:
				var p=ring[j]
				var value=noise.get_noise_3dv(p*3.)
				var moss=(p.y-pos.y)/r.y+.44*value+.48*noise.get_noise_3dv(p)
				var base=Color("202633").lerp(Color("64615a"),clampf(.34+.47*value+.28*sin(v),0.,1.))
				base=base.lerp(Color("435039").lerp(Color("879054"),clampf(value+.4,0.,1.)),smoothstep(.49,.66,moss))
				colors.append(base)
			if i>0:
				for j in 84:
					for pair in [[prev[j-1],last_colors[j-1]],[ring[j-1],colors[j-1]],[ring[j],colors[j]],[prev[j-1],last_colors[j-1]],[ring[j],colors[j]],[prev[j],last_colors[j]]]:
						mesh.set_color(pair[1].srgb_to_linear())
						mesh.add_vertex(pair[0])
		last_colors=colors
		prev=ring

func fern(root,k):
	for f in 13:
		var side=Vector3.RIGHT.rotated(Vector3.UP,(f*.618)*TAU)
		var length=k*rng.randf_range(106.,210.)
		var spread=rng.randf_range(.34,1.22)
		var end=root+side*length*spread+Vector3.UP*length*(1.18-.82*spread)
		var a=root+Vector3.UP*length*.79
		var b=end+Vector3.UP*length*spread*.48
		var prev=root
		var col=Color("203d34").lerp(Color("7a904b"),rng.randf_range(.1,.88))
		for i in range(1,39):
			var t=i/38.
			var p=root.bezier_interpolate(a,b,end,t)
			var dir=(p-prev).normalized()
			var edge=dir.cross(Vector3.BACK).normalized()
			triangle(prev-edge*k,prev+edge*k,p+edge*k,col)
			triangle(prev-edge*k,p+edge*k,p-edge*k,col)
			prev=p
			if i<6:continue
			for d in [-1,1]:
				var tilt=edge.rotated(dir,.54*sin(t*5.+f))*d
				var w=length*.19*pow(sin(PI*t),.69)*rng.randf_range(.81,1.13)
				var tip=p+(tilt+dir*(.3+t*.42))*w
				var mid=p.lerp(tip,.42)+Vector3.BACK*k*1.9
				var offset=dir*k*(1.2+2.7*sin(PI*t))
				for signum in [-1,1]:
					var flank=mid+offset*signum-Vector3.BACK*1.7*k
					triangle(p,mid,flank,col)
					triangle(mid,tip,flank,col.lightened(.08*t))

func bake():
	rng.seed=10389
	noise.frequency=.022
	noise.fractal_octaves=5
	var view=SubViewport.new()
	view.size=Vector2i(2048,1024)
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.msaa_3d=Viewport.MSAA_4X
	view.world_3d=World3D.new()
	root.add_child(view)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=512.
	cam.position=Vector3(0,166,1400)
	cam.far=2400.
	view.add_child(cam)
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dbe3ff")
	env.ambient_light_energy=.78
	cam.environment=env
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-54,-51,0)
	sun.light_color=Color("ffe4af")
	sun.light_energy=1.37
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=1900
	view.add_child(sun)
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone(Vector3(-202,-50,-60),Vector3(237,154,180),-.04)
	stone(Vector3(91,7,0),Vector3(221,183,175),.17)
	stone(Vector3(311,-39,85),Vector3(156,140,143),-.23)
	stone(Vector3(-107,-14,119),Vector3(139,96,125),-.12)
	for i in 17:
		stone(Vector3(rng.randf_range(-380,380),rng.randf_range(-67,-34),238),Vector3(64,62,58),rng.randf_range(-.5,.5))
	fern(Vector3(66,163,53),.98)
	fern(Vector3(-136,52,78),1.22)
	fern(Vector3(264,53,134),.75)
	fern(Vector3(-277,53,29),.61)
	fern(Vector3(9,12,211),.67)
	mesh.index()
	mesh.generate_normals()
	var item=MeshInstance3D.new()
	item.mesh=mesh.commit()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=1.
	item.material_override=mat
	view.add_child(item)
	await process_frame
	await RenderingServer.frame_post_draw
	print(view.get_texture().get_image().save_png("res://valley/grove/moss_bank.png"))
	quit()
