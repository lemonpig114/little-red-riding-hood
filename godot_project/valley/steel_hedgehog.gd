extends Node2D
# Positions are relative to the feet. Frames are sampled from SteelHedgehog.blend.
enum {REST, WALK, BITE, SPIKE, FOLD, GUARD, COUNTER, WIND, ROLL, BRAKE, OPEN, RECOVER, DEAD}
const FRAMES=[1,6,10,14,17,18,19,24,27,32,35,37,39,40,42,45,49,59,62,65,68,72,76,80,81,82,87,90,94,96,98,101,104]
# Projected near eye from Cornea.L in the 608 x 384 orthographic bake.
const EYE={10:Vector2(145,260),14:Vector2(145,268),17:Vector2(145,272),18:Vector2(145,269),19:Vector2(145,266),32:Vector2(145,257),35:Vector2(143,250),37:Vector2(114,249),39:Vector2(85,249),40:Vector2(85,250),42:Vector2(85,254)}
const RADIUS=114.
const LEFT=10040.
const RIGHT=12360.
var actor
var g
var image=Sprite2D.new()
var frames={}
var state=REST
var age=0.
var engaged=false
var hit=false
var speed=0.
var distance=0.
var angle=0.
var odometer=0.
var cooldown=0.
var pressure=0
var cycle=0
var loaded=true
var pin=Polygon2D.new()
var tip=Vector2.ZERO
var cel=1
var slope=0.
var glint=0.
var blink=0.
var death_guard=false
var ready_pin=false
var from_roll=false
var roll_marks=0.

func _ready():
	actor=get_parent()
	g=actor.game
	for i in FRAMES+range(200,216):
		frames[i]=load("res://valley/steel/%03d.png"%i)
	image.material=ShaderMaterial.new()
	image.material.shader=preload("steel_wash.gdshader")
	image.material.set_shader_parameter("paper",preload("res://opening/midground/textures/paper_grain.png"))
	image.material.set_shader_parameter("canopy",g.portal.vista.grove.canopy)
	add_child(image)
	# The removable guard hair is a separate needle. The beak follows its shaft.
	pin.polygon=PackedVector2Array([Vector2(0,-4),Vector2(28,-5),Vector2(86,0),Vector2(25,5),Vector2(0,4)])
	pin.vertex_colors=PackedColorArray([Color("493c34"),Color("acbaca"),Color("fff5dc"),Color("4b5361"),Color("312b30")])
	add_child(pin)
	present()

func armored():
	return state in [GUARD,COUNTER,WIND,ROLL,BRAKE] or (state==FOLD and age>=.23) or (state==OPEN and age<.14)

func center():
	var e=extents()
	return Vector2(actor.dir*35. if state==BITE and age>.38 and age<.72 else 0.,-e.y)

func extents():
	if state in [ROLL,BRAKE] or (state==WIND and age>.25):return Vector2(105,106)
	if armored():return Vector2(152,89)
	if state==BITE and age>.38 and age<.72:return Vector2(214,113)
	return Vector2(174,119)

func grip():
	return actor.position+tip

func pluck():
	if not loaded or not is_in_group("crow_quills") or actor.hp<=0:return false
	loaded=false
	pin.hide()
	remove_from_group("crow_quills")
	pressure=0
	change(OPEN if state==GUARD else RECOVER)
	return true

func change(to):
	if to==OPEN:from_roll=state==BRAKE
	state=to
	age=0.
	hit=false
	if to==FOLD:pressure=0
	if to==ROLL:
		speed=95.
		distance=0.
		roll_marks=0.
		angle=-actor.dir*deg_to_rad(18.)
	if to==GUARD or to==SPIKE or to==WIND:
		if g.interact:g.interact._play_bank("hit_iron",-13.,.035,.73)

