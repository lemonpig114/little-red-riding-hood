extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var valley=preload("valley.gd").new()
	valley.opening_traveller=true
	valley.opening_cut=true
	valley.opening_blade=true
	root.add_child(valley)
	valley.load_room(1,0)
	await physics_frame
	assert(valley.mobs.size()==1)
	var foe=valley.mobs[0]
	var rabbit=foe.rabbit
	assert(rabbit.image.scale.is_equal_approx(Vector2.ONE*(62./89.6)*1.35))
	assert(is_zero_approx(rabbit.image.position.y+89.*rabbit.image.scale.y))
	assert(foe.get_hit_extents().is_equal_approx(Vector2(78,52)*1.35))
	assert(foe.get_hit_center().is_equal_approx(foe.position+Vector2(foe.dir*9,-57)*1.35))
	var hero=valley.hero
	var paint=valley.world.get_node("BridgeBlood")
	var dt=1./60.
	var hp=valley.hp
	valley.inv=0.
	hero.position=Vector2(foe.position.x-32,valley.Portal.DECK_Y)
	for i in 24:foe.tick(dt)
	assert(valley.hp==hp and rabbit.state==rabbit.WAIT and foe.hp==60)
	assert(rabbit.image.material.get_shader_parameter("eye_light")==Vector3.ZERO)
	assert(rabbit.image.material.get_shader_parameter("seam")==Vector3.ZERO)
	var home=foe.position.x
	hero.position.x=home-1450.
	for i in 35:foe.tick(dt)
	assert(not rabbit.pursuing and foe.position.x<home-100.)
	hero.position.x=home-900.
	for i in 30:foe.tick(dt)
	assert(rabbit.pursuing and foe.position.x<home-238.)
	for avoid in [true,false]:
		foe.position=foe.home
		rabbit.altitude=0.
		hero._is_dashing=avoid
		rabbit.change(rabbit.WAIT,0.)
		rabbit.counter=false
		var from=foe.position.x
		hero.position=Vector2(from-425,valley.Portal.DECK_Y)
		for i in 40:
			foe.tick(dt)
			if i==5:assert(rabbit.warning.playing and rabbit.warning.bus==&"SFX")
			if i==18:
				var light=rabbit.image.material.get_shader_parameter("eye_light")
				assert(light.z>.98 and Vector2(light.x,light.y).is_equal_approx(rabbit.COIL_EYES[3]))
				assert(rabbit.image.material.get_shader_parameter("seam").z>.98)
				assert(rabbit.image.material.get_shader_parameter("rush_px")==Vector2.ZERO)
			if i==28:
				assert(rabbit.image.material.get_shader_parameter("eye_light")==Vector3.ZERO)
				assert(rabbit.image.material.get_shader_parameter("seam").z>.95)
				assert(rabbit.image.material.get_shader_parameter("rush_px").x< -20.)
			if i==24:assert(rabbit.attack_sound.playing and rabbit.attack_sound.stream==rabbit.SWIPE)
			if i<19:assert(is_equal_approx(foe.position.x,from))
		assert(rabbit.state==rabbit.RECOVER and absf(from-foe.position.x-456.)<2.)
		assert(rabbit.image.material.get_shader_parameter("rush_px")==Vector2.ZERO)
		assert(valley.hp==(hp if avoid else hp-1))
		print("landing ",foe.position," dodge ",avoid," hp ",valley.hp)
		assert(foe.position.y==valley.Portal.DECK_Y)
	valley.inv=0.
	var origin=foe.position.x
	hero.position.x=origin-152.
	assert(is_equal_approx(rabbit.recovery_time(false)+.74,1.12*1.2))
	for i in 65:foe.tick(dt)
	assert(rabbit.state==rabbit.WINDUP and foe.position.x>origin+150.)
	var peak=0.
	var launch=foe.position.x
	var locked_x=INF
	var saw_kick_light=false
	for i in 85:
		foe.tick(dt)
		var light=rabbit.image.material.get_shader_parameter("eye_light")
		if rabbit.state==rabbit.WINDUP and light.z>.98:saw_kick_light=true
		peak=maxf(peak,rabbit.altitude)
		if rabbit.state==rabbit.KICK:
			if rabbit.elapsed>.07:assert(light==Vector3.ZERO)
			if rabbit.elapsed<.56:assert(valley.hp==hp-1)
			if not rabbit.locked:
				assert(is_equal_approx(foe.position.x,launch))
				if rabbit.altitude>310.:hero.position.x=launch-360.
			elif is_inf(locked_x):
				locked_x=rabbit.end
				assert(absf(launch-locked_x-454.)<5.)
				hero.position.x+=25.
			else:assert(rabbit.end==locked_x)
	print("kick ",peak," hp ",valley.hp)
	assert(saw_kick_light)
	print("PASS eye highlights for coil, windup and release")
	assert(peak>397. and rabbit.state==rabbit.RECOVER and valley.hp==hp-2)
	assert(is_equal_approx(foe.position.x,locked_x))
	for dist in [12.,1500.]:
		rabbit.lock_dive(foe,Vector2(launch+dist,valley.Portal.DECK_Y))
		var angle=rad_to_deg(atan2(398.,rabbit.end-launch))
		assert(absf(angle-(65. if dist<100. else 30.))<.01)
	assert(rabbit.attack_sound.stream==rabbit.HEAVY)
	# When the player disengages, do not chain a kick or turn into a homing attack.
	assert(rabbit.retreat_cd>0.)
	rabbit.retreat_cd=0.
	rabbit.counter=true
	rabbit.change(rabbit.WAIT,0.)
	hero.position.x=foe.position.x+125.
	foe.tick(dt)
	assert(rabbit.state==rabbit.BACK)
	hero.position.x+=520.
	for i in 20:foe.tick(dt)
	assert(rabbit.state==rabbit.WAIT and is_zero_approx(rabbit.altitude))
	assert(rabbit.image.material.get_shader_parameter("paper")!=null)
	for frame in rabbit.hop+rabbit.kick+rabbit.back+rabbit.idle+rabbit.dive:assert(frame!=null)
	var metal_hits:Array[String]=[]
	hero.foley.connect(func(kind,_db,_pitch):
		if kind in ["hit_light","hit_heavy","hit_kill"]:metal_hits.append(kind)
	)
	hero.position=Vector2(foe.position.x-185,valley.Portal.DECK_Y-3)
	hero._set_facing(1)
	rabbit.change(rabbit.WAIT,0.)
	for i in 14:foe.tick(dt)
	assert(rabbit.state==rabbit.COIL)
	var saw_first_burst=false
	for i in 125:
		await physics_frame
		valley.step(dt,0.,false,false,false,i in [0,19,39],false,false)
		# The light mist can dissipate before the first droplet has landed.
		if hero.cut_play_count==1 and not paint._bursts.is_empty():saw_first_burst=true
		if i==13:
			assert(hero.cut_sound.stream==hero.CUT_LIGHT and hero.cut_sound.bus==&"SFX" and hero.cut_play_count==1 and hero._shake_strength<4.)
			assert(saw_first_burst)
		if i==35:
			assert(foe.hp==18)
			assert(hero.cut_sound.stream==hero.CUT_LIGHT_ALT and hero.cut_play_count==2)
		if i==13:
			assert(foe.hp==40 and rabbit.state==rabbit.STUN)
			assert(rabbit.image.material.get_shader_parameter("seam")==Vector3.ZERO)
		if i==70:
			assert(foe.hp<=0 and foe.visible and rabbit.state==rabbit.FALL)
			assert(hero.cut_play_count==3 and hero.cut_sound.stream==hero.CUT_LIGHT and hero.cut_sound.pitch_scale<.94)
	assert(metal_hits.is_empty())
	assert(foe.hp<=0 and not foe.visible and 1 in valley.state.cleared)
	assert(not paint._floor_stains.is_empty() and paint._wall_stains.is_empty() and paint._curb_drips.is_empty())
	for stain in paint._floor_stains:
		var pos=paint.to_global(stain.pos)
		assert(pos.y>=valley.Portal.DECK_Y and pos.y<valley.Portal.DECK_Y+7.)
		assert(pos.x>=valley.Portal.EDGE and pos.x<=valley.Portal.BRIDGE_END)
	print("PASS light cut, directional bridge splatter ",paint._floor_stains.size())
	valley.load_room(1,2)
	hero=valley.hero
	hero.foley.connect(func(kind,_db,_pitch):
		if kind in ["hit_light","hit_heavy","hit_kill"]:metal_hits.append(kind)
	)
	assert(valley.mobs.is_empty())
	# Empty swing with no target must not trigger any flesh or metal hit sound.
	var hits_before_whiff=hero.cut_play_count
	for i in 45:
		await physics_frame
		valley.step(dt,0.,false,false,false,i==0,false,false)
	assert(hero.cut_play_count==hits_before_whiff and metal_hits.is_empty())
	var key=InputEventKey.new()
	key.keycode=KEY_P
	key.pressed=true
	root.push_input(key)
	valley._process(.9)
	key.pressed=false
	root.push_input(key)
	valley._process(.2)
	assert(valley.mobs.is_empty())
	key.pressed=true
	root.push_input(key)
	valley._process(1.)
	assert(valley.mobs.size()==1 and 1 in valley.state.cleared)
	var fresh=valley.mobs[0]
	fresh.hp=1
	key.echo=true
	root.push_input(key)
	valley._process(2.)
	assert(valley.mobs[0]==fresh and fresh.hp==1)
	key.echo=false
	key.pressed=false
	root.push_input(key)
	key.pressed=true
	root.push_input(key)
	valley._process(1.)
	assert(valley.mobs.size()==1 and valley.mobs[0]!=fresh and valley.mobs[0].hp==60)
	assert(not fresh.is_inside_tree())
	# Verify next real sword hit after P respawn still triggers one alternating flesh sound, and pause/SFX bus work.
	var respawned=valley.mobs[0]
	var before_respawn_hits=hero.cut_play_count
	hero.position=Vector2(respawned.position.x-185,valley.Portal.DECK_Y-3)
	hero.velocity=Vector2.ZERO
	hero._set_facing(1)
	respawned.rabbit.change(respawned.rabbit.COIL)
	for i in 24:
		await physics_frame
		valley.step(dt,0.,false,false,false,i==0,false,false)
		if respawned.hp<60:break
	assert(respawned.hp in [38,40] and hero.cut_play_count==before_respawn_hits+1)
	assert(hero.cut_sound.stream==hero.CUT_LIGHT and hero.cut_sound.bus==&"SFX")
	assert(metal_hits.is_empty())
	var sfx_bus:=AudioServer.get_bus_index(&"SFX")
	assert(sfx_bus>=0 and hero.cut_sound.process_mode==Node.PROCESS_MODE_INHERIT)
	paused=true
	assert(not hero.cut_sound.can_process())
	paused=false
	assert(hero.cut_sound.can_process())
	valley.mobs[0].take_hit(100,1,0,false,null,null)
	assert(valley.state.cleared.count(1)==1)
	key.pressed=false
	root.push_input(key)
	valley.load_room(1,2)
	assert(valley.mobs.is_empty())
	print("PASS P tap, hold, echo, live reset, cleared re-entry")
	print("PASS idle contact, evasion, landing, stagger, three real sword hits, re-entry")
	valley.queue_free()
	for i in 4:await process_frame
	quit()

