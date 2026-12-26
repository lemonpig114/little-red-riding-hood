extends SceneTree
var samples=[]
var last=0

func measure():
	var now=Time.get_ticks_usec()
	if last>0:samples.append((now-last)*.001)
	last=now

func _initialize():
	run.call_deferred()

func run():
	var s=preload("dawn.tscn").instantiate()
	s.auto_test=true
	root.add_child(s)
	var frames="film" in OS.get_cmdline_user_args()
	var out=ProjectSettings.globalize_path("res://../exports/dawn/")
	DirAccess.make_dir_recursive_absolute(out+"frames")
	var land=[]
	var ridge_air=false
	var ridge_landed=false
	var tags=[1640,3500,4740,6980]
	var fast="walk" in OS.get_cmdline_user_args()
	var bench="bench" in OS.get_cmdline_user_args()
	var shared=s.hero.get_script()==preload("res://silver_stitch/fable/actor.gd")
	var clips={}
	var grip_error=0.
	var support_error=0.
	var modes={}
	var lift=Vector2.ZERO
	var rebound=0.
	var turn="turn" in OS.get_cmdline_user_args()
	var faced_left=false
	var crossed=false
	var returned=false
	var spoken=[]
	var peak_step=0.
	var pause_left=120
	var paused_at=-1
	var paused_ok=true
	var idle_frames=0
	var idle_poses={}
	var idle_stroke_low=0.
	var idle_stroke_high=0.
	var stable=true
	var peak_wolf_step=0.
	var leap_step=0.
	var point_seen=false
	var original=s.hero
	var camera=s.cam
	var grove_start=-1
	for i in (11100 if turn else 10440):
		await physics_frame
		if bench and i==120:RenderingServer.frame_post_draw.connect(measure)
		var jump=not fast and tags.size()>0 and s.hero.position.x>=tags[0]
		if jump:tags.pop_front()
		var axis=1.
		if turn and i>=300 and i<450:axis=-1. if i<370 else 0.
		if turn and not returned and s.hero.position.x>8590.:crossed=true
		if turn and crossed and not returned:
			axis=-1.
			if s.hero.position.x<8050.:returned=true
		var idle_test=turn and s.hero.position.x>=8810. and idle_frames<180
		if idle_test:
			axis=0.
			idle_frames+=1
		if turn and pause_left>0 and s.hero.position.x>=9630.:
			if paused_at==-1:paused_at=s.cue
			axis=0.
			pause_left-=1
			paused_ok=paused_ok and s.cue==paused_at
		var before=s.hero.position
		var w=s.stranger
		var old_x=w.shadow.position.x
		s.step(1./60,axis,jump)
		if old_x>0.:
			if s.fork.flight>=0.:leap_step=maxf(leap_step,absf(w.shadow.position.x-old_x))
			else:peak_wolf_step=maxf(peak_wolf_step,absf(w.shadow.position.x-old_x))
			if w.progress<=w.LEAVE:stable=stable and w.shadow.position.x==w.WAIT_X
		if idle_test:
			stable=stable and w.wolf.visible and w.performance.head_turn<.15 and w.wolf is Sprite2D
			idle_stroke_low=minf(idle_stroke_low,w.breath.stroke)
			idle_stroke_high=maxf(idle_stroke_high,w.breath.stroke)
			if w.wolf.texture:idle_poses[w.wolf.texture.resource_path]=true
		if bench and grove_start<0 and s.hero.position.x>7600.:grove_start=samples.size()
		if s.hero.position.x>8000.:peak_step=maxf(peak_step,absf(s.hero.position.x-before.x))
		if s.cue>=10 and not s.cue in spoken:
			spoken.append(s.cue)
			print("Line ",s.cue," at ",s.time," x=",s.hero.position.x)
		var bag=s.basket
		lift=lift.max(Vector2(bag.cake_lift,bag.bottle_lift))
		if bag.supported:rebound=maxf(rebound,bag.cake_lift)
		if s.hero._facing<0:faced_left=true
		clips[s.hero.anim_player.current_animation]=true
		for j in s.hero._parts.size():
			var bone=s.hero._parts[j]
			if bone in [s.hero.bone_head,s.hero.bone_arm1_upper,s.hero.bone_arm1_lower,s.hero.bone_arm2_upper,s.hero.bone_arm2_lower]:continue
			shared=shared and s.hero._parts[j].transform.is_equal_approx(s.hero._rest_pose[j])
		var grip=s.basket.to_local(s.hero.dagger_mount.global_position)*.054
		shared=shared and s.hero.skeleton_2d.visible and s.hero.sprite_hand1_fist.visible
		var across=7.*sin(s.carry.face*PI*.5)
		point_seen=point_seen or s.fork.point>=.999
		var held=s.carry.support>.999 and s.fork.point==0.
		if held:
			var second=s.basket.to_local(s.hero.dagger_mount_2.global_position)*.054
			support_error=maxf(support_error,absf(second.y+28.5))
			support_error=maxf(support_error,absf(second.x-across))
			if s.hero.is_on_floor():modes["both"]=true
			elif s.hero.velocity.y<0.:modes["jump"]=true
		elif s.carry.support<.001:modes["single"]=true
		grip_error=maxf(grip_error,absf(grip.y+30.-1.5*s.carry.support))
		grip_error=maxf(grip_error,absf(grip.x+across*s.carry.support))
		# The fourth jump now lands on the sloping path before the wolf.
		if not fast and tags.is_empty() and s.hero.position.x<7900.:
			if not s.hero.is_on_floor() and s.hero.velocity.y<0.:ridge_air=true
			if ridge_air and s.hero.is_on_floor() and absf(s.floor_at(s.hero.position.x)-s.hero.position.y)<3.:
				ridge_landed=true
		if s.hero.is_on_floor() and s.floor_at(s.hero.position.x)-s.hero.position.y>20:
			var n=roundi(s.hero.position.y)
			if not n in land:land.append(n)
		if not bench and DisplayServer.get_name()!="headless" and (i in [60,108,282,530,793,1130,1390,1760,2080] or (frames and i%2==0)):
			await RenderingServer.frame_post_draw
			var snap=root.get_texture().get_image()
			if frames and i%2==0:snap.save_jpg(out+"frames/%04d.jpg"%(i/2),.96)
			else:snap.save_png(out+"shot%d.png"%i)
	print("Dawn: ",s.hero.position," landings ",land," cue ",s.cue)
	print("Shared pose=",shared," clips=",clips.keys()," handle error=",grip_error)
	print("Carry=",modes," support error=",support_error)
	print("Cake / bottle peak in basket texels ",lift," ground peak ",rebound)
	if bench and samples.size()>0:
		RenderingServer.frame_post_draw.disconnect(measure)
		var forest=samples.slice(grove_start)
		forest.sort()
		print("Forest fps=",1000.*forest.size()/forest.reduce(func(a,b):return a+b)," p95 ms=",forest[int(forest.size()*.95)]," max ms=",forest[-1])
		samples.sort()
		print("frames=",samples.size()," mean fps=",1000.*samples.size()/samples.reduce(func(a,b):return a+b)," p95 ms=",samples[int(samples.size()*.95)])
	print("Crossing ",peak_step," return ",returned," cached ",s.stranger.cached.size()," sniff ",s.stranger.sniffed)
	var passed=s.hero.position.x>=s.END-1. and s.cue==19 and s.hero.velocity.x==0.
	passed=passed and spoken.size()==10 and s.stranger.sniffed and s.stranger.done and peak_step<5.
	passed=passed and s.stranger.grove!=null and not s.stranger.wolf.visible and s.stranger.wolf.texture!=null
	passed=passed and point_seen and s.fork.departed and s.fork.passed and s.fork.voice<0. and leap_step<12.5
	print("Fork line ",s.fork.line," point ",point_seen," leap step ",leap_step," past rail ",s.fork.passed," gone ",s.fork.departed)
	print("Wolf idle frames ",idle_frames," distinct poses ",idle_poses.size()," breathing ",idle_stroke_low," .. ",idle_stroke_high," stable ",stable," max step ",peak_wolf_step)
	passed=passed and stable and peak_wolf_step<4.
	if turn:passed=passed and returned and pause_left==0 and paused_ok and idle_frames==180 and idle_stroke_high-idle_stroke_low>.65
	passed=passed and s.hero==original and s.cam==camera
	print("Same actor/camera ",s.hero==original and s.cam==camera," pause check ",paused_ok," remaining ",pause_left)
	passed=passed and shared and grip_error<.01 and clips.has("run") and clips.has("idle")
	passed=passed and support_error<.01 and modes.has("both") and modes.has("single")
	if not fast:passed=passed and modes.has("jump")
	if not fast:passed=passed and lift.x>125. and lift.y>50. and rebound>30.
	passed=passed and lift.x<170. and lift.y<80. and s.basket.cake_lift<.1 and s.basket.bottle_lift<.1
	if turn:passed=passed and faced_left and s.hero._facing==1
	if not fast:
		print("Ridge jump landed ",ridge_landed)
		passed=passed and ridge_landed
		for level in [-117,-207,55]:passed=passed and level in land
	s.birds.stop()
	s.foot.stop()
	s.queue_free()
	# Let the audio thread release pending WAV playbacks even in fixed-fps runs.
	var until=Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<until:
		await process_frame
		OS.delay_msec(5)
	quit(0 if passed else 1)

