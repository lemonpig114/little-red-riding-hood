extends Node2D
const OAK=preload("res://orchard/ochre.png")
const BLUE=preload("res://orchard/nocturne.png")
const SKY=preload("res://assets/courtyard/valley.png")
var layer=0
var game
var rng=RandomNumberGenerator.new()
var dusk
var cold
var dark=Color("0a141d")
var glow=Color("ffe2a6")

func r(a,b):
	return rng.randf_range(a,b)

func box(x,y,w,h,col):
	draw_rect(Rect2(x,y,w,h),col)

func fog(x,y,w,h,top,base):
	draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),PackedColorArray([top,top,base,base]))

func oval(p,w,h,col,ang=0.):
	draw_set_transform(p,ang,Vector2(w,h))
	draw_circle(Vector2.ZERO,1,col)
	draw_set_transform(Vector2.ZERO)

func wood(a,b,w,end,col):
	var axis=(b-a).normalized().orthogonal()
	draw_colored_polygon(PackedVector2Array([a+axis*w,b+axis*end,b-axis*end,a-axis*w]),col)

func lamp(p,col):
	for j in 15:draw_circle(p,9+j*j*.86,Color(col,.043))
	draw_circle(p,16,col)
	draw_circle(p,7,Color.WHITE)

func sprig(p,h,col,ang):
	var q=p+Vector2.from_angle(ang-PI/2)*h
	draw_line(p,q,col,h*.034,true)
	for k in 5:
		for v in [-1,1]:
			var t=ang+v*(.96-k*.09)
			oval(p.lerp(q,.17+.175*k)+Vector2.from_angle(t-PI/2)*h*.11,h*(.19-.012*k),h*.048,col,t-PI/2)

func bark(a,b,w,v,col):
	wood(a,b,w,v,col)
	var normal=(b-a).normalized().orthogonal()
	for j in 10:
		var t=r(-.95,.95)
		var x=a+normal*t*w
		var y=b+normal*t*v
		draw_line(x.lerp(y,r(0,.45)),x.lerp(y,r(.55,1.)),Color(col.lightened(.3),.17),r(1,5),true)

func tree(p,h,f):
	var a=p
	var w=h*.082
	for j in 6:
		var q=a+Vector2(r(-.08,.08)*h,-h*.18)
		var v=w*r(.69,.94)
		bark(a,q,w,v,f)
		if j>0:
			var d=1 if rng.randf()>.5 else -1
			var b=q+Vector2(d*r(.09,.22),-r(.035,.11))*h
			bark(q,b,v*.65,v*.33,f)
			var c=b+Vector2(d*.09,-.105)*h
			wood(b,c,v*.33,2,f)
			wood(b,b+Vector2(d*.14,-.025)*h,v*.28,2,f)
			for n in 9:
				var start=b.lerp(c,r(0,1))
				var end=start+Vector2(r(-40,45),r(80,390))
				draw_line(start,end,Color(f,.85),r(1,5),true)
				for k in 7:oval(start.lerp(end,r(0,1)),r(4,9),r(9,20),f,r(-.8,.8))
		draw_circle(q,v,f)
		a=q
		w=v
	for j in 13:
		var t=a+Vector2(r(-410,410),r(-130,120))
		oval(t,r(136,300),r(77,160),f)
		for k in 17:oval(t+Vector2(r(-210,210),r(50,170)),r(10,48),r(6,27),f,r(-.7,.7))

func fir(p,h,col):
	wood(p,p-Vector2(0,h),h*.016,.4,col)
	for i in 11:
		var t=(i+1)/13.
		var q=p-Vector2(0,h*(1.-t))
		for side in [-1,1]:
			var tip=q+Vector2(side*(.02+.125*t)*r(.6,1.1),r(.065,.12))*h
			draw_colored_polygon(PackedVector2Array([q-Vector2(0,h*.074),tip,q+Vector2(0,h*.066)]),col)
			wood(q,tip+Vector2(-side*.018,.028)*h,h*(.004+.019*t),.2,col)

