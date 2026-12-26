extends RefCounted
# The valley owns the movement lock and rest event. Dawn owns the physical
# basket, which remains the same object before, during and after the stop.
const Model=preload("bench_model.gd")
const Posture=preload("bench_pose.gd")
const Act=preload("res://opening/basket_draw.gd")
const CREAK=preload("res://opening/bed_audio/real_step.wav")
const CONTACT=1.16
const RISE=.75
enum Phase {FREE, WALK, SIT, REST, STAND}
var phase=Phase.FREE
var model
var posture=Posture.new()
var spot:Vector2
var zoom=Vector2.ONE
var age=0.
var ease=0.
var down=0.
var focus=0.
var hand=Vector2.ZERO
var turn=0.
var basket_start=Vector2(-21.,-112.)
var carrying=false
var wake=0.

func build(v):
	spot=v.point(723.)
	model=Model.new()
	model.build(v.world,spot,.595 if v.opening_traveller and not v.opening_blade else 1.)
	if v.portal and v.portal.vista and v.portal.vista.grove:
		model.set_day_loss(v.daylight_loss,v.portal.vista.grove.canopy)

func active()->bool:
	return phase!=Phase.FREE

func posing()->bool:
	return phase in [Phase.SIT,Phase.REST,Phase.STAND]

func seated()->bool:
	return phase==Phase.REST

func ready(v)->bool:
	var h=v.hero
	return v.room==0 and h.is_on_floor() and absf(h.position.x-spot.x)<190. and absf(h.position.y-spot.y)<24. and \
			not (h._is_attacking or h._is_dashing or h._charge_ready or h._attack_hold_time>0. or h._hitstop_timer>0. or h._hit_recoil_timer>0. or v.falling or (v.ledge and v.ledge.is_active()))

func start(v):
	if active() or not ready(v):return
	var h=v.hero
	h._jump_buffer_timer=0.
	h._dash_buffer_timer=0.
	h._attack_buffer_timer=0.
	h._sword_linger_timer=0.
	phase=Phase.WALK
	zoom=v.camera.zoom
	age=0.
	turn=0.
	down=0.
	v.refresh_hold=-1.
	v.prompt=""
	v.show_time=0.
	v.basket_info=0.
	carrying=false
	wake=0.
	posture.bind(h)

func rise(v):
	if not seated():return
	v.basket_info=0.
	v.show_time=0.
	v.prompt=""
	phase=Phase.STAND
	wake=age
	age=0.
	v.hero._apply_blink_frame(0)

func cancel(v):
	if not active():return
	posture.release(v.hero)
	v.camera.zoom=zoom
	v.ui.modulate.a=1.
	phase=Phase.FREE

func restore(v):
	if active() or v.room!=0:return
	var h=v.hero
	h.position=spot
	h._set_facing(1)
	h.velocity=Vector2.ZERO
	zoom=v.camera.zoom
	posture.bind(h)
	h.restore()
	phase=Phase.REST
	age=3.85
	focus=1.
	down=1.
	pose(v)
	camera(v,1.)
	v.follow(1.)

func camera(v,dt):
	focus=move_toward(focus,1. if phase in [Phase.SIT,Phase.REST] else 0.,dt*(1.35 if phase==Phase.STAND else .68))
	ease=smoothstep(0.,1.,focus)
	v.camera.zoom=zoom.lerp(Vector2.ONE*(1.62/sqrt(model.scale_factor)),ease)

func target(original:Vector2)->Vector2:
	return original.lerp(spot+Vector2(32.,-127.)*model.scale_factor,ease)

