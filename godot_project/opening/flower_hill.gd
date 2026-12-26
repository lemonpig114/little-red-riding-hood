extends "roadside_flowers.gd"

# The two roads and their vegetation share one coordinate frame. The distant
# cottage is registered to the opposite hill, not to the moving camera.
const ROAD_GROWTH=preload("road_growth.gd")
const BEDS=[14750.,15770.,16985.,18020.]
const COLORS=["fff6cc","f9be8e","dbceff","fff7d4"]
var backdrop=[]
var hillside_plate
var legacy_midground=false
var sprigs=[]
var heads=[]
var taken=[]
var drops=[]
var butterflies=[]
var gather=-1
var elapsed=0.
var near=-1
var picked=0
var enter=Vector2.ZERO
var contact=Vector2.ZERO

func build(s):
	# Bake is split only at the texture limit, not at a playable scene cut.
	s.art("fork_lane0",13300,-280,-3)
	var lane=s.art("fork_lane1",16850,-280,-3)
	lane.region_enabled=true
	lane.region_rect=Rect2(0,0,3383,lane.texture.get_height()) # Ends within the overpainted bank, x20233.
	lane.region_filter_clip_enabled=true
	# Keep the existing weathered gap. Beyond it the ground bends downhill,
	# so omit just the old extension which used to run uphill into a card.
	var rail=s.art("fork_rail",13550,-500,-16)
	rail.region_enabled=true
	rail.region_rect=Rect2(0,0,1007,rail.texture.get_height())
	var hillside=s.art("ford_copse",15190,-1160,-13)
	hillside.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hillside_plate=hillside
	hillside.visible=legacy_midground
	# The first register is unchanged: the wolf still aims at local (1313,550).
	# None of these planes end at the old fade point. Each crest has a true silhouette.
	for a in [["hills",12020,-1270,-65,1.5,.43,.15],["downs",12116,-1215,-60,1.65,.69,.32],["bank",14830,-970,-38,1.47,.86,.48]]:
		var key="ford2_downs" if a[0]=="downs" else "ford_"+a[0]
		var sp=s.art(key,a[1],a[2],a[3],a[4])
		sp.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		backdrop.append([sp,sp.position,Vector2(1.-a[5],1.-a[6])])
	# Match the panorama's coverage. The shader positions the daylight and
	# cloud layers in angular coordinates, independent of the ridge parallax.
	var sky=s.art("ford_clouds",12020,-1270,-66)
	sky.scale=backdrop[0][0].texture.get_size()*1.5/sky.texture.get_size()
	sky.material=ShaderMaterial.new()
	sky.material.shader=preload("valley_sky.gdshader")
	sky.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	sky.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	backdrop.append([sky,sky.position,backdrop[0][2]])
	for a in [["birch",15435,.92],["twin",15610,1.1],["birch",16690,.84],["apple",17500,.92],
			["birch",18460,1.1],["twin",18840,.95],["birch",19425,1.12],["twin",19670,.9],
			["apple",20140,1.04],["birch",20530,1.18]]:
		s.tree(a[0],a[1],a[2],-12)
	# The visual groundcover is generated separately from the quest flowers.
	ROAD_GROWTH.scatter(self,s,13300.,20600.)
	ROAD_GROWTH.scatter(self,s,22800.,26100.)
	ROAD_GROWTH.scatter(self,s,27780.,28800.)
	for patch in [[26120.,179.],[26290.,193.],[26492.,191.],[26581.,184.],[27134.,190.],[27642.,186.]]:
		for i in 8:
			var root=Vector2(patch[0]+36.*sin(i*2.4),patch[1]+6.*cos(i*1.6))
			ROAD_GROWTH.underleaf(self,root,int(root.x)*3+i,23.+11.*sin(i),Color("998443"))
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
	arrays[Mesh.ARRAY_INDEX]=ROAD_GROWTH.depth_indices(roots,s)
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
	for i in [1,2]:
		for j in 3:
			var insect=Node2D.new()
			insect.z_index=1
			s.add_child(insect)
			var ink=Color(["ffde89","fff7d4","f1c397"][j])
			for side in [-1,1]:
				var wing=Node2D.new()
				insect.add_child(wing)
				petal(wing,Vector2.ZERO,Vector2(11,-10),6.,Color("774438"))
				petal(wing,Vector2.ZERO,Vector2(9,-9),5.,ink)
				petal(wing,Vector2.ZERO,Vector2(8,3),4.,ink.darkened(.14))
				petal(wing,Vector2(6,-7),Vector2(2,-1),1.4,Color("8d5337"))
			petal(insect,Vector2(0,4),Vector2(0,-9),1.3,Color("683c2b"))
			insect.scale=Vector2.ONE*(.76+j*.1)
			insect.hide()
			butterflies.append([insect,i,j,-1.,Vector2.ZERO,1.])

