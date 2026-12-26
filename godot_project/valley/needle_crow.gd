extends Node2D

signal touch_down(world_pos:Vector2, facing:int, heavy:bool)

const Shot=preload("crow_shot.gd")
const LooseFeathers=preload("crow_shed.gd")
const Brush=preload("crow_stroke.gd")
const Glint=preload("attack_glint.gd")
const HEIGHT=304.
const SCALE=HEIGHT*.45/1.02149*3.96/432.
const CRUISE_HEIGHT=385.
const WIND=.68
const STEEL_WIND=.76
const RECOVERY=.40
const MARK_TIME=.58
const COOLDOWN=15.
# Projected center of the rig's near Pupil mesh, in 384 x 432 source pixels.
# Texture coordinates follow Sprite2D mirroring and the feather wash.
const EYES={
	"fly":[Vector2(141.62,209.15),Vector2(141.17,210.22),Vector2(140.79,211.20),Vector2(140.53,211.90),
		Vector2(140.44,212.17),Vector2(140.53,211.96),Vector2(140.78,211.31),Vector2(141.16,210.36),
		Vector2(141.61,209.29),Vector2(142.03,208.33),Vector2(142.33,207.65),Vector2(142.45,207.39),
		Vector2(142.34,207.59),Vector2(142.04,208.22)],
	"cast":[Vector2(142.14,208.59),Vector2(143.17,206.66),Vector2(143.50,206.17),Vector2(142.44,208.08),
		Vector2(140.60,212.05),Vector2(139.26,215.35),Vector2(138.65,217.22)],
	"throw":[Vector2(142.27,207.50),Vector2(143.23,204.70),Vector2(143.17,204.92),Vector2(141.39,208.73),
		Vector2(139.58,214.41),Vector2(138.77,218.51)],
	"stoop":[Vector2(140.16,213.82),Vector2(138.52,222.28),Vector2(137.69,230.39),Vector2(137.42,235.53)]
}
const CLIPS={"rest":10,"rise":8,"fly":14,"cast":10,"stoop":10,"pluck":8,"carry":14,"throw":8,"fall":6}
const SWISH=preload("res://assets/audio/candidates/whoosh/02_swish2_fast.wav")
const RUSH=preload("res://assets/audio/candidates/whoosh/09_swish7_heavy.wav")
enum {REST,ALERT,RISE,HOVER,CHARGE,RECOIL,MARK,DIVE,COAST,CLIMB,SEEK,PLUCK,CARRY,THROW,STUN,FALL,RETURN}
var state=REST
var age=0.
var combat=0.
var unhurt=0.
var draw_dir=-1.
var release_dir=Vector2.ZERO
var release_at=Vector2.ZERO
var flap=0.
var draw_flap=0.
var feather_in=0.
var hunt_in=0.
var evade_in=0.
var airborne=0.
var evade_time=0.
var disengaged=0.
var has_hunted=false
var loaded=false
var lifting=false
var source
var vel=Vector2.ZERO
var start=Vector2.ZERO
var target=Vector2.ZERO
var aim=Vector2.ZERO
var duration=0.
var landed=false
var steel_recoil=false
var blade_side:=1
var cut_angle:=0.
var hard_fall:=false
var ground_age:=-1.
var floor_pitch:=0.
var image=Sprite2D.new()
var audio=AudioStreamPlayer.new()
var frames={}
var samples=preload("crow_subframes.gd").new()
var track=preload("res://scripts/animal_frames.gd").new()
var display_clip=""
var rng=RandomNumberGenerator.new()
var actor
var g

func _ready():
	actor=get_parent()
	g=actor.game
	rng.randomize()
	for clip in CLIPS:
		var seq:Array[Texture2D]=[]
		for i in CLIPS[clip]:
			seq.append(load("res://valley/crow/%s%02d.png"%[clip,i]))
		frames[clip]=seq
	image.scale=Vector2.ONE*SCALE
	image.position.y=-71.*SCALE
	image.material=ShaderMaterial.new()
	image.material.shader=preload("crow_wash.gdshader")
	image.material.set_shader_parameter("paper",preload("res://opening/midground/textures/paper_grain.png"))
	image.material.set_shader_parameter("canopy",g.portal.vista.grove.canopy)
	add_child(image)
	add_child(audio)
	audio.bus=&"SFX"
	show_frame("rest",0)

