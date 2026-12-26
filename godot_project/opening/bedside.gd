extends CanvasLayer
# The bedchamber is a separate canvas so the camera can close in without moving the lane.
const SIZE=Vector2(1600,900)
const TABLE_X=517.
const REST=Vector2(584,510)
const HOLDER=Vector2(614,521)
const CUT=20.59
const KNOCK_PITCH=.74
const LEVELS={"four_questions":-2.5,"door":-7,"room":-22,"step":-11,"china":-10,"drape":-5,
	"breath":-16,"growl":-11,"gasp":-13,"claw":-13,"pocket":-14,"knock":2,
	"kindle":-7,"basket_set":-6,"fall":-14,"collapse":-6,"far_door":-11,"far_shot":-1}
const CUES=[[0.,"kindle"],[0.,"four_questions"],[3.84,"breath"],[5.64,"drape"],[8.52,"step"],
	[9.33,"pocket"],[10.31,"claw"],[13.8,"breath"],[15.76,"step"],
	[19.14,"growl"],[19.37,"drape"],[19.91,"gasp"],[20.40,"collapse"],[20.43,"fall"],
	[24.97,"far_door"],[28.27,"far_shot"]]
const LINES=[
	[1.56,4.05,"小红帽　“哎呀，外婆，您的耳朵怎么这么大呀？”"],
	[4.12,6.10,"“好把你的话听得更清楚呀。”"],
	[6.35,8.95,"小红帽　“外婆，您的眼睛怎么这么大呀？”"],
	[9.18,11.13,"“好把你看得更清楚呀。”"],
	[11.42,13.94,"小红帽　“外婆……您的手怎么这么大呀？”"],
	[14.10,15.90,"“好把你抓得更牢呀。”"],
	[16.13,18.97,"小红帽　“可是，外婆，您的嘴巴怎么大得这么吓人呀？”"],
	[19.04,20.35,"“好一口把你吃掉呀！”"],
	[31.76,33.97,"远处的声音　“里头有人吗？”"],
	[34.15,36.99,"“听得见，就敲两下。”"]]
var stage:Node2D
var bed
var light=ShaderMaterial.new()
var fade
var response
var girl
var bag
var carry=preload("carry.gd").new()
var players={}
var outside=[]
var s
var shadow
var mask
var casters=[]
var bloom
var active=false
var x=0.
var age=0.
var clock=0.
var t=-1.
var next=0
var knocks=0
var since=0.
var reeling=-1.
var walk=0.
var pressed=false
var transfer=-1.
var candle
var carry_flower=false
var leaving=false
var exit_age=0.
var wind_db := -25.
var exit_wind := 0.
var sound_log=[]
var last_look=-10.
var falling
var fright=ShaderMaterial.new()


func full(parent,color):
	var pane=ColorRect.new()
	parent.add_child(pane)
	pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pane.color=color
	pane.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return pane

