extends SceneTree
## Run from the original scene. No spawn overrides, camera edits or physics skips.
var options=OS.get_cmdline_user_args()
var out=ProjectSettings.globalize_path("res://../exports/dawn/ford_rework/")+options[0]+"/"
var checks=[13280,14420,15200,15770,15980,16430,16985,17450,17820,18160,18500,18800,19120,19490,19820,20150,20500,20760,21040,21200,21600,22100,22450,22600,23080,23300,23650]
var stops=[15980,16430,18550,19780,20900,21675,22580]
var fail=[]
var bench="bench" in options
var film="film" in options
var take="take" in options
var stability="stability" in options
var motion=film or take or stability or "motion" in options
var revisit="clock" in options
var keys="keys" in options
var checked_keys=0
var layers="layers" in options
var frames=[]
var last=0
var count=0
var times
func _initialize():
	run.call_deferred()

func verify(ok,note):
	if not ok and not note in fail:
		fail.append(note)
		push_error(note)

func capture(name):
	if take:
		print("SYNC ",name," frame=",Engine.get_frames_drawn()," x=",current_scene.hero.position.x," t=",current_scene.time)
		return
	RenderingServer.force_draw()
	var img=root.get_texture().get_image()
	verify(img.save_png(out+name+".png")==OK,"image "+name)

func inspect(s,tag):
	var h=s.fork.hill
	for part in s.get_children():
		if part is Sprite2D and part.texture:
			var name=part.texture.resource_path.get_file().get_basename()
			if name in ["fork_copse","fork_field","fork_drift","fork_bank","fork_lane1","fork_span","fork_abutments","east_lane","fork_afterglow"] and part.visible:
				print("  ",name," xy=",part.position," z=",part.z_index," opacity=",part.modulate.a," filter=",part.texture_filter)
				if (tag<17500 and name in ["fork_copse","fork_field","fork_drift"]) or (tag>20000 and name in ["fork_lane1","fork_span","fork_abutments","east_lane"]) or (tag==18800 and name in ["fork_bank","fork_field","fork_afterglow"]):
					part.hide()
					capture(str(tag)+"_without_"+name)
					part.show()
	if "wood" in h and h.wood and h.wood.visible:
		print("  old wood alpha=",h.wood.modulate.a)
		h.wood.hide()
		capture(str(tag)+"_without_return")
		h.wood.show()

# Compare the two finishes without a moving sun, camera, avatar or foliage.
# Load the matching offline plates *only* in this external test harness.
func compare(s):
	var dir=ProjectSettings.globalize_path("res://../exports/dawn/upper_ford/")+("study" if "study" in options else "bake")+"/plates/"
	var saved={}
	paused=true
	for part in s.get_children():
		if not part is Sprite2D or not part.texture:continue
		var name=part.texture.resource_path.get_file().get_basename()
		if name.begins_with("ford_") and FileAccess.file_exists(dir+"A_"+name+".png"):
			saved[part]=part.texture
	verify(saved.size()==6,"all six registered planes")
	var y=s.cam.position
	var x=s.hero.position
	for model in ["A","B"]:
		for part in saved:
			var name=saved[part].resource_path.get_file().get_basename()
			var img=Image.load_from_file(dir+model+"_"+name+".png")
			img.fix_alpha_edges()
			img.generate_mipmaps()
			part.texture=ImageTexture.create_from_image(img)
		await process_frame
		await process_frame
		capture("finish_"+model)
		print(model," x=",x," cam=",y," zoom=",s.cam.zoom," light=",s.crossing.air.color)
		verify(y==s.cam.position and x==s.hero.position,"same viewpoint")
	for part in saved:part.texture=saved[part]
	await process_frame
	paused=false

func sample():
	var now=Time.get_ticks_usec()
	if last!=0:frames.append((now-last)/1000.)
	last=now

func drive(d):
	for name in ["move_right","move_left"]:
		if (name=="move_right" and d>0) or (name=="move_left" and d<0):
			Input.action_press(name)
		else:Input.action_release(name)

