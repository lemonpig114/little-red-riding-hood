extends Node2D
# Positions are in world units. Keep collision and painted silhouettes together.
const OAK=preload("grove/oak_base.png")
const ELM=preload("grove/elm_base.png")
const STEPS=preload("grove/steps_base.png")
const SLOPE=preload("grove/slope_base.png")
const BRIDGE=preload("grove/bridge_base.png")
const ROCK=preload("grove/crag_base.png")
const SKY=preload("res://assets/courtyard/valley.png")
const THORN=1560.
const EDGE=3880.
const BRIDGE_END=6260.
const PASS_START=6400.
const PASS_WIDTH=16200.
const EXIT_ROOM3=PASS_WIDTH
const DECK_Y=-208.
# Exact Hermite knots synced 1:1 with tools/whiteflower_profile.py (x_px, y_px, dy_dx).
const PASS_KNOTS=[
	Vector3(6260.0,-208.0,0.0000),
	Vector3(6620.0,-176.0,0.1150),
	Vector3(7120.0,-122.0,0.0000),
	Vector3(7460.0,-148.0,-0.1750),
	Vector3(7780.0,-238.0,-0.2820),
	Vector3(8060.0,-318.0,-0.0950),
	Vector3(8480.0,-332.0,-0.0200),
	Vector3(8820.0,-384.0,-0.1700),
	Vector3(9120.0,-426.0,0.0000),
	Vector3(9580.0,-392.0,0.0000),
	Vector3(10080.0,-458.0,-0.1650),
	Vector3(10520.0,-516.0,-0.0550),
	Vector3(10950.0,-526.0,-0.0100),
	Vector3(11400.0,-528.0,0.0000),
	Vector3(11750.,-483.,.21),
	Vector3(12150.,-412.,0.),
	Vector3(12500.,-452.,-.19),
	Vector3(13100.,-637.,-.31),
	Vector3(13450.,-730.,-.18),
	Vector3(13800.,-762.,0.),
	Vector3(14150.,-718.,.245),
	Vector3(14750.,-532.,.255),
	Vector3(15100.,-478.,0.),
	Vector3(15500.,-505.,-.105),
	Vector3(15900.,-532.,0.),
	Vector3(16200.,-528.,0.),
]

static func pass_y(x:float)->float:
	if x<=PASS_KNOTS[0].x:return DECK_Y
	var last:Vector3=PASS_KNOTS[PASS_KNOTS.size()-1]
	if x>=last.x:return last.y
	for i in range(1,PASS_KNOTS.size()):
		var a:Vector3=PASS_KNOTS[i-1]
		var b:Vector3=PASS_KNOTS[i]
		if x<=b.x:
			var dx:=b.x-a.x
			var t:=(x-a.x)/dx
			var t2:=t*t
			var t3:=t2*t
			return (2.*t3-3.*t2+1.)*a.y+(t3-2.*t2+t)*(a.z*dx)+(-2.*t3+3.*t2)*b.y+(t3-t2)*(b.z*dx)
	return last.y
const Profile=preload("oak_profile.gd")
const ORIGIN=Vector2(1520,-1690)
const LIMB_Y=-510.
var game
var far=Node2D.new()
var veil=Node2D.new()
var vista=preload("post_vale.gd").new()
var glow=Node2D.new()
var light
var briar_open=0.
var briar=preload("briar_3d.gd").new()
var hoist=preload("hoist_3d.gd").new()
var synced_loss:=-1.0
var branch
var buttress
var boulders:Array=[]
var roots=preload("uproot.gd").new()
var bend=0.
var limb=ShaderMaterial.new()
var wind_materials={}
var granite=ShaderMaterial.new()
var lamp=preload("carriage_lamp.gd").new()
var masonry=ShaderMaterial.new()
var lamp_power:=0.
var daylight_targets=[]
var prints
var lamp_base_pos=Vector2.ZERO
var oak_sprite:Sprite2D
var steps_sprite:Sprite2D
var bridge_sprite:Sprite2D
var tips
var flowers=preload("wildflowers.gd").new()
var speed=0.
var weighted=false
var hang_load_x=-1.