func build():
	stage=Node2D.new()
	bed=preload("bed_actor.gd").new()
	response=preload("bed_watch.gd").new()
	shadow=Sprite2D.new()
	mask=SubViewport.new()
	layer=2
	s=get_parent()
	full(self,Color.BLACK)
	add_child(stage)
	stage.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var room=preload("bed_set.gd").new()
	stage.add_child(room)
	room.build()
	stage.add_child(bed)
	bed.build()
	stage.add_child(shadow)
	girl=preload("res://scenes/player.tscn").instantiate()
	girl.set_script(preload("res://silver_stitch/fable/actor.gd"))
	stage.add_child(girl)
	girl.collision_layer=0
	girl.collision_mask=0
	girl.scale=Vector2.ONE
	for item in girl._dagger_sprites:item.hide()
	bag=preload("picnic.gd").new()
	bag.scale=Vector2.ONE*.054
	bag.z_index=31
	stage.add_child(bag)
	stage.move_child(bag,girl.get_index())
	candle=preload("bed_candle.gd").new()
	candle.z_index=33
	stage.add_child(candle)
	falling=preload("bed_drop.gd").new()
	falling.z_index=54
	stage.add_child(falling)
	var face = girl.bone_head.get_node("头")
	fright.shader=preload("bed_fright.gdshader")
	if face.material is ShaderMaterial:
		for param in ["paint_layer","finish","moon_rim"]:
			fright.set_shader_parameter(param,face.material.get_shader_parameter(param))
	face.material=fright
	mask.size=Vector2i(368,404)
	mask.disable_3d=true
	mask.transparent_bg=true
	add_child(mask)
	for src in girl.find_children("*","Sprite2D",true,false)+[bag]:
		if not src.texture:continue
		var copy=Sprite2D.new()
		copy.centered=src.centered
		copy.offset=src.offset
		mask.add_child(copy)
		casters.append([src,copy])
	shadow.texture=mask.get_texture()
	shadow.centered=false
	shadow.offset=Vector2(-184,-378)
	shadow.material=ShaderMaterial.new()
	shadow.material.shader=preload("bed_shadow.gdshader")
	shadow.material.set_shader_parameter("softness",1.2)
	shadow.modulate.a=.70
	var grade=full(self,Color.WHITE)
	grade.z_index=100
	light.shader=preload("bed_grade.gdshader")
	grade.material=light
	light.set_shader_parameter("figure",mask.get_texture())
	add_child(response)
	response.z_index=101
	fade=full(self,Color.BLACK)
	fade.z_index=102
	response.add_tracks(self,players)
	for key in LEVELS:
		var p=AudioStreamPlayer.new()
		var file=key if key in ["four_questions","far_shot","knock"] else "real_"+("door" if key=="far_door" else key)
		p.stream=load("res://opening/bed_audio/"+file+".wav")
		if key=="room":
			p.stream=p.stream.duplicate()
			p.stream.loop_begin=0
			p.stream.loop_end=roundi(p.stream.get_length()*p.stream.mix_rate)
			p.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		if key=="knock":p.max_polyphony=2
		var bus_name:=&"Music" if key=="four_questions" else (&"Ambience" if key=="room" else &"SFX")
		p.bus=bus_name if AudioServer.get_bus_index(bus_name)>=0 else &"Master"
		p.volume_db=LEVELS[key]
		add_child(p)
		players[key]=p
	hide()

func play(key,pitch=1.):
	var p=players[key]
	p.pitch_scale=pitch
	p.play()
	sound_log.append([clock,key])

func enter():
	if not girl:build()
	active=true
	last_look=-10.
	age=-.46
	clock=0.
	t=-1.
	next=0
	knocks=0
	since=0.
	reeling=-1.
	walk=0.
	pressed=false
	transfer=-1.
	carry_flower=false
	leaving=false
	x=233.
	sound_log.clear()
	face_girl(1)
	carry.started=false
	falling.reset()
	wind_db = s.gate.wind.volume_db
	players.room.volume_db = -80.
	# The room covers the entire screen. Suspend only the outdoor offscreen passes.
	for view in s.find_children("*","SubViewport",true,false):
		if not is_ancestor_of(view) and view.render_target_update_mode==SubViewport.UPDATE_ALWAYS:
			outside.append(view)
			view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	bag.z_index=31
	bag.rotation=0.
	candle.position=HOLDER
	mask.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	s.foot.stop()
	s.birds.stream_paused=true
	s.hint.text=""
	s.captions.modulate.a=0.
	for i in s.fork.hill.heads.size():
		if s.fork.hill.taken[i]:
			bloom=s.fork.hill.heads[i].duplicate()
			bag.add_child(bloom)
			break
	play("door")
	play("room")
	fade.color.a=1.
	show()

func close():
	if not active:return
	active=false
	for view in outside:
		if is_instance_valid(view):view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	outside.clear()
	bed.rest()
	mask.render_target_update_mode=SubViewport.UPDATE_DISABLED
	hide()
	for p in players.values():p.stop()
	players.room.volume_db=LEVELS.room
	if bloom:
		bloom.queue_free()
		bloom=null
	s.birds.stream_paused=false
	s.captions.modulate.a=0.
	s.hint.text=""
	s.hero.velocity=Vector2.ZERO
	s.gate.narration=5.
	s.gate.visit=8.
	s.gate.wind.volume_db = wind_db
	if leaving:
		s.morning_music.back_outside()
	else:
		s.gate.wind.stop()

