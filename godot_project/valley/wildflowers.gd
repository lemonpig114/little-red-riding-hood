extends MeshInstance2D

# One fixed meadow mesh. No per-stalk nodes or per-frame geometry rebuilds.
var rng=RandomNumberGenerator.new()
var points=PackedVector2Array()
var colors=PackedColorArray()
var roots=PackedVector2Array()
var base=Vector2.ZERO
var trail=Vector2.INF

func tri(a,b,c,ink):
	for p in [a,b,c]:
		points.append(p)
		roots.append(base)
		colors.append(ink)

func blade(p,v,w,ink):
	var edge=Vector2(-v.y,v.x).normalized()*w
	var mid=p+v*.59
	tri(p,mid-edge,p+v,ink.darkened(.17))
	tri(p,mid+edge,p+v,ink)

func stalk(h,kind):
	var lean=rng.randf_range(-.44,.44)
	var green=Color("47542e").lerp(Color("99953d"),rng.randf())
	var prev=base
	var side=rng.randf_range(-12,12)
	for i in range(1,7):
		var t=i/6.
		var p=base+Vector2(h*lean*t+side*sin(t*PI),-h*t)
		var w=Vector2(1.35-.62*t,0)
		tri(prev-w,prev+w,p+w,green)
		tri(prev-w,p-w,p+w,green)
		if i<=3:
			blade(p,Vector2((-1 if i%2 else 1)*h*.19,-h*.18),3.6,green)
		prev=p
	match kind:
		0: # Cream starflowers
			var spin=rng.randf_range(0,PI)
			for i in 5:
				var ray=Vector2.from_angle(spin+i*TAU/5.)
				ray.y*=.8
				blade(prev,ray*rng.randf_range(8,12),4.3,Color("fff2c8"))
			blade(prev-Vector2(0,4),Vector2(0,8),4,Color("e49a35"))
		1: # Nodding blue bells
			for i in 4:
				var k=1 if i%2 else -1
				var p=prev+Vector2(-lean,1)*i*7
				var q=p+Vector2(k*(5+i),6)
				var ink=Color("7978aa").lerp(Color("c2c0ed"),rng.randf())
				tri(p,q+Vector2(-5,2),q+Vector2(5,2),ink)
				tri(q+Vector2(-5,2),q+Vector2(3,-1),q+Vector2(k,5),ink.lightened(.22))
		2: # Honey-coloured seed heads
			for i in 9:
				var p=prev+Vector2(-lean,1)*i*3.1
				blade(p,Vector2(lean*12+(4 if i%2 else -4),-12),2.1,Color("c99a4d").lerp(Color("ffe097"),rng.randf()))
		3: # Bracken
			for i in 11:
				var t=i/16.
				var p=base+Vector2(h*lean*(1.-t)+side*sin(t*PI),-h*(1.-t))
				for k in [-1,1]:
					blade(p,Vector2(k*(5+23*t),-9),2.3+2*t,green.lightened(.14))

func plant(g):
	rng.seed=1215
	# Position, half spread, stem count, variety, tallest stem.
	for patch in [[120,72,10,2,106],[236,42,6,1,76],[465,69,8,0,88],
			[558,30,4,3,107],[892,48,6,2,90],[1018,65,10,1,104],
			[1124,34,4,0,68],[1290,30,5,3,83],[1775,60,8,0,91],
			[1940,47,7,1,87],[2180,52,6,3,96],[2450,58,9,2,89],
			[2680,50,6,0,78],[3140,45,6,3,74],[3340,42,6,1,91],
			[3540,58,8,2,76],[3660,37,4,0,60],[6400,77,9,1,93],[6680,87,12,2,123],
			[3992,35,4,0,61],[4368,14,2,2,47],[5015,24,3,1,52],[6035,29,4,0,60]]:
		for i in patch[2]:
			var u=rng.randf_range(-1,1)
			var x=patch[0]+patch[1]*u
			var y=g.floor_at(x)
			if x>=3880:y=-208
			elif x>=3440:y=-45
			elif x>=3030:y=133
			base=Vector2(x,y+7)
			for j in 4:
				blade(base,Vector2(rng.randf_range(-30,30),-rng.randf_range(23,57)),rng.randf_range(2,5),Color("4a562a").lerp(Color("9c963f"),rng.randf()))
			stalk(patch[4]*rng.randf_range(.72,1.08)*(1.-.22*absf(u)),patch[3])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=roots
	arrays[Mesh.ARRAY_COLOR]=colors
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	material=ShaderMaterial.new()
	material.shader=preload("wildflowers.gdshader")
	points.clear()
	roots.clear()
	colors.clear()

func stir(clock,feet,dt):
	if trail.distance_to(feet)>260:trail=feet
	trail=trail.lerp(feet,1.-exp(-dt*8.))
	material.set_shader_parameter("seconds",clock)
	material.set_shader_parameter("feet",feet)
	material.set_shader_parameter("trail",trail)
