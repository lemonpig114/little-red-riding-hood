extends Node2D
const Impact=preload("res://scripts/impact.gd")
const BridgeBlood=preload("bridge_blood.gd")
var game
var rabbit
var crow
var hedgehog
var encounter=-1
var blood_name="BridgeBlood"
var kind=""
var wall
var hp=46
var full
var home
var boss=false
var thorn=false
var thorn_cooldown=0.
var flying=false
var clock=0.
var clock_track=preload("res://scripts/animal_frames.gd").new()
var flash=0.
var dir=1
var seed_angle=0.
var attack=-1.
var death=0.
var origin=0.
var target=0.

func _ready():
	add_to_group("enemies")
	home=position
	seed_angle=home.x*.045
	boss=kind=="开花的鹿"
	thorn=kind=="荆棘"
	flying=kind=="舐血蛾"
	hp=1 if thorn else (340 if boss else (94 if game.room in game.A.ELITE else 42))
	if kind=="缝合兔" and game.room not in game.A.ELITE:hp=60
	if kind=="拾针鸦":
		encounter=2
		blood_name="SlopeBlood"
		dir=-1
		hp=38
		flying=true
		crow=preload("needle_crow.gd").new()
		add_child(crow)
		crow.touch_down.connect(_crow_landed)
	if kind=="钢针刺猬":
		encounter=2
		blood_name="SlopeBlood"
		dir=-1
		hp=156
		hedgehog=preload("steel_hedgehog.gd").new()
		add_child(hedgehog)
	full=hp
	if kind=="缝合兔":
		encounter=(3 if home.x>=game.Portal.PASS_WIDTH else 1) if game.portal else game.room
		if encounter==3:blood_name="RootBlood"
		dir=-1
		rabbit=preload("rabbit.gd").new()
		add_child(rabbit)
		if game.portal and not game.world.has_node(blood_name):
			BridgeBlood.new().place_on_bridge(game,encounter)

func get_hit_center():
	if hedgehog:return position+hedgehog.center()
	if crow:return position+Vector2(dir*16.,-78.)
	if rabbit:return position+Vector2(dir*9,-57)*rabbit.BODY_SCALE
	return position+Vector2(0,-186 if boss else -80)
func get_hit_extents():
	if hedgehog:return hedgehog.extents()
	if crow:return Vector2(83.,48.)
	if rabbit:return Vector2(78,52)*rabbit.BODY_SCALE
	return Vector2(228,202) if boss else Vector2(81,92)
func is_alive():
	return hp>0
func take_hit(damage,_f,_angle,_heavy,_hit,_contact,_wound=1.0):
	var force=Impact.Force.HEAVY if _heavy else Impact.Force.LIGHT
	return take_impact(damage,_f,_angle,force,_hit,_contact,_wound)

func _crow_landed(at:Vector2,facing:int,heavy:bool):
	if game.portal:
		var paint=game.world.get_node(blood_name)
		paint.touch_down(paint.to_local(at),facing,heavy)

func _cut(facing,angle,force,contact,wound):
	var center=get_hit_center()
	var extent=hedgehog.extents()*.8 if hedgehog else Vector2(49.,29.) if crow else Vector2(58,30)*rabbit.BODY_SCALE
	var mark=center
	if contact is Vector2 and contact.is_finite():
		mark+=(contact-center).clamp(-extent,extent)
	# The slope has no fixed deck. Set up its painter at the first contact,
	# which can be a long way from the bird's perch.
	if not game.world.has_node(blood_name):
		BridgeBlood.new().place_on_bridge(game,encounter,center.x)
	var paint=game.world.get_node(blood_name)
	var size=[0.,.87,1.13,1.36][force]
	var strength=size*clampf(wound/1.15,.91,1.08)*(1.14 if hp<=0 else 1.)
	paint.strike(paint.to_local(mark),facing,angle,force>=Impact.Force.HEAVY,strength,hp<=0)

func take_impact(damage,facing,angle,force:Impact.Force,_hit,_contact,_wound=1.0):
	if hp<=0:return false
	var loss:=roundi(damage*game.power()/10.)
	var blocked=hedgehog!=null and hedgehog.armored()
	if blocked and loss>0:loss=maxi(1,roundi(loss*.23))
	hp-=loss
	if loss>0 and not thorn:
		game.winding.strike(game,force>=Impact.Force.HEAVY,hp<=0)
	flash=.15
	if not thorn and not boss and game!=null and game.music!=null:game.music.notify_combat_spike()
	if hedgehog:hedgehog.struck(facing,blocked,force>=Impact.Force.HEAVY)
	if game.portal and (crow or rabbit or (hedgehog and (not blocked or hp<=0))):_cut(facing,angle,force,_contact,_wound)
	if crow:crow.struck(facing,force>=Impact.Force.HEAVY,angle)
	if rabbit:rabbit.struck(self,facing,angle,force)
	if hp<=0:
		if wall:wall.collision_layer=0
		if thorn and game.portal:game.portal.briar.sever()
		game.defeated(self)
		return true
	return false

