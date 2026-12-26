extends SceneTree
# --path godot_project --fixed-fps 60 --script ../tools/strike_preview.gd
# -- survey rabbit|crow|heavy [movie] --save-root=user://strike_preview/
const DT=1./60.
var args=OS.get_cmdline_user_args()

func _initialize():
	if not "survey" in args or not Array(args).any(func(a):return a.begins_with("--save-root=user://strike_preview/")):
		quit(2)
		return
	run.call_deferred()

func run():
	var bird="crow" in args
	var heavy="heavy" in args
	var which="crow" if bird else ("heavy" if heavy else "rabbit")
	var samples=DisplayServer.get_name()!="headless" and not "movie" in args
	var out=ProjectSettings.globalize_path("res://../exports/valley/strike2/"+("before/" if "baseline" in args else "")+which+"/")
	DirAccess.make_dir_recursive_absolute(out)
	assert(not root.get_node("GameSettings").low_quality)
	print("STRIKE ",which," high ",root.size)
	var s=preload("res://opening/dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	current_scene=s
	await physics_frame
	s.morning.active=true
	s.morning.drawn=true
	s.spur.cut=true
	s.spur.restore_grove(s,0,-1,Vector2(2360,-3),1)
	s.curtain.hide()
	var v=s.spur.valley
	if bird:v.state.cleared.append(1)
	v.load_room(2 if bird else 1,1 if bird else 0)
	var h=v.hero
	if bird:
		h.position=v.point(v.CROW_HOME-350.)-Vector2(0,2)
		v.ensure_crow()
	var b=v.mobs[0]
	if not bird:h.position=b.home-Vector2(254.,2.)
	else:b.crow.rng.seed=7981
	h._set_facing(1)
	v.inv=0.
	v.show_time=0.
	v.hp=1 if heavy else 4
	v._update_daylight(0.,true)
	v.camera.zoom=Vector2.ONE*(1.4 if bird else 1.68)
	v.follow(1.)
	v.camera.reset_smoothing()
	# Keep live key and mouse input out of this fixed replay. Only this
	# preview process uses these bindings, with action_press below.
	for action in ["attack","jump"]:
		InputMap.action_erase_events(action)
		Input.action_release(action)
	for warm in 6:await physics_frame
	var last=b.hp
	var mark=-100
	var start=99 if bird else 14
	var end=269 if bird else (195 if heavy else 151)
	for i in range(-1,end):
		await physics_frame
		var t=i-start
		var axis=0.
		if bird:
			if t==-22:
				b.crow.unhurt=10.
				b.crow.feather_in=2.
			if t>=-21 and t<=13:axis=1.
		elif i>=3 and i<=9:axis=1.
		elif heavy and t>=50 and t<=62:axis=1.
		var slash=t in ([4,24] if bird else [0,19,39])
		if heavy:slash=t==0
		if slash:Input.action_press("attack")
		elif Input.is_action_pressed("attack") and (not heavy or t>=66):Input.action_release("attack")
		if bird and t==0:Input.action_press("jump")
		if bird and t==27:Input.action_release("jump")
		s.step(DT,axis,bird and t==0)
		var p=b.home
		var cx=lerpf(-117.,192.,smoothstep(-22,29,t)) if bird else (lerpf(28.,124.,smoothstep(45,87,t)) if heavy else -24.)
		v.camera.position=Vector2(p.x+cx,p.y-(305. if bird else 166.))
		v.camera.force_update_scroll()
		var view=v.get_viewport_rect().size/v.camera.zoom
		v.paper.set_shader_parameter("sun_view",Vector4(v.camera.position.x+v.camera.offset.x,v.camera.position.y+v.camera.offset.y,view.x,view.y))
		if last!=b.hp:
			mark=i
			last=b.hp
			print("CONTACT ",i," kind ",h._attack_kind," HP ",last," pos ",b.position," dt ",h._hitstop_timer)
		if t%10==0 and t<85:
			print("frame ",i," t ",t," player ",h.position," enemy ",b.position," anim ",b.crow.state if bird else b.rabbit.state," attack ",h._attack_kind," ",h._attack_timer)
		if samples and (i in [10,52,103,133] or (i-mark) in [0,2,4,6,8,11,15,21,28,34,41,53,64,76]):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out+"frame_%03d.jpg"%i,.977)
	print("END ",which," hp ",b.hp," visible ",b.visible," hits ",h.cut_play_count," player ",v.hp)
	assert(b.hp<=0 and not b.visible and v.hp>0)
	assert(h.cut_play_count==(2 if bird or heavy else 3))
	unload_current_scene()
	for i in 5:await process_frame
	quit()
