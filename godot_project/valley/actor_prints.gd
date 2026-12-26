extends Node2D

# A single alpha union prevents overlapping paper cutouts from casting twice.
const PIVOT=Vector2(416,464)
const VIEW=Vector2i(832,576)
const PRINT=preload("actor_print.gdshader")
var portal
var view=SubViewport.new()
var hero
var parts=[]
var actors={}
var rays=PhysicsRayQueryParameters2D.new()
var contact
var contact_visible=false
var old_positions={}
var captured_tick=-1

func begin_tick():
	old_positions.clear()
	if Engine.max_fps<=Engine.physics_ticks_per_second:return
	captured_tick=Engine.get_physics_frames()
	old_positions[portal.game.hero]=portal.game.hero.position
	for mob in portal.game.mobs:old_positions[mob]=mob.position

func restore_contact():
	if is_instance_valid(contact):contact.visible=contact_visible

func _exit_tree():
	restore_contact()

func _ready():
	# These polygons are reprojected at draw time, never interpolate them twice.
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	z_index=-3
	process_priority=20
	view.size=VIEW
	view.disable_3d=true
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	rays.collision_mask=15
	rays.hit_from_inside=false

func bind(h):
	restore_contact()
	hero=h
	contact=hero.get_node_or_null("GroundContactShadow")
	if contact:
		contact_visible=contact.visible
		# The original two independent shoe contacts remain in the story.
		if portal.game.opening_traveller:contact.hide()
	for pair in parts:pair[1].queue_free()
	parts.clear()
	rays.exclude=[hero.get_rid()]
	for src in h.rig_root.find_children("*","CanvasItem",true,false):
		if not (src is Sprite2D or src is Polygon2D) or not src.texture:continue
		var dst
		if src is Sprite2D:
			dst=Sprite2D.new()
			dst.centered=src.centered
		else:
			dst=Polygon2D.new()
			dst.polygon=src.polygon
			dst.uv=src.uv
			dst.polygons=src.polygons
			dst.internal_vertex_count=src.internal_vertex_count
			dst.material=src.material
		view.add_child(dst)
		parts.append([src,dst])

func silhouette():
	for pair in parts:
		var src=pair[0]
		var dst=pair[1]
		dst.visible=is_instance_valid(src) and src.is_visible_in_tree()
		if not dst.visible:continue
		dst.texture=src.texture
		if src is Sprite2D:
			dst.flip_h=src.flip_h
			dst.flip_v=src.flip_v
			dst.offset=src.offset
		var t=src.global_transform
		t.origin+=PIVOT-hero.global_position
		dst.transform=t

func make_print(lamp):
	var p=Polygon2D.new()
	p.material=ShaderMaterial.new()
	p.material.shader=PRINT
	p.material.set_shader_parameter("lamp",lamp)
	p.material.set_shader_parameter("canopy",portal.vista.grove.canopy)
	add_child(p)
	return p

func ground_at(x,y):
	rays.from=Vector2(x,y-14.)
	rays.to=Vector2(x,y+860.)
	var hit=get_world_2d().direct_space_state.intersect_ray(rays)
	if not hit.is_empty() and hit.normal.y<-.35:return hit.position.y
	if x>=portal.EDGE and x<=portal.BRIDGE_END:return portal.DECK_Y
	return portal.game.floor_at(x)

func receiver(foot):
	var heights=PackedFloat32Array()
	heights.resize(33)
	var limits=Vector2(-640,640)
	if foot.x>=portal.EDGE+640. and foot.x<=portal.BRIDGE_END-640. and absf(foot.y-portal.DECK_Y)<1.:
		return [heights,limits]
	for side in [-1,1]:
		var prev=foot.y
		for i in range(1,17):
			var x=foot.x+side*i*40.
			var y=ground_at(x,prev)
			if absf(y-prev)>45.:
				# Stop at the lip of the current platform.
				var edge=(i-1)*40.
				for step in [20.,10.,5.,2.5]:
					if absf(ground_at(foot.x+side*(edge+step),prev)-prev)<35.:edge+=step
				if side<0:limits.x=-edge
				else:limits.y=edge
				heights[16+i*side]=prev-foot.y
				break
			heights[16+i*side]=y-foot.y
			prev=y
	return [heights,limits]

