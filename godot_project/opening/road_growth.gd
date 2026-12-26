extends RefCounted
# Painterly road shoulders in one mesh. Road center stays free of blades.
# Position/UV/color are the existing meadow wind format; UV is the buried root.
const NEAR_SOIL=Color("636a3c")
const FAR_SOIL=Color("7b8749")
const HABITAT=[
	# density, height, face shade, deep leaf, lit leaf
	[.86,1.02,Color("646938"),Color("415e35"),Color("a6ad4d")], # house apron
	[.83,1.,Color("757347"),Color("5c713c"),Color("a09f53")], # open pasture
	[.71,.85,Color("62664a"),Color("55653b"),Color("919454")], # wooded hollow
	[.66,.89,Color("73714c"),Color("627644"),Color("aaac62")], # river/rail, clear around the trail
	[.92,1.03,Color("736f47"),Color("667a43"),Color("a0a256")], # flower meadow
	[.75,.83,Color("61694c"),Color("586c45"),Color("8e9856")], # outer copse
]

static func habitat(x:float)->Array:
	if x<1700.:return HABITAT[0]
	if x<6440.:return HABITAT[1]
	if x<12600.:return HABITAT[2]
	if x<14330.:return HABITAT[3]
	if x<18380.:return HABITAT[4]
	return HABITAT[5]

static func shade(terrain, x:float, f:float)->float:
	# Gentle microrelief over the profile, apart from the actual road chip noise.
	var bend=terrain.floor_at(x+35.)-terrain.floor_at(x-35.)
	return (sin(x*.025+f)*3.6+sin(x*.0085-f)*5.2)/(1.+absf(bend)*.018)

# All vertices of one leaf/stalk carry its root as UV. Sort these runs once
# by distance across the road, keeping each plant's internal paint order.
# World Y alone would reverse neighbours on a steep slope.
static func depth_indices(roots:PackedVector2Array,terrain)->PackedInt32Array:
	var runs:Array[Vector3]=[]
	var first=0
	while first<roots.size():
		var p=roots[first]
		var end=first+3
		while end<roots.size() and roots[end]==p:end+=3
		runs.append(Vector3(p.y-terrain.floor_at(p.x),first,end))
		first=end
	runs.sort()
	var order=PackedInt32Array()
	order.resize(roots.size())
	var out=0
	for run in runs:
		for i in range(int(run.y),int(run.z)):
			order[out]=i
			out+=1
	return order

static func scatter(mesh, terrain, lo:float, hi:float):
	var chance=RandomNumberGenerator.new()
	for fore in [false,true]:
		var stride=59. if fore else 53.
		for i in range(floori((lo-83.)/stride),ceili((hi+83.)/stride)):
			chance.seed=718327 + i*9301 + (117679 if fore else 0)
			var center=(i+chance.randf_range(.04,.92))*stride
			var habitat_ink=habitat(center)
			var clear=1.
			if center>13660. and center<14480.:
				clear=.49 if not fore else .96
			elif not fore and ((center>1760. and center<2480.) or (center>3590. and center<4300.)):
				clear=.22 # a wall shadow, not a row across the stones
			elif center<385. and not fore:
				clear=.34
			var island=.91+.23*sin(center*.014+(.8 if fore else -1.2))+.13*cos(center*.037)
			if chance.randf()>habitat_ink[0]*island*clear:continue
			var form=chance.randi_range(0,3)
			var reach=chance.randf_range(16.,54.)
			var bg=shade(terrain,center,2.1 if fore else .9)
			var patch_depth=chance.randf_range(48.,69.) if fore else chance.randf_range(-77.,-43.)
			var size=habitat_ink[1]*chance.randf_range(.75,1.39)*(1.26 if fore and center>1700. else 1.)
			var soil:Color=habitat_ink[2].lerp(NEAR_SOIL if fore else FAR_SOIL,.34)
			var sun=.5+.28*sin(center*.012)+.22*cos(center*.029)
			var green:Color=habitat_ink[3].lerp(habitat_ink[4],.19+.61*sun)
			var tufts=[]
			var count=chance.randi_range(3,6) if center<1700. else chance.randi_range(2,4)
			for j in count:
				var t=chance.randf_range(-1.,1.)
				var x=center+t*reach
				var depth=patch_depth+bg+chance.randf_range(-9.,9.)+5.*sin(t*2.+form)
				depth=clampf(depth,38.,86.) if fore else clampf(depth,-87.,-35.)
				var h=(1.-.43*absf(t))*size*chance.randf_range(.86,1.35)
				tufts.append(Vector4(x,terrain.floor_at(x)+depth,h,depth))
			tufts.sort_custom(func(a,b):return a.w<b.w)
			for tuft in tufts:
				if tuft.x<lo or tuft.x>=hi:continue
				# Leave the timber silhouette clear, including wind at its ends.
				if tuft.x>4860. and tuft.x<5680.:continue
				if not fore and tuft.x>-225. and tuft.x<124.:continue
				clump(mesh,chance,Vector2(tuft.x,tuft.y),tuft.z,form,soil,green,fore,tuft.w)

