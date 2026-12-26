extends SceneTree
# Rehearse the full east-meadow route with the mainline puppet and camera.
# --headless --script ../tools/whiteflower_east_check.gd -- routes
# --resolution 1280x720 --fixed-fps 60 --script ../tools/whiteflower_east_check.gd -- survey tag
const OUT = "res://../exports/valley/whiteflower_east/"
const DT = 1. / 60.
const ROCKS = [Vector2(14100, -970), Vector2(14610, -1139),
		Vector2(15175, -928), Vector2(15690, -745)]
var stage
var v
var h
var folder := ""
var errors := 0

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size()==2 and args[0]=="survey" and args[1].is_valid_identifier() and DisplayServer.get_name()!="headless":
		folder=ProjectSettings.globalize_path(OUT+args[1]+"/")
		DirAccess.make_dir_recursive_absolute(folder)
	elif args.size()!=1 or args[0]!="routes":
		quit(2)
		return
	run.call_deferred()

func check(test:bool,msg:String):
	if not test:
		errors+=1
		push_error(msg)

func seat(point:Vector2, face:int=1):
	h.position=point-Vector2(0,2)
	h.velocity=Vector2.ZERO
	h._set_facing(face)
	v.camera.position=h.position+Vector2(face*168,-296)
	v.follow(1.)
	v.camera.reset_smoothing()
	for i in range(10):
		await physics_frame
		if folder.is_empty():v.step(DT,0.,false,false,false,false,false,false)

func shot(x:int, top:float, tag:String, face:int=1):
	var y:float=top if top!=0 else v.Portal.pass_y(x)
	await seat(Vector2(x,y),face)
	check(h.is_on_floor() and absf(h.position.y-y)<4.5, "floor mismatch at "+tag+" "+str(h.position))
	var g = v.portal.vista.grove
	var p:Vector2=h.position
	var screen:Vector2=g.lens.unproject_position(Vector3(p.x*.01,-p.y*.01,0))
	var err:float=(g.position+(screen-Vector2(g.view.size)*.5)*g.scale).distance_to(p)
	check(err<.11, "registration mismatch at "+tag)
	var start:int=Time.get_ticks_usec()
	for j in range(24):await process_frame
	var ms:float=(Time.get_ticks_usec()-start)/24000.
	var draws=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var polys=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var written=img.save_jpg(folder+tag+".jpg",.94)
	check(written==OK, "error writing "+tag)
	print("SHOT ",tag, " hero=", h.position, " camera=", v.camera.position, " r=",v.room,
			" reg_px=",snappedf(err,.001), " ms=",snappedf(ms,.01), " draws=",draws," polys=",polys)

func walk(p:Vector2, target:float):
	var sign_x=signf(target-p.x)
	await seat(p,int(sign_x))
	var max_dy:=0.
	var max_glitch:=0.
	var last_cam:Vector2=v.camera.position
	for i in range(1200):
		await physics_frame
		v.step(DT,sign_x,false,false,false,false,false,false)
		max_glitch=maxf(max_glitch,v.camera.position.distance_to(last_cam))
		last_cam=v.camera.position
		max_dy=maxf(max_dy,absf(h.position.y-v.Portal.pass_y(h.position.x)))
		if (h.position.x-target)*sign_x>=0.:
			break
	print("LOW PATH target=",target," pos=",h.position," ground_err=",max_dy," camera_step=",max_glitch)
	check((h.position.x-target)*sign_x>=0. and max_dy<5. and max_glitch<45.,
			"Low path verification failed at "+str(h.position))

func leap_to(idx:int):
	var goal:Vector2=ROCKS[idx]
	var sx:float=signf(goal.x-h.position.x)
	var span:float=505. if (idx in [1,2] and absf(goal.x-h.position.x)>480.) else 376.
	var takeoff:float=goal.x-sx*span
	var jumped:=false
	var air:=false
	var active:=false
	for i in range(130):
		await physics_frame
		var jump:bool=not jumped and (h.position.x-takeoff)*sx>=0. and h.is_on_floor()
		jumped=jumped or jump
		var axis:float=sx if (goal.x-h.position.x)*sx>18. else 0.
		v.step(DT,axis,jump,false,false,false,false,false)
		if jumped and not h.is_on_floor():air=true
		if v.ledge and v.ledge.is_active():active=true
		if air and h.is_on_floor() and (not v.ledge or not v.ledge.is_active()):break
	var landing=v.portal.support(h)
	var y_tol:float=85.0 if idx in [1,2] else 4.5
	var found:bool=landing in v.portal.boulders and absf(h.position.y-goal.y)<y_tol
	print("HIGH PATH ",idx," jumped=",jumped," climb=",active," pos=",h.position," passed=",found)
	check(found,"missed "+str(goal))
	return found

func route():
	await walk(Vector2(10750,v.Portal.pass_y(10750)),16040.)
	await walk(Vector2(16040,v.Portal.pass_y(16040)),10750.)
	for sx in [1,-1]:
		var x:float=13640. if sx>0 else 16095.
		await seat(Vector2(x,v.Portal.pass_y(x)),sx)
		for i in range(4):
			var index=i if sx>0 else 3-i
			if not (await leap_to(index)):
				await seat(ROCKS[index],sx)
	# Every platform can be dropped through back to the path.
	for point in ROCKS:
		await seat(point)
		for i in range(90):
			await physics_frame
			v.step(DT,0.,i==0,false,false,false,false,false,i<4)
			if i>2 and h.is_on_floor():break
		var ok:bool=absf(h.position.y-v.Portal.pass_y(h.position.x))<4.5 and h.is_on_floor()
		print("DROP ",point.x," pos=",h.position," passed=",ok)
		check(ok,"stuck on platform at "+str(point.x))

func run():
	change_scene_to_file("res://opening/dawn.tscn")
	while not current_scene:await process_frame
	stage=current_scene
	stage.morning.active=true
	stage.morning.drawn=true
	stage.spur.cut=true
	stage.spur.restore_grove(stage,2,1,Vector2(10750,-527),1)
	stage.curtain.hide()
	v=stage.spur.valley
	h=v.hero
	if folder.is_empty():
		stage.set_physics_process(false)
		v.set_physics_process(false)
		await route()
	else:
		for x in [9450,10700,11480,12050,12510,12980,13450,13860,14300,14870,15420,15880]:
			await shot(x,0.,str(x))
		for point in ROCKS:
			await shot(int(point.x),point.y,"top_"+str(int(point.x)))
		await shot(13720,0.,"west_ridge",-1)
		await shot(12680,0.,"west_meadow",-1)
	print("WHITEFLOWER_EAST errors=",errors)
	stage=null
	v=null
	h=null
	unload_current_scene()
	for i in range(6):await process_frame
	quit(3 if errors>0 else 0)
