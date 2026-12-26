extends SceneTree
# Exercise the real opening scene, physics input and E event. Pass "pick" to
# collect all four or "straight" to walk past. "frames" captures in Vulkan
# with --disable-render-loop; no test-only cuts or actor repositioning.
var shots={}
var errors=[]
var out=ProjectSettings.globalize_path("res://../exports/dawn/fork/")
var args=OS.get_cmdline_user_args()
var frames="frames" in args
var pick="pick" in args

func _initialize():
	run.call_deferred()

func verify(ok,message):
	if not ok and not message in errors:
		errors.append(message)
		push_error(message)

func still(name):
	if not frames or shots.has(name):return
	shots[name]=true
	RenderingServer.force_draw()
	var img=root.get_texture().get_image()
	verify(img.save_png(out+name+".png")==OK,"save "+name)

func key(code,down):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)

func run():
	out+=("pick/" if pick else "straight/")
	DirAccess.make_dir_recursive_absolute(out)
	verify(change_scene_to_file("res://opening/dawn.tscn")==OK,"load actual scene")
	await process_frame
	while not current_scene:await process_frame
	var s=current_scene
	var h=s.hero
	var c=s.cam
	var f=s.fork
	var hill=f.hill
	var w=s.stranger
	var last=-1
	var start=0.
	var through=[]
	var in_view=0
	var overhead=0
	var voice=false
	var down=false
	var previous=c.position
	var previous_zoom=c.zoom.x
	var max_pan=0.
	var max_zoom=0.
	var old=0
	var elapsed=0.
	Input.action_press("move_right")
	var moved={}
	var birds_flew=false
	var called=false
	var saw_door=false
	for i in 10800:
		await physics_frame
		# Window focus changes clear held actions even in a scripted run.
		if not Input.is_action_pressed("move_right"):Input.action_press("move_right")
		if down:
			key(KEY_E,false)
			down=false
		if s.furthest<11500.:continue
		var x=h.position.x
		if start>0.:
			max_pan=maxf(max_pan,previous.distance_to(c.position))
			max_zoom=maxf(max_zoom,absf(previous_zoom-c.zoom.x))
		previous=c.position
		previous_zoom=c.zoom.x
		if last!=f.line:
			if last>=0:verify(s.time-start+.001>=f.STORY[last][1],"short line "+str(last))
			verify(f.line==last+1,"missing or replayed line")
			last=f.line
			start=s.time
			print(last," at ",s.time," x=",x,"   ",s.captions.text)
		if f.line in [3,6,8,9,11,13,14] and h.velocity.x>20. and (not f.line in [8,11,13] or f.age>f.STORY[f.line][1]*.5):
			moved[f.line]=true
		if f.line>=0 and (f.line<f.LAST or f.age<f.STORY[f.line][1]):
			verify(s.captions.text!=f.PICKED,"narration covered dialogue")
		if f.line in [0,2,3,4,6,8,9,11,13] and f.age>1.1:still("cue%02d"%f.line)
		if f.flight>=0. and not f.departed:
			if w.wolf.visible:
				var delta=(w.wolf.position-c.position)*c.zoom
				if absf(delta.x)<920. and absf(delta.y)<485.:in_view+=1
				if w.wolf.position.y<-202. and w.wolf.position.x>14100. and w.wolf.position.x<14450.:overhead+=1
			if f.flight>.59:still("leap")
			if f.flight>.79:still("land")
			if f.flight>1.75:still("stairs")
			if f.flight>3.5:still("escape")
		if f.flight>0. and x>14650. and elapsed==0.:
			print("Choice point ",s.time," flight ",f.flight)
			elapsed=s.time
		if hill.near>=0 and not hill.near in through:
			through.append(hill.near)
		if f.line==4 and f.age>1.95:still("glance")
		if hill.near>=0 and x>=hill.BEDS[hill.near]-47.:
			still("offer%d"%hill.near)
			if pick:
				key(KEY_E,true)
				down=true
		if hill.gather>=0 and hill.elapsed>.31:still("hand%d"%hill.gather)
		if old!=hill.picked:
			print("Picked ",hill.picked," at ",x)
			verify(hill.picked==old+1,"only one at a time")
			old=hill.picked
		if s.captions.text==f.PICKED and s.captions.modulate.a>.9:
			verify(hill.picked>0,"narration before picking")
			voice=true
			if f.voice>1.:still("bouquet")
		if f.flight>0. and not pick and x<18630.:
			verify((f.age<f.STORY[f.LAST][1] or s.captions.text=="") and not s.foot.playing,"straight route: no narration or steps")
			verify(s.birds.playing,"straight route: continuous birdsong")
		if x>15080.:still("slope")
		if x>16430.:still("meadow")
		if x>17820.:still("rise")
		if x>18700.:still("woods")
		if s.gate.flight>0.:birds_flew=true
		if "外婆？" in s.captions.text and x>26100.:called=true
		if x>=s.END-1. and h.velocity.x==0.:
			Input.action_release("move_right")
			for k in 75:
				await physics_frame
				if "竟然开着" in s.captions.text and s.captions.modulate.a>.8:saw_door=true
			still("end")
			break
	Input.action_release("move_right")
	verify(s.hero==h and s.cam==c,"same hero and camera")
	verify(max_pan<12. and max_zoom<.015,"camera discontinuity")
	print("Moving lines ",moved.keys())
	verify(moved.size()==7,"move through replies and wolf releases")
	verify(last==f.LAST and f.passed and f.departed and not w.wolf.visible,"wolf crossed, left")
	verify(in_view>96 and overhead>20,"wolf visible over fence")
	verify(through==[0,1,2,3] and hill.picked==(4 if pick else 0),"flower choices")
	verify(pick==voice,"narrator branch")
	verify(h.position.x>=s.END-1. and h.is_on_floor(),"doorstep")
	verify(birds_flew and called and saw_door,"birds, call and open door")
	print("Result ",args," x=",h.position.x," t=",s.time," choices=",through," picked=",hill.picked," narration=",voice,
		" wolf on screen=",in_view," airborne=",overhead," peak pan=",max_pan," zoom=",max_zoom," frames=",shots.size()," errors=",errors)
	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	if frames:
		for i in 4:
			await process_frame
			RenderingServer.force_draw()
	var until=Time.get_ticks_msec()+260
	while Time.get_ticks_msec()<until:
		await process_frame
		OS.delay_msec(5)
	quit(0 if errors.is_empty() else 1)
