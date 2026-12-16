extends Node2D

# Moving encounter in the same world as dawn.gd. Only the director's progress
# is monotonic: walking back neither rewinds the words nor moves the wolf backwards.
const PACE=preload("story_pace.gd")
const STOP=11420.
const BANK=preload("hollow_profile.gd")
const EYES=preload("res://valley/talk_track.gd")
const STEP=5.1*preload("res://valley/wolf_motion.gd").UNIT
const WAIT_X=9100.
const LEAVE=9440.
const CLIPS={"wait":34,"rest":48,"idle":18,"stride":24,"brake":12,"listen":48,"talk":96,"bound":32}
const SCENERY=["grove0","grove1","grove2","deer_track","hollow_lane"]
var wolf=Sprite2D.new()
var breath=preload("breath.gd").new()
var shadow=Polygon2D.new()
var grove
var queue=[]
var pending=[]
var cached={}
var progress=0.
var sniff=0.
var gait=0.
var previous_x=0.
var brake_from=0.
var track_ready=0
var meeting=false
var done=false
var sniffed=false
var glance=0.
var phase=0.
var greeting=0.
var heard=false

func _ready():
	for key in SCENERY:
		queue.append("res://opening/art/"+key+".png")
	for clip in CLIPS:
		for i in CLIPS[clip]:queue.append(frame_path(clip,i))
	shadow.color=Color("291d226a")
	var points=PackedVector2Array()
	for i in 36:points.append(Vector2.from_angle(TAU*i/36.)*Vector2(217,14))
	shadow.polygon=points
	add_child(shadow)
	wolf.material=preload("res://valley/wolf.tres").duplicate()
	wolf.scale=Vector2(-.6,.6)
	add_child(wolf)
	wolf.add_child(breath)
	wolf.hide()
	shadow.hide()

func frame_path(clip,i):
	if clip in ["wait","rest","bound"]:return "res://opening/art/%s%02d.png"%[clip,i]
	return "res://valley/wolf/%s%02d.png"%[clip,i]

func _exit_tree():
	# R can restart the scene during prefetch. Release the single outstanding request.
	for path in pending:ResourceLoader.load_threaded_get(path)

func stream(scene):
	if scene.furthest<1400. or (queue.is_empty() and pending.is_empty()):return
	for path in pending.duplicate():
		var status=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		pending.erase(path)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			cached[path]=ResourceLoader.load_threaded_get(path)
			if path.get_file().get_basename() in SCENERY:track_ready+=1
		else:push_error("Opening could not load "+path)
	# One outstanding upload keeps memory and frame cost bounded. The dummy
	# renderer cannot initialize multiple textures concurrently.
	if not queue.is_empty() and pending.is_empty():
		var path=queue.pop_front()
		if DisplayServer.get_name()=="headless":
			cached[path]=load(path)
			if path.get_file().get_basename() in SCENERY:track_ready+=1
		elif ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			pending.append(path)
		else:
			push_error("Opening could not request "+path)
	if not grove and track_ready==SCENERY.size():
		grove=preload("grove.gd").new()
		grove.z_index=-70
		add_child(grove)
		scene.art("deer_track",7570,-545,-33)
		scene.art("hollow_lane",9820,-280,-4)

func ridge(x):
	for i in range(1,BANK.RIDGE.size()):
		var a=BANK.RIDGE[i-1]
		var b=BANK.RIDGE[i]
		if x<=b[0]:return remap(x,a[0],b[0],a[1],b[1])
	return 115.

func pace(scene,axis,dt):
	stream(scene)
	var h=scene.hero
	var x=h.position.x
	if scene.cue==19 and scene.cue_age>=2.65:done=true
	# The fork director inherits the same conversational pace and handles the
	# single release from the basket hold. Never stack two speed envelopes.
	if done:return axis
	if x>=STOP-1. and h.is_on_floor() and axis>=0.:
		if not meeting:
			meeting=true
			h._set_facing(-1)
		if scene.cue>=16 and scene.cue_age>=2.45:sniff=minf(2.,sniff+dt)
		return 0.
	if x<STOP-5.:meeting=false
	var stroll=PACE.walking(axis,x)
	return PACE.approach(stroll,x,STOP,dt,h.move_speed)