func sound(stream,db,pitch):
	audio.stream=stream
	audio.volume_db=db
	audio.pitch_scale=pitch
	audio.play()

func show_frame(clip,i):
	display_clip=clip
	var loop=clip in ["fly","carry","rest"]
	var period=float(CLIPS[clip]) if loop else 0.
	track.record(str(state)+clip,fposmod(i,period) if loop else clampf(i,0.,CLIPS[clip]-1.),period)
	sample_pose(track.current)

func _process(_dt):
	if track.tick==Engine.get_physics_frames() and Engine.max_fps>Engine.physics_ticks_per_second:
		sample_pose(track.at(track.fraction()))

func sample_pose(cursor:float):
	var clip=display_clip
	# A physics half-step can arrive an ulp below an integer, including 14 -> 0.
	cursor=fposmod(cursor+.000001,track.loop) if track.loop>0. else minf(cursor+.000001,CLIPS[clip]-1.)
	var index=floori(cursor)
	var sub=cursor-index
	var cel=samples.get_frame(clip,index,sub,frames[clip][index])
	image.texture=cel
	var offset=cel.margin.position-cel.region.position if cel is AtlasTexture else Vector2.ZERO
	image.material.set_shader_parameter("atlas_offset",offset)
	image.flip_h=actor.dir>0
	var power=eye_power()
	var light=Vector3.ZERO
	if power>0. and EYES.has(clip):
		var eyes=EYES[clip]
		var pupil=eyes[mini(index,eyes.size()-1)]
		if cel is AtlasTexture and (index+1<eyes.size() or clip=="fly"):
			pupil=pupil.lerp(eyes[(index+1)%eyes.size()],sub)
		light=Vector3(pupil.x,pupil.y,power)
	image.material.set_shader_parameter("eye_light",light)

func change(next):
	lifting=state==PLUCK and next==CARRY
	state=next
	if next!=HOVER and next!=CARRY:airborne=0.
	age=0.
	start=actor.position
	if next in [CHARGE,THROW,MARK]:
		face(g.hero.position.x)
		draw_dir=actor.dir
		draw_flap=flap
		aim=g.hero.position-Vector2(0,117)
	if next==MARK:
		aim=g.hero.position+Vector2(0,-85)
		sound(SWISH,-10.,.74)
	elif next==CHARGE:
		sound(SWISH,-9.,.67)
	elif next==THROW:
		if g.interact:g.interact._play_bank("hit_iron",-13.,.025,1.45)
	elif next==RISE:
		sound(SWISH,-10.,.85)

func alert():
	combat=0.
	unhurt=0.
	hunt_in=maxf(hunt_in,rng.randf_range(4.,8.))
	feather_in=2.1
	evade_in=0.
	airborne=0.
	evade_time=0.
	disengaged=0.
	has_hunted=false
	change(ALERT)

func face(x):
	if absf(x-actor.position.x)>12.:actor.dir=signf(x-actor.position.x)

func struck(facing,heavy,angle=0.):
	if state==REST:alert()
	unhurt=0.
	blade_side=facing
	cut_angle=deg_to_rad(angle)
	hard_fall=heavy
	ground_age=-1.
	var fatal=actor.hp<=0
	image.material.set_shader_parameter("eye_light",Vector3.ZERO)
	# Apply the highlight now, even if the encounter clock stops on this tick.
	image.material.set_shader_parameter("impact_side",float(actor.dir*facing))
	image.material.set_shader_parameter("flash",1.)
	vel=Vector2(facing*(470. if heavy else 313.),-120.)
	if fatal:
		# Only a kill alters flight. A low kill needs room for the wings to fold.
		var clearance=g.floor_at(actor.position.x)-actor.position.y
		vel.x*=1.28
		vel.y=-110.+sin(cut_angle)*188.-(58. if heavy else 0.)
		vel.y=minf(vel.y,lerpf(-299.,100.,smoothstep(0.,170.,clearance)))
	var origin=actor.get_hit_center()
	LooseFeathers.new().release(g,origin,facing,cut_angle,heavy,fatal,false)
	feather_in=maxf(feather_in,.78)
	evade_time=0.
	change(FALL if fatal else STUN)

