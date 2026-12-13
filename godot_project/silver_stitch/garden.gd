extends Node3D

# Authored in metres. Batch the painted faces by motion, not by prop.
const PAINT = preload("res://silver_stitch/paint.gdshader")
const SKY = preload("res://silver_stitch/evening.gdshader")
var rng := RandomNumberGenerator.new()
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var breeze := PackedVector2Array()
var material := ShaderMaterial.new()
var briar: MeshInstance3D
var snag: MeshInstance3D
var butterfly=Node3D.new()

func r(a:float,b:float)->float:
	return rng.randf_range(a,b)

func tri(a:Vector3,b:Vector3,c:Vector3,col:Color,air:=0.0)->void:
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	colors.append(col)
	colors.append(col)
	colors.append(col)
	breeze.append(Vector2.ZERO)
	breeze.append(Vector2(air*.5,0))
	breeze.append(Vector2(air,0))

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,t:Color)->void:
	tri(a,b,c,t)
	tri(a,c,d,t)

func bake(label:String)->MeshInstance3D:
	var pack := []
	pack.resize(Mesh.ARRAY_MAX)
	pack[Mesh.ARRAY_VERTEX] = vertices
	pack[Mesh.ARRAY_COLOR] = colors
	pack[Mesh.ARRAY_TEX_UV] = breeze
	var batch := ArrayMesh.new()
	batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,pack)
	var piece := MeshInstance3D.new()
	piece.name=label
	piece.mesh=batch
	piece.material_override=material
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	vertices.clear()
	colors.clear()
	breeze.clear()
	return piece

# Tapered irregular wooden sections. Paint each side separately.
func rod(a:Vector3,b:Vector3,base:float,tip:float,t:Color,n:=6)->void:
	var axis=(b-a).normalized()
	var u=axis.cross(Vector3.FORWARD if abs(axis.z)<.95 else Vector3.RIGHT).normalized()
	var v=u.cross(axis)
	var d=u
	for i in n:
		var ph=TAU*(i+1)/n
		var e=u*cos(ph)+v*sin(ph)
		var light=clampf((d+e).dot(Vector3(-.36,.42,.20)),-.26,.48)
		var shade=t*(.90+r(-.06,.04)+light)
		quad(a+d*base,a+e*base,b+e*tip,b+d*tip,shade)
		d=e

func plank(a:Vector3,b:Vector3,width:float,c:Color)->void:
	rod(a,b,width,width*.97,c,5)

func box(p:Vector3,w:float,h:float,depth:float,t:Color)->void:
	var x=Vector3.RIGHT*w
	var y=Vector3.UP*h
	var z=Vector3.BACK*depth
	p-=(x+z)*.5
	quad(p,p+x,p+x+y,p+y,t*.78)
	quad(p+z,p+x+z,p+x+y+z,p+y+z,t)
	quad(p,p+y,p+y+z,p+z,t*1.09)
	quad(p+x,p+x+y,p+x+y+z,p+x+z,t*.62)
	quad(p+y,p+x+y,p+x+y+z,p+y+z,t*1.15)

func daisy(p:Vector3,h:float,t:Color)->void:
	var q=p+Vector3(r(-.085,.085),h,0)
	tri(p-Vector3(.005,0,0),p+Vector3(.005,0,0),q,Color("827940"))
	var rad=minf(.043,h*.108)
	var slant=.75+.22*sin(p.x*21.)
	for i in 9:
		var a=i*TAU/9+p.x
		var dir=Vector3(cos(a),sin(a)*slant,.1)*rad
		var s=Vector3(-sin(a),cos(a)*slant,0)*rad
		var petal=t*(.93+.14*sin(a))
		quad(q,q+dir*.74+s*.24,q+dir,q+dir*.74-s*.24,petal)
		tri(q+dir*.74+s*.24,q+dir*.92+s*.18,q+dir,petal)
		tri(q+dir*.74-s*.24,q+dir*.92-s*.18,q+dir,petal)
		tri(q+Vector3.BACK*.004,q+dir*.32,q+(dir+s)*.27,Color("e59434"))

func field(z:float,count:int,near:bool)->void:
	for i in count:
		var x=r(-10,10)
		var p=Vector3(x,-.025,z+r(-.22,.22))
		var night=x>r(-.85,.6)
		var h=r(.055,.32)*(.4+absf(sin(x*1.9+z)))
		if near: h*=.42
		if z>1.35 and x>-2.45 and x<1.: h*=.46
		var t=Color("48576b") if night else Color("938449")
		if z>1.35: t=Color("222434")
		t*=r(.5,1.32)
		for j in 3:
			var a=Vector3(r(-.065,.065),0,r(-.09,.09))
			var f=Vector3(r(-.11,.11),h*r(.63,1.1),r(-.06,.06))
			tri(p+a,p+a+Vector3(r(.012,.044),0,.012),p+a+f,t,.016)
		if i%7==0 and h>.12:
			daisy(p,h*1.55,Color("b5b4ef") if night else Color("fff4d7"))