func sky():
	var low=Color("ffd597") if not cold else Color("a0c3be")
	box(-3200,-2100,6400,4600,Color("17283b"))
	fog(-3200,-1280,6400,1460,Color("23314d"),low)
	if not game.cave:
		draw_texture_rect(SKY,Rect2(-1720,-1030,3440,1920),false,Color(1,.87,.71,.32 if not cold else .15))
		var sun=Vector2(390,-374)
		for i in 45:draw_circle(sun,96+12*i,Color(low,.022))
		draw_circle(sun,105,Color("fff3c6") if not cold else Color("e7fff6"))
	for i in 3:
		var col=Color("425064").lerp(Color("182e41"),.28*i)
		if not cold:col=Color("986868").lerp(Color("263746"),i*.37)
		for j in range(-62,62):
			var x=j*40
			var y=-225+220*i+172*sin(x*.0024+i)+80*cos(x*.006)+r(0,42)
			box(x,y,41,1650,col)
			var a=Vector2(x,y+15)
			fir(a,r(85,410),col)
		fog(-2600,-510+i*185,5200,700,Color(low,0),Color(low,.36))
	fog(-2600,110,5200,820,Color(dark,0),dark)
	if game.cave:box(-2600,-1800,5200,3800,Color("0a2134cb"))

func woods():
	var id=game.room
	if id in [0,2,5,6,23,26,34,35,41]:
		ravine()
		return
	for i in range(-2,9):
		var x=i*660+r(-115,116)
		tree(Vector2(x,1090),r(2180,3200),Color("203444") if cold else Color("393440"))
	fog(-2450,-1980,9200,3070,Color("23304632"),Color("628d90c5") if cold else Color("ecaf7db5"))
	for i in 3:
		var x=1770*i-1150
		var tex=BLUE if cold else OAK
		draw_texture_rect_region(tex,Rect2(x,-1290+r(-170,177),2860,1550),Rect2(0,0,1536,699 if cold else 750),Color(.49,.55,.68,.56))
	if id in [1,23,38,9,46,48]:
		var col=Color("202531")
		for i in range(-2,7):
			var p=Vector2(840*i,-580 if id!=1 else 610)
			draw_arc(p,420,PI,TAU,38,col,108,true)
			box(p.x-476,p.y,112,1700,col)
			box(p.x-432,p.y-505,865,100,col)
			lamp(p-Vector2(0,347),glow)
	if game.water or id in [5,41]:
		var x=1540 if id==5 else 1120
		for k in range(-1,2):
			var mid=x+1720*k
			var col=Color("a1e3dc") if cold else Color("ffc68f")
			for j in 66:
				var w=r(9,60)
				var a=mid+r(-250,250)
				fog(a,-2350,w,3380,Color(col,.012),Color(col,r(.02,.22)))
			for j in 70:oval(Vector2(mid+r(-380,380),r(420,765)),r(30,180),r(22,87),Color(col,.054))
	if game.cave:
		for x in range(-1700,5300,100):
			var y=r(-675,-420)+sin(x*.003)*116
			box(x,-2900,102,2900+y,Color("121e2a"))
			wood(Vector2(x+50,y-6),Vector2(x+r(20,120),y+r(33,216)),56,2,Color("121e2a"))
			if rng.randf()<.18:lamp(Vector2(x,y),Color("8ffadc"))
	for i in range(-1,6):
		var x=i*1030+r(-140,140)
		tree(Vector2(x,1350),r(2380,3170),Color("142332") if cold else Color("31242d"))
	for j in 9:
		var x=r(-900,5100)
		draw_colored_polygon(PackedVector2Array([Vector2(x,-1710),Vector2(x+128,-1710),Vector2(x-765,1190),Vector2(x-1180,1190)]),Color(1,.84,.64,.034))
	fog(-2400,-1460,8800,2220,Color("18233800"),Color("66929c83") if cold else Color("e49e746e"))

func herb(p,bloom):
	var leaf=Color("82ad9a") if cold else Color("a6a25d")
	for j in 5:
		var a=r(-1,1)
		var q=p+Vector2.from_angle(a-PI/2)*r(9,50)
		wood(p,q,r(1,5),.2,leaf.darkened(r(0,.64)))
	if bloom:
		var head=p+Vector2(r(-29,29),-r(32,87))
		draw_line(p,head,leaf,2,true)
		for j in 5:
			var a=j*TAU/5.
			oval(head+Vector2.from_angle(a)*7,8,4.3,Color("fff1cb"),a)
		draw_circle(head,3.4,Color("dc932f"))

