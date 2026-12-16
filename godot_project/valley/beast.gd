extends Node2D
const BRIAR_ART=preload("briar.png")
const BRIAR_AT=Vector2(-300,-898)
var game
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
	full=hp

func get_hit_center():
	return position+Vector2(0,-186 if boss else -80)
func get_hit_extents():
	return Vector2(228,202) if boss else Vector2(81,92)
func is_alive():
	return hp>0
func take_hit(damage,_f,_angle,_heavy,_hit,_contact,_wound=1.0):
	if hp<=0:return false
	hp-=roundi(damage*game.power()/10.)
	flash=.15
	if hp<=0:
		if wall:wall.collision_layer=0
		game.defeated(self)
		return true
	return false

func tick(dt):
	clock+=dt
	flash=maxf(flash-dt,0)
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
	if absf(p.x-position.x)<(216 if boss else 75) and absf(p.y-position.y)<(312 if boss else 157) and (attack<0 or attack>.58):game.hurt()
	queue_redraw()

func oval(p,w,h,col,rot=0.):
	draw_set_transform(position*0+p,rot,Vector2(w,h))
	draw_circle(Vector2.ZERO,1,col)
	draw_set_transform(Vector2.ZERO)

func _draw():
	var ink=Color("1d1925")
	var gold=Color("ffcf73")
	if hp<=0:
		if thorn and game.portal and death<.32:
			var t=death/.32
			var shed=Color(1.,1.,1.,1.-smoothstep(.1,1.,t))
			# The removable weave tumbles away from its roots in two sprays.
			for i in 2:
				var face=-1. if i==0 else 1.
				var u=300.*i
				draw_set_transform(Vector2(face*53.*t,108.*t*t),face*.18*t,Vector2(1.,1.-.16*t))
				draw_texture_rect_region(BRIAR_ART,Rect2(BRIAR_AT+Vector2(u,0),Vector2(300,900)),
					Rect2(u,0,300,900),shed)
			draw_set_transform(Vector2.ZERO)
			for i in 14:
				var point=Vector2(83*sin(i*4.2)+t*(i-6)*21,-83-(i*97)%346-61*t+129*t*t)
				var leaf=Color("7e884c") if i%3==0 else Color("aa8956")
				oval(point,8,3,Color(leaf,shed.a),i+3*t)
		for i in 22:
			var p=Vector2.from_angle(i*2.4)*death*(180+i*18)-Vector2(0,80+death*80)
			oval(p,12,5,Color(gold,1-death*2),i+death*7)
		return
	if thorn:
		if game.portal:
			draw_texture(BRIAR_ART,BRIAR_AT)
			return
		for i in 13:
			var prev=Vector2.ZERO
			for j in 16:
				var p=Vector2((i-6)*17+72*sin(j*.52+i),-j*49)
				draw_line(prev,p,ink,22,true)
				draw_line(prev-Vector2(4,0),p-Vector2(4,0),Color("62414a"),4)
				var end=p+Vector2(44*cos(i*3),-44)
				draw_colored_polygon(PackedVector2Array([p,p+Vector2(0,25),end]),ink)
				if j%6==2:oval(end,13,6,Color("963849"),j)
				prev=p
		return
	var warn=attack>=0 and attack<.63
	if warn:
		draw_line(Vector2.ZERO,Vector2(target-position.x,0),Color(1,.52,.27,.65),6)
		draw_arc(Vector2(0,-120),102,-PI/2,TAU*attack/.63-PI/2+.01,30,gold,4,true)
	oval(Vector2.ZERO,122 if boss else 76,10,Color("07131d78"))
	var coat=Color.WHITE if flash>0 else Color("d9c7a3")
	if boss:
		var h=Vector2(166*dir,-355+sin(clock*3)*17+(84 if warn else 0))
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
	var y=-67+sin(clock*4)*5+(19 if warn else 0)
	oval(Vector2(-dir*52,y),52,45,ink)
	if flying:
		for d in [-1,1]:oval(Vector2(d*63,y-36),75,43,coat,d*sin(clock*16))
	elif kind=="吹绒鼠":
		draw_arc(Vector2(-dir*83,y-25),61,0,TAU,20,coat,10)
		for i in 16:draw_line(Vector2(-dir*83,y-25),Vector2(-dir*83,y-25)+Vector2.from_angle(i*.4)*73,coat,3)
	else:
		for i in [-1,1]:
			var a=Vector2(i*26,y-77)
			oval(a,22,64,ink,.35*i+sin(clock*3)*.1)
			oval(a,11,51,Color("824251"),.35*i+sin(clock*3)*.1)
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