func struck(facing,blocked,heavy):
	image.material.set_shader_parameter("impact_side",float(facing*actor.dir))
	image.material.set_shader_parameter("flash",1.)
	if actor.hp<=0:
		death_guard=blocked
		change(DEAD)
		engaged=false
		if is_in_group("crow_quills"):remove_from_group("crow_quills")
		pin.hide()
		return
	if not blocked:
		pressure+=2 if heavy else 1
		blink=.12
		if state==REST:change(WALK)
		if pressure>=2 and state==WALK:change(FOLD)

func contact(radius,height,heavy,lead=0.):
	var delta=g.hero.position-actor.position
	if hit or absf(delta.x-actor.dir*lead)>radius or delta.y< -height or delta.y>245.:return
	hit=true
	g.hurt(1 if delta.x>=0. else -1,heavy,actor.position+Vector2(clampf(delta.x,-radius,radius),-height*.53))

func step(dt):
	if dt<=0.:return
	var dx=g.hero.position.x-actor.position.x
	var gap=absf(dx)
	age+=dt
	cooldown=maxf(0.,cooldown-dt)
	blink=maxf(0.,blink-dt)
	engaged=state!=DEAD and g.room==2 and gap<1350. and absf(g.hero.position.y-actor.position.y)<545.
	# Retract the socket before rolling. While the bird commits to the peck,
	# keep the planted animal and the exposed shaft still.
	if ready_pin and loaded and state in [REST,WALK,GUARD,RECOVER]:
		for mob in g.mobs:
			var bird=mob.crow
			if bird and bird.source==self and bird.state in [bird.SEEK,bird.PLUCK]:
				age-=dt
				return
	match state:
		REST:
			if engaged and gap<832.:
				actor.dir=signi(int(dx)) if gap>1. else actor.dir
				change(WALK)
		WALK:
			if not engaged:
				change(REST)
			elif pressure>=2:
				change(FOLD)
			elif dx*actor.dir<0. and age>.38:
				actor.dir*=-1
				age=0.
			elif dx*actor.dir>=0.:
				if gap>196.:
					var prev=actor.position.x
					actor.position.x=clampf(prev+actor.dir*80.*dt,LEFT,RIGHT)
					odometer+=absf(actor.position.x-prev)
				if age>.52:
					if gap>374. and cooldown<=0.:
						change(FOLD)
					elif gap<=(280. if cycle%3==0 else 212.):
						cycle+=1
						change([BITE,SPIKE,FOLD][(cycle-1)%3])
		BITE:
			if age>=.43 and age<=.61:contact(134.,166.,false,172.)
			if age>=.82:change(RECOVER)
		SPIKE:
			if age>=.51 and age<=.685:contact(231.,287.,false)
			if age>=.94:change(RECOVER)
		FOLD:
			if age>=.38:change(GUARD)
		GUARD:
			if age>=.52 and gap<235.:change(COUNTER)
			elif age>=.74:
				if engaged and gap>=282. and cooldown<=0. and dx*actor.dir>0.:change(WIND)
				else:change(OPEN)
		COUNTER:
			if age>=.43 and age<=.60:contact(222.,207.,false)
			if age>=.90:change(OPEN)
		WIND:
			if age>=.59:change(ROLL)
		ROLL,BRAKE:
			speed=move_toward(speed,940. if state==ROLL else 0.,dt*(1170. if state==ROLL else 2130.))
			var prev=actor.position.x
			actor.position.x=clampf(prev+actor.dir*speed*dt,LEFT,RIGHT)
			var moved=actor.position.x-prev
			distance+=absf(moved)
			angle+=moved/RADIUS
			roll_marks+=absf(moved)
			if roll_marks>=112. and g.interact:
				roll_marks-=112.
				g.interact._spawn_sparks(actor.position-Vector2(0,5),-actor.dir,3,Color("fff5d8"),Color("f59b47"))
			if speed>100.:contact(136.,200.,true)
			if actor.position.x in [LEFT,RIGHT]:speed=0.
			if state==ROLL and (distance>1000. or speed<=0. or (dx*actor.dir< -210. and distance>430.)):
				state=BRAKE
			if state==BRAKE and speed<=0.:
				cooldown=3.6
				change(OPEN)
		OPEN:
			if age>=.41:change(RECOVER)
		RECOVER:
			if age>=.68:change(WALK if engaged else REST)
		DEAD:
			if age>.72:
				actor.hide()
				return
	actor.position.y=g.floor_at(actor.position.x)
	slope=atan2(g.floor_at(actor.position.x+98.)-g.floor_at(actor.position.x-98.),196.)
	present()

