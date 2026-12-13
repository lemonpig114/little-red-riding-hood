extends Node2D

const SHEETS=[preload("ochre.png"),preload("nocturne.png")]
const VALLEY=preload("res://assets/courtyard/valley.png")
var style:int
var layer:int
var ledges:Array
var rng=RandomNumberGenerator.new()

func color(a,b,c):
	return Color([a,b,c][style])

func oval(p,w,h,col):
	draw_set_transform(p,0,Vector2(w,h))
	draw_circle(Vector2.ZERO,1,col)
	draw_set_transform(Vector2.ZERO)

func shape(points,col):
	draw_colored_polygon(PackedVector2Array(points),col)

func _draw():
	rng.seed=1345
	if layer==0:
		sky()
	elif layer==1:
		grove()
	else:
		for r in ledges:
			wall(r)

func sky():
	var top=color("97a4a1","202641","859f9b")
	var base=color("fff0cd","ccbabe","ffe4b8")
	for i in 256:
		draw_rect(Rect2(-2500,-650+i*7,6500,8),top.lerp(base,smoothstep(0,180,i)))
	draw_rect(Rect2(-2500,1142,6500,2000),base)
	if style==0:
		draw_texture_rect(VALLEY,Rect2(-850,-550,3900,1990),false,Color(1,1,1,.78))
	else:
		var p=Vector2(1170,145)
		for k in 16:
			draw_circle(p,104+k*11,Color(1,.87,.66,.025))
		draw_circle(p,98,Color("ffefd2"))
		for k in 3:
			var points=[Vector2(-1800,2100)]
			for i in 120:
				var x=i*54-1800
				var y=330+150*k+sin(x*.004+k*1.7)*84+rng.randf_range(-30,30)
				points.append(Vector2(x,y))
			points.append(Vector2(4700,2100))
			shape(points,base.lerp(top,.26+k*.24))
		if style==1:
			for i in 75:
				draw_circle(Vector2(rng.randf_range(-500,3000),rng.randf_range(-300,230)),rng.randf_range(.7,2),Color("ffeeca"))
			for i in 9:
				var x=1540+i*45
				var y=335-rng.randf_range(10,115)
				var c=Color("555572")
				draw_rect(Rect2(x,y,48,330),c)
				shape([Vector2(x-8,y),Vector2(x+24,y-90-i%3*39),Vector2(x+56,y)],c)
				draw_rect(Rect2(x+21,y+21,6,20),base)
	for i in 150:
		var x=rng.randf_range(-1400,3600)
		var y=620+sin(x*.005)*88+rng.randf_range(-85,85)
		var c=color("758376","42445f","6e8980")
		c.a=.46
		oval(Vector2(x,y+302),rng.randf_range(40,132),rng.randf_range(131,236),c)

func grove():
	if style<2:
		var h=[756,702][style]
		var rect=Rect2([-527,-380][style],-130,1540,763)
		draw_texture_rect_region(SHEETS[style],rect,Rect2(0,0,1536,h))
		for x in [-1750,1930]:
			draw_texture_rect_region(SHEETS[style],Rect2(x,-295,1770,927),Rect2(0,0,1536,h),Color(.46,.51,.56,.86))
	else:
		paper_tree(Vector2(355,624))
		paper_tree(Vector2(2480,620))
	# Dark undercroft and masonry piers leave a passage below the bridge.
	var shade=color("303134","151a32","263b40")
	for i in 110:
		var c=shade
		c.a=smoothstep(0,74,i)*.94
		draw_rect(Rect2(-1500,600+6*i,5600,6),c)
	draw_rect(Rect2(-1500,1260,5600,900),shade)
	for x in [-150,220,1660,2110,2490]:
		draw_rect(Rect2(x,570 if x>1200 else 680,108,650),Color(shade,.72))
		for side in [-1,1]:
			var o=Vector2(x+54,781 if x>1200 else 898)
			draw_arc(o+Vector2(side*230,0),188,PI if side==1 else -PI/2,PI*1.5 if side==1 else 0.,26,Color(shade,.9),86,true)

func paper_tree(p):
	for i in 17:
		var a=p+Vector2(rng.randf_range(-488,500),rng.randf_range(-640,-510))
		var line=PackedVector2Array([p,p+Vector2(52,-230),p+Vector2(-20,-329),a+Vector2(0,110),a])
		draw_polyline(line,Color("453c42"),17,true)
		for j in 6:
			var q=a+Vector2(rng.randf_range(-120,120),rng.randf_range(-85,85))
			var w=rng.randf_range(65,166)
			var c=Color("264649").lerp(Color("a7ae69"),clampf((p.y-q.y-430)/300,0,1))
			var pts=[]
			for k in 11:
				pts.append(q+Vector2.from_angle(k*TAU/11)*Vector2(w,w*.66)*rng.randf_range(.84,1.13))
			shape(pts,c)
		if i%2==0:
			draw_circle(a+Vector2(0,142),14,Color("9b4035"))
	draw_set_transform(p)
	shape([Vector2(-210,0),Vector2(-35,-58),Vector2(6,-220),Vector2(-110,-399),Vector2(81,-290),Vector2(192,-380),Vector2(107,-190),Vector2(72,-57),Vector2(196,0)],Color("493941"))
	shape([Vector2(-168,0),Vector2(-35,-58),Vector2(6,-220),Vector2(-110,-399),Vector2(50,-236),Vector2(2,-49)],Color("97604a"))
	draw_set_transform(Vector2.ZERO)

func wall(r):
	var x=r.position.x
	var y=r.position.y
	var w=r.size.x
	if style<2:
		var tex=SHEETS[style]
		var n=ceili(w/1180.)
		for i in n:
			var width=w/n
			var src=minf(1536,width*1.35)
			draw_texture_rect_region(tex,Rect2(x+i*width-3,y-44,width+6,198),Rect2(0,757,src,267))
	else:
		draw_rect(Rect2(x,y,w,105),Color("26373b"))
		for row in 2:
			var left=x
			while left<x+w:
				var dx=minf(x+w-left,rng.randf_range(89,178))
				var o=Vector2(left,y+row*54)
				var c=Color("435057").lerp(Color("827766"),rng.randf_range(.08,.77))
				draw_set_transform(o)
				var d=minf(12,dx*.15)
				shape([Vector2(0,9),Vector2(dx-d,9),Vector2(dx-d,53),Vector2(d,51)],c)
				shape([Vector2(dx-d,9),Vector2(dx,0),Vector2(dx,44),Vector2(dx-d,53)],c.darkened(.44))
				shape([Vector2(0,9),Vector2(d,0),Vector2(dx,0),Vector2(dx-d,9)],Color("bdba87") if row==0 else c.lightened(.13))
				draw_set_transform(Vector2.ZERO)
				left+=dx
		for i in int(w/8):
			var q=Vector2(x+rng.randf()*w,y)
			draw_line(q,q+Vector2(-6,-rng.randf()*18),Color("8d9c60"),3)
	if r.size.y>230:
		draw_rect(Rect2(x,y+103,w,950),color("252832","111528","233139"))
	for i in int(w/36):
		var p=Vector2(x+rng.randf()*w,y)
		if i%4==0:
			var end=p+Vector2(-12,-rng.randf_range(21,45))
			draw_line(p,end,Color("84885e"),2,true)
			for k in 5:
				draw_circle(end+Vector2.from_angle(k*TAU/5)*5,4,Color("f5ebd2"))
			draw_circle(end,3,Color("d39b54"))



