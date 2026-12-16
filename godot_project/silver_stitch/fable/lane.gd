extends "res://silver_stitch/garden.gd"

const Cue=preload("res://silver_stitch/fable/guide.gd")
const Visitor=preload("res://silver_stitch/traveller.gd")
var wolf=Visitor.new()
var thorns:Array[MeshInstance3D]=[]
var starts:Array[Vector3]=[]
var sky:ShaderMaterial
var screen:MeshInstance3D
var cast=ShaderMaterial.new()
var feet:MeshInstance3D
var paw:MeshInstance3D
var shade:MeshInstance3D
var sun_gap:=0.
var star_time:=0.

func tree(at:Vector3,dir:float,s:float,dark:bool)->void:
	if dark:return
	if absf(at.x)<.25:at.x=1.32
	super.tree(at,dir,s,dark)

func _ready()->void:
	super()
	sky=get_child(0).material_override
	briar.visible=false
	snag.visible=false
	terraces()
	build_gap()
	add_child(wolf)
	wolf.build(self)
	feet=shadow(1.3)
	paw=shadow(1.9)
	shade=shadow(.82)
	shade.position=Cue.BASKET-Vector3.UP*.205
	shade.visible=false
	gate(0.,0.)
	land(0.,0.)

func shadow(w:float)->MeshInstance3D:
	var plane=PlaneMesh.new()
	plane.size=Vector2(w,w*.52)
	var m=ShaderMaterial.new()
	m.shader=preload("res://courtyard/contact.gdshader")
	var o=MeshInstance3D.new()
	o.mesh=plane
	o.material_override=m
	o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	return o

func terraces()->void:
	for i in range(1,Cue.PROFILE.size()):
		var p:Vector2=Cue.PROFILE[i-1]
		var q:Vector2=Cue.PROFILE[i]
		if p.y==0. and q.y==0.:continue
		var a=Vector3(p.x,p.y,.82)
		var b=Vector3(q.x,q.y,.82)
		var deep=Vector3.FORWARD*1.75
		var lip=Vector3.DOWN*.062
		quad(a,b,b+deep,a+deep,Color("9a805e"))
		quad(a,b,b+lip,a+lip,Color("73533e"))
		quad(a+lip,b+lip,Vector3(q.x,-.17,.82),Vector3(p.x,-.17,.82),Color("352838"))
		for j in int((q.x-p.x)*110):
			var e=a.lerp(b,r(0,1))
			var f=e+Vector3(r(-.048,.06),r(.012,.135),.002)
			tri(e,f,e+Vector3.RIGHT*.033,Color("554233")*r(.72,1.21),.014)
			if j%12==0:daisy(e+deep*.8,r(.08,.27),Color("fff6d4"))
	bake("The bank")

func cane(a:Vector3,c1:Vector3,c2:Vector3,end:Vector3,rad:float)->void:
	var p=a
	var tone=Color("392736").lerp(Color("654337"),r(.05,.75))
	for j in range(1,23):
		var u=j/22.
		var q=a.bezier_interpolate(c1,c2,end,u)
		var w=rad*(1.07-u*.88)
		var d=(q-p).normalized()
		rod(p-d*.004,q+d*.003,w+.002,w,tone,6)
		if j%3==1:
			var side=Vector3(-d.y,d.x,.08)*(1 if j%2 else -1)
			var tip=q+side*(r(.038,.087)+w)-d*.041
			tri(p,q,tip,tone*.85)
			tri(p,tip,p.lerp(q,.18)+Vector3.BACK*.018,Color("945e4e"))
		if j%6==3:
			for k in 3:
				var tip=q+Vector3(r(-.13,.13),r(.015,.113),r(-.045,.037))
				var e=q.lerp(tip,.52)
				var w2=Vector3(tip.y-q.y,q.x-tip.x,0)*.25
				tri(q,e+w2,tip,Color("655045"),.008)
				tri(q,tip,e-w2,Color("47313b"),.008)
		p=q

func build_gap()->void:
	rng.seed=5803
	for i in 8:
		var s=1. if i%2==0 else -1.
		var start=Vector3(.01-s*(.41+.033*i),.012,.04+.024*i)
		var h=[1.55,1.74,1.23,1.97,1.69,1.14,1.42,.88][i]
		var end=Vector3(s*r(.60,1.08),h,0)
		var a=Vector3(s*r(-.4,1.18),r(.33,1.21),.07)
		var b=Vector3(s*r(-.4,1.34),h+r(-.5,.37),-.14)
		cane(Vector3.ZERO,a,b,end,r(.019,.034))
		var split=Vector3.ZERO.bezier_interpolate(a,b,end,.5)
		cane(split,split+Vector3(-s*.33,.35,-.08),end+Vector3(-s*.56,-.2,0),end-Vector3(s*.56,.28,.08),.016)
		var twig=bake("Cane "+str(i))
		thorns.append(twig)
		twig.position=start
		starts.append(start)
	# This hooked point is always there before she reaches it.
	cane(Vector3(.06,0,0),Vector3(.45,.68,0),Vector3(-.54,.76,0),Cue.TIP,.032)
	var barb=bake("Hook at knee height")
	thorns.append(barb)
	starts.append(Vector3.ZERO)

func gate(open:float,passage:float)->void:
	sun_gap=open
	sky.set_shader_parameter("dusk",open)
	material.set_shader_parameter("dusk",open)
	for i in thorns.size():
		var side=1. if i%2==0 else -1.
		var s=smoothstep(.012*(i%4),.81+.043*(i%5),open)
		var f=clampf(s+passage*.65,0.,1.)
		var obj=thorns[i]
		obj.rotation.z=side*f*(1.16+.09*sin(i)) if i<8 else f*.89
		obj.position=starts[i]+Vector3(-side*.46*f,-.81*s-.48*passage,0)
		if i==8:obj.position=Vector3(-.14*f,-.92*(s+passage),0)

func illuminate(t:float,clock:float,cut:float,foot:Vector3)->void:
	material.set_shader_parameter("wind_time",clock)
	wolf.visible=t<8.57
	if wolf.visible:wolf.play(t,clock)
	paw.position=wolf.position+Vector3(0,.016,0)
	paw.visible=t<6.95
	var crossing=Cue.gate(t,5.79,6.99,7.65,8.75)
	var opening=smoothstep(.04,1.87,cut)
	gate(opening,crossing)
	var ground=Cue.ground(foot.x)
	feet.position=Vector3(foot.x,ground+.016,0)
	feet.rotation.z=atan((Cue.ground(foot.x+.03)-Cue.ground(foot.x-.03))/.06)
	var k=1./(1.+maxf(0.,foot.y-ground)*.54)
	feet.scale=Vector3(k,1,k)
	land(4.+clampf(cut*.86,0.,3.55),clock)
