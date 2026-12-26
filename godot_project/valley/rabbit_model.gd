extends Node3D
# Local axes: nose points left, +Y up, +Z near camera. Sections are
# (longitudinal position, centre height, vertical radius, depth radius).
const COAT=Color("b4987c")
const CREAM=Color("f2dfbf")
const BACK=Color("8d7668")
var matte=StandardMaterial3D.new()
var rng=RandomNumberGenerator.new()
var head=Node3D.new()
var ears=[]
var lids=[]
var toes=[]
var thighs=[]
var shins=[]
var arms=[]
var forearms=[]
var spine
var bib
var tail
var nose
var stitches=Node3D.new()
var t=0.

func part(parent,label,mesh,pos=Vector3.ZERO):
	var item=MeshInstance3D.new()
	item.name=label
	item.mesh=mesh
	item.material_override=matte
	item.position=pos
	parent.add_child(item)
	return item

func triangle(st,a,b,c,n,ink):
	st.set_color(ink)
	st.set_normal(n)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func section(row,theta):
	return Vector3(row.x,row.y+row.z*cos(theta),row.w*sin(theta))

func loft(parent,label,rows,coat,belly,tufts=0):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count=32
	var rings=(rows.size()-1)*4
	for j in rings+1:
		var i=mini(j/4,rows.size()-2)
		var u=j*.25-i
		var r:Vector4=rows[i].cubic_interpolate(rows[i+1],rows[maxi(0,i-1)],rows[mini(i+2,rows.size()-1)],u)
		for k in count:
			var a=TAU*k/count
			var p=section(r,a)
			var n=Vector3(0.,cos(a),sin(a))
			var ink=coat.lerp(belly,smoothstep(-.25,.88,-n.y+.08*sin(.16*p.x+3*a)))
			st.set_color(ink.darkened(rng.randf_range(0.,.082)))
			st.add_vertex(p)
			if j==0:continue
			var b=j*count+k
			var c=j*count+(k+1)%count
			for idx in [b-count,b,c-count,b,c,c-count]:st.add_index(idx)
	st.generate_normals()
	var mesh=st.commit()
	if tufts>0:
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in tufts:
			var i=rng.randi_range(0,rows.size()-2)
			var a=rng.randf_range(0.,TAU)
			var row:Vector4=rows[i].lerp(rows[i+1],rng.randf())
			var n=Vector3(0,cos(a),sin(a))
			var side=Vector3(0,-sin(a),cos(a))*rng.randf_range(.25,.88)
			var root=section(row,a)-n*.32
			var tip=root+Vector3(rng.randf_range(2.,5.),-1.4,0)+n*rng.randf_range(.4,1.7)
			var ink=coat.lerp(belly,smoothstep(-.25,.86,-n.y)).lightened(rng.randf_range(.0,.17))
			triangle(st,root-side,root+side,tip,n,ink)
		st.commit(mesh)
	return part(parent,label,mesh)

func oval(parent,label,p,r,col):
	var m=SphereMesh.new()
	m.radial_segments=20
	m.rings=10
	var o=part(parent,label,m,p)
	o.scale=r*2.
	var mat=matte.duplicate()
	mat.albedo_color=col
	o.material_override=mat
	return o

func line(parent,a,b,r,col):
	var node=oval(parent,"Detail",(a+b)*.5,Vector3(a.distance_to(b)*.54,r,r),col)
	node.rotation.z=atan2(b.y-a.y,b.x-a.x)
	node.rotation.y=-atan2(b.z-a.z,Vector2(b.x-a.x,b.y-a.y).length())
	return node

func make_ear(s):
	var pivot=Node3D.new()
	head.add_child(pivot)
	pivot.position=Vector3(10,14,9*s)
	var pinna=loft(pivot,"Pinna",[Vector4(0,0,5,3),Vector4(16,1,9,4),Vector4(39,3,11,3.6),Vector4(56,3,8,2.6),Vector4(68,0,.1,.1)],BACK,COAT,105)
	pinna.rotation.z=PI/2
	var inner=loft(pivot,"Inner",[Vector4(6,0,.1,.2),Vector4(25,1,6,1.3),Vector4(43,3,7,1.2),Vector4(61,1,.1,.1)],Color("aa7167"),Color("e8b19a"))
	inner.rotation.z=PI/2
	inner.position.z=s*2.9
	ears.append(pivot)

