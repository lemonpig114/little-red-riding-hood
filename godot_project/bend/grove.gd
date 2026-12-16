extends "res://silver_stitch/fable/lane.gd"
const T=preload("res://bend/trail.gd")
const WOOD=Color("6a4236")
const SAND=Color("dfb480")
const GRASS=Color("9c944f")
var clouds=MeshInstance3D.new()
var twigs=Node3D.new()
var creek:MeshInstance3D
var shadow_foot


func _ready():
	rng.seed=29308
	add_child(butterfly)
	material.shader=preload("res://bend/pigment.gdshader")
	clouds.mesh=QuadMesh.new()
	clouds.mesh.size=Vector2(180,154)
	sky=ShaderMaterial.new()
	sky.shader=preload("res://bend/air.gdshader")
	clouds.material_override=sky
	add_child(clouds)
	for i in 190:
		var a=r(0,TAU)
		var pos=Vector3(6+cos(a)*r(22,36),-1.,-7+sin(a)*r(21,32))
		if pos.z>1 and pos.z<18 and absf(pos.x)<28.:continue
		pine(pos,r(4.2,10.3),Color("4b6156"))
	for i in 38:
		var pos=Vector3(r(-29,29),-.28,r(-30,-22))
		pine(pos,r(3.,7.4),Color("56543d"))
	house(Vector3(1,0,-28),2.72,true)
	for data in [[-20,-4,4.3],[-15,-6,3.45],[-11,-5.8,3.8],[-7,-7,2.6],[19,-4.2,4.5],[24,-5.8,3.1]]:
		var base=Vector3(data[0],.32 if data[0]<-10 else -.11,data[1])
		box(base-Vector3.UP*.58,data[2]*1.04,.59,data[2]*.92,Color("877359"))
		house(base,data[2])
		for side in [-1.,1.]:
			var edge=base+Vector3(side*data[2]*.506,0,0)
			for z in [-.22,.22]:
				var center=edge+Vector3(0,1.1,z*data[2])
				box(center,.07,.94,.56,WOOD)
				box(center+Vector3(0,.07,0),.079,.76,.39,Color("e6bc78"))
				box(center+Vector3(0,.45,0),.088,.052,.51,WOOD)
			plank(edge+Vector3.FORWARD*data[2]*.41,edge+Vector3.BACK*data[2]*.41,.07,WOOD)
	bake("Beyond the fields")
	for x in [-36.,10.]:
		box(Vector3(x+21,-1.5,-5),42.,1.35,70.,Color("868044"))
	box(Vector3(8,-1.65,-5),4.2,1.,70.,Color("5d5742"))
	for j in 94:
		var z=r(-31,21)
		var x=8+r(-1.89,1.89)
		var v=Vector3(x,-.55,z)
		quad(v,v+Vector3(.09,0,-.17),v+Vector3(.08,0,-r(.4,1.34)),v+Vector3(-.03,0,-.34),Color("e7dcba"))
	creek=bake("Current")
	for i in 68:
		var z=-35.+i
		var a=Vector3(6,-.59,z)
		quad(a,a+Vector3.RIGHT*4,a+Vector3(4,0,1),a+Vector3.BACK,Color("709691")*r(.9,1.08))
		for x in [6.,10.]:
			var p=Vector3(x+r(-.18,.18),-.72,z)
			if absf(z+17)>1.42:
				rod(p,p+Vector3(r(-.19,.19),r(.54,.82),.04),r(.44,.72),r(.27,.47),Color("77705e"))
				for k in 12:
					var v=p+Vector3(r(-.28,.28),.49,r(-.64,.64))
					tri(v,v+Vector3(.05,.0,.02),v+Vector3(r(-.09,.09),r(.23,.66),.1),GRASS*r(.57,.94),.044)
	bake("Brook")
	ribbon(false,-19.,23.,1.24)
	ribbon(true,0.,T.END,.83)
	bridge()
	sign_post(Vector3(-1.67,0,-1.22))
	for i in 2:
		var x=-16.+i*3.8
		rail(Vector3(x,.45,-2.1),Vector3(x+3.68,.43,-2.1),5)
	rail(Vector3(16.95,0,-2.1),Vector3(18.1,0,-2.1),2)
	rail(Vector3(20.,0,-2.1),Vector3(22.,0,-2.1),3)
	rail(Vector3(-4,.22,-10.6),Vector3(-.98,.37,-9.5),5)
	rail(Vector3(.97,.37,-9.5),Vector3(3.8,-.06,-8.35),4)
	bake("Posts")
	for item in [[-4.5,-2.8,1.85],[-2.15,-5.9,1.56],[2.1,-1.95,1.7],[-9.,-2.8,1.28],[21.8,-2.4,1.69],[12.1,-3.85,1.29],[-3.3,-12.,1.63],[-4.8,-16.,1.85],[1.,-20.,1.59],[13.2,-20.,1.33],[19.8,-17.8,1.71],[19.8,-11.,1.61],[18.3,-7.4,1.19]]:
		var p=Vector3(item[0],-.1,item[1])
		tree(p,1 if p.x<0 else -1,item[2],false)
		bake("Canopy")
	for i in 24:
		var v=Vector3(r(-9,-3.5),-.24,r(-20,-7.8))
		pine(v,r(2.45,5.28),Color("465441"))
	for i in 105:
		var x=r(-20,22)
		var v=Vector3(x,-.15,r(-4,-1.8))
		if absf(x)<2.7 or absf(x-16)<1.3 or absf(x-8)<2.3:continue
		leaves(v+Vector3.UP*.37,.47,Color("858038"),47)
	bake("Hedgerow")
	meadow()
	add_child(twigs)
	build_gap()
	for node in thorns:node.reparent(twigs,false)
	twigs.position=T.place(T.GATE,true)
	twigs.rotation.y=PI*.5
	add_child(wolf)
	wolf.build(self)
	for node in wolf.find_children("*","MeshInstance3D",true,false):node.material_override=material
	shadow_foot=shadow(1.32)
	paw=shadow(1.87)
	gate(0.,0.)

