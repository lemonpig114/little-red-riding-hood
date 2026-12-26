extends SceneTree
## Real dawn entry, physical movement and encounter. No changes to scene camera.
## User arguments: baseline|final|block, movie|walk|interactive|pick|straight.
const QA := "res://../exports/dawn/grove_transition/"
var s
var h: CharacterBody2D
var c: Camera2D
var args := OS.get_cmdline_user_args()
var version := "final"
var route := "walk"
var out := ""
var errors: Array[String] = []
var movie: bool
var saw_wolf := false
var saw_entry := false
var step_max := 0.0


func _initialize() -> void:
	run.call_deferred()


func require(ok: bool, message: String) -> void:
	if not ok and not message in errors:
		errors.append(message)
		push_error(message)


func shot(name: String) -> void:
	print("GROVE_MARK ",name," ",Engine.get_frames_drawn()," ",h.position.x," ",
		c.position.x," ",c.position.y," ",c.zoom.x," ",s.time)
	if movie or DisplayServer.get_name()=="headless":
		return
	RenderingServer.force_draw()
	require(root.get_texture().get_image().save_png(out+name+".png")==OK,"saving "+name)


func motion(axis: int) -> void:
	var keep := "move_right" if axis>0 else "move_left"
	if axis==0 or axis<0:
		Input.action_release("move_right")
	if axis==0 or axis>0:
		Input.action_release("move_left")
	if axis and not Input.is_action_pressed(keep):
		Input.action_press(keep)


func key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)


func step(axis: int) -> void:
	await physics_frame
	motion(axis)
	if not saw_entry and is_instance_valid(s.stranger.grove):
		saw_entry=true
		print("GROVE_READY at player x=",h.position.x," camera x=",c.position.x)
	if h.position.x>=5600. and h.position.x<=8650.:
		require(s.stranger.grove!=null,"forest not ready before first viewpoint")
	if s.stranger.wolf.visible and h.position.x>7350. and h.position.x<8600.:
		saw_wolf=true


func to_x(x: float, axis: int, count:=3300) -> void:
	for i in count:
		if (h.position.x-x)*axis>=0:
			return
		await step(axis)
	require(false,"failed x=%.1f actual %.1f axis %d"%[x,h.position.x,axis])


func still(count: int) -> void:
	for i in count:
		await step(0)


func approach() -> void:
	var marks: Array[int] = [5800,6120,6450,6760,7020,7260,7390,7620,7810,8060,8390,8550,8670]
	var prev := c.position
	for i in 2600:
		await step(1)
		if h.position.x>5500.:
			step_max=maxf(step_max,c.position.distance_to(prev))
		prev=c.position
		if not marks.is_empty() and h.position.x>=marks[0]:
			shot("x%04d"%marks.pop_front())
		if marks.is_empty():
			break
	require(marks.is_empty(),"did not run from home to past the wolf")
	require(saw_wolf,"wolf did not enter the viewport route")
	require(step_max<10.5,"unusual camera step near grove")


func pause_and_return() -> void:
	await to_x(4670.,1)
	shot("x4670_meadow")
	await to_x(5280.,1)
	shot("x5280_meadow")
	await to_x(5500.,1)
	shot("x5500_meadow")
	await to_x(6550.,1)
	key(KEY_SHIFT,true)
	var x0 := h.position.x
	for i in 72:
		await step(1)
	var slow_delta := h.position.x-x0
	print("GROVE_SLOW ",slow_delta," shift=",Input.is_key_pressed(KEY_SHIFT))
	require(slow_delta>125. and slow_delta<190.,"Shift slow speed did not engage")
	await to_x(7036.,1)
	await still(95)
	var stop := h.position
	var settled := c.position
	shot("half_stop")
	await still(72)
	require(h.position.distance_to(stop)<.15,"actor drift when paused")
	require(c.position.distance_to(settled)<2.6,"camera did not settle")
	shot("half_hold")
	key(KEY_SHIFT,false)
	await to_x(7370.,1)
	await still(55)
	shot("deep_stop")
	await to_x(stop.x+9.5,-1)
	await still(96)
	shot("half_back")
	require(h.position.distance_to(stop)<7.,"did not return to the same slope")
	await to_x(6755.,-1)
	await still(82)
	shot("meadow_reappears")
	await to_x(stop.x-9.5,1)
	await still(96)
	shot("half_again")
	await to_x(8540.,1)
	shot("wolf_again")
	require(saw_wolf,"lost encounter on second approach")


func later() -> void:
	var shots: Array[int]=[9100,9800,10480,11419,12800,13700,14290,14560,15100,16600,17900,18870,19482]
	var hill=s.fork.hill
	var wolf=s.stranger
	var passed_flight := false
	var danced := false
	var seen_return := false
	var prompts: Array[int]=[]
	var chosen: Array[int]=[]
	var up := false
	for i in 9250:
		await step(1)
		if up:
			key(KEY_E,false)
			up=false
		var x := h.position.x
		if not shots.is_empty() and x>=shots[0]:
			shot("x%04d"%shots.pop_front())
		if s.fork.flight>=.60 and s.fork.flight<=1.04 and wolf.wolf.visible:
			passed_flight=true
			if not danced:
				shot("wolf_leaps")
				danced=true
		if hill.near>=0:
			if not hill.near in prompts:
				prompts.append(hill.near)
				shot("offer%d"%hill.near)
			if route=="pick" and x>=hill.BEDS[hill.near]-47. and not hill.near in chosen:
				chosen.append(hill.near)
				key(KEY_E,true)
				up=true
		if x>18800. and hill.wood and hill.wood.visible:
			seen_return=true
		if x>=19489. and h.is_on_floor():break
	require(passed_flight and s.fork.departed,"wolf did not traverse the fence")
	require(prompts==[0,1,2,3],"missing flower prompts")
	require(hill.picked==(4 if route=="pick" else 0),"unexpected flower count")
	require(seen_return,"shared return-grove is not visible at woodland end")
	require(h.position.x>=19489.,"did not reach the flower-hill exit")
	print("GROVE_LATE ",h.position," flowers=",hill.picked," return=",seen_return)


func run() -> void:
	for a in args:
		if a in ["baseline","final","block"]:
			version=a
		if a in ["movie","walk","interactive","pick","straight"]:
			route=a
	movie=route=="movie"
	out=ProjectSettings.globalize_path(QA+version+"/"+route+"/")
	DirAccess.make_dir_recursive_absolute(out)
	require(change_scene_to_file("res://opening/dawn.tscn")==OK,"cannot load actual scene")
	while not current_scene:
		await process_frame
	s=current_scene
	h=s.hero
	c=s.cam
	if not is_instance_valid(h) or not is_instance_valid(c):
		push_error("dawn scene did not initialize the real hero and camera")
		quit(1)
		return
	match route:
		"interactive": await pause_and_return()
		"pick","straight": await later()
		_: await approach()
	motion(0)
	key(KEY_SHIFT,false)
	print("GROVE_RESULT ",version," ",route," ",h.position," time=",s.time,
		" camera_step=",step_max," error=",errors)
	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	for i in 7:
		await process_frame
	quit(0 if errors.is_empty() else 1)

