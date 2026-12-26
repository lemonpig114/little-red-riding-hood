extends SceneTree
func _initialize():
	var layers = JSON.parse_string(FileAccess.get_file_as_string("res://assets/character/red_riding_hood/layers_meta.json")).layers
	var pack = Resource.new()
	var fields = {}
	for part in layers:
		var bytes = FileAccess.get_file_as_bytes("res://../exports/relief/"+part.name+".rgba")
		assert(bytes.size() == int(part.size[0]*part.size[1])*4)
		var im = Image.create_from_data(int(part.size[0]),int(part.size[1]),false,Image.FORMAT_RGBA8,bytes)
		im.resize((im.get_width()+1)/2,(im.get_height()+1)/2,Image.INTERPOLATE_BILINEAR)
		im.generate_mipmaps()
		fields[part.name] = ImageTexture.create_from_image(im)
	pack.set_meta("fields",fields)
	var err = ResourceSaver.save(pack,"res://opening/hood_relief.res",ResourceSaver.FLAG_COMPRESS)
	print("Relief maps ",layers.size()," save ",err)
	quit(err)
