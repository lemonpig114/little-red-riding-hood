extends SceneTree
# Live render cap and encounter timing, without --fixed-fps. No save writes.
func _initialize():
	run.call_deferred()

func run():
	var g=preload("res://valley/valley.gd").new()
	g.opening_traveller=true
	g.opening_blade=true
	g.opening_cut=true
	root.add_child(g)
	var settings=root.get_node("GameSettings")
	var results=[]
	var out=ProjectSettings.globalize_path("res://../exports/frame_rates/")
	DirAccess.make_dir_recursive_absolute(out)
	# Compile the bridge, weapon, blood and shadow pipelines outside the sample.
	g.load_room(1,0)
	g.hero.position=g.mobs[0].home-Vector2(425.,0.)
	g.inv=0.
	g.follow(1.)
	for i in 135:
		await physics_frame
		g.step(1./60.,0.,false,false,false,false,false,false)
	for rate in [30,60,120]:
		settings.frame_rate=rate
		settings.apply_frame_rate()
		g.load_room(1,0)
		var actor=g.mobs[0]
		var r=actor.rabbit
		var hero=g.hero
		var home=actor.position
		hero.position=home-Vector2(425.,0.)
		g.follow(1.)
		g.camera.reset_smoothing()
		g.reset_physics_interpolation()
		g.hp=4
		g.inv=0.
		g.guard=false
		var hit=-1
		var land=-1
		var distance=0.
		g.sync_render_rate()
		for i in 36:await process_frame
		var first=Engine.get_process_frames()
		var start=Time.get_ticks_usec()
		for i in 120:
			await physics_frame
			g.step(1./60.,0.,false,false,false,false,false,false)
			if hit<0 and g.hp<4:hit=i
			if land<0 and r.state==r.RECOVER:
				land=i
				distance=snappedf(home.x-actor.position.x,.01)
			if i==34:assert(g.physics_interpolation_mode==(Node.PHYSICS_INTERPOLATION_MODE_ON if rate>60 else Node.PHYSICS_INTERPOLATION_MODE_OFF))
		var fps=(Engine.get_process_frames()-first)*1e6/(Time.get_ticks_usec()-start)
		results.append([hit,land,distance])
		print("BRIDGE cap=",rate," avg=",snappedf(fps,.1)," hit tick, land tick, distance=",results.back())
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+"bridge_%s.png"%rate)
		assert(hit>=0 and land>hit and distance>450. and results[0]==results.back())
		assert(Engine.physics_ticks_per_second==60)
	print("PASS identical bridge hits, landings and reach")
	g.queue_free()
	for i in 6:await process_frame
	quit()
