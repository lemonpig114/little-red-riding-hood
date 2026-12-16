extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var s=preload("dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	var out=ProjectSettings.globalize_path("res://../exports/dawn/")
	var h=s.hero
	var picnic="picnic" in OS.get_cmdline_user_args()
	for i in 780:
		await physics_frame
		var t=i/60.
		var axis=0.
		if t>=3.3 and t<5.:axis=.48
		if t>=5. and t<8.:axis=1.
		if t>=9. and t<10.:axis=-1.
		if t>=10. and t<11.8:axis=1.
		s.step(1./60.,axis,i==395)
		s.cam.position=h.position+Vector2(37,-121)
		s.cam.zoom=Vector2.ONE*3.45
		if picnic:
			var close=smoothstep(1.4,2.6,t)*(1.-smoothstep(3.9,5.,t))+.82*smoothstep(5.7,6.4,t)*(1.-smoothstep(7.55,8.6,t))
			s.cam.position=s.cam.position.lerp(h.position+Vector2(30,-110),close)
			s.cam.zoom=Vector2.ONE*lerpf(3.2,6.2,close)
		s.cam.force_update_scroll()
		s.sky.position=s.cam.position
		s.sky.update_view(s.cam.position.x,s.cam.position.y,0.)
		s.room.follow(s.cam.position.x)
		s.captions.hide()
		s.hint.hide()
		if DisplayServer.get_name()!="headless" and i in [110,159,270,310,350,410,516,540,543,544,581,602]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+("picnic%d.png" if picnic else "carry%d.png")%i)
	s.birds.stop()
	s.foot.stop()
	s.queue_free()
	var until=Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<until:
		await process_frame
		OS.delay_msec(5)
	quit()
