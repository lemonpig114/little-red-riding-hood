extends MeshInstance2D
# Tessellate only the visible region. Mesh UVs sample the original camera bake.
static var grids={}
func setup(tex:Texture2D,offset:Vector2,crop:Rect2,stride:int,wind_shader:Shader):
	texture=tex
	var key=[tex.get_size(),offset,crop,stride]
	if not grids.has(key):
		var vertices=PackedVector2Array()
		var coords=PackedVector2Array()
		var indices=PackedInt32Array()
		var cols=ceili(crop.size.x/stride)+1
		var rows=ceili(crop.size.y/stride)+1
		for y in rows:
			for x in cols:
				var p=crop.position+Vector2(x,y)*crop.size/Vector2(cols-1,rows-1)
				vertices.append(p+offset)
				coords.append(p/tex.get_size())
				if x>0 and y>0:
					var i=y*cols+x
					indices.append_array(PackedInt32Array([i-cols-1,i-cols,i,i-cols-1,i,i-1]))
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_TEX_UV]=coords
		arrays[Mesh.ARRAY_INDEX]=indices
		var grid=ArrayMesh.new()
		grid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		grids[key]=grid
	mesh=grids[key]
	material=ShaderMaterial.new()
	material.shader=wind_shader