func interact():
	if not active:
		if s.hero.position.x<s.END-44. or not s.hero.is_on_floor():return false
		enter()
	elif not leaving and reeling<0.:pressed=true
	return true

func line_at(a,b,text):
	if t<a or t>=b:return
	s.captions.text=text
	s.captions.modulate.a=smoothstep(a,a+.12,t)*(1.-smoothstep(b-.12,b,t))

func tick(dt,axis):
	clock+=dt
	age+=dt
	since+=dt
	s.captions.modulate.a=0.
	s.hint.text=""
	if leaving:
		exit_age+=dt
		var blend := smoothstep(0., .41, exit_age)
		s.gate.wind.volume_db = wind_db + linear_to_db(maxf(.0001,lerpf(exit_wind,1.,blend)))
		players.room.volume_db = LEVELS.room + linear_to_db(maxf(.0001,1.-blend))
		fade.color.a=smoothstep(0.,.41,exit_age)
		if exit_age>.42:close()
		return
	# Cross the two spaces under the 1.75-second door recording.
	if clock <= 1.85:
		players.room.volume_db = LEVELS.room + linear_to_db(maxf(.0001, smoothstep(0.,1.12,clock)))
		s.gate.wind.volume_db = wind_db + linear_to_db(maxf(.0001,1.-smoothstep(.08,1.75,clock)))
		if clock >= 1.75: s.gate.wind.stop()
	fade.color.a=1.-smoothstep(-.44,.39,age)
	var old=x
	if t<0.:
		if age>.12 and (transfer<0. or transfer>=1.68):
			x=clampf(x+axis*193.*dt,163.,966.)
		if transfer<0. and x>=TABLE_X:
			x=TABLE_X
			face_girl(1)
			transfer=0.
		if transfer>=0.:
			if transfer<1.1:x=TABLE_X+34.*smoothstep(.60,1.05,transfer)
			transfer+=dt
			if transfer>=.56 and transfer-dt<.56:play("basket_set")
			if transfer>=1.02 and transfer-dt<1.02:play("china")
		if x<295. and age>.55:
			s.hint.text="E  回到院子      D  往里走"
			if pressed:
				leaving=true
				exit_age=0.
				exit_wind = db_to_linear(s.gate.wind.volume_db - wind_db) if s.gate.wind.playing else 0.
				if not s.gate.wind.playing:
					s.gate.wind.volume_db = -80.
					s.gate.wind.play()
				play("door",.87)
		elif x>=869.:
			s.hint.text="E  点燃蜡烛"
			if pressed:
				t=0.
				face_girl(1)
				# Wolf disguised as grandmother in bed (explicitly NOT the real grandmother!)
				var sm:=SaveStore.get_inst()
				if sm.is_formal_session() and sm.active_data.has("progress"):
					sm.active_data["progress"]["events"]["met_wolf_disguised_as_grandmother"]=true
		elif x>458. and x<666.:
			s.hint.text="E  看看针线"
			if pressed:
				play("pocket")
				last_look=clock
		if clock-last_look<2.6:
			s.captions.text="针还穿着线。"
			s.captions.modulate.a=1.-smoothstep(2.23,2.6,clock-last_look)
	else:
		t+=dt
		while next<CUES.size() and t>=CUES[next][0]:
			play(CUES[next][1],.81 if CUES[next][1]=="far_door" else 1.)
			next+=1
		for line in LINES:line_at(line[0],line[1],line[2])
		players.room.volume_db=lerpf(LEVELS.room,-80.,smoothstep(20.41,CUT,t))
		# Let the last spoken answer hang in the room before the leap.
		# Stop at the recorded rest so the old late accent cannot fire in the dark.
		if t>=19.05 and t-dt<19.05:
			players.four_questions.stop()
		if t>=CUT and t-dt<CUT:
			players.room.stop()
		x=lerpf(x,960.,1.-exp(-dt*8.)) if t<1. else 960.-35.*smoothstep(8.48,9.12,t)-43.*smoothstep(15.62,16.28,t)
		if t>=36.15 and reeling<0.:
			if t>36.99:s.hint.text="E  敲一下     %d / 2"%knocks
			if pressed and since>.28:
				knocks+=1
				since=0.
				play("knock",KNOCK_PITCH)
				if knocks==2:
					reeling=0.
					s.captions.modulate.a=0.
					s.hint.text=""
		if reeling>=0.:
			s.captions.modulate.a=0.
			reeling=response.advance(reeling,dt,play)
			if reeling>=response.DURATION:
				close()
				s.first_return()
				return
	pressed=false
	if t>=CUT:
		bed.rest()
		mask.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if t<CUT:
		pose(dt,(x-old)/dt)
		bed.move(clock,t,candle.transform*candle.WICK)
		candle.heat=bed.heat
		candle.clock=clock
		candle.flick=smoothstep(.204,.443,t) if t<.443 else 0.
		candle.queue_redraw()
	compose()

