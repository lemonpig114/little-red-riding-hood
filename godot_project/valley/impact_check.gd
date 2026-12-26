extends SceneTree
const Impact=preload("res://scripts/impact.gd")
const DT=1./60.

func _initialize():
	run.call_deferred()

func run():
	var v=preload("valley.gd").new()
	v.opening_traveller=true
	v.opening_blade=true
	v.opening_cut=true
	root.add_child(v)
	v.load_room(1,0)
	await physics_frame
	var b=v.mobs[0]
	var r=b.rabbit
	var h=v.hero
	h._set_facing(1)
	for clip in r.clips.values():
		for frame in clip:assert(frame!=null and frame.get_size()==Vector2(448,352))
	var tiers={r.WAIT:0,r.BOUND:0,r.COIL:0,r.BACK:1,r.WINDUP:1,r.KICK:2,r.POUNCE:2,r.RECOVER:0}
	var attacks={"slash_1":1,"slash_2":1,"dash_thrust":1,"charged_finisher":2,"enhanced_counter":2,"energy_release":3}
	for move in attacks:
		h._attack_kind=move
		for phase in tiers:
			r.change(phase)
			b.hp=60
			b.dir=-1
			h._deliver_hit(b,1,-30,true,0,b.position,1.)
			assert(b.hp==59)
			assert((r.state!=phase)==(attacks[move]>tiers[phase]))
	assert(not Impact.breaks(Impact.Force.EXTREME,Impact.Armor.UNBREAKABLE))
	print("PASS 48 move/armor cases, damage through armor")
	for direction in [-1,1]:
		for a in [-30,28]:
			b.dir=-1
			b.position=b.home
			b.hp=60
			r.change(r.COIL)
			b.take_hit(20,direction,a,false,0,b.position)
			b.tick(DT)
			assert(r.state==r.STUN and r.side==("front" if direction==1 else "rear"))
			assert(r.cut==("up" if a<0 else "down") and direction*(b.position.x-b.home.x)>0.)
			for i in 24:b.tick(DT)
			assert(r.state==r.WAIT and r.altitude==0.)
		for force in [Impact.Force.HEAVY,Impact.Force.EXTREME]:
			b.position=b.home
			b.hp=60
			r.change(r.WINDUP)
			b.take_impact(45,direction,38.,force,0,b.position)
			assert(r.state==r.LAUNCHED)
			var peak=0.
			for i in 60:
				b.tick(DT)
				peak=maxf(peak,r.altitude)
				if r.state==r.BRACE:break
			assert(r.state==r.BRACE and r.altitude==0. and b.position.y==b.home.y)
			assert(direction*(b.position.x-b.home.x)>50.)
			assert(peak>60. if force==3 else peak>18.)
			print("land ",direction," force ",force," peak ",peak," travel ",b.position.x-b.home.x)
			for i in 28:b.tick(DT)
			assert(r.state==r.WAIT)
	# Exercise real sword contact with the existing animation timer and damage.
	var metal_hits:Array[String]=[]
	h.foley.connect(func(kind,_db,_pitch):
		if kind in ["hit_light","hit_heavy","hit_kill"]:metal_hits.append(kind)
	)
	# 1. Light hit during armor (WINDUP, Armor.LIGHT): deals HP damage, does not break armor, still plays one flesh cut sound.
	b.position=b.home
	b.hp=60
	b.dir=-1
	r.change(r.WINDUP)
	h.position=b.home-Vector2(185,3)
	var hits_before=h.cut_play_count
	for i in 22:
		await physics_frame
		v.step(DT,0.,false,false,false,i==0,false,false)
		if b.hp<60:break
	assert(b.hp==40 and r.state==r.WINDUP)
	assert(h.cut_play_count==hits_before+1 and h.cut_sound.stream in h.CUT_LIGHTS and h.cut_sound.bus==&"SFX")
	assert(metal_hits.is_empty())
	for i in 48:
		await physics_frame
		v.step(DT,0.,false,false,false,false,false,false)
	# 2. Dash thrust: classified as LIGHT force and plays light flesh cut variant.
	b.position=b.home
	b.hp=60
	b.dir=-1
	r.altitude=0.
	r.change(r.COIL)
	h.position=b.home-Vector2(220,3)
	h.velocity=Vector2.ZERO
	h._start_dash_thrust()
	hits_before=h.cut_play_count
	for i in 24:
		await physics_frame
		v.step(DT,0.,false,false,false,false,false,false)
		if b.hp<60:break
	assert(b.hp<60 and h.cut_play_count==hits_before+1 and h.cut_sound.stream in h.CUT_LIGHTS and h.cut_sound.bus==&"SFX")
	assert(metal_hits.is_empty())
	for i in 48:
		await physics_frame
		v.step(DT,0.,false,false,false,false,false,false)
	# 3. Charged finisher: classified as HEAVY force, interrupts WINDUP, plays CUT_HEAVY once.
	b.position=b.home
	b.hp=60
	b.dir=-1
	r.altitude=0.
	r.change(r.WINDUP)
	h.position=b.home-Vector2(185,3)
	h.velocity=Vector2.ZERO
	h._start_charged_finisher()
	hits_before=h.cut_play_count
	for i in 24:
		await physics_frame
		v.step(DT,0.,false,false,false,false,false,false)
		if b.hp<60:break
	assert(b.hp==15 and r.state==r.LAUNCHED)
	assert(h.cut_sound.stream==h.CUT_HEAVY and h.cut_sound.playing and h.cut_sound.bus==&"SFX" and h.cut_play_count==hits_before+1)
	assert(metal_hits.is_empty())
	assert(h._hitstop_timer>.08 and h._shake_strength>5. and h._shake_dir.x>0.)
	var paint=v.world.get_node("BridgeBlood")
	assert(not paint._bursts.is_empty() and not paint._jets.is_empty())
	var contact=paint.to_global(paint._bursts.back().pos)
	assert(contact.distance_to(b.get_hit_center())<65.)
	print("PASS heavy cut / stop ",h._hitstop_timer," kick ",h._shake_strength," contact ",contact)
	print("PASS charged sword contact interrupted windup, remaining HP ",b.hp)
	b.hp=1
	r.change(r.KICK)
	r.locked=true
	r.altitude=310.
	b.position.y=b.home.y-310.
	b.take_hit(20,1,28.,false,0,b.position)
	assert(r.state==r.LAUNCHED and r.altitude==310. and not b.is_alive())
	for i in 40:
		b.tick(DT)
		if r.state==r.FALL:break
	assert(r.state==r.FALL and b.visible and r.altitude==0.)
	for i in 50:b.tick(DT)
	assert(not b.visible and r.image.texture==r.clips.fall.back())
	print("PASS aerial lethal through armor, landing before death fade")
	# Let the actual hero complete the swing and release its hit effects.
	for i in 100:
		await physics_frame
		v.step(DT,0.,false,false,false,false,false,false)
	v.queue_free()
	for i in 5:await process_frame
	quit()
