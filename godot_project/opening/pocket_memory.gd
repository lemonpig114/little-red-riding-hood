extends CanvasLayer

const Q=preload("res://silver_stitch/fable/guide.gd")
const CLOTH=preload("res://assets/audio/candidates/dash/02_cloth_light.wav")
const STITCH=preload("res://assets/silver_stitch/stitch.wav")
const SWISH=preload("res://assets/audio/candidates/whoosh/10_silk_arc.wav")
const HOLD=Q.CALL-.15
const END=Q.RETURN+1.2
var walk=preload("res://silver_stitch/fable/walkway.gd").new()
var yard=preload("pocket_yard.gd").new()
var memory=preload("res://silver_stitch/fable/cinema.gd").new()
var country=memory # Shared close-up projector.
var cast=preload("res://silver_stitch/fable/cast.gd").new()
var details=preload("res://silver_stitch/fable/lining.gd").new()
var ui=preload("res://silver_stitch/fable/captions.gd").new()
var crane=Node2D.new()
var frame=Node2D.new()
var time=Q.MATCH+.21
var age=0.
var waiting=false
var released=false
var skip=0.
var leaving=-1.

func _ready():
	layer=4
	var scope=Control.new()
	scope.size=Vector2(1920,1080)
	scope.clip_contents=true
	scope.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(scope)
	scope.add_child(frame)
	add_child(walk)
	frame.add_child(memory)
	memory.build(yard,Vector2i(1536,864))
	yard.build(walk.get_texture())
	frame.add_child(crane)
	crane.add_child(cast)
	cast.build(walk)
	cast.girl=walk.girl
	crane.add_child(yard.granny.arm_layer)
	frame.add_child(details)
	frame.add_child(ui)
	get_viewport().size_changed.connect(resize)
	resize()
	frame.modulate.a=0.
	sound(CLOTH,-7.,.81)

func resize():
	var screen=get_viewport().get_visible_rect().size
	var scope=frame.get_parent()
	scope.scale=Vector2.ONE*minf(screen.x/1920.,screen.y/1080.)
	scope.position=(screen-scope.size*scope.scale)*.5

func sound(sample,db,pitch):
	var p=AudioStreamPlayer.new()
	add_child(p)
	p.stream=sample
	p.volume_db=db
	p.pitch_scale=pitch
	p.finished.connect(p.queue_free)
	p.play()

# Ticked exclusively by the main route, including its pause and travel gates.
func advance(dt:float,held:bool,edge:bool,skip_down:bool)->bool:
	age+=dt
	if leaving>=0.:
		leaving+=dt
		frame.modulate.a=1.-smoothstep(0.,.55,leaving)
		return leaving>=.55
	skip=skip+dt if skip_down else 0.
	if skip>=.65:
		leaving=0.
		return false
	frame.modulate.a=smoothstep(.0,.6,age)
	var old=time
	if waiting:
		if not held:released=true
		if released and edge:
			waiting=false
			sound(SWISH,-9.,1.24)
	else:
		var rate=1.14 if time<Q.FOLD else 1.06
		if time>=Q.YEARS:rate=1.75
		time+=dt*rate
		if old<HOLD and time>=HOLD:
			time=HOLD
			waiting=true
			released=not held
	for moment in [Q.PEEK+.31,Q.CALL+.29,Q.CALL+2.92,Q.FOLD+3.79,Q.LAST+1.52]:
		if old<moment and time>=moment:sound(CLOTH,-9.,.91)
	for moment in [Q.SEW+1.,Q.KEEP+.24]:
		if old<moment and time>=moment:sound(STITCH,-13.,1.15)
	walk.girl.perform(dt)
	walk.girl.child_pose(time)
	walk.track()
	var loc=Q.CHILD+Vector3.RIGHT*(1.06*smoothstep(Q.CALL+1.14,Q.CALL+3.21,time)-.17*smoothstep(Q.EMBRACE+.18,Q.FOLD,time))
	var lens=Vector3(.44,1.63,9.03).lerp(Vector3(.23,1.37,6.45),smoothstep(Q.CALL,Q.EMBRACE+2.,time))
	memory.aim(lens,1.,16.*(1.-Q.gate(time,Q.MATCH+.58,Q.YARD,Q.SEW,Q.SEW+2.)),.88)
	cast.memory(memory,loc,time)
	yard.stage(time,age,cast,loc)
	yard.granny.foreground_pose(memory)
	details.direct(self,time)
	ui.clear()
	ui.dialogue(time)
	ui.speak("小红帽","那……会不会掉出来呀？",time,Q.KEEP+.15,Q.LAST+.45)
	ui.speak("外婆","不会的。外婆给你缝牢了。",time,Q.LAST+.5,Q.YEARS+.3)
	if waiting:ui.hint("J　救出外婆",age)
	elif age<3.5 or skip_down:ui.hint("长按 Tab　跳过回忆",age,.35,3.5 if not skip_down else 1.e8)
	if time>=END:leaving=0.
	return false