func make_face(s):
	var eye=Node3D.new()
	head.add_child(eye)
	eye.position=Vector3(-5.7,8,19.2*s)
	eye.rotation.z=.21
	eye.rotation.y=-.24*s
	# A pale broken eye ring, darkest at the brow. Leave the corners in fur.
	for j in 20:
		var a=TAU*j/20.
		if absf(sin(a))<.23:continue
		var q=Vector3(6.45*cos(a),5.25*sin(a),1.42*s)
		var tint=Color("d7bd99") if sin(a)>0. else Color("efdac0")
		var tuft=oval(eye,"OrbitalFur",q,Vector3(2.5,1.16,1.47),tint)
		tuft.rotation.z=a+.08*sin(j*7.)
	var lid=Node3D.new()
	eye.add_child(lid)
	lids.append(lid)
	oval(lid,"Lid",Vector3(0,0,1.15*s),Vector3(6.5,5.1,2.7),Color("3f2c25"))
	oval(lid,"Iris",Vector3(0,-.18,2.3*s),Vector3(5.72,4.37,2.1),Color("533528"))
	oval(lid,"Pupil",Vector3(-.36,.33,3.2*s),Vector3(4.88,3.53,1.55),Color("180f14"))
	oval(lid,"Sky",Vector3(-1.62,1.68,4.64*s),Vector3(1.03,.42,.29),Color("d5d9de"))
	line(eye,Vector3(-5,3,2.9*s),Vector3(4,4.6,2.9*s),.72,Color("47352e"))
	oval(head,"Muzzle",Vector3(-25,-8.4,6*s),Vector3(9.7,7.2,7.6),CREAM)
	for j in 4:
		var p=Vector3(-26+j,-8+j*.79,12.6*s)
		line(head,p,p+Vector3(-19-j*3,-8+j*4,14*s),.166,Color("958478"))

func _ready():
	rng.seed=27161
	matte.vertex_color_use_as_albedo=true
	matte.vertex_color_is_srgb=true
	matte.cull_mode=BaseMaterial3D.CULL_DISABLED
	matte.roughness=1.
	matte.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	spine=loft(self,"Back",[Vector4(-65,3,.2,.2),Vector4(-52,2,29,23),Vector4(-32,0,39,31),Vector4(-4,1,43,35),Vector4(26,2,47,39),Vector4(48,-1,39,31),Vector4(63,-11,.2,.2)],COAT,CREAM,2100)
	bib=oval(self,"Chest",Vector3.ZERO,Vector3(30,37,27),Color("d8bfa2"))
	tail=loft(self,"Scut",[Vector4(-12,0,.4,.4),Vector4(0,0,13,11),Vector4(12,2,11,8),Vector4(21,6,.2,.2)],Color("c5ac92"),CREAM,280)
	add_child(head)
	loft(head,"Skull",[Vector4(-35,-7,.2,.2),Vector4(-28,-6,10,11),Vector4(-17,-1,17,17),Vector4(-4,0,22,21),Vector4(12,1,23,21),Vector4(25,0,15,15),Vector4(30,-2,.1,.1)],COAT,CREAM,780)
	nose=oval(head,"Nose",Vector3(-34,-5,0),Vector3(2.4,2.3,5.4),Color("775049"))
	for s in [-1,1]:
		make_face(s)
		make_ear(s)
		var tint=COAT.darkened(.24 if s<0 else .04)
		thighs.append(loft(self,"Haunch",[Vector4(-1,0,.1,.1),Vector4(15,1,30,20),Vector4(36,2,28,19),Vector4(54,0,14,12),Vector4(60,0,.1,.1)],tint,CREAM,480))
		shins.append(oval(self,"Hock",Vector3.ZERO,Vector3.ONE,tint))
		arms.append(oval(self,"Shoulder",Vector3.ZERO,Vector3.ONE,tint))
		forearms.append(oval(self,"Wrist",Vector3.ZERO,Vector3.ONE,tint.lerp(CREAM,.44)))
		for hind in [true,false]:
			toes.append(oval(self,"Paw",Vector3.ZERO,Vector3.ONE,CREAM.darkened(.16 if s<0 else .04)))
	add_child(stitches)
	for x in [-4,4]:
		for d in [-1,1]:
			line(stitches,Vector3(x-2.4,-3*d,0),Vector3(x+2.4,3*d,0),.92,Color("6b302b"))
	pose(0.,0.,0.,0.,0.,0.)

