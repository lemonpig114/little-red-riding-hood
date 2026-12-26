extends SceneTree

const DT=1./60.
const SHOT_DIR="res://../exports/valley/crow_tune/"
var g
var bird
var c
var h
var snap=false
var images={}

func _initialize():
	run.call_deferred()

func step(attack=false,jump=false):
	g.inv=2.
	g.step(DT,0.,jump,false,false,attack,false,false)

func capture(tag):
	if not snap or tag in images:return
	images[tag]=true
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var size=img.get_size()
	var w=mini(1510,size.x)
	var y=clampi(int(size.y*.5)-475,0,maxi(0,size.y-975))
	img.get_region(Rect2i((size.x-w)/2,y,w,mini(975,size.y))).save_png(ProjectSettings.globalize_path(SHOT_DIR+tag+".png"))

func run():
	snap=DisplayServer.get_name()!="headless"
	if snap:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	g=preload("valley.gd").new()
	g.opening_traveller=true
	g.opening_blade=true
	g.opening_cut=true
	root.add_child(g)
	g.load_room(2,1)
	h=g.hero
	await physics_frame
	h.position=g.point(g.CROW_HOME-2480.)
	g.follow(1.)
	g.camera.reset_smoothing()
	step()
	assert(g.mobs.size()==2 and g.mobs[1].hedgehog!=null)
	bird=g.mobs[0]
	c=bird.crow
	c.rng.seed=7981
	assert(c.state==c.REST and bird.position==bird.home and c.frames.size()==9)
	assert(c.HEIGHT==304. and c.CRUISE_HEIGHT==385. and c.eye_power()==0.)
	assert(is_equal_approx(c.WIND,.68) and is_equal_approx(c.RECOVERY,.40))
	var initial_unhurt=c.unhurt
	c.unhurt=5.
	assert(is_equal_approx(c.base_height(),c.CRUISE_HEIGHT))
	c.unhurt=7.5
	var midway=c.base_height()
	c.unhurt=10.
	assert(absf(c.base_height()-322.)<2. and c.base_height()<midway and midway<c.CRUISE_HEIGHT)
	c.unhurt=initial_unhurt
	h.position=g.point(g.CROW_HOME-517.)
	h.velocity=Vector2.ZERO
	g.follow(1.)
	g.camera.reset_smoothing()
	var launches=[]
	var feathers=[]
	var last=-1
	var pin
	var planned
	var coasting
	var low=false
	var loaded=false
	var dove=false
	var charge_at=0.
	var recoil_at=0.
	var recoil_y=0.
	var eye=Vector2.INF
	var moved_eye=false
	var rose=false
	var checked_lower=false
	var checked_hover=false
	for i in 1950:
		await physics_frame
		step()
		if c.unhurt>=10.:
			assert(absf(c.base_height()-322.)<2.)
			checked_lower=true
		if last!=c.state:
			if last==c.RECOIL and not loaded:
				assert(c.combat-recoil_at>=c.RECOVERY-.001 and c.combat-recoil_at<=c.RECOVERY+DT+.001)
				assert(recoil_y-bird.position.y>40.)
				rose=true
			print("CROW ",i," ",c.state," ",bird.position," ",c.combat)
			last=c.state
			if last==c.CHARGE:
				charge_at=c.combat
				eye=Vector2.INF
			if last==c.ALERT:
				planned=c.hunt_in
				assert(planned>=4. and planned<=8.)
			if last==c.DIVE:
				launches.append(c.combat)
				dove=true
				if launches.size()==1:
					# A pending feather can finish charging and recoiling before MARK.
					assert(c.combat>=planned+.5-DT and c.combat<=planned+.5+c.WIND+c.RECOVERY+4.*DT)
				else:assert(c.combat-launches[0]>=15.)
			if last==c.COAST:coasting=bird.position
			if last==c.CLIMB:
				assert(absf(bird.position.x-coasting.x)>58.)
				low=true
			if last==c.CARRY:
				assert(c.loaded and c.lifting)
				loaded=c.loaded
			if last==c.RECOIL and not loaded:
				if not feathers.is_empty():assert(c.combat-feathers.back()>=1.999 and c.combat-feathers.back()<=3.001)
				else:assert(absf(c.combat-2.1)<3.*DT)
				assert(c.combat-charge_at>=c.WIND-.001 and c.combat-charge_at<=c.WIND+DT+.001)
				feathers.append(c.combat)
				assert(c.vel.length()>300. and c.vel.y< -300.)
				recoil_y=bird.position.y
				recoil_at=c.combat
		if c.state==c.ALERT and c.age>.16:await capture("rest")
		if c.state==c.HOVER and c.combat<1.4:
			assert(absf(g.floor_at(bird.position.x)-bird.position.y-c.CRUISE_HEIGHT)<30.)
			checked_hover=true
			await capture("hover")
		var light:Vector3=c.image.material.get_shader_parameter("eye_light")
		if c.state in [c.CHARGE,c.MARK,c.THROW] and c.age>.085:
			assert(light.is_finite() and light.z>0. and light.z<=1.)
			assert(light.x>130. and light.x<150. and light.y>199. and light.y<240.)
			if c.wind_progress()>.84:assert(light.z>.96)
			if c.state==c.CHARGE:
				var center=Vector2(light.x,light.y)
				if not eye.is_finite():eye=center
				elif eye.distance_to(center)>.1:moved_eye=true
				if c.age>c.WIND-.10:await capture("charge")
		elif c.state in [c.HOVER,c.STUN] or (c.state in [c.RECOIL,c.DIVE] and c.age>=.07):
			assert(light.is_zero_approx())
		if c.state==c.RECOIL and c.age>.046:await capture("cast")
		if c.state==c.RECOIL and c.age>.23 and not loaded:await capture("recoil")
		if c.state==c.DIVE and c.age>c.duration*.55:await capture("dive")
		if c.state==c.CARRY and c.age>.85:await capture("carry")
		for shot in get_nodes_in_group("crow_shots"):
			if shot.is_in_group("crow_quills"):continue
			if not shot.steel and shot.age>.22:await capture("feather")
			if shot.steel and shot.stuck and not shot.broken:
				pin=shot
				if shot.age>.23:await capture("pin")
		if is_instance_valid(pin) and pin.age>.3 and (snap or launches.size()>=2):break
	assert(dove and low and loaded and not feathers.is_empty() and is_instance_valid(pin))
	assert(checked_hover and moved_eye and rose)
	print("PASS sight, height, recoil, cadence, inertia, pluck and pin ",launches," ",feathers)
	if not snap:
		assert(launches.size()>=2 and checked_lower)
		h.position=g.point(g.CROW_HOME-2480.)
		g.follow(1.)
		for i in 260:
			await physics_frame
			step()
			if c.state==c.REST:break
		assert(c.state==c.REST and bird.position==bird.home and c.hunt_in>8.)
		assert(is_instance_valid(pin) and pin.stuck and not pin.broken)
		var remaining=c.hunt_in
		h.position=g.point(g.CROW_HOME-430.)
		g.follow(1.)
		step()
		assert(c.state==c.ALERT and is_equal_approx(c.hunt_in,remaining-DT))
		print("PASS off-screen return, cooldown retained and steel remains ",c.hunt_in)
	var saved_age=pin.age
	g.map=true
	step()
	assert(pin.age==saved_age)
	g.map=false
	h.position=g.point(pin.position.x-131.)-Vector2(0,2)
	h.velocity=Vector2.ZERO
	h._set_facing(1)
	for i in 40:
		await physics_frame
		step(i==3)
		if pin.broken:break
	assert(pin.broken)
	for i in 18:
		await physics_frame
		step()
	assert(not is_instance_valid(pin))
	print("PASS map pause and live J cut")
	g.refresh_hold=1.
	g._process(0.)
	bird=g.mobs[0]
	c=bird.crow
	h.position=g.point(g.CROW_HOME-315.)
	g.follow(1.)
	for i in 90:
		await physics_frame
		step()
		if c.state==c.HOVER:break
	assert(c.state==c.HOVER)
	for i in 22:
		await physics_frame
		step(false,i==0)
		if i%5==0:print("JUMP ",i," ",h.velocity," ",h.position," ",c.state," ",c.airborne," ",c.evade_time)
		if i<8:assert(c.evade_time<=0.)
	assert(c.evade_in>1.)
	assert(c.unhurt>1.)
	print("PASS delayed airborne observation ",c.evade_in)
	h.position=bird.get_hit_center()+Vector2(-126.,120.)
	h.velocity=Vector2.ZERO
	h._set_facing(1)
	for i in 24:
		await physics_frame
		step(i==0)
		if bird.hp<bird.full:break
	assert(bird.hp<bird.full and c.state==c.STUN)
	assert(c.unhurt<=DT+.001 and is_equal_approx(c.base_height(),c.CRUISE_HEIGHT))
	bird.take_hit(100,1,0,false,null,null)
	assert(2 not in g.state.cleared)
	var ground=g.mobs[1]
	ground.take_hit(2000,1,0,false,null,null)
	assert(2 in g.state.cleared and 1 not in g.state.cleared and 3 not in g.state.cleared)
	assert(not ground.hedgehog.pluck())
	for i in 17:
		await physics_frame
		step()
	assert(not ground.hedgehog.is_in_group('crow_quills'))
	g.load_room(2,1)
	g.hero.position=g.point(g.CROW_HOME)
	step()
	assert(g.mobs.is_empty())
	print("PASS P respawn, air sword, interrupt and independent clear")
	if not snap:await check_approach()
	g.queue_free()
	for i in 6:await process_frame
	quit()

func check_approach():
	# Identical run-up and early slash, using the post-briar movement from spur.gd.
	h=g.hero
	h.jump_velocity=-1320.
	h.move_speed=570.
	for quiet in [false,true]:
		h.position=g.point(g.CROW_HOME-350.)
		h.velocity=Vector2.ZERO
		h._set_facing(1)
		g.follow(1.)
		g.refresh_hold=1.
		g._process(0.)
		bird=g.mobs[0]
		c=bird.crow
		for i in 95:
			await physics_frame
			step()
			if c.state==c.HOVER:break
		assert(c.state==c.HOVER)
		# Isolate flight from committed attacks for both runs.
		c.unhurt=10. if quiet else 0.
		c.feather_in=2.
		for i in 33:
			await physics_frame
			g.step(DT,1. if i>11 else 0.,false,false,false,false,false,false)
		for i in 25:
			await physics_frame
			g.step(DT,1.,i==0,false,false,i==4,false,false)
			if bird.hp<bird.full:break
		print("Jump approach quiet=",quiet," HP ",bird.hp)
		assert((bird.hp<bird.full)==quiet)
		if quiet:assert(c.state==c.STUN and c.unhurt<=DT)
	print("PASS early running jump slash misses a wary crow, connects after it descends")
