extends Node2D

var materials=[]

func stroke(points,ink,width):
	var line=Line2D.new()
	line.points=PackedVector2Array(points)
	line.default_color=Color(ink)
	line.width=width
	line.antialiased=true
	line.begin_cap_mode=Line2D.LINE_CAP_ROUND
	line.end_cap_mode=Line2D.LINE_CAP_ROUND
	add_child(line)
	return line

func height(x):
	return -329.+42.*sin(PI*(x-930.)/820.)

func pin(x,angle):
	var p=Vector2(x,height(x))
	var along=Vector2.DOWN.rotated(angle)
	var across=Vector2.RIGHT.rotated(angle)
	stroke([p-along*10.,p+along*10.],"543322",6)
	stroke([p-along*10.-across,p+along*9.-across],"c18349",4)
	stroke([p-along*10.-across*2.,p+along*7.-across*2.],"f1c886",1.4)
	stroke([p-across*3.,p+across*2.],"5f4935",3)

func build(ground,left_ground):
	# Tapered stake, twisted line and two turns of rope around the timber.
	var toe=Vector2(888,left_ground-45)
	stroke([toe,Vector2(878,-359)],"4c3023",20)
	stroke([toe-Vector2(2,0),Vector2(876,-359)],"815032",15)
	stroke([toe-Vector2(7,0),Vector2(871,-359)],"af7343",3.5)
	stroke([Vector2(871,-364),Vector2(884,-366)],"d49a5b",5.)
	for i in 10:
		var start=Vector2(876+i*.98+i%3,-311+i*34)
		stroke([start,start+Vector2(1,17+i%4)],"683d29",1.6)
	var foot=Vector2(1750,ground-47)
	stroke([foot,Vector2(1750,-355)],"513327",19)
	stroke([foot-Vector2(2,0),Vector2(1748,-356)],"875538",14)
	stroke([foot-Vector2(6,0),Vector2(1744,-356)],"bb8050",4)
	stroke([Vector2(1743,-360),Vector2(1756,-359)],"e2ad71",5)
	for i in 9:
		var y=-302+i*32
		stroke([Vector2(1748+i%4,y),Vector2(1747+i%4,y+14+i)],"70432d",1.4)
	for k in 2:
		var rope=[Vector2(875,-337-k)]
		for i in 101:
			var x=930.+8.2*i
			rope.append(Vector2(x,height(x)-k))
		stroke(rope,["523622","c39460"][k],[4.,1.5][k])
	for i in 3:
		var y=-341+i*4
		stroke([Vector2(865,y-2),Vector2(877,y),Vector2(892,y+1)],"563925",4.)
		stroke([Vector2(865,y-3),Vector2(877,y-1),Vector2(892,y)],"b99464",2.)
	for i in 4:
		var y=-333+i*4
		stroke([Vector2(1740,y-2),Vector2(1760,y)],"624128",5)
		stroke([Vector2(1740,y-3),Vector2(1760,y-1)],"bb8b55",2.5)
	stroke([Vector2(1756,-326),Vector2(1764,-313),Vector2(1762,-295)],"88603e",3)
	for j in 3:
		var x=[987.,1297.,1510.][j]
		var w=[258.,148.,190.][j]
		var h=[238.,123.,191.][j]
		var sheet=preload("wind_grid.gd").new()
		var blank=PlaceholderTexture2D.new()
		blank.size=Vector2(w,h)
		sheet.setup(blank,Vector2.ZERO,Rect2(0,0,w,h),4,preload("linen.gdshader"))
		sheet.position.x=x
		sheet.material.set_shader_parameter("size_px",Vector2(w,h))
		sheet.material.set_shader_parameter("style",float(j))
		materials.append(sheet.material)
		add_child(sheet)
		pin(x+7.,-.14+j*.12)
		pin(x+w-7.,.21-j*.13)

