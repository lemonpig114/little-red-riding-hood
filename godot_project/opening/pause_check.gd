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
	var targets=[9750.,10200.,10242.,10365.,10600.,11410.,12020.,13010.]
	var lengths=[322,340,6,255,242,16,255,256]
	var tests={}
	var errors=[]
	var contacts={}
	var steps=0
	var blink_peak=0.
	var tail_range=Vector2.ZERO
	var previous=false
	var hold=0
	var cursor=0
	var root_position=0.
	var checked_patches=0
	Input.action_press("move_right")
	for i in 9500:
		await physics_frame
		if cursor<targets.size() and s.hero.position.x>targets[cursor] and hold==0:
			root_position=w.shadow.position.x
			hold=int(lengths[cursor])
			Input.action_release("move_right")
		if hold!=0:
			hold-=1
			if hold==0:
				cursor+=1
				Input.action_press("move_right")
		if not w.wolf.visible:
			if s.fork.departed:break
			continue
		var clip=w.breath.draw_clip
		if hold>0:
			var age=lengths[cursor]-hold
			if age>23 and clip in p.TRACK.CONTACTS:
				contacts[clip]=true
				tests[cursor]=true
				if p.settle<.999 or absf(w.shadow.position.x-root_position)>12.:
					errors.append("unsettled "+str(cursor))
				if clip in p.PATCHES:
					checked_patches+=1
					if not p.atlas:errors.append("missing atlas")
		if w.shadow.position.x>9350.:
			blink_peak=maxf(blink_peak,p.eyelid)
			tail_range.x=minf(tail_range.x,.24*sin(p.tail_time*1.72-1.45)*p.swing)
			tail_range.y=maxf(tail_range.y,.24*sin(p.tail_time*1.72-1.45)*p.swing)
		if clip.begins_with("bound") and p.eyelid>.001:errors.append("airborne eyelid override")
		if hold==0 and previous:
			steps+=1
		previous=hold>0
	Input.action_release("move_right")
	if contacts.size()<5 or cursor!=targets.size() or steps!=targets.size():errors.append("missing test poses")
	if blink_peak<.97 or tail_range.y-tail_range.x<.35:errors.append("idle accents")
	if checked_patches<10:errors.append("occluded far paw path")
	if not (w.sniffed and s.fork.passed and s.fork.departed and s.fork.line==s.fork.LAST):errors.append("story regression")
	print("Stop cases ",contacts.keys()," pauses ",tests.keys()," resumes ",steps,
		" crop ticks ",checked_patches," peak blink ",blink_peak," tail sway ",tail_range," errors ",errors)
	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	for i in 6:await process_frame
	quit(0 if errors.is_empty() else 1)