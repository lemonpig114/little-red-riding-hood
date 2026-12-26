extends MeshInstance2D
## The flood line and the old wagon ruts share the model's world coordinates.
## These are measured sockets in the two irregular banks, not a repeating strip.
const BEDS=[
	# x, damp soil y, width, count, height, lean. Surveyed dry ground in
	# the continuous alluvial mesh. The cobble and witness seam stay clear.
	[21046,308,19,6,76,-.29],[21078,368,23,7,94,-.12],
	[21102,403,32,6,58,.23],[21061,454,28,6,78,-.14],
	[22284,301,19,7,59,-.18],[22346,380,27,8,89,-.13],
	[22347,412,35,8,66,-.32],[22366,471,20,6,43,.29]
]
const TURF=[
	[20609,-50,35,20],[20639,53,21,18],[20714,58,27,25],
	[20773,69,19,19],[20731,-38,18,17],[22513,61,22,16],
	[22587,-42,30,22],[22646,-51,31,21],[22616,62,41,19],
	[22769,58,24,28],[22503,81,27,17],[22464,88,12,14]
]
var points=PackedVector2Array()
var roots=PackedVector2Array()
var colours=PackedColorArray()
var rng=RandomNumberGenerator.new()

func tri(root,a,b,c,ca,cb,cc):
	points.append_array(PackedVector2Array([a,b,c]))
	roots.append_array(PackedVector2Array([root,root,root]))
	colours.append_array(PackedColorArray([ca,cb,cc]))

func patch(p,h,bend,wet,index):
	var dark=Color("433d35") if wet else Color("545332")
	var mid=Color("73713b") if wet else Color("7e813a")
	var light=Color("d59f47") if wet else Color("b5a44a")
	var blade=mid.lerp(light,rng.randf_range(.03,.68))
	var r=Vector2.RIGHT
	tri(p,p-6*r,p+10*r,p+Vector2(1,2),dark,dark,dark)
	for j in (5 if wet else 9):
		var high=h*rng.randf_range(.46,1.)
		var a=bend+rng.randf_range(-.44,.55)
		var slant=high*a
		var width=rng.randf_range(1.2,3.3)
		var joint=p+Vector2(.28*slant,-high*.58)
		var tip=p+Vector2(slant,-high*(1.-.29*absf(a)))
		if wet and j==2 and index%3==0:
			tip+=Vector2(12.,high*.32)
		var v=Vector2(width,.22*width*a)
		tri(p,p-1.2*v,p+v,joint-v,dark,dark,mid)
		tri(p,p+v,joint+v,joint-v,dark,blade,mid)
		tri(p,joint-v,joint+v,tip,mid,blade,light)
	if wet and index%3==1:
		var t=p+Vector2(h*(bend+.05),-h*1.04)
		var end=t+Vector2(3.*bend,-h*.19)
		var side=Vector2(2.6,.3)
		tri(p,p-1.8*r,p+1.9*r,t,dark,mid,mid)
		tri(p,t-side,t+side,end-side,Color("604133"),Color("805035"),Color("9d6235"))
		tri(p,end-side,t+side,end+side,Color("bd8145"),Color("71402e"),Color("73412f"))

func build():
	rng.seed=79030
	for b in BEDS:
		for i in b[3]:
			var x=rng.randf_range(-1.,1.)
			var p=Vector2(b[0]+b[2]*x,b[1]+rng.randf_range(-4.,5.))
			patch(p,b[4]*rng.randf_range(.71,1.08)*(1.-.32*absf(x)),b[5]+.15*x,true,i)
	for b in TURF:
		for i in 6:
			var p=Vector2(b[0]+rng.randf_range(-b[2],b[2]),b[1]+rng.randf_range(-3.,3.))
			patch(p,b[3]*rng.randf_range(.67,1.29),rng.randf_range(-.74,.65),false,i)
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_TEX_UV]=roots
	a[Mesh.ARRAY_COLOR]=colours
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	material=ShaderMaterial.new()
	material.shader=preload("ford_reeds.gdshader")
	z_index=-2
	points.clear()
	roots.clear()
	colours.clear()