func leaves(p:Vector3,size:float,ink:Color,count:int):
	var c=Color("ba8b3a") if p.z> -6. else Color("64713f")
	if p.z< -12.:c=Color("485143")
	if p.y<1.1:c=ink
	if p.y>1.1 and p.y<3.5:return
	if p.y<1.1:
		for n in 32:
			var a=r(0,TAU)
			var q=p+Vector3(cos(a),r(-.24,.12),sin(a))*size*.56
			var e=q+Vector3(cos(a),r(.12,.89),sin(a))*size*r(.18,.57)
			tri(q,q+Vector3(-sin(a),.12,cos(a))*.13,e,c*r(.74,1.28),.021)
	else:super(p,size*.87,c,count/2)

func ribbon(side,a,b,w):
	var last=[]
	for j in range(1+roundi((b-a)*5.)):
		var t=lerpf(a,b,j/roundf((b-a)*5.))
		var p=T.place(t,side)
		var v=Vector3.BACK.rotated(Vector3.UP,T.heading(t,side))
		var row=[]
		var lift=.018 if side else .009
		for f in [-3.,-1.17,-1.,-.73,.73,1.,1.17,3.]:
			var mid=absf(f)<1.1
			var q=p+v*w*f+Vector3.UP*lift
			if absf(f)>2.:
				q.y=-.143
				if not side and t>5 and t<11:q.y=p.y-.62
				if absf(p.x-8.)<2. and side:q.y=-.6
			elif not mid:q.y+=r(-.025,.03)
			elif absf(f)>.8:q+=v*r(-.087,.087)
			row.append(q)
		if last.size()>0:
			var on_bridge=not side and t>5. and t<=11.
			for k in 7:
				if on_bridge:continue
				var col=GRASS if k in [0,6] else (Color("b19757") if k in [1,5] else SAND)
				if k==3:col=Color("e6c18f")
				if side and t>19.86 and t<25.88:col=Color("988472")
				quad(last[k],last[k+1],row[k+1],row[k],col*r(.957,1.035))
			if not on_bridge:
				for n in 10:
					var root=p+v*r(-w*.94,w*.94)+Vector3.UP*(lift+.008)
					var off=Vector3.FORWARD.rotated(Vector3.UP,T.heading(t,side))*r(.034,.16)
					tri(root,root+off,root+v*r(.014,.06),SAND*r(.65,1.21))
				for sign_x in [-1,1]:
					if not side and sign_x<0 and absf(t)<1.75 or (not side and abs(t-16.)<1.5) or side and t>T.END-1.85:continue
					for n in 15:
						var root=p+v*sign_x*w*r(1.03,1.57)
						var end=root+Vector3(r(-.11,.14),r(.06,.41),r(-.06,.12))
						tri(root-v*.034,root+Vector3.RIGHT*.061,end,GRASS*r(.5,1.14),.032)
						if n==1 and j%2==0:daisy(root,r(.18,.42),Color("fff2ce"))
		last=row
	bake("Deer track" if side else "Cart road")

