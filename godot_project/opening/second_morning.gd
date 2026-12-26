extends RefCounted

# Only the first return uses this director. Leave the original journey intact.
const SPEED=297.
const RUN=SPEED*1.2
const WAKE=[
	[1.25,3.05,"小红帽　“……外婆？”"],
	[3.45,6.16,"小红帽　“我怎么……又回到这里了？”"]]
const AGAIN=[
	[.2,2.35,"狼　“早上好，小红帽。”"],
	[3.05,5.95,"狼　“小红帽，你外婆家住在哪儿呀？”"],
	[6.21,7.32,"小红帽　“在……”"],
	[8.53,9.56,"狼　“哦。”"],
	[9.95,12.03,"狼　“三棵大橡树底下。”"],
	[12.28,15.05,"狼　“围着榛树篱笆的那一间。”"],
	[15.96,17.58,"狼　“我记得。”"],
	[18.23,20.14,"它也记得……？"],
	[20.23,21.78,"小红帽　“外婆！”"]]
const RUN_AT=17.6
const TURN_TIME=1./2.35
var leaving_trees=false
var active=false
var wake=0.
var encounter=-1.
var chase=-1.
var spotted=-1.
var jumping=false
var trail=-1.
var missed=-1.
var voice
var at_thorn=false
var basket_act=preload("basket_draw.gd").new()
var drawn=false
var ready=false
var running=false
var old_hand_z=0

func start(s):
	active=true
	old_hand_z=s.hero.sprite_hand2_open.z_index
	voice=AudioStreamPlayer.new()
	voice.bus=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
	s.add_child(voice)
	voice.volume_db=-7.
	s.cue=-1
	s.captions.text=""

func stop(s):
	basket_act.finish(s)
	s.basket.show()
	active=false
	running=false
	s.hero.sprite_hand2_open.z_index=old_hand_z
	s.hero.move_speed=SPEED
	if voice.get_parent():voice.queue_free()

func sound(sample):
	voice.stream=sample
	voice.play()

func locked():
	return wake<3.45 or (encounter>=0. and chase<0.)

func steer(s,dt,axis):
	var h=s.hero
	wake+=dt
	if wake>=.52 and wake-dt<.52:sound(preload("bed_audio/real_gasp.wav"))
	if encounter<0. and h.position.x>=8159.9 and h.is_on_floor() and wake>=6.16:
		encounter=0.
		h._set_facing(1)
	if encounter>=0.:
		encounter+=dt
		if encounter>=6.66 and encounter-dt<6.66:sound(preload("bed_audio/real_pocket.wav"))
		if encounter>=RUN_AT:
			chase=encounter-RUN_AT
			if not running:
				running=true
				h.move_speed=RUN
		elif encounter>.67 and encounter<1.27:
			return -.37*sin(PI*(encounter-.67)/.60)
	if locked():return 0.
	if chase<0.:
		var limit=lerpf(1.,.64,smoothstep(7370.,7750.,h.position.x))
		return s.stranger.PACE.approach(clampf(axis,-limit,limit),h.position.x,8161.,dt,h.move_speed)
	var f=s.fork
	if f.flight>=0.:f.flight+=dt
	if h.position.x>14300.:
		f.hill.offer(s)
		if f.want_pick:f.hill.pick(s)
	f.want_pick=false
	if f.hill.gather>=0:return 0.
	# Shift keeps the same walking velocity through the speed change.
	return axis/1.2 if absf(axis)<=.48 else axis

func gesture(s,dt):
	if drawn:
		s.basket.hide()
		return
	var h=s.hero
	var recoil=smoothstep(.65,1.,encounter)*(1.-smoothstep(1.06,1.73,encounter))
	if recoil>0.:h._set_facing(1)
	var gasp=smoothstep(.32,.92,wake)*(1.-smoothstep(1.73,2.36,wake))
	var check=smoothstep(1.5,2.26,wake)*(1.-smoothstep(2.72,3.58,wake))
	var cover=smoothstep(6.49,6.83,encounter)*(1.-smoothstep(15.55,17.61,encounter))
	var shock=smoothstep(.18,.56,wake)*(1.-smoothstep(.61,1.35,wake))
	h.bone_torso.rotation+=.2*shock-.16*recoil+.04*gasp*sin(12.*wake)
	h.bone_head.rotation+=.31*check-.13*shock-.15*recoil-.08*cover
	s.carry.caution=maxf(s.carry.caution,cover)
	s.carry.pose(h,s.basket,dt,s.time)
	if maxf(cover,gasp)>0.:
		var hand=h.to_local(h.bone_head.global_position)+Vector2(11.+4.*cover,9.-13.*cover)
		s.carry.free_hand(h,hand,maxf(cover,gasp))
		h.sprite_hand2_open.z_index=46
		h.sprite_arm2_lower.z_index=45
	else:
		h.sprite_hand2_open.z_index=old_hand_z
		if running and s.fork.hill.gather>=0:s.fork.hill.touch(s,dt)

