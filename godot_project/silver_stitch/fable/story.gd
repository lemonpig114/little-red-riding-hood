extends Node2D
const Cue=preload("res://silver_stitch/fable/guide.gd")
const SetView=preload("res://silver_stitch/fable/cinema.gd")
const Path=preload("res://silver_stitch/fable/lane.gd")
const Yard=preload("res://silver_stitch/fable/yard.gd")
const Cast=preload("res://silver_stitch/fable/cast.gd")
const BodyStage=preload("res://silver_stitch/fable/walkway.gd")
const Captions=preload("res://silver_stitch/fable/captions.gd")
const WIND=preload("res://assets/silver_stitch/wind.wav")
const CLOTH=preload("res://assets/audio/candidates/dash/02_cloth_light.wav")
const SWISH=preload("res://assets/audio/candidates/whoosh/10_silk_arc.wav")
const GLEAM=preload("res://assets/silver_stitch/stitch.wav")
const BELL=preload("res://assets/silver_stitch/evening.wav")
enum Beat { WOLF, WALK, RECALL, WAIT, STRIKE, BEYOND }

var lane=Path.new()
var yard=Yard.new()
var country=SetView.new()
var memory=SetView.new()
var walk=BodyStage.new()
var cast=Cast.new()
var crane=Node2D.new()
var details=preload("res://silver_stitch/fable/lining.gd").new()
var frame=Node2D.new()
var ui=Captions.new()
var wind=AudioStreamPlayer.new()
var sounds=Node.new()
var elapsed:=0.
var at:=0.
var phase:=Beat.WOLF
var contact:=-1.
var crossing:=-1.
var paused:=false
var attack_edge:=false
var need_release:=false
var cam=Vector3(-4.69,1.53,8.7)
var preview:=false
var mute:=false
var ending:=false
var just_opened:=false
var is_test:=false
var hold_time:=0.
var source_args:=OS.get_cmdline_user_args()

func _ready()->void:
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	DisplayServer.window_set_title("半个钟头    /    银绣与篱笆   ·   影子口袋")
	preview=source_args.has("reel")
	is_test=source_args.has("survey") or source_args.has("test")
	mute=is_test or source_args.has("mute") or DisplayServer.get_name()=="headless"
	var black=ColorRect.new()
	add_child(black)
	black.position=Vector2(-16000,-16000)
	black.size=Vector2(32000,32000)
	black.mouse_filter=Control.MOUSE_FILTER_IGNORE
	black.color=Color("100e17")
	var scope=Control.new()
	scope.size=Vector2(1920,1080)
	scope.clip_contents=true
	scope.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(scope)
	scope.add_child(frame)
	add_child(walk)
	frame.add_child(country)
	frame.add_child(memory)
	country.build(lane,resolution())
	memory.build(yard,resolution())
	yard.build(walk.get_texture())
	frame.add_child(crane)
	crane.add_child(cast)
	cast.build(walk)
	crane.add_child(yard.granny.arm_layer)
	frame.add_child(details)
	var v=ColorRect.new()
	v.size=Vector2(1920,1080)
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.material=ShaderMaterial.new()
	v.material.shader=preload("res://silver_stitch/vignette.gdshader")
	frame.add_child(v)
	frame.add_child(ui)
	get_viewport().size_changed.connect(resize)
	resize()
	add_child(wind)
	add_child(sounds)
	wind.stream=WIND
	wind.volume_db=-10.
	wind.finished.connect(wind.play.bind(0.))
	restart(false)
	if source_args.has("survey"):
		var survey=load("res://tests/fable_frames.gd").new()
		add_child(survey)

func resolution()->Vector2i:
	var w=clampi(get_window().size.x,960,1920)
	return Vector2i(w,int(round(w*9./16.)))

func resize()->void:
	var sc=frame.get_parent()
	var screen=get_viewport().get_visible_rect().size
	var k=minf(screen.x/1920.,screen.y/1080.)
	sc.scale=Vector2.ONE*k
	sc.position=(screen-sc.size*k)*.5
	for set_view in [country,memory]:set_view.resize(resolution())

func restart(reset_player:=true)->void:
	if reset_player:walk.reset()
	cast.girl=walk.girl
	walk.girl.foley.connect(play_action)
	phase=Beat.WOLF
	elapsed=0.
	at=0.
	hold_time=0.
	contact=-1.
	crossing=-1.
	need_release=false
	attack_edge=false
	just_opened=false
	cam=Vector3(-4.69,1.53,8.7)
	for node in sounds.get_children():
		node.stop()
		node.queue_free()
	set_pause(false)
	if not mute:wind.play()
	render(0.)