# This manually animated actor never runs the player's front-frame timer.
# Mirror the live rig directly so held props always have animated hands.
func face_girl(direction:int):
	girl._facing=direction
	girl.rig_root.scale=girl._rig_base_scale*Vector2(direction,1.)

func pose(dt,speed):
	if t<0. and absf(speed)>1.:
		face_girl(1 if speed>0. else -1)
		walk+=absf(speed)*dt
		if walk>109.:
			walk-=109.
			play("step",.91+.12*sin(clock*11.))
	girl.restore()
	var clip="run" if absf(speed)>22. and (transfer<0. or transfer>=1.68) else "idle"
	if girl.anim_player.current_animation!=clip:girl.anim_player.play(clip,.16)
	girl.anim_player.advance(dt*(.61 if clip=="run" else 1.))
	girl.remember()
	var shock=smoothstep(19.40,19.88,t)
	if t>=19.18:girl._apply_blink_frame(0)
	else:girl._update_blink(dt)
	fright.set_shader_parameter("shock",shock)
	girl.position=Vector2(x,765)
	girl.velocity=Vector2(speed,0.)
	girl.modulate=Color("ddd7ec").lerp(Color("ffcf98"),smoothstep(.22,.57,t))
	var facing_light=smoothstep(-.03,.43,t)
	var cast_x=lerpf(clampf((489.-x)*.002,-.75,.75),.87,facing_light)
	shadow.transform=Transform2D(Vector2(1.,0.),Vector2(cast_x,-.147),girl.position)
	var lower=smoothstep(.03,.59,transfer)
	var take=smoothstep(.66,1.10,transfer)
	var lift=smoothstep(1.1,1.66,transfer)
	var startle=smoothstep(19.88,20.12,t)
	var recoil=.095*shock+.19*startle+.105*smoothstep(20.23,20.48,t)
	girl.bone_torso.rotation-=recoil
	girl.bone_head.rotation-=.072*shock-.19*startle
	girl.bone_cloak_back.rotation+=.24*sin(startle*PI)
	var kindle=smoothstep(.0,.30,t)*(1.-smoothstep(.51,.96,t))
	var pocket=smoothstep(8.43,9.38,t)*(1.-smoothstep(10.35,11.36,t))
	girl.bone_head.rotation+=.15*sin(lower*PI)+.16*sin(PI*smoothstep(6.3,9.4,t))-.16*smoothstep(15.,17.,t)
	if transfer<.66:
		carry.caution=.71
		carry.pose(girl,bag,dt,clock+6.)
		bag.move_contents(girl,dt,carry.phase)
		bag.position=bag.position.lerp(REST,lower)+Vector2(15.,3.)*sin(PI*lower)
		if lower>.47:bag.z_index=0
		bag.rotation*=1.-lower
		girl.reach(bag.position-Vector2(0,23)-girl.position,lower,true,1.,true)
		girl.reach(bag.position-Vector2(6,22)-girl.position,lower,false,1.,true)
		candle.transform=Transform2D(0.,HOLDER)
	else:
		bag.position=REST
		bag.z_index=0
		bag.modulate=Color.WHITE
		var rest=Vector2(54.*girl._facing,-204.+sin(clock*2.4)*3.-kindle*9.-13.*smoothstep(.49,1.48,t))
		rest+=Vector2(-32.*startle,-23.*shock+45.*startle)
		var aim=(HOLDER-girl.position).lerp(rest,lift)
		if girl._facing<0:
			carry.solve(girl,true,aim,1.,0.)
		else:
			girl.reach(aim,1.,true,1.,transfer>=1.)
		girl.reach(Vector2(66,-247).lerp(Vector2(-4,-112),pocket).lerp(Vector2(46,-265),startle),maxf(startle,maxf(kindle,pocket)),false)
		candle.position=HOLDER.lerp(girl.position+girl.hand_point(),take)
		candle.transform=Transform2D(startle*.16,Vector2(girl._facing,1.),0.,candle.position)
		if bloom and transfer>1.03 and not carry_flower:
			bloom.reparent(stage)
			bloom.z_index=29
			carry_flower=true
		if carry_flower and not falling.loose:
			bloom.position=(REST-Vector2(15,19)).lerp(girl.position+girl.hand_point(false),lift)
		falling.fall(t,candle,bloom)
	for pair in casters:
		var src=pair[0]
		var copy=pair[1]
		copy.visible=src.is_visible_in_tree() and src.modulate.a>.18
		if copy.visible:
			copy.texture=src.texture
			var local=stage.global_transform.affine_inverse()*src.global_transform
			local.origin+=Vector2(184,378)-girl.position
			copy.transform=local