func set_branch_hang(x:float)->void:
	hang_load_x=x

func place(parent,tex,x,y,w,h,color=Color.WHITE):
	var sprite=Sprite2D.new()
	sprite.texture=tex
	sprite.centered=false
	sprite.position=Vector2(x,y)
	sprite.scale=Vector2(w,h)/tex.get_size()
	sprite.modulate=color
	parent.add_child(sprite)
	return sprite

func foliage(base,tex,offset,root_y,slope=0.):
	var layer=place(base,tex,offset.x,offset.y,tex.get_width(),tex.get_height())
	layer.flip_h=base.flip_h
	var key=Vector2(root_y,slope)
	if not wind_materials.has(key):
		var mat=ShaderMaterial.new()
		mat.shader=preload("meadow.gdshader")
		mat.set_shader_parameter("root_line",key)
		wind_materials[key]=mat
	layer.material=wind_materials[key]
	return layer

func meadow(x,y,w,shade,mirror=false):
	# The meadow's walkable crest runs from (60,230) to (1740,230).
	var k=w/1680.
	var patch=place(self,ROCK,x-60*k,y-230*k,1800*k,1260*k,Color(shade))
	patch.material=granite
	patch.flip_h=mirror
	foliage(patch,preload("grove/crag_ivy.png"),Vector2.ZERO,230.)

func elm(parent,x,base,k,tint,mirror=false):
	var tree=place(parent,ELM,x,base-1690*k,2400*k,1800*k,Color(tint))
	tree.flip_h=mirror
	foliage(tree,preload("grove/elm_leaves.png"),Vector2.ZERO,-1.)