static func clump(mesh, chance, p:Vector2, size:float, form:int, soil:Color, green:Color, fore:bool, depth:float):
	var direction=chance.randf_range(-.54,.54)
	# A broken wedge of shade anchors the fan. Keep it on the shoulder.
	mesh.base=p
	var root=soil.lerp(Color("263f26"),.76)
	var shadow=Color(root,.56)
	var clear=Color(root,0.)
	var span=clampf(19.*size,9.,26.)
	var left=p+Vector2(-span,1.)
	var right=p+Vector2(span*.8,2.)
	mix_tri(mesh,left,p+Vector2(2.,-8.),p,clear,clear,shadow)
	mix_tri(mesh,p,p+Vector2(2.,-8.),right,shadow,clear,clear)
	mix_tri(mesh,left,p,p+Vector2(-3.,6.),clear,shadow,clear)
	mix_tri(mesh,p,p+Vector2(-3.,6.),right,shadow,clear,clear)
	# Small ground leaves at the cottage ease the transition to the painted hill.
	if p.x<1700.:
		for j in 7:
			var a=p+Vector2(sin(j*2.4+p.x)*span*1.38,cos(j+p.x)*5.)
			var b=a+Vector2(5.+j,-3.-(j%4))
			var tint=green.lerp(Color("c4b54e"),.12*(j%4))
			mix_tri(mesh,a,a+Vector2(3.,-5.),b,soil,tint,tint)
			mix_tri(mesh,a,b,a+Vector2(6.,1.),root,tint,soil)
	for j in chance.randi_range(3,6):
		var u=chance.randf_range(-1.,1.)
		var q=p+Vector2(u*6.8,chance.randf_range(-3.,4.)+absf(u)*4.)
		mesh.base=q
		var h=chance.randf_range(15.,39.)*size
		var bend=u*chance.randf_range(.31,.88)+direction
		var w=chance.randf_range(1.85,3.65)
		match form:
			0: # shy new flush, fine and upright
				bend*=.51
				h*=1.15
				w*=.69
			1: # bowed roadside sedge
				bend*=1.66
				w*=1.16
			2: # prostrate, darker broad-leaved layer at the edge
				bend*=2.6
				h*=.58
				w*=1.4
			3: # open, asymmetrical mixture, taller on just one side
				h*=1.+u*.42
				bend*=1.25
		if fore:h=minf(h,maxf(6.,depth-17.))
		var leaf=green.lerp(root,chance.randf_range(-.16,.38))
		if j==1:leaf=leaf.lerp(Color("d5c761"),.49)
		ribbon(mesh,q,h,bend,maxf(.9,w*sqrt(size)),root,leaf)

static func ribbon(mesh,p:Vector2,h:float,bend:float,w:float,soil:Color,leaf:Color):
	# A tapering arc, with diffuse roots fading into the painted earth. Two
	# width and height transitions are enough at the gameplay camera scale.
	var m=p+Vector2(h*bend*.28,-h*.54)
	var n=p+Vector2(h*bend*.67,-h*(.88-.08*absf(bend)))
	var tip=p+Vector2(h*bend,-h*(1.-.17*absf(bend)))
	var a=Vector2(w*.38,0.)
	var b=Vector2(w,minf(.58,absf(bend)*.48)*signf(bend))
	var c=b*.57
	var dim=soil.lerp(leaf,.47)
	var heel=Color(soil,.83)
	mix_tri(mesh,p-a,p+a,m+b,heel,heel,dim)
	mix_tri(mesh,p-a,m+b,m-b,heel,dim,dim)
	mix_tri(mesh,m-b,m+b,n+c,dim,dim,leaf)
	mix_tri(mesh,m-b,n+c,n-c,dim,leaf,leaf)
	mix_tri(mesh,n-c,n+c,tip,leaf,leaf,leaf.lerp(Color("dfcf78"),.36))

static func mix_tri(mesh,a:Vector2,b:Vector2,c:Vector2,lo:Color,mid:Color,hi:Color):
	mesh.points.append(a)
	mesh.points.append(b)
	mesh.points.append(c)
	for j in 3:mesh.roots.append(mesh.base)
	mesh.colors.append(lo)
	mesh.colors.append(mid)
	mesh.colors.append(hi)

static func underleaf(mesh,root:Vector2,seed:int,height:float,green:Color):
	# A few low, asymmetric blades beneath a flower, not a second tall grass fringe.
	var r=RandomNumberGenerator.new()
	r.seed=seed
	for j in r.randi_range(1,3):
		# One short blade crosses the stem on the camera side of the root.
		var q=root+Vector2(r.randf_range(-7.,7.),r.randf_range(-3.,6.))
		if j==0:q=root+Vector2((q.x-root.x)*.25,4.)
		mesh.base=q
		var h=height*r.randf_range(.45,1.17)
		var lean=r.randf_range(-1.26,1.32)
		if j==0:lean=clampf((root.x-q.x)*3./h,-.55,.55)
		ribbon(mesh,q,h,lean,r.randf_range(1.1,2.8),Color("707449"),green)
	mesh.base=root

