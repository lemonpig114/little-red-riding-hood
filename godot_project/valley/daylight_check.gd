extends SceneTree

const DT=1./60.
const NIGHT=2.28
var s
var v

func _initialize():
	run.call_deferred()

func capture(tag):
	if DisplayServer.get_name()=="headless":return
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var out=ProjectSettings.globalize_path("res://../exports/valley/daylight/")
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out+tag+".png")

func die(id):
	var h=v.hero
	var watch=v.rewind.watch
	var mirror=s.bedroom.response
	for key in watch.CUES:
		assert(s.bedroom.players[key].stream==v.rewind.players[key].stream)
	v.hp=1
	v.inv=0.
	v.hurt()
	assert(v.hp==0 and v.rewind.active and not v.ui.visible and s.watch_rewinding())
	for k in [KEY_R,KEY_M,KEY_P,KEY_E,KEY_Q]:
		var e=InputEventKey.new()
		e.keycode=k
		e.pressed=true
		v.handle_key(e)
	assert(not v.map and not v.falling and v.refresh_hold<0. and not v.winding.active)
	assert(not s.save_bridge.is_safe_state(s))
	var result=s.save_bridge.save_current(s,"quit")
	assert(result.get("skipped",false))
	var n=0
	while v.rewind.active and n<560:
		s.step(DT,1.,true)
		n+=1
		if not v.rewind.active:break
		assert(v.hero==h and v.hp==0)
		if v.rewind.age<NIGHT:
			assert(not watch.face.visible)
		else:
			mirror.update_beat(2,v.rewind.elapsed,v.rewind.elapsed)
			assert(watch.tick==mirror.tick and watch.face.visible==mirror.face.visible)
			if watch.face.visible:
				assert(watch.face.transform.is_equal_approx(mirror.face.transform))
				assert(watch.rewind_hour==24. and mirror.rewind_hour==19.5)
				assert(is_equal_approx(watch.hands[2].rotation,mirror.hands[2].rotation))
				var progress=(19.5-mirror.hands[0].rotation*12./TAU)/11.5
				assert(absf(watch.hands[0].rotation-TAU*(24.-16.*progress)/12.)<.0001)
				assert(absf(watch.hands[1].rotation+TAU*16.*progress)<.0001)
		if n==96:
			assert(not watch.face.visible or (watch.tick==0 and absf(watch.hands[2].rotation)<.0001))
			if id==0:await capture("end")
		if watch.face.visible and watch.time>=0. and watch.time<DT:
			for hand in watch.hands:assert(hand.transform.y.is_equal_approx(Vector2.DOWN))
			if id==0:await capture("midnight")
		if n==320:
			assert(watch.tick>0)
			if id==0:await capture("reel")
	assert(n in [521,522,523,524,525,526] and v.room==id and v.hero!=h)
	assert(v.hp==v.max_hp() and v.daylight_loss==0. and v.ui.visible)
	assert(v.rewind.reveal>0. and v.rewind.curtain.color==watch.DAWN)
	print("PASS midnight rewind, shared ticks and audio, frames ",n," respawn ",id," @ ",v.hero.position)