func fall_step(dt):
	if ground_age>=0.:
		ground_age+=dt
		if ground_age>.70:actor.hide()
		return
	actor.position+=vel*dt
	vel.x*=exp(-3.6*dt)
	vel.y+=dt*1880.
	var floor_y=g.floor_at(actor.position.x)
	if actor.position.y<floor_y:return
	actor.position.y=floor_y
	vel=Vector2.ZERO
	ground_age=0.
	var x=actor.position.x
	floor_pitch=atan2(g.floor_at(x+65.)-g.floor_at(x-65.),130.)
	LooseFeathers.new().release(g,actor.position,blade_side,0.,hard_fall,true,true)
	touch_down.emit(actor.position,blade_side,hard_fall)

func find_source():
	var best=INF
	source=null
	for q in get_tree().get_nodes_in_group("crow_quills"):
		if q.is_queued_for_deletion() or not g.world.is_ancestor_of(q):continue
		var p:Vector2=q.grip()
		if absf(p.x-actor.home.x)>1350. or absf(p.x-g.hero.position.x)>1050.:continue
		var dist=actor.position.distance_to(p)
		if dist<best:
			best=dist
			source=q
	return is_instance_valid(source)

func fire(steel):
	steel_recoil=steel
	var from=actor.position+Vector2(actor.dir*(104. if steel else 118.),-48. if steel else 25.)
	var shot=Shot.new()
	g.world.add_child(shot)
	shot.launch(g,from,aim,steel)
	release_at=from
	release_dir=from.direction_to(aim)
	# The downstroke gives lift even if the target has jumped above the crow.
	vel=-release_dir*(395. if steel else 328.)
	vel.y=-maxf(0.,release_dir.y)*190.-(387. if steel else 331.)
	feather_in=rng.randf_range(2.,2.9667)
	loaded=false
	sound(SWISH,-5. if steel else -8.,1.42 if steel else 1.12)
	change(RECOIL)

func base_height():
	# After a quiet stretch the bird drifts back within reach of a jump cut.
	return lerpf(CRUISE_HEIGHT,322.,smoothstep(5.,10.,unhurt))

func cruise(dt,p):
	face(p.x)
	var h=g.hero
	# Observe motion in the world, never the jump button or its input buffer.
	if h.is_on_floor():airborne=0.
	elif h.velocity.y< -65. and g.floor_at(p.x)-p.y>22. and absf(p.x-actor.position.x)<610.:
		airborne+=dt
		if airborne>=.155 and evade_in<=0.:
			evade_time=.51
			evade_in=2.35
			airborne=0.
	else:airborne=0.
	# Bank away from a close approach while alert. Commitment to a windup
	# still gives the player a window to close the gap.
	var proximity=1.-smoothstep(275.,485.,absf(p.x-actor.position.x))
	var caution=proximity*(1.-smoothstep(5.,10.,unhurt))
	var distance=507.+62.*sin(combat*2.01)+28.*cos(combat*.91)+48.*caution
	var goal_x=clampf(p.x-actor.dir*distance,actor.home.x-1290.,actor.home.x+1290.)
	var lift=base_height()+88.*caution+29.*sin(combat*3.42)+11.*sin(flap*TAU/14.)
	if evade_time>0.:lift+=118.*sin(PI*evade_time/.51)
	var goal=Vector2(goal_x,g.floor_at(actor.position.x)-lift)
	var desired=(goal-actor.position)*4.2
	var speed=275.+65.*caution
	desired.x=clampf(desired.x,-speed,speed)
	desired.y=clampf(desired.y,-475.,405.)
	vel=vel.lerp(desired,1.-exp(-9.*dt))
	actor.position+=vel*dt

func launch_dive():
	# Commit to the last observed point. Never turn in flight.
	var delta=aim-actor.position
	actor.dir=signf(delta.x) if absf(delta.x)>1. else actor.dir
	duration=clampf(delta.length()/1390.,.25,.87)
	target=aim+Vector2(actor.dir*31.,50.)
	landed=false
	vel=(target-actor.position)/duration
	sound(RUSH,-5.,1.04)
	change(DIVE)
	hunt_in=COOLDOWN
	has_hunted=true

