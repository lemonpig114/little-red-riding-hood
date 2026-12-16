extends "res://silver_stitch/fable/lane.gd"
const Pathway=preload("res://road/path.gd")
const ROCK=Color("302635")
const BARK=Color("674239")
const STONE=Color("998170")
const MOSS=Color("aa9b56")

func bank(row:Array,depth:float):
	for j in range(1,row.size()):
		var l=row[j-1]
		var h=row[j]
		var a=Vector3(l.x,l.y,.48)
		var b=Vector3(h.x,h.y,.48)
		var back=Vector3.FORWARD*2.35
		var low=Vector3.DOWN*depth
		quad(a,b,b+low,a+low,ROCK)
		if depth>2.:
			var shift=Vector3.BACK*.006
			for n in 14:
				var v=a+shift+Vector3.DOWN*(.26+n*.12)
				var w=b+shift+Vector3.DOWN*(.26+n*.12)
				quad(v,w,w+Vector3.DOWN*.124,v+Vector3.DOWN*.124,ROCK.lerp(Color("161420"),n/13.))
			quad(a+shift+Vector3.DOWN*1.94,b+shift+Vector3.DOWN*1.94,b+low+shift,a+low+shift,Color("161420"))
		quad(a,b,b+back,a+back,Color("c9a875"))
		quad(a,b,b+Vector3.DOWN*.13,a+Vector3.DOWN*.13,MOSS)
		for n in int((h.x-l.x)*29):
			var v=a.lerp(b,r(0,1))
			var root=v+Vector3.BACK*.015
			tri(root,root+Vector3(.11,0,0),root+Vector3(.05,-r(.05,.4),0),Color("594139")*r(.61,1.18))
			v+=back*r(.65,1.)
			tri(v,v+Vector3.RIGHT*.1,v+Vector3(r(-.09,.09),r(.06,.33),0),MOSS*r(.61,1.09),.04)
			if n%9==0:daisy(v,r(.12,.4),Color("fff5cd"))

func span(x:float):
	for i in 19:
		var a=PI*i/19.
		var b=PI*(i+1)/19.
		var o=Vector3(x,2.26,.38)
		var l=Vector3(cos(a),sin(a),0)
		var h=Vector3(cos(b),sin(b),0)
		var t=STONE*r(.74,1.08)
		quad(o+l*2.24,o+h*2.24,o+h*2.57,o+l*2.57,t)
		var z=Vector3.FORWARD*1.64
		quad(o+l*2.24,o+h*2.24,o+h*2.24+z,o+l*2.24+z,t*.47)
		var p=o+l*2.57
		var q=o+h*2.57
		quad(p,q,Vector3(q.x,4.99,.38),Vector3(p.x,4.99,.38),Color("69584f"))
	for side in [-1,1]:
		var v=Vector3(x+side*2.49,-.4,-.88)
		for i in 8:box(v+Vector3.UP*.335*i,.57,.322,1.02,STONE*r(.49,.74))

func rail(a:float,b:float,y:float):
	var n=ceili((b-a)/1.1)
	for i in n+1:
		var p=Vector3(lerpf(a,b,float(i)/n),y,-.72)
		plank(p,p+Vector3(r(-.08,.08),.86,0),.063,BARK)
	for dy in [.31,.69]:
		plank(Vector3(a,y+dy,-.72),Vector3(b,y+dy,-.72),.054,BARK)

func leaves(p:Vector3,size:float,ink:Color,count:int)->void:
	if p.y>4.7 and p.y<7.6 and p.z> -5.:return
	super(p,size*.86,ink,count/2)

