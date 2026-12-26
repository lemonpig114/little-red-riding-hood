extends "roadside_flowers.gd"

const ROAD_GROWTH=preload("road_growth.gd")

func roadside(g):
	ROAD_GROWTH.scatter(self,g,-1200.,13300.)

func plant(g):
	rng.seed=204
	roadside(g)
	rng.seed=3574
	for i in 112:
		var center=rng.randf_range(370,9250) if i<84 else rng.randf_range(9250,13100)
		if (center>1780 and center<2450) or (center>3610 and center<4280):continue
		var kind=rng.randi_range(0,3)
		var n=rng.randi_range(2,6)
		var depth=rng.randf_range(-74.,-46.)
		for j in n:
			var t=rng.randf_range(-1.,1.)
			var x=center+t*66.
			var d=clampf(depth+rng.randf_range(-10.,10.)+ROAD_GROWTH.shade(g,x,1.1),-84.,-37.)
			if center<1730. or x<1730.:continue
			var ditch=x>4850. and x<5690.
			base=Vector2(x,maxf(191.,g.floor_at(x)+39.) if ditch else g.floor_at(x)+d)
			ROAD_GROWTH.underleaf(self,base,int(x*9.)+i*19,21.,Color("81904d"))
			var h=rng.randf_range(34.,84.)*(1.-.38*absf(t))
			if kind==3:h*=.82
			if ditch:h*=.42
			stalk(h,kind)
	# Small, deliberately spaced groups on the back edge of the road.
	# Keep the doorway, corner of the house and center of the laundry area open.
	rng.seed=8146
	for patch in [[384.,24.,4,0,31.],[792.,27.,4,1,38.],[1137.,21.,3,0,30.],[1601.,32.,5,0,42.]]:
		for i in patch[2]:
			var x=patch[0]+rng.randf_range(-patch[1],patch[1])
			base=Vector2(x,g.floor_at(x)-37.)
			for j in 2:
				blade(base,Vector2(rng.randf_range(-15.,15.),rng.randf_range(-23.,-11.)),2.4,Color("778649"))
			stalk(patch[4]*rng.randf_range(.75,1.15),patch[3])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=roots
	arrays[Mesh.ARRAY_INDEX]=ROAD_GROWTH.depth_indices(roots,g)
	arrays[Mesh.ARRAY_COLOR]=colors
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	material=ShaderMaterial.new()
	material.shader=preload("meadow.gdshader")
	points.clear()
	roots.clear()
	colors.clear()
