extends Node2D
# Continuous world-space layers shared by both sides of the bridge.
const Grid=preload("res://opening/wind_grid.gd")
const Woods=preload("grove/woodland.png")
const Ferns=preload("grove/understory.png")
var forest=Grid.new()
var forest_east=Grid.new()
var grove=preload("riverwood.gd").new()
var stones=Node2D.new()
var near_bank=Node2D.new()
var reveal=0.
var last_loss=0.
var play_depth=0.

func set_day_loss(loss:float):
	if last_loss==loss:return
	last_loss=loss
	grove.set_day_loss(loss)
	for plane in [forest,forest_east]:
		plane.material.set_shader_parameter("day_loss",loss)
	var tint=Color.WHITE.lerp(Color("b0a8aa"),smoothstep(.25,.50,loss)).lerp(Color("566479"),smoothstep(.50,.75,loss))
	stones.modulate=Color(tint,stones.modulate.a)
	near_bank.modulate=Color(tint,near_bank.modulate.a)

func build(portal,cut):
	reveal=1. if cut else 0.
	forest.setup(Woods,Vector2.ZERO,Rect2(Vector2.ZERO,Woods.get_size()),36,preload("post_vale.gdshader"))
	forest.scale=Vector2.ONE*2.64
	add_child(forest)
	forest_east.setup(Woods,Vector2.ZERO,Rect2(Vector2.ZERO,Woods.get_size()),36,preload("post_vale.gdshader"))
	forest_east.scale=Vector2(-2.64,2.64)
	add_child(forest_east)
	add_child(grove)
	grove.build(portal.game.camera,portal.roots)
	portal.game.paper.set_shader_parameter("canopy",grove.canopy)
	portal.add_child(grove.fg_sprite)
	grove.fg_sprite.z_index=46
	# The 3D bank bake sits between the fixed cliff and the close moving leaves.
	portal.add_child(stones)
	stones.z_index=52
	var rock=preload("grove/moss_bank.png")
	for row in [[1730,52,.46,true],[2500,91,.58,false],[3530,146,.49,true],[4050,-8,.41,false],[5600,-63,.37,true]]:
		var bank=Grid.new()
		bank.setup(rock,Vector2(-1024,0),Rect2(Vector2.ZERO,rock.get_size()),40,preload("post_vale.gdshader"))
		bank.material.set_shader_parameter("foreground",true)
		bank.position=Vector2(row[0],row[1])
		bank.scale=Vector2(-row[2] if row[3] else row[2],row[2])
		bank.modulate=Color("caddfa")
		stones.add_child(bank)
	portal.add_child(near_bank)
	near_bank.z_index=55
	for row in [[920,115,.85,false],[1940,229,.81,false],[2910,182,.78,true],[4820,75,.57,true]]:
		var patch=Grid.new()
		patch.setup(Ferns,Vector2.ZERO,Rect2(Vector2.ZERO,Ferns.get_size()),36,preload("post_vale.gdshader"))
		patch.material.set_shader_parameter("foreground",true)
		patch.scale=Vector2(-row[2] if row[3] else row[2],row[2])
		patch.position=Vector2(row[0]+(Ferns.get_width()*row[2] if row[3] else 0.),row[1])
		near_bank.add_child(patch)
	follow(portal.game.camera.position,0.,cut)

func follow(c,dt,cut):
	reveal=move_toward(reveal,1. if cut else 0.,dt*.67)
	var weight=smoothstep(750.,1800.,c.x)*smoothstep(0.,1.,reveal)
	modulate.a=weight
	stones.modulate.a=weight
	stones.position=c*Vector2(-.056,-.023)
	near_bank.modulate.a=weight
	var tile_w:float=Woods.get_width()*2.64
	var step_w:float=tile_w-12.
	var origin_x:float=-1240.+c.x*.76
	# Guarantee seamless alternating (unflipped + mirrored) coverage across the entire screen
	# at every world X (including Old Post Bridge x~5200 through Root Crown x~30400)!
	var k_left:int=int(floor((c.x-origin_x)/step_w-.5))
	var k_even:int=k_left if (posmod(k_left,2)==0) else (k_left+1)
	var k_odd:int=(k_left+1) if (posmod(k_left,2)==0) else k_left
	# Gently lower & soften distant painted woodland only high up on the mountainside (c.y < -2300)
	# so towering 3D alpine peaks open cleanly against golden morning sky.
	var summit_fade:float=smoothstep(-2300.,-3550.,c.y)
	var base_y:float=minf(-1050.+c.y*.76,c.y-820.)+summit_fade*540.
	forest.position=Vector2(origin_x+k_even*step_w,base_y)
	forest_east.position=Vector2(origin_x+(k_odd+1)*step_w,base_y)
	var forest_a:float=1.-summit_fade*.68
	forest.modulate.a=forest_a
	forest_east.modulate.a=forest_a
	var target_depth:float=0.
	var portal_node=get_parent()
	if portal_node and portal_node.game and is_instance_valid(portal_node.game.hero):
		var actor=portal_node.game.hero
		var hp:Vector2=actor.position
		# The low oak stays in the clearing. Move into the hillside along
		# the east limb, then up the long ivy. A jump alone cannot push the
		# lens through the crown when looking for the next handhold.
		var height := -hp.y*.01
		var perch := smoothstep(19300.,19650.,hp.x)*smoothstep(11.8,13.9,height)
		var east := smoothstep(20435.,21365.,hp.x)*smoothstep(14.8,18.1,height)
		var entry := (1.14*perch+9.96*east)*smoothstep(22400.,21800.,hp.x)
		# Keep the upper grove in the same plane as the meadow, including
		# where its western crowns overlap the first tree in projection.
		var climb := smoothstep(19.3,26.1,height)
		var near_ivy := smoothstep(21300.,21700.,hp.x)*smoothstep(22400.,21900.,hp.x)
		var wall := 17.9+14.1*clampf((height-18.85)/9.47,0.,1.)
		target_depth=lerpf(lerpf(entry,32.,climb),wall,near_ivy*smoothstep(13.3,16.6,height))
	if dt>=.5 or dt<=0.:
		play_depth=target_depth
	else:
		play_depth=lerpf(play_depth,target_depth,1.-exp(-5.2*dt))
	grove.visible=weight>0.001
	grove.fg_sprite.modulate.a=weight
	grove.fg_sprite.visible=grove.visible and c.x>5000.
	if grove.visible:grove.align(c,portal_node.bend,play_depth)
	near_bank.position=c*Vector2(-.145,-.05)
