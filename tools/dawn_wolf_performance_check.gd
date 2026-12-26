extends SceneTree
## Run the actual dawn scene using actual keys. Suppress subtitles only in
## the camera inspection, not the cue clocks. Always record at normal speed.
const QA := "res://../exports/dawn/wolf_performance/"
var args := OS.get_cmdline_user_args()
var s
var h: CharacterBody2D
var w
var trace: FileAccess
var stage := "new"
var route := "normal"
var label := ""
var movie := false
var shots := {}
var seen := {}
var errors: Array[String] = []
var last_cue := -1
var last_line := -1
var showing := ""
var tick := 0
var ended := false
var prev_root := Vector2.ZERO
var max_jump := 0.0
var last_state_name := ""
var prev_nose := Vector2.ZERO
var prev_ankle := Vector2.ZERO
var prev_turn := 0.0
var prev_shown := ""
var head_peaks := {}
var all_poses := {}
var max_look_cel := 0
var muzzle_guard := INF


func _initialize() -> void:
	run.call_deferred()


func require(ok: bool, msg: String) -> void:
	if not ok and not msg in errors:
		errors.append(msg)
		push_error(msg)


func input_direction(axis: int) -> void:
	var wanted := "move_right" if axis>0 else "move_left"
	if axis<=0: Input.action_release("move_right")
	if axis>=0: Input.action_release("move_left")
	if axis!=0 and not Input.is_action_pressed(wanted):
		Input.action_press(wanted)


func key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)


func mark(tag: String) -> void:
	if shots.has(tag):return
	shots[tag]=true
	print("WOLF_MARK ",tag," ",Engine.get_frames_drawn()," ",h.position.x," ",s.time," ",showing)
	if movie or DisplayServer.get_name()=="headless" or not args.has("frames"):return
	RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	require(img.save_png(ProjectSettings.globalize_path(QA+label+"/"+tag+".png"))==OK,"capture "+tag)


func sample() -> void:
	tick+=1
	require(s.cue>=last_cue and s.fork.line>=last_line,"a dialogue cue replayed")
	if s.cue!=last_cue and s.cue>=10:mark("cue%02d"%s.cue)
	if s.fork.line!=last_line and s.fork.line>=0:mark("fork%02d"%s.fork.line)
	last_cue=s.cue
	last_line=s.fork.line
	if s.fork.passed:seen["landed"]=true
	if s.fork.departed:seen["departed"]=true
	if not w.wolf.visible:return
	var src: Texture2D = w.wolf.texture
	if w.breath.visible and w.breath.pause.last_texture:
		src=w.breath.pause.last_texture
	if src==null:return
	showing=src.resource_path.get_file().get_basename()
	var context = w.get("performance")
	var decision := ""
	var focus := Vector2.ZERO
	var head := 0.0
	var iris := Vector2.ZERO
	var jaw := 0.0
	if context:
		decision=context.event
		focus=context.focus
		head=context.head_turn
		iris=context.iris
		jaw=context.mouth
		audit_pose(context,showing)
		if decision!="":
			seen[decision]=true
		if last_state_name!=decision and decision!="":
			mark("act_"+decision)
		last_state_name=decision
	if prev_root!=Vector2.ZERO and not s.fork.departed:
		max_jump=maxf(max_jump,w.shadow.position.distance_to(prev_root))
	prev_root=w.shadow.position
	trace.store_line("%d,%.4f,%.3f,%.3f,%.3f,%.3f,%s,%s,%s,%d,%d,%.3f,%s,%.3f,%.3f,%.4f,%.3f,%.3f,%.4f"%[
		tick,s.time,h.position.x,h.position.y,w.shadow.position.x,w.shadow.position.y,
		w.wolf.texture.resource_path.get_file().get_basename(),showing,decision,s.cue,s.fork.line,s.fork.flight,
		w.breath.visible,focus.x,focus.y,head,iris.x,iris.y,jaw])
	if showing.begins_with("bound"):mark("jump")
	if w.sniff>1.0 and w.sniff<1.65:mark("basket_middle")




