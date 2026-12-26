extends Node2D
## Still scenery in the 1600 × 900 stage coordinates. No gameplay nodes here.
func build():
	var backdrop=Sprite2D.new()
	backdrop.name="EveningRoom"
	backdrop.centered=false
	const PATH="res://opening/bed_set.png"
	if ResourceLoader.exists(PATH):
		backdrop.texture=load(PATH)
	else:
		var img=Image.load_from_file(PATH)
		if img==null or img.is_empty():return
		backdrop.texture=ImageTexture.create_from_image(img)
	backdrop.scale=Vector2(1600.,900.)/backdrop.texture.get_size()
	add_child(backdrop)
