extends "mend_dial.gd"

# Split the rim between ticks. Read angles and scale before
# the live dial is cleared, and leave the pivot fixed in world space.
var impact:=Vector2.ZERO
var needles:=Vector2.ZERO
var origin_side:=1
var elapsed:=0.
var segments:=[]
const CUTS=[-2,2,4,10,13,17,23,27,33,36,41,44,49,56,58]
const STEP:=TAU/60.

func capture(source,point:Vector2,side:int):
	global_transform=source.global_transform
	needles=source.angles()
	impact=to_local(get_parent().to_global(point)).limit_length(R*.66)
	origin_side=side
	time=source.time
	# An immediate interrupt has only the palm sparks. Fade the fragments
	# in with the engraved rim so an unseen pair of hands cannot pop in.
	modulate.a=smoothstep(.17,.43,time)
	segments.clear()
	# The nearest section tears off first. Adjacent pieces share an edge
	# during the first few frames, then rotate about their own centres.
	var wipe=smoothstep(.15,.82,time)
	for i in CUTS.size()-1:
		var a=(CUTS[i]-.5)*STEP-PI*.5
		var b=(CUTS[i+1]-.5)*STEP-PI*.5
		var d=Vector2.from_angle((a+b)*.5)
		var pivot=d*R*.82
		var delta=pivot-impact
		var reach=acos(clampf(-d.y,-1.,1.))/PI
		var weight=1.-smoothstep(wipe-.15,wipe+.18,reach)
		var flow=delta.normalized().rotated(.39*sin(i*31.1))
		segments.append({
			a=a,b=b,pivot=pivot,weight=weight,
			delay=.009+.064*delta.length()/(R*1.65),
			spin=sin(i*32.13+2.2)*7.1,
			velocity=flow*(502.+219.*cos(i*5.32))+Vector2(165.*side,-137.+125.*sin(i*3.04))
		})
	sample(0.)

func sample(t:float):
	elapsed=t
	visible=t<.94
	if visible:queue_redraw()

func crack(end:Vector2,index:int,alpha:float):
	var delta=end-impact
	var n=delta.normalized().orthogonal()*(9.+5.*sin(index*7.2))
	var path=PackedVector2Array([impact,impact+.28*delta+n,impact+.53*delta-n*.54,impact+.61*delta+n*.27,end])
	draw_polyline(path,Color(LIGHT,alpha),1.74,true)
	stroke(path[2],path[2]+.13*delta-1.73*n,Color(INK,alpha*.84),1.)

func section(i:int):
	var part=segments[i]
	if part.weight<.01:return
	var t=maxf(0.,elapsed-part.delay)
	var f=part.weight*(1.-smoothstep(.122,.57+.14*cos(13.*i),t))
	if f<=.002:return
	var pivot=part.pivot
	var turn=part.spin*t
	var travel=part.velocity*((1.-exp(-2.9*t))/2.9)+Vector2.DOWN*683.*t*t
	var origin=pivot+travel-pivot.rotated(turn)
	draw_set_transform(origin,turn)
	var a=part.a
	var b=part.b
	var left=Vector2.from_angle(a)
	var right=Vector2.from_angle(b)
	var shine=.5+.5*cos(22.*t+i*4.)
	var white=Color(LIGHT,f*(.64+.34*shine))
	var gold=Color(INK,f*.64)
	var split_angle=lerpf(a,b,.5+.34*sin(i*11.5))
	var tip=Vector2.from_angle(split_angle)*(107.+42.*sin(i*31.22))
	var edge=PackedVector2Array([left*R,left*(158.+11.*sin(4.2*i)),tip,
		Vector2.from_angle(lerpf(split_angle,b,.62))*(146.+18.*cos(i*3.)),
		right*(162.+9.*cos(i*7.1)),right*R])
	var opening=smoothstep(.024,.113,t)
	var tint=Color("d8f2fa",f*(.075+.23*shine))
	draw_colored_polygon(edge,tint)
	draw_polyline(edge,Color(LIGHT,f*(.26+.41*shine)),1.4,true)
	draw_arc(Vector2.ZERO,R,a,b,21,white,2.3,true)
	draw_arc(Vector2.ZERO,R-19.,a,b,21,gold,1.36,true)
	draw_arc(Vector2.ZERO,R+6.,a,b,21,gold,1.06,true)
	for k in range(CUTS[i],CUTS[i+1]):
		var d=Vector2.from_angle(k*STEP-PI*.5)
		stroke(d*(R-2.),d*(R-(16. if k%5==0 else 9.)),white,3.1 if k%5==0 else 1.6)
		if k%15==0:
			draw_set_transform(origin+(d*(R-36.)).rotated(turn),turn)
			number(k/15,f)
			draw_set_transform(origin,turn)
	draw_set_transform(Vector2.ZERO,0.)
	# Thin slivers separate from the bevel, tumbling faster than the brass.
	if opening>0. and i%3!=1:
		var point=pivot+travel*1.28+Vector2(53.*sin(i*5.),-62.)*opening
		draw_set_transform(point,-turn*2.4)
		var lens=PackedVector2Array([Vector2(-8,-14),Vector2(12,-8),Vector2(-6,28+13*sin(i*5.))])
		draw_colored_polygon(lens,Color("bdecff",.37*f*opening))
		stroke(lens[1],lens[2],Color(LIGHT,f*opening),1.8)
		draw_set_transform(Vector2.ZERO,0.)
	var split=1.-smoothstep(.038,.154,elapsed)
	if split>0.:crack(left*R,i,split*f)

func _draw():
	for i in segments.size():section(i)
	var t=maxf(0.,elapsed-.052)
	var f=1.-smoothstep(.21,.64,t)
	if f>0.:
		for i in 2:
			var swing=-1. if i else 1.
			var offset=Vector2(origin_side*(241.+i*121.)*t,-(352.-i*197.)*t+624.*t*t)
			draw_set_transform(offset,0.)
			hand(needles[i]+swing*t*8.2*origin_side,140. if i else 173.,4.,f*.93)
		draw_set_transform(Vector2.ZERO,0.)