func sound(clip:AudioStream,db:float=-8.,pitch:float=1.)->void:
	if mute or ending:return
	var a=AudioStreamPlayer.new()
	sounds.add_child(a)
	a.stream=clip
	a.volume_db=db
	a.pitch_scale=pitch
	a.finished.connect(a.queue_free)
	a.play()

func play_action(kind:String,db:float,pitch:float)->void:
	match kind:
		"jump","dash","land":sound(CLOTH,db-6.,pitch*.93)
		"slash_1","slash_2","heavy_slash","dash_slash":sound(SWISH,db-3.,pitch*.91)

func set_pause(value:bool)->void:
	paused=value
	wind.stream_paused=value
	walk.actors.process_mode=Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	for voice in sounds.get_children():voice.stream_paused=value
	attack_edge=false

func finish()->void:
	if ending:return
	ending=true
	wind.stop()
	for voice in sounds.get_children():voice.stop()
	await get_tree().create_timer(.24).timeout
	get_tree().quit()

func _input(event:InputEvent)->void:
	if ending:return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:finish()
			KEY_R:restart()
			KEY_H:ui.enabled=not ui.enabled; ui.visible=ui.enabled
			KEY_P:set_pause(not paused)
			KEY_TAB:
				if phase==Beat.RECALL and at<Cue.YEARS and not paused:
					at=Cue.YEARS
					attack_edge=false
	if not paused and event.is_action_pressed("attack",false):
		if phase==Beat.WAIT or phase==Beat.BEYOND:attack_edge=true

func change(next:int)->void:
	phase=next
	at=0.
	attack_edge=false
	hold_time=0.

func roll_sound(prev:float)->void:
	for timing in [1.12,2.91,5.07,7.05,Cue.PEEK+.6,Cue.CALL+.37,Cue.FOLD+3.83,Cue.SEW+.6,Cue.LAST+1.6]:
		if prev<timing and at>=timing:sound(CLOTH,-10. if timing!=2.91 else -6.,.82)
	if prev<Cue.SILVER+3.97 and at>=Cue.SILVER+3.97:sound(GLEAM,-10.)

func _physics_process(dt:float)->void:
	if ending or paused or source_args.has("survey"):return
	var axis=Input.get_axis("move_left","move_right")
	if preview:
		axis=1. if at>.96 and (phase==Beat.WALK or phase==Beat.BEYOND and walk.feet().x<4.48) else 0.
		attack_edge=phase==Beat.WAIT and at>2.44
	tick(dt,axis,not preview and Input.is_action_just_pressed("jump"),
			not preview and Input.is_action_just_released("jump"),
			not preview and Input.is_action_just_pressed("dash"),
			not preview and Input.is_action_pressed("attack"))
	if preview and crossing>=15.:finish()

func tick(dt:float,axis:float,jump:=false,released:=false,dash:=false,held:=false)->void:
	if paused:return
	var prev=at
	at+=dt
	elapsed+=dt
	hold_time+=dt
	if contact>=0.:contact+=dt
	if crossing>=0.:crossing+=dt
	var free=phase==Beat.WALK or phase==Beat.BEYOND
	var allow=phase==Beat.BEYOND
	if need_release and not held:need_release=false
	var strike=attack_edge and (allow or phase==Beat.WAIT)
	if phase==Beat.WAIT and strike:
		walk.girl.release_pose()
		change(Beat.STRIKE)
		need_release=held
	attack_edge=false
	walk.girl.perform(dt,axis if free else 0.,jump and free,released and free,dash and allow,
			strike,held and allow and not need_release)
	match phase:
		Beat.WOLF:
			if at>=Cue.WOLF_END:change(Beat.WALK)
		Beat.WALK:
			if walk.feet().x>=Cue.MARK-.004 and walk.girl.is_on_floor():
				change(Beat.RECALL)
		Beat.RECALL:
			roll_sound(prev)
			if at>=Cue.READY:change(Beat.WAIT)
		Beat.STRIKE:
			if contact<0. and walk.girl.first_contact:
				contact=0.
				walk.unlock()
				sound(CLOTH,-4.,.75)
			if contact>1.39 and not just_opened:
				sound(BELL,-8.)
				just_opened=true
			if contact>=Cue.RELEASE_END:change(Beat.BEYOND)
		Beat.BEYOND:
			if crossing<0. and walk.feet().x>.74:crossing=0.
	render(dt)