func flutter(s,dt):
	for b in butterflies:
		var bug=b[0]
		var i=b[1]
		var j=b[2]
		var delta=s.hero.position.x-BEDS[i]
		if absf(delta)>1000.:
			bug.hide()
			b[3]=-1.
			continue
		if b[3]<0.:
			if taken[i]:
				bug.hide()
				continue
			bug.show()
			bug.position=sprigs[i].to_global(Vector2(2,-129)) if j==0 else sprigs[i].position+Vector2(75 if j==1 else -46,-58+j*9)
			if absf(delta)<158.-j*25. or gather==i:
				b[3]=0.
				b[4]=bug.position
				b[5]=1. if delta<=0. else -1.
		var t=maxf(0.,b[3])
		if b[3]>=0.:
			if t>=3.6:
				bug.hide()
				continue
			b[3]+=dt
			var rise=1.-exp(-t*3.)
			bug.position=b[4]+Vector2(b[5]*((125.+j*32.)*t+rise*42.*sin(t*5.+j)),-rise*(111.+26.*j)-t*44.+22.*sin(t*7.+j)*rise)
		bug.modulate.a=1.-smoothstep(2.6,3.6,t)
		bug.rotation=.28*sin(5.*t+j)+.33*b[5]
		var spread=.34+.16*sin(s.time*3.+j) if b[3]<0. else .58+.41*sin(t*(47.+j*4.)+i)
		bug.get_child(0).scale.x=-spread
		bug.get_child(1).scale.x=spread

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
	var c=s.cam.position
	if hillside_plate:hillside_plate.visible=legacy_midground
	for bi in backdrop.size():
		var a=backdrop[bi]
		var plane=a[0]
		# Keep sky (3) and distant mountains (0). Replaced midground plates (1=downs, 2=bank)
		# are fully removed when 3D midground is active so turning 3D off reveals zero duplicate 2D woods.
		var replaced=(not legacy_midground) and (bi==1 or bi==2)
		plane.region_enabled=false
		plane.visible=(not replaced) and c.x>11760.
		if plane.visible:
			plane.position=a[1]+(c-Vector2(13700,-340))*a[2]
			# Slow the distant pan as we turn into the enclosed garden.
			if bi==0 or bi==3:
				var turn=maxf(0.,c.x-22100.)
				plane.position.x+=.43*(turn-minf(turn,1400.)*(1.-.5*minf(turn/1400.,1.)))
			if bi==0:
				# A distant vista barely changes angular size when we frame the wolf.
				# Scale around the camera, keeping the cottage on its hill.
				var lookout=smoothstep(11760.,12400.,c.x)*(1.-smoothstep(14800.,16600.,c.x))
				var k=pow(1.04/s.cam.zoom.x,.78*lookout)
				plane.position=c+(plane.position-c)*k
				plane.scale=Vector2.ONE*1.5*k
			plane.modulate.a=smoothstep(11850.,13250.,c.x) # Original first overlook, before the fork.
	# Don't shade the old village sky behind an opaque panorama. Keep both
	# loaded; if the viewport grows past the page, the sky is still there.
	var far=backdrop[0][0]
	var extent=s.cam.get_viewport_rect().size/s.cam.zoom
	var cover=Rect2(far.position,far.texture.get_size()*far.scale)
	s.sky.visible=c.x<16400. or not cover.encloses(Rect2(c-extent*.5,extent).grow(32.))
	flutter(s,dt)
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

func restore_blooms():
	for i in BEDS.size():
		if not taken[i]:continue
		var flower=heads[i]
		flower.reparent(sprigs[i],false)
		flower.position=Vector2(2,-117)
		flower.scale=Vector2.ONE
		flower.rotation=0.
		flower.z_index=0
		sprigs[i].get_child(0).add_point(Vector2(2,-117))
		taken[i]=false
	picked=0
