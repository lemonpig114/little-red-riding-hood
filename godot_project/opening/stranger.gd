extends Node2D

# Moving encounter in the same world as dawn.gd. Only the director's progress
# is monotonic: walking back neither rewinds the words nor moves the wolf backwards.
const PACE=preload("story_pace.gd")
const STOP=11420.
const BANK=preload("hollow_profile.gd")
const ACT=preload("wolf_performance.gd")
const Frames=preload("res://scripts/animal_frames.gd")
const Travel=preload("wolf_travel.gd")
var track=Frames.new()
var print_material:ShaderMaterial
const GREETING_ATLAS="res://opening/art/wolf_greeting_atlas.png"
const GALLOP=11.4*preload("res://valley/wolf_motion.gd").UNIT
const STEP=5.1*preload("res://valley/wolf_motion.gd").UNIT
const WAIT_X=8480.
const LEAVE=WAIT_X+340.
const CLIPS={"wolfwatch":29,"idle":18,"stride":24,"brake":12,"listen":48,"wolfsmell":16,"talk":96,"bound":32,"gallop":16}
const EntryGrove=preload("grove_entry.gd")
var scenery=EntryGrove.PAINT+EntryGrove.LEGACY+["deer_track","hollow_lane"]
var wolf=Sprite2D.new()
var breath=preload("breath.gd").new()
var performance=ACT.new()
var shadow=Polygon2D.new()
var grove
var queue=[]
var pending=[]
var cached={}
# Progress measures the wolf's own travel along the authored route.
var progress=0.
var pace_speed=0.
var planted=false
var stop_at=INF
var look_back=0.
var held_time=0.

func reset_walk(at):
	progress=at
	pace_speed=0.
	planted=false
	stop_at=INF
	look_back=0.
	held_time=0.
	gait=0.
	brake_from=0.

func walk_route(scene,dt):
	var child=scene.hero.position.x
	if progress<=LEAVE:
		progress=maxf(progress,minf(LEAVE,scene.furthest))
		if scene.furthest<=LEAVE:return
	var mark=scene.fork.movement_mark() if done else STOP
	var room=mark-progress
	# Commit to a landing once braking. A tap must not move that landing.
	if planted:
		held_time+=dt
		var gap=previous_x-child
		var aim=smoothstep(-123.,124.,gap) if held_time>.14 else 0.
		look_back=move_toward(look_back,aim,dt*1.48)
		if room<=0. or held_time<.32 or child<progress-52. or look_back>0.:return
		planted=false
		stop_at=INF
		held_time=0.
	var cruise=clampf(178.2+(child-progress)*.44,155.,197.)
	var target=minf(mark,child+550.)
	var braking=pace_speed*pace_speed/760.
	if target-progress<=braking+4. and stop_at==INF:
		stop_at=minf(mark,maxf(target,progress+braking))
	var remaining=minf(mark,stop_at)-progress
	pace_speed=move_toward(pace_speed,minf(cruise,sqrt(760.*maxf(0.,remaining))),dt*440.)
	progress+=minf(remaining,pace_speed*dt)
	if remaining<=pace_speed*dt+.001:
		progress=minf(mark,stop_at)
		pace_speed=0.
		planted=true
		held_time=0.
		look_back=0.

var sniff=0.
var gait=0.
var previous_x=0.
var brake_from=0.
var track_ready=0
var meeting=false
var done=false
var sniffed=false
var phase=0.

func _ready():
	for key in scenery:
		queue.append("res://opening/art/"+key+".png")
	queue.append(GREETING_ATLAS)
	for clip in CLIPS:
		for i in CLIPS[clip]:queue.append(frame_path(clip,i))
	shadow.color=Color("291d226a")
	var points=PackedVector2Array()
	for i in 36:points.append(Vector2.from_angle(TAU*i/36.)*Vector2(217,14))
	shadow.polygon=points
	add_child(shadow)
	wolf.material=ShaderMaterial.new()
	wolf.material.shader=preload("wolf_act.gdshader")
	breath.actor=performance
	wolf.scale=Vector2(-.6,.6)
	add_child(wolf)
	wolf.add_child(breath)
	wolf.hide()
	shadow.hide()

func frame_path(clip,i):
	if clip in ["wolfwatch","wolfsmell","bound","gallop"]:return "res://opening/art/%s%02d.png"%[clip,i]
	return "res://valley/wolf/%s%02d.png"%[clip,i]

func _exit_tree():
	# R can restart the scene during prefetch. Release the single outstanding request.
	for path in pending:ResourceLoader.load_threaded_get(path)

func stream(scene,immediate=false):
	# Start scenery just off the doorstep; leave the wolf's clip prefetch
	# on its original threshold. Keep the same single outstanding upload.
	var start_x:=240. if track_ready<scenery.size() else 1400.
	if scene.furthest<start_x or (queue.is_empty() and pending.is_empty()):return
	for path in pending.duplicate():
		var status=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		pending.erase(path)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			cached[path]=ResourceLoader.load_threaded_get(path)
			if path==GREETING_ATLAS:wolf.material.set_shader_parameter("greeting_atlas",cached[path])
			if path.get_file().get_basename() in scenery:track_ready+=1
		else:push_error("Opening could not load "+path)
	# One outstanding upload keeps memory and frame cost bounded. The dummy
	# renderer cannot initialize multiple textures concurrently.
	if not queue.is_empty() and pending.is_empty() and (scene.furthest>=1400. or track_ready<scenery.size()):
		var path=queue.pop_front()
		if immediate or DisplayServer.get_name()=="headless":
			cached[path]=load(path)
			if path==GREETING_ATLAS:wolf.material.set_shader_parameter("greeting_atlas",cached[path])
			if path.get_file().get_basename() in scenery:track_ready+=1
		elif ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			pending.append(path)
		else:
			push_error("Opening could not request "+path)
	if not grove and track_ready==scenery.size():
		grove=EntryGrove.new()
		grove.build(cached)
		grove.update_view(scene.cam.position.x,scene.cam.position.y)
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