func pine(p:Vector3,h:float,t:Color)->void:
	p.y=minf(p.y,-.04)
	rod(p,p+Vector3.UP*h,.022*h,.001,t,4)
	for i in 6:
		var q=p+Vector3.UP*h*(.13+i*.135)
		var rad=h*(.164-.016*i)
		for j in 9:
			var ang=TAU*j/9
			var a=q+Vector3(cos(ang),r(-.55,.15),sin(ang))*rad
			var b=q+Vector3(cos(ang+.94),r(-.55,.15),sin(ang+.94))*rad
			var top=q+Vector3.UP*rad*1.8
			var shade=t*r(.7,1.13)
			tri(a,b,top,shade)
			var twig=a.lerp(b,.6)
			tri(a.lerp(top,.36),twig+(twig-q)*.19-Vector3.UP*rad*.24,b.lerp(top,.38),shade*.84)

func house(p:Vector3,s:float,tower:=false)->void:
	var h=s*(2.7 if tower else .91)
	var c=Color("393957") if tower else Color("a26b4b")
	var ivory=Color("676085") if tower else Color("ffe2ac")
	box(p,s,h,s*.88,ivory)
	var y=p+Vector3.UP*h
	if tower:
		box(y-Vector3.UP*.1,s*1.16,.17,s,c)
		rod(y,y+Vector3.UP*s*1.32,s*.8,.015,c,8)
		for sign_x in [-1,1]:
			var corner=y+Vector3(sign_x*.46*s,0,.4*s)
			rod(corner,corner+Vector3.UP*.58*s,.13*s,.0,c)
		plank(y,y+Vector3.UP*1.54*s,.018,c)
		var crossbar=y+Vector3.UP*1.44*s
		plank(crossbar-Vector3.RIGHT*.11,crossbar+Vector3.RIGHT*.11,.015,c)
		var dial=y+Vector3(0,-1.01,.455)*s
		box(y-Vector3.UP*.61*s,s*1.06,.06,s*.94,c)
		box(y-Vector3.UP*1.43*s,s*1.09,.085,s*.98,c)
		for i in 36:
			var a=Vector3(cos(i*TAU/36),sin(i*TAU/36),0)*s
			var b=a.rotated(Vector3.BACK,TAU/36)
			tri(dial,dial+a*.296,dial+b*.296,Color("ffcd81"))
			quad(dial+a*.296,dial+b*.296,dial+b*.35,dial+a*.35,Color("352a4d"))
			if i%3==0:tri(dial+a*.27,dial+b*.27,dial+a*.212+Vector3.BACK*.01,c)
		dial.z+=.021
		plank(dial,dial+Vector3.DOWN*s*.24,.022,c)
		plank(dial,dial+Vector3(.058,-.16,0)*s,.025,c)
	else:
		var apex=y+Vector3.UP*s*.72
		var ridge=Vector3.FORWARD*s*.57
		tri(y+Vector3(-.5,0,.43)*s,y+Vector3(.5,0,.43)*s,apex+Vector3.BACK*.43*s,ivory)
		for f in [-1,1]:
			var q=y+Vector3(f*.62,-.08,0)*s
			quad(q+ridge,q-ridge,apex-ridge,apex+ridge,c*(1.0 if f<0 else .68))
			plank(q-ridge,apex-ridge,.041*s,c*.56)
			box(p+Vector3(f*.46,0,.44)*s,.045*s,h,.06,c*.6)
		box(p+Vector3(-.33,.9,0)*s,.15*s,s*.64,.21*s,c)
		box(y+Vector3.BACK*s*.44,s,.075,.04,c*.6)
		box(y+Vector3(0,0,.455)*s,.042*s,.66*s,.045,c*.6)
		for f in [-1,1]:
			plank(y+Vector3(f*.4,0,.46)*s,y+Vector3(0,.38,.46)*s,.019*s,c*.63)
			var side=p+Vector3(f*.435,.08,.47)*s
			plank(side,side+Vector3(-f*.115,.26,.0)*s,.024*s,c*.7)
		box(p+Vector3(0,0,.46)*s,.18*s,.35*s,.032,c*.65)
		box(p+Vector3(0,0,.455)*s,1.04*s,.085*s,.046,c*.7)
	for f in [-1,1]:
		var wnd=y+Vector3(f*.18,-.43,.453)*s
		box(wnd,.17*s,.29*s,.025,c*.5)
		box(wnd+Vector3(0,.025,.017),.104*s,.239*s,.02,Color("ffca68"))
		if tower:tri(wnd+Vector3(-.052,.24,.029)*s,wnd+Vector3(.052,.24,.029)*s,wnd+Vector3(0,.34,.029)*s,Color("ffcc78"))
		else:
			box(wnd+Vector3(0,.16,.04),.18*s,.026,.015,c)
			box(wnd+Vector3(0,.015,.042),.014*s,.247*s,.012,c*.74)
			box(wnd+Vector3(0,.16,.042),.16*s,.015*s,.012,c*.74)

