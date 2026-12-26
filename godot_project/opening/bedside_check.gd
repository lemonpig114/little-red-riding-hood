extends SceneTree
func _initialize():go.call_deferred()
func go():
	change_scene_to_file("res://opening/dawn.tscn")
	await process_frame
	while not current_scene:await process_frame
	var s=current_scene
	s.travel.show()
	s.travel.choose(s.travel.STOPS.size()-1)
	while s.travel.loading:await process_frame
	for i in 10:await physics_frame
	s.auto_test=true
	var b=s.bedroom
	print("gate ",s.hero.position)
	for i in 400:s.step(1./60.,0.,false)
	if "flower" in OS.get_cmdline_user_args():
		s.fork.hill.gather=0
		s.fork.hill.touch(s,1.)
	b.interact()
	assert(b.active)
	for i in 30:s.step(1./60.,0.,false)
	assert(s.gate.wind.playing and s.gate.wind.volume_db < -25.)
	assert(b.players.room.volume_db < b.LEVELS.room)
	assert(s.morning_music.vesper.voices[3].volume_db > -8.)
	for i in 46:s.step(1./60.,0.,false)
	b.interact()
	for i in 45:s.step(1./60.,0.,false)
	assert(not b.active)
	assert(s.gate.wind.playing and s.morning_music.vesper.current==3)
	b.interact()
	for i in 122:s.step(1./60.,1.,false)
	b.interact()
	s.step(1./60.,0.,false)
	assert(s.captions.text=="针还穿着线。")
	for i in 245:s.step(1./60.,1.,false)
	assert(not s.gate.wind.playing and s.morning_music.presence()==0.)
	assert(b.transfer>1.68 and b.bag.position==b.REST)
	assert(b.candle.heat==0. and b.candle.position.x>b.x)
	assert(b.carry_flower==("flower" in OS.get_cmdline_user_args()))
	# Turn with the unlit candle, stop, double back and light it facing left.
	for direction in [-1,0,1,-1,1,-1]:
		for i in (12 if direction==0 else 5):
			s.step(1./60.,direction,false)
			assert(b.girl.skeleton_2d.visible and not b.girl.turn_front_sprite.visible)
			assert(b.girl.sprite_hand1_fist.visible)
			assert(b.candle.position.distance_to(b.girl.position+b.girl.hand_point())<.1)
			assert((b.candle.position.x-b.x)*b.girl._facing>20.)
			assert(b.candle.transform.x.x*b.girl._facing>0.)
	assert(b.girl._facing==-1 and b.x>=869.)
	print("walk ",b.x)
	b.interact()
	for m in [2.,7.,12.,18.,20.15,20.31,21.,23.,28.,37.3]:
		for j in 1700:
			s.step(1./60.,0.,false)
			if b.t>=m:break
		if m==2.:
			assert(b.candle.heat>.7 and b.girl._facing==1)
			assert(b.girl.skeleton_2d.visible and not b.girl.turn_front_sprite.visible)
		if m==20.31:
			assert(b.falling.loose and b.falling.petals==b.carry_flower and b.candle.heat>.7)
		if m==23.:
			assert(b.candle.heat==0. and b.light.get_shader_parameter("blackout")==1.)
			assert(b.players.collapse.stream.get_length()>2.5)
			b.interact()
			s.step(1./60.,0.,false)
			assert(b.knocks==0)
		print("t ",b.t," text ",s.captions.text)
	b.interact()
	for i in 42:s.step(1./60.,0.,false)
	assert(b.knocks==1 and b.reeling<0.)
	b.interact()
	for i in 46:s.step(1./60.,0.,false)
	assert(b.response.face.visible and b.response.tick==0 and b.sound_log.back()[1]=="knock")
	b.interact()
	for i in 100:s.step(1./60.,0.,false)
	assert(b.response.tick>4 and b.response.face.visible)
	for i in 337:s.step(1./60.,0.,false)
	print("return ",s.hero.position," ",s.returned," ",b.sound_log)
	assert(s.returned and not b.active and s.fork.hill.picked==0)
	assert(absf(s.hero.position.x-4580.)<8.)
	assert(s.morning_music.phase==s.morning_music.Phase.MEADOW and s.morning_music.started)
	var sounds=b.sound_log.map(func(row):return row[1])
	assert(sounds.slice(-11)==["gasp","collapse","fall","far_door","far_shot","knock","knock","latch","clock","turn_back","passage"])
	for key in b.players:
		if key in ["far_shot","knock"]:
			assert(b.players[key].stream.resource_path.ends_with("/"+key+".wav"))
		elif key not in ["four_questions","turn_back"]:
			assert(b.players[key].stream.resource_path.contains("/real_") or key=="room")
	assert("hunter0" not in sounds and "hunter1" not in sounds)
	assert(sounds.find("basket_set")<sounds.find("kindle"))
	var logs=b.sound_log
	assert(sounds.count("four_questions")==1 and sounds.count("turn_back")==1)
	assert(logs[sounds.find("kindle")][0]==logs[sounds.find("four_questions")][0])
	assert(logs[sounds.find("clock")][0]==logs[sounds.find("turn_back")][0])
	var pause=logs[sounds.find("latch")][0]-logs[sounds.rfind("knock")][0]
	assert(sounds.count("knock")==2 and absf(pause-b.response.LEAD)<.021)
	assert(pause>b.players.knock.stream.get_length()/b.players.knock.pitch_scale)
	var blackout=logs[sounds.find("far_door")][0]-logs[sounds.find("collapse")][0]
	assert(blackout>b.players.collapse.stream.get_length()+1.5)
	assert(logs[sounds.find("passage")][0]==logs[sounds.find("turn_back")][0])
	assert(absf(b.players.passage.stream.get_length()-b.response.END)<.001)
	assert(not b.players.turn_back.playing and not b.players.four_questions.playing)
	assert(b.outside.is_empty())
	unload_current_scene()
	for i in 3:await process_frame
	quit()