func waiting_pose(scene,x,dt):
	# Both ends of the turn match neutral FK poses. Settle the tail before
	# changing clips, including when the player doubles back mid-greeting.
	if x>8140. and x<9160.:heard=true
	if x<8000. or x>=9160.:heard=false
	var target=1. if heard else 0.
	var speaking=scene.cue==11 and greeting<1.1 and heard
	var leaving=x>=9160. and scene.hero.velocity.x>0.
	if phase!=0. and (target!=glance or speaking or leaving):
		var step=.5 if glance==1. else 1.
		var goal=round(phase/step)*step
		phase=move_toward(phase,goal,dt*.62)
		if phase==goal:phase=0.
	elif target!=glance:
		glance=move_toward(glance,target,dt*.85)
	elif speaking:
		greeting+=dt
	elif leaving:
		phase=0.
	else:
		phase=fmod(phase+dt/3.,1.)
	if phase!=0.:
		if glance==1.:return ["rest",roundi(phase*48.)%48]
		return ["idle",roundi(phase*18.)%18]
	var index=roundi(smoothstep(0.,1.,glance)*27.)
	if speaking and index==27:
		var t=greeting
		index+=roundi(6.*(smoothstep(.06,.23,t)-smoothstep(.23,.43,t))+4.*(smoothstep(.45,.62,t)-smoothstep(.62,.82,t)))
	return ["wait",index]

func update(scene,dt):
	var before=shadow.position.x
	direct(scene,dt)
	if wolf.visible:breath.follow(shadow.position.x-before,dt)

func direct(scene,dt):
	if grove:grove.update_view(scene.cam.position.x,scene.cam.position.y)
	var h=scene.hero
	if scene.furthest<7520.:return
	progress=maxf(progress,minf(scene.furthest,scene.END if done else STOP))
	if done:
		if not scene.fork.departed:scene.fork.pose(scene,self)
		return
	# She approaches first. The wolf follows her with his head, then eases
	# into the very first step only after she has walked past and replied.
	var d=maxf(0.,progress-LEAVE)
	var advance=d*d/240. if d<120. else d-60.
	var join=smoothstep(0.,1080.,advance)
	var wx=WAIT_X+advance+125.*smoothstep(0.,1450.,advance)+70.*smoothstep(10920.,STOP,progress)
	var depth=smoothstep(9540.,9860.,wx)
	var k=lerpf(.54,.63,join)
	var ground=lerpf(ridge(wx),scene.floor_at(wx)-6.,depth)
	var slope=lerpf((ridge(wx+60.)-ridge(wx-60.))/120.,(scene.floor_at(wx+103.)-scene.floor_at(wx-103.))/206.,depth)
	if previous_x==0.:previous_x=wx
	var dx=wx-previous_x
	gait+=clampf(wx-WAIT_X-22.,0.,maxf(0.,dx))/(STEP*k)
	previous_x=wx
	var clip="stride"
	var index=floori(gait*24.)%24
	# Land the last stride on frame zero, the start of the authored stop.
	var remaining=STOP-progress
	if remaining<450. and brake_from==0.:brake_from=gait
	if remaining>25. and remaining<450.:
		var finish=round(brake_from+425./(STEP*k))
		index=floori(lerpf(brake_from,finish,(450.-remaining)/425.)*24.)%24
	elif remaining<=25.:
		clip="brake"
		index=clampi(int(12.*(1.-absf(remaining)/25.)),0,11)
	if advance<=0.:
		var pose=waiting_pose(scene,h.position.x,dt)
		clip=pose[0]
		index=pose[1]
	elif advance<22.:
		phase=0.
		clip="brake"
		index=clampi(11-int(advance*12./22.),0,11)
	elif remaining>=450.:
		clip="stride"
		index=floori(gait*24.)%24
	if meeting:
		clip="talk"
		index=0
		if sniff>0. and sniff<2.:
			clip="listen"
			index=mini(47,int(sniff*24.))
			sniffed=true
		elif scene.cue in [17,19] and not done:
			var start=1. if scene.cue==17 else 0.
			index=clampi(int((scene.cue_age-start)*24.),0,95)
		elif scene.cue==18:index=mini(13,int(scene.cue_age*4.))
		else:
			clip="idle"
			index=int(phase*18.)%18
			phase=fmod(phase+dt/3.,1.)
	var path=frame_path(clip,index)
	if not cached.has(path):return
	wolf.texture=cached[path]
	wolf.visible=true
	shadow.visible=wolf.visible
	# Passing behind the birches brings the wolf from the high track onto the lane.
	wolf.z_index=-26 if depth<.55 else -1
	shadow.z_index=wolf.z_index-1
	wolf.scale=Vector2(-k,k)
	wolf.rotation=atan(slope)
	wolf.position=Vector2(wx,ground)+Vector2(0,-190.*k).rotated(wolf.rotation)
	shadow.position=Vector2(wx,ground)
	shadow.rotation=wolf.rotation
	shadow.scale=Vector2.ONE*k
	wolf.modulate=Color("c1c8bd").lerp(Color.WHITE,join)
	if clip=="talk":
		var eye=EYES.POS[index]
		var aim=wolf.to_local(h.bone_head.global_position)-(eye-wolf.texture.get_size()*.5)
		wolf.material.set_shader_parameter("iris_center",eye)
		wolf.material.set_shader_parameter("gaze_shift",Vector2.ZERO if index in [14,15,16,53,54] else aim.normalized()*Vector2(1.45,1.25))
	else:wolf.material.set_shader_parameter("gaze_shift",Vector2.ZERO)

