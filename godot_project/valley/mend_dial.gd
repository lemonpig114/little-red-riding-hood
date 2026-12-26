extends Node2D

# Recessed brass chapter ring, drawn below the puppet. The four cardinal
# marks use engraved Roman numerals so they remain legible at gameplay zoom.
const INK=Color("ffd689")
const LIGHT=Color("fff7ce")
const R=195.
const Spring=preload("winding.gd")
const Motion=preload("mend_pose.gd")
var time:=0.
var dial:=0.

func present(t:float):
	time=t
	var pinch=Motion.arc(t,.875,1.11,1.12,1.224)
	dial=Motion.arc(t,.17,.78,1.24,1.72)*(1.-.62*pinch)
	visible=dial>.001
	if visible:
		var open=smoothstep(1.17,1.63,t)
		scale=Vector2.ONE*(.91+.09*smoothstep(.17,.91,t)-.074*pinch+.21*open)
		queue_redraw()

func stroke(a:Vector2,b:Vector2,c:Color,w:float):
	draw_line(a,b,c,w,true)

func number(n:int,alpha:float):
	var text=["XII","III","VI","IX"][n]
	var width=0.
	for letter in text:width+=7. if letter=="I" else 12.
	var left=-width*.5
	var c=Color(LIGHT,alpha)
	for letter in text:
		var x=left+(3.5 if letter=="I" else 6.)
		var p=Vector2(x,0)
		if letter=="I":
			stroke(p+Vector2(0,-8),p+Vector2(0,8),c,2.35)
		else:
			var foot=4.7 if letter=="X" else 0.
			stroke(p+Vector2(-4.7,-8),p+Vector2(foot,8),c,2.2)
			stroke(p+Vector2(4.7,-8),p+Vector2(-foot,8),c,1.24)
		for s in [-1.,1.]:
			var w=2.5 if letter=="I" or (letter=="V" and s>0.) else 5.6
			stroke(p+Vector2(-w,8*s),p+Vector2(w,8*s),c,1.)
		left+=7. if letter=="I" else 12.

func hand(angle:float,reach:float,w:float,a:float):
	var d=Vector2.from_angle(angle)
	var n=d.orthogonal()*w
	var stem=d*(reach-33.)
	var c=Color(INK,a)
	stroke(Vector2.ZERO,stem,c,w*.69)
	var bead=d*(reach-20.)
	draw_colored_polygon(PackedVector2Array([stem,bead+n,d*reach,bead-n]),Color(LIGHT,a))
	draw_arc(bead,2.2*w,0.,TAU,32,c,1.38,true)

# Flower and two fine briars, like the engraving on the bedroom watch.
func briar(alpha:float):
	var top=Vector2.UP*(R+6.)
	for s in [-1.,1.]:
		var last=top
		for i in range(1,29):
			var u=i/28.
			var d=Vector2.UP.rotated(s*u*.56)
			var p=d*(R+6.+sin(u*PI)*(11.+3.*cos(9.*u)))
			stroke(last,p,Color(INK,alpha*(1.-.72*u)),1.1)
			if i in [4,8,13,18]:
				var leaf=d.rotated(s*(.92 if i%3 else 1.96))
				var tip=p+leaf*(19.-u*8.)
				var mid=p.lerp(tip,.54)
				var v=leaf.orthogonal()*3.5
				draw_colored_polygon(PackedVector2Array([p,mid-v,tip,mid+v*.59]),Color(INK,alpha*.86))
				stroke(p,tip,Color(LIGHT,.64*alpha),.86)
			last=p
	for i in 5:
		var d=Vector2.UP.rotated(i*TAU*.2)
		var n=d.orthogonal()
		var p=top+d*9.
		var outline=PackedVector2Array([top+d*3.,p-n*5.1,p+d*4.-n*3.2,p+d*4.7+n*2.2,p+n*5.,top+d*3.])
		draw_colored_polygon(outline,Color(LIGHT,alpha*.63))
		draw_polyline(outline,Color(LIGHT,alpha),1.,true)
	draw_circle(top,2.55,Color(INK,alpha),true,-1.,true)

func angles()->Vector2:
	var turn=Spring.rewind_fraction(time)
	return Vector2(3.58-4.278*turn-.066*sin(PI*smoothstep(1.20,1.32,time)),-2.02-turn*.42)

func _draw():
	var turn=Spring.rewind_fraction(time)
	var flash=Motion.arc(time,1.16,1.216,1.233,1.40)
	var f=dial*(.53+.38*flash)
	var wipe=smoothstep(.15,.82,time)
	var needle=angles().x
	for side in [-1.,1.]:
		var a=-PI*.5
		var b=a+PI*side*wipe
		# A recessed edge keeps the enamel marks readable against pale sky.
		draw_arc(Vector2.ZERO,R-9.,a,b,120,Color("382931",f*.22),21.,true)
		draw_arc(Vector2.ZERO,R+6.,a,b,120,Color(INK,f*.46),1.05,true)
		draw_arc(Vector2.ZERO,R,a,b,120,Color(LIGHT,f*.71),1.62,true)
		draw_arc(Vector2.ZERO,R-19.,a,b,120,Color(INK,f*.46),1.,true)
	for i in 60:
		var angle=i*TAU/60.-PI*.5
		var appear=1.-smoothstep(wipe-.14,wipe+.02,minf(i,60-i)/35.)
		if appear<=.001:continue
		var d=Vector2.from_angle(angle)
		var strong=i%5==0
		var glint=pow(maxf(cos(angle-needle),0.),30.)
		var a=appear*f*(.86+.14*cos(4.*angle+2.1*time)+.54*glint)
		if glint>.02:
			draw_arc(Vector2.ZERO,R,angle-.055,angle+.055,6,Color(INK,glint*f*appear*.28),6.,true)
		stroke(d*(R-2.),d*(R-(16. if strong else 9.)),Color(LIGHT,a),3.1 if strong else 1.6)
		if i%15==0:
			draw_set_transform(d*(R-36.),0.)
			number(i/15,a)
			draw_set_transform(Vector2.ZERO,0.)
		elif strong:
			var mid=d*(R-32.)
			var side=d.orthogonal()*3.15
			draw_colored_polygon(PackedVector2Array([mid-d*8.,mid+side,mid+d*8.,mid-side]),Color(INK,a))
	# The long needle travels backwards with a small mechanical catch at release.
	briar(f*1.18)
	var sweep=Motion.arc(time,Spring.RELEASE_START,1.135,1.18,1.25)
	for i in range(1,7):
		var trail=i*(.032*sin(turn*PI)+.108*sweep)
		if trail>.015:stroke(Vector2.ZERO,Vector2.from_angle(needle+trail)*173.,Color(INK,f*(7-i)*.024),3.1)
	hand(needle,173.,3.65,f*1.08)
	hand(angles().y,140.,4.8,f*1.02)