func shift(pressed):
	if Input.is_key_pressed(KEY_SHIFT)==pressed:return
	var e=InputEventKey.new()
	e.keycode=KEY_SHIFT
	e.physical_keycode=KEY_SHIFT
	e.pressed=pressed
	Input.parse_input_event(e)

func root_sockets(s):
	# Test the actual mesh, not the expected cluster centres. UV stores
	# the invariant point around which all vertices of a blade move.
	var mesh=s.crossing.reeds.mesh
	var surface=mesh.surface_get_arrays(0)
	var roots=surface[Mesh.ARRAY_TEX_UV]
	var points=surface[Mesh.ARRAY_VERTEX]
	var wet={}
	var misses=[]
	var land=[]
	for k in s.get_children():
		if k is Sprite2D and k.texture and k.texture.resource_path.get_file() in ["ford2_west.png","ford2_east.png"]:
			land.append([k,k.texture.get_image()])
	var expected=0
	for bed in s.crossing.reeds.BEDS:expected+=bed[3]
	for i in roots.size():
		var p=roots[i]
		if p.y<240. or p in wet:continue
		wet[p]=true
		var planted=false
		for pair in land:
			var q=Vector2i(p-pair[0].position)
			var img=pair[1]
			planted=planted or (Rect2i(Vector2i.ZERO,img.get_size()).has_point(q) and img.get_pixelv(q).a>.95)
		if not planted:misses.append(p)
	verify(wet.size()==expected and misses.is_empty(),"all reeds in earth")
	print("rooted wet clumps: ",wet.size()," off bank: ",misses," total vertices: ",points.size())

