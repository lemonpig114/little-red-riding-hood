extends Node2D
const Q=preload("res://silver_stitch/fable/guide.gd")
const RED=preload("res://assets/silver_stitch/cloth.png")
const WHITE=preload("res://assets/courtyard/linen.png")
const HAND=preload("res://assets/silver_stitch/hand.png")
const BAG=preload("res://assets/silver_stitch/basket.png")
const GOLD=Color("e5b179")
const DARK=Color("32182a")
const K=Vector2(257,150)
const P=Vector2(500,302)
var scene
var t:float
var close:=0.
var lens=Transform2D.IDENTITY
var grip=Vector2.ZERO
var point=Vector2.ZERO
var branch=Vector2.ZERO

func direct(s,time:float):
	scene=s
	t=time
	close=0.
	s.cast.visible=true
	s.crane.transform=Transform2D.IDENTITY
	var c=s.cast
	var k=c.scale.x
	grip=c.position+c.girl.hand_point()*k
	point=s.country.frame(Q.TIP)
	branch=c.position+Vector2(-70,-124)*k
	if t>=1.5 and t<Q.YARD:
		var past=t>=Q.MATCH
		var a=smoothstep(Q.TRACK,Q.MATCH,t)
		var b=smoothstep(Q.MATCH,Q.YARD,t)
		var z=smoothstep(4.16,7.94,t)
		var size=lerpf(.19*k*smoothstep(1.5,2.53,t),1.84,z)
		var angle=0.
		var anchor=c.position+Vector2(2,-166)*k
		var destination=anchor.lerp(Vector2(495,486),z)
		if past:
			size=.104*k
			angle=-.98
			destination=branch
		var final_pos=Vector2(860,530)
		var eased=a if not past else 1.-b
		var center=destination.lerp(final_pos,eased)
		var scale_now=exp(lerpf(log(size),log(9.3),eased))
		lens=Transform2D(lerpf(angle,-.47,eased),Vector2.ONE*scale_now,0.,center)
		lens.origin-=lens.basis_xform(K)
		if past:
			var cam=Transform2D(lens.get_rotation()-angle,Vector2.ONE*scale_now/size,0.,center)
			cam.origin-=cam.basis_xform(branch)
			cam.origin.x+=17000.*smoothstep(.45,.94,eased)
			s.crane.transform=cam
			var settle=smoothstep(Q.YARD-1.01,Q.YARD,t)
			lens.x*=1.-.99*settle
			lens.y*=1.-.99*settle
			lens.origin=center-lens.basis_xform(K)
		else:
			close=z
			pan_out(s,anchor,z)
	elif t>=Q.FOLD+5.35 and t<Q.LIFT+.26:
		var z=smoothstep(Q.SEW-.95,Q.SEW+1.39,t)*(1.-smoothstep(Q.RETURN+1.5,Q.LIFT+.26,t))
		close=z
		var pos=c.position+Vector2(20,-148)*k
		var tuck=smoothstep(Q.FOLD+5.35,Q.SEW-.94,t)*(1.-smoothstep(Q.LIFT-.54,Q.LIFT+.26,t))
		var size=lerpf(.077*k*tuck,1.93,z)
		pan_out(s,pos,z)
		var follow=s.crane.transform*grip+Vector2(-34,116)*size
		if t>=Q.RETURN:pos=follow.lerp(pos,smoothstep(.16,.63,z))
		lens=Transform2D(0.,Vector2.ONE*size,0.,pos.lerp(Vector2(968,596),z)-P*size)
	queue_redraw()

func pan_out(s,pivot,z):
	var zoom=1.+1.35*z
	var center=pivot.lerp(Vector2(-1360,430),smoothstep(.13,.89,z))
	s.crane.transform=Transform2D(0.,Vector2.ONE*zoom,0.,center-pivot*zoom)

func line(a,b,col,w):
	draw_line(a,b,col,w,true)

func cloth(vertices,tex=RED,tint=Color.WHITE):
	var uv=PackedVector2Array()
	var polygon=PackedVector2Array(vertices)
	if Geometry2D.triangulate_polygon(polygon).is_empty():
		polygon=Geometry2D.convex_hull(polygon)
		if polygon.size()<4:return
		polygon.resize(polygon.size()-1)
	for p in polygon:uv.append(Vector2(.55+p.x*.00050,.21+p.y*.001))
	draw_polygon(polygon,PackedColorArray([tint]),uv,tex)

func finger(at:Vector2,side:float,size:float,turn:float,tint=Color.WHITE):
	var tr=Transform2D(turn,Vector2(size*side,size),0.,at)
	draw_set_transform_matrix(lens*tr)
	draw_texture(HAND,Vector2(-42,-490),tint)
	draw_set_transform_matrix(lens)

