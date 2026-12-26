extends SceneTree
const INPUT="res://../exports/dawn/live/"
func _initialize():
	var file=FileAccess.open(INPUT+"span.bin",FileAccess.READ)
	var n=file.get_32()
	var count=file.get_32()
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var pos=file.get_buffer(12*n).to_float32_array()
	var normals=file.get_buffer(12*n).to_float32_array()
	var tags=file.get_buffer(8*n).to_float32_array()
	var colors=file.get_buffer(16*n).to_float32_array()
	var vertices=PackedVector3Array()
	var directions=PackedVector3Array()
	var uv=PackedVector2Array()
	var ink=PackedColorArray()
	for i in n:
		vertices.append(Vector3(pos[3*i],pos[3*i+1],pos[3*i+2]))
		directions.append(Vector3(normals[3*i],normals[3*i+1],normals[3*i+2]).normalized())
		uv.append(Vector2(tags[2*i],tags[2*i+1]))
		ink.append(Color(colors[4*i],colors[4*i+1],colors[4*i+2]))
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=directions
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=ink
	arrays[Mesh.ARRAY_INDEX]=file.get_buffer(4*count).to_int32_array()
	var bridge=ArrayMesh.new()
	bridge.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	assert(ResourceSaver.save(bridge,"res://opening/bridge_mesh.res",ResourceSaver.FLAG_COMPRESS)==OK)
	for label in ["paint","visible"]:
		var fmt=Image.FORMAT_RGBA8 if label=="paint" else Image.FORMAT_L8
		var img=Image.create_from_data(2560,720,false,fmt,FileAccess.get_file_as_bytes(INPUT+label+".bin"))
		assert(ResourceSaver.save(img,"res://opening/bridge_"+label+".res",ResourceSaver.FLAG_COMPRESS)==OK)
	print("Bridge packed ",bridge.get_aabb())
	quit()
