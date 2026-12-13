extends Node3D
# Metres. Play plane z=0. Positive z is toward the lens.
const PAINT=preload("res://courtyard/paint.gdshader")
const SOLID=preload("res://courtyard/object.gdshader")
const FABRIC=preload("res://courtyard/linen.gdshader")
const CONTACT=preload("res://courtyard/contact.gdshader")
const STEPS=[[-13.,-5.1,.91],[-5.1,-3.7,.45],[-3.7,3.55,0.],[3.55,5.65,.77],[5.65,7.6,1.54],[7.6,13.,2.22]]
const BAR=3.34
const LINE_X=1.08
const SPAN=4.62
var materials:Array[ShaderMaterial]=[]
var contacts:Array[MeshInstance3D]=[]
var maps={}
var sheet:ShaderMaterial
var foot:MeshInstance3D
var dressed:=true

func material(shader:Shader)->ShaderMaterial:
	var m=ShaderMaterial.new()
	m.shader=shader
	materials.append(m)
	return m

func piece(label:String,shape:Mesh,mat:Material,where:Vector3)->MeshInstance3D:
	var obj=MeshInstance3D.new()
	obj.name=label
	obj.mesh=shape
	obj.material_override=mat
	obj.position=where
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	return obj

func panel(label:String,pos:Vector3,w:float,h:float,mat:Material,grid:=0)->MeshInstance3D:
	var face=QuadMesh.new()
	face.size=Vector2(w,h)
	face.subdivide_width=grid
	face.subdivide_depth=grid
	return piece(label,face,mat,pos+Vector3.UP*h*.5)

func art(key:String,pos:Vector3,w:float,h:float,uv:=Vector4(0,0,1,1),bend:=0.,tint:=Vector3.ONE,weight:=1.)->MeshInstance3D:
	var m=material(PAINT)
	m.set_shader_parameter("art",maps[key])
	m.set_shader_parameter("type_id",{"apple":1,"kit":2,"valley":3}[key])
	m.set_shader_parameter("region",uv)
	m.set_shader_parameter("bend",bend)
	m.set_shader_parameter("tint",tint)
	m.set_shader_parameter("weight",weight)
	return panel(key,pos,w,h,m,20 if bend!=0. else 0)

func pole(a:Vector3,b:Vector3,base:float,end:float,color:Vector3)->void:
	var mesh=CylinderMesh.new()
	mesh.radial_segments=10
	mesh.height=(b-a).length()
	mesh.top_radius=end
	mesh.bottom_radius=base
	var m=material(SOLID)
	m.set_shader_parameter("dye",color)
	var post=piece("Timber",mesh,m,(a+b)*.5)
	post.basis=Basis(Quaternion(Vector3.UP,(b-a).normalized()))

func shadow(at:Vector3,w:float,d:float)->MeshInstance3D:
	var plane=PlaneMesh.new()
	plane.size=Vector2(w,d)
	var m=ShaderMaterial.new()
	m.shader=CONTACT
	var s=piece("Contact",plane,m,at+Vector3.UP*.012)
	contacts.append(s)
	return s

func terrace(a:float,b:float,y:float)->void:
	var block=StaticBody3D.new()
	var box=CollisionShape3D.new()
	box.shape=BoxShape3D.new()
	box.shape.size=Vector3(b-a,3.,2.2)
	block.add_child(box)
	block.position=Vector3((a+b)*.5,y-1.5,0)
	add_child(block)
	var mesh=BoxMesh.new()
	mesh.size=Vector3(b-a,3.,2.)
	var m=material(SOLID)
	m.set_shader_parameter("path",true)
	piece("Earth",mesh,m,Vector3((a+b)*.5,y-1.5,-.34))
	dress_bank(a,b,y)

func floor_at(x:float)->float:
	for s in STEPS:
		if x<s[1]:return s[2]
	return 0.

func laundry(tex:Texture2D)->void:
	var s=Vector3(LINE_X,BAR,-1.)
	for side in [-1,1]:
		var q=s+Vector3(2.84*side,.19,0)
		pole(Vector3(q.x-.091*side,-.32,-1.06),q+Vector3.UP*.19,.088,.062,Vector3(.47,.326,.23))
		for i in 3:
			var y=q+Vector3.UP*(.024*i-.02)
			pole(y,y+Vector3.UP*.022,.076,.076,Vector3(.78,.63,.41))
	for j in 18:
		var a=2.84*(j/9.-1.)
		var b=a+2.84/9.
		pole(s+Vector3(a,.021*a*a,.0),s+Vector3(b,.021*b*b,.0),.014,.014,Vector3(.74,.55,.32))
	sheet=material(FABRIC)
	sheet.set_shader_parameter("linen",maps.linen)
	sheet.set_shader_parameter("silhouette",tex)
	panel("Line-dried linen",Vector3(LINE_X,.10,-.98),SPAN,BAR-.04,sheet,80)
	for x in [-2.13,-.52,1.98]:
		var p=s+Vector3(x,.021*x*x,.062)
		pole(p-Vector3(.018,.122,0),p+Vector3(.018,.102,0),.025,.019,Vector3(.67,.45,.30))