func compose():
	var size=get_viewport().get_visible_rect().size
	var k=minf(size.x/SIZE.x,size.y/SIZE.y)
	var close=smoothstep(.02,2.,t)
	var fear=smoothstep(5.,19.94,t)
	var zoom=1.+.42*close+.36*fear
	var leap=smoothstep(20.36,20.56,t)
	var center=Vector2(800,450).lerp(Vector2(1036,492),close)
	# Brief changes of focus follow her glance down to the hand and back to the eyes.
	var focus=smoothstep(4.98,6.46,t)*(1.-smoothstep(8.5,9.98,t))
	zoom+=.25*focus
	center+=Vector2(58.,-22.)*focus
	var palm=smoothstep(10.1,11.47,t)*(1.-smoothstep(13.5,15.7,t))
	center+=Vector2(-25.,34.)*palm
	zoom+=.17*palm
	# Hold both profiles in frame, follow the falling light, then punch in.
	var stare=smoothstep(18.84,19.92,t)
	var drop=smoothstep(20.11,20.44,t)
	zoom+=.54*stare+.20*drop+.42*leap
	center=center.lerp(Vector2(971,472),stare)
	center=center.lerp(Vector2(952,594),drop)
	center=center.lerp(Vector2(891,517),leap)
	center+=Vector2(4.,-6.)*sin(PI*leap)
	center=center.clamp(SIZE*.5/zoom,SIZE-SIZE*.5/zoom)
	stage.scale=Vector2.ONE*k*zoom
	stage.position=size*.5-center*stage.scale
	light.set_shader_parameter("ratio",size/size.y)
	light.set_shader_parameter("top_left",stage.position/size)
	light.set_shader_parameter("extent",SIZE*stage.scale/size)
	light.set_shader_parameter("boots",girl.position)
	light.set_shader_parameter("tilt",candle.rotation)
	light.set_shader_parameter("wick",candle.to_global(candle.WICK)/size)
	light.set_shader_parameter("clock",clock)
	light.set_shader_parameter("flame",bed.heat)
	light.set_shader_parameter("fear",fear)
	light.set_shader_parameter("sweep",smoothstep(20.33,20.59,t))
	light.set_shader_parameter("blackout",smoothstep(CUT-.075,CUT,t))
	response.update_beat(knocks,since,reeling)
