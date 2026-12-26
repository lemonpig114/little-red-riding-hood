extends Node2D

# Loose guard hairs float above the first puff of dust.
var game
var born:float
var age:=0.
var side:int
var strands:Array[Dictionary]=[]

func release(g,at:Vector2,facing:int,heavy:bool):
	game=g
	position=at
	side=facing
	born=g.time
	z_index=32
	var rng=RandomNumberGenerator.new()
	rng.seed=int(at.x*127.+at.y)
	for i in 26:
		var tuft=i%4==0
		var delay=rng.randf_range(.21,.49) if i>10 else rng.randf_range(.015,.107)
		var spread=rng.randf_range(-.5,1.)
		var kick=Vector2(298.*spread,-rng.randf_range(138.,291.))
		var offset=Vector2(rng.randf_range(-64.,134.),-rng.randf_range(8.,66.) if delay>.2 else -5.)
		if heavy:kick*=1.15
		strands.append({"phase":rng.randf_range(0.,TAU),"velocity":kick,
			"size":rng.randf_range(9.,18.) if tuft else rng.randf_range(3.,10.),
			"start":offset,"delay":delay,"duration": rng.randf_range(.55,1.02)})
	g.world.add_child(self)

func _process(_dt):
	if age==game.time-born:return
	age=game.time-born
	if age>1.55:queue_free()
	else:queue_redraw()

func _draw():
	var moon=smoothstep(.42,.75,game.daylight_loss)
	draw_set_transform(Vector2.ZERO,0.,Vector2(side,1.))
	for s in strands:
		var t:float=age-s.delay
		if t<0. or t>=s.duration:continue
		var a=1.-smoothstep(.48,1.,t/s.duration)
		var drag=5.1
		var u=(1.-exp(-t*drag))/drag
		var p=s.start+s.velocity*u
		var theta=s.phase+7.*t
		p.y=minf(-1.,p.y+117.*(t-u))
		p.x+=sin(theta)*u*58.
		var angle=theta+sin(theta*.61)
		var tangent=Vector2.from_angle(angle)*s.size
		var mid=p+tangent*.42+tangent.orthogonal()*.18
		var col=Color("f1ddbf") if int(s.phase*7.)%3 else Color("70463d")
		if s.delay>.2:col=col.lerp(Color("402a31"),.65)
		col=col.lerp(Color("acbdd3"),moon*.44)
		col.a=a*.91
		draw_colored_polygon(PackedVector2Array([p,mid,p+tangent,mid-tangent.orthogonal()*.26]),col)