func frame(s,target):
	var x=s.hero.position.x
	var two=smoothstep(3.,6.,wake)*(1.-smoothstep(RUN_AT,RUN_AT+1.7,encounter))
	var close=1.-smoothstep(2.5,5.76,wake)
	var fear=smoothstep(3.25,7.25,encounter)*(1.-smoothstep(14.75,17.57,encounter))
	s.cam.zoom*=1.+1.29*close+.43*two+.43*fear
	target.x=lerpf(lerpf(target.x,x+162.,two),x-38.,close)
	target.y+=116.*close+62.*two
	if chase>=0.:
		var forward=smoothstep(0.,1.42,chase)
		target.x=lerpf(target.x,x+230.,forward)
		s.cam.zoom*=1.-.12*forward
		if x>=13200.:
			var rail=smoothstep(13200.,13900.,x)*(1.-smoothstep(14460.,15080.,x))
			target+=Vector2(12.,-53.)*rail
	return target

func wolf(s,w,dt):
	if chase<0.:return
	var f=s.fork
	if f.flight>=0.:return
	# Complete the sprint even if the child stops or doubles back.
	w.progress=maxf(w.progress,w.LEAVE)
	var dist=maxf(0.,f.FLOWER_MARK-w.progress)
	w.pace_speed=move_toward(w.pace_speed,minf(680.,sqrt(dist*2350.)),dt*1250.)
	w.progress+=minf(dist,w.pace_speed*dt)
	if w.progress>=w.STOP:w.done=true
	if w.progress<f.FLOWER_MARK-.01:return
	w.progress=f.FLOWER_MARK
	w.pace_speed=0.
	w.planted=true
	# Use the actual camera, including its follow lag and chase zoom.
	var right=frame_right(s)
	if spotted<0. and right>=f.LAUNCH-60.:spotted=0.
	if spotted<0.:return
	spotted+=dt
	if right<s.spur.P.WOLF_EDGE-670. or spotted<.84:
		w.look_back=move_toward(w.look_back,1.,dt*1.52)
		return
	w.look_back=move_toward(w.look_back,0.,dt/TURN_TIME)
	if w.look_back<=0.:
		w.planted=false
		jumping=true
		f.flight=0.
		f.gait=0.

func frame_right(s):
	var screen=s.get_viewport_rect()
	return (s.get_canvas_transform().affine_inverse()*Vector2(screen.end.x,screen.get_center().y)).x

func descend(s,old,dt):
	var edge=s.spur.P.WOLF_EDGE
	var right=frame_right(s)
	# Hold the last few steps until the gap is in shot. Never rewind the walk.
	if right>=edge+180. or s.spur.mode!=s.spur.ROAD:leaving_trees=true
	var x=maxf(old,s.fork.LAND)
	var limit=s.spur.HIDDEN_X if leaving_trees else clampf(right-110.,s.fork.LAND+46.,edge-165.)
	var pace=lerpf(284.,178.,smoothstep(edge-300.,edge-60.,x))
	return x+minf(maxf(0.,limit-x),dt*pace)

func speak(s,t,a,b,line):
	if t<a or t>=b:return
	s.captions.text=line
	s.captions.modulate.a=smoothstep(a,a+.13,t)*(1.-smoothstep(b-.2,b,t))

func captions(s,dt):
	s.captions.text=""
	s.hint.text=""
	for l in WAKE:speak(s,wake,l[0],l[1],l[2])
	for l in AGAIN:speak(s,encounter,l[0],l[1],l[2])
	if not running:return
	var x=s.hero.position.x
	if trail<0. and x>=13630. and s.fork.flight>=0.:trail=0.
	if trail>=0.:
		trail+=dt
		speak(s,trail,0.,3.05,"上一次……它就是从这里下去的。")
	if missed<0. and x>14970. and trail>3.1:missed=0.
	if missed>=0.:
		missed+=dt
		if x>14510.:speak(s,missed,0.,3.4,"走大路的话，我还是会迟到。")
	if s.fork.hill.near>=0:s.hint.text="E　采花"
	if s.spur.can_enter(s):s.hint.text="E　沿旧石阶追下去"

func mouth():
	for i in [0,1,3,4,5,6]:
		var line=AGAIN[i]
		if encounter>=line[0] and encounter<line[1]:
			var t=encounter-line[0]
			return (.19+.54*pow(sin(t*9.),2.))*smoothstep(0.,.14,t)*(1.-smoothstep(line[1]-.42,line[1],encounter))
	return 0.

# Keep the sword on screen until a fresh press.
func silver(s,pressed,dt):
	if drawn:return false
	var v=s.spur.valley
	if not at_thorn:
		if v.room!=0 or v.hero.position.x<1325. or not v.hero.is_on_floor():return false
		v.hero._set_facing(1)
		at_thorn=true
	if basket_act.elapsed<basket_act.LENGTH:
		basket_act.advance(v.hero,dt)
		return false
	if not pressed:ready=true
	if ready and Input.is_action_just_pressed("attack"):
		drawn=true
		basket_act.finish(s)
		v.hero._sword_manifest=1.
		v.hero._sword_linger_timer=.28
		return true
	s.hint.text="J　斩开荆棘"
	return false