func dive_hit(p):
	if landed:return
	var beak=actor.position+Vector2(actor.dir*57.,-61.)
	if absf(beak.x-p.x)<83. and beak.y>p.y-248. and beak.y<p.y+8.:
		landed=true
		g.hurt(int(actor.dir),true)

func retreat(dt):
	var dx=actor.home.x-actor.position.x
	face(actor.home.x)
	actor.position.x=move_toward(actor.position.x,actor.home.x,dt*490.)
	var lift=HEIGHT*smoothstep(0.,340.,absf(dx))
	actor.position.y=move_toward(actor.position.y,g.floor_at(actor.position.x)-lift,dt*485.)
	if actor.position.distance_to(actor.home)<4.:
		actor.position=actor.home
		vel=Vector2.ZERO
		actor.dir=-1
		change(REST)

func step(dt):
	var p:Vector2=g.hero.position
	var screen=Rect2(g.camera.position-g.get_viewport_rect().size/g.camera.zoom*.5,g.get_viewport_rect().size/g.camera.zoom)
	var seen=screen.has_point(actor.position-Vector2(0,63)) and screen.has_point(p-Vector2(0,130))
	age+=dt
	flap=fposmod(flap+dt*30.,14.)
	# Briefly leaving the camera cannot reset the 15 s dive cooldown.
	hunt_in=maxf(0.,hunt_in-dt)
	if state!=REST and state!=FALL and state!=RETURN:
		combat+=dt
		if state!=STUN:unhurt+=dt
		feather_in-=dt
		evade_in-=dt
		evade_time-=dt
		disengaged=0. if seen and absf(p.x-actor.home.x)<1820. else disengaged+dt
		if disengaged>.8 or g.room!=actor.encounter:
			loaded=false
			change(RETURN)
	match state:
		REST:
			if seen and g.room==actor.encounter:
				face(p.x)
				alert()
		ALERT:
			if age>=.39:change(RISE)
		RISE:
			var t=smoothstep(.08,.66,age)
			actor.position.y=lerpf(start.y,actor.home.y-CRUISE_HEIGHT,t)-34.*sin(t*PI)
			if age>=.66:
				flap=0.
				change(HOVER)
		HOVER:
			cruise(dt,p)
			if seen and absf(p.x-actor.position.x)<1190.:
				if loaded:change(CARRY)
				elif hunt_in<=0.:change(MARK)
				elif has_hunted and find_source():
					duration=clampf(actor.position.distance_to(source.grip())/820.,.38,1.33)
					change(SEEK)
				elif feather_in<=WIND:change(CHARGE)
		CHARGE,THROW:
			var steel=state==THROW
			var wind=STEEL_WIND if steel else WIND
			var t=clampf(age/wind,0.,1.)
			if age<wind-(.24 if steel else .19):
				# Keep the pullback continuous even when the player crosses underneath.
				if absf(p.x-actor.position.x)>65.:face(p.x)
				aim=p-Vector2(0,117)
			actor.position=start+Vector2(-draw_dir*60.,-43.)*smoothstep(.0,.70,t)
			actor.position+=Vector2(actor.dir*49.,61.)*smoothstep(.73,1.,t)
			if age>=wind:
				if seen:fire(steel)
				else:change(HOVER)
		RECOIL:
			actor.position+=vel*dt
			vel*=exp(-4.65*dt)
			vel.y+=dt*520.
			if age>=RECOVERY:
				flap=1.
				change(HOVER)
		MARK:
			if age<MARK_TIME-.25:
				face(p.x)
				aim=p-Vector2(0,85)
			actor.position=start+Vector2(-draw_dir*96.,-79.)*smoothstep(0.,.50,age)
			if age>=MARK_TIME:launch_dive()
		DIVE:
			var t=minf(1.,age/duration)
			actor.position=start.lerp(target,t*(.62+.38*t))
			actor.position.y=minf(actor.position.y,g.floor_at(actor.position.x)-17.)
			dive_hit(p)
			if t>=1.:
				vel.x=actor.dir*clampf(absf(vel.x)*1.18,550.,1490.)
				vel.y=minf(vel.y*.18,190.)
				change(COAST)
		COAST:
			actor.position+=vel*dt
			actor.position.y=minf(actor.position.y,g.floor_at(actor.position.x)-17.)
			vel*=exp(-4.9*dt)
			if age<.17:dive_hit(p)
			if age>=.36:change(CLIMB)
		CLIMB:
			var t=smoothstep(0.,1.38,age)
			actor.position.x+=vel.x*dt
			vel.x*=exp(-3.6*dt)
			actor.position.y=lerpf(start.y,g.floor_at(actor.position.x)-base_height()-58.,t)
			if age>.38:face(p.x)
			if age>=1.38:change(HOVER)
		SEEK,PLUCK:
			if not is_instance_valid(source) or source.is_queued_for_deletion() or not source.is_in_group("crow_quills"):
				change(HOVER)
			else:
				var tip=source.grip()
				if state==SEEK:
					face(tip.x)
					target=tip-Vector2(actor.dir*91.,21.)
					actor.position=start.lerp(target,smoothstep(0.,duration,age))
					if age>=duration:change(PLUCK)
				else:
					# Match the beak at the bottom of the peck (pluck03/04).
					actor.position=start+Vector2(actor.dir*26.,22.)*smoothstep(0.,.18,age)
					if age>=.23 and not loaded:
						loaded=source.pluck()
						if loaded and g.interact:g.interact._play_bank("hit_iron",-10.,.035,1.25)
					if loaded:change(CARRY)
					elif age>.46:change(HOVER)
		CARRY:
			if lifting and age<.22:
				actor.position=start+Vector2(-actor.dir*18.,-48.)*smoothstep(0.,.22,age)
				vel=Vector2(0.,-280.)
			else:cruise(dt,p)
			if age>=1.12 and seen:change(THROW)
		STUN:
			actor.position+=vel*dt
			vel.x*=exp(-4.2*dt)
			vel.y+=dt*680.
			var floor_y=g.floor_at(actor.position.x)
			if actor.position.y>=floor_y:
				actor.position.y=floor_y
				vel=Vector2.ZERO
			if age>.32:change(HOVER)
		FALL:fall_step(dt)
		RETURN:retreat(dt)
	pose()