func audit_pose(a,c:String) -> void:
	var m:Array=a.meta()
	if m.size()<26:
		require(false,"no V6 eye/paw registration for displayed plate: "+c)
		return
	var ms:Vector2=Vector2(m[14],m[15]) if c.begins_with("bound") else a.muzzle
	var nose:Vector2=w.wolf.to_global(ms-Vector2(378,247))
	var sole:Vector2=w.wolf.to_global(Vector2(m[18],m[19])-Vector2(378,247))
	var p=w.breath.pause
	if p.settle>0. and p.TRACK.CONTACTS.has(c):
		var f=p.TRACK.CONTACTS[c][0]
		sole=w.wolf.to_global(Vector2(f[0],f[1]).lerp(Vector2(f[2],f[3]),smoothstep(0.,1.,p.settle))-Vector2(378,247))
	var seq:=prev_shown.left(prev_shown.length()-2)+">"+c.left(c.length()-2)
	var delta:=0. if prev_nose==Vector2.ZERO else nose.distance_to(prev_nose)
	if delta>float(head_peaks.get(seq,[0.])[0]):
		head_peaks[seq]=[snappedf(delta,.01),snappedf(h.position.x,.1),a.event,prev_shown,c]
	if c.begins_with("wolfwatch") and prev_shown.begins_with("wolfwatch"):
		max_look_cel=maxi(max_look_cel,absi(int(c.right(2))-int(prev_shown.right(2))))
		require(absf(a.head_turn-prev_turn)<.038,"in-place head turn jumped")
	elif c.begins_with("brake") and prev_shown.begins_with("wolfwatch"):
		require(a.head_turn<.19,"rear glance interrupted the first planted step")
	if a.event=="basket":
		muzzle_guard=minf(muzzle_guard,nose.distance_to(s.basket.to_global(Vector2(0.,-68.))))
	require(a.iris.is_finite() and a.focus.is_finite(),"non-finite projected gaze")
	all_poses[c]=true
	prev_nose=nose
	prev_ankle=sole
	prev_turn=a.head_turn
	prev_shown=c

func step(axis: int) -> void:
	await physics_frame
	input_direction(axis)
	sample()


func until_x(x:float,axis:int,count:=3200) -> void:
	for i in count:
		if (h.position.x-x)*axis>=0:return
		await step(axis)
	require(false,"did not reach "+str(x)+" from "+str(h.position.x))


func hold_frames(n:int,tag:String) -> void:
	mark(tag+"_before")
	for i in n:await step(0)
	mark(tag+"_after")


func normal() -> void:
	var xs: Array[int]=[7150,7360,7590,7810,8140,8440,8700,8890,9010,9470,9860,10780,11418,
		11780,12840,13278,13640,13908,14415,14910]
	for i in 8500:
		await step(1)
		if not xs.is_empty() and h.position.x>=xs[0]:
			mark("x%d"%xs.pop_front())
		if s.fork.departed and h.position.x>=14910.:break
	require(xs.is_empty() and seen.has("departed") and seen.has("landed") and w.sniffed,"full route did not play through")


func reversals() -> void:
	await until_x(7515.,1)
	await hold_frames(112,"listen_before_wolf")
	key(KEY_SHIFT,true)
	await until_x(8150.,1)
	await hold_frames(62,"under_slow")
	await until_x(8515.,1)
	key(KEY_SHIFT,false)
	await hold_frames(39,"pass_beneath")
	await until_x(8250.,-1)
	await hold_frames(68,"look_back")
	await until_x(8760.,1)
	await hold_frames(34,"before_first_step")
	for loc in [9130.,9497.,9690.,10027.,10260.]:
		await until_x(loc,1)
		await hold_frames(6 if loc==9690. else 57,"tap_%d"%int(loc))
	await until_x(10520.,1)
	mark("return_end")
	require(w.wolf.visible,"wolf disappeared in the return exercise")
	require(s.cue>=14,"paused route did not restore dialogue")


func run() -> void:
	if "old" in args:stage="old"
	if "reverse" in args:route="reverse"
	movie="movie" in args
	label=stage+"_"+route+("_headless" if DisplayServer.get_name()=="headless" else ("_realtime" if "realtime" in args else ""))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(QA+label))
	trace=FileAccess.open(ProjectSettings.globalize_path(QA+label+"/ticks.csv"),FileAccess.WRITE)
	if not trace:
		push_error("cannot write telemetry")
		quit(2)
		return
	trace.store_line("tick,seconds,hero_x,hero_y,wolf_x,wolf_y,requested,displayed,decision,cue,line,flight,mesh,target_x,target_y,head,iris_x,iris_y,jaw")
	require(change_scene_to_file("res://opening/dawn.tscn")==OK,"loading dawn")
	while not current_scene:await process_frame
	s=current_scene
	h=s.hero
	w=s.stranger
	if not is_instance_valid(h) or not is_instance_valid(w):
		push_error("default dawn scene failed to initialize")
		quit(2)
		return
	if not args.has("captions"):
		s.captions.hide()
	if route=="reverse":await reversals()
	else:await normal()
	input_direction(0)
	key(KEY_SHIFT,false)
	trace.close()
	if stage=="new":
		var a=w.get("performance")
		a.report()
		print("WOLF_POSE_AUDIT max_watch_cel=",max_look_cel," actual_cels=",all_poses.size()," nose_to_basket=",muzzle_guard," peaks=",head_peaks)
		if route=="normal":
			for beat in ["rear_look","look_down","greeting","weight_before_step","basket","wine_reaction","roof","checks_gap","race_invite","four_legs","looks_at_landing"]:
				require(seen.has(beat),"missing body-language beat: "+beat)
		require(max_look_cel<=2,"pre-rendered wait changed more than 2 cels per tick")
	print("WOLF_DONE ",label," t=",s.time," role=",seen," max_root_delta=",max_jump,
		" marks=",shots.size()," errors=",errors)
	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	for i in 6:await process_frame
	quit(0 if errors.is_empty() else 1)