func run():
	DirAccess.make_dir_recursive_absolute(out)
	if film:DirAccess.make_dir_recursive_absolute(out+"frames/")
	verify(change_scene_to_file("res://opening/dawn.tscn")==OK,"load dawn")
	await process_frame
	while not current_scene:await process_frame
	var s=current_scene
	var h=s.hero
	var c=s.cam
	if stability:root_sockets(s)
	verify(s.crossing.air.color==Color.WHITE and s.furthest<300.,"initial morning")
	if keys:
		print("fresh from launch: scene=",s.get_instance_id()," x=",h.position.x," tint=",s.crossing.air.color)
		if not take:capture("morning_fresh")
	var prev=c.position
	var z=c.zoom.x
	var peak_pan=0.
	var peak_step=0.
	var floor_error=0.
	var backwards=false
	var roof=false
	var cycle=-1
	var mark=0
	var jumping=0
	var landing=0
	var endpoint=0.
	var held_light=Color.WHITE
	var log=FileAccess.open(out+"track.csv",FileAccess.WRITE)
	log.store_line("tick,time,hero_x,hero_y,camera_x,camera_y,zoom,floor,air_r,air_g,air_b")
	drive(1)
	for n in 16700:
		await physics_frame
		var x=h.position.x
		var y=h.position.y
		if x<12500.:
			drive(1)
			continue
		peak_pan=maxf(peak_pan,c.position.distance_to(prev)) if prev.x>11900. else 0.
		if prev.x>11900.:peak_step=maxf(peak_step,absf(c.zoom.x-z))
		prev=c.position
		z=c.zoom.x
		if h.is_on_floor():floor_error=maxf(floor_error,absf(y-s.floor_at(x)))
		var light=s.crossing.air.color
		if backwards and "clock_x" in s.crossing:verify(light==held_light,"light reversed")
		if keys and not backwards and checked_keys==0 and x>14675. and s.fork.hill.near>=0:
			drive(0)
			key(KEY_E,true)
			await physics_frame
			key(KEY_E,false)
			for tick in 72:
				await physics_frame
			verify(s.fork.hill.picked==1,"one flower before R")
			if not await no_restart(s,"采花后"):return
			checked_keys+=1
			prev=c.position
			z=c.zoom.x
			drive(1)
			continue
		if keys and not backwards and checked_keys==1 and x>=21600.:
			if not await no_restart(s,"桥心"):return
			checked_keys+=1
			prev=c.position
			z=c.zoom.x
			drive(1)
			continue
		if keys and backwards and checked_keys==3 and x<=21595.:
			if not await no_restart(s,"回走桥心"):return
			checked_keys+=1
			prev=c.position
			z=c.zoom.x
			drive(-1)
			continue
		log.store_csv_line([n,s.time,x,y,c.position.x,c.position.y,z,int(h.is_on_floor()),light.r,light.g,light.b])
		if bench and x>15100. and not backwards and last==0:
			process_frame.connect(sample)
			sample()
		if not bench and not roof and s.fork.line==3 and s.fork.age>1.12:
			capture("vista")
			roof=true
		if not bench and checks.size() and x>=checks[0]:
			var tag=checks.pop_front()
			print("x",tag,": ",h.position," camera ",c.position," zoom ",z," t=",s.time)
			capture("x"+str(tag))
			if layers and tag in [15980,16430,18800,21040,23080]:inspect(s,tag)
			if "compare" in options and tag==21040:await compare(s)
		if not bench and backwards and checks.size()==0:
			if mark==0:mark=23200
			if x<=mark and mark>15000:
				capture("back"+str(mark))
				mark-=400
		if film and x>=15200 and n%2==0:
			RenderingServer.force_draw()
			verify(root.get_texture().get_image().save_jpg(out+"frames/%05d.jpg"%count,.965)==OK,"movie frame")
			count+=1
		var d=-1 if backwards else 1
		if motion and not backwards:
			if cycle==-1 and stops.size() and x>=stops[0]:
				mark=stops.pop_front()
				cycle=0
			if cycle>=0:
				cycle+=1
				d=0
				if cycle==35 or cycle==72:capture("rest%d_%d"%[mark,cycle])
				if cycle==70:print("rest ",mark," ",h.position," cam=",c.position)
				if stability and cycle==73:
					drive(0)
					var anchor=Vector2.ZERO
					for j in 162:
						await physics_frame
						if j==86:anchor=c.position
						if j in [86,158]:
							capture("still%d_%d"%[mark,j])
							print("still ",mark," ",j," hero=",h.position," camera=",c.position," zoom=",c.zoom.x," time=",s.time)
							verify(c.position.distance_to(anchor)<.018,"stable viewpoint "+str(mark))
				if cycle>=76 and cycle<132:
					d=-1 if cycle<104 else 1
					shift(true)
				else:shift(false)
				if cycle==97:
					print("Shift ",mark," vx=",h.velocity.x," key=",Input.is_key_pressed(KEY_SHIFT))
					verify(Input.is_key_pressed(KEY_SHIFT) and h.velocity.x< -90. and h.velocity.x> -154.,"slow left "+str(mark))
				if cycle==140:Input.action_press("jump")
				if cycle==141:Input.action_release("jump")
				if cycle==166:
					verify(not h.is_on_floor() and y<s.floor_at(x)-86,"jump "+str(mark))
					capture("air"+str(mark))
					jumping+=1
				if cycle==212:
					verify(h.is_on_floor(),"landing "+str(mark))
					landing+=1
					cycle=-1
		if not backwards and x>=s.END and h.velocity.x==0.:
			endpoint=s.time
			print("east end at ",x," time ",endpoint," tex MiB ",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.)
			if bench:
				process_frame.disconnect(sample)
				break
			if keys:
				verify(s.hint.text=="东岸  ·  试演至此","east end prompt")
				if not await no_restart(s,"东岸终点"):return
				checked_keys+=1
				prev=c.position
				z=c.zoom.x
			held_light=light
			backwards=true
			mark=0
			d=-1
		drive(d)
		if backwards and x<=15100.:break
	drive(0)
	log.close()
	if bench and frames.size():
		frames.sort()
		var k=frames.size()
		print("real samples=",k," mean=",frames.reduce(func(a,b):return a+b,0.)/k," p50/p95/p99/ms ",frames[int(k*.5)]," ",frames[int(k*.95)]," ",frames[int(k*.99)]," max=",frames.back())
	verify(endpoint>0. and (bench or h.position.x<=15100.),"route")
	verify(s.hero==h and c==s.cam and s.fork.departed,"same hero and camera; wolf crossed")
	verify(peak_pan<12. and peak_step<.015 and floor_error<2.1,"continuity")
	if motion:verify(jumping==7 and landing==7,"all jumps")
	if keys:verify(checked_keys==4 and s.fork.hill.picked==1,"all R checks and flower retained")
	var end_x=h.position.x
	if revisit:await last_light(s,held_light)
	print("done ",options," x=",end_x," back=",backwards," jumps=",jumping," landings=",landing," peakPan=",peak_pan," peakZoom=",peak_step," floorError=",floor_error," movieFrames=",count," failures=",fail)
	if take:print("SYNC end frame=",Engine.get_frames_drawn()," t=",s.time)
	current_scene.birds.stop()
	current_scene.foot.stop()
	unload_current_scene()
	for i in 6:await process_frame
	quit(0 if fail.is_empty() else 1)