func sample(frameset,t):
	return frameset[clampi(floori(t*frameset.size()),0,frameset.size()-1)]

func present():
	var dir=actor.dir
	glint=0.
	var roll=state in [ROLL,BRAKE]
	match state:
		REST:cel=1
		WALK:cel=200+int(odometer/80.*16.)%16
		BITE:
			cel=sample([10,32,35,35,35,37,39,40,42,45,49],age/.82)
			glint=smoothstep(0.,.39,age)*(1.-smoothstep(.42,.5,age))
		SPIKE:
			cel=sample([10,14,17,17,17,18,19,19,24,27,1],age/.94)
			glint=smoothstep(.06,.47,age)*(1.-smoothstep(.51,.69,age))
		FOLD:cel=sample([59,62,65,68,72],age/.38)
		GUARD:cel=72
		COUNTER:
			cel=sample([72,76,80,80,81,82,82,87,90,72],age/.9)
			glint=smoothstep(0.,.39,age)*(1.-smoothstep(.45,.63,age))
		WIND:
			cel=sample([72,94,96,98,101,104,104],age/.59)
			glint=smoothstep(0.,.49,age)
		ROLL,BRAKE:cel=98
		OPEN:cel=sample([96,94,72,68,65,62,59,1] if from_roll else [72,72,68,65,62,59,14,1],age/.41)
		RECOVER:cel=1
		DEAD:
			cel=sample([72,68,65,62,59,17],age/.38) if death_guard else 17
			image.modulate.a=1.-smoothstep(.29,.69,age)
			image.material.set_shader_parameter("fade",smoothstep(.17,.73,age))
	image.texture=frames[cel]
	image.flip_h=dir>0
	image.offset=Vector2(0,-143.+RADIUS if roll else 0.)
	image.rotation=slope+(angle if roll else 0.)
	image.position=Vector2(0,-RADIUS if roll else -143.).rotated(slope)
	if state==REST:image.scale.y=1.+.009*sin(actor.clock*3.)
	else:image.scale.y=1.
	if blink>0.:image.position.x-=dir*4.*sin(PI*blink/.12)
	var mat=image.material
	mat.set_shader_parameter("sun_key",g.portal.vista.grove.canvas_sun())
	mat.set_shader_parameter("day_loss",g.daylight_loss)
	mat.set_shader_parameter("flash",smoothstep(.03,.14,actor.flash))
	mat.set_shader_parameter("warning",glint if state!=BITE else 0.)
	mat.set_shader_parameter("crown_only",state==SPIKE)
	var pupil=EYE.get(cel,Vector2.ZERO)
	mat.set_shader_parameter("eye_light",Vector3(pupil.x,pupil.y,glint if EYE.has(cel) else 0.))
	ready_pin=loaded and state in [REST,WALK,GUARD,RECOVER]
	pin.visible=ready_pin
	if ready_pin:
		# Extend the removable tip along the projection of the second grip.
		pin.rotation=slope-PI*.5-dir*(.23 if state==GUARD else .79)
		tip=Vector2(-dir*4.,-189.) if state==GUARD else Vector2(-dir*66.,-270.)
		tip=tip.rotated(slope)
		pin.position=tip-Vector2(74,0).rotated(pin.rotation)
		pin.modulate=Color.WHITE.lerp(Color(.65,.72,.87),smoothstep(.5,.75,g.daylight_loss))
		if not is_in_group("crow_quills"):add_to_group("crow_quills")
	elif is_in_group("crow_quills"):remove_from_group("crow_quills")

