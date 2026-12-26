extends Node3D
# One static draw per grouping. Extrude octagonal rails along their grain.
const INK=preload("porch_props.gdshader")
var pen=SurfaceTool.new()
var rng=RandomNumberGenerator.new()

func begin(seed_value):
	rng.seed=seed_value
	pen.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish(parent,label):
	var piece=MeshInstance3D.new()
	piece.name=label
	var mat=ShaderMaterial.new()
	mat.shader=INK
	mat.set_shader_parameter("foliage",label=="RosemaryAndRoses")
	if label=="IvyWall":
		mat.set_shader_parameter("masonry",true)
		mat.set_shader_parameter("stone",preload("res://assets/courtyard/kit.png"))
	pen.set_material(mat)
	pen.index()
	piece.mesh=pen.commit()
	parent.add_child(piece)
	pen.clear()

func triangle(a,b,c,tint:Color,axis:Vector3):
	var n=(c-a).cross(b-a).normalized()
	if n==Vector3.ZERO:return
	var side=axis.cross(n)
	pen.set_normal(n)
	pen.set_color(tint.srgb_to_linear())
	for v in [a,b,c]:
		pen.set_uv(Vector2(axis.dot(v),side.dot(v)))
		pen.add_vertex(v)

func timber(a:Vector3,b:Vector3,r:float,tone:Color,end_radius=-1.,sides=9,flat=1.0):
	var dir=(b-a).normalized()
	var x=dir.cross(Vector3.UP if absf(dir.y)<.91 else Vector3.FORWARD).normalized()
	var y=dir.cross(x)*flat
	var t=end_radius if end_radius>0. else r
	for i in sides:
		var angle=TAU*i/sides
		var p=x*cos(angle)+y*sin(angle)
		var q=x*cos(angle+TAU/sides)+y*sin(angle+TAU/sides)
		var color=tone*rng.randf_range(.91,1.06)
		color.a=1.
		triangle(a+p*r,b+p*t,b+q*t,color,dir)
		triangle(a+p*r,b+q*t,a+q*r,color,dir)
		triangle(a,a+p*r,a+q*r,tone,x)
		triangle(b,b+q*t,b+p*t,tone,x)

func build():
	begin(2247)
	var wood=Color("865038")
	var rubbed=Color("b98251")
	var dark=Color("613b32")
	for s in [-1.,1.]:
		var x=s*.405
		timber(Vector3(x,.005,-.44),Vector3(x,.55,-.34),.047,dark,.062)
		timber(Vector3(x,.012,.41),Vector3(x,.52,.31),.047,wood,.059)
		timber(Vector3(x,.51,-.34),Vector3(x,1.47,-.62),.052,wood,.048)
		timber(Vector3(x,.21,-.385),Vector3(x,.21,.365),.036,dark)
		timber(Vector3(x,.481,-.39),Vector3(x,.481,.39),.066,wood)
		var stem=Vector3(x,.513,.235)
		for pair in [[0.,.055],[.062,.036],[.11,.049],[.21,.029],[.25,.046],[.303,.043]]:
			var tip=Vector3(x,.513+pair[0],.235)
			if tip!=stem:timber(stem,tip,pair[1],wood)
			stem=tip
		var prev=Vector3(x,.854,-.44)
		for i in range(1,11):
			var next=Vector3(x,.854-.05*sin(i*.34),-.44+.087*i)
			timber(prev,next,.073,wood,-1.,10,.53)
			timber(prev+Vector3.UP*.031,next+Vector3.UP*.031,.024,rubbed,-1.,8,.35)
			prev=next
	for j in 6:
		var z=-.32+j*.128
		timber(Vector3(-.461,.558,z),Vector3(.461,.558,z),.068,wood.lerp(rubbed,.41+.2*sin(j)),-1.,8,.48)
	for j in [-2,-1,0,1,2]:
		timber(Vector3(.112*j,.556,-.33),Vector3(.133*j,1.40,-.605),.038,wood.lerp(rubbed,.22))
	timber(Vector3(-.415,.24,.369),Vector3(.415,.24,.369),.034,wood)
	for j in range(-5,5):
		var a=Vector3(.094*j,1.44-.0028*j*j,-.60)
		var b=Vector3(.094*(j+1),1.44-.0028*(j+1)*(j+1),-.60)
		timber(a,b,.064,wood,-1.,8,1.65)
		timber(a+Vector3.UP*.092,b+Vector3.UP*.092,.018,rubbed)
	for i in [-1,1]:
		timber(Vector3(.41*i,.484,.39),Vector3(.41*i,.484,.416),.021,Color("d4a065"))
	finish(self,"Bentwood")
	get_node("Bentwood").rotation.y=.83
	begin(381)
	pot(Vector3(-.825,0,.208),1.)
	pot(Vector3(-.63,0,.52),.58)
	finish(self,"RosemaryAndRoses")

