extends "res://valley/wildflowers.gd"

# The two roads and their vegetation share one coordinate frame. The distant
# cottage is registered to the opposite hill, not to the moving camera.
const ROAD_GROWTH=preload("road_growth.gd")
const BEDS=[14750.,15770.,16985.,18020.]
const COLORS=["fff6cc","f9be8e","dbceff","fff7d4"]
const RETURN_WOOD=9850.
var backdrop=[]
var wood
var sprigs=[]
var heads=[]
var taken=[]
var drops=[]
var gather=-1
var elapsed=0.
var near=-1
var picked=0
var enter=Vector2.ZERO
var contact=Vector2.ZERO

func build(s):
	# Bake is split only at the texture limit, not at a playable scene cut.
	s.art("fork_lane0",13300,-280,-3)
	s.art("fork_lane1",16850,-280,-3)
	# Keep the existing weathered gap. Beyond it the ground bends downhill,
	# so omit just the old extension which used to run uphill into a card.
	var rail=s.art("fork_rail",13550,-500,-16)
	rail.region_enabled=true
	rail.region_rect=Rect2(0,0,1007,rail.texture.get_height())
	s.art("fork_copse",15190,-1160,-13)
	for a in [["bank",12020,-1270,-65,1.5,.43,.15],["field",12116,-1215,-60,1.65,.69,.32],["drift",14830,-970,-38,1.47,.86,.48]]:
		var sp=s.art("fork_"+a[0],a[1],a[2],a[3],a[4])
		backdrop.append([sp,sp.position,Vector2(1.-a[5],1.-a[6])])
	for a in [["birch",15435,.92],["twin",15610,1.1],["birch",16690,.84],["apple",17500,.92],
			["birch",18460,1.1],["twin",18840,.95],["birch",19425,1.12],["twin",19670,.9],
			["apple",20140,1.04],["birch",20530,1.18]]:
		s.tree(a[0],a[1],a[2],-12)
	# The visual groundcover is generated separately from the quest flowers.
	ROAD_GROWTH.scatter(self,s,13300.,20600.)
	rng.seed=41589
	for a in [[13520,91,10,3],[13780,86,14,2],[14100,61,9,3],[14382,127,30,0],
			[14612,174,39,1],[14984,191,62,0],[15116,196,34,2],[15385,189,31,3],
			[15582,115,28,1],[15932,211,47,0],[16112,132,25,2],[16362,174,52,1],
			[16630,161,24,3],[16856,172,29,2],[17157,189,68,1],[17373,154,45,0],
			[17628,173,33,3],[17811,98,31,0],[18215,137,46,0],[18373,180,22,2],
			[18597,168,31,1],[18885,165,15,0],[19227,94,14,3],[19540,135,11,3],[19821,95,9,2],[20152,111,13,3]]:
		var stems=maxi(2,roundi(a[2]*.35))
		for i in stems:
			var t=rng.randf_range(-1.,1.)
			var x=a[0]+a[1]*t
			var depth=clampf(rng.randf_range(-80.,-41.)+ROAD_GROWTH.shade(s,x,2.),-86.,-38.)
			base=Vector2(x,s.floor_at(x)+depth)
			ROAD_GROWTH.underleaf(self,base,int(x*11.)+i*17,20.,Color("849450"))
			var height=rng.randf_range(30.,76.)*(1.-.37*absf(t))
			if a[3]==3:height*=.83
			stalk(height,a[3])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=roots
	arrays[Mesh.ARRAY_COLOR]=colors
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	material=ShaderMaterial.new()
	material.shader=preload("meadow.gdshader")
	z_index=-2
	points.clear()
	roots.clear()
	colors.clear()
	# Restore the old post-meadow stream for the four hand-authored flower silhouettes.
	rng.state=-5359946813685528355
	for i in BEDS.size():bloom(s,i)
	for i in 32:
		var p=petal(s,Vector2.ZERO,Vector2(11,0),4.,Color(COLORS[i%4]))
		p.z_index=38
		p.visible=false
		drops.append(p)

func petal(parent,origin,v,w,ink):
	var p=Polygon2D.new()
	var n=v.normalized().orthogonal()*w
	p.polygon=PackedVector2Array([Vector2.ZERO,v*.63+n,v+n*.48,v*.92-n*.66,v*.52-n*.85])
	p.position=origin
	p.color=ink
	parent.add_child(p)
	return p

