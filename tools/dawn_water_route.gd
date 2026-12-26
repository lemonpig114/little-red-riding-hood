extends SceneTree
## External Vulkan QA for the *real* act I, including the four flowers with E.
## No player forcing, teleport, modified camera, hidden triggers or play-time hooks.
var args=OS.get_cmdline_user_args()
var out=ProjectSettings.globalize_path("res://../exports/dawn/ford_rework/")+args[0]+"/"
var film="take" in args
var failure=[]
var picks="pick" in args
var capture_mask="samples" in args
var fast_intro="fast_intro" in args and film
var s
var actor
var cam
var start_film=0
var frames=[]
var paused_settle=180

func _initialize():
	route.call_deferred()

func check(ok,note):
	if not ok and not note in failure:
		failure.append(note)
		push_error(note)

func steer(d):
	if d>0:Input.action_press("move_right")
	else:Input.action_release("move_right")
	if d<0:Input.action_press("move_left")
	else:Input.action_release("move_left")

func key(k,pressed):
	var e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=pressed
	Input.parse_input_event(e)

func wait_frames(n):
	for j in n:await physics_frame

func status(name):
	var line=[name,Engine.get_frames_drawn(),s.time,actor.position.x,actor.position.y,cam.position.x,cam.position.y,cam.zoom.x,s.fork.hill.picked]
	print("SYNC ",name," frame=",line[1]," time=",line[2]," hero=",actor.position," cam=",cam.position," zoom=",cam.zoom.x," flowers=",line.back())
	frames.append(line)

func frame(name):
	if not film:
		RenderingServer.force_draw()
		check(root.get_texture().get_image().save_png(out+name+".png")==OK,"save "+name)

func world(x,y):
	return root.get_canvas_transform()*Vector2(x,y)

func walk_to(x,slow=false):
	if absf(s.hero.position.x-x)<3.:
		return
	var dir=1 if actor.position.x<x else -1
	steer(dir)
	key(KEY_SHIFT,slow)
	var n=0
	while (x-actor.position.x)*dir>0. and n<11190:
		await physics_frame
		n+=1
		if n%8==0:
			steer(dir)
		if s.fork.locked(s):
			steer(dir)
	check((x-actor.position.x)*dir<8.,"reached %.1f"%x)
	steer(0)
	key(KEY_SHIFT,false)

func rest(name,ticks):
	# A full 12-second stop follows a short natural camera settle. Constant
	# drive(0) is all the external script does to the hero and camera.
	steer(0)
	await wait_frames(paused_settle)
	var at=cam.position
	var z=cam.zoom
	var p=actor.position
	var flush=FileAccess.open(out+name+".csv",FileAccess.WRITE)
	flush.store_line("frame,time,hero_x,hero_y,camera_x,camera_y,zoom,stone_x,stone_y,cobble_x,cobble_y,display_frame")
	status(name+"_start")
	if capture_mask and not film:
		s.crossing.current.set_shader_parameter("debug_mode",2)
		frame(name+"_dry")
		s.crossing.current.set_shader_parameter("debug_mode",0)
	for i in ticks:
		await physics_frame
		if i%11==0:
			check(cam.position.distance_to(at)<.027 and cam.zoom.distance_to(z)<.0001,"held camera "+name)
			check(actor.position.distance_to(p)<.015 and actor.is_on_floor(),"held actor "+name)
			var a=world(22146.36,376.95)
			var b=world(22178.08,418.92)
			flush.store_csv_line([i,s.time,actor.position.x,actor.position.y,cam.position.x,cam.position.y,cam.zoom.x,a.x,a.y,b.x,b.y,Engine.get_frames_drawn()])
			if capture_mask and not film and name=="shoal":
				frame(name+"_%04d"%i)
				s.crossing.current.set_shader_parameter("debug_mode",1)
				frame(name+"_mask%04d"%i)
				s.crossing.current.set_shader_parameter("debug_mode",0)
			if i==0:frame(name+"_clean")
	status(name+"_end")
	flush.close()

func expose(label):
	status(label)
	frame(label)
	if film:return
	var found=[]
	for n in s.get_children():
		if not n is Sprite2D or not n.texture:continue
		var tex=n.texture.resource_path.get_file().get_basename()
		if tex in ["ford2_rail","ford2_reveal","ford2_span"]:
			if n.visible:
				found.append(n)
				n.visible=false
	frame(label+"_open")
	for n in found:n.visible=true

func route():
	DirAccess.make_dir_recursive_absolute(out)
	check(change_scene_to_file("res://opening/dawn.tscn")==OK,"real scene")
	await process_frame
	while not current_scene:await process_frame
	s=current_scene
	actor=s.hero
	cam=s.cam
	verify_controls()
	var max_steps=Engine.max_physics_steps_per_frame
	if fast_intro:
		# Untaken pre-roll only: four times as many *identical* 1/60-s
		# physics steps per recorded frame. No hero or camera relocation.
		Engine.max_physics_steps_per_frame=24
		Engine.physics_ticks_per_second=240
		Engine.time_scale=4.
		print("preroll only, dt=1/60")
	for flower_x in [14745.,15765.,16980.,18016.] if picks else []:
		await walk_to(flower_x)
		check(s.fork.hill.near>=0,"flower in reach")
		key(KEY_E,true)
		await physics_frame
		key(KEY_E,false)
		await wait_frames(71)
	check(s.fork.hill.picked==(4 if picks else 0),"four flowers or straight")
	await walk_to(20250.)
	if fast_intro:
		Engine.time_scale=1.
		Engine.physics_ticks_per_second=60
		Engine.max_physics_steps_per_frame=max_steps
		await wait_frames(24)
		print("realtime rate restored before RAW edit start")
	status("edit_start")
	start_film=Engine.get_frames_drawn()
	await walk_to(20950.,true)
	expose("west")
	await walk_to(21615.)
	expose("bridge")
	await rest("centre",735)
	await walk_to(22058.)
	expose("east")
	await rest("shoal",626)
	await walk_to(22534.,true)
	await walk_to(22410.,true)
	await walk_to(22560.,true)
	Input.action_press("jump")
	steer(1)
	await physics_frame
	Input.action_release("jump")
	await wait_frames(20)
	check(not actor.is_on_floor() and actor.position.y<s.floor_at(actor.position.x)-50.,"east jump")
	expose("east_jump")
	await wait_frames(52)
	check(actor.is_on_floor(),"east landing")
	steer(0)
	await walk_to(23650.)
	await wait_frames(10)
	check(actor.position.x==s.END and not "重演" in s.hint.text,"endpoint still playable")
	status("east_end")
	var old=s.crossing.air.color
	await walk_to(21640.,false)
	await wait_frames(120)
	check(actor==s.hero and cam==s.cam and current_scene==s,"same actor scene camera")
	check(s.crossing.air.color==old,"no day reversal")
	check(s.fork.hill.picked==(4 if picks else 0),"preserved flowers")
	expose("return")
	await wait_frames(111)
	status("edit_end")
	var report=FileAccess.open(out+"frames.json",FileAccess.WRITE)
	report.store_line(JSON.stringify(frames,"  "))
	report.close()
	print("DONE route four=",s.fork.hill.picked," x=",actor.position," failures=",failure)
	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	await wait_frames(4)
	quit(0 if failure.is_empty() else 1)

func verify_controls():
	check(s.crossing.air.color==Color.WHITE,"new launch morning")

