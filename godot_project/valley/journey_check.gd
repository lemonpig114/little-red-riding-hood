extends SceneTree

func _initialize():
	run.call_deferred()

func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	root.push_input(e)
	e.pressed=false
	root.push_input(e)

func run():
	var s=preload("res://opening/dawn.tscn").instantiate()
	root.add_child(s)
	await physics_frame
	var r=s.spur
	s.travel.place(s,15010.,true)
	r.test_blade=true
	r.cut=true
	r.new_grove(s)
	var v=r.valley
	for i in 4:await physics_frame
	key(KEY_M)
	assert(v.map and v.ui.is_visible_in_tree())
	key(KEY_ESCAPE)
	assert(not v.map)
	v.hero.position=v.exits[1]+Vector2(240,-3)
	for i in 15:await physics_frame
	assert(v.room==1)
	assert(v.mobs.size()==1 and v.mobs[0].rabbit!=null)
	var first=v.mobs[0]
	first.take_hit(100,1,0,false,null,null)
	var p=InputEventKey.new()
	p.keycode=KEY_P
	p.pressed=true
	root.push_input(p)
	for i in 30:await physics_frame
	print("P hold in embedded valley: ",v.refresh_hold)
	assert(v.refresh_hold>0. and v.mobs[0]==first)
	for i in 38:await physics_frame
	p.pressed=false
	root.push_input(p)
	assert(v.mobs.size()==1 and v.mobs[0]!=first and v.mobs[0].hp==60)
	assert(v.notice=="怪物已刷新")
	first=v.mobs[0]
	print("PASS embedded P respawn ",first.position," hero ",v.hero.position)
	# Restore the uncleared fixture for the remaining room transition checks.
	v.state.cleared.erase(1)
	v.hero.position=Vector2(v.Portal.EDGE-60,v.Portal.DECK_Y-3)
	await physics_frame
	assert(v.room==0)
	v.hero.position=Vector2(v.Portal.EDGE+90,v.Portal.DECK_Y-3)
	await physics_frame
	assert(v.room==1 and v.mobs.size()==1 and v.mobs[0]==first)
	# Seamless crossing 1 <-> 2 (no black fade, bridge rabbit stays strictly on bridge deck)
	v.hero.position=Vector2(v.Portal.PASS_START+160.,v.Portal.pass_y(v.Portal.PASS_START+160.)-3.)
	for i in 6:await physics_frame
	assert(v.room==2 and v.portal!=null and v.shade==0.)
	assert(v.mobs.size()==1 and v.mobs[0].position.x<=v.Portal.BRIDGE_END)
	v.hero.position=v.point(v.CROW_HOME-480.)
	for i in 45:await physics_frame
	assert(v.room==2 and v.mobs.size()==3 and v.mobs[1].crow!=null and v.mobs[2].hedgehog!=null)
	var crow=v.mobs[1]
	assert(crow.crow.state!=crow.crow.REST and v.mobs[0]==first)
	# The root crossing is seamless too. Keep all three encounters and the player's clock.
	var hero=v.hero
	var charge=v.winding.charge
	v.inv=0.
	v.hurt()
	v.hero.position=v.point(v.Portal.PASS_WIDTH+120.)-Vector2(0,3)
	for i in 12:await physics_frame
	assert(v.room==3 and v.hero==hero and v.shade==0.)
	assert(v.mobs.size()==4 and v.mobs[0]==first and v.mobs[1]==crow and v.mobs[3].encounter==3)
	v.hero.position=v.point(v.Portal.PASS_WIDTH-120.)-Vector2(0,3)
	for i in 45:await physics_frame
	assert(v.room==2 and v.hero==hero and v.shade==0.)
	assert(v.hp==3 and v.winding.charge==charge and v.daylight_loss==.25)
	# Returning to the bridge keeps its original rabbit.
	v.hero.position=Vector2(v.Portal.PASS_START-120.,v.Portal.DECK_Y-3.)
	for i in 6:await physics_frame
	print("bridge return ",v.room," ",v.hero.position," ",v.mobs.size()," ",first.position," ",first.rabbit.altitude)
	assert(v.room==1 and v.portal!=null and v.mobs.size()==4 and v.mobs[0]==first)
	assert(is_equal_approx(first.position.y+first.rabbit.altitude,v.Portal.DECK_Y))
	# Verify Room 23 hoist gate lock remains intact in Room 0
	assert(v.A.lock(0,23,v.state)!="")
	v.state.open.append(23)
	assert(v.A.lock(0,23,v.state)=="")
	v.state.open.erase(23)
	for id in 60:
		v.load_room(id,1)
		await physics_frame
		# Room 0 entered from 1 starts on the shared bridge deck at x=4080.
		assert(v.mobs.size()==(1 if id in [0,1,3] else 0))
		if id==3:assert(v.mobs[0].encounter==3)
		if id in [0,1]:assert(v.room==1 and v.mobs[0].rabbit!=null)
		if id==34:
			v.hero.position=v.props["借风"]
			v.action(true)
			assert(v.wind)
		if id==38:
			v.hero.position=v.props["银线"]
			v.action(true)
			assert(38 in v.state.taken)
	key(KEY_R)
	for i in 28:await physics_frame
	assert(v.room==0 and v.hero.position.distance_to(v.props["歇脚存档"])<8)
	v.hero.position=Vector2(300,0)
	r.close_grove(s)
	r.new_grove(s)
	await physics_frame
	v=r.valley
	assert(v.wind and 38 in v.state.taken and v.state.cut and v.state.seen.size()==60)
	print("PASS 60 rooms, bridge rabbit, slope crow, root rabbit, map, E, return and rewards")
	quit()
