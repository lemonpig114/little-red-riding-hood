extends Node2D
const Impact=preload("res://scripts/impact.gd")
const Glint=preload("attack_glint.gd")
# Source texture pupil centers for the crouch and first two launch frames.
const COIL_EYES=[Vector2(126.,151.),Vector2(123.5,165.2),Vector2(122.,177.5),Vector2(122.3,179.5)]
# Midpoints of the existing two red stitches in hop03..14 and dive00..09.
# Only used for bounced light. The thread itself comes from the source pixels.
const HOP_SEAM=[Vector2(181,180),Vector2(182,188),Vector2(183,195),Vector2(182,196),
	Vector2(181,185),Vector2(181,173),Vector2(181,171),Vector2(181,170),
	Vector2(182,173),Vector2(180,177),Vector2(179,181),Vector2(181,190)]
const DIVE_SEAM=[Vector2(183,140),Vector2(188,129),Vector2(195,122),Vector2(202,116),
	Vector2(209,112),Vector2(210,111),Vector2(208,112),Vector2(196,120),Vector2(185,135),Vector2(182,157)]

enum {WAIT, COIL, POUNCE, BACK, WINDUP, KICK, RECOVER, STUN, BOUND, LAUNCHED, BRACE, FALL}
const DURATIONS=[0.,.32,.30,.23,.56,.81,.45,.36,.28,.4,.46,.79]
const GRAVITY=2350.
var clips={}
var side="front"
var cut="down"
var lift=0.
var collapse=false
var landed_fatal=false
var shoulder_down=false
var blow_dir=1
var hard_fall=false
const Tufts=preload("stitch_break.gd")
const SHOULDER_TIME=.085+4./28.
const SIGHT=1100.
const SWIPE=preload("res://assets/audio/candidates/whoosh/02_swish2_fast.wav")
const HEAVY=preload("res://assets/audio/candidates/whoosh/09_swish7_heavy.wav")
const SCRAPE=preload("stitch/scrape.wav")
const STOMP=preload("stitch/stomp.wav")
# Body-local distances scale about the feet. Travel, timing and player size stay in world units.
const BODY_SCALE=1.35
const SCALE=62./89.6*BODY_SCALE
var image=Sprite2D.new()
const SURFACE=preload("stitch_surface.png")
const TILES=preload("stitch_tiles.gd")
const Travel=preload("rabbit_travel.gd")
const Frames=preload("res://scripts/animal_frames.gd")
var track=Frames.new()
var sequence=[]
var bound=[]

func sync_surface():
	var key=image.texture.resource_path.get_file().get_basename()
	var tile:int=TILES.INDEX[key]
	image.material.set_shader_parameter("tile",Vector2(tile%13,floori(tile/13.)))
var warning=AudioStreamPlayer.new()
var attack_sound=AudioStreamPlayer.new()
var wake=Node2D.new()
var dust_age=1.
var dust_origin=Vector2.ZERO
var dust_dir=1
var idle:Array[Texture2D]=[]
var dive:Array[Texture2D]=[]
const HEIGHT=398.
const APEX=.58
const MIN_ANGLE=30.
const MAX_ANGLE=65.
const EXTRA_INTERVAL=.20
const RESET=.12
var locked=false
var patrol_dir=-1
var patrol_steps=0
var pursuing=false
var hop:Array[Texture2D]=[]
var back:Array[Texture2D]=[]
var kick:Array[Texture2D]=[]
var state=WAIT
var elapsed=0.
var duration=.56
var start=0.
var end=0.
var altitude=0.
var hit=false
var recoil=0.
var slope=0.
var retreat_cd=0.
var counter=false
var turning=false

