extends SceneTree
var s=preload("res://bend/crossing.tscn").instantiate()
var stage=0
var time=0.
var movie=OS.get_cmdline_user_args().has("reel")
var prev=Vector3.ZERO
var total=0.

func _initialize():
	init.call_deferred()
func init():
	root.add_child(s)
	s.set_physics_process(false)
	prev=s.path.world()

func advance():
	print(stage," ",s.path.world()," ",total)
	stage+=1
	time=0.

func _physics_process(dt):
	if not s.is_inside_tree():return false
	time+=dt
	total+=dt
	if time>17:
		push_error("timeout %d at %s" % [stage,s.path.feet()])
		quit(1)
		return false
	var t=s.path.feet().x
	var side=s.path.trail
	var a=0.
	var jump=false
	match stage:
		0:
			if time>.75:a=1.
			if t>18.75:advance()
		1:
			if time>1.:s.use=true
			if s.second:advance()
		2:
			if time>.61:a=1.
			if t>-.86:advance()
		3:
			if time>.86:s.go=true
			if side and t>4.26:advance()
		4:
			a=1.
			if t>8.:advance()
		5:
			if time>.83:s.attack=true
			if s.cut>.98:advance()
		6:
			a=1.
			jump=time>4.3 and time<4.33
			if not side:advance()
		7:
			if time>.8:s.overview=true
			if time>3.55:
				if movie:quit()
				else:
					s.overview=false
					s.go=true
					advance()
		8:
			a=-1.
			if not side and time>2.:advance()
		9:
			if time>.44:
				s.reset(false)
				advance()
		10:
			a=1.
			if t>-.44:s.go=true
			if side and t>7.99:advance()
		11:
			s.attack=true
			a=1.
			jump=time<.02
			if s.cut>=0 or t>8.4:
				push_error("First act unlocked")
				quit(1)
			if time>1.61:advance()
		12:
			a=-1.
			if not side:
				print("PASS road, return, switch, brambles, loop, reverse, first act")
				quit()
	s.step(dt,a,jump)
	if stage not in [1,10] and s.path.world().distance_to(prev)>.55:
		push_error("jump %s %s" % [prev,s.path.world()])
		quit(1)
	prev=s.path.world()
	return false
