extends Node2D
const A=preload("atlas.gd")
var game
var font=ThemeDB.fallback_font
const ivory=Color("fff0cb")
const gold=Color("fbd291")
const dim=Color("91bcbb")
const bg=Color("09141ee0")
var _place_font:=FontVariation.new()
var _last_place:=-1
var _place_time:=0.

func _ready():
	_place_font.base_font=preload("res://title/fonts/NotoSerifSC-VF.ttf")
	_place_font.spacing_glyph=2
	get_window().size_changed.connect(_fit_place_font)
	_fit_place_font()

func _fit_place_font():
	# Keep the thin cross strokes in 地图 visible after downsampling to 720p.
	_place_font.variation_opentype={&"wght":560 if get_window().size.y<900 else 390}
	queue_redraw()

func _place_label(id:int):
	if _last_place!=id:
		_last_place=id
		_place_time=game.time
	var opacity:=1.-smoothstep(3.3,4.4,game.time-_place_time)
	if opacity<=0.:return
	var region:String="借风" if game.wind else ("水位下降" if game.dry else "白花幽林")
	var small:=get_window().size.y<900
	for row in 2:
		var pos:=Vector2(170,87+row*31)
		var line:String=A.ROOMS[id][2] if row==0 else "M 地图  ·  "+region
		var pixels:=27 if row==0 else (21 if small else 18)
		draw_string_outline(_place_font,pos,line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,4,Color("17202b",(.78 if small else .54)*opacity))
		draw_string(_place_font,pos,line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,Color(ivory,opacity*(.97 if row==0 or small else .85)))

func label(p,s,size=26,col=ivory,mid=false):
	if mid:p.x-=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5
	draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,6,Color(Color("06111a"),.73*col.a))
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func coord(i):
	return A.spot(i)*Vector2(.915,.7)+Vector2(41,110)

func atlas():
	var s=game.state
	draw_rect(Rect2(0,0,1920,1080),Color("081823f9"))
	label(Vector2(74,75),"白 花 幽 林    /    "+str(s.seen.size())+" · 60",37)
	label(Vector2(1830,70),"M  返回",23,gold,true)
	for e in A.EDGES:
		if e[0] not in s.seen and e[1] not in s.seen:continue
		var p=coord(e[0])
		var q=coord(e[1])
		if A.lock(e[0],e[1],s)!="":draw_dashed_line(p,q,Color("86695c"),3,10)
		else:draw_line(p,q,gold if game.room in e else Color("73948f"),3,true)
	for i in 60:
		var visited=i in s.seen
		if not visited and i not in A.neighbors(game.room):continue
		var p=coord(i)
		var c=gold if i==game.room else (ivory if visited else dim)
		draw_circle(p,9,c)
		if i==game.room:draw_circle(p,18,Color("bc3d2d"),false,6)
		label(p-Vector2(0,20),A.ROOMS[i][2],21,c,true)
	var pin=game.pin
	var extra={"燕尾针":"冲刺冷却缩短","邮差针":"每房挡一次伤害","风绒针":"滑翔更缓"}.get(pin,"尚未装配")
	label(Vector2(75,895),"红扣  %d / 6    每三枚多一朵白花        银线  %d / 6    每两缕加两点攻击        N   换绣针   %s   %s"%[game.count("红扣"),game.count("银线"),pin,extra],25,gold)
	label(Vector2(75,956),A.ROOMS[game.room][3],23)
	var extra_key="" if game.opening_traveller else "      Shift + R  重开本试玩"
	label(Vector2(75,1023),"A / D  移动      空格  跳跃或借风      K  冲刺      J  攻击      E  调查或通行      R  回歇脚处"+extra_key,24,dim)

func _draw():
	var size=get_viewport_rect().size
	var k=min(size.x/1920.,size.y/1080.)
	var origin=(size-Vector2(1920,1080)*k)*.5
	draw_set_transform(origin,0,Vector2.ONE*k)
	var id=game.room
	if game.map:
		modulate.a=1.
		atlas()
		return
	if game.bench and game.bench.seated():
		modulate.a=1.-smoothstep(3.4,4.,game.bench.age)
		if modulate.a==0.:return
	else:modulate.a=1.
	_place_label(id)
	if id==34 and not game.wind and game.mobs.size():
		var b=game.mobs[0]
		label(Vector2(960,70),"开 花 的 鹿",33,ivory,true)
		draw_rect(Rect2(615,94,690,8),bg)
		draw_rect(Rect2(615,94,690.*maxf(0,b.hp)/b.full,8),gold)
	if game.prompt!="":
		var pos=(game.get_canvas_transform()*game.hero.position-origin)/k
		pos.x=clampf(pos.x,225,1695)
		var near_seat=game.bench and (game.bench.active() or game.bench.ready(game))
		pos.y=clampf(pos.y+(57 if near_seat else -231),120,907)
		label(pos,game.prompt,28,gold,true)
	if game.basket_info>0.:
		var fade=smoothstep(0.,.23,game.basket_info)*smoothstep(0.,.18,3.6-game.basket_info)
		draw_rect(Rect2(52,202,556,112),Color(bg,.84*fade))
		draw_rect(Rect2(52,202,3,112),Color(gold,fade))
		label(Vector2(76,244),"小红帽的花篮",26,Color(gold,fade))
		label(Vector2(76,286),"蛋糕、葡萄酒，还有一些路上可能用得着的东西。",23,Color(ivory,fade))
	if game.refresh_hold>0.:
		label(Vector2(960,953),"按住 P 刷新怪物",28,ivory,true)
		draw_rect(Rect2(844,970,232,5),bg)
		draw_rect(Rect2(844,970,232*game.refresh_hold,5),gold)
	elif game.show_time>0:label(Vector2(960,953),game.notice,32,ivory,true)
	if id==0 and not game.state.cut and not (game.bench and game.bench.active()):label(Vector2(960,1020),"A / D　行走　　 空格　跳跃　　 K　冲刺　　 J　斩击　　 E　调查或通行",24,ivory,true)
	if id==5 and game.time-game.base_time<9:label(Vector2(960,1023),"空格　跳跃　　 S + 空格　下穿倒木　　 E　进入岔路　　 M　地图",24,ivory,true)
	if game.splash>0:draw_rect(Rect2(-500,-500,3000,2080),Color(.65,.07,.1,game.splash))
	if game.shade>0:draw_rect(Rect2(-500,-500,3000,2080),Color(.024,.044,.08,game.shade))
