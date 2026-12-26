extends SceneTree
# Timing study only. Advance the existing rig in smaller steps, without
# changing any gameplay clock or interpolating the rendered pictures.
func _initialize(): go.call_deferred()
func go():
	change_scene_to_file("res://opening/dawn.tscn")
	await process_frame
	while not current_scene: await process_frame
	var s = current_scene
	s.travel.show()
	s.travel.choose(s.travel.STOPS.size()-1)
	while s.travel.loading: await process_frame
	for i in 10: await physics_frame
	s.auto_test = true
	physics_interpolation = false
	for i in 64: s.step(1./60.,0.,false)
	var b = s.bedroom
	assert(b.interact())
	for i in 73: s.step(1./60.,0.,false)
	while b.x<893.: s.step(1./60.,1.,false)
	for i in 48: s.step(1./60.,0.,false)
	b.interact()
	for i in 975: s.step(1./60.,0.,false)
	assert(b.t>16.)
	for i in 16: await process_frame
	print("start frame ",Engine.get_frames_drawn()," t ",b.t)
	for i in 205:
		var scale = 1.-.32*smoothstep(18.72,19.08,b.t)-.36*smoothstep(19.87,19.98,b.t)+.68*smoothstep(20.055,20.15,b.t)
		var before = b.t
		for k in 2: s.step(scale/60.,0.,false)
		if before<19.92 and b.t>=19.92:print("leap ",Engine.get_frames_drawn()," t ",b.t)
		if before<20.56 and b.t>=20.56:print("black ",Engine.get_frames_drawn()," t ",b.t)
		await process_frame
	b.close()
	for i in 5: await process_frame
	unload_current_scene()
	await process_frame
	quit()