func stick(base:Vector2,angle:float,tone:Color,clip:=false):
	var tr=Transform2D(angle,base)
	for pair in [[Vector2(0,24),Vector2(-6,-109)],[Vector2(-6,-109),Vector2(8,-202)],[Vector2(-4,-81),Vector2(-48,-148)],[Vector2(4,-148),Vector2(36,-190)]]:
		var a=tr*pair[0]
		var b=tr*pair[1]
		if clip:
			if b.y>=301.:continue
			if a.y>301.:a=a.lerp(b,(301.-a.y)/(b.y-a.y))
		line(a,b,tone,9 if pair[0].x==0 else 6)

func border(tip:Vector2,sway:float):
	var spill=840.*smoothstep(.26,.48,close)
	var fold=1.-smoothstep(.26,.52,close)
	if t>=Q.MATCH and t<Q.YARD:fold=smoothstep(Q.MATCH+.84,Q.YARD-1.,t)
	var p=Vector2(-180-spill+285*fold,49+sway-spill*.18333-155*fold)
	var q=Vector2(420,159)
	var r=q.lerp(tip,.44)+Vector2(0,6)
	var edge=Vector2(minf(435,tip.x-65),493+sway)
	var hem=tip.lerp(edge,.52)+Vector2(19,7)
	cloth([p,q,r,tip,hem,edge,Vector2(81,546-151*fold),Vector2(-150-spill+142*fold,581+spill*.11-288*fold)])
	for i in 4:
		var root=q.lerp(tip,.25+i*.16)
		var tail=root.lerp(Vector2(70,344+i*10),.62+i*.07)
		draw_colored_polygon(PackedVector2Array([root,tail,root.lerp(tail,.35)+Vector2(0,17)]),Color(.22,.03,.065,.11))
	draw_polyline(PackedVector2Array([p,q,r,tip,hem,edge]),Color("54232a"),5.,true)
	draw_dashed_line(K,p+Vector2(0,24),GOLD,2.8,9.,true,false)
	draw_dashed_line(K,q+Vector2(0,24),GOLD,2.8,9.,true,false)
	draw_dashed_line(q+Vector2(0,24),tip+Vector2(-24,24),GOLD,2.8,9.,true,true)
	draw_dashed_line(tip+Vector2(-24,24),edge-Vector2(5,19),GOLD,3.,9.,true,true)
	for side in [-1,1]:
		var path=PackedVector2Array()
		for i in 25:
			var a=i*TAU/24.
			path.append(K+Vector2(side*10*(1.-cos(a)),8*sin(a)-3*(1.-cos(a))))
		draw_polyline(path,Color("763039"),6.,true)
		draw_polyline(path,GOLD,3.,true)
		line(K,K+Vector2(6*side,11),GOLD,3.)
	draw_circle(K,3.,Color("ffe0a0"),true,-1,true)

func catch_hem():
	var grab=smoothstep(2.06,2.85,t)
	var free=smoothstep(6.72,8.03,t)
	var lift=sin(PI*smoothstep(6.42,7.98,t))
	var tip=Vector2(683,245)
	var thorn=point.lerp(lens*Vector2(716,202),close)
	var caught=lens.affine_inverse()*thorn
	if t<Q.MATCH:
		tip=Vector2(468,317).lerp(caught,grab).lerp(Vector2(683,245),free)
		tip.y-=lift*155.
		tip+=Vector2(0,3*sin(t*3.4))*(1.-smoothstep(9.,12.,t))
	border(tip,2.7*sin(2.77*t)*(1.-smoothstep(9.,12.,t)))
	if t>=Q.MATCH:return
	var v=caught+Vector2(453,-14)*smoothstep(6.92,8.75,t)
	if t<8.73 and t>2.08:
		draw_colored_polygon(PackedVector2Array([v+Vector2(1050,1000),v+Vector2(41,16),v+Vector2(-19,-53),v+Vector2(6,23),v+Vector2(1032,1022)]),Color("412736"))
		line(v+Vector2(29,29),v+Vector2(265,249),Color("815547"),4)
	var rest=smoothstep(6.89,8.73,t)
	var hand=(tip+Vector2(-32,15)).lerp(Vector2(335,193),rest)
	hand.x-=800*smoothstep(8.86,10.88,t)
	if t<10.94 and close>.05:
		hand.x-=840.*(1.-smoothstep(.21,.72,close))
		finger(hand,-1.,.48,.19,Color(1,1,1,smoothstep(.21,.44,close)))

