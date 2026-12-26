extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var g=preload("valley.gd").new()
	g.opening_traveller=true
	g.opening_blade=true
	g.opening_cut=true
	root.add_child(g)
	g.load_room(1,0)
	await physics_frame
	var h=g.hero
	var b=g.mobs[0]
	var r=b.rabbit
	var road=g.portal
	h.position=Vector2(4910,road.DECK_Y)
	var dawn=Vector2.ZERO
	for hp in [4,3,2,1]:
		g.hp=hp
		g._update_daylight(1.,true)
		if hp==1:
			h.position.x=road.lamp.position.x-145.
			b.position.x=road.lamp.position.x+145.
		g.follow(1.)
		await process_frame
		var p=road.prints
		var key=road.vista.grove.canvas_sun()
		assert(r.image.material.get_shader_parameter("sun_key")==key)
		assert(road.masonry.get_shader_parameter("sun_key")==key)
		assert(p.parts.size()>20)
		for actor in [h,b]:
			var sun=p.actors[actor][0]
			assert(sun.visible)
			var cast=sun.material.get_shader_parameter("cast")
			assert(cast.y*key.z<0.)
			if hp==4:
				dawn=cast
				assert(cast.x>0. and key.x<0.)
			if hp==3:assert(absf(cast.x)<.001)
			if hp==2:assert(cast.x<-absf(dawn.x) and key.x>0.)
			if hp==1:
				assert(cast.x>0. and key.y<-.8)
				var lamp=p.actors[actor][1]
				assert(lamp.visible and lamp.material.get_shader_parameter("cast").x*(actor.position.x-road.lamp.position.x)>0.)
	print("PASS common sun, noon shortening, sunset reversal and local lamp")
	g.hp=4
	g._update_daylight(1.,true)
	b.position.y-=140.
	r.altitude=140.
	r.image.flip_h=true
	r.image.texture=r.dive[2]
	g.follow(1.)
	await process_frame
	var shade=road.prints.actors[b][0]
	assert(is_equal_approx(shade.position.y,road.DECK_Y))
	assert(is_equal_approx(shade.material.get_shader_parameter("lift"),140.))
	assert(shade.material.get_shader_parameter("inv_size").x<0.)
	var index=r.TILES.INDEX.dive02
	assert(r.image.material.get_shader_parameter("tile")==Vector2(index%13,floori(index/13.)))
	h.position=Vector2(8710.,g.floor_at(8710.))
	g.follow(1.)
	await process_frame
	var bank=road.prints.actors[h][0].material.get_shader_parameter("ground")
	assert(bank[17]<bank[16] and bank[16]<bank[15])
	h.position=Vector2(7550.,-332.)
	g.follow(1.)
	await process_frame
	var rock=road.prints.actors[h][0]
	assert(absf(rock.position.y+332.)<1. and rock.material.get_shader_parameter("limits").x>=-90.)
	g.refresh_hold=1.
	g._process(0.)
	await process_frame
	await process_frame
	assert(road.prints.actors.size()==2 and road.prints.actors.has(g.mobs[0]))
	print("PASS jump, flipped surface tile, slope, rock ledge and P replacement")
	g.queue_free()
	for i in 5:await process_frame
	quit()
