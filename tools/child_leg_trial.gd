extends SceneTree
# All layers share the source canvas; left and right refer to the viewer.

const EDGES = [
	[Vector2(420,1189),Vector2(440,1155),Vector2(463,1156),Vector2(473,1166),Vector2(489,1169),Vector2(504,1165),Vector2(519,1170),Vector2(507,1190)],
	[Vector2(563,1193),Vector2(580,1154),Vector2(583,1139),Vector2(606,1143),Vector2(622,1139),Vector2(625,1162),Vector2(646,1169),Vector2(642,1192)]
]
func _init():
	var folder = OS.get_cmdline_user_args()[0] + "/"
	var src = Image.load_from_file(folder+"side_concept_10.png")
	assert(src.get_size()==Vector2i(1024,1536))
	var body = src.duplicate()
	var back = Image.create(1024,1536,false,Image.FORMAT_RGBA8)
	var legs = [back.duplicate(),back.duplicate()]
	var hits = 0
	var misses = 0
	for k in 2:
		var edge = EDGES[k]
		var shape = PackedVector2Array(edge)
		shape.append_array(PackedVector2Array([Vector2(535 if k==0 else 780,1200),Vector2(535 if k==0 else 780,1536),Vector2(330 if k==0 else 535,1536),Vector2(330 if k==0 else 535,1200)]))
		for y in range(1050,1536):
			var l = roundi(edge[0].x + (edge[1].x-edge[0].x)*(y-edge[0].y)/(edge[1].y-edge[0].y)) if y>=edge[1].y else roundi(edge[1].x+(edge[1].y-y)*0.25)
			var r = roundi(edge[-1].x+(edge[-1].y-y)*(0.24 if k==0 else 0.17))
			for x in range(330 if k==0 else 535,535 if k==0 else 780):
				if Geometry2D.is_point_in_polygon(Vector2(x,y),shape):
					legs[k].set_pixel(x,y,src.get_pixel(x,y))
					body.set_pixel(x,y,Color.TRANSPARENT)
					if y < (1189 if k==0 else 1192):
						# Continue the ivory underskirt behind the moving limb.
						var sx = (382 if k==0 else 662) + (x%24)
						back.set_pixel(x,y,src.get_pixel(sx,1185 if y==(1188 if k==0 else 1191) else mini(y,1182)))
				elif y<edge[0].y and x>=l and x<=r and body.get_pixel(x,y).a>0.98:
					var u = float(x-l)/maxi(1,r-l)
					legs[k].set_pixel(x,y,src.get_pixel(roundi(lerpf(420 if k==0 else 561,500 if k==0 else 637,u)),1199))
	var composite = back.duplicate()
	for layer in [legs[1],legs[0],body]:
		composite.blend_rect(layer,Rect2i(Vector2i.ZERO,src.get_size()),Vector2i.ZERO)
	var worst = 0
	for y in range(1050,1536):
		for x in range(330,780):
			var delta = composite.get_pixel(x,y)-src.get_pixel(x,y)
			if src.get_pixel(x,y).a>0.9: worst=maxi(worst,roundi(255*maxf(absf(delta.r),maxf(absf(delta.g),absf(delta.b)))))
			var p = body.get_pixel(x,y)
			if p.a==0:
				p=legs[0].get_pixel(x,y) if x<535 else legs[1].get_pixel(x,y)
			if p.a>0.1 and p!=src.get_pixel(x,y): misses+=1
	for k in 2:
		for angle in [-15,-10,0,10,15]:
			var pivot = Vector2(480 if k==0 else 610,1110)
			for x in range(-22,23):
				for y in range(20,102):
					var local = Vector2(x-y*(0.21 if k==0 else 0.11),y)
					var pt = Vector2i(pivot+local.rotated(deg_to_rad(angle)))
					if maxf(body.get_pixelv(pt).a,maxf(back.get_pixelv(pt).a,legs[k].get_pixelv(Vector2i(pivot+local)).a))<0.9: hits+=1
	print("Composited max RGB delta at alpha>90%: ",worst)
	print("Visible color mismatches: ",misses," swing centerline holes: ",hits)
	var out = folder+"split_10/"
	DirAccess.make_dir_recursive_absolute(out)
	for pair in [["body",body],["leg_left",legs[0]],["leg_right",legs[1]],["underskirt",back]]:
		var status = pair[1].save_png(out+pair[0]+".png")
		assert(status==OK)
	quit()


