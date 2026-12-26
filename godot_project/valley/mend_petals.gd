extends Node2D

const IVORY=Color("fffae3")
const HONEY=Color("ffc56c")
const Spring=preload("winding.gd")
var pull:=0.
var flash:=0.
var petals=[]
var motes=[]
var heart=Vector2.ZERO
var face=Vector2.ZERO
var time=0.
var glow:GradientTexture2D

func _ready():
	glow=GradientTexture2D.new()
	glow.width=128
	glow.height=128
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1.,.5)
	glow.gradient=Gradient.new()
	glow.gradient.offsets=PackedFloat32Array([0.,.21,.55,1.])
	glow.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.6),Color(1,1,1,.15),Color.TRANSPARENT])
	var rng=RandomNumberGenerator.new()
	rng.seed=17369
	for i in 26:
		petals.append({
			side= -1. if i%2 else 1.,
			born=rng.randf_range(.075,.50),
			lane=rng.randf_range(48.,194.),
			rise=rng.randf_range(157.,381.),
			size=rng.randf_range(4.5,10.8),
			phase=rng.randf_range(-PI,PI),
			speed=rng.randf_range(3.,8.)
		})
	for i in 48:
		motes.append(Vector4(rng.randf_range(-PI,PI),rng.randf_range(86.,245.),rng.randf_range(.06,.47),rng.randf_range(.6,2.)))

func present(t,p,gather,pulse,eyes):
	time=t
	heart=p
	face=eyes
	pull=gather
	flash=pulse
	queue_redraw()

func bloom(p:Vector2,size:Vector2,tint:Color):
	draw_texture_rect(glow,Rect2(p-size,size*2.),false,tint)

func glint(p:Vector2,r:float,alpha:float):
	# A subpixel star can collapse to a line at the ends of its fade.
	if r<.35:return
	bloom(p,Vector2.ONE*r*2.6,Color(HONEY,.32*alpha))
	var a=Vector2(r,0.)
	var b=Vector2(0,r*1.5)
	draw_colored_polygon(PackedVector2Array([p-a,p-.13*(a+b),p-b,p+.13*(a-b),p+a,p+.13*(a+b),p+b,p+.13*(b-a)]),Color(IVORY,alpha))

func petal(f,t):
	var u=t-f.born
	if u<=0.:return
	# Each petal is drawn into the cupped hands along a bent path. The
	# outgoing spray fans out from the same point rather than from the feet.
	var phase=f.phase+minf(u,.98)*f.speed*.72
	var reach=f.lane*(.58+.44*smoothstep(0.,.64,u))
	var p=Vector2(f.side*(reach+23.*cos(phase)),-9.-.66*u*f.rise+13.*sin(phase))
	var inward=smoothstep(.59+f.phase*.035,1.125,t)
	p=heart+(p-heart).rotated(-inward*.69)*(1.-inward)
	var fade=.85*smoothstep(0.,.25,u)*(1.-smoothstep(.83,1.11,t))
	var after=t-Spring.COMMIT
	if after>0.:
		var launch=1.-pow(1.-minf(1.,after),3.7)
		var direction=Vector2.from_angle(f.phase+f.side*(.26*launch+.34*after))
		p=heart+direction*(65.+1.07*f.lane)*launch+Vector2(0.,after*(232.*after-115.))
		phase+=after*f.side*3.7
		fade=smoothstep(0.,.092,after)*(1.-smoothstep(.215,.865,after+f.phase*.02))
	fade*=smoothstep(23.,51.,p.distance_to(face))
	if fade<.002:return
	var half_width=.17+.51*absf(cos(phase*1.86))
	var r=f.size
	bloom(p,Vector2.ONE*r*2.1,Color(IVORY,.19*fade))
	draw_set_transform(p,phase*.71+f.phase*.6,Vector2(r*half_width,r))
	var petal_shape=PackedVector2Array([Vector2(0,1),Vector2(-.66,.24),Vector2(-.79,-.39),
		Vector2(-.55,-.78),Vector2(-.18,-.91),Vector2(.11,-.78),Vector2(.36,-.91),
		Vector2(.78,-.63),Vector2(.81,-.2),Vector2(.54,.45)])
	draw_colored_polygon(petal_shape,Color(IVORY,fade*.82))
	draw_colored_polygon(PackedVector2Array([Vector2(0,1),Vector2(.11,-.78),Vector2(.68,-.16),Vector2(.43,.42)]),Color(HONEY,fade*.45))
	draw_set_transform(Vector2.ZERO,0.)

func _draw():
	var t=time
	for f in petals:petal(f,t)
	var after=clampf((t-Spring.COMMIT)/.8,0.,1.)
	var away=1.-pow(1.-after,3.)
	for i in motes.size():
		var m=motes[i]
		var life=smoothstep(m.z,1.09,t)
		var alpha=sin(PI*life)*.89 if i%3 else sin(PI*away)
		if alpha<=.002:continue
		var radius=m.y*(1.-life) if i%3 else 1.38*m.y*away
		var p=heart+Vector2.from_angle(m.x-life*.84)*radius
		alpha*=smoothstep(18.,39.,p.distance_to(face))
		if i%4==0:glint(p,2.13*m.w,alpha)
		else:
			bloom(p,Vector2.ONE*m.w*5.,Color(HONEY,alpha*.5))
			draw_circle(p,m.w,Color(IVORY,alpha),true,-1.,true)
	if pull+flash<=.001:return
	glint(heart,6.*pull+14.*flash,minf(1.,pull+flash))
	bloom(heart,Vector2(56.,4.)*(1.+flash),Color(IVORY,.24*pull+.46*flash))
	# A few short tapered streaks leave the hands, with no opaque screen flash.
	if flash>.01:
		var u=smoothstep(Spring.COMMIT,1.49,t)
		for i in 13:
			var d=Vector2.from_angle(i*2.4+.09)
			var n=d.orthogonal()
			var reach=86.+44.*sin(i*15.)
			var a=heart+d*reach*u
			var b=heart+d*reach*(.46+.75*u)
			draw_colored_polygon(PackedVector2Array([a+n*1.5,a-n*1.5,b]),Color(IVORY,.63*flash))