func key(code,down,echo=false):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	e.echo=echo
	Input.parse_input_event(e)

func last_light(s,held):
	var step=0
	var seen=[]
	var route=s.spur
	var h=s.hero
	var c=s.cam
	var views=[13300,9800,6800,4800,1270,220]
	for n in 7600:
		await physics_frame
		verify(s.crossing.air.color==held,"clock changed")
		var x=h.position.x
		match step:
			0:
				drive(-1)
				if x<=14300 and route.can_enter(s):
					drive(0)
					key(KEY_E,true)
					step=1
			1:
				key(KEY_E,false)
				drive(1)
				if route.mode==route.GROVE:
					verify(route.view.get_parent().modulate==held,"night tint portal")
					capture("downstream_enter")
					step=2
			2:
				drive(1)
				if route.valley.hero.position.x>900.:
					capture("downstream_return")
					step=3
			3:
				drive(-1)
				if route.mode==route.ROAD:
					verify(s.hero==h and s.cam==c and route.seams.size()==2,"sunset detour")
					for k in route.seams:
						verify(k[0].distance_to(k[1])<.03 and k[2].distance_to(k[3])<.03,"sunset portal seam")
					capture("downstream_exit")
					step=4
			4:
				drive(-1)
				if x<=views[0]:
					var v=views.pop_front()
					capture("dusk_"+str(v))
					seen.append(v)
					if views.is_empty():break
	drive(0)
	verify(step==4 and views.size()==0,"walk home after river")
	print("dusk return ",h.position," held=",held," frames=",seen," seams=",route.seams)
	if keys:await no_restart(s,"回到家门")

func no_restart(s,label):
	drive(0)
	for i in 92:await physics_frame
	var scene_id=s.get_instance_id()
	var hero_id=s.hero.get_instance_id()
	var cam_id=s.cam.get_instance_id()
	var x=s.hero.position
	var air=s.crossing.air.color
	var line=s.fork.line
	var cue=s.cue
	var picked=s.fork.hill.picked
	var far=s.furthest
	var old=s.time
	for held in [1,88]:
		key(KEY_R,true)
		for tick in held:
			await physics_frame
			if tick in [29,51,74]:key(KEY_R,true,true) # OS repeat
			if not is_instance_valid(s) or current_scene!=s:
				key(KEY_R,false)
				push_error("R reloaded during "+label)
				quit(1)
				return false
		verify(Input.is_key_pressed(KEY_R),"R arrived "+label)
		key(KEY_R,false)
		for i in 39:await physics_frame
		verify(not Input.is_key_pressed(KEY_R),"R released "+label)
		verify(s.get_instance_id()==scene_id and s.hero.get_instance_id()==hero_id and s.cam.get_instance_id()==cam_id,"R same instances "+label)
		verify(s.hero.position.distance_to(x)<.1 and s.furthest==far and s.time>old,"R position and progress "+label)
		verify(s.crossing.air.color==air and s.fork.hill.picked==picked and s.fork.line==line and s.cue==cue,"R flower, story and dusk "+label)
		print("R no-op ",label," hold=",held," ticks, x=",s.hero.position," tint=",air," picked=",picked," line=",line," cue=",cue," scene=",scene_id," hero=",hero_id)
	return true

