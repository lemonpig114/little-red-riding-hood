extends SceneTree
# --fixed-fps N --script ../tools/animal_fps_check.gd -- N [pixels]
# Use a small stage for isolating pose cadence from the cost of the valley.
# The real fight timing tests remain rabbit_check, crow_check and impact_check.

class Stage extends Node2D:
	var game=self
	var dir=-1
	var clock=0.
	var flash=0.
	var portal
	var daylight_loss=0.
	var canopy=GradientTexture2D.new()
	var rabbit=preload("res://valley/rabbit.gd").new()
	var crow=preload("res://valley/needle_crow.gd").new()
	var wolf=preload("res://opening/stranger.gd").new()
	var samples=[[],[],[]]
	var images=[[],[],[]]
	var tick=-1
	var rate=60
	var pixels=false
	var drawing=false
	var valid=true
	var output="res://../exports/frame_rates/"

	func canvas_sun():
		return Vector3(.45,-.81,.38)

	func _ready():
		var args=OS.get_cmdline_user_args()
		rate=int(args[0])
		pixels="pixels" in args
		process_priority=80
		var settings=get_node("/root/GameSettings")
		settings.frame_rate=rate
		settings.apply_frame_rate()
		assert(Engine.max_fps==rate and Engine.physics_ticks_per_second==60)
		portal={"vista":{"grove":self}}
		canopy.gradient=Gradient.new()
		add_child(crow)
		add_child(rabbit)
		add_child(wolf)
		wolf.wolf.visible=true
		wolf.wolf.scale=Vector2.ONE
		wolf.wolf.position=Vector2(455,545)
		for i in 24:
			var path=wolf.frame_path("stride",i)
			wolf.cached[path]=load(path)
		rabbit.position=Vector2(1100,735)
		rabbit.scale=Vector2.ONE*1.65
		rabbit.image.material.set_shader_parameter("canopy",canopy)
		rabbit.image.material.set_shader_parameter("sun_key",canvas_sun())
		crow.position=Vector2(1590,685)
		crow.scale=Vector2.ONE*1.45
		crow.state=crow.HOVER
		if pixels:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
			RenderingServer.frame_post_draw.connect(read_pixels)

	func _physics_process(dt):
		tick+=1
		clock=tick*dt
		crow.flap=fposmod(clock*30.,14.)
		crow.pose()
		rabbit.pose(0.,clock)
		wolf.select_pose("stride",clock*24.,dt)
		wolf.blend_pose(wolf.track.current)

	func _process(_dt):
		if tick<6:return
		if tick>=66:
			var names=["crow","rabbit","wolf"]
			for j in 3:
				var count=changes(samples[j])
				var raster=changes(images[j])
				print("FPS ",rate," ",names[j]," rendered=",samples[j].size()," consecutive poses=",count," pixel changes=",raster)
				if count!=rate or (pixels and raster!=rate):valid=false
			print("PASS animal cadence" if valid else "FAIL animal cadence")
			get_tree().quit(0 if valid else 1)
			drawing=false
			return
		drawing=true
		samples[0].append(crow.image.texture.get_instance_id())
		for i in 2:
			var image=[rabbit.image,wolf.wolf][i]
			samples[i+1].append([image.texture.get_instance_id(),image.material.get_shader_parameter("motion_phase")])

	func changes(list):
		var n=0
		for i in list.size():
			if i==0 or list[i]!=list[i-1]:n+=1
		return n

	func read_pixels():
		if not drawing:return
		var img=get_viewport().get_texture().get_image()
		var s=img.get_width()/1920.
		if images[0].size()<12:
			img.save_png(ProjectSettings.globalize_path(output+"poses_%d_%02d.png"%[rate,images[0].size()]))
		var bounds=[Rect2(1370,290,465,590),Rect2(840,220,518,665),Rect2(60,250,770,610)]
		for j in 3:
			var box=bounds[j]
			images[j].append(hash(img.get_region(Rect2i(box.position*s,box.size*s)).get_data()))

func _initialize():
	RenderingServer.set_default_clear_color(Color("c6c1ad"))
	root.add_child.call_deferred(Stage.new())