func leaves(p:Vector3,size:float,ink:Color,count:int)->void:
	for j in count:
		var q=p+Vector3(r(-1,1),r(-.46,.46),r(-.66,.66))*size
		var a=r(-2.6,.5)
		var end=Vector3(cos(a),sin(a),r(-.45,.45))*r(.06,.27)*size
		var side=Vector3(-end.y,end.x,0)*.36
		var t=ink*r(.60,1.45)
		tri(q,q+end*.52+side,q+end,t,.027)
		tri(q,q+end*.52-side,q+end,t*.76,.027)

func tree(p:Vector3,sign_x:float,s:float,dark:bool)->void:
	var t=Color("25202b") if dark else Color("574039")
	var green=Color("242431") if dark else (Color("98803c") if p.x<0 else Color("394460"))
	var a=p
	for i in 8:
		var b=a+Vector3(sign_x*(.19*i-.34+r(-.17,.15)),r(.68,.9)-.055*i,r(-.15,.1))*s
		var rad=(.56-.057*i)*s
		rod(a-(b-a)*.15,b+(b-a)*.13,rad+.01,rad-.058*s,t,10)
		if i>=2:
			var c=a+Vector3(r(-1,1),r(.85,1.7),r(-.5,.5))*s
			rod(a,c,.54*rad,.06*s,t)
			for k in 6:
				var e=a.lerp(c,r(.45,.96))
				var f=c+Vector3(r(-1.55,1.55),r(-.24,1.25),r(-.65,.65))*s
				rod(e,f,.054*s,.002,t,4)
				leaves(f,s*.9,green,90)
		else:
			for k in 6:
				rod(a+Vector3.UP*.18,p+Vector3(r(-1.6,1.6),-.06,r(-.9,.9))*s,s*.27,.042,t)
		a=b

func fence()->void:
	for i in range(-9,10):
		var p=Vector3(i*.82-.09,-.06,-.93)
		var tip=p+Vector3(r(-.08,.08),r(.84,1.13),.03)
		var wood=Color("755043") if i<=0 else Color("473946")
		rod(p,tip,.089,.068,wood,6)
		if i==0 or i==-1: continue
		for j in 5:
			var start=p+Vector3(0,.21+j*.124,.046)
			plank(start,start+Vector3(.85,r(-.05,.05),.02),.044,wood*r(.88,1.14))
		if i%2==0:
			var bush=p+Vector3(0,.39,-.11)
			leaves(bush,.50,Color("725438") if i<0 else Color("424067"),72)

func thorn(length:float,height:float,dir:float)->void:
	for j in 4:
		var p=Vector3(0,.02*j,.01*j)
		for i in range(1,18):
			var f=i/17.
			var q=Vector3(dir*(length*f+.1*sin(f*7+j*1.6)),height*(sin(f*2.5+j*.2)*.42+.48*f)+.12*j,.09*sin(i+j))
			var t=Color("352331")
			rod(p,q,.045*(1.-f)+.012,.043*(1.-f)+.01,t)
			var s=Vector3(.02,.10 if i%2 else -.12,.02)
			tri(p.lerp(q,.34),p.lerp(q,.83),q+s,t)
			if i%3==0:leaves(q,.21,Color("653043"),6)
			p=q

func hook()->void:
	var tips=[Vector3.ZERO,Vector3(-.04,.32,0),Vector3(.02,.62,0),
			Vector3(.16,.81,0),Vector3(.33,.89,0),Vector3(.46,.98,0),
			Vector3(.49,1.065,0),Vector3(.45,1.11,0)]
	var col=Color("482439")
	for i in range(1,tips.size()):
		var a:Vector3=tips[i-1]
		var b:Vector3=tips[i]
		rod(a,b,.008*(8-i),.008*(7-i),col)
		if i<6:
			var d=Vector3(.104 if i%2 else -.107,.098,0)
			tri(a.lerp(b,.28),a.lerp(b,.65),a.lerp(b,.52)+d,col*.8)
	rod(Vector3(0,.53,0),Vector3(-.16,.69,0),.028,.004,col)
	leaves(Vector3(-.13,.65,0),.13,Color("8b4241"),12)