func build(g):
	game=g
	z_index=-8
	add_child(far)
	# Soft warm morning sky headroom strictly ABOVE original SKY (-1350) for high-altitude mountain climb;
	# keep original SKY (-1920,-1350,5400,3040) 100% unstretched so Rooms 0-2 look pixel-identical!
	var hi_sky=Gradient.new()
	hi_sky.colors=PackedColorArray([Color("dbe6d8"),Color("f2e4c2"),Color("fff0ce")])
	hi_sky.offsets=PackedFloat32Array([0.,.55,1.])
	var hi_sky_tex=GradientTexture2D.new()
	hi_sky_tex.gradient=hi_sky
	hi_sky_tex.fill_to=Vector2(0,1)
	place(far,hi_sky_tex,-1920,-6200,10800,4900)
	place(far,SKY,-1920,-1350,5400,3040,Color("fff0ce"))
	var sky_east=place(far,SKY,3480,-1350,5400,3040,Color("fff0ce"))
	sky_east.flip_h=true
	add_child(veil)
	elm(veil,-1870,590,1.43,"37394a52",true)
	elm(veil,-150,510,1.32,"37394a44")
	elm(veil,2740,460,1.52,"37394a58",true)
	var haze=Gradient.new()
	haze.colors=PackedColorArray([Color("ffde9a00"),Color("ffdea880"),Color("649498ee"),Color("163143")])
	haze.offsets=PackedFloat32Array([0,.42,.74,1])
	var fog=GradientTexture2D.new()
	fog.gradient=haze
	fog.fill_to=Vector2(0,1)
	place(veil,fog,-1800,-1150,34000,2300)
	add_child(vista)
	vista.build(self,g.state.cut)
	var bed=Node2D.new()
	add_child(bed)
	bed.draw.connect(draw_bed.bind(bed))
	elm(self,-400,0,1.08,"979098",true)
	limb.shader=preload("bough.gdshader")
	var oak=place(self,OAK,ORIGIN.x,ORIGIN.y,2400,2160,Color("f8e8da"))
	oak_sprite=oak
	oak.material=limb
	foliage(oak,preload("grove/oak_leaves.png"),Vector2.ZERO,-1.)
	tips=foliage(oak,preload("grove/oak_tips.png"),Vector2(980,900),-2.).material
	buttress=wood(Profile.ROOT)
	branch=wood(Profile.LIMB)
	granite.shader=preload("granite.gdshader")
	granite.set_shader_parameter("grain",preload("res://opening/midground/textures/terrain_forest_meadow.png"))
	meadow(-240,0,1370,"929599",true)
	meadow(970,0,1350,"e6d7c3")
	var slope=place(self,SLOPE,2220,-150,900,1300,Color("dfd9ce"))
	slope.material=granite
	foliage(slope,preload("grove/slope_ivy.png"),Vector2.ZERO,100.,.5)
	var steps=place(self,STEPS,2770,-275,1240,1400,Color("f4eadc"))
	steps_sprite=steps
	steps.material=granite
	foliage(steps,preload("grove/steps_0.png"),Vector2(0,425),140.)
	foliage(steps,preload("grove/steps_1.png"),Vector2(180,275),133.)
	foliage(steps,preload("grove/steps_2.png"),Vector2(600,80),150.)
	# West abutment courses extend 300 pixels into the bank.
	var bridge=place(self,BRIDGE,EDGE-300,-628,2700,1440,Color("f1e3dc"))
	masonry.shader=preload("bridge_light.gdshader")
	masonry.set_shader_parameter("canopy",vista.grove.canopy)
	bridge.material=masonry
	bridge_sprite=bridge
	foliage(bridge,preload("grove/bridge_ivy.png"),Vector2(260,305),115.)
	foliage(bridge,preload("grove/bridge_bank.png"),Vector2(120,410),182.)
	lamp_base_pos=Vector2(EDGE+2030,-544)
	lamp.position=lamp_base_pos
	add_child(lamp)
	lamp.build(vista.grove.canopy)
	g.log_at(EDGE,DECK_Y,BRIDGE_END-EDGE)
	var px:=BRIDGE_END
	while px<PASS_WIDTH:
		var nx:=minf(PASS_WIDTH,px+70.)
		g.surface(Vector2(px,pass_y(px)),Vector2(nx,pass_y(nx)))
		px=nx
	# Walkable mossy Dartmoor granite boulders at Stage 1 rock shoulder (indices 0..2) + East granite outcrops (3, 6)
	# and natural sloped oak limb curves extracted from 3D bark geometry (indices 4..5, replacing old flat shelves!).
	for slab in [Vector3(7465.,-332.,270.),Vector3(7670.,-488.,310.),Vector3(7880.,-396.,275.),
			Vector3(13950.,-970.,325.)]:
		boulders.append(g.log_at(slab.x,slab.y,slab.z))
	var wf_json_path:=ProjectSettings.globalize_path("res://valley/grove/whiteflower_interact.json")
	var wf_limbs:Array=[]
	if FileAccess.file_exists(wf_json_path):
		var wf_parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(wf_json_path))
		if typeof(wf_parsed)==TYPE_DICTIONARY:
			wf_limbs=wf_parsed.get("east_limb_curves",[])
	if wf_limbs.size()>=2:
		for limb_c in wf_limbs:
			var lpts:Array=limb_c.get("points",[])
			var lbody:=StaticBody2D.new()
			lbody.collision_layer=2
			for k in range(lpts.size()-1):
				var seg:=SegmentShape2D.new()
				seg.a=Vector2(float(lpts[k][0]),float(lpts[k][1]))
				seg.b=Vector2(float(lpts[k+1][0]),float(lpts[k+1][1]))
				var pc:=CollisionShape2D.new()
				pc.shape=seg
				pc.one_way_collision=true
				pc.one_way_collision_margin=12.0
				lbody.add_child(pc)
			g.world.add_child(lbody)
			boulders.append(lbody)
	else:
		boulders.append(g.log_at(14455.,-1085.,400.))
		boulders.append(g.log_at(15045.,-985.,320.))
	boulders.append(g.log_at(15535.,-745.,305.))
	add_child(roots)
	roots.build(g,boulders)
	g.log_at(3440,-45,465)
	g.log_at(3030,133,440)
	g.surface(Vector2(3040,150),Vector2(3040,620))
	g.surface(Vector2(3450,-29),Vector2(3450,285))
	g.surface(Vector2(3890,-192),Vector2(3890,285))
	var shade=GradientTexture2D.new()
	shade.fill=GradientTexture2D.FILL_RADIAL
	shade.fill_from=Vector2(.5,.5)
	shade.fill_to=Vector2(1,.5)
	shade.gradient=Gradient.new()
	shade.gradient.colors=PackedColorArray([Color("ffd68598"),Color("ffad4726"),Color("ff8f3507"),Color("ff7d2600")])
	shade.gradient.offsets=PackedFloat32Array([0.,.24,.58,1.])
	light=place(lamp,shade,-220,108-220,440,440)
	light.material=CanvasItemMaterial.new()
	light.material.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	var detail=Node2D.new()
	add_child(detail)
	detail.draw.connect(draw_detail.bind(detail))
	add_child(hoist)
	hoist.build(23 in g.state.open)
	# This shade belongs to the briar's bank, not to the sky. The original
	# daylight palette stays on both visits; opening the gap only lifts this
	# localized canopy shadow. The oak, path, fog and bridge do not recolor.
	add_child(glow)
	var shade_pool=GradientTexture2D.new()
	shade_pool.fill=GradientTexture2D.FILL_RADIAL
	shade_pool.fill_from=Vector2(.50,.61)
	shade_pool.fill_to=Vector2(.99,.61)
	shade_pool.gradient=Gradient.new()
	shade_pool.gradient.colors=PackedColorArray([Color("314c3799"),Color("3e544344"),Color("47574600")])
	shade_pool.gradient.offsets=PackedFloat32Array([0.,.47,1.])
	place(glow,shade_pool,THORN-470.,-399.,1010.,620.)
	briar_open=1. if g.state.cut else 0.
	# Both entrances use this bank. Rooted stems and broken ends remain even
	# when the thorn actor (and its collision wall) no longer exists.
	g.world.add_child(briar)
	briar.position=g.point(THORN)
	briar.build(g.state.cut)
	briar.set_day_loss(g.daylight_loss,vista.grove.canopy)
	hoist.set_day_loss(g.daylight_loss,vista.grove.canopy)
	add_child(flowers)
	flowers.plant(g)
	daylight_targets=[oak,steps,slope,flowers,detail]
	for group in [far,veil]:
		for child in group.get_children():
			if child is Sprite2D:daylight_targets.append(child)
	for child in get_children():
		if child is Sprite2D and child.texture in [ROCK,ELM]:daylight_targets.append(child)

