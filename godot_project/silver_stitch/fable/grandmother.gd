extends Sprite3D
const ART=preload("res://assets/fable/grandma.png")
const JOINT=preload("res://silver_stitch/fable/doll.gdshader")
const Cue=preload("res://silver_stitch/fable/guide.gd")
const ZERO=Vector2(388,1516)
const PIVOT=Vector2(1120,1580)
const S=Vector2i(2112,1728)
const UNIT=.001675
const HIPS=Vector2(384,894)
const ROOTS=[Vector2(848,821),Vector2(829,172)]
const JOINTS=[Vector2(809,989),Vector2(875,336)]
const GRIPS=[Vector2(879,1302),Vector2(827,626)]
const SHOULDERS=[Vector2(321,392),Vector2(452,392)]
var port=SubViewport.new()
var cuts:Array[MeshInstance2D]=[]
var foreground:MeshInstance2D
var palm=[Vector3.ZERO,Vector3.ZERO]
var bow:=0.
var bend:=0.
var tilt:=0.
var step:=0.
var in_front:=false
var arm_layer=Node2D.new()

func _ready()->void:
	port.size=S
	port.transparent_bg=true
	port.disable_3d=true
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(port)
	port.canvas_transform=Transform2D(0.,PIVOT-ZERO)
	# Keep each arm on its own grid, articulated around the actual sleeve seam.
	cuts.append(piece(Rect2(729,733,231,680)))
	cuts.append(piece(Rect2(734,68,223,658)))
	cuts.append(piece(Rect2(46,0,662,1536)))
	cuts[1].z_index=1
	foreground=MeshInstance2D.new()
	foreground.mesh=cuts[1].mesh
	foreground.texture=ART
	foreground.material=cuts[1].material
	foreground.position=-ZERO
	arm_layer.add_child(foreground)
	texture=port.get_texture()
	offset=(Vector2(S)*.5-PIVOT)*Vector2(1,-1)
	pixel_size=UNIT
	texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaded=false
	render_priority=0

func piece(bounds:Rect2)->MeshInstance2D:
	var geom=ArrayMesh.new()
	var pos=PackedVector2Array()
	var uv=PackedVector2Array()
	var indices=PackedInt32Array()
	const W=23
	const H=55
	for j in H+1:
		for i in W+1:
			var pt=bounds.position+bounds.size*Vector2(i/float(W),j/float(H))
			pos.append(pt)
			uv.append(pt/ART.get_size())
			if i<W and j<H:
				var a=j*(W+1)+i
				indices.append_array([a,a+W+1,a+1,a+1,a+W+1,a+W+2])
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=pos
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=indices
	geom.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var part=MeshInstance2D.new()
	part.mesh=geom
	part.texture=ART
	part.material=ShaderMaterial.new()
	part.material.shader=JOINT
	port.add_child(part)
	return part

func shoulder(which:int)->Vector2:
	return HIPS+(SHOULDERS[which]-HIPS).rotated(bow)+Vector2(-50,349)*bend

func map_out(p:Vector2)->Vector3:
	return position+Vector3(p.x-ZERO.x,ZERO.y-p.y,0)*UNIT

func local_from(x:float,y:float)->Vector2:
	return Vector2(x-position.x,position.y-y)/UNIT+ZERO

func place_arm(which:int,target:Vector2,spread:float)->void:
	var top=shoulder(which)
	var ab=JOINTS[which]-ROOTS[which]
	var bc=GRIPS[which]-JOINTS[which]
	var vec=target-top
	var k=clampf(vec.length()/(ab.length()+bc.length()),.93,1.16)
	var m=ab.length()*k
	var n=bc.length()*k
	var d=clampf(vec.length(),absf(n-m)+.5,m+n-1.)
	var elbow_angle=acos(clampf((m*m+d*d-n*n)/(2.*m*d),-1.,1.))*spread
	var el=top+Vector2.from_angle(vec.angle()+elbow_angle)*m
	var endpoint=top+vec.normalized()*d
	palm[which]=map_out(endpoint)
	var mat=cuts[which].material
	mat.set_shader_parameter("sleeve",true)
	mat.set_shader_parameter("root",ROOTS[which])
	mat.set_shader_parameter("hinge",JOINTS[which])
	mat.set_shader_parameter("here",top)
	mat.set_shader_parameter("joint",el)
	mat.set_shader_parameter("upper_turn",ab.angle_to(el-top))
	mat.set_shader_parameter("lower_turn",bc.angle_to(endpoint-el))
	mat.set_shader_parameter("stretch",Vector2(k,k))