func pose():
	var cycle=flap
	image.rotation=0.
	match state:
		REST,ALERT:show_frame("rest",actor.clock*7.)
		RISE:show_frame("rise",age*13.)
		CHARGE:
			# Raise, hold at full extension, then snap through the final three frames.
			var t=age/WIND
			if t<.22:show_frame("fly",lerpf(draw_flap,7.,t/.22))
			elif t<.76:show_frame("cast",minf(2.,(t-.22)*8.4))
			else:show_frame("cast",minf(5.,3.+(t-.76)*12.5))
		RECOIL:
			if age>.31:show_frame("fly",0)
			elif steel_recoil:show_frame("throw",5+age*9.)
			else:show_frame("cast",6+age*12.)
		MARK:show_frame("stoop",minf(2.,age/MARK_TIME*3.))
		DIVE:show_frame("stoop",3+age/duration*3.)
		COAST:show_frame("stoop",6+age*10.)
		CLIMB:show_frame("rise",4+age*16.) if age<.23 else show_frame("fly",cycle)
		PLUCK:show_frame("pluck",age/.46*8.)
		CARRY:show_frame("pluck",4+age*18.) if lifting and age<.22 else show_frame("carry",cycle)
		THROW:
			var t=age/STEEL_WIND
			if t<.7:show_frame("throw",minf(1.,t*3.7))
			else:show_frame("throw",minf(4.,2.+(t-.7)*10.))
		STUN:
			# Hitched upstroke, then catch the air and rejoin the live wingbeat.
			var catch_up=smoothstep(.105,.32,age)
			var raised=5.+2.2*smoothstep(0.,.11,age)
			var exit_flap=7.2+wrapf(flap+(.32-age)*30.-7.2,-7.,7.)
			var cursor=lerpf(raised,exit_flap,catch_up)
			show_frame("fly",cursor)
			var bank=(.32 if cut_angle>=0. else -.42)*(1. if hard_fall else .86)
			image.rotation=actor.dir*(bank*smoothstep(0.,.062,age)-.13*smoothstep(.08,.18,age))*(1.-catch_up)
		FALL:
			# A broken upstroke folds tight. Keep the beak clear of the ground
			# as the shoulder rolls onto the slope and the outer wing settles.
			show_frame("fall",5.*smoothstep(.02,.29,age))
			var curl=smoothstep(.03,.38,age)
			var rest=smoothstep(0.,.18,ground_age)
			var weight=sin(PI*clampf(ground_age/.115,0.,1.))
			image.rotation=actor.dir*lerpf(.99*curl,.235,rest)+floor_pitch*rest
			image.scale.y=SCALE*(1.-.10*rest-.16*weight)
			image.position.y=-SCALE*lerpf(71.+14.*curl,50.,rest)+10.*weight
		_:show_frame("carry" if loaded else "fly",cycle)
	image.material.set_shader_parameter("day_loss",g.daylight_loss)
	image.material.set_shader_parameter("sun_key",g.portal.vista.grove.canvas_sun())
	image.material.set_shader_parameter("flash",smoothstep(.032,.132,actor.flash))
	var fade=smoothstep(.19,.70,ground_age) if state==FALL else 0.
	image.material.set_shader_parameter("fade",fade)
	image.modulate.a=1.-smoothstep(.59,1.,fade)
	queue_redraw()

