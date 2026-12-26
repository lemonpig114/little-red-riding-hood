extends SceneTree
var game
var out=ProjectSettings.globalize_path("res://../exports/relief/")
func _initialize():
	run.call_deferred()

func picture(label):
	var s=game
	var light=s.hood_light
	var ref:Image
	for index in 3:
		var mode=index==1
		if light.enabled!=mode:
			var event=InputEventKey.new()
			event.keycode=KEY_L
			event.pressed=true
			root.push_input(event)
			event.pressed=false
			root.push_input(event)
			light.badge.hide()
		assert(light.enabled==mode)
		for i in 3:await RenderingServer.frame_post_draw
		var shot=root.get_texture().get_image()
		var path=out+label+("_new" if mode else "_old")+".png"
		if index<2:
			var err=shot.save_png(path)
			assert(err==OK)
		if index==0:ref=shot
		elif mode:
			print(label," inks ",light.inks.size()," key ",light.last_key," ground ",light.last_ground," wick ",light.last_wick)
			assert(light.last_key.w>0. and ref.get_data()!=shot.get_data())
		else:
			print(label," restored ",ref.get_data()==shot.get_data())
			assert(ref.get_data()==shot.get_data())

func run():
	DirAccess.make_dir_recursive_absolute(out)
	game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	var s=game
	s.auto_test=true
	root.add_child(s)
	current_scene=s
	await physics_frame
	for sample in [["morning",1120.],["hill",16985.],["bridge",21550.]]:
		s.travel.place(s,sample[1],false)
		for i in 12:
			await physics_frame
			s.step(1./60.,0.,false)
		s.cam.zoom=Vector2.ONE*2.75
		s.cam.position=s.hero.position+Vector2(0,-101)
		s.cam.force_update_scroll()
		await picture(sample[0])
		assert(s.hood_light.inks.size()==34)
		if sample[0]=="morning":
			s.hero._set_facing(-1)
			for i in 24:s.step(1./60.,0.,false)
			s.cam.zoom=Vector2.ONE*2.75
			s.cam.position=s.hero.position+Vector2(0,-101)
			s.cam.force_update_scroll()
			await picture("left")
		if sample[0]=="hill":
			for i in 32:s.step(1./60.,1.,false)
			s.cam.zoom=Vector2.ONE
			s.cam.position=s.hero.position+Vector2(0,-101)
			s.cam.force_update_scroll()
			await picture("walk")
	s.travel.place(s,s.END,false)
	for i in 8:
		await physics_frame
		s.step(1./60.,0.,false)
	s.bedroom.interact()
	for i in 380:s.step(1./60.,1.,false)
	s.bedroom.interact()
	for i in 168:s.step(1./60.,0.,false)
	await picture("candle")
	game.queue_free()
	await process_frame
	await process_frame
	print("PASS hood lighting")
	quit()
