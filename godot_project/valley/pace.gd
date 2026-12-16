extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	if not "test" in OS.get_cmdline_user_args():quit(1);return
	var s=preload("valley.tscn").instantiate()
	root.add_child(s)
	await measure(s,"entrance",220,[])
	for jumps in [[1750,2110,3500],[2820,3330,3760]]:
		s.state.cut=true
		s.load_room(0)
		s.hero.position=Vector2(1620,-3)
		await measure(s,str(jumps[0]),475,jumps)
	quit()

func measure(s,section,frames,jumps):
	var sample=[]
	var calls=[]
	var t=Time.get_ticks_usec()
	for i in frames:
		var leap=not jumps.is_empty() and s.hero.position.x>=jumps.front() and s.hero.is_on_floor()
		if leap:jumps.pop_front()
		s.step(1./60,1,leap,false,false,false,false,false)
		await process_frame
		var now=Time.get_ticks_usec()
		if i>=40:
			sample.append((now-t)*.001)
			calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		t=now
	sample.sort()
	calls.sort()
	var mid=floori(sample.size()*.5)
	print(section," ms median ",sample[mid]," p95 ",sample[floori(sample.size()*.95)]," calls ",calls[mid]," ",RenderingServer.get_video_adapter_name()," end ",s.hero.position)