func tick(dt):
	clock+=dt
	if not rabbit and not crow and not hedgehog and not thorn:clock_track.record("body",clock)
	flash=maxf(flash-dt,0)
	if hedgehog:
		if visible:hedgehog.step(dt)
		return
	if crow:
		if visible:crow.step(dt)
		return
	if rabbit:
		if hp<=0:death+=dt
		if visible:rabbit.step(self,dt)
		return
	if hp<=0:
		death+=dt
		if death>.48:
			visible=false
			return
		queue_redraw()
		return
	if thorn:
		thorn_cooldown=maxf(0.,thorn_cooldown-dt)
		var h=game.hero
		var gap=h.position.x-position.x
		if absf(gap)<187. and h.position.y>position.y-744. and thorn_cooldown<=0. and not h._is_attacking:
			thorn_cooldown=.56
			# Before the first sword, show a physical stopper, not a combat
			# shove that kicks a basket carrier back down the approach.
			if not game.opening_traveller or game.opening_blade:game.brush_thorns(-1 if gap<=0. else 1)
		return
	var p=game.hero.position
	var dx=p.x-position.x
	if attack<0:
		dir=1 if dx>0 else -1
		if abs(dx)<(1190 if boss else 676) and abs(p.y-position.y)<470 and clock>1.4:
			attack=0.
			origin=position.x
			target=clampf(p.x+dir*106,home.x-(1430 if boss else 489),home.x+(1010 if boss else 489))
		else:
			position.x=move_toward(position.x,home.x+98*sin(clock*1.1+seed_angle),dt*92)
	else:
		attack+=dt
		position.x=lerpf(origin,target,smoothstep(.63,1.14,attack))
		if attack>1.38:
			attack=-1.
			clock=.42
	var base=game.floor_at(position.x) if game.room!=5 else home.y
	var jump=sin(PI*clampf((attack-.63)/.51,0,1))
	position.y=base-(145+78*sin(clock*3.+seed_angle) if flying else jump*(44 if boss else 133))
	if absf(p.x-position.x)<(216 if boss else 75) and absf(p.y-position.y)<(312 if boss else 157) and (attack<0 or attack>.58):
		var heavy=attack>.58 and attack<=1.14 and (boss or game.room in game.A.ELITE)
		game.hurt(1 if p.x>=position.x else -1,heavy)
	queue_redraw()

func oval(p,w,h,col,rot=0.):
	draw_set_transform(position*0+p,rot,Vector2(w,h))
	draw_circle(Vector2.ZERO,1,col)
	draw_set_transform(Vector2.ZERO)

func _process(_dt):
	if visible and not rabbit and not crow and not hedgehog and not thorn and clock_track.fraction()<1.:queue_redraw()

func _draw():
	if rabbit or crow or hedgehog:return
	var pose_time=clock_track.at(clock_track.fraction())
	var ink=Color("1d1925")
	var gold=Color("ffcf73")
	if hp<=0:
		if thorn:return
		for i in 22:
			var p=Vector2.from_angle(i*2.4)*death*(180+i*18)-Vector2(0,80+death*80)
			oval(p,12,5,Color(gold,1-death*2),i+death*7)
		return
	if thorn:return
	var warn=attack>=0 and attack<.63
	if warn:
		draw_line(Vector2.ZERO,Vector2(target-position.x,0),Color(1,.52,.27,.65),6)
		draw_arc(Vector2(0,-120),102,-PI/2,TAU*attack/.63-PI/2+.01,30,gold,4,true)
	oval(Vector2.ZERO,122 if boss else 76,10,Color("07131d78"))
	var coat=Color.WHITE if flash>0 else Color("d9c7a3")
	if boss:
		var h=Vector2(166*dir,-355+sin(pose_time*3)*17+(84 if warn else 0))
		for i in [-1,1]:
			for k in [-1,1]:
				var a=Vector2(116*i,-168)
				draw_line(a,a+Vector2(53*k,161),coat,21,true)
			var q=h
			for j in 8:
				var p=q+Vector2(i*(71-j*5),-j*12)
				draw_line(q,p,coat,23-j*2,true)
				var t=p+Vector2(-30*i,-118)
				draw_line(p,t,coat,8,true)
				for k in 6:oval(t+Vector2.from_angle(k)*13,16,8,Color("fff1d9"),k)
				q=p
		oval(Vector2(0,-199),204,94,coat)
		draw_line(Vector2(90*dir,-190),h,coat,88,true)
		oval(h,73,49,coat,dir*.28)
		draw_circle(h+Vector2(dir*22,-3),8,ink)
		return
	var y=-67+sin(pose_time*4)*5+(19 if warn else 0)
	oval(Vector2(-dir*52,y),52,45,ink)
	if flying:
		for d in [-1,1]:oval(Vector2(d*63,y-36),75,43,coat,d*sin(pose_time*16))
	elif kind=="吹绒鼠":
		draw_arc(Vector2(-dir*83,y-25),61,0,TAU,20,coat,10)
		for i in 16:draw_line(Vector2(-dir*83,y-25),Vector2(-dir*83,y-25)+Vector2.from_angle(i*.4)*73,coat,3)
	else:
		for i in [-1,1]:
			var a=Vector2(i*26,y-77)
			oval(a,22,64,ink,.35*i+sin(pose_time*3)*.1)
			oval(a,11,51,Color("824251"),.35*i+sin(pose_time*3)*.1)
	oval(Vector2(0,y),60,63,ink)
	oval(Vector2(dir*16,y-6),43,38,coat)
	draw_circle(Vector2(dir*32,y-13),10,ink)
	draw_circle(Vector2(dir*34,y-14),5,Color("c5392b"))
	for i in 4:draw_line(Vector2(dir*(16+i*8),y+7),Vector2(dir*(19+i*8),y+17),ink,3)
	if kind=="提灯兔":
		var lamp=Vector2(dir*77,y+31)
		for i in 9:draw_circle(lamp,16+i*7,Color(gold,.1))
		draw_circle(lamp,18,gold)
	if hp<full:draw_line(Vector2(-49,-241),Vector2(-49+98.*hp/full,-241),gold,6)