func stage(t:float,sec:float,child:Vector3)->void:
	var peek=Cue.gate(t,Cue.PEEK-.03,Cue.PEEK+1.17,Cue.PEEK+1.96,Cue.PEEK+3.)
	var open=smoothstep(Cue.CALL+.17,Cue.CALL+1.46,t)
	var approach=smoothstep(Cue.CALL+1.28,Cue.CALL+3.16,t)
	var hug=Cue.gate(t,Cue.CALL+1.57,Cue.CALL+3.23,Cue.EMBRACE+.45,Cue.FOLD+.08)
	var hold=smoothed_hold(t)
	var place=smoothstep(Cue.FOLD+3.18,Cue.FOLD+4.92,t)
	var turn=smoothstep(Cue.FOLD+4.86,Cue.FOLD+6.74,t)
	var lower=Cue.gate(t,Cue.CALL+2.25,Cue.CALL+3.34,Cue.EMBRACE+.57,Cue.FOLD-.02)
	bend=.04+.07*peek+.73*lower+.54*hold+.17*place+.07*turn
	bow=-.042-.13*peek-.126*hug-.13*hold-.088*turn+.009*sin(sec*2.7)
	tilt=.029*sin(sec*2.3)-.08*open-.14*hug-.11*turn
	position=Vector3(2.43-.39*peek-.58*open-.96*approach+.48*hold-.21*turn,
			.02+.059*sin(PI*approach)*absf(sin(approach*PI*2.)),-1.54+1.36*approach)
	var m=cuts[2].material
	m.set_shader_parameter("bow",bow)
	m.set_shader_parameter("crouch",bend)
	m.set_shader_parameter("nod",tilt)
	for i in 2:
		var s=-1. if i==0 else 1.
		var a=shoulder(i)
		var initial=a+Vector2(s*(258.+28.*sin(sec*2.4+i)),-321.+43.*sin(sec*2.48+i))
		var tug=local_from(1.71+s*.33,1.73+s*.06)
		var target=initial.lerp(tug,peek)
		target=target.lerp(local_from(1.78+s*.63,2.09),smoothstep(Cue.UP+1.89,Cue.CALL+.02,t))
		target=target.lerp(local_from(1.83+s*.94,1.56),open)
		target=target.lerp(local_from(child.x-.12+s*.085,1.21-i*.20),hug)
		var corner=Vector2(.51 if i==1 else .92,.98 if i==1 else 1.06)
		corner.x+=.17*smoothstep(Cue.FOLD+1.85,Cue.FOLD+3.19,t) if i==1 else 0.
		corner=corner.lerp(Vector2(.72+.134*s,.37),place)
		corner=corner.lerp(Vector2(.69 if i==0 else child.x+.32,.83 if i==0 else .888),turn)
		target=target.lerp(local_from(corner.x,corner.y),hold)
		place_arm(i,target,(-1. if i==1 else 1.)*lerpf(-1.,1.,smoothstep(Cue.UP+1.,Cue.CALL+.22,t)))
	in_front=approach>.31 and t<Cue.FOLD+4.85
	cuts[1].visible=not in_front
	arm_layer.visible=in_front

func smoothed_hold(t:float)->float:
	return smoothstep(Cue.EMBRACE+.39,Cue.FOLD-.25,t)

func foreground_pose(view)->void:
	arm_layer.position=view.frame(position)
	arm_layer.scale=Vector2.ONE*UNIT*view.ppm(position.z)
