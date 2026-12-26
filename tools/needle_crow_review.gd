extends SceneTree
# Offline Forward+ survey, following Dawn's normal valley camera and lights.
func _initialize():
	if not ("survey" in OS.get_cmdline_user_args()):quit(1)
	else:run.call_deferred()

func needle_survey(s,g):
	var folder=ProjectSettings.globalize_path("res://../exports/valley/needle_air/frames/")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return false
	var prepared=false
	var released=false
	var seq=0
	var pin=null
	for i in 180:
		await physics_frame
		s.step(1./60.,0.,false)
		if g.mobs.is_empty():continue
		var bird=g.mobs[0]
		var c=bird.crow
		if not c:continue
		if not prepared:
			if c.state!=c.ALERT:continue
			# Fast-forward only the setup. Leave aim, release, impact and recoil
			# to Dawn's normal simulation and keep the original camera throughout.
			bird.position=bird.home-Vector2(0,c.CRUISE_HEIGHT)
			bird.reset_physics_interpolation()
			c.loaded=true
			c.change(c.CARRY)
			c.age=.84
			prepared=true
			continue
		if seq==0 and not (c.state==c.THROW and c.age>=c.STEEL_WIND-.10):continue
		if not is_instance_valid(pin):
			for shot in get_nodes_in_group("crow_shots"):
				if shot.is_in_group("crow_quills") or not g.world.is_ancestor_of(shot):continue
				if shot.steel:
					pin=shot
					break
		var phase="throw"
		if is_instance_valid(pin):
			if pin.broken:return false
			phase="embedded" if pin.stuck else "flight"
			if not pin.stuck:released=true
		await RenderingServer.frame_post_draw
		var still=root.get_texture().get_image()
		var size=still.get_size()
		var crop_size=Vector2i(mini(size.x,1504),mini(size.y,1008))
		var origin=(size-crop_size)/2
		origin.x=mini(origin.x+72,size.x-crop_size.x)
		var result=still.get_region(Rect2i(origin,crop_size)).save_png(folder+"shot_%03d.png"%seq)
		if result!=OK:return false
		print("NEEDLE ",seq," ",phase," ",pin.position if is_instance_valid(pin) else bird.position)
		seq+=1
		if is_instance_valid(pin) and pin.stuck and pin.age>=.18:
			return released and not pin.is_queued_for_deletion()
		if seq>=60:break
	return false

func run():
	var s=preload("res://opening/dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	current_scene=s
	await physics_frame
	s.morning.active=true
	s.morning.drawn=true
	s.spur.cut=true
	s.spur.restore_grove(s,2,1,Vector2(10500,-520),1)
	s.curtain.hide()
	var g=s.spur.valley
	g.load_room(2,1)
	g.hero.position=g.point(10500.)
	g.inv=0. # A player walking from the bridge has finished blinking on arrival.
	var moon="moon" in OS.get_cmdline_user_args()
	var roll="roll" in OS.get_cmdline_user_args()
	if moon:
		g.hp=1
		g.guard=true
		g._update_daylight(0.,true)
	g.follow(1.)
	g.camera.reset_smoothing()
	if "needle" in OS.get_cmdline_user_args():
		var ok=await needle_survey(s,g)
		unload_current_scene()
		for i in 8:await process_frame
		quit(0 if ok else 1)
		return
	var captured={}
	var previous_hp=g.hp
	var folder=ProjectSettings.globalize_path("res://../exports/valley/crow_roll/" if roll else "res://../exports/valley/crow_tune/")
	DirAccess.make_dir_recursive_absolute(folder)
	var seq=0
	if roll:DirAccess.make_dir_recursive_absolute(folder+"frames")
	for i in 1120:
		await physics_frame
		s.step(1./60.,0.,false)
		if g.mobs.is_empty():continue
		var c=g.mobs[0].crow
		if not c:continue
		if roll:
			if seq==0 and not (c.state==c.CHARGE and c.age>c.WIND-.115):continue
			await RenderingServer.frame_post_draw
			var still=root.get_texture().get_image()
			var origin=(still.get_size()-Vector2i(1280,800))/2+Vector2i(146,36)
			var crop=still.get_region(Rect2i(origin,Vector2i(1280,800)))
			var error=crop.save_png(folder+"frames/shot_%03d.png"%seq)
			assert(error==OK)
			for shot in get_nodes_in_group("crow_shots"):
				if shot.steel:continue
				var index=roundi(absf(shot.spin)*shot.ROLL_FRAMES/TAU)%shot.ROLL_FRAMES
				print("ROLL ",seq," view ",index," ",shot.position," ",shot._angle)
			seq+=1
			if g.hp<previous_hp or seq>60:break
			continue
		var tag=""
		if c.state==c.ALERT and c.age>.22:tag="rest"
		if c.state==c.HOVER and c.combat<1.4:tag="high"
		if c.state==c.CHARGE and c.age>.40:tag="charge"
		if c.state==c.RECOIL and c.age>.098:tag="cast"
		if c.state==c.THROW and c.age>.44:tag="aim"
		if c.state==c.DIVE and c.age>c.duration*.62:tag="dive"
		if c.state==c.PLUCK and c.age>.18:tag="pluck"
		if c.state==c.CARRY and c.age>.87:tag="steel"
		if g.hp<previous_hp:
			print("DAMAGE ",previous_hp," -> ",g.hp," ",c.combat)
			previous_hp=g.hp
		# Observe one actual hit, then let the scene run long enough for steel.
		if g.hp==3 or moon:g.guard=true
		for shot in get_nodes_in_group("crow_shots"):
			if shot.is_in_group("crow_quills"):continue
			if not shot.steel:
				if shot.age>.21:tag="feather"
				if shot.age>.32:tag="spin"
			if shot.steel and not shot.stuck and shot.age>.096:tag="needle"
			if shot.stuck and shot.age>.06 and g.hero.modulate.a>.9:tag="embedded"
		if tag!="" and not tag in captured:
			captured[tag]=true
			await RenderingServer.frame_post_draw
			var frame=root.get_texture().get_image()
			var size=frame.get_size()
			var w=mini(1570,size.x)
			var height=mini(1060,size.y)
			var left=clampi(int((size.x-w)*.5)+(210 if tag=="pluck" else 92),0,size.x-w)
			var top=maxi(0,(size.y-height)/2-(92 if tag in ["charge","aim"] else 0))
			frame.get_region(Rect2i(left,top,w,height)).save_png(folder+("moon_" if moon else "dawn_")+tag+".png")
			print("DAWN ",tag," ",c.combat," ",g.mobs[0].position)
			if tag=="embedded":break
	print("Survey ",captured)
	var success=seq>=30 and previous_hp>g.hp if roll else captured.size()==12
	unload_current_scene()
	for i in 8:await process_frame
	quit(0 if success else 1)