func _ready():
	for face in ["front","rear"]:
		load_clip("fly_"+face,10)
		load_clip("brace_"+face,11)
		for arc in ["up","down"]:load_clip("hit_"+face+"_"+arc,9)
	load_clip("fall",14)
	for i in 20:idle.append(load("res://valley/stitch/idle%02d.png"%i))
	for i in 10:dive.append(load("res://valley/stitch/dive%02d.png"%i))
	for i in 19:hop.append(load("res://valley/stitch/hop%02d.png"%i))
	for i in [15,7,8,9,11,12,13,14,15,17]:bound.append(hop[i])
	for i in 8:back.append(load("res://valley/stitch/back%02d.png"%i))
	for i in 16:kick.append(load("res://valley/stitch/kick%02d.png"%i))
	image.texture=hop[0]
	image.scale=Vector2.ONE*SCALE
	image.position.y=-89.*SCALE
	var watercolour=ShaderMaterial.new()
	watercolour.shader=preload("stitch_wash.gdshader")
	watercolour.set_shader_parameter("paper",preload("res://opening/midground/textures/paper_grain.png"))
	image.material=watercolour
	watercolour.set_shader_parameter("surface_map",SURFACE)
	image.texture_changed.connect(sync_surface)
	sync_surface()
	add_child(wake)
	wake.draw.connect(draw_wake)
	add_child(image)
	# The bridge lives in a SubViewport without a spatial audio listener.
	for player in [warning,attack_sound]:
		player.bus=&"SFX"
		add_child(player)

func load_clip(key,count):
	var frames:Array[Texture2D]=[]
	for i in count:frames.append(load("res://valley/stitch/%s%02d.png"%[key,i]))
	clips[key]=frames

func rush(stream,pitch):
	attack_sound.stream=stream
	attack_sound.pitch_scale=pitch
	attack_sound.volume_db=-4.
	attack_sound.play()

func change(next,period=-1.):
	state=next
	image.material.set_shader_parameter("seam",Vector3.ZERO)
	image.material.set_shader_parameter("rush_px",Vector2.ZERO)
	elapsed=0.
	duration=period if period>=0. else DURATIONS[state]
	if state==COIL or state==WINDUP:
		warning.stream=SCRAPE if state==COIL else STOMP
		warning.play()
		hit=false
	elif state==POUNCE:
		dust_age=0.
		dust_origin=global_position
		dust_dir=get_parent().dir
		rush(SWIPE,.78)

func armor() -> Impact.Armor:
	match state:
		BACK,WINDUP:return Impact.Armor.LIGHT
		POUNCE,KICK:return Impact.Armor.HEAVY
	return Impact.Armor.NONE

func struck(actor,facing,angle,force:Impact.Force):
	blow_dir=facing
	hard_fall=force>=Impact.Force.HEAVY
	shoulder_down=false
	collapse=actor.hp<=0
	# This pulse is separate from the attack tell. An armoured lunge still
	# shows that it took damage, without losing its eye light or toe trail.
	image.material.set_shader_parameter("fatal",collapse)
	image.material.set_shader_parameter("impact_edge",float(facing)*(-1. if image.flip_h else 1.))
	if not collapse and not Impact.breaks(force,armor()):return
	landed_fatal=false
	warning.stop()
	image.material.set_shader_parameter("eye_light",Vector3.ZERO)
	# Keep the visible facing at contact, including the airborne turn.
	if (state==KICK and locked) or (state==RECOVER and turning and elapsed<duration*.29):
		actor.dir*=-1
	side="front" if facing!=actor.dir else "rear"
	cut="up" if angle<0. else "down"
	var vertical=-sin(deg_to_rad(angle))
	var heavy=force>=Impact.Force.HEAVY
	var extreme=force==Impact.Force.EXTREME
	recoil=facing*(620. if extreme else (355. if heavy else 188.))*(1.-.55*absf(vertical))
	if collapse:
		recoil=facing*(660. if heavy else 545.)
	counter=true
	hit=true
	if heavy or altitude>.01:
		lift=(685. if extreme else (450. if heavy else 85.))+vertical*185.
		if collapse and heavy:lift+=100.
		# Solve the flight time from the current height, including interrupted jumps.
		var air=(lift+sqrt(lift*lift+2.*GRAVITY*altitude))/GRAVITY
		change(LAUNCHED,air)
	else:
		change(FALL if collapse else STUN)

func reaction(actor,dt,left,right):
	actor.position.x=clampf(actor.position.x+recoil*dt,left,right)
	if state==LAUNCHED:
		altitude=maxf(0.,altitude+lift*dt-.5*GRAVITY*dt*dt)
		lift-=GRAVITY*dt
		if elapsed>=duration:
			altitude=0.
			recoil*=.45
			landed_fatal=collapse
			change(FALL if collapse else BRACE)
	else:
		if collapse and not landed_fatal:
			var t=clampf(elapsed/SHOULDER_TIME,0.,1.)
			# A last uppercut carries the body higher. A descending blade
			# throws it almost parallel to the boards, then the shoulder hits.
			altitude=(42. if cut=="up" else 14.)*4.*t*(1.-t)
		var friction=980.
		if collapse:friction=2800. if shoulder_down else 780.
		recoil=move_toward(recoil,0.,dt*friction)
		if elapsed>=duration:
			if collapse:actor.hide()
			else:change(WAIT,RESET)