func shore():
	if game.room==5:
		var y=Vector2(0,1250)
		var a=Vector2(1870,300)
		for i in 52:
			var b=Vector2(1900+i*34,-252+maxf(0,absf(25-i)-8)*26+r(-8,7))
			draw_polygon(PackedVector2Array([a,b,b+y,a+y]),PackedColorArray([Color("453843"),Color("453843"),Color("394956"),Color("394956")]))
			wood(a.lerp(b,.5)+Vector2(0,17),a+y*r(.15,.8),r(4,16),1,Color("2426337b"))
			for k in 4:
				var p=a.lerp(b,r(0,1))
				oval(p+Vector2(0,10),r(9,38),r(6,21),Color("635444").darkened(r(.1,.55)),(b-a).angle())
				if k==0:herb(p,false)
			a=b
		for i in 86:herb(Vector2(r(2490,3020),-252),i%9==0)
		cascade(2700,-230,284,1172)
		fog(1910,-240,1730,1100,Color("f4d89500"),Color("bce0c076"))
	var lower=Color("09111c")
	var rim=Color("728a70") if cold else Color("8c7641")
	for i in range(-2,game.hills.size()+2):
		var a=game.point(i*game.CELL)
		var b=game.point((i+1)*game.CELL)
		var v=Vector2(0,2800)
		draw_polygon(PackedVector2Array([a,b,b+v,a+v]),PackedColorArray([dark,dark,lower,lower]))
		v.y=197
		draw_polygon(PackedVector2Array([a,b,b+v,a+v]),PackedColorArray([rim.darkened(.48),rim.darkened(.48),dark,dark]))
		for j in 48:
			var p=a.lerp(b,r(0,1))
			var q=p+Vector2(r(-68,68),r(80,350))
			wood(p+Vector2(0,38),q,r(7,39),2,Color(lower,r(.3,.86)))
			var m=p+Vector2(0,r(6,41))
			oval(m,r(13,61),r(6,23),rim.darkened(r(.15,.68)),(b-a).angle())
			if j%4==0:sprig(p,r(30,104),rim.darkened(.42),r(-1,1))
		draw_line(a,b,rim.lightened(.34),5,true)
		for j in 57:herb(a.lerp(b,r(0,1)),rng.randf()<(.25 if game.room in [2,7,34] else .068))
	for pad in game.pads:
		var a=Vector2(pad.x,pad.y)
		var b=a+Vector2(pad.z,0)
		ledge(a,b,game.room==5 and pad.z>613)

func _draw():
	rng.seed=5871+game.room*47+layer
	cold=game.cave or game.water or game.room in [41,14,16,52]
	match layer:
		0:sky()
		1:woods()
		2:shore()
		3:
			for i in range(-2,17):
				var x=566*i
				var p=game.point(x/1.13)+Vector2(x*.115,385+r(0,165))
				for j in 14:sprig(p+Vector2(r(-280,280),0),r(132,358),Color("07111b"),r(-1.28,1.28))

func cascade(x,y,w,h):
	var light=Color("a6eee4")
	for k in 47:
		var a=x+r(-w*.46,w*.46)
		fog(a,y,r(10,w*.27),h,Color(light,r(.01,.08)),Color(light,r(.045,.24)))
	for k in 76:
		oval(Vector2(x+r(-w*.85,w*.85),y+h+r(-120,94)),r(80,310),r(30,115),Color(light,.05))

func ridge(x,y,w,h,col):
	var pts=PackedVector2Array()
	for j in 27:
		var f=j/26.
		var p=Vector2(x+w*f,y+sin(f*TAU)*49+r(-11,10))
		pts.append(p)
		if j%3==0:
			fir(p+Vector2(0,30),r(130,441),col)
	pts.append(Vector2(x+w,y+h))
	pts.append(Vector2(x,y+h))
	draw_colored_polygon(pts,col)
	for j in 25:
		var f=r(.05,.95)
		var p=Vector2(x+w*f,y+sin(f*TAU)*49+20)
		wood(p,p+Vector2(r(-175,160),h*r(.32,.86)),r(5,27),1,Color(col.lightened(.12),.23))

