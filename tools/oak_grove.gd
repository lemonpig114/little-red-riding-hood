extends SceneTree
# Generate indexed branch rings and folded leaves in metres. No cards.
var pos=PackedVector3Array()
var normals=PackedVector3Array()
var pigments=PackedColorArray()
var indices=PackedInt32Array()
var rng=RandomNumberGenerator.new()
func r(a,b):return rng.randf_range(a,b)
func vert(p,n,c):
	pos.append(p)
	normals.append(n)
	pigments.append(c)
func quad(a,b,c,d):
	indices.append_array(PackedInt32Array([a,b,c,a,c,d]))
func limb(path,width,n=12):
	var first=pos.size()
	var axis=Vector3.FORWARD
	var offset=r(0.,6.)
	for i in path.size():
		var tang=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		if abs(tang.dot(axis))>.995:axis=Vector3.UP
		var b=tang.cross(axis).normalized()
		axis=b.cross(tang)
		for j in n:
			var a=TAU*j/n+.08*sin(i*.91+offset)
			var normal=axis*cos(a)+b*sin(a)
			var relief=sin(5.*a+offset)+.5*sin(9.*a+i*.4)
			var color=Color("805442").lerp(Color("432f32"),clampf(.42-.27*relief+.19*cos(a*3.)+r(-.08,.08),0.,1.))
			vert(path[i]+normal*width[i]*(1.+.086*relief),normal,color)
			if i>0:
				var k=first+i*n+j
				var l=first+i*n+(j+1)%n
				quad(k-n,k,l,l-n)
func leaves(p,s,hedge=false):
	var tint=Color("718342") if hedge else Color("ac6427").lerp(Color("7f852c"),r(.0,1.))
	for j in (95 if hedge else 165):
		var a=r(0.,TAU)
		var y=r(-1.,1.)
		var side=sqrt(1.-y*y)
		var normal=Vector3(cos(a)*side,y,sin(a)*side)
		var center=p+normal*Vector3(1.,.68,.85)*s*r(.48,1.12)
		var dir=Vector3(normal.x+r(-.42,.42),normal.y*.4-.74,normal.z+r(-.5,.5)).normalized()
		var across=Vector3.RIGHT.rotated(Vector3.UP,r(-1.3,1.3))
		var size=r(.15,.32)*(.59 if hedge else 1.)
		var color=tint.lerp(Color("f4bc53"),clampf(.18+y*.42+r(-.2,.23),0.,1.)).darkened(.21-y*.19)
		color.a=.5 if hedge else .85
		var k=pos.size()
		vert(center-dir*size*.46,normal,color.darkened(.28))
		vert(center+across*size*.41,normal,color)
		vert(center+Vector3.UP*size*.22,normal,color.lightened(.1))
		vert(center-across*size*.38,normal,color)
		vert(center+dir*size*.7,normal,color.lightened(.06))
		indices.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3,k+2,k+1,k+4,k+2,k+4,k+3]))
func oak(o,k,sign_x):
	var path=[]
	var widths=[]
	for i in 19:
		var t=i/18.
		path.append(o+k*Vector3(sign_x*(.23*sin(t*8.)-.7*t+.12*sin(t*19.)),t*9.85-.22,.35*sin(t*9.)))
		widths.append(k*(.62*(1.-t*.92)+.5*exp(-t*19.)))
	limb(path,widths,27)
	for i in 10:
		var d=Vector3.RIGHT.rotated(Vector3.UP,i*.628)
		limb([path[2],o+d*.65+Vector3.UP*.31,o+d*1.27,o+d*1.93-Vector3.UP*.17],[.31,.27,.15,.02])
	for j in 10:
		var side=1. if j%2 else -1.
		var origin=path[6+j]
		var d=Vector3(side,0.,r(-.8,.8))
		var p=[origin]
		for i in range(1,8):
			p.append(p.back()+k*(d*r(.31,.67)+Vector3(r(-.2,.2),r(.06,.81),r(-.22,.22))))
		limb(p,[.36,.31,.255,.21,.18,.13,.095,.02],15)
		for i in range(3,8):
			var a=p[i]+Vector3(r(-.48,.49),r(.32,.95),r(-.7,.7))
			var b=a+Vector3(r(-.76,.72),r(.28,.86),r(-.69,.73))
			limb([p[i],a,b],[.14,.07,.014],7)
			for h in 3:
				var tip=b+Vector3(r(-.79,.79),r(-.21,.86),r(-.63,.62))
				limb([b,tip],[.045,.008],5)
				leaves(tip,r(.65,1.14))