func seam():
	var progress=smoothstep(Q.SEW+.84,Q.TOO_SMALL-.73,t)
	var mouth=PackedVector2Array([Vector2(406,286),Vector2(452,300),Vector2(507,306),Vector2(564,299),Vector2(591,289)])
	var bottom=PackedVector2Array([Vector2(591,289),Vector2(568,361),Vector2(514,389),Vector2(453,372),Vector2(406,286)])
	draw_colored_polygon(PackedVector2Array([mouth[0],Vector2(506,275),mouth[4],Vector2(514,365)]),Color("421426"))
	var raising=smoothstep(Q.RETURN+.1,Q.RETURN+2.46,t)
	var pickup=P+Vector2(34,-116)*raising
	if t>=Q.TRY-.5 and t<Q.LAST+2.18:
		var sink=smoothstep(Q.KEEP+.26,Q.LAST+1.87,t)
		var pt=Vector2(235+264*smoothstep(Q.TRY-.5,Q.KEEP,t),278+263*sink)
		var angle=1.46*(1.-smoothstep(Q.TRY-.4,Q.KEEP,t))
		var shadow=Color("3b2031")
		shadow.a=smoothstep(Q.TRY-.5,Q.TRY+.67,t)
		stick(pt,angle,shadow,true)

	if t>=Q.RETURN and close>.01:
		var handle=pickup+Vector2(-12,40)
		line(pickup,Vector2(499,317),DARK,12)
		if raising>.25:line(handle-Vector2(52,13)*raising,handle+Vector2(52,13)*raising,DARK,10)
	cloth([mouth[0],mouth[1],mouth[2],mouth[3],mouth[4],bottom[1],bottom[2],bottom[3]],RED,Color(1.2,1.08,.94))
	draw_polyline(mouth,Color("f9ae88"),3.,true)
	draw_polyline(bottom,Color("672331"),4.,true)
	var tip=bottom[4]
	for i in 16:
		var seg=3-i/4
		var a=bottom[seg+1].lerp(bottom[seg],float(i%4)*.25)
		var b=bottom[seg+1].lerp(bottom[seg],float(i%4)*.25+.161)
		if progress*16>i:
			tip=b
			line(a,b,Color("faecc8"),3.5)
	if t<Q.TOO_SMALL:
		var pull=sin(PI*fmod(progress*4.,1.))
		var retreat=smoothstep(Q.TOO_SMALL-.91,Q.TOO_SMALL,t)
		var q=tip+Vector2(62+pull*49+260*retreat,-99-pull*52-211*retreat)
		var path=PackedVector2Array()
		for i in 23:
			var u=i/22.
			path.append(tip.lerp(q,u)+Vector2(93,60)*sin(PI*u))
		draw_polyline(path,Color(1.,.9,.81,1.-retreat),2.,true)
		line(tip,q,Color(1.,.94,.9,1.-retreat),4.)
		finger(Vector2(405,264).lerp(Vector2(235,252),retreat),-1,.37+.05*retreat,.14-.38*retreat)
		finger(q,.98,.55,-.45,Color("e1c5a1"))
	if t>=Q.TOO_SMALL-.12 and t<Q.LAST+1.87:
		var turn=smoothstep(Q.TRY-.4,Q.KEEP,t)
		var twig=Vector2(235,252)+Vector2(-330,65)*(1.-smoothstep(Q.TOO_SMALL-.12,Q.TOO_SMALL+.81,t)+smoothstep(Q.LAST+1.01,Q.LAST+1.87,t))
		stick(twig,1.46*(1.-turn),Color("543420"))
		if t>=Q.TOO_SMALL:finger(twig,-1,.42,-.24)
	elif t>=Q.LAST+1.87 and close>.01:
		var f=smoothstep(Q.LAST+1.83,Q.LAST+3.13,t)
		finger(pickup+Vector2(-390,55)*(1.-f),-1.,.40+.11*smoothstep(Q.YEARS,Q.RETURN,t),.23,Color(1,1,1,smoothstep(.04,.54,close)))

func _draw():
	if not scene:return
	if t>=Q.EMBRACE and t<Q.SEW+.46:
		var v=scene.memory
		var g=scene.yard.granny
		var bag=v.frame(Vector3(.755,.203,.17))
		draw_texture_rect(BAG,Rect2(bag-Vector2(116,94),Vector2(232,188)),false,Color("d3a982"))
		var settle=smoothstep(Q.FOLD+3.38,Q.FOLD+4.96,t)
		var a=v.frame(g.palm[1]).lerp(bag+Vector2(-108,-45),settle)
		var b=v.frame(g.palm[0]).lerp(bag+Vector2(88,-49),settle)
		var end=(a+b)*.5+Vector2(0,lerpf(194,88,settle))
		if t>Q.EMBRACE+.71:
			cloth([a,a.lerp(b,.5)+Vector2(0,26),b,end+Vector2(84,7),end,end-Vector2(89,-6)],WHITE)
	if t>=1.58 and t<Q.YARD:
		draw_set_transform_matrix(lens)
		catch_hem()
	elif t>=Q.FOLD+5.35 and t<Q.LIFT+.26:
		draw_set_transform_matrix(lens)
		border(Vector2(790,180),sin(t*2.2)*2)
		if t>=Q.SEW+.35:seam()
