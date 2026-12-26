extends SceneTree
func _initialize(): go.call_deferred()
func go():
	physics_interpolation=false
	change_scene_to_file("res://opening/dawn.tscn")
	await process_frame
	while not current_scene: await process_frame
	var s=current_scene
	s.travel.show()
	s.travel.choose(s.travel.STOPS.size()-1)
	while s.travel.loading: await process_frame
	for i in 10:await physics_frame
	s.auto_test=true
	for i in 30:s.step(1./60.,0.,false)
	s.fork.hill.gather=0
	s.fork.hill.touch(s,1.)
	var b=s.bedroom
	b.interact()
	for i in 73:s.step(1./60.,0.,false)
	for i in 400:
		if b.x<893.:s.step(1./60.,1.,false)
	for i in 48:s.step(1./60.,0.,false)
	b.interact()
	for point in [18.95,19.76,19.97,20.05,20.15,20.25,20.36,20.43,20.5,20.59]:
		for i in 1500:
			s.step(1./60.,0.,false)
			if b.t>=point:break
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		print(point," ",b.t," ",b.candle.position)
		root.get_texture().get_image().save_png("res://../exports/dawn/live/flight%04d.png"%roundi(point*100))
	b.close()
	for i in 6:await process_frame
	unload_current_scene()
	await process_frame
	quit()
