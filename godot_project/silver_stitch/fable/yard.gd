extends "res://courtyard/set.gd"
const Cue=preload("res://silver_stitch/fable/guide.gd")
const Elder=preload("res://silver_stitch/fable/grandmother.gd")
const LINEN_PAIR=preload("res://silver_stitch/fable/washing.gdshader")
var granny=Elder.new()
var elder_shadow:MeshInstance3D
var clothes=[]
var pegs=[]
var opening:=0.

func laundry(tex:Texture2D)->void:
	add_child(granny)
	elder_shadow=shadow(Vector3.ZERO,1.9,.83)
	var s=Vector3(LINE_X,BAR,-1.)
	for side in [-1,1]:
		var q=s+Vector3(2.84*side,.19,0)
		pole(Vector3(q.x-.091*side,-.32,-1.06),q+Vector3.UP*.19,.088,.062,Vector3(.47,.326,.23))
		for i in 3:
			var y=q+Vector3.UP*(.024*i-.02)
			pole(y,y+Vector3.UP*.022,.076,.076,Vector3(.78,.63,.41))
	for j in 22:
		var a=2.84*(j/11.-1.)
		var b=a+2.84/11.
		pole(s+Vector3(a,.021*a*a,.0),s+Vector3(b,.021*b*b,.0),.014,.014,Vector3(.74,.55,.32))
	for side in [-1,1]:
		var m=material(LINEN_PAIR)
		m.set_shader_parameter("linen",maps.linen)
		m.set_shader_parameter("silhouette",tex)
		m.set_shader_parameter("grandma",granny.port.get_texture())
		m.set_shader_parameter("sign_side",float(side))
		var a=-1.36 if side<0 else 1.63
		var b=1.82 if side<0 else 3.64
		panel("Drying sheet",Vector3((a+b)*.5,.161,-.98+.02*side),b-a,BAR-.135,m,79)
		clothes.append(m)
		for u in [.092,.89]:
			var x=lerpf(a,b,u)
			var p=Vector3(x,BAR+.021*(x-LINE_X)*(x-LINE_X),-.922)
			pole(p-Vector3(.018,.122,0),p+Vector3(.018,.102,0),.025,.019,Vector3(.67,.45,.30))
			pegs.append([get_child(-1),x,side*u if side<0 else (1.-u)*.75])
	sheet=clothes[0]

func stage(t:float,sec:float,cast,location:Vector3)->void:
	light(sec,location)
	granny.stage(t,sec,location)
	elder_shadow.position=Vector3(granny.position.x,.019,granny.position.z)
	var peek=Cue.gate(t,Cue.PEEK+.04,Cue.PEEK+1.02,Cue.PEEK+2.1,Cue.PEEK+3.02)
	opening=smoothstep(Cue.CALL+.12,Cue.CALL+1.51,t)
	var roll=sin(PI*smoothstep(Cue.CALL+.1,Cue.CALL+2.38,t))
	var amount=opening+.186*peek+.075*roll
	var gust=.16+.074*sin(sec*2.41)+.053*cos(sec*3.79)
	gust+=.38*Cue.gate(t,Cue.YARD-2.16,Cue.YARD-.41,Cue.YARD+.28,Cue.YARD+1.61)+.4*roll
	var o=Vector2(location.x+1.166,.023)
	var h=cast.girl.hand_point()
	for m in clothes:
		m.set_shader_parameter("gust",gust)
		m.set_shader_parameter("gather",amount)
		m.set_shader_parameter("origin",o)
		m.set_shader_parameter("old_feet",Vector2(granny.position.x,granny.position.y-.018))
		m.set_shader_parameter("hand",o+h*Vector2(1,-1)*Cue.UNIT*1.055)
		m.set_shader_parameter("axis",Vector2(sin(cast.stick_angle),cos(cast.stick_angle)))
		m.set_shader_parameter("prop",1.-smoothstep(Cue.CALL+.27,Cue.CALL+.92,t))
		m.set_shader_parameter("witness",1.-smoothstep(Cue.CALL+.46,Cue.CALL+1.43,t))
		m.set_shader_parameter("strength",1.-smoothstep(Cue.CALL+.4,Cue.CALL+1.7,t))
	for peg in pegs:
		var x=peg[1]+peg[2]*amount*.81
		peg[0].position=Vector3(x,BAR+.021*(x-LINE_X)*(x-LINE_X),-.881)