func project(actor,light,wick):
	var human=actor==hero
	var image=null if human else (actor.hedgehog.image if actor.hedgehog else actor.crow.image if actor.crow else actor.rabbit.image)
	var pair=actors.get(actor)
	if pair==null:
		pair=[make_print(false),make_print(true)]
		actors[actor]=pair
	var pos=actor.position
	if captured_tick==Engine.get_physics_frames() and old_positions.has(actor):
		pos=old_positions[actor].lerp(pos,Engine.get_physics_interpolation_fraction())
	if not actor.is_visible_in_tree() or absf(pos.x-portal.game.camera.position.x)>2100.:
		for p in pair:p.hide()
		return
	var foot=Vector2(pos.x,ground_at(pos.x,pos.y))
	var lift=maxf(0.,foot.y-pos.y)
	var fade=(1.-smoothstep(24.,560.,lift))*(1. if human else image.modulate.a)
	if fade<=0.:
		for p in pair:p.hide()
		return
	var mask=view.get_texture() if human else image.texture
	var size=Vector2(VIEW) if human else image.texture.get_size()*image.scale
	var pivot=PIVOT/size if human else Vector2(.5,.5)-image.position/size
	if not human and actor.hedgehog:
		pivot-=image.offset/image.texture.get_size()
	var atlas_rect=Vector4(0.,0.,1.,1.)
	if mask is AtlasTexture:
		# The atlas contains cropped cels. Preserve the source pivot, and
		# reject samples beyond its region before they hit another bird.
		var region=mask.region
		pivot=(pivot*mask.get_size()-mask.margin.position)/region.size
		size=region.size*image.scale
		var span=mask.atlas.get_size()
		atlas_rect=Vector4(region.position.x/span.x,region.position.y/span.y,region.size.x/span.x,region.size.y/span.y)
		mask=mask.atlas
	if not human and image.flip_h:size.x*=-1.
	var track
	var loss=portal.game.daylight_loss
	for i in 2:
		var p=pair[i]
		var toward=light
		var energy=lerpf(.54,.35,smoothstep(.50,.75,loss))
		var height=maxf(20.,foot.y-wick.y)
		if i==1:
			toward=Vector3(wick.x-foot.x,-height,35.).normalized()
			energy=portal.lamp_power*.53*(1.-smoothstep(65.,470.,absf(wick.x-foot.x)))
			if foot.y-wick.y<28.:energy=0.
		p.visible=energy>.005
		if not p.visible:continue
		if track==null:track=receiver(foot)
		# Compress long grazing casts to fit the painted walkable strip.
		var cast=Vector2(-toward.x,-toward.z*.20)/maxf(.16,-toward.y)
		cast/=maxf(1.,absf(cast.x)/1.55)
		cast.y=signf(cast.y)*maxf(.069,absf(cast.y))
		p.position=foot
		var reach=lift+(410. if human else 322. if actor.hedgehog else 240.)
		var margin=340. if human else 200.
		var end=cast.x*reach*(2. if i else 1.)
		var lo=maxf(track[1].x,minf(0.,end)-margin)
		var hi=minf(track[1].y,maxf(0.,end)+margin)
		if hi-lo<1.:
			p.hide()
			continue
		var top=track[0][0]
		var bottom=top
		for y in track[0]:
			top=minf(top,y)
			bottom=maxf(bottom,y)
		top-=121. if cast.y<0. else 8.
		bottom+=121. if cast.y>0. else 8.
		p.polygon=PackedVector2Array([Vector2(lo,top),Vector2(hi,top),Vector2(hi,bottom),Vector2(lo,bottom)])
		if not human and actor.rabbit:
			preload("res://scripts/animal_frames.gd").sync_shadow(image.material,p.material)
		var values={"mask_tex":mask,"mask_rect":atlas_rect,"pivot":pivot,"inv_size":Vector2.ONE/size,"cast":cast,
			"foot":foot,"lift":lift,"power":energy,"fade":fade,"day_loss":loss,
			"ground":track[0],"limits":track[1],"lamp_height":height}
		for key in values:p.material.set_shader_parameter(key,values[key])

func _process(_dt):
	var g=portal.game
	if not is_instance_valid(g.hero) or g.map:return
	if not is_instance_valid(hero) or hero!=g.hero:bind(g.hero)
	modulate.a=portal.modulate.a*portal.vista.modulate.a
	if contact and g.opening_traveller:contact.visible=contact_visible and modulate.a<.01
	var key=portal.vista.grove.canvas_sun()
	var wick=portal.lamp.transform*Vector2(0.,108.)
	for actor in actors.keys():
		if not is_instance_valid(actor) or (actor!=hero and not g.mobs.has(actor)):
			for p in actors[actor]:p.queue_free()
			actors.erase(actor)
	project(hero,key,wick)
	var casting=modulate.a>.001 and (actors[hero][0].visible or actors[hero][1].visible)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS if casting else SubViewport.UPDATE_DISABLED
	if casting:silhouette()
	for mob in g.mobs:
		if mob.rabbit or mob.crow or mob.hedgehog:project(mob,key,wick)