func wind_progress():
	return clampf(age/(MARK_TIME if state==MARK else (STEEL_WIND if state==THROW else WIND)),0.,1.)

func eye_power():
	if state in [CHARGE,THROW,MARK]:
		return Glint.rise(wind_progress(),state!=CHARGE)
	if state==RECOIL or state==DIVE:
		return Glint.release(age)
	return 0.

func draw_pull(t):
	# Draw air in towards the shoulders. Release before the wing sweeps through it.
	var pressure=smoothstep(.04,.47,t)*(1.-smoothstep(.76,.99,t))
	if pressure<.02:return
	draw_set_transform(Vector2(0,-99),0.,Vector2(actor.dir,1.))
	for i in 9:
		var u=fposmod(t*1.66+i*.618,1.)
		var angle=-PI*.77+i*TAU/9.+.46*u
		var ray=Vector2.from_angle(angle)
		var span=79.+(1.-u)*120.
		var point=ray*span
		var alpha=sin(u*PI)*pressure
		var ink=Color(.98,.85,.65,alpha*.74)
		Brush.sweep(self,point,ray.rotated(-.25)*(span+44.),-3.,1.68,ink)
		draw_circle(point,1.2+i%3*.6,ink)
	for side in [-1.,1.]:
		var move=30.*smoothstep(.05,.8,t)
		var pos=Vector2(64.*side,-42.-move)
		Brush.sweep(self,pos,pos+Vector2(84.*side,114.),-38.*side,2.5,Color(.98,.84,.66,pressure*.47))
	draw_set_transform(Vector2.ZERO)

func _draw():
	if state in [CHARGE,THROW,MARK]:
		draw_pull(wind_progress())
	elif state==RECOIL:
		var t=clampf(age/RECOVERY,0.,1.)
		var pressure=1.-smoothstep(.13,.94,t)
		var origin=release_at-actor.position
		for i in 8:
			var seed=fposmod(.618*i,.999)
			var ray=release_dir.rotated((i-3.5)*.21+seed*.13)
			var pos=origin+ray*(8.+seed*18.+(118.+seed*156.)*t)
			Brush.sweep(self,pos,pos-ray*(13.+27.*seed+21.*t),4.*sin(i),1.2+seed,Color(1.,.86,.64,.57*pressure))
	elif state==DIVE:
		var back=-vel.normalized()
		for i in 3:
			var origin=Vector2(-actor.dir*38.,-86.+i*21.)
			Brush.sweep(self,origin,origin+back*(142.-i*25.),actor.dir*(4.-i*4.),2.1,Color(1.,.89,.71,.51))
