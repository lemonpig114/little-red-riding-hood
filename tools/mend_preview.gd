extends SceneTree

# --path godot_project --fixed-fps 60 --write-movie ../exports/valley/mend_slow/take.avi
# --script ../tools/mend_preview.gd -- survey movie air --save-root=.../isolated/
# Use "curve" in place of "air" to record the ground/air pair alone.
const DT=1./60.
var options=OS.get_cmdline_user_args()

func _initialize():
	if not "survey" in options:
		quit(2)
		return
	run.call_deferred()

func inspect_rig(h):
	for b in [h.bone_torso,h.bone_head,h.bone_arm1_upper,h.bone_arm1_lower,h.bone_hand1,h.dagger_mount,h.bone_arm2_upper,h.bone_arm2_lower,h.bone_hand2,h.dagger_mount_2,h.bone_foot1,h.bone_foot2]:
		print(b.name," ",b.position," rot ",b.rotation," pos ",h.local_point(b))
	print("body scale ",h.rig_root.scale," hero ",h.scale)

func run():
	var curve="curve" in options
	var folder="mend_curve" if curve else "mend_slow"
	var out=ProjectSettings.globalize_path("res://../exports/valley/"+folder+"/")
	DirAccess.make_dir_recursive_absolute(out)
	if curve:
		assert(not root.get_node("GameSettings").low_quality)
		print("Ground and air, high quality, ",root.size)
	var s=preload("res://opening/dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	current_scene=s
	await physics_frame
	s.morning.active=true
	s.morning.drawn=true
	s.spur.cut=true
	var face=-1 if "left" in options else 1
	s.spur.restore_grove(s,0,-1,Vector2(2360,-3),face)
	s.curtain.hide()
	var v=s.spur.valley
	v.state.cleared.append(1)
	v.load_room(1,0)
	v.hero.position=Vector2(4910.,v.Portal.DECK_Y-2.)
	v.hero._set_facing(face)
	v.inv=0.
	v.show_time=0.
	v.hp=2 if "sun" in options else 1
	v.winding.charge=200
	v._update_daylight(0.,true)
	var close="close" in options
	if close:v.camera.zoom=Vector2.ONE*1.92
	v.follow(1.)
	v.camera.reset_smoothing()
	for warm in 5:await physics_frame
	var movie="movie" in options
	var air="air" in options or curve
	var duo="duo" in options or air
	var prefix=("close" if close else "play")+("L" if face<0 else "")
	for i in range(-55,557 if air and not curve else (349 if duo else 151)):
		# The second Q uses the remaining charge in the same encounter. Only
		# the recording camera changes here. Gameplay never zooms on healing.
		if duo and i==143:
			assert(v.hp==2 and v.winding.charge==100)
			close=true
			v.camera.zoom=Vector2.ONE*(1.49 if curve else (1.35 if air else 1.92))
		if air and i==345 and not curve:
			assert(v.hp==3 and v.winding.charge==0 and v.hero.is_on_floor())
			# Restart with one charge for a separate heavy-interruption example.
			v.winding.charge=100
			v.camera.zoom=Vector2.ONE*.99
			close=false
		if i in [0,1,198,199,396,397]:
			var e=InputEventKey.new()
			e.keycode=KEY_Q
			e.physical_keycode=KEY_Q
			e.pressed=i%198==0
			s.spur.grove_input(e)
		if air and i==422:
			var shot=preload("res://valley/crow_shot.gd").new()
			v.world.add_child(shot)
			var mark=v.hero.position+Vector2(0.,-151.)
			shot.launch(v,mark+Vector2(766.,-143.),mark,true)
		s.step(DT,0.,air and i in [175,373])
		if air and i in [205,245,419,456,522]:
			print("frame ",i," hp ",v.hp," spring ",v.winding.charge," light ",v.daylight_loss," height ",v.Portal.DECK_Y-v.hero.position.y)
			if i in [205,245,419]:assert(v.winding.airborne)
			if i==456:assert(not v.winding.active and v.hp==2 and v.winding.charge==100)
		if close:
			v.camera.position=v.hero.position+Vector2(face*16,-186)
			if air:
				v.camera.position.y=v.Portal.DECK_Y-224.+.535*(v.hero.position.y-v.Portal.DECK_Y)
			v.camera.force_update_scroll()
			var view=v.get_viewport_rect().size/v.camera.zoom
			v.paper.set_shader_parameter("sun_view",Vector4(v.camera.position.x,v.camera.position.y,view.x,view.y))
		if i==-2 or i==34:inspect_rig(v.hero)
		if i==-1 and "base" in options:break
		var sample=i%198 in [0,13,35,49,61,66,69,71,73,76,79,83,87,92,112]
		if movie or (curve and sample) or (not curve and i in [-5,15,36,60,71,76,93,143,175,192,203,212,222,235,251,264,269,276,283,291,300,319,366,426,439,445,451,475,511,548]):
			await physics_frame
			if not movie:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(out+prefix+"_%03d.jpg"%(i+5),.975)
	print("Preview hp ",v.hp," spring ",v.winding.charge)
	if curve:
		assert(v.winding.charge==0 and v.hp==3 and v.hero.is_on_floor())
	elif air:
		assert(v.hp==2 and v.winding.charge==100 and is_equal_approx(v.daylight_loss,.5))
	elif duo:
		assert(v.winding.charge==0 and v.hp==3)
	elif not "base" in options:
		assert(v.winding.charge==100 and v.hp==(3 if "sun" in options else 2))
	unload_current_scene()
	for i in 4:await process_frame
	quit()