func rail(a,b,n):
	for i in n+1:
		var p=a.lerp(b,float(i)/n)
		plank(p,p+Vector3(r(-.14,.14),r(.71,1.03),.01),.069,WOOD)
	for y in [.28,.63]:
		plank(a+Vector3.UP*y,b+Vector3.UP*(y-.055),.06,WOOD)

func sign_post(p):
	plank(p,p+Vector3.UP*2.26,.079,WOOD)
	for i in 2:
		var q=p+Vector3(.17,1.64+i*.33,.06)
		var dir=Vector3.RIGHT if i==0 else Vector3.FORWARD
		plank(q-dir*.6,q+dir*.54,.142,Color("bc8241"))
		rod(q+dir*.5,q+dir*.85,.21,.004,Color("d19145"))

func bridge():
	for i in 30:
		var a=PI*i/30.
		var b=PI*(i+1)/30.
		for z in [-1.22,1.22]:
			var u=Vector3(8+2.15*cos(a),-1.31+1.45*sin(a),z)
			var v=Vector3(8+2.15*cos(b),-1.31+1.45*sin(b),z)
			var h=Vector3(u.x,T.height(u.x,false),z)
			var k=Vector3(v.x,T.height(v.x,false),z)
			quad(u,v,k,h,Color("907463")*r(.78,1.1))
			if z>0:quad(u,v,v+Vector3.FORWARD*2.44,u+Vector3.FORWARD*2.44,Color("493945"))
	for j in 18:
		var p=T.place(5.+j/3.,false)
		var q=T.place(5.+(j+1)/3.,false)
		var v=Vector3.BACK*1.27
		quad(p-v,p+v,q+v,q-v,Color("b8a08a")*r(.89,1.08))
		for s in [-1.,1.]:
			var top=.23 if s>0 else .49
			var e=p+v*s
			var f=q+v*s
			quad(e,f,f+Vector3.UP*top,e+Vector3.UP*top,Color("a58566")*r(.72,1.07))
			box(e+Vector3(.166,top,0),.321,.093,.3,Color("c5a889")*r(.82,1.08))
			if j%6==0:box(e,.35,top+.24,.38,Color("997860"))
	bake("Stone bridge")

func meadow():
	# Flower verges and copses frame the two routes without forming platforms.
	for i in 316:
		var x=r(-20.,23.)
		var z=r(-23.,5.)
		var v=Vector3(x,-.12,z)
		if absf(x-8)<2.45:continue
		if absf(z-T.point(x,false).z)<1.97:continue
		if z<1.7 and z> -20. and (absf(x)<1.88 or absf(x-16.)<1.85):continue
		if absf(z+17)<2.55 and x> -2. and x<18.:continue
		var rad=r(.34,.96)
		var h=rad*r(.27,.76)
		var tone=Color("6e773f") if z> -8 else Color("535e3d")
		rod(v,v+Vector3.UP*h*.84,rad*.63,rad*.29,tone*.79,7)
		for k in 3:
			leaves(v+Vector3(0,h*.76,0),rad*.81,tone,65)
		for k in 6:
			var b=v+Vector3(r(-.72,.72),0,r(-.54,.54))
			daisy(b,h+r(.08,.31),Color("ffdda5") if k%3 else Color("d69155"))
	for x in [-19.,-12.,-5.8,2.9,13.,20.]:
		for i in 24:
			var b=Vector3(x+r(-1.95,1.95),-.14,T.point(x,false).z+r(2.72,3.61))
			leaves(b+Vector3.UP*r(.16,.44),.48,Color("576432"),46)
	for i in 14:
		var x=6.+i*.31
		var y=T.height(x-5.+12.+T.ARC,true)
		var v=Vector3(x,y,-17.+.18*sin(i))
		rod(v-Vector3.UP*.34,v+Vector3.UP*.014,.39,.29,Color("a79779")*r(.8,1.14),7)
	for i in 34:
		var v=Vector3(r(-6.,-3.9),-.16,r(-10.5,-7.5))
		var h=r(.29,1.07)
		rod(v,v+Vector3.UP*h,.62,.31,Color("6a6744")*r(.65,1.07))
		leaves(v+Vector3.UP*h,.66,Color("6d7848"),42)
	bake("Wild marjoram")
