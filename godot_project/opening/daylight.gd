extends Node2D
# World-space road receiver. Depth here is distance across the painted road,
# so every tree shares the same projection even as its root rises with the slope.
const WEST=21800.
const EAST=28800.
const STRIP=Vector2(3500,144)
const PIVOT=Vector2(165,262)
var enabled=true
var shafts=true
var strength=1.
var trees=[]
var sheets=[]
var parts=[]
var wood
var actor
var ground
var platforms=[]
var haze
var bounce
var cast=Vector2.ZERO
var ambient=Color.WHITE
var direct=Color.WHITE
var active=false
var skies=[]
var sky_time=0.
var foliage=[]
var last_ray=Vector2.ZERO
var last_warmth=-1.
var solar=preload("solar_clock.gd").new()
var wolf_print=Sprite2D.new()

func layer(size):
	var v=SubViewport.new()
	v.size=Vector2i(size)
	v.world_2d=World2D.new()
	v.transparent_bg=true
	v.disable_3d=true
	v.gui_disable_input=true
	v.render_target_update_mode=SubViewport.UPDATE_DISABLED
	v.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(v)
	return v

func receiver(s,top,bottom,z,shader,start=WEST,end=EAST):
	var vertices=PackedVector2Array()
	var coords=PackedVector2Array()
	var indices=PackedInt32Array()
	for i in range(int((end-start)/20.)+1):
		var x=start+i*20.
		for dy in [top,bottom]:
			vertices.append(Vector2(x,s.floor_at(x)+dy))
			coords.append(Vector2(x,dy))
		var n=2*i
		if n>0:indices.append_array([n-2,n-1,n,n,n-1,n+1])
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_TEX_UV]=coords
	data[Mesh.ARRAY_INDEX]=indices
	var band=MeshInstance2D.new()
	band.mesh=ArrayMesh.new()
	band.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	band.z_index=z
	band.material=ShaderMaterial.new()
	band.material.shader=shader
	band.material.set_shader_parameter("wood",wood.get_texture())
	band.material.set_shader_parameter("slice",Vector2(WEST,EAST-WEST))
	add_child(band)
	return band

