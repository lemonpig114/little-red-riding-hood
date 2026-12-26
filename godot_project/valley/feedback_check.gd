extends SceneTree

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
	var paint=v.world.get_node("BridgeBlood")
	var h=v.hero
	var dt=1./60.
	assert(paint.get_viewport()==h.get_viewport())
	for dir in [1,-1]:
		b.dir=dir
		r.start=b.home.x
		r.end=r.start+456.*dir
		r.change(r.POUNCE)
		for i in 22:
			b.tick(dt)
			await process_frame
		r.start=b.position.x
		h.position.x=r.start+dir*320.
		r.locked=false
		r.change(r.KICK)
		for i in 50:
			b.tick(dt)
			await process_frame
	print("PASS wake animation sampled in both directions")
	for dir in [1,-1]:
		b.position=Vector2(v.Portal.EDGE+40. if dir==1 else v.Portal.BRIDGE_END-40.,v.Portal.DECK_Y)
		for i in 5:
			b.hp=60
			b.take_hit(10,dir,28. if i%2 else -30.,i%2==1,0,b.position-Vector2(0,65))
			for j in 8:await process_frame
		for i in 32:await process_frame
	assert(not paint._floor_stains.is_empty())
	for stain in paint._floor_stains:
		var x=paint.to_global(stain.pos).x
		assert(x>=v.Portal.EDGE and x<=v.Portal.BRIDGE_END)
	assert(paint._wall_stains.is_empty() and paint._curb_drips.is_empty())
	print("PASS edge splashes ",paint._floor_stains.size())
	# Drive the painter separately from the rabbit to reproduce local hitstop.
	paint.set_process(false)
	for i in 20:paint._process(.05)
	assert(paint.cuts.is_empty() and paint.blooms.is_empty())
	for heavy in [false,true]:
		for fatal in [false,true]:
			v.refresh_hold=1.
			v._process(0.)
			b=v.mobs[0]
			r=b.rabbit
			var direction=-1 if heavy else 1
			var angle=-30. if heavy else 28.
			b.take_hit(100 if fatal else 10,direction,angle,heavy,0,b.get_hit_center())
			assert(paint.cuts.size()==1 and paint._air_mists.is_empty())
			assert(paint.cuts[0].axis.x*direction>0. and paint.cuts[0].axis.y*angle>0.)
			var field=paint.blooms[0]
			assert(field.kind==(paint.Ink.BLOOM if fatal else paint.Ink.WOUND))
			assert(field.mesh.surface_get_array_len(0)==4*(field.counts.x+field.counts.y+field.counts.z))
			assert(paint.blooms.size()==1 and paint.landings.is_empty())
			v.map=true
			paint._process(.05)
			assert(paint.cuts[0].age==0. and field.age==0.)
			v.map=false
			paused=true
			assert(not paint.can_process())
			paused=false
			for i in 6:paint._process(dt)
			assert(paint.cuts.is_empty() and paint._air_mists.size()==1)
			for i in 4:paint._process(dt)
			assert(paint._air_mists.size()==(2 if fatal else 1))
			if fatal:
				for i in 12:b.tick(dt)
				assert(paint.landings.is_empty())
				for i in 80:b.tick(dt)
				assert(paint.landings.size()==1 and not b.visible)
				assert(paint.blooms.size()==2 and paint.blooms[1].kind==paint.Ink.ASH)
				v.refresh_hold=1.
				v._process(0.)
				assert(not b.is_inside_tree() and paint.blooms[0]==field)
			for i in 20:paint._process(.05)
			assert(paint.landings.is_empty() and paint.blooms.is_empty() and paint._air_mists.is_empty())
	print("PASS light/heavy, lethal timing, map/pause, single landing and world residue on P")
	v.queue_free()
	for i in 5:await process_frame
	quit()