func run():
	var sm=SaveStore.get_inst()
	sm.set_storage_root(ProjectSettings.globalize_path("res://../exports/valley/daylight/test_"+str(OS.get_process_id())))
	s=preload("res://opening/dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	current_scene=s
	await physics_frame
	s.bedroom.build()
	var start=sm.start_new_journey(1)
	assert(start.ok)
	sm.consume_pending_load()
	s.morning.active=true
	s.morning.drawn=true
	s.spur.cut=true
	s.spur.restore_grove(s,0,-1,Vector2(723,-3),1)
	s.curtain.hide()
	v=s.spur.valley
	v.bench.commit(v)
	var bench=v.bench.spot
	v.load_room(1,0)
	v.hero.position=Vector2(4910,-211)
	v.show_time=0.
	v.basket_info=0.
	v.mobs[0].tick(DT)
	v.follow(1.)
	v.camera.reset_smoothing()
	await physics_frame
	v.inv=0.
	v.guard=true
	v.hurt()
	assert(v.hp==4 and not v.guard)
	v.hurt()
	assert(v.hp==4)
	var original=sm.active_data.world.time_of_day
	v.winding.charge=65
	for hp in [4,3,2,1]:
		if hp<4:
			v.inv=0.
			v.hurt()
		v.splash=0.
		v.show_time=0.
		v.ui.queue_redraw()
		v._update_daylight(.33)
		if hp<4:assert(v.daylight_loss<(4-hp)*.25)
		v._update_daylight(.6)
		v.follow(1.)
		assert(v.hp==hp and is_equal_approx(v.daylight_loss,(4-hp)*.25))
		assert(sm.active_data.world.time_of_day==original)
		assert(v.paper.get_shader_parameter("day_loss")==v.daylight_loss)
		assert(v.portal.vista.grove.last_loss==v.daylight_loss)
		await capture("hp"+str(hp))
		if hp<3 and DisplayServer.get_name()!="headless":
			v.hero.position.x=5700.
			v.follow(1.)
			v.camera.reset_smoothing()
			await capture("lamp"+str(hp))
			v.hero.position.x=4910.
			v.follow(1.)
			v.camera.reset_smoothing()
	v.state.taken.append_array([13,24,40])
	v._update_daylight(1.)
	assert(v.max_hp()==5 and v.daylight_loss==.75)
	var snap=s.save_bridge.build_snapshot(s)
	assert(snap.valley.charge==65 and snap.valley.hp==1)
	print("PASS light 4..1, invulnerability, shield, extra red buttons, independent clock")
	sm.wait_to_time_of_day("night")
	await die(0)
	assert(v.hero.position==bench-Vector2(0,3) and v.winding.charge==65)
	assert(sm.active_data.world.time_of_day==original)
	assert(sm.active_data.valley.hp==5 and sm.active_data.valley.charge==65)
	for i in 100:s.step(DT,0.,false)
	assert(not v.rewind.visible)
	sm.wait_to_time_of_day("night")
	v.load_room(34,26)
	var door=v.entry
	assert(sm.active_data.boss_retry.active)
	await die(34)
	assert(v.entry==door and sm.active_data.world.time_of_day=="night")
	assert(sm.active_data.rest.room_id==0)
	print("PASS isolated save, rest, boss retry and double rewind")
	for i in 100:s.step(DT,0.,false)
	# A cleared bridge gives the full morning transition time to settle after healing.
	v.state.cleared.append(1)
	v.load_room(1,0)
	v.inv=0.
	v.hurt()
	v.winding.charge=145
	var saved=s.save_bridge.save_current(s,"valley_room")
	assert(saved.ok)
	sm.clear_session()
	unload_current_scene()
	for i in 5:await process_frame
	var loaded=sm.load_journey(1,false)
	assert(loaded.ok)
	s=preload("res://opening/dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	current_scene=s
	v=s.spur.valley
	assert(v.room==1 and v.hp==4 and v.max_hp()==5 and v.winding.charge==145)
	assert(is_equal_approx(v.daylight_loss,.1875))
	for i in 24:
		await physics_frame
		s.step(DT,0.,false)
	assert(v.hero.is_on_floor())
	var key=InputEventKey.new()
	key.keycode=KEY_Q
	key.physical_keycode=KEY_Q
	key.pressed=true
	Input.parse_input_event(key)
	await physics_frame
	s.step(DT,0.,false)
	assert(v.winding.active)
	key.pressed=false
	Input.parse_input_event(key)
	for i in 145:
		await physics_frame
		s.step(DT,0.,false)
	assert(v.hp==5 and v.winding.charge==45 and v.daylight_loss<.001)
	print("PASS disk reload, tap Q in main scene and return to full daylight")
	sm.clear_session()
	unload_current_scene()
	for i in 5:await process_frame
	quit()
