extends Node2D

# All particles stay in the contact frame as the hero moves away.
const GOLD=Color("ffcb65")
const MILK=Color("fffce1")
const ICE=Color("d5ffff")
const RED=Color("c52d38")
const PETAL=[Vector2(0,1),Vector2(-.71,.22),Vector2(-.84,-.39),Vector2(-.44,-.92),
	Vector2(.12,-.72),Vector2(.52,-.97),Vector2(.86,-.47),Vector2(.75,.12)]
var glow:GradientTexture2D
var bits:=[]
var sign_x:=1
var strong:=false
var time:=0.

func _ready():
	glow=GradientTexture2D.new()
	glow.width=128
	glow.height=128
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1.,.5)
	glow.gradient=Gradient.new()
	glow.gradient.offsets=PackedFloat32Array([0.,.18,.49,1.])
	glow.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.75),Color(1,1,1,.19),Color.TRANSPARENT])

enum Kind { DUST, ROSE, CRYSTAL }
func start(point:Vector2,side:int,heavy:bool,broken:bool):
	position=point
	sign_x=side
	strong=heavy
	bits.clear()
	var rng=RandomNumberGenerator.new()
	rng.seed=8201+int(heavy)*1109+int(broken)*23
	var counts=[31,7,20 if broken else 16] if heavy else [16,5,0]
	for kind in counts.size():
		for i in counts[kind]:
			var petal=kind==Kind.ROSE
			var a=rng.randf_range(-2.95,.64)
			var speed=rng.randf_range(255.,817.) if heavy else rng.randf_range(162.,543.)
			var v=Vector2.from_angle(a)*speed
			v.x=sign_x*(v.x+(119. if strong else 48.))
			v.y-=57.
			var r=rng.randf_range(2.,5.) if kind==Kind.DUST else rng.randf_range(6.1,13.6)
			if kind==Kind.CRYSTAL:r*=1.26
			bits.append({
				kind=kind, velocity=v, radius=r*(.84 if not heavy else 1.),
				drag=rng.randf_range(3.3,5.6) if petal else rng.randf_range(2.0,4.2),
				spawn=rng.randf_range(.028,.104) if petal else rng.randf_range(0.,.062),
				life=rng.randf_range(.44,.89) if petal or kind==Kind.CRYSTAL else rng.randf_range(.24,.62),
				spin=rng.randf_range(-9.,9.), phase=rng.randf_range(0.,TAU)
			})
	sample(0.)

func sample(t:float):
	time=t
	visible=t<1.
	if visible:queue_redraw()

func halo(p:Vector2,size:Vector2,c:Color):
	draw_texture_rect(glow,Rect2(p-size,2.*size),false,c)

func splinter(r:float,shine:float,w:float):
	var a=Vector2(-.54*r,-r)
	var b=Vector2(.67*r,-.37*r)
	var c=Vector2(-.12*r,1.12*r)
	var d=Vector2(-.19*r,.11*r)
	draw_colored_polygon(PackedVector2Array([a,b,c]),Color(ICE,(.34+.59*shine)*w))
	draw_colored_polygon(PackedVector2Array([a,d,c]),Color("70989e",.57*w))
	draw_line(a,b,Color(MILK,w),1.6,true)
	draw_line(b,c,Color(ICE,w),1.4,true)
	draw_line(a,c,Color(GOLD,.82*w),.91,true)

func rose(r:float,shine:float,w:float):
	var shape=PackedVector2Array()
	for p in PETAL:shape.append(r*p)
	draw_colored_polygon(shape,Color(Color("822036").lerp(RED,shine),w*.94))
	draw_colored_polygon(PackedVector2Array([shape[0],shape[4],shape[5],shape[6],shape[7]]),Color("f47756",.59*w))
	draw_line(shape[4],shape[5],Color("ffd597",w),1.1,true)

func fleck(b):
	var age=time-b.spawn
	if age<=0. or age>=b.life:return
	var u=age/b.life
	var w=smoothstep(0.,.028,age)*(1.-smoothstep(.48,1.,u))
	var travel=(1.-exp(-b.drag*age))/b.drag
	var p=b.velocity*travel
	var tilt=b.phase+b.spin*age
	var shine=.5+.5*cos(tilt*2.14)
	if b.kind==Kind.DUST:
		p.y+=142.*age*age
		var c=Color(GOLD,w)
		var r=b.radius*(.58+.49*shine)
		halo(p,Vector2.ONE*r*4.9,Color(GOLD,w*.45))
		draw_line(p-b.velocity*maxf(.0,.04-.174*age),p,c,r*.83,true)
		draw_circle(p,r*.65,Color(MILK,w),true,-1.,true)
		if shine>.69:
			draw_line(p-Vector2.UP*r*2.,p+Vector2.UP*r*2.,Color(MILK,w*shine),1.56,true)
			draw_line(p-Vector2.RIGHT*r,p+Vector2.RIGHT*r,Color(MILK,w),1.15,true)
		return
	if b.kind==Kind.ROSE:
		p.y+=221.*age*age
		p.x+=24.*sin(tilt)*smoothstep(0.,.32,age)
	else:
		p.y+=431.*age*age
		halo(p,Vector2.ONE*b.radius*2.6,Color(ICE,.29*w*shine))
	draw_set_transform(p,tilt,Vector2(.22+.78*shine,1.))
	if b.kind==Kind.ROSE:rose(b.radius,shine,w)
	else:splinter(b.radius,shine,w)
	draw_set_transform(Vector2.ZERO,0.)

func _draw():
	var blow=1.-smoothstep(.017,.16 if strong else .11,time)
	if blow>0.:
		var r=135. if strong else 79.
		var c=ICE if strong else GOLD
		halo(Vector2.ZERO,Vector2(r,r*.86),Color(c,.63*blow))
		halo(Vector2.ZERO,Vector2(r*.48,r*.37),Color(MILK,.93*blow))
		var out=smoothstep(0.,.19,time)
		for i in (14 if strong else 8):
			var d=Vector2.from_angle(i*2.399+.36)
			d.x*=sign_x
			var n=d.orthogonal()
			var length=r*(.49+.19*sin(i*13.71))*(.62+out)
			if i%4==0:length*=1.82
			var a=d*length*out
			var b=d*length*(1.+out*.23)
			var mid=a.lerp(b,.18)
			var off=n*(4.5 if strong else 2.7)*blow
			draw_colored_polygon(PackedVector2Array([a,mid+off,b,mid-off]),Color(MILK,.9*blow))
			draw_line(mid,b,Color(c,blow),1.42,true)
	for b in bits:fleck(b)
