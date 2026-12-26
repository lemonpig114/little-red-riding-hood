extends SceneTree
# --path godot_project --fixed-fps 60 --script ../tools/quality_check.gd -- test --save-root=user://quality_check/

var settings
var capture := false
var out := ProjectSettings.globalize_path("res://../exports/quality/")
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool, label:String):
	if not ok:
		failures+=1
		push_error(label)

func sample(label:String):
	for i in 5:await process_frame
	if capture:
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		check(image.save_png(out+label+".png")==OK,"Could not save "+label)
		print(label," ",image.get_size()," hash=",hash(image.get_data()))

func toggle(low:bool):
	var cap:=Engine.max_fps
	var screen:=root.size
	settings.low_quality=low
	settings.apply_quality()
	check(cap==Engine.max_fps and screen==root.size and Engine.physics_ticks_per_second==60,"Changed cap, window or physics")

func measure(grove):
	# Use --disable-vsync without --fixed-fps. Alternate order after warm-up.
	var cap:=Engine.max_fps
	Engine.max_fps=120
	var forest:RID=grove.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(forest,true)
	for low in [false,true,true,false]:
		toggle(low)
		for i in 30:await process_frame
		var start:=Time.get_ticks_usec()
		var gpu_times:Array[float]=[]
		for i in 90:
			await process_frame
			gpu_times.append(RenderingServer.viewport_get_measured_render_time_gpu(forest))
		var elapsed:=Time.get_ticks_usec()-start
		gpu_times.sort()
		print("Bridge ", "low" if low else "high", " 90 frames, avg FPS ",snappedf(90e6/elapsed,.1),
				"  forest GPU median ms ",snappedf(gpu_times[45],.001))
	RenderingServer.viewport_set_measure_render_time(forest,false)
	Engine.max_fps=cap

func run():
	var args:=OS.get_cmdline_user_args()
	settings=root.get_node("GameSettings")
	if settings.settings_path!="user://quality_check/settings.cfg" or not "test" in args:
		push_error("Use -- test --save-root=user://quality_check/")
		quit(1)
		return
	var benchmark:bool="--measure" in args and DisplayServer.get_name()!="headless"
	capture=DisplayServer.get_name()!="headless" and not benchmark
	DirAccess.make_dir_recursive_absolute(out)
	seed(104)
	check(not settings.low_quality, "Default must be high")
	var game=preload("res://valley/valley.gd").new()
	game.opening_traveller=true
	game.opening_blade=true
	game.opening_cut=true
	root.add_child(game)
	game.load_room(1,0)
	game.hero.position=game.mobs[0].home-Vector2(425.,0.)
	game.follow(1.)
	game.camera.reset_smoothing()
	game.reset_physics_interpolation()
	var grove=game.portal.vista.grove
	var pos=game.hero.global_position
	var camera=grove.lens.transform
	var shadow=grove.sun.transform
	var size=grove.view.size
	var lamp=game.portal.lamp.view
	await sample("bridge_high")
	check(grove.view.scaling_3d_scale==1. and lamp.msaa_3d==Viewport.MSAA_4X,"Default forest or lamp detail")
	paused=true
	toggle(true)
	await sample("bridge_low")
	for vp in [grove.view,grove.fg_view]:
		check(vp.scaling_3d_scale<.8 and vp.size==size,"Forest detail or framing")
	check(lamp.msaa_3d==Viewport.MSAA_DISABLED,"Lamp multisampling")
	check(game.hero.global_position==pos and grove.lens.transform==camera and grove.sun.transform==shadow,"Changed hero, camera or time of day")
	toggle(false)
	await sample("bridge_return")
	check(grove.view.scaling_3d_scale==1. and grove.fg_view.scaling_3d_scale==1. and lamp.msaa_3d==Viewport.MSAA_4X,"High did not restore")
	paused=false
	if benchmark:await measure(grove)
	game.queue_free()
	await process_frame
	toggle(true)
	var dawn=preload("res://opening/dawn.tscn").instantiate()
	dawn.auto_test=true
	root.add_child(dawn)
	await physics_frame
	var mid=dawn.midground
	var bridge=dawn.crossing.bridge.view
	check(mid.near_vp.scaling_3d_scale<.8 and mid.far_vp.scaling_3d_scale<.8,"Low did not carry into Act I")
	check(bridge.msaa_3d==Viewport.MSAA_DISABLED,"Act I bridge multisampling")
	dawn.curtain.hide()
	dawn.travel.place(dawn,21550.,false)
	for i in 10:
		await physics_frame
		dawn.step(1./60.,0.,false)
	dawn.cam.force_update_scroll()
	await sample("opening_low")
	toggle(false)
	check(mid.near_vp.scaling_3d_scale==1. and mid.far_vp.scaling_3d_scale==1.,"Act I high detail")
	check(bridge.msaa_3d==Viewport.MSAA_2X,"Act I bridge restoration")
	await sample("opening_high")
	dawn.travel.place(dawn,dawn.END,false)
	for i in 10:
		await physics_frame
		dawn.step(1./60.,0.,false)
	dawn.bedroom.interact()
	check(dawn.bedroom.active,"Could not enter bedroom")
	for i in 150:dawn.step(1./60.,1.,false)
	await sample("curtain_high")
	toggle(true)
	await sample("curtain_low")
	toggle(false)
	dawn.queue_free()
	for i in 5:await process_frame
	print("QUALITY SCENES: ", "PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)