func ravine():
	var sh=Color("182032")
	var id=game.room
	var mist=Color("81aca6") if cold else Color("ffca8c")
	var vista=id in [5,0,2,35,34,6]
	if vista:
		var at=Vector2(1340,-612)
		for j in 7:
			var p=at+Vector2((j-3)*79,r(-114,88))
			var h=240 if j==3 else r(80,185)
			var col=Color("635263")
			box(p.x-43,p.y,86,600,col)
			wood(p,p-Vector2(0,h),62,2,col)
			for k in 4:box(p.x-25+16*k,p.y+45,7,28,mist)
		ridge(656,-401,1750,2340,Color("635264"))
		fog(-1900,-975,7700,1580,Color(mist,.14),Color(mist,.86))
	else:
		ridge(90,-900,975,2830,Color("33465b"))
		ridge(1405,-1130,2100,3210,Color("253c50"))
		cascade(1220,-1700,380,2060)
		fog(-1900,-1530,7700,2180,Color(mist,.02),Color(mist,.53))
	for j in 58:
		var p=Vector2(r(-1500,4800),r(420,680))
		fir(p,r(320,1020),Color("485462") if cold else Color("826962"))
	fog(-1900,-370,7800,1310,Color(mist,.04),Color(mist,.61))
	if id==41:
		for side in [-1,1]:
			for j in 4:
				var p=Vector2(1210+side*(440+j*236),720)
				var q=p+Vector2(side*r(220,640),-r(1030,1670))
				bark(p,q,126,87,Color("1c3442"))
				for k in 9:
					var a=q.lerp(p,r(.04,.75))
					var b=a+Vector2(-side*r(100,480),r(-80,168))
					wood(a,b,r(22,71),1,Color("1c3442"))
					for n in 8:
						var c=a.lerp(b,r(.2,1))
						wood(c,c+Vector2(r(-26,26),r(60,370)),r(2,10),.4,Color("203944"))
		fog(-1900,-970,7700,1590,Color(mist,.05),Color(mist,.52))
	if id in [26,23,34]:
		var p=Vector2(1220,94 if id==26 else 380)
		var col=Color("223344")
		for j in range(-2,4):
			var q=p+Vector2(1090*j,0)
			draw_arc(q,545,PI,TAU,60,col,133,true)
			for k in 26:
				var a=Vector2.from_angle(PI+PI*k/25.)
				draw_line(q+a*480,q+a*606,Color("394959"),6,true)
			box(q.x-611,q.y-15,146,1200,col)
			box(q.x-547,q.y-688,1095,144,col)
			for k in 19:box(q.x-544+k*60,q.y-760,11,76,col)
			box(q.x-549,q.y-765,1101,14,col)
			for k in 55:
				var x=q.x+r(-540,540)
				var b=Vector2(x,q.y-661)
				wood(b,b+Vector2(r(-16,18),r(70,253)),r(4,19),1,sh)
			if j==0:lamp(q-Vector2(0,426),glow)
		fog(-1900,-970,7700,1590,Color(mist,0),Color(mist,.46))
	var tex=BLUE if cold else OAK
	for x in [-2170,2020]:
		draw_texture_rect_region(tex,Rect2(x,-1560,2650,1970),Rect2(0,0,1536,699 if cold else 750),Color(.48,.46,.57,.92))
	for j in 7:
		var x=r(450,2450)
		draw_colored_polygon(PackedVector2Array([Vector2(x,-1520),Vector2(x+76,-1520),Vector2(x-1057,1310),Vector2(x-1388,1310)]),Color(1,.84,.62,.034))
	fog(-1600,106,7200,940,Color(sh,0),Color(sh,.91))

func ledge(a,b,deep):
	var f=Color("26232b") if not cold else Color("132535")
	var rim=Color("b59767") if not cold else Color("8aab99")
	var w=b.x-a.x
	var h=159 if deep else 79
	var pts=PackedVector2Array([a,b])
	for j in range(18,-1,-1):
		var t=(j+.18)/19.
		pts.append(a.lerp(b,t)+Vector2(0,h*(.41+.59*sin(t*PI))+r(-15,17)))
	draw_colored_polygon(pts,f)
	for j in int(w/5.):
		var p=a.lerp(b,r(.03,.91))
		p.y+=r(8,h*.55)
		draw_line(p,p+Vector2(r(10,w*.09),r(-8,9)),Color(rim,r(.05,.3)),r(1,6),true)
	for j in int(w/39.):
		var p=a.lerp(b,r(.07,.94))
		var q=p+Vector2(r(-18,18),r(69,235))
		wood(p,q,r(4,13),.7,f)
		for k in 8:oval(p.lerp(q,r(.26,1.)),r(3,9),r(6,19),f,r(-1.,1.))
		if j%2==0:sprig(p,r(27,76),rim.darkened(.62),r(-1,1))
	for j in int(w/7.):
		var p=a.lerp(b,r(0,1))
		oval(p,r(6,29),r(3,12),rim.darkened(r(.27,.64)))
		herb(p,rng.randf()<.043)
	draw_line(a,b,rim,3,true)
