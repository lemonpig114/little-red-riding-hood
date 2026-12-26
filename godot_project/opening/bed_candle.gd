extends Node2D
# The handle is the hand pivot. Table and walking poses use the same brass saucer.
const WICK=Vector2(19,-65)
var heat=0.
var clock=0.
var flick=0.
func ellipse(origin,rx,ry,dye):
	var points=PackedVector2Array()
	for i in 36:points.append(origin+Vector2.from_angle(TAU*i/36.)*Vector2(rx,ry))
	draw_colored_polygon(points,Color(dye))

func _draw():
	draw_arc(Vector2(2,0),8.,.05,TAU,32,Color("503327"),4.,true)
	draw_arc(Vector2(2,0),8.,2.,4.65,32,Color("e9b466"),1.75,true)
	ellipse(Vector2(19,7),20,5,"523729")
	ellipse(Vector2(19,5),21,4,"b07a42")
	ellipse(Vector2(19,4),18,3,"493344")
	ellipse(Vector2(19,4),11,2,"e4ae62")
	draw_rect(Rect2(11,-56,16,59),Color("af8167"))
	draw_rect(Rect2(13,-56,10,58),Color("e2bf8e"))
	draw_rect(Rect2(14,-56,4,58),Color("ffe6b4"))
	ellipse(Vector2(19,2),9,2,"cf995f")
	ellipse(Vector2(19,-56),8,3,"fff0d4")
	for d in [Vector2(12,-43),Vector2(17,-32),Vector2(22,-51)]:
		draw_line(Vector2(d.x,-56),d,Color("f7dba8"),2.5,true)
		draw_circle(d,1.8,Color("f7dba8"))
	draw_line(Vector2(19,-56),WICK,Color("392236"),1.9,true)
	if flick>0.:
		for j in 9:
			var a=Vector2.from_angle(-j*.36)
			draw_line(WICK+a*flick*26.,WICK+a*flick*31.,Color(1.,.74,.28,1.-flick),1.8,true)
	if heat<.01:return
	var a=3.*sin(9.*clock)+sin(clock*17.)
	draw_colored_polygon(PackedVector2Array([WICK+Vector2(-6,0),WICK+Vector2(-4,-8),WICK+Vector2(a,-24*heat),WICK+Vector2(6,-3),WICK+Vector2(5,3),WICK+Vector2(0,7),WICK+Vector2(-4,5)]),Color(1.,.59,.17,minf(heat,1.)))
	ellipse(WICK,4,6,"fff6b0")
	ellipse(WICK+Vector2(0,2),2,3,"fffdef")