func build(s):
	skies=[s.fork.hill.backdrop[3][0].material,s.crossing.current]
	for sky in skies:sky.set_shader_parameter("cloud_bank",preload("art/ford_clouds.png"))
	wood=layer(STRIP)
	actor=layer(Vector2(320,296))
	for sheet in s.village_linen.get_children():
		if not sheet is MeshInstance2D:continue
		var proxy=MeshInstance2D.new()
		proxy.mesh=sheet.mesh
		proxy.material=ShaderMaterial.new()
		proxy.material.shader=preload("linen_cast.gdshader")
		for param in ["style","size_px"]:
			proxy.material.set_shader_parameter(param,sheet.material.get_shader_parameter(param))
		proxy.material.set_shader_parameter("origin",Vector2(sheet.position.x,s.floor_at(sheet.position.x+sheet.texture.get_width()*.5)))
		wood.add_child(proxy)
		sheets.append(proxy)
	var bark_ink=s.paint.duplicate()
	foliage.append(bark_ink)
	for leaves in s.trees:
		var crown=leaves.get_parent()
		var trunk=crown.get_parent()
		trunk.material=bark_ink
		foliage.append(crown.material)
		foliage.append(leaves.surface)
		var bark=Sprite2D.new()
		bark.texture=trunk.texture
		bark.centered=false
		bark.offset=trunk.offset
		wood.add_child(bark)
		var canopy=MeshInstance2D.new()
		canopy.mesh=crown.mesh
		canopy.texture=crown.texture
		canopy.material=ShaderMaterial.new()
		canopy.material.shader=preload("sun_crown.gdshader")
		canopy.material.set_shader_parameter("root",trunk.position)
		canopy.material.set_shader_parameter("size_factor",trunk.scale.x)
		wood.add_child(canopy)
		trees.append([trunk,bark,canopy])
	# Render one union of the current rig's textured pieces. Overlaps cast once.
	for parent in [s.hero,s.basket]:
		var sources=parent.find_children("*","Sprite2D",true,false)+parent.find_children("*","Polygon2D",true,false)
		if parent==s.basket:sources.append(parent)
		for source in sources:
			if not source.texture:continue
			var copy
			if source is Sprite2D:
				copy=Sprite2D.new()
				copy.centered=source.centered
				copy.offset=source.offset
				copy.flip_h=source.flip_h
				copy.flip_v=source.flip_v
			else:
				copy=Polygon2D.new()
				copy.polygon=source.polygon
				copy.uv=source.uv
				copy.polygons=source.polygons
				copy.internal_vertex_count=source.internal_vertex_count
				copy.material=source.material
			copy.texture=source.texture
			actor.add_child(copy)
			parts.append([source,copy])
	ground=receiver(s,-94.,102.,-1,preload("sun_ground.gdshader"),-1200.,EAST)
	ground.material.set_shader_parameter("silhouette",actor.get_texture())
	ground.material.set_shader_parameter("pivot",PIVOT)
	ground.material.set_shader_parameter("masonry",preload("art/wall.png"))
	ground.material.set_shader_parameter("timber",preload("art/washout.png"))
	# The walkable tops lie above the soil at the bottom of the hollow.
	for ledge in [Vector3(1780,-117,672),Vector3(3610,-207,672),Vector3(4910,55,720)]:
		var top=Polygon2D.new()
		top.position=Vector2(ledge.x,ledge.y)
		top.z_index=-1
		top.polygon=PackedVector2Array([Vector2(0,-2),Vector2(ledge.z,-2),Vector2(ledge.z,36),Vector2(0,36)])
		top.uv=top.polygon
		top.material=ground.material.duplicate()
		top.material.set_shader_parameter("silhouette",actor.get_texture())
		top.material.set_shader_parameter("wood",wood.get_texture())
		top.material.set_shader_parameter("ledge",ledge)
		add_child(top)
		platforms.append(top)
	s.stranger.shadow.add_child(wolf_print)
	wolf_print.material=ShaderMaterial.new()
	wolf_print.material.shader=preload("wolf_ground.gdshader")
	s.stranger.print_material=wolf_print.material
	s.stranger.breath.cast_mesh=Node2D.new()
	wolf_print.add_child(s.stranger.breath.cast_mesh)
	s.stranger.breath.cast_mesh.use_parent_material=true
	haze=receiver(s,-1080.,-42.,-16,preload("sun_air.gdshader"),-1200.,EAST)
	bounce=Sprite2D.new()
	bounce.texture=actor.get_texture()
	bounce.centered=false
	bounce.z_index=40
	bounce.material=ShaderMaterial.new()
	bounce.material.shader=preload("sun_actor.gdshader")
	bounce.material.set_shader_parameter("wood",wood.get_texture())
	bounce.material.set_shader_parameter("slice",Vector2(WEST,EAST-WEST))
	bounce.material.set_shader_parameter("pivot",PIVOT)
	add_child(bounce)
	hide()

func _physics_process(dt):
	sky_time+=dt
	for sky in skies:sky.set_shader_parameter("sky_seconds",sky_time)

