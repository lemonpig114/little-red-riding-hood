extends "res://silver_stitch/garden.gd"
const STEPS=[[-9.,-6.55,.38],[-6.55,-5.93,.19],[2.32,3.09,.18],[3.09,6.5,.36]]
var crown:MeshInstance3D
var roots:MeshInstance3D
var sky_light:ShaderMaterial
var thicket:MeshInstance3D

func tree(p:Vector3,dir:float,s:float,dark:bool)->void:
	if dark:return
	super.tree(p,dir,s,dark)

func _ready()->void:
	super()
	sky_light=get_child(0).material_override
	for step in STEPS:
		var a=step[0]
		var b=step[1]
		var h=step[2]
		box(Vector3((a+b)*.5,0,0),b-a,h,1.56,Color("463340"))
		box(Vector3((a+b)*.5,h-.042,0),b-a,.042,1.6,Color("978061"))
		for i in int(80*(b-a)):
			var p=Vector3(r(a,b),h,.76)
			tri(p,p+Vector3(.025,0,0),p+Vector3(r(-.06,.07),r(.02,.13),0),Color("59463c"),.012)
	bake("Terraces")
	for i in 110:
		var pos=Vector3(r(.21,5.2),r(.1,5.4),r(-1.8,-.42))
		leaves(pos,r(.57,1.18),Color("442633").lerp(Color("754345"),r(0,.64)),84)
	thicket=bake("Beyond the thorns")
	for upper in [false,true]:
		var sign_y=-1. if upper else 1.
		for j in 16:
			var base=r(-.21,1.15)
			var height=r(2.33,3.7) if upper else r(1.16,2.22)
			var prev=Vector3(base,0,r(.18,.54))
			var colour=Color("372331").lerp(Color("704142"),r(0,.72))
			for i in range(1,23):
				var f=i/22.
				var q=Vector3(base+.32*sin(f*7+j)+.14*sin(f*13+j),sign_y*f*height,prev.z)
				var width=(1.-f)*.078+.014
				rod(prev,q,width+.007,width,colour)
				var side=1 if i%2 else -1
				var tip=q+Vector3(side*(.12+width),.11*sign_y,.045)
				tri(prev,q,tip,colour*1.28)
				if i%5==0:leaves(q,.26,Color("603441"),10)
				prev=q
		if upper:crown=bake("Bramble canopy")
		else:roots=bake("Thorn roots")

func light_gate(open:float,passage:float)->void:
	sky_light.set_shader_parameter("dusk",open)
	material.set_shader_parameter("dusk",open)
	thicket.position.x=open*10.
	roots.position.y=-2.45*open-1.49*passage
	roots.rotation.z=-.68*open
	crown.position.y=4.27+2.05*open+.91*passage
	crown.rotation.z=.52*open
	briar.rotation.z=2.28*open
	briar.position.y=-.62*open-1.29*passage

