extends MeshInstance2D

# One fixed meadow mesh. No per-stalk nodes or per-frame geometry rebuilds.
const CUT_WIDTH:=512
const CUT_SPAN:=6400.
var rng=RandomNumberGenerator.new()
var points=PackedVector2Array()
var colors=PackedColorArray()
var roots=PackedVector2Array()
var base=Vector2.ZERO
var trail=Vector2.INF
var stalks:Array=[]
var cut_image:Image
var cut_tex:ImageTexture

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
	stalks.clear()
	# Position, half spread, stem count, variety, tallest stem.
	for patch in [[120,72,10,2,106],[236,42,6,1,76],[465,69,8,0,88],
			[558,30,4,3,107],[892,48,6,2,90],[1018,65,10,1,104],
			[1124,34,4,0,68],[1290,30,5,3,83],[1775,60,8,0,91],
			[1940,47,7,1,87],[2180,52,6,3,96],[2450,58,9,2,89],
			[2680,50,6,0,78],[3140,45,6,3,74],[3340,42,6,1,91],
			[3540,58,8,2,76],[3660,37,4,0,60],
			[3992,35,4,0,61],[4368,14,2,2,47],[5015,24,3,1,52],[6035,29,4,0,60]]:
		for i in patch[2]:
			var u=rng.randf_range(-1,1)
			var x=patch[0]+patch[1]*u
			var y=g.floor_at(x)
			if x>=3880:y=-208
			elif x>=3440:y=-45
			elif x>=3030:y=133
			base=Vector2(x,y+7)
			var h=patch[4]*rng.randf_range(.72,1.08)*(1.-.22*absf(u))
			for j in 4:
				blade(base,Vector2(rng.randf_range(-30,30),-rng.randf_range(23,57)),rng.randf_range(2,5),Color("4a562a").lerp(Color("9c963f"),rng.randf()))
			stalk(h,patch[3])
			stalks.append({"x":x,"y":y,"h":h,"kind":int(patch[3]),"cut":false})
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=roots
	arrays[Mesh.ARRAY_COLOR]=colors
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	material=ShaderMaterial.new()
	material.shader=preload("wildflowers.gdshader")
	cut_image=Image.create(CUT_WIDTH,1,false,Image.FORMAT_R8)
	cut_image.fill(Color(0.,0.,0.,1.))
	cut_tex=ImageTexture.create_from_image(cut_image)
	material.set_shader_parameter("cut_map",cut_tex)
	material.set_shader_parameter("has_cut_map",true)
	points.clear()
	roots.clear()
	colors.clear()

func cut_in_rect(area:Rect2)->Array:
	var severed:Array=[]
	var dirty:=false
	for st in stalks:
		if st.cut:continue
		var sx:float=st.x
		var sy:float=st.y
		var sh:float=st.h
		if sx>=area.position.x and sx<=area.end.x and sy>=area.position.y and sy-sh<=area.end.y:
			st.cut=true
			var px:=clampi(int(floor(clampf(sx/CUT_SPAN,0.,0.9999)*float(CUT_WIDTH))),0,CUT_WIDTH-1)
			cut_image.set_pixel(px,0,Color(1.,0.,0.,1.))
			severed.append(st)
			dirty=true
	if dirty and cut_tex!=null:
		cut_tex.update(cut_image)
	return severed

func reset_cuts()->void:
	if cut_image==null:return
	cut_image.fill(Color(0.,0.,0.,1.))
	for st in stalks:st.cut=false
	if cut_tex!=null:cut_tex.update(cut_image)

func set_gusts(g0:Vector4,g1:Vector4,g2:Vector4,g3:Vector4)->void:
	if material==null:return
	material.set_shader_parameter("gust0",g0)
	material.set_shader_parameter("gust1",g1)
	material.set_shader_parameter("gust2",g2)
	material.set_shader_parameter("gust3",g3)

func has_uncut_near(x:float,y:float,radius:float=72.)->bool:
	for st in stalks:
		if not st.cut and absf(st.x-x)<=radius and absf(st.y-y)<=78.:
			return true
	return false

func stir(clock,feet,dt):
	if trail.distance_to(feet)>260:trail=feet
	trail=trail.lerp(feet,1.-exp(-dt*8.))
	material.set_shader_parameter("seconds",clock)
	material.set_shader_parameter("feet",feet)
	material.set_shader_parameter("trail",trail)