func _ready():
	add_child(butterfly)
	rng.seed=136
	material.shader=PAINT
	var sky_mesh=MeshInstance3D.new()
	sky_mesh.mesh=QuadMesh.new()
	sky_mesh.mesh.size=Vector2(240,120)
	sky=ShaderMaterial.new()
	sky.shader=SKY
	sky_mesh.material_override=sky
	sky_mesh.position=Vector3(0,0,-50)
	add_child(sky_mesh)
	for i in 178:
		pine(Vector3(r(-44,43),-2,r(-25,-10)),r(5,13),Color("475355"))
	for i in 37:
		pine(Vector3(r(-32,27),-2,r(-9,-5)),r(4,8),Color("59604c"))
	house(Vector3(-20,4.3,-3.2),3.55)
	house(Vector3(-24,4.3,-4),4.3)
	house(Vector3(15,5.88,-2.6),4.28)
	house(Vector3(21,-1,-13),2.2,true)
	for v in [[-12,5.1,1.86],[-10,0,2.16],[6,5.1,1.55],[12.3,5.9,1.44],[18,5.95,1.75],[4,-.4,1.26],[16.6,-.4,1.35]]:
		tree(Vector3(v[0],v[1],-3.6),-1,v[2],false)
	bank(Pathway.UPPER,18)
	bank(Pathway.LOW,12)
	bank(Pathway.EAST,.48)
	span(-2.5)
	span(2.5)
	for i in 23:
		box(Vector3(-4.78+i*.435,4.86,-.26),.426,.24,1.62,STONE*r(.89,1.16))
	rail(-4.9,5.,5.1)
	rail(-4.,-1.1,0.)
	rail(.96,2.92,0.)
	for a in Pathway.SHELVES:
		var x=(a[0]+a[1])*.5
		var w=a[1]-a[0]
		var y=a[2]
		if a[3]==2:
			for i in 15:
				box(Vector3(a[0]+w*(i+.5)/15.,y-.18,-.26),w/15.-.027,.18,r(1.32,1.62),Color("bc8656")*r(.84,1.14))
			plank(Vector3(-10,4.73,0),Vector3(-5,4.73,0),.105,BARK)
		else:
			var p=Vector3(x,y-.18,-.14)
			rod(p-Vector3.RIGHT*w*.5,p+Vector3.RIGHT*w*.5,.22,.15,BARK)
			rod(p+Vector3(-.2,-1.27,-1.58),p,.35,.2,BARK)
			box(p+Vector3.UP*.12,w,.06,.64,MOSS)
			for i in 13:daisy(p+Vector3(r(-w*.47,w*.47),.18,-.26),r(.1,.28),Color("ffdf88"))
	for x in [-10.58,5.66]:
		var p=Vector3(x,5.1,-.36)
		plank(p,p+Vector3.UP*1.84,.07,BARK)
		box(p+Vector3(.16,1.27,.02),.83,.29,.12,Color("c58b52"))
		tri(p+Vector3(.57,1.19,.09),p+Vector3(.57,1.65,.09),p+Vector3(.87,1.42,.09),Color("c58b52"))
	# Buttress roots grow beneath the cottage and carry the upper bank.
	for i in 13:
		var a=Vector3(5.+i*1.16,4.96+smoothstep(8.,12.,5.+i*1.16)*.85,-1.33)
		var q=a+Vector3(r(-1.,1.),-r(.28,.94),-.15)
		var b=Vector3(17.8 if i>5 else 5.45,-1.,-2.1)
		var prev=a
		for k in range(1,12):
			var u=k/11.
			var v=a.bezier_interpolate(q,Vector3(b.x,4.2,-2.3),b,u)
			rod(prev,v,.53-u*.26,.49-u*.26,Color("423038")*r(.86,1.12))
			prev=v
	box(Vector3(22.,-9.,-.4),9.8,15.1,1.58,ROCK)
	tree(Vector3(18.,5.96,-1.8),-1,1.42,false)
	rail(16.7,22.,5.95)
	rail(-22.,-18.,4.4)
	for p in [Vector3(15.85,2.6,-.53),Vector3(12.65,5.95,-.65)]:
		rod(p+Vector3(0,-.1,-.84),p+Vector3(.74,3.1,-1.55),1.12,.56,BARK,10)
		for k in 15:
			var a=PI*k/15.
			var b=PI*(k+1)/15.
			var v=p+Vector3(cos(a)*.59,1.81*sin(a),0)
			var w=p+Vector3(cos(b)*.59,1.81*sin(b),0)
			tri(p,v,w,Color("291d2c"))
			rod(v,w,.09,.108,BARK)
		for side in [-1,1]:
			rod(p+Vector3(.38*side,1.74,-.15),p+Vector3(side*.96,0,-.14),.18,.31,BARK)
		for k in 4:
			var v=p+Vector3(.073*sin(k*1.6),.82+k*.158,.04)
			rod(v,v+Vector3.UP*.076,.04,.01,Color("ffe4a3"))
		for j in 4:
			daisy(p+Vector3(.53+.09*j,0,.1),.2+.058*j,Color("ffcd78"))
	bake("Oak hollow")
	build_gap()
	add_child(wolf)
	wolf.build(self)
	feet=shadow(1.4)
	shade=shadow(.8)
	shade.visible=false
	gate(0.,0.)