func wood(path):
	var body=StaticBody2D.new()
	body.collision_layer=4 if path==Profile.ROOT else 8
	body.position=ORIGIN
	add_child(body)
	for i in range(path.size()-1):
		var piece=CollisionShape2D.new()
		piece.shape=RectangleShape2D.new()
		piece.one_way_collision=true
		piece.one_way_collision_margin=5.
		body.add_child(piece)
		align_piece(piece,path[i],path[i+1])
	return body

func align_piece(piece,a,b):
	# The local upward normal follows the bark, including downhill stretches.
	piece.position=(a+b)*.5+(b-a).normalized().orthogonal()*-4.
	piece.rotation=(b-a).angle()
	piece.shape.size=Vector2(a.distance_to(b)+.2,8.)

func prepare_wood(hero):
	# A tall capsule under an arch may touch the side of an uphill segment.
	# Only enable each crown when the feet can actually meet its upper surface.
	var foot=hero.position
	if hero.collision_mask==1:return
	for body in [buttress,branch]:
		var top=height_at(Profile.ROOT,foot.x) if body==buttress else height_at(Profile.LIMB,foot.x,bend)
		if foot.y<=top+10. and (hero.velocity.y>=0. or hero.is_on_floor()):
			hero.collision_mask|=body.collision_layer

func support(hero):
	if hero.is_on_floor():
		for i in hero.get_slide_collision_count():
			var hit=hero.get_slide_collision(i)
			if hit.get_normal().y<-.75:return hit.get_collider()
	return null

func weight_at(x):
	return smoothstep(1320.,1590.,x)*(1.+.38*smoothstep(2070.,2260.,x))