func step(v,dt,axis,leave):
	var h=v.hero
	var previous=age
	age+=dt
	if phase==Phase.WALK:
		var dx=spot.x-h.position.x
		if absf(dx)>3.:
			h.velocity.x=clampf(dx*13.,-h.move_speed,h.move_speed)
			h.perform(dt,clampf(dx*13./h.move_speed,-1.,1.))
		else:
			h.position.x=spot.x
			h.velocity=Vector2.ZERO
			h._set_facing(1)
			h.perform(dt)
			turn+=dt
			if turn>.19:
				phase=Phase.SIT
				age=0.
				pose(v)
		camera(v,dt)
		return
	h.perform(dt)
	if phase==Phase.SIT:
		down=smoothstep(.32,CONTACT,age)
		if previous<.48 and age>=.48:cue(h,Act.CLOTH,-14.,.93)
		if age>=CONTACT:
			phase=Phase.REST
			age=0.
			cue(h,CREAK,-13.,.79)
			commit(v)
	elif phase==Phase.REST:
		if previous<.33 and age>=.33:cue(h,Act.SET,-13.,.93)
		if previous<.87 and age>=.87:cue(h,Act.CLOTH,-14.,1.02)
		if age>.15 and (absf(axis)>.1 or leave):rise(v)
	elif phase==Phase.STAND:
		down=1.-smoothstep(.13,RISE,age)
		if previous<.19 and age>=.19:cue(h,Act.CLOTH,-14.,.97)
		if age>=RISE:
			cancel(v)
			model.contact=0.
			model.shadow.queue_redraw()
			return
	camera(v,dt)
	pose(v)

func pose(v):
	var h=v.hero
	var t=age
	var rest=age if seated() else 0.
	var reach=1.-smoothstep(.12,.66,rest) if seated() else 1.
	var contact=smoothstep(.91,1.,down)
	var lean=sin(down*PI)
	if phase==Phase.STAND:
		lean+=.5*sin(smoothstep(0.,.51,t)*PI)
		reach=smoothstep(0.,.20,t)
		rest=wake*(1.-smoothstep(0.,.29,t))
	var drop=3.2*sin(rest*17.)*exp(-rest*6.)
	var progress=smoothstep(.02,1.,down)
	hand=basket_start.lerp(Posture.BAG,progress)
	hand.y-=16.*sin(PI*progress)
	var hold=reach
	if not carrying:hold*=smoothstep(.0,.26,t) if phase==Phase.SIT else 1.
	if not v.opening_traveller:hold=0.
	posture.pose(h,down,lean,contact,rest,drop,hand,hold)
	model.contact=contact
	model.shadow.queue_redraw()

func receive_basket(s,h):
	carrying=s.basket.visible
	basket_start=h.to_local(s.basket.global_position) if carrying else Vector2(-21.,-112.)

func basket(s,h,dt):
	var b=s.basket
	var armed=s.morning.active and s.morning.drawn
	b.visible=true
	b.global_position=h.to_global(hand)
	if model.scale_factor<1.:b.position.y-=3.5*down
	b.rotation=0.
	b.z_index=31
	var loss:float=s.spur.valley.daylight_loss if s.spur and s.spur.valley else 0.
	var fill=Color.WHITE.lerp(Color("987967"),smoothstep(.25,.5,loss)).lerp(Color("384c66"),smoothstep(.5,.75,loss))
	b.modulate=h.modulate*fill
	if armed:
		b.modulate.a*=smoothstep(.03,.55,down)
		b.visible=b.modulate.a>.01
	b.move_contents(h,dt,0.)
	var fold=sin(PI*smoothstep(.43,2.1,age)) if seated() else 0.
	b.material.set_shader_parameter("fold",fold)

func cue(h,clip,level,pitch):
	var sound=AudioStreamPlayer.new()
	sound.bus=&"SFX"
	sound.stream=clip
	sound.volume_db=level
	sound.pitch_scale=pitch
	h.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()

func commit(v):
	v.state.rest=v.room
	v.hp=v.max_hp()
	v.guard=v.pin=="邮差针"
	if v.interact:v.interact.reset_for_rest()
	v.say("生命已恢复",2.6)
	if v.opening_traveller:
		if v.state.cut:v.basket_info=3.6
		v.mainline_event.emit("rest",{"room":0,"pos":spot,"facing":1,"bench":true})
	v.save()
