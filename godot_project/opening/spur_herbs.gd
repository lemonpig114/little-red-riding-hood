extends "res://valley/wildflowers.gd"

# Both instances use the physical road's original coordinates for wind.
func build(path):
	rng.seed=70089
	for i in 126:
		var x=rng.randf_range(14237.,16322.)
		var front=i%3==0
		var dense=.5+.5*sin(x*.024)
		var size=(.52 if front else 1.)*(.63+dense*.54)
		for j in 15:
			var u=x+rng.randf_range(-27.,27.)
			base=Vector2(u,path.floor_y(u)+(38. if front else -34.)+rng.randf_range(-5.,5.))
			var green=Color("485423").lerp(Color("a9a849"),rng.randf())
			blade(base,Vector2(rng.randf_range(-29.,29.),-rng.randf_range(12.,48.))*size,rng.randf_range(2.,6.)*size,green)
	for patch in [[14366,0,4],[14599,2,5],[14860,3,7],[15125,3,4],[15354,1,5],
			[15490,3,6],[15682,0,4],[15722,2,6],[15860,3,7],[16122,1,6],[16232,0,6]]:
		for j in patch[2]:
			var x=patch[0]+rng.randf_range(-38.,38.)
			base=Vector2(x,path.floor_y(x)-36.)
			stalk(rng.randf_range(41.,82.),patch[1])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=roots
	arrays[Mesh.ARRAY_COLOR]=colors
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	material=ShaderMaterial.new()
	material.shader=preload("meadow.gdshader")
	points.clear()
	roots.clear()
	colors.clear()
