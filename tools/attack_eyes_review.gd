extends SceneTree

# Run only on the isolated Dawn survey. The camera, sprites and simulation are
# shared with normal play. No input is synthesized for the actual save slots.
func _initialize():
	if not "survey" in OS.get_cmdline_user_args():quit(1)
	else:run.call_deferred()

func run():
	var s=preload("res://opening/dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	current_scene=s
	await physics_frame
	s.morning.active=true
	s.morning.drawn=true
	s.spur.cut=true
	s.spur.restore_grove(s,1,0,Vector2(4775.,-208.),1)
	s.curtain.hide()
	var g=s.spur.valley
	var movie="movie" in OS.get_cmdline_user_args()
	var danger="danger" in OS.get_cmdline_user_args()
	var base=ProjectSettings.globalize_path("res://../exports/valley/crow_glint/")
	if danger:base=ProjectSettings.globalize_path("res://../exports/valley/feather_bloom/")
	var success=true
	var cases=["rabbit","crow","kick","moon"]
	if danger:cases=["rabbit","dash","crow","kick","moon"]
	for key in cases:
		var bird=key in ["crow","moon"]
		var night=key in ["kick","moon"]
		var dir=base+key+"/"
		DirAccess.make_dir_recursive_absolute(dir)
		g.load_room(2 if bird else 1,1 if bird else 0)
		if bird:
			g.hero.position=g.point(10500.)
		else:
			g.hero.position=Vector2(4775.,g.Portal.DECK_Y)
			if night:
				g.hero.position.x=5015.
				g.mobs[0].rabbit.counter=true
		g.inv=0.
		g.hp=1 if night else 4
		g.guard=night
		g._update_daylight(0.,true)
		g.follow(1.)
		g.camera.reset_smoothing()
		var seq=0
		var peak=0.
		var tail=0
		var dodged=-1
		for i in 205:
			await physics_frame
			var dash=key=="dash" and seq==16
			if dash:Input.action_press("dash")
			s.step(1./60.,1. if dash else 0.,false)
			if dash:
				Input.action_release("dash")
			if dodged<0 and g.hero._is_dashing:dodged=seq
			if g.mobs.is_empty():continue
			var a=g.mobs[0].crow if bird else g.mobs[0].rabbit
			if not a:continue
			var wind=a.state==a.CHARGE if bird else a.state in [a.COIL,a.WINDUP]
			if not wind and seq==0:continue
			if not wind:tail+=1
			var power=a.image.material.get_shader_parameter("eye_light").z
			var shot=power>peak and power>=.99
			peak=maxf(power,peak)
			var record=movie and (not night or (danger and key=="kick"))
			var action=danger and tail==(14 if bird else (35 if key=="kick" else 8))
			if shot or seq==0 or record or action:
				await RenderingServer.frame_post_draw
				var still=root.get_texture().get_image()
				var size=Vector2i(1376,1072) if bird else Vector2i(1088,656)
				var offset=Vector2i(140,-58) if bird else Vector2i(51,147)
				if danger and key=="kick":
					size=Vector2i(1248,936)
					offset=Vector2i(40,0)
				var origin=(still.get_size()-size)/2+offset
				var crop=still.get_region(Rect2i(origin,size))
				if shot or seq==0:
					var err=crop.save_png(base+key+("_attack.png" if shot else "_rest.png"))
					assert(err==OK)
				if action:crop.save_png(base+key+"_action.png")
				if record:
					var err=crop.save_jpg(dir+"frame_%03d.jpg"%seq,.97)
					assert(err==OK)
			seq+=1
			var after=29 if bird else 14
			if danger and not bird:after=54 if key=="kick" else 23
			if tail>=after:break
		if key=="dash":
			print("DASH pressed frame 16, active from ",dodged," hp ",g.hp)
			success=success and dodged in [16,17] and g.hp==4 and g.hero.position.x>g.mobs[0].position.x
		print("EYE ",key," peak ",peak," frames ",seq," night ",g.daylight_loss)
		success=success and peak>=.99 and tail>=14
	unload_current_scene()
	for i in 8:await process_frame
	quit(0 if success else 1)