func captions()->void:
	ui.clear()
	match phase:
		Beat.WOLF:
			ui.speak("小红帽","我可没告诉你，外婆住哪儿。",at,.55,4.27)
			ui.speak("狼","三棵大橡树底下。我记得。",at,4.49,8.63)
		Beat.WALK:
			if not preview:ui.hint("A   D   行走　　　 空格   跳跃",at,.27,7.2)
		Beat.RECALL:ui.dialogue(at)
		Beat.WAIT:ui.hint("J   /   鼠标左键　　　 挥剑",at,1.3)
		Beat.BEYOND:
			if crossing<0. and not preview:ui.hint("D　　 穿过篱笆",at,2.5,10.)
			elif crossing>=0.:ui.epilogue(crossing)

func lenses(t:float,feet:Vector3,dt:float)->void:
	var target=Vector3(-4.69,1.53,8.7)
	match phase:
		Beat.WOLF:
			target=target.lerp(Vector3(-2.02,1.38,8.03),smoothstep(4.25,7.25,at))
			target=target.lerp(Vector3(-5.38,1.58,9.41),smoothstep(7.49,9.68,at))
		Beat.WALK:target=Vector3(feet.x+1.22,1.48+feet.y*.51,9.14)
		Beat.RECALL,Beat.WAIT,Beat.STRIKE:
			target=Vector3(-1.39,1.28,6.91).lerp(Vector3(-1.2,1.24,5.33),smoothstep(.22,3.7,t))
			target=target.lerp(Vector3(-.95,1.27,6.47),smoothstep(Cue.YEARS-2.,Cue.RETURN,t))
			target=target.lerp(Vector3(-.82,1.28,7.55),smoothstep(Cue.SILVER+2.63,Cue.READY,t))
			target=target.lerp(Vector3(.49,1.69,10.85),smoothstep(.2,Cue.RELEASE_END,contact))
		Beat.BEYOND:target=Vector3(feet.x+.97,1.61+feet.y*.47,10.7)
	cam=target if dt<=0. else cam.lerp(target,1.-exp(-dt*4.1))
	var past=Cue.gate(t,Cue.SMOOTH+.61,Cue.MATCH-.12,Cue.YEARS,Cue.RETURN-.51)
	country.aim(cam,1. if past<.999 else 0.,21.*Cue.gate(t,4.5,8.2,Cue.RETURN,Cue.LIFT))
	var second=Vector3(.44,1.63,9.03)
	second=second.lerp(Vector3(.23,1.37,6.45),smoothstep(Cue.CALL,Cue.EMBRACE+2.,t))
	memory.aim(second,past,22.*(1.-Cue.gate(t,Cue.MATCH+.58,Cue.YARD,Cue.SEW,Cue.SEW+2.)),.88)

func render(dt:float)->void:
	var t=at if phase==Beat.RECALL else (-1. if phase<Beat.RECALL else Cue.READY+(at if phase==Beat.WAIT else 0.))
	var wt=at if phase==Beat.WOLF else 10.
	var feet=walk.feet()
	var kid=t>=Cue.MATCH and t<Cue.YEARS
	yard.granny.port.render_target_update_mode=SubViewport.UPDATE_ALWAYS if memory.visible or kid else SubViewport.UPDATE_DISABLED
	yard.granny.arm_layer.visible=false
	var g=walk.girl
	walk.track()
	lenses(t,feet,dt)
	lane.illuminate(wt,elapsed,contact,feet)
	if kid:
		g.child_pose(t)
		var loc=Cue.CHILD+Vector3.RIGHT*(1.06*smoothstep(Cue.CALL+1.14,Cue.CALL+3.21,t)-.17*smoothstep(Cue.EMBRACE+.18,Cue.FOLD,t))
		cast.memory(memory,loc,t)
		yard.stage(t,elapsed,cast,loc)
		yard.granny.foreground_pose(memory)
	else:
		if phase<Beat.STRIKE:
			if t<Cue.MATCH:g.village_pose(t,wt)
			else:g.draw_pose(t-Cue.SILVER)
		var push=Cue.gate(t,1.68,2.75,2.92,3.61)
		feet.x+=.26*push+.125*Cue.gate(t,3.59,4.72,5.25,6.71)
		cast.road(country,feet,t,elapsed)
	if memory.visible and t<Cue.MATCH:yard.stage(Cue.MATCH,elapsed,cast,Cue.CHILD)
	details.direct(self,t)
	captions()