func height_at(path,x,amount=0.):
	var u=clampf((x-ORIGIN.x-path[0].x)/48.,0.,path.size()-1.)
	var i=mini(floori(u),path.size()-2)
	return ORIGIN.y+lerpf(path[i].y+amount*weight_at(path[i].x),path[i+1].y+amount*weight_at(path[i+1].x),u-i)

func flex(hero,dt,climbing=false):
	var y=bend
	var hanging=hang_load_x>ORIGIN.x+1320.
	var on_limb=(not climbing and support(hero)==branch and hero.position.x>ORIGIN.x+1320.) or hanging
	if not on_limb and not weighted and y==0.:
		if not climbing:plant_feet(hero)
		return
	if on_limb and not weighted:speed=165. if hanging else 195.
	weighted=on_limb
	var load_x=hang_load_x if hanging else hero.position.x
	var load=lerpf(9.,19.,clampf((load_x-3110.)/480.,0.,1.)) if weighted else 0.
	if hanging:load*=0.85
	speed+=((load-y)*260.-speed*16.)*dt
	var next=y+speed*dt
	if not weighted and absf(next)<.03 and absf(speed)<.6:
		next=0.
		speed=0.
	var path=Profile.LIMB
	if weighted and not climbing:hero.position.y+=height_at(path,hero.position.x,next)-height_at(path,hero.position.x,y)
	bend=next
	for i in range(path.size()-1):
		var a=path[i]
		var b=path[i+1]
		if b.x<=1320.:continue
		a.y+=next*weight_at(a.x)
		b.y+=next*weight_at(b.x)
		align_piece(branch.get_child(i),a,b)
	limb.set_shader_parameter("bend",next)
	if not climbing:plant_feet(hero)

func plant_feet(hero):
	var wood_floor=support(hero)
	var on_bank=hero.is_on_floor() and ((hero.position.x>2310. and hero.position.x<2910. and absf(hero.position.y-game.floor_at(hero.position.x))<10.) or (hero.position.x>=BRIDGE_END and absf(hero.position.y-game.floor_at(hero.position.x))<14.))
	if not on_bank and wood_floor!=branch and wood_floor!=buttress:return
	var path=Profile.LIMB if wood_floor==branch else Profile.ROOT
	var amount=bend if wood_floor==branch else 0.
	# perform() restores the local thigh pose each tick. Keep the authored
	# stride and compensate only for the ground height beneath each boot.
	for pair in [[hero.bone_thigh1,hero.bone_foot1],[hero.bone_thigh2,hero.bone_foot2]]:
		var boot_x=pair[1].global_position.x+hero._facing*7.
		var rise=(game.floor_at(boot_x) if on_bank else height_at(path,boot_x,amount))-hero.position.y
		pair[0].global_position.y+=clampf(rise,-22.,25.)

func follow(c,dt):
	roots.mist(dt,game)
	flowers.stir(game.time,game.hero.position,dt)
	for mat in wind_materials.values():
		mat.set_shader_parameter("seconds",game.time)
		mat.set_shader_parameter("feet",game.hero.position)
	tips.set_shader_parameter("bend",bend)
	lamp.rotation=.042*sin(game.time*2.13)+.017*sin(game.time*3.22+.8)
	far.position=c*Vector2(.86,.85)
	veil.position=c*Vector2(.38,.32)
	vista.follow(c,dt,game.state.cut)
	var loss:float=game.daylight_loss
	if loss!=synced_loss or loss!=vista.last_loss:
		synced_loss=loss
		vista.set_day_loss(loss)
		masonry.set_shader_parameter("day_loss",loss)
		var fill=Color.WHITE.lerp(Color("a28379"),smoothstep(.25,.5,loss)).lerp(Color("546e94"),smoothstep(.5,.75,loss))
		for plane in daylight_targets:plane.self_modulate=fill
		for mat in wind_materials.values():mat.set_shader_parameter("sky_fill",Vector3(fill.r,fill.g,fill.b))
		briar.set_day_loss(loss,vista.grove.canopy)
		hoist.set_day_loss(loss,vista.grove.canopy)
		if game.bench and game.bench.model:
			game.bench.model.set_day_loss(loss,vista.grove.canopy)
		if game.interact:
			game.interact.set_day_loss(loss,fill)
	briar.sync_view(c.x)
	hoist.sync_view(c.x)
	hoist.set_rope_open(23 in game.state.open)
	if game.bench and game.bench.model:
		game.bench.model.sync_view(c.x)
	granite.set_shader_parameter("amount",vista.modulate.a)
	briar.advance(dt)
	briar_open=move_toward(briar_open,1. if game.state.cut else 0.,dt*.75)
	glow.modulate.a=lerpf(.53,.16,smoothstep(0.,1.,briar_open))
	light.modulate.a=.72+.037*sin(game.time*5.)+.024*sin(game.time*8.7)+.24*smoothstep(.3,.75,loss)
	sync_lantern()

