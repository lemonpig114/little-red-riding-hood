extends RefCounted

const ROAD=[[22600,14],[22900,14],[23350,92],[23700,101],[24100,60]]
var air
var night=ColorRect.new()
var current
var water_sprite
var river=preload("river.gd").new()
var bridge=preload("live_bridge.gd").new()
var reeds
var heavens=[]
var clock_x=0.

func build(s):
	# No cross-dissolve: the last plane of the continuous hill is the sky here.
	# The old hill and the return-to-cottage sky share a single light clock.
	for pair in [[s.sky.air,Vector2(10000,11000)],[s.fork.hill.backdrop[0][0],Vector2(2020,3020)]]:
		var paint=ShaderMaterial.new()
		paint.shader=preload("ford_evening.gdshader")
		paint.set_shader_parameter("painted",pair[1])
		pair[0].material=paint
		heavens.append(paint)
	var plates=preload("ford2_plates.gd")
	for plate in plates.PLATES:
		if plate[0] in ["ford2_span","ford2_reveal","ford2_rail"]:continue
		var ink=s.art(plate[0],plate[1],plate[2],plate[3])
		ink.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if plate[0]=="ford2_flow_base":
			water_sprite=ink
			current=ShaderMaterial.new()
			current.shader=preload("ford_hydro.gdshader")
			current.set_shader_parameter("hydro",preload("art/ford2_hydro_map.png"))
			current.set_shader_parameter("mirror",preload("art/ford_arch.png"))
			current.set_shader_parameter("plate_origin",plates.WATER_ORIGIN)
			current.set_shader_parameter("atlas_size",plates.WATER_SIZE)
			ink.material=current
	# Preserve only the two feathered dirt joins of the old painting.
	for offset in [0,2336]:
		var approach=s.art("ford2_span",20316+offset,-74,-6)
		approach.region_enabled=true
		approach.region_rect=Rect2(offset,0,232,approach.texture.get_height())
		approach.region_filter_clip_enabled=true
	s.add_child(bridge)
	bridge.build()
	reeds=preload("ford_reeds.gd").new()
	reeds.build()
	s.add_child(reeds)
	# The outer margin of the new bank is identical to the lane at this position.
	var east=s.art("east_lane",23012,-280,-3)
	east.region_enabled=true
	east.region_rect=Rect2(412,0,east.texture.get_width()-412,east.texture.get_height())
	east.region_filter_clip_enabled=true
	for a in [["twin",22790,.96],["birch",23070,1.08],["apple",23580,1.04],["birch",24020,.99],["twin",24520,1.15]]:
		s.tree(a[0],a[1],a[2],-12)
	s.fence(22940,6)
	air=CanvasModulate.new()
	s.add_child(air)
	# Grade the composited landscape, including unshaded scenery, below the UI.
	var layer=CanvasLayer.new()
	layer.layer=1
	s.add_child(layer)
	layer.add_child(night)
	night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	night.mouse_filter=Control.MOUSE_FILTER_IGNORE
	night.material=ShaderMaterial.new()
	night.material.shader=preload("blue_hour.gdshader")
	night.hide()

func frame(s,target):
	var x=s.hero.position.x
	var wide=smoothstep(19620.,21300.,x)*(1.-smoothstep(21750.,23450.,x))
	s.cam.zoom*=1.-.28*wide
	return s.gate.frame(s,target+Vector2(88,116)*wide)

func suspend_road_views(s):
	# UPDATE_ALWAYS ignores the visibility of the original road sprites.
	if s.midground:s.midground.suspend()
	river.survey.render_target_update_mode=SubViewport.UPDATE_DISABLED

func light(s,draw_road:=true):
	# Furthest belongs to this play-through. A new launch starts in morning light.
	# A change of direction moves scenery, not the sun's colour or birdsong.
	var x=s.furthest
	var dusk=smoothstep(16900.,21100.,x)
	# Keep low sun for the descent beyond the current east-bank endpoint.
	var late=smoothstep(21950.,26200.,x)
	var twilight=smoothstep(24050.,26850.,x)
	night.visible=twilight>0. and s.spur.mode==s.spur.ROAD
	if clock_x!=x:
		night.material.set_shader_parameter("amount",twilight)
		clock_x=x
		var morning=1.-smoothstep(0.,7200.,x)
		air.color=Color.WHITE.lerp(Color("fff5e6"),morning).lerp(Color("ffecd8"),dusk).lerp(Color("dfbdc4"),late)
		air.color=air.color.lerp(Color("ab95a5"),smoothstep(24200.,26890.,x))
		for paint in heavens:
			paint.set_shader_parameter("dusk",dusk)
			paint.set_shader_parameter("late",late)
	s.daylight.update_sun(s,dusk,late)
	if draw_road:bridge.sync(s,dusk)
	if s.midground:s.midground.sync(s,dusk,late,draw_road)
	if not draw_road:
		river.survey.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	s.birds.volume_db=-12.-smoothstep(18600.,21200.,clock_x)*14.-smoothstep(24400.,26130.,s.hero.position.x)*44.
	var c=s.cam.position
	# Keep the animated layers ready one screen margin before their first pixel.
	var half_width=s.get_viewport_rect().size.x*.5/s.cam.zoom.x
	var margin=half_width+384.
	water_sprite.visible=c.x+margin>water_sprite.position.x and c.x-margin<water_sprite.position.x+water_sprite.texture.get_width()
	river.sync(s,water_sprite.visible)
	if water_sprite.visible:
		current.set_shader_parameter("seconds",s.time)
		reeds.material.set_shader_parameter("seconds",s.time)