func bloom(s,i):
	var stem=Node2D.new()
	s.add_child(stem)
	stem.position=Vector2(BEDS[i],s.floor_at(BEDS[i])+38.)
	stem.z_index=-1
	var branch=Line2D.new()
	branch.points=PackedVector2Array([Vector2.ZERO,Vector2(6,-69),Vector2(2,-117)])
	branch.width=3.
	branch.default_color=Color("557121")
	stem.add_child(branch)
	for j in 24:
		var side=rng.randf_range(-37.,37.)
		var root=Vector2(side,rng.randf_range(-3.,5.))
		var v=Vector2(rng.randf_range(-15.,15.),-rng.randf_range(7.,25.))
		petal(stem,root,v,3.,Color("53652f").lerp(Color("a1a542"),rng.randf()))
	for j in 5:
		var v=Vector2((28-j)*(-1 if j%2 else 1),-23.-j*2.)
		var a=Vector2(3,-10-j*16)
		petal(stem,a,v,8.,Color("576f32"))
		petal(stem,a+Vector2(1,-3),v*.95,4.,Color("afbb49"))
	var head=Node2D.new()
	stem.add_child(head)
	head.position=Vector2(2,-117)
	for j in 9:
		var v=Vector2.from_angle(TAU*j/9.+i*.85)*rng.randf_range(18.,24.)
		v.y*=.87
		petal(head,Vector2(0,2),v,8.,Color("b56839"))
		petal(head,Vector2.ZERO,v,7.3,Color(COLORS[i]))
		petal(head,Vector2.ZERO,v*.7,3.6,Color.WHITE)
	for j in 7:
		petal(head,Vector2.ZERO,Vector2.from_angle(TAU*j/7.)*10,5.,Color("ec8f26"))
		petal(head,Vector2(0,-1),Vector2.from_angle(TAU*j/7.)*6,3.3,Color("ffdc61"))
	sprigs.append(stem)
	heads.append(head)
	taken.append(false)

func offer(s):
	near=-1
	if gather!=-1 or not s.hero.is_on_floor():return
	for i in BEDS.size():
		if not taken[i] and absf(s.hero.position.x-BEDS[i])<133.:
			near=i
			return

func pick(s):
	if near<0:return
	gather=near
	near=-1
	elapsed=0.
	enter=heads[gather].global_position
	s.hero._set_facing(1 if enter.x>=s.hero.position.x else -1)

func touch(s,dt):
	var h=s.hero
	elapsed+=dt
	var w=smoothstep(.04,.31,elapsed)*(1.-smoothstep(.49,.84,elapsed))
	var shoulder=h.shoulder(false)
	var target=shoulder+(h.to_local(enter)-shoulder).limit_length(69.)
	target=target.lerp(h.to_local(s.basket.position)+Vector2(7,-21),smoothstep(.37,.65,elapsed))
	h.bone_head.rotation+=.19*w
	s.carry.free_hand(h,target,w)
	var flower=heads[gather]
	if elapsed<.38:
		flower.global_position=enter.lerp(h.dagger_mount_2.global_position,smoothstep(.22,.38,elapsed))
		return
	if not taken[gather]:
		taken[gather]=true
		picked+=1
		contact=flower.global_position
		flower.reparent(s.basket)
		flower.z_index=1
		# Leave a short cut stem behind.
		var stalk_line=sprigs[gather].get_child(0)
		stalk_line.remove_point(2)
	var t=smoothstep(.38,.72,elapsed)
	var end=Vector2(-318.+gather*207.,-259.-64*(gather%2))
	flower.global_position=contact.lerp(s.basket.to_global(end),t)-Vector2(0,13.*sin(PI*t))
	flower.scale=Vector2.ONE*lerpf(1./s.basket.scale.x,6.3,t)
	flower.rotation=lerpf(0.,gather*.37,t)
	if elapsed>=.84:gather=-1

func wind(s,dt):
	if not wood and s.stranger.grove:
		wood=preload("grove.gd").new()
		wood.position.x=RETURN_WOOD
		wood.z_index=-48
		s.add_child(wood)
	var c=s.cam.position
	if wood:wood.update_view(c.x-RETURN_WOOD,c.y)
	for a in backdrop:
		var plane=a[0]
		plane.visible=c.x>11760. and c.x<19100.
		if plane.visible:
			plane.position=a[1]+(c-Vector2(13700,-340))*a[2]
			plane.modulate.a=smoothstep(11850.,13250.,c.x)*(1.-smoothstep(17700.,18950.,c.x))
	if c.x<12300.:return
	stir(s.time,s.hero.position,dt)
	for i in BEDS.size():
		sprigs[i].rotation=.047*sin(s.time*2.+i*2.)+.032*sin(s.time*3.3+i*4.)
		if taken[i] or i==gather:continue
		heads[i].rotation=.16*sin(s.time*1.63+i)
		heads[i].scale=Vector2.ONE*(1.08+.13*sin(4.*s.time)) if i==near else Vector2.ONE
	# Loose petals are downwind of the last large patches, not a screen overlay.
	for i in drops.size():
		var p=drops[i]
		var t=fposmod(s.time*.18+.618*i,1.)
		p.position=Vector2(14500.+float((i*491)%3800)+t*620.,-92.-float((i*133)%440)+t*172.+sin(t*TAU*2.+i)*27.)
		p.visible=absf(p.position.x-c.x)<1200.
		p.scale.y=.78*cos(19.*t+i)
		p.rotation=9.*t+i
		p.modulate.a=.8*sin(PI*t)