func update(scene,dt):
	var before=shadow.position.x
	if scene.furthest>=WAIT_X-1580.:performance.lead(scene,self,dt)
	direct(scene,dt)
	if wolf.visible:
		breath.follow(shadow.position.x-before,dt)
		if track.tick==Engine.get_physics_frames():blend_pose(track.current)

# Only the source key drives the portrait, breath mesh and planted-paw
# correction. Resolve the optional half-beats of the sniff in both poses.
func pose_paths(clip,cursor):
	var i=floori(cursor)
	var j=(i+1)%CLIPS[clip] if track.loop>0. else mini(i+1,CLIPS[clip]-1)
	var a=frame_path(clip,i)
	var b=frame_path(clip,j)
	var t=cursor-i
	if clip=="listen":
		var extra=ACT.DATA.SNIFF_BETWEEN.find(i)
		if extra>=0:
			if t>=.5:
				a=frame_path("wolfsmell",extra)
				t-=.5
			else:b=frame_path("wolfsmell",extra)
			t*=2.
	return [a,b,t]

func select_pose(clip,cursor,dt):
	var period=float(CLIPS[clip]) if clip in ["stride","gallop","idle"] else 0.
	cursor=performance.plate_index(clip,cursor,dt)
	cursor=fposmod(cursor,period) if period>0. else clampf(cursor,0.,CLIPS[clip]-1.)
	track.record(clip,cursor,period)
	var path=pose_paths(clip,cursor)[0]
	if not cached.has(path):return false
	wolf.texture=cached[path]
	return true

func blend_pose(cursor):
	var pair=pose_paths(track.lane,cursor)
	var a=cached.get(pair[0])
	var b=cached.get(pair[1])
	var phase=pair[2]
	# The physics tick can have just crossed a key. Sample that segment
	# backwards without changing the actor's already selected texture.
	if wolf.texture==b:
		b=a
		phase=1.-phase
	elif wolf.texture!=a:phase=0.
	if breath.pause.landed_plate or breath.pause.settle>0.:phase=0.
	Frames.bind_pair(wolf.material,Travel,wolf.texture,b,phase)
	if print_material:Frames.sync_shadow(wolf.material,print_material)

func _process(_dt):
	if wolf.visible and track.tick==Engine.get_physics_frames() and Engine.max_fps>Engine.physics_ticks_per_second:
		blend_pose(track.at(track.fraction()))

func direct(scene,dt):
	if grove:grove.update_view(scene.cam.position.x,scene.cam.position.y)
	var h=scene.hero
	if scene.furthest<WAIT_X-1580.:return
	if scene.morning.active:scene.morning.wolf(scene,self,dt)
	elif scene.fork.flight<0.:walk_route(scene,dt)
	if done:
		if not scene.fork.departed:scene.fork.pose(scene,self,dt)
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
	var racing=scene.morning.running and advance>=22.
	gait+=clampf(wx-WAIT_X-22.,0.,maxf(0.,dx))/((GALLOP if racing else STEP)*k)
	previous_x=wx
	var clip="stride"
	var index=gait*24.
	# Land the last stride on frame zero, the start of the authored stop.
	var remaining=STOP-progress
	if remaining<450. and brake_from==0.:brake_from=gait
	if scene.morning.active:remaining=INF
	if remaining>25. and remaining<450.:
		var finish=round(brake_from+425./(STEP*k))
		index=lerpf(brake_from,finish,(450.-remaining)/425.)*24.
	elif remaining<=25.:
		clip="brake"
		index=12.*(1.-absf(remaining)/25.)
	if advance<=0.:
		clip="wolfwatch"
		index=performance.head_turn*28.
	elif advance<22.:
		phase=0.
		clip="brake"
		index=11.-advance*12./22.
	elif remaining>=450.:
		clip="stride"
		index=gait*24.
	if racing:
		clip="gallop"
		index=gait*16.
	if planted and not meeting and advance>0.:
		clip="wolfwatch"
		index=28.*look_back
	if meeting and progress>=STOP:
		clip="talk"
		index=0
		if sniff>0. and sniff<2.:
			clip="listen"
			index=minf(47.,sniff*24.)
			sniffed=true
		elif scene.cue in [17,19] and not done:
			var start=1. if scene.cue==17 else 0.
			index=clampf((scene.cue_age-start)*24.,0.,95.)
		elif scene.cue==18:index=minf(13.,scene.cue_age*4.)
		else:
			clip="idle"
			index=int(phase*18.)%18
			phase=fmod(phase+dt/3.,1.)
	if not select_pose(clip,index,dt):return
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
