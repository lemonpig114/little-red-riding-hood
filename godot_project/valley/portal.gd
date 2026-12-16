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
const Profile=preload("oak_profile.gd")
const ORIGIN=Vector2(1520,-1690)
const LIMB_Y=-510.
var game
var far=Node2D.new()
var veil=Node2D.new()
var glow=Node2D.new()
var light
var briar_open=0.
var branch
var buttress
var bend=0.
var limb=ShaderMaterial.new()
var wind_materials={}
var lamp=Node2D.new()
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
	place(far,SKY,-1920,-1350,5400,3040,Color("fff0ce"))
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
	place(veil,fog,-1800,-1150,9200,2300)
	var bed=Node2D.new()
	add_child(bed)
	bed.draw.connect(draw_bed.bind(bed))
	elm(self,-400,0,1.08,"979098",true)
	limb.shader=preload("bough.gdshader")
	var oak=place(self,OAK,ORIGIN.x,ORIGIN.y,2400,2160,Color("f8e8da"))
	oak.material=limb
	foliage(oak,preload("grove/oak_leaves.png"),Vector2.ZERO,-1.)
	tips=foliage(oak,preload("grove/oak_tips.png"),Vector2(980,900),-2.).material
	buttress=wood(Profile.ROOT)
	branch=wood(Profile.LIMB)
	meadow(-240,0,1370,"929599",true)
	meadow(970,0,1350,"e6d7c3")
	var slope=place(self,SLOPE,2220,-150,900,1300,Color("dfd9ce"))
	foliage(slope,preload("grove/slope_ivy.png"),Vector2.ZERO,100.,.5)
	var steps=place(self,STEPS,2770,-275,1240,1400,Color("f4eadc"))
	foliage(steps,preload("grove/steps_0.png"),Vector2(0,425),140.)
	foliage(steps,preload("grove/steps_1.png"),Vector2(180,275),133.)
	foliage(steps,preload("grove/steps_2.png"),Vector2(600,80),150.)
	# West abutment courses extend 300 pixels into the bank.
	var bridge=place(self,BRIDGE,EDGE-300,-628,2700,1440,Color("f1e3dc"))
	foliage(bridge,preload("grove/bridge_ivy.png"),Vector2(260,305),115.)
	foliage(bridge,preload("grove/bridge_bank.png"),Vector2(120,410),182.)
	lamp.position=Vector2(EDGE+2030,-544)
	add_child(lamp)
	place(lamp,preload("grove/bridge_lamp.png"),-80,-14,160,210,bridge.modulate)
	g.log_at(EDGE,-208,g.width-EDGE)
	elm(self,5640,-208,1.12,"b4aaa5")
	meadow(6250,-208,1590,"ddcebf")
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
	shade.gradient.colors=PackedColorArray([Color("ffcd6add"),Color("ff995500")])
	light=place(lamp,shade,-220,108-220,440,440)
	light.material=CanvasItemMaterial.new()
	light.material.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	place(self,shade,610,-182,226,226).z_index=1
	var detail=Node2D.new()
	add_child(detail)
	detail.draw.connect(draw_detail.bind(detail))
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
	place(self,preload("briar_roots.png"),THORN-300.,-125.,600.,155.)
	add_child(flowers)
	flowers.plant(g)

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
	var on_bank=hero.is_on_floor() and hero.position.x>2310. and hero.position.x<2910. and absf(hero.position.y-game.floor_at(hero.position.x))<10.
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
	flowers.stir(game.time,game.hero.position,dt)
	for mat in wind_materials.values():
		mat.set_shader_parameter("seconds",game.time)
		mat.set_shader_parameter("feet",game.hero.position)
	tips.set_shader_parameter("bend",bend)
	lamp.rotation=.042*sin(game.time*2.13)+.017*sin(game.time*3.22+.8)
	far.position=c*Vector2(.86,.85)
	veil.position=c*Vector2(.38,.32)
	briar_open=move_toward(briar_open,1. if game.state.cut else 0.,dt*.75)
	glow.modulate.a=lerpf(.53,.16,smoothstep(0.,1.,briar_open))
	light.modulate.a=.76+.1*sin(game.time*4.)

func draw_bed(d):
	# Backfill behind the rocks, leaving the arch open to the distant mist.
	# Standalone keeps its left slab. The Dawn connection has its own
	# continuous descending ground section and joins this slab at x=0.
	var west=0. if game.opening_traveller and not game.opening_ramp.is_empty() else -800.
	d.draw_colored_polygon(PackedVector2Array([
		Vector2(west,80),Vector2(2270,80),Vector2(2900,380),Vector2(3090,355),
		Vector2(3190,217),Vector2(3500,160),Vector2(3650,67),Vector2(4000,40),
		Vector2(4090,1600),Vector2(west,1600)]),Color("09121e"))
	d.draw_rect(Rect2(6160,-64,1900,1650),Color("09121e"))

func draw_detail(d):
	# Old hoist at the narrow cleft. The rope can only be raised from room 23.
	d.draw_colored_polygon(PackedVector2Array([
		Vector2(2861,308),Vector2(2904,316),Vector2(2950,308),Vector2(2926,351),
		Vector2(2932,395),Vector2(2907,440),Vector2(2892,537),Vector2(2876,422),
		Vector2(2886,378)]),Color("070e19"))
	for p in [Vector2(2837,257),Vector2(2977,294)]:
		var q=p+Vector2(-8,-71)
		d.draw_line(p,q,Color("392527"),20,true)
		d.draw_line(p+Vector2(4,0),q+Vector2(4,0),Color("845541"),7,true)
		d.draw_line(q-Vector2(9,0),q+Vector2(9,-2),Color("c39864"),5,true)
		for i in 3:
			var a=q+Vector2(-10,17+i*6)
			d.draw_line(a,a+Vector2(24,-3),Color("b98654"),4,true)
	var cord=PackedVector2Array()
	for i in 25:
		var t=i/24.
		cord.append(Vector2(2830+140*t,207+37*t+22*sin(PI*t)))
	d.draw_polyline(cord,Color("442d29"),10,true)
	d.draw_polyline(cord,Color("bc8956"),4,true)
	if 23 in game.state.open:
		d.draw_line(cord[12],Vector2(2900,466),Color("764731"),11,true)
		for i in 21:
			var a=cord[12]+Vector2(-5,10*i)
			d.draw_line(a,a+Vector2(10,-5),Color("d8ac75"),5,true)