func pot(origin,k):
	var clay=Color("b65a3d")
	var up=Vector3.UP*k
	var top=origin+up*.41
	timber(origin,top,k*.135,clay,k*.222,16)
	timber(top-up*.073,top,.24*k,Color("cd7751"),-1.,16)
	timber(top,top+up*.008,.207*k,Color("41292a"),-1.,16)
	for j in 23:
		var angle=2.4*j
		var offset=Vector3(cos(angle),0.,sin(angle))*k
		var p=top+offset*.105
		var tip=top+offset*rng.randf_range(.12,.32)+up*rng.randf_range(.09,.42)
		timber(p,tip,.009*k,Color("58603a"),.005*k,5)
		for i in 4:
			var leaf=p.lerp(tip,.31+i*.21)
			var direction=offset.rotated(Vector3.UP,2.4*i)+up*rng.randf_range(-.45,.67)
			timber(leaf,leaf+direction*.056,.004*k,Color("455039"),.037*k,5,.38)
			timber(leaf+direction*.056,leaf+direction*.142,.037*k,Color("889348"),.002*k,5,.38)
		if j%3==0:
			for i in 6:
				var petal=offset.rotated(Vector3.UP,i*TAU/6.)
				timber(tip,tip+petal*.055+up*.026,.021*k,Color("f0b18d"),.034*k,7)
			timber(tip,tip+up*.049,.028*k,Color("e89744"))

func woodpile():
	var stack=Node3D.new()
	begin(853)
	for row in 4:
		for i in 6-row:
			var p=Vector3((i-2.5+row*.5)*.235,.12+row*.204,rng.randf_range(.24,.38))
			var radius=rng.randf_range(.108,.128)
			var bark=Color("5a3530").lerp(Color("946343"),rng.randf())
			timber(p-Vector3.BACK*.75,p,radius,bark,-1.,10)
			var sap=Color("ad754a").lerp(Color("dfb078"),rng.randf())
			var knot=Vector3(rng.randf_range(-.018,.018),rng.randf_range(-.018,.018),0.)
			for j in 4:
				var ring=p+Vector3.BACK*.002*j+knot*j*.33
				timber(ring,ring+Vector3.BACK*.002,radius*(.84-j*.23),sap.darkened([0.,.11,.045,.33][j]),-1.,10)
			var crack=Vector3.RIGHT.rotated(Vector3.BACK,rng.randf_range(0.,TAU))
			timber(p+Vector3.BACK*.009+crack*.03,p+Vector3.BACK*.009+crack*.102,.002,Color("543628"),.007,4)
	for s in [-1.,1.]:
		timber(Vector3(.72*s,0.,0.),Vector3(.77*s,.73,0.),.044,Color("75452e"))
	finish(stack,"SplitOak")
	return stack

func terrace():
	var stones=Node3D.new()
	begin(3120)
	for row in 3:
		var x=-8.3+row*.27
		while x<15.:
			var w=rng.randf_range(.66,1.3)
			var y=-.26-row*.39+rand_shift()-.27*smoothstep(6.6,8.4,-x)
			var z=3.14+rand_shift()
			var color=Color("66544d").lerp(Color("84726b"),rng.randf())
			var front=[Vector3(x,y-.08,z),Vector3(x+.085,y,z),Vector3(x+w-.09,y,z),Vector3(x+w,y-.072,z),Vector3(x+w-.031,y-.36,z),Vector3(x+.04,y-.39,z)]
			var center=Vector3(x+w*.5,y-.19,z+.05)
			for j in 6:
				var a=front[j]
				var b=front[(j+1)%6]
				var c=b+Vector3(0,0,-.78)
				var d=a+Vector3(0,0,-.78)
				triangle(a,b,center,color,Vector3.RIGHT)
				triangle(a,d,c,color.lightened(.08),Vector3.RIGHT)
				triangle(a,c,b,color.lightened(.08),Vector3.RIGHT)
			x+=w+.015
	for i in 150:
		var x=rng.randf_range(-8.6,14.)
		var start=Vector3(x,-.27-.27*smoothstep(6.6,8.4,-x),3.25)
		var length=rng.randf_range(.08,.82)
		for j in 6:
			var p=start+Vector3(sin(j*.69+x)*.11,-j*length/6.,.006*j)
			var a=Vector3(.068*(-1 if j%2 else 1),-.03,.018)
			var ink=Color("3d472e").lerp(Color("839052"),rng.randf())
			timber(p,p+a,.012,ink,.064,5,.44)
			timber(p+a,p+a*1.85+Vector3.DOWN*.076,.064,ink,.002,5,.44)
	finish(stones,"IvyWall")
	return stones

func rand_shift():
	return rng.randf_range(-.024,.024)