func actor(tex:Texture2D)->MeshInstance3D:
	var m=material(PAINT)
	m.set_shader_parameter("actor",true)
	m.set_shader_parameter("art",tex)
	m.set_shader_parameter("weight",.66)
	m.set_shader_parameter("tint",Vector3(1.045,1.02,1.))
	return panel("Little Red",Vector3.ZERO,1960.*.00275,1520.*.00275,m)

func light(t:float,position_on_path:Vector3)->void:
	for m in materials:
		m.set_shader_parameter("clock_time",t)
		m.set_shader_parameter("finish_amount",float(dressed))
	for obj in contacts:obj.visible=dressed
	var ground=floor_at(position_on_path.x)
	foot.position=Vector3(position_on_path.x+.06,ground+.017,0)
	var size=1./(1.+maxf(0.,position_on_path.y-ground)*.45)
	foot.scale=Vector3(size,1.,size)

func build(tex:Texture2D)->void:
	for key in ["valley","apple","kit","linen"]:
		maps[key]=load("res://assets/courtyard/%s.png"%key)
	scenery()
	for s in STEPS:terrace(s[0],s[1],s[2])
	laundry(tex)
	foot=shadow(Vector3.ZERO,1.82,.84)

func dress_bank(a:float,b:float,y:float)->void:
	var w=b-a
	var x=(a+b)*.5
	var portion=minf(w/7.8,.99)
	var offset=.005+(.99-portion)*absf(sin(a))
	art("kit",Vector3(x,y-1.07,.671),w,1.5,Vector4(offset,.013,portion,.284),0.,Vector3(.83,.88,.92))
	for side in [-1,1]:
		var trim=art("kit",Vector3(x+w*.5*side+.003*side,y-1.07,-.34),2.03,1.5,Vector4(.023,.013,.26,.284),0.,Vector3(.67,.72,.77))
		trim.rotation.y=side*PI*.5
	art("kit",Vector3(x,y-.13,-.65),w,.59,Vector4(offset,.315,portion,.288),.035)
	art("kit",Vector3(x,y-.07,.53),w,.215,Vector4(offset,.315,portion,.288),.019)
	for i in 2:
		art("kit",Vector3(x,y-2.1-i*1.08,.668-i*.001),w,1.41,Vector4(offset,.06,portion,.22),0.,Vector3(.47,.53,.58)/(i+1.))

func scenery()->void:
	var home=preload("res://courtyard/cottage.gd").new()
	home.position=Vector3(-6.35,.78,-2.02)
	home.rotation.y=.12
	add_child(home)
	materials.append(home.material)
	art("valley",Vector3(0,-15.,-42),78.,35.,Vector4(0.,0.,1.,1.),0.,Vector3.ONE,0.)
	art("apple",Vector3(6.17,.5,-2.65),11.86,6.79,Vector4(0,0,1,1),.061)
	art("apple",Vector3(-10.,-.6,-5.2),13.,8.81,Vector4(1,0,-1,1),.074,Vector3(.79,.8,.85))
	for i in range(-3,4):
		var x=i*5.44
		art("apple",Vector3(x,-2.6,-10.-absf(i)),10.,5.35+sin(i*3.7),Vector4(0,0,1,1),.05,Vector3(.87,.96,1.16))
		art("kit",Vector3(x,-.76,-4.25),5.55,1.68,Vector4(.0,.315,1.,.288),.068)
	for i in range(-3,4):
		var x=3.12*i
		art("kit",Vector3(x,floor_at(x)-.14,-1.54),3.42,1.49,Vector4(.231,.615,.478,.374))
	art("kit",Vector3(-2.89,-.07,-.51),1.43,1.51,Vector4(.008,.619,.223,.371))
	art("kit",Vector3(7.03,1.39,-.77),2.45,2.39,Vector4(.719,.613,.28,.383))
	shadow(Vector3(-2.86,0.,-.44),2.02,1.)
	shadow(Vector3(6.85,1.54,-.45),2.74,1.)
	for i in range(-3,4):
		var x=4.63*i
		art("kit",Vector3(x,floor_at(x)-1.46,2.05),5.95,1.04+.27*sin(i),Vector4(0,.315,1.,.288),.045,Vector3(.74,.8,.88))
	for x in [-5.24,-3.86,3.68,5.81,7.82]:
		var base=floor_at(x)
		art("kit",Vector3(x,base-.13,.69),1.26,.54,Vector4(.33,.32,.27,.273),.035)
	art("kit",Vector3(-5.08,.3,-1.86),3.86,2.04,Vector4(.23,.615,.476,.373),.014)
	art("kit",Vector3(5.41,.57,-1.61),3.64,1.67,Vector4(.23,.615,.477,.37),.018)
	art("apple",Vector3(-12.85,.16,-.94),13.4,6.3,Vector4(1.,0.,-1.,1.),.032,Vector3(.64,.7,.76))
	art("apple",Vector3(14.4,1.52,-1.55),13.,6.42,Vector4(0.,0.,1.,1.),.05,Vector3(.62,.66,.74))
	# High branches frame the playable ground without obscuring the player's path.
	art("apple",Vector3(-9.52,2.88,1.56),16.4,6.22,Vector4(1.,0.,-1.,1.),.07,Vector3(.61,.69,.76))
	art("apple",Vector3(12.88,4.81,1.86),14.9,6.85,Vector4(0.,0.,1.,1.),.078,Vector3(.67,.76,.82))