func sync_lantern():
	lamp.sync(game.time,game.daylight_loss,light.modulate.a)
	var wick=lamp.transform*Vector2(0.,108.)
	var key=vista.grove.canvas_sun()
	if not prints:
		prints=preload("actor_prints.gd").new()
		prints.portal=self
		game.world.add_child(prints)
	lamp_power=light.modulate.a*smoothstep(.22,.66,game.daylight_loss)
	masonry.set_shader_parameter("wick",Vector3(wick.x,wick.y,lamp_power))
	masonry.set_shader_parameter("sun_key",key)
	vista.grove.set_lantern(wick,lamp_power)
	for mob in game.mobs:
		if mob.rabbit:
			mob.rabbit.image.material.set_shader_parameter("canopy",vista.grove.canopy)
			mob.rabbit.image.material.set_shader_parameter("sun_key",key)
			mob.rabbit.image.material.set_shader_parameter("wick",Vector3(wick.x,wick.y,lamp_power))
			mob.rabbit.image.material.set_shader_parameter("day_loss",game.daylight_loss)

func draw_bed(d):
	# Backfill behind the rocks, leaving the arch open to the distant mist.
	# Standalone keeps its left slab. The Dawn connection has its own
	# continuous descending ground section and joins this slab at x=0.
	var west=0. if game.opening_traveller and not game.opening_ramp.is_empty() else -800.
	d.draw_colored_polygon(PackedVector2Array([
		Vector2(west,80),Vector2(2270,80),Vector2(2900,380),Vector2(3090,355),
		Vector2(3190,217),Vector2(3500,160),Vector2(3650,67),Vector2(4000,40),
		Vector2(4090,1600),Vector2(west,1600)]),Color("09121e"))
	var pass_bed:=PackedVector2Array()
	var bx:=6180.
	while bx<=game.width+600.:
		pass_bed.append(Vector2(bx,game.floor_at(bx)+145.))
		bx+=140.
	pass_bed.append(Vector2(game.width+600.,1650.))
	pass_bed.append(Vector2(6180.,1650.))
	d.draw_colored_polygon(pass_bed,Color("09121e"))

func draw_detail(d):
	# Narrow rocky cleft beneath the 3D timber rope hoist (Room 23 shortcut).
	var left=PackedVector2Array([Vector2(2861,308),Vector2(2873,330),Vector2(2871,345),
		Vector2(2886,374),Vector2(2876,422),Vector2(2887,438),Vector2(2892,537)])
	var right=PackedVector2Array([Vector2(2950,308),Vector2(2944,326),Vector2(2926,351),
		Vector2(2932,395),Vector2(2911,421),Vector2(2907,440),Vector2(2892,537)])
	for i in range(1,left.size()):
		var dim=1.-i*.08
		var wall=Color("373835").darkened(i*.095)
		var outer_l=left[i-1]+Vector2(-13,3)*dim
		var outer_r=right[i-1]+Vector2(15,-2)*dim
		var slit=PackedVector2Array([left[i-1],right[i-1],right[i]])
		if left[i]!=right[i]:slit.append(left[i])
		d.draw_colored_polygon(slit,Color("0d141b"))
		d.draw_colored_polygon(PackedVector2Array([outer_l,left[i-1],left[i]]),wall)
		d.draw_colored_polygon(PackedVector2Array([outer_r,right[i-1],right[i]]),wall.darkened(.27))
