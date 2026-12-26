extends SceneTree
# --script ../tools/sun_hours.gd --fixed-fps 60 -- survey tag
func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="survey" or not args[1].is_valid_identifier():
		quit(2)
		return
	run.call_deferred(args[1])

func run(tag):
	var out=ProjectSettings.globalize_path("res://../exports/valley/hours/")
	DirAccess.make_dir_recursive_absolute(out)
	var s=preload("res://opening/dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	current_scene=s
	await physics_frame
	s.morning.active=true
	s.morning.drawn=true
	s.spur.cut=true
	s.spur.restore_grove(s,0,-1,Vector2(2360,0),1)
	s.curtain.hide()
	var v=s.spur.valley
	v.show_time=0.
	v.basket_info=0.
	for x in [2360,3890,3930,4640,5750,6430,6450,9250,13900,16150,16260,17100]:
		v.room=3 if x>=v.portal.PASS_WIDTH else (2 if x>=v.portal.PASS_START else (1 if x>=v.portal.EDGE else 0))
		v.hero.position=Vector2(x,v.portal.DECK_Y) if v.room==1 and x<v.portal.BRIDGE_END else v.point(x)
		v.camera.position=v.hero.position+Vector2(168,-296)
		for hp in [4,3,2,1]:
			v.hp=hp
			v._update_daylight(1.,true)
			v.ui.queue_redraw()
			v.follow(1.)
			v.camera.reset_smoothing()
			s.hood_light.refresh(s)
			for i in 4:await process_frame
			await RenderingServer.frame_post_draw
			print(x," hp ",hp," light ",v.portal.vista.grove.last_loss," key ",s.hood_light.last_key)
			root.get_texture().get_image().save_jpg(out+tag+"_%s_%s.jpg"%[x,hp],.95)
		if x==5750 or x==9250:
			for target in [2,3,4,3,2,1]:
				v.hp=target
				var step=.28 if target>1 and v.daylight_loss>(4-target)*.25 else .2125
				for j in 4:
					v._update_daylight(step)
					v.follow(step)
					s.hood_light.refresh(s)
					await RenderingServer.frame_post_draw
					assert(is_equal_approx(v.daylight_loss,v.portal.vista.grove.last_loss))
					assert(is_equal_approx(v.daylight_loss,s.hood_light.last_loss))
					if j==1:
						var loss=roundi(1000.*v.daylight_loss)
						root.get_texture().get_image().save_jpg(out+tag+"_%s_%s.jpg"%[x,loss],.95)
	unload_current_scene()
	for i in 6:await process_frame
	quit()
