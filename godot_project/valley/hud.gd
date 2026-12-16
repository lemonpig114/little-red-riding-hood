extends Node2D
const A=preload("atlas.gd")
var game
var font=ThemeDB.fallback_font
const ivory=Color("fff0cb")
const gold=Color("fbd291")
const dim=Color("91bcbb")
const bg=Color("09141ee0")

func label(p,s,size=26,col=ivory,mid=false):
	if mid:p.x-=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5
	draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,6,Color("06111aba"))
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
	label(Vector2(75,895),"红扣  %d / 6    每三枚加一颗心        银线  %d / 6    每两缕加两点攻击        N   换绣针   %s   %s"%[game.count("红扣"),game.count("银线"),pin,extra],25,gold)
	label(Vector2(75,956),A.ROOMS[game.room][3],23)
	label(Vector2(75,1023),"A / D  移动      空格  跳跃或借风      K  冲刺      J  攻击      E  调查或通行      R  回歇脚处      Shift + R  重开本试玩",24,dim)

func _draw():
	var size=get_viewport_rect().size
	var k=min(size.x/1920.,size.y/1080.)
	var origin=(size-Vector2(1920,1080)*k)*.5
	draw_set_transform(origin,0,Vector2.ONE*k)
	var id=game.room
	if game.map:
		atlas()
		return
	for i in game.max_hp():
		var p=Vector2(72+i*40,64)
		var c=Color("ba353b") if i<game.hp else Color("18141b")
		draw_circle(p,18,bg)
		draw_circle(p,14,ivory)
		draw_circle(p,12,c)
		for a in [-1,1]:draw_circle(p+Vector2(a*4,0),2,ivory)
	label(Vector2(55,126),A.ROOMS[id][2],32)
	label(Vector2(55,165),"M  地图    ·    "+("借风" if game.wind else ("水位下降" if game.dry else "白花幽林")),21)
	if id==34 and not game.wind and game.mobs.size():
		var b=game.mobs[0]
		label(Vector2(960,70),"开 花 的 鹿",33,ivory,true)
		draw_rect(Rect2(615,94,690,8),bg)
		draw_rect(Rect2(615,94,690.*maxf(0,b.hp)/b.full,8),gold)
	if game.prompt!="":
		var pos=(game.get_canvas_transform()*game.hero.position-origin)/k
		pos.x=clampf(pos.x,225,1695)
		pos.y=clampf(pos.y-231,120,907)
		label(pos,game.prompt,28,gold,true)
	if game.show_time>0:label(Vector2(960,953),game.notice,32,ivory,true)
	if id==0 and not game.state.cut:label(Vector2(960,1020),"A / D　行走　　 空格　跳跃　　 K　冲刺　　 J　斩击　　 E　调查或通行",24,ivory,true)
	if id==5 and game.time-game.base_time<9:label(Vector2(960,1023),"空格　跳跃　　 S + 空格　下穿倒木　　 E　进入岔路　　 M　地图",24,ivory,true)
	if game.splash>0:draw_rect(Rect2(-500,-500,3000,2080),Color(.65,.07,.1,game.splash))
	if game.shade>0:draw_rect(Rect2(-500,-500,3000,2080),Color(.024,.044,.08,game.shade))
