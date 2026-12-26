extends SceneTree
# A scripted input release with no spawn/camera shortcuts through the actual
# dawn.tscn, including short taps, a slope and flat-lane stops at unlike phases.
func _initialize():
	run.call_deferred()

func run():
	assert(change_scene_to_file("res://opening/dawn.tscn")==OK)
	while not current_scene:await process_frame
	var s=current_scene
	var w=s.stranger
	var p=w.breath.pause
	# Stop on both paths, drum the key while waiting and then while moving.
	var targets=[9450.,10470.,12030.,13420.]
	var distances=[]
	var errors=[]
	var cursor=0
	var tick=-1
	var from_x=0.
	var blink_peak=0.
	var tail_range=Vector2.ZERO
	var rest_x=0.
	Input.action_press("move_right")
	for i in 11600:
		await physics_frame
		if s.fork.departed:break
		if cursor>=targets.size():continue
		if tick<0 and s.hero.position.x>=targets[cursor]:
			tick=0
			from_x=w.shadow.position.x
			Input.action_release("move_right")
		if tick<0:continue
		var x=w.shadow.position.x
		if tick==310:
			rest_x=x
			distances.append(x-from_x)
			if not w.planted or x-from_x<240. or w.look_back<.8:errors.append("did not pass and look back "+str(cursor))
		if tick>=310 and tick<432:
			if absf(x-rest_x)>.1:errors.append("drifting root")
			blink_peak=maxf(blink_peak,p.eyelid)
			var sway=.24*sin(p.tail_time*1.72-1.45)*p.swing
			tail_range=Vector2(minf(tail_range.x,sway),maxf(tail_range.y,sway))
		if tick>=360 and tick<432:
			if tick%6==0:Input.action_press("move_right")
			if tick%6==2:Input.action_release("move_right")
		if tick==432:Input.action_press("move_right")
		if tick==438:
			tick=-1
			cursor+=1
		else:tick+=1
	Input.action_release("move_right")
	if cursor!=targets.size():errors.append("missing stop")
	if blink_peak<.9 or tail_range.y-tail_range.x<.35:errors.append("idle accents")
	if not (w.sniffed and s.fork.passed and s.fork.departed and s.fork.line==s.fork.LAST):errors.append("story regression")
	print("Independent walk ",distances," blink ",blink_peak," tail ",tail_range," errors ",errors)
	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	for i in 6:await process_frame
	quit(0 if errors.is_empty() else 1)