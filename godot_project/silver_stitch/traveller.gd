extends Node3D
# Cross sections in profile, with separate pivots for the ruff, brush and legs.
var ink
var head=Node3D.new()
var brush=Node3D.new()
var limbs=[]
const COAT=Color("80786d")
const BIB=Color("e3d2ad")
const DARK=Color("403842")

func loft(parent:Node3D,rows:Array,c:Color,label:String)->void:
	var ring=[]
	for row in rows:
		var next=[]
		for i in 12:
			var a=TAU*i/12.
			next.append(Vector3(row[0],row[1]+cos(a)*row[2],sin(a)*row[3]+(row[4] if row.size()>4 else 0.)))
		if ring:
			for i in 12:
				var j=(i+1)%12
				var light=cos(TAU*(i+.5)/12.)
				var col=c*(.87+.19*light)
				if c==COAT:col=c.lerp(BIB,smoothstep(.35,.95,-light)).lerp(DARK,smoothstep(.26,1.,light)*.74)
				ink.quad(ring[i],ring[j],next[j],next[i],col)
		ring=next
	ink.bake(label).reparent(parent,false)

func build(g)->void:
	ink=g
	add_child(head)
	add_child(brush)
	loft(self,[[-.79,.91,.01,.01],[-.65,.92,.245,.18],[-.48,.94,.28,.215],[-.13,.98,.19,.165],[.22,.93,.27,.21],[.48,.96,.34,.235],[.64,1.04,.22,.16],[.7,1.12,.01,.01]],COAT,"Saddle")
	loft(self,[[.12,1.18,.01,.01],[.39,1.14,.25,.24],[.58,1.22,.32,.25],[.78,1.31,.21,.2],[.87,1.32,.1,.15]],COAT,"Ruff")
	for i in 6:
		var y=.87+i*.095
		ink.rod(Vector3(.57,y,.12),Vector3(.21-.06*(i%2),y-.17,.21),.13,.002,COAT*(1.18-.10*i))
	ink.rod(Vector3(.67,1.14,.09),Vector3(.56,.65,.13),.15,.004,BIB)
	ink.bake("Winter coat").reparent(self,false)
	head.position=Vector3(.68,1.34,0)
	loft(head,[[-.18,.03,.04,.06],[-.06,.04,.21,.185],[.14,.04,.22,.194],[.25,.035,.144,.13],[.34,-.018,.094,.094],[.54,-.012,.06,.058],[.55,0,.01,.01]],COAT,"Mask")
	loft(head,[[.16,-.097,.062,.136],[.33,-.098,.041,.08],[.51,-.069,.016,.048]],BIB,"Chin")
	ink.rod(Vector3(.49,0,0),Vector3(.574,.014,0),.074,.044,DARK)
	for side in [-1,1]:
		var z=side*.115
		ink.rod(Vector3(.015,.16,z),Vector3(-.057,.43,z*1.5),.108,.003,DARK)
		ink.rod(Vector3(.061,.19,z*1.54),Vector3(-.044,.389,z*1.57),.046,.001,Color("aa7567"))
		ink.rod(Vector3(.083,.003,z*1.45),Vector3(-.186,-.16,z*1.81),.074,.002,BIB)
		ink.rod(Vector3(.115,.111,z*1.55),Vector3(.254,.067,z*1.34),.037,.008,DARK)
		ink.rod(Vector3(.173,.082,z*1.59),Vector3(.196,.079,z*1.63),.022,.015,Color("ffce74"))
	ink.bake("Amber eyes").reparent(head,false)
	brush.position=Vector3(-.61,1.,0)
	loft(brush,[[-1.28,-.35,.003,.002],[-1.08,-.51,.15,.13],[-.79,-.55,.234,.19],[-.51,-.43,.22,.18],[-.22,-.17,.151,.13],[0,0,.095,.09]],COAT,"Brush")
	for i in 4:
		var back=i%2==0
		var leg=Node3D.new()
		add_child(leg)
		leg.position=Vector3(-.55 if back else .43,.94,.126 if i<2 else -.126)
		var knee=Vector3(.185 if back else -.058,-.36,0)
		var ankle=Vector3(-.113 if back else .01,-.636,0)
		var paw=Vector3(-.105 if back else .025,-.871,0)
		var coat=COAT if i<2 else DARK
		ink.rod(Vector3.ZERO,knee,.18 if back else .119,.085,coat,9)
		ink.rod(knee,ankle,.089,.046,coat,8)
		ink.rod(ankle,paw,.049,.04,BIB if i<2 else COAT)
		ink.rod(paw+Vector3(-.04,-.008,0),paw+Vector3(.136,-.034,0),.063,.035,coat)
		ink.bake("Paw").reparent(leg,false)
		limbs.append(leg)
	var passage=ink.material.duplicate()
	passage.set_shader_parameter("through_hedge",true)
	for part in find_children("*","MeshInstance3D",true,false):
		part.material_override=passage

func play(t:float,clock:float)->void:
	var step=smoothstep(4.25,4.9,t)
	var distance=clampf(t-4.55,0.,5.)*1.36
	var cycle=distance*5.4
	position=Vector3(-3.29+distance,.018*step*sin(2.*cycle),-.19)
	scale=Vector3.ONE*.89
	head.rotation.y=2.92*smoothstep(.42,1.86,t)*(1.-smoothstep(3.32,4.69,t))
	head.rotation.z=.048*sin(clock*2.)-.22*smoothstep(6.05,6.93,t)
	brush.rotation.z=.12*sin(clock*1.9)-.14*step
	for i in 4:
		var a=cycle+[0.,2.24,PI,PI+2.24][i]
		limbs[i].rotation.z=step*.326*sin(a)+.055*(1 if i<2 else -1)
		limbs[i].position.y=.94+.084*step*maxf(0.,cos(a))