func segment(node,a,b,width,depth):
	node.position=(a+b)*.5
	node.rotation.z=atan2(b.y-a.y,b.x-a.x)
	node.scale=Vector3(a.distance_to(b)+width,2*width,2*depth)

func pose(dt,coil,flight,landing,flinch,down):
	t+=dt
	var air=sin(PI*flight)
	var push=smoothstep(0.,.29,flight)*(1.-smoothstep(.43,.97,flight))
	var reach=smoothstep(.16,.55,flight)*(1.-smoothstep(.76,1.,flight))
	var rear_lag=smoothstep(.72,1.,flight)*(1.-smoothstep(.0,.92,landing)) if flight>0. else 0.
	var sink=sin(PI*landing)
	var breath=sin(4.*t)
	var dip=17*coil+11*sink+23*down
	spine.position=Vector3(5+6*flinch,58+1.15*breath-dip,0)
	spine.scale=Vector3(1.+air*.21,1.-.14*air-.14*coil-.26*down,1.)
	spine.rotation.z=.12+.1*coil-.15*push+.08*reach
	bib.position=spine.position+Vector3(-43-9*air,4.-6*coil-6*down,0)
	bib.scale.y=74.-16*down
	head.position=bib.position+Vector3(-21-6*air+8*flinch,28.-10*coil-8*reach-12*down,0)
	head.rotation.z=.036+.024*sin(2.6*t)+.21*coil-.19*flinch+.16*down
	tail.position=spine.position+Vector3(56+10*air,-7,0)
	tail.rotation.z=.43+.18*sin(t*4)+.35*push
	nose.position.y=-5+.55*sin(t*21)
	for i in 2:
		var s=i*2-1
		var ear=ears[i]
		ear.rotation.z=-.29-.29*i-.06*sin(3*t+i)-(.64-.18*i)*coil-.71*air-.34*sink-.9*down+.19*flinch
		ear.rotation.x=.14*s
		lids[i].scale.y=maxf(.055,1.-maxf(down,maxf(flinch,.99*smoothstep(.0,.07,.07-absf(fmod(t,4.73)-3.15)))))
		var hip=spine.position+Vector3(30+6*air,7,17*s)
		var knee=Vector3(5+3*s+63*push,26+14*air-10*coil-9*down,22*s)
		var heel=Vector3(45+6*s+54*push,9+24*push+19*rear_lag,22*s)
		var pad=heel+Vector3(-39+63*push,-2-15*push,0)
		var haunch=thighs[i]
		var start=hip+(hip-knee).normalized()*30.
		haunch.position=start
		haunch.rotation.z=atan2(knee.y-start.y,knee.x-start.x)
		haunch.scale=Vector3((knee.distance_to(start)+6.)/60.,1.-.24*push,1.)
		segment(shins[i],knee,heel,10,10)
		segment(toes[2*i],heel,pad,6.5,8.)
		var shoulder=bib.position+Vector3(0,1,15*s)
		# The far forepaw plants first. The other follows it before the hocks tuck in.
		var delay=1.-smoothstep(0.,.36,landing) if flight>=1. else 1.
		var wrist=Vector3(-44+6*s-30*reach+14*push,8+26*push+8*reach+6*i*(air+rear_lag*delay),17*s)
		var elbow=shoulder.lerp(wrist,.49)+Vector3(13+6*coil,0,0)
		segment(arms[i],shoulder,elbow,14,11)
		segment(forearms[i],elbow,wrist,8,7)
		segment(toes[2*i+1],wrist,wrist+Vector3(-19-7*reach,-1+3*push,0),6.,7.)
	stitches.position=bib.position+Vector3(2,-6,28)
	stitches.rotation.z=.52-.26*coil
