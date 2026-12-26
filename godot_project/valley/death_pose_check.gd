extends SceneTree

func _initialize():
	go.call_deferred()

func verify_motion():
	for dir in [1,-1]:
		var h=preload("res://scenes/player.tscn").instantiate()
		h.set_script(preload("player.gd"))
		root.add_child(h)
		h._set_facing(dir)
		for i in range(7):h.perform(1./60.,dir,false,false,false,i==1,i>=1)
		var v={"hero":h}
		var pose=preload("death_pose.gd").new()
		var before=h.local_point(h.bone_head)
		pose.begin(v)
		for i in 100:
			var t=i/60.
			pose.apply_pose(v,t)
			var p=h.local_point(h.bone_head)
			if i==0:assert(p.distance_to(before)<.01)
			assert(p.distance_to(before)<28.)
			assert(signf(h.rig_root.scale.x)==dir)
			if t>.86:
				for knee in [h.bone_shin1,h.bone_shin2]:
					assert(absf(h.local_point(knee).y+11.)<4.)
				assert(h.sprite_blink_closed.visible)
			if t>1.42:
				assert(absf(p.x*dir-17.8)<1. and absf(p.y+119.56)<1.)
				assert(h.hand_point().x*dir>0.)
				assert(p.distance_to(before)<.01)
			before=p
		h.free()
		print("PASS landing, knee contacts, eyes closed, bowed hold, facing ",dir)

func go():
	verify_motion()
	if DisplayServer.get_name()=="headless":
		quit()
		return
	var bg=ColorRect.new()
	bg.color=Color("8691a4")
	bg.size=Vector2(1920,1080)
	root.add_child(bg)
	for y in [496.,1020.]:
		var line=ColorRect.new()
		line.color=Color("323d50")
		line.position.y=y
		line.size=Vector2(1920,8)
		root.add_child(line)
	var times=[0.,.17,.37,.55,.66,.77,.86,.98,1.15,1.45]
	for i in times.size():
		var actor=preload("res://scenes/player.tscn").instantiate()
		actor.set_script(preload("player.gd"))
		actor.position=Vector2(192.+384.*(i%5),496.+524.*floorf(i/5.))
		actor.scale=Vector2.ONE*1.60
		root.add_child(actor)
		var v={"hero":actor}
		var pose=preload("death_pose.gd").new()
		if i>=5:actor._set_facing(-1)
		pose.begin(v)
		pose.apply_pose(v,times[i])
		print(times[i]," knees ",actor.local_point(actor.bone_shin1)," ",actor.local_point(actor.bone_shin2)," head ",actor.local_point(actor.bone_head)," palm ",actor.hand_point())
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	var sheet=root.get_texture().get_image()
	sheet.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	sheet.save_png(ProjectSettings.globalize_path("res://../exports/kneel.png"))
	quit()