func decide(actor,dx,left,right):
	var hero=actor.game.hero
	var distance=absf(dx)
	# Integral of the player's speed curve over one dash.
	var reach=1.8*hero.dash_speed*hero.dash_duration*(1.14-.42/2.6)
	start=actor.position.x
	if distance>reach+48.:
		pursuing=true
		end=clampf(start+actor.dir*minf(196.,distance-396.),left,right)
		if absf(end-start)>8.:change(BOUND,.26)
		return
	if counter and retreat_cd<=0. and distance<365.:
		var away=clampf(start-actor.dir*157.,left,right)
		if absf(away-start)>90.:
			end=away
			counter=false
			retreat_cd=3.6
			change(BACK)
			return
	end=clampf(start+actor.dir*reach,left,right)
	change(COIL)

func patrol(actor,left,right):
	start=actor.position.x
	if absf(start-actor.home.x)>245.:patrol_dir=signf(actor.home.x-start)
	if start+patrol_dir*115.>right or start+patrol_dir*115.<left:patrol_dir*=-1
	actor.dir=patrol_dir
	pursuing=false
	patrol_steps+=1
	end=clampf(start+patrol_dir*109.,left,right)
	change(BOUND,.34)

# Extend the whole repeat interval, keeping the tells and active frames intact.
func recovery_time(leap):
	var rest=.63 if leap else .38
	var action=DURATIONS[BACK]+DURATIONS[WINDUP]+DURATIONS[KICK] if leap else DURATIONS[COIL]+DURATIONS[POUNCE]
	return rest+EXTRA_INTERVAL*(action+rest+RESET)

func lock_dive(actor,p):
	locked=true
	var dx=p.x-start
	if absf(dx)>1.:actor.dir=signf(dx)
	# Aim the hind feet at the torso. Limit depression below the horizontal.
	var apex_y=actor.position.y+altitude-HEIGHT
	var fall=maxf(1.,p.y-apex_y-155.)
	var angle=clampf(atan2(fall,maxf(1.,absf(dx)-83.)),deg_to_rad(MIN_ANGLE),deg_to_rad(MAX_ANGLE))
	end=start+actor.dir*HEIGHT/tan(angle)

