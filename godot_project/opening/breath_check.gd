extends SceneTree
# Run with --headless --fixed-fps 60 --script res://opening/breath_check.gd.
# Reproduce the real input pauses without repositioning the cast or camera.
func _initialize():
	run.call_deferred()

func run():
	var result=change_scene_to_file("res://opening/dawn.tscn")
	assert(result==OK)
	while not current_scene:await process_frame
	var s=current_scene
	var w=s.stranger
	var b=w.breath
	var tests=[9300.,10200.,12000.,13020.]
	var hold=0
	var n=0
	var samples={}
	var previous=0.
	var peak=0.
	var errors=[]
	for key in b.fields:
		var field=b.fields[key]
		for i in field.size():
			var pt=b.uv[i]*b.SIZE
			if (pt.y>=350 or pt.x<=130 or pt.x>=472) and field[i]!=Vector2.ZERO:
				errors.append(key+": unlocked muzzle, paws or rump")
				break
	Input.action_press("move_right")
	for step in 10600:
		await physics_frame
		if n<tests.size() and s.hero.position.x>tests[n] and hold==0:
			Input.action_release("move_right")
			hold=420
		if hold>0:
			hold-=1
			if hold==0:
				n+=1
				Input.action_press("move_right")
		if not w.wolf.visible:
			if s.fork.departed:break
			continue
		var clip=w.wolf.texture.resource_path.get_file().get_basename()
		var key=""
		if hold>0 and hold<386:key="pause%d"%n
		if clip in ["listen24","listen37"] and b.elapsed>.25:key=clip
		if s.fork.line==3 and b.elapsed>.25:key="roof_hold"
		if key!="":
			if not samples.has(key):samples[key]=[]
			samples[key].append(b.stroke)
		peak=maxf(peak,absf(previous-b.stroke))
		previous=b.stroke
		if b.visible!=(w.wolf.self_modulate.a==0.):errors.append("duplicate plate")
		if clip.begins_with("bound") and b.visible and s.fork.flight>.21:errors.append("airborne layer")
	Input.action_release("move_right")
	for key in ["pause0","pause1","pause2","pause3","listen24","listen37","roof_hold"]:
		var data=samples.get(key,[])
		if data.size()<100 or data.max()-data.min()<.8:
			errors.append("no full breath "+key)
		else:print(key," ticks=",data.size()," stroke=",data.min()," .. ",data.max())
	if peak>.13 or not (w.sniffed and s.fork.passed and s.fork.departed):errors.append("transition or route")
	print("V6 plate count ",b.fields.size()," peak stroke delta ",peak," errors ",errors)
	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	for i in 6:await process_frame
	quit(0 if errors.is_empty() else 1)
