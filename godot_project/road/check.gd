extends SceneTree
var s=preload("res://road/road.tscn").instantiate()
var ticks=0
var state=0
var dt=1./60.
var hold=0
var shots=OS.get_cmdline_user_args().has("shots")
var captured={}

func _initialize():
	start.call_deferred()

func start():
	root.add_child(s)
	s.set_physics_process(false)

func shot(label):
	if not shots or captured.has(label):return
	captured[label]=true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../exports/road/"+label+".png"))

func advance():
	print(state,"  ",s.path.feet())
	state+=1
	hold=0

func _process(_delta):
	if not s.is_inside_tree():return false
	if OS.get_cmdline_user_args().has("survey"):
		var frames=[[-16,4.9,"village"],[-11.48,5.1,"bridge"],[-3,0,"arch"],[14,5.95,"home"],[9,-.85,"dusk"],[-11.48,5.1,"overview"],[-6,1.7,"roots"]]
		var j=int(ticks/5)
		if j>=frames.size():quit();return false
		var f=frames[j]
		s.clock=8.
		s.chase=0. if j==1 or j==5 else 8.
		s.cut=3. if j==4 else -1.
		s.overview=j==5
		s.path.girl.position=Vector2(f[0],-f[1])/s.Q.UNIT
		s.path.girl.perform(dt)
		s.path.track()
		s.show_world(0.)
		if ticks%5==4:shot(f[2])
		ticks+=1
		return false
	return false

func _physics_process(delta):
	if not s.is_inside_tree() or OS.get_cmdline_user_args().has("survey"):return false
	dt=delta
	ticks+=1
	hold+=1
	var p=s.path.feet()
	var floor_now=s.path.girl.is_on_floor()
	if hold>1000:
		print("FAIL ",state," ",p," ",s.path.girl.velocity)
		quit(1)
		return false
	var axis=0.
	var jump=false
	var drop=false
	match state:
		0:
			axis=1.
			if p.x> -17:shot("village")
			if p.x> -8:shot("bridge")
			if p.x>14.8:advance()
		1:
			if hold==30:shot("home")
			if hold>36:s.use=true
			if s.second:advance()
		2:
			axis=1.
			if p.x> -8.5:advance()
		3:
			if hold>16:
				jump=true
				drop=true
				advance()
		4:
			if p.y<4 and floor_now:advance()
		5:
			axis=1.
			if p.x> -5.6 and p.y<2. and floor_now:advance()
		6:
			axis=1.
			if p.x> -2. and hold<120:jump=hold==95
			if hold>170 and floor_now:
				shot("arch")
				if p.x> -1.4:quit(1)
				advance()
		7:
			axis=-1.
			if p.x< -5.2 and floor_now:jump=true;advance()
		8:
			if floor_now and hold>5 and p.y>1.6:jump=true;advance()
		9:
			axis=-1. if p.x> -8.1 else 0.
			if floor_now and hold>5 and p.y>3.3:jump=true;advance()
		10:
			if floor_now and hold>5 and p.y>5:
				s.reset(false)
				advance()
		11:
			axis=1. if p.x< -8.3 else 0.
			if p.x>= -8.3 and floor_now:
				jump=true
				drop=true
				advance()
		12:
			axis=1.
			if p.x> -1.5 and p.y<.1:
				s.attack=true
				advance()
		13:
			if hold==26:
				if s.cut>=0.:quit(1)
				s.reset(true)
				advance()
		14:
			axis=1. if p.x< -8.3 else 0.
			if p.x>= -8.3 and floor_now:
				jump=true
				drop=true
				advance()
		15:
			axis=1.
			if p.x> -1.5 and p.y<.1:
				s.attack=true
				advance()
		16:
			if s.cut>.85:advance()
		17:
			axis=1.
			if p.x>9:shot("dusk")
			if p.x>13:
				s.overview=true
				advance()
		18:
			if hold==100:shot("overview")
			if hold>106:
				s.overview=false
				axis=-1.
				if p.x<12.65:jump=true;advance()
		19:
			if hold>6 and floor_now and p.y>1.1:
				jump=true
				advance()
		20:
			axis=1. if p.x<15.7 else 0.
			if floor_now and s.hollow(p)==1:
				s.use=true
				advance()
		21:
			if floor_now and s.hollow(p)==-1:
				s.use=true
				advance()
		22:
			if floor_now and s.hollow(p)==1:
				s.reset(true)
				advance()
		23:
			axis=1.
			if s.at_house(p):
				s.use=true
				advance()
		24:
			if s.second and p.x< -13 and s.cut<0. and not s.linked:
				print("PASS")
				quit()
	s.step(dt,axis,jump,false,drop)
	return false