func step(actor,dt):
	var previous=actor.position
	dust_age+=dt
	var g=actor.game
	var left=g.Portal.EDGE+144. if g.portal else 96.
	var right=g.Portal.BRIDGE_END-96. if g.portal else g.width-96.
	if g.portal and actor.encounter==3:
		left=g.portal.roots.deck.x
		right=g.portal.roots.deck.y
	var p=g.hero.position
	var dx=p.x-actor.position.x
	var near=absf(dx)<=SIGHT and absf(p.y-(actor.position.y+altitude))<385. and (not g.portal or (p.x>=left-144. and p.x<=right+156.))
	elapsed+=dt
	retreat_cd=maxf(0.,retreat_cd-dt)
	var t=clampf(elapsed/maxf(duration,.001),0.,1.)
	if state in [STUN,LAUNCHED,BRACE,FALL]:
		reaction(actor,dt,left,right)
	else:
		match state:
			WAIT:
				if near:
					if absf(dx)>8.:actor.dir=signf(dx)
					if elapsed>=minf(duration,.14) and absf(dx)>110.:decide(actor,dx,left,right)
					elif t>=1.:decide(actor,dx,left,right)
				elif t>=1.:patrol(actor,left,right)
			BOUND:
				actor.position.x=lerpf(start,end,smoothstep(.08,.94,t))
				altitude=(33. if pursuing else 20.)*sin(PI*t)
				if t>=1.:
					altitude=0.
					change(WAIT,.04 if near else (.15 if patrol_steps%2 else 1.36))
			COIL,WINDUP:
				if t>=1.:
					locked=false
					change(POUNCE if state==COIL else KICK)
			POUNCE,BACK,KICK:
				if state==KICK:
					if t<APEX:
						altitude=HEIGHT*(1.-pow(1.-t/APEX,2.))
					else:
						if not locked:lock_dive(actor,p)
						var drop=pow((t-APEX)/(1.-APEX),1.32)
						altitude=HEIGHT*(1.-drop)
						actor.position.x=clampf(lerpf(start,end,drop),left,right)
					if elapsed-dt<duration*.66 and t>=.66:rush(HEAVY,.92)
				else:
					altitude=4.*t*(1.-t)*(57. if state==BACK else 42.)
					actor.position.x=lerpf(start,end,t)
				if t>=1.:
					if state==BACK:
						dx=p.x-end
						if near and absf(dx)<=590. and dx*actor.dir>55.:
							start=end
							change(WINDUP)
						else:change(WAIT,.32)
					else:
						turning=state==KICK
						counter=not turning
						change(RECOVER,recovery_time(turning))
			RECOVER:
				if t>=1.:change(WAIT,RESET)
	var x=actor.position.x
	actor.position.y=(actor.home.y if g.portal else g.floor_at(x))-altitude
	slope=0. if g.portal else atan2(g.floor_at(x+46)-g.floor_at(x-46),92.)
	rotation=slope*(1.-clampf(altitude/42.,0.,1.))
	image.flip_h=actor.dir>0
	t=clampf(elapsed/maxf(duration,.001),0.,1.)
	pose(t,actor.clock)
	if state==POUNCE or (state==KICK and locked):
		# Transform actual travel into the source frame, including the flip at
		# the top of the kick. Short exposure follows motion, never leads it.
		var motion=(actor.position-previous).rotated(-rotation)/SCALE
		if image.flip_h:motion.x=-motion.x
		var exposure=(motion*(.026/maxf(dt,.0001))).limit_length(48.)
		image.material.set_shader_parameter("rush_px",exposure)
	if state==FALL and not shoulder_down and (landed_fatal or elapsed>=SHOULDER_TIME):
		shoulder_down=true
		var at=actor.position+Vector2(actor.dir*42.,0.)
		Tufts.new().release(g,at,blow_dir,hard_fall)
		if g.portal:
			var paint=g.world.get_node(actor.blood_name)
			paint.touch_down(paint.to_local(at),blow_dir,hard_fall)
	var edge=1.-smoothstep(.022,.118,.15-actor.flash)
	image.material.set_shader_parameter("impact_edge",edge*blow_dir*(-1 if image.flip_h else 1))
	image.material.set_shader_parameter("disperse",smoothstep(.42,1.,t) if state==FALL else 0.)
	image.modulate=Color.WHITE
	image.modulate.a=1.-smoothstep(.70,1.,t) if state==FALL else 1.
	if actor.hp>0:
		if not hit and ((state==POUNCE and t>.03) or (state==KICK and t>=.74 and t<.96)):
			var offset=Vector2(actor.dir*83.,49.) if state==KICK else Vector2(actor.dir*56.,-59.)
			var contact=actor.position+offset*BODY_SCALE
			if absf(p.x-contact.x)<68. and contact.y>p.y-218. and contact.y<p.y+5.:
				hit=true
				g.hurt(int(actor.dir),state==KICK)
	wake.scale.x=actor.dir
	wake.visible=actor.hp>0 and dust_age<.32
	if wake.visible:wake.queue_redraw()
	queue_redraw()

func sample_pose(cursor:float):
	var i=floori(cursor)
	var j=(i+1)%sequence.size() if track.loop>0. else mini(i+1,sequence.size()-1)
	image.texture=sequence[i]
	Frames.bind_pair(image.material,Travel,sequence[i],sequence[j],cursor-i)
	if j!=i:
		var tile:int=TILES.INDEX[sequence[j].resource_path.get_file().get_basename()]
		image.material.set_shader_parameter("next_tile",Vector2(tile%13,floori(tile/13.)))
	# The light follows the source cel used at draw time, including a half
	# tick just before the physics cursor changes from one crouch to the next.
	var light=Vector3.ZERO
	if state==COIL or state==WINDUP:
		var eye=COIL_EYES[clampi(i-3,0,3)]
		light=Vector3(eye.x,eye.y,Glint.rise(clampf(elapsed/duration,0.,1.),state==WINDUP))
	elif state in [POUNCE,KICK] and elapsed<.07:
		var eye=Vector2(129.,158.3) if state==KICK else (Vector2(123.4,161.) if i==7 else Vector2(125.2,144.3))
		light=Vector3(eye.x,eye.y,Glint.release(elapsed))
	image.material.set_shader_parameter("eye_light",light)
	var thread=Vector3.ZERO
	if state in [COIL,WINDUP,POUNCE] or (state==KICK and locked):
		var center=DIVE_SEAM[i] if state==KICK else HOP_SEAM[i-3]
		var energy=light.z
		if state==POUNCE or state==KICK:
			energy=1.-smoothstep(.68,.98,elapsed/duration)
		thread=Vector3(center.x,center.y,energy)
	image.material.set_shader_parameter("seam",thread)