func update_sun(s,dusk,late):
	var x=s.hero.position.x
	solar.sample(s.furthest)
	cast=solar.cast
	var road=enabled and s.spur.mode==s.spur.ROAD
	var amount=1. if road else 0.
	active=amount>0.
	visible=active
	actor.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	wood.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	for sky in skies:
		sky.set_shader_parameter("solar_disc",solar.disc)
		sky.set_shader_parameter("dusk",dusk)
		sky.set_shader_parameter("late",late)
		sky.set_shader_parameter("afterglow",smoothstep(24200.,26890.,s.furthest))
	var morning=1.-smoothstep(7.25,11.25,solar.hour)
	var warmth=clampf((.09+.24*morning+dusk*1.09-late*.32)*strength,0.,1.) if enabled else 0.
	if warmth!=last_warmth or (warmth>0. and last_ray!=solar.ray):
		last_ray=solar.ray
		last_warmth=warmth
		for ink in foliage:
			ink.set_shader_parameter("solar_ray",solar.ray)
			ink.set_shader_parameter("evening_light",warmth)
	ambient=Color("394960").lerp(Color("493850"),dusk).lerp(Color("41465c"),morning)
	direct=Color("fff0c4").lerp(Color("ffb867"),dusk).lerp(Color("ffce87"),morning)
	var power=amount*strength*solar.sunlight*(1.-late*.48)
	var start=clampf(snappedf(x-3500.,2.),-1200.,WEST)
	s.stranger.wolf.material.set_shader_parameter("slice_start",start)
	update_wolf(s.stranger,power)
	if not active:return
	bounce.material.set_shader_parameter("ray",solar.ray)
	for surface in [ground,bounce,haze]:
		surface.material.set_shader_parameter("slice",Vector2(start,EAST-WEST))
	var radius=s.get_viewport_rect().size.x*.5/s.cam.zoom.x
	for proxy in sheets:
		proxy.visible=start<2850.
		if not proxy.visible:continue
		proxy.material.set_shader_parameter("slice_start",start)
		proxy.material.set_shader_parameter("cast_dir",cast)
		proxy.material.set_shader_parameter("seconds",s.time)
	for row in trees:
		var trunk=row[0]
		var dx=trunk.position.x-s.cam.position.x
		row[1].visible=dx>=-radius-2150. and dx<=radius+2600.
		row[2].visible=row[1].visible
		if not row[1].visible:continue
		var k=trunk.scale.x
		# The painted verge hides the lowest 42 units of the trunk. Project
		# from the visible intersection with the rear lip, preserving the tilt.
		var anchor=Vector2(trunk.position.x,lerpf(-72.,-84.,smoothstep(13200.,14900.,trunk.position.x)))-cast*42.
		var t=Transform2D(Vector2(.5*k,0.),-cast*Vector2(.5,.6)*k,(anchor-Vector2(start,-82))*Vector2(.5,.6))
		row[1].transform=t
		row[2].transform=t
		row[2].material.set_shader_parameter("seconds",s.time)
	var h=s.hero
	for pair in parts:
		var src=pair[0]
		var dst=pair[1]
		dst.visible=src.is_visible_in_tree()
		if dst.visible:
			dst.texture=src.texture
			var t=src.global_transform
			t.origin+=PIVOT-h.position
			dst.transform=t
	var rise=maxf(0.,s.floor_at(x)-h.position.y)
	bounce.position=h.position-PIVOT
	bounce.material.set_shader_parameter("foot",Vector2(x,rise))
	bounce.material.set_shader_parameter("sky",ambient)
	ground.material.set_shader_parameter("foot",Vector2(x,rise))
	ground.material.set_shader_parameter("on_top",h.is_on_floor() and rise>20.)
	for top in platforms:
		top.visible=absf(top.position.x+350.-s.cam.position.x)<radius+450.
		if not top.visible:continue
		var ink=top.material
		ink.set_shader_parameter("foot",Vector2(x,top.position.y-h.position.y))
		ink.set_shader_parameter("slice",Vector2(start,EAST-WEST))
		ink.set_shader_parameter("cast_dir",cast)
		ink.set_shader_parameter("power",power)
		ink.set_shader_parameter("sky",ambient)
	haze.visible=shafts and ((x>17450. and s.cam.position.x-radius<21140.) or (x>5200. and x<14100.) or (x>600. and x<4150.))
	for band in [ground,haze,bounce]:
		var m=band.material
		m.set_shader_parameter("sun",direct)
		m.set_shader_parameter("cast_dir",cast)
		m.set_shader_parameter("power",power)
	ground.material.set_shader_parameter("sky",ambient)

func update_wolf(w,power):
	var wolf=w.wolf
	var base=w.shadow
	wolf_print.visible=power>0. and wolf.visible
	base.self_modulate.a=0. if wolf_print.visible else 1.
	wolf.material.set_shader_parameter("sun_power",power)
	if not wolf_print.visible:return
	wolf.material.set_shader_parameter("grove_mask",wood.get_texture())
	wolf.material.set_shader_parameter("paw",base.position)
	wolf.material.set_shader_parameter("cast",cast)
	var mesh=w.breath.visible
	wolf_print.texture=wolf.texture
	wolf_print.self_modulate.a=0. if mesh else 1.
	w.breath.cast_mesh.visible=mesh
	var lift=maxf(0.,base.position.y-(wolf.position.y+190.*wolf.transform.y.y))
	var k=wolf.scale.y/base.scale.y
	var projected=cast.rotated(-base.rotation)
	wolf_print.transform=Transform2D(Vector2(wolf.scale.x/base.scale.x,0.),-projected*k,projected*k*(190.+lift/wolf.scale.y))
	wolf_print.material.set_shader_parameter("opacity",.45*power)
	var light=(-solar.ray).rotated(-wolf.rotation)
	wolf.material.set_shader_parameter("key",Vector2(signf(wolf.scale.x)*light.x,light.y))