func make_butterfly()->void:
	add_child(butterfly)
	var outline=[Vector2(0,0),Vector2(.39,-.13),Vector2(.68,.08),Vector2(.56,.37),
			Vector2(1.,.83),Vector2(.95,1.22),Vector2(.71,1.17),Vector2(.23,.77),Vector2(0,.22)]
	for side in [-1,1]:
		for i in range(1,outline.size()):
			var a:Vector2=outline[i-1]
			var b:Vector2=outline[i]
			var color=Color("fffce4") if i>3 else Color("f3d7aa")
			tri(Vector3(0,.012,0),Vector3(side*a.x,a.y,0)*.075,Vector3(side*b.x,b.y,0)*.075,color)
		var wing=bake("Wing")
		wing.reparent(butterfly,false)

func land(t:float,seconds:float)->void:
	butterfly.visible=t>4.58
	if not butterfly.visible:return
	var f=smoothstep(4.58,6.94,t)
	var beat=sin(seconds*32.)*(1.-f)+sin(seconds*3.)*f*.39
	butterfly.position=Vector3(-2.49,.422,.34)+Vector3(-1.46+.20*sin(9.*f),1.13+.25*sin(f*12.),-.12)*(1.-f)
	butterfly.rotation.z=.19+.28*sin(f*13.)*(1.-f)
	for i in 2:
		butterfly.get_child(i).rotation.y=(.74+beat*.69)*(1. if i==0 else -1.)

func _ready()->void:
	rng.seed=71624
	material.shader=PAINT
	var sky=MeshInstance3D.new()
	var page=QuadMesh.new()
	page.size=Vector2(150,88)
	sky.mesh=page
	var m=ShaderMaterial.new()
	m.shader=SKY
	sky.material_override=m
	sky.position=Vector3(0,0,-50)
	add_child(sky)
	box(Vector3(0,-1,-16),72,1,39,Color("353142"))
	for i in 1350:
		var x=r(-12,12)
		var q=Vector3(x,.003,r(-.49,.82))
		var s=r(.03,.22)
		tri(q,q+Vector3(s,0,.018),q+Vector3(-s,0,.073),Color("b09974")*r(.6,1.3))
	box(Vector3(0,-.05,0),48,.051,1.43,Color("948062"))
	for i in 132:
		var p=Vector3(r(-28,28),r(-1,1),r(-29,-16))
		pine(p,r(1.2,4.2),Color("414b5c"))
	for i in 58:
		var p=Vector3(r(-18,18),-.35,r(-14,-7))
		if absf(p.x)<2. or absf(p.x-6.8)<1.9 or absf(p.x+5)<2.: continue
		pine(p,r(1.5,3.0),Color("3c4859") if p.x>0 else Color("5c6451"))
	house(Vector3(7.25,0,-15),1.30,true)
	house(Vector3(8.7,0,-15.9),1.15)
	house(Vector3(5.55,0,-13.8),1.28)
	house(Vector3(-5.2,0,-7),1.33)
	house(Vector3(-7.6,0,-9),1.7)
	house(Vector3(-3.2,0,-10),1.0)
	fence()
	tree(Vector3(-.12,0,-2.5),-1,1.34,false)
	tree(Vector3(-4.55,0,-1),1,1.28,false)
	tree(Vector3(4.75,0,-1.1),-1,1.3,false)
	# Broken silhouettes behind the fence soften the straight ground plane.
	for i in 68:
		var p=Vector3(r(-9,9),-.05,r(-6.4,-3.9))
		var color=Color("987a47") if p.x<0 else Color("343651")
		var h=r(.24,.72)
		rod(p,p+Vector3.UP*h,h*.88,h*.38,color*.87,7)
		leaves(p+Vector3.UP*h,h,color,55)
	for i in 36:
		var root=Vector3(r(-3.15,-2.20),0,r(-.18,.31))
		daisy(root,r(.10,.37),Color("fffada"))
	bake("Village • oaks • belfry")
	field(-.66,870,false)
	field(.79,710,true)
	field(1.87,710,false)
	tree(Vector3(-5.35,0,2.35),1,1.6,true)
	tree(Vector3(5.4,0,2.5),-1,1.65,true)
	for i in 60:
		leaves(Vector3(r(-7,7),r(-.4,-.07),r(2.45,3.35)),.66,Color("18182a"),65)
	field(2.87,1330,false)
	bake("Near hedgerow")
	thorn(1.26,1.11,-1)
	briar=bake("Brier gate")
	briar.position=Vector3(.45,.015,.14)
	hook()
	snag=bake("Caught hem")
	snag.position=Vector3(-2.38,.01,.11)
	make_butterfly()