func _process(_dt):
	if track.tick==Engine.get_physics_frames() and Engine.max_fps>Engine.physics_ticks_per_second:
		sample_pose(track.at(track.fraction()))

func select_pose(textures,cursor:float,first:=0,last:=-1,loop:=false):
	sequence=textures
	if last<0:last=textures.size()-1
	var period=float(textures.size()) if loop else 0.
	var key=str(state)+"/"+textures[first].resource_path
	track.record(key,fposmod(cursor,period) if loop else clampf(first+cursor,first,last),period)
	sample_pose(track.current)

func pose(t,clock):
	image.position=Vector2(0,-89.*SCALE)
	image.rotation=0.
	match state:
		WAIT:select_pose(idle,clock*16.,0,-1,true)
		BOUND:select_pose(bound,t*10.)
		COIL,WINDUP:select_pose(hop,t*4.,3,6)
		POUNCE:select_pose(hop,t*8.,7,14)
		BACK:select_pose(back,t*8.)
		KICK:
			if t<APEX:select_pose(kick,t/APEX*6.,0,5)
			else:
				image.flip_h=not image.flip_h
				image.position.y+=.075*448.*SCALE
				select_pose(dive,(t-APEX)/(1.-APEX)*10.)
		RECOVER:
			if turning and t<.55:select_pose(kick,t*9.,11,15)
			else:select_pose(hop,3. if turning else t*8.,15,18)
		STUN:
			# Play through the first shoulder keys sharply, then let the
			# haunches catch up. The collision body and combo timing stay put.
			var force=smoothstep(0.,.074,elapsed)*(1.-smoothstep(.085,.33,elapsed))
			image.position.x=blow_dir*force*17.
			var pivot=Vector2(get_parent().dir*73.,-76.)
			image.rotation=get_parent().dir*force*(-.155 if cut=="up" else .059)
			image.position+=pivot.rotated(image.rotation)-pivot
			select_pose(clips["hit_"+side+"_"+cut],minf(8.,t*8.+.96*force))
		LAUNCHED:select_pose(clips["fly_"+side],t*10.)
		BRACE:select_pose(clips["brace_"+side],t*11.)
		FALL:
			if landed_fatal:
				# The mid-air hit already played. Fold into ground contact directly.
				select_pose(clips.fall,elapsed*28.)
			elif elapsed<.085:
				select_pose(clips["hit_"+side+"_"+cut],elapsed*35.,0,2)
			else:select_pose(clips.fall,(elapsed-.085)*28.)

func draw_wake():
	if dust_age<.32:
		var u=dust_age/.32
		var origin=wake.to_local(dust_origin)
		for i in 9:
			var f=fposmod(i*.618,1.)
			var travel=u*(36.+f*83.)
			var grain=origin+Vector2((-31.*BODY_SCALE-travel)*dust_dir*wake.scale.x,-4.-4.*u*(1.-u)*(8.+f*29.))
			var c=Color(.91,.74,.49,.54*(1.-u))
			wake.draw_line(grain,grain+Vector2(4.+f*6.,2.*f-1.),c,1.1+f,true)

func _draw():
	var w=maxf(.26,1.-altitude*.0019)
	if get_parent().game.portal:
		w=.77*(1.-smoothstep(0.,58.,altitude))
		if w<.01:return
	for i in 6:
		draw_set_transform(Vector2(0,altitude),slope-rotation,Vector2(w,.14*w))
		draw_circle(Vector2.ZERO,(82-i*11)*BODY_SCALE,Color(.16,.11,.13,.082*w*image.modulate.a))
	draw_set_transform(Vector2.ZERO)