func _initialize():
	rng.seed=875
	if "forest" in OS.get_cmdline_user_args():
		woodland()
		save_mesh("res://opening/yard_forest.res")
		return
	oak(Vector3(-11.6,1.01,-2.),.93,1.)
	oak(Vector3(-6.35,.24,-4.5),1.14,-1.)
	oak(Vector3(11.9,.24,-4.3),1.17,1.)
	for i in 110:
		var x=r(-16.,17.)
		if x> -7. and x<10.:continue
		var p=Vector3(x, .24+1.29*smoothstep(7.3,14.7,-x),r(-2.,-1.))
		var tip=p+Vector3(r(-.32,.3),r(.25,1.38),.16)
		limb([p-Vector3.UP*.3,p.lerp(tip,.5)+Vector3(.12,0.,.1),tip],[.043,.028,.006],5)
		leaves(tip,r(.3,.63),true)
	# Broken patches of low foliage at the base of the house, off the steps.
	for i in 186:
		var x=r(-15.,16.)
		if absf(x)<1.8 or (x>7.3 and x<9.7) or (x> -6.4 and x< -4.5):continue
		var z=r(-.29,.33)+(.15*x if absf(x)<7. else 0.)
		leaves(Vector3(x,.28+1.29*smoothstep(7.3,14.7,-x),z),r(.12,.32),true)
	save_mesh("res://opening/garden_oaks.res")

func save_mesh(path):
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pos
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=pigments
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	print(pos.size()," verts ",indices.size()/3," triangles")
	assert(ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK)
	quit()

# Lobed masses carry the brush colour. Folded leaves break their silhouettes.
func crown(p,size,tint):
	var first=pos.size()
	for row in 6:
		var angle=PI*(row/5.-.5)
		for j in 9:
			var a=TAU*j/9.+.25*(row%2)
			var normal=Vector3(cos(a)*cos(angle),sin(angle),sin(a)*cos(angle))
			var dye=tint.darkened(.21-.19*normal.y+r(-.08,.08))
			dye.a=.66
			var radius=r(.70,1.24) if row>0 and row<5 else 1.
			vert(p+normal*size*radius,normal,dye)
			if row>0:
				var i=first+row*9+j
				var k=first+row*9+(j+1)%9
				quad(i-9,i,k,k-9)

func woodland():
	for tier in 3:
		var depth=-7.-tier*4.7
		var spacing=4.1-tier*.83
		var x=-24.+r(0.,1.6)
		while x<19.:
			var root_pos=Vector3(x,-2.6,depth+r(-1.,1.))
			var drift=r(-1.4,1.4)
			var width=r(.27,.56)
			var path=[]
			var widths=[]
			for j in 12:
				path.append(root_pos+Vector3(drift*j*.093+sin(j*.89+x)*.24,j*.98,cos(j*1.1+x)*.32))
				widths.append(width*(1.19-.087*j))
			limb(path,widths,13)
			for j in 6:
				var base=path[4+j]
				var dir=Vector3(1. if j%2 else -1.,r(.35,1.),r(-.69,.69))
				var fork=base+dir*r(.66,1.54)
				var tip=fork+dir*r(.55,1.2)+Vector3.UP*r(.28,1.25)
				limb([base,fork,tip],[width*.51,width*.28,.036],8)
				var tint=Color("b46939").lerp(Color("937935"),r(0.,1.))
				for m in (3 if tier==0 else 5):
					var center=tip+Vector3(r(-.91,.91),r(-.13,.64),r(-.75,.75))
					crown(center,Vector3(.77,.53,.73)*r(.55,1.12),tint)
				if tier==0:
					leaves(tip+Vector3.UP*.17,1.22)
					leaves(tip+Vector3(.45,.19,.58),.88)
			x+=spacing*r(.71,1.27)
		for i in 62:
			var bx=-24.+i*.69
			var top=.54+sin(bx*.93+tier)*.52+r(-.3,.68)
			var tint=Color("c97730").lerp(Color("6c7137"),r(0.,1.))
			crown(Vector3(bx,top-3.05,depth+1.),Vector3(2.,3.,1.45),tint)
			for j in 3:
				var center=Vector3(bx+r(-.58,.58),top+r(-.42,.53),depth+1.9)
				crown(center,Vector3(.73,.62,.68)*r(.64,1.38),tint)
			if tier==0:leaves(Vector3(bx,top,depth+2.59),.92)
