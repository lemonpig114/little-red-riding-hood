extends Node2D

const HEM=preload("res://assets/silver_stitch/thread.png")
const PALM=preload("res://assets/silver_stitch/hand.png")
const FABRIC=preload("res://assets/silver_stitch/cloth.png")
const LINEN=preload("res://assets/silver_stitch/memory.png")
const NEEDLE=preload("res://silver_stitch/needle.gdshader")
const CENTER=Vector2(960,540)
const LOOP=Vector2(1080,748)
const TIP=Vector2(41,490)
var veil=Node2D.new()
var cut=Node2D.new()
var layers:Array[Sprite2D]=[]
var fingers:Sprite2D
var palm_shadow:Sprite2D
var backing:Sprite2D
var linen:Sprite2D
var strands:Array[Line2D]=[]

func stamp(img:Texture2D,parent:Node2D,anchor:Vector2)->Sprite2D:
	var s=Sprite2D.new()
	s.texture=img
	s.offset=Vector2(img.get_size())*.5-anchor
	parent.add_child(s)
	return s

func _ready()->void:
	add_child(cut)
	add_child(veil)
	linen=stamp(LINEN,veil,LINEN.get_size()/2.)
	backing=stamp(FABRIC,cut,FABRIC.get_size()/2.)
	backing.scale=Vector2(1.32,1.32)
	backing.position=CENTER
	var cloth=ShaderMaterial.new()
	cloth.shader=preload("res://silver_stitch/fabric.gdshader")
	backing.material=cloth
	for mode in [1,2,0,3]:
		if mode==0:
			for j in 5:
				var strand=Line2D.new()
				strand.width=2.6 if j==0 else 1.65
				strand.antialiased=true
				strand.default_color=Color("ffe6ba") if j%2==0 else Color("d2c2b5")
				cut.add_child(strand)
				strands.append(strand)
		if mode==3:
			palm_shadow=stamp(PALM,cut,TIP)
			palm_shadow.modulate=Color(.22,.03,.066,.46)
			fingers=stamp(PALM,cut,TIP)
		var s=stamp(HEM,cut,Vector2(443,1656))
		s.material=ShaderMaterial.new()
		s.material.shader=NEEDLE
		s.material.set_shader_parameter("layer",mode)
		layers.append(s)

func show_memory(amount:float,progress:float)->void:
	veil.visible=amount>.001
	veil.modulate.a=amount
	# Track the four-point star on the sheet into the same spot on the lining.
	var push=smoothstep(.39,.94,progress)
	linen.scale=Vector2.ONE*lerpf(1.16+.10*progress,2.84,push)
	var motif=Vector2(1275,260)-LINEN.get_size()*.5
	var end_pos=Vector2(1065,608)-motif*2.84
	linen.position=(CENTER+Vector2(-64,15)*progress).lerp(end_pos,push)

func closeup(t:float,seconds:float,after:float,alpha:float)->void:
	cut.visible=alpha>.001
	if not cut.visible:return
	cut.modulate.a=alpha
	var enter=smoothstep(.0,.74,t)
	var tension=smoothstep(.03,.36,after)
	var tear=smoothstep(.47,.67,after)
	var fly=smoothstep(.34,.81,after)
	var lift=tension*(1.-tear)
	var grip=LOOP+Vector2(30,-85)*tension+Vector2(110,-335)*fly
	var touch=smoothstep(.0,.18,after)
	var breathe=sin(seconds*2.8)
	var settle=1.+.06*(1.-enter)+.02*sin(.68*seconds)
	# Match the diagonal of the raised hand in the wide shot.
	cut.scale=Vector2(-settle,settle)
	cut.position=CENTER-CENTER*cut.scale
	var tug=(grip-LOOP)*(1.-tear)*.48
	backing.material.set_shader_parameter("pull",lift)
	backing.material.set_shader_parameter("grip",Vector2(.555,.667))
	backing.position=CENTER+tug
	for i in layers.size():
		var s=layers[i]
		var phantom=i==0
		s.position=LOOP+tug if phantom else grip
		if i==1:s.position+=Vector2(2,3)+Vector2(12,29)*tension+Vector2(34,80)*fly
		s.rotation=-1.017+(.0 if phantom else -.046*tension+.33*fly)
		s.scale=Vector2.ONE*(.567 if phantom else .567+.01*tension+.12*fly)
		s.material.set_shader_parameter("picked",touch)
		s.modulate.a=1.-fly if i==1 else 1.
	# A few loose stitches hold on, then snap back in order from tip to loop.
	for j in strands.size():
		var u=Vector2(0,-float([62,235,436,812,1250][j]))
		var a=layers[0].transform*u
		var b=layers[2].transform*u
		var snap=smoothstep(.50-.043*j,.59-.043*j,after)
		var strand=strands[j]
		strand.visible=after>.12 and snap<1.
		if strand.visible:
			var points=PackedVector2Array()
			for k in 12:
				var f=k/11.
				var bend=Vector2(-6.-snap*37.,5.+snap*14.)*sin(PI*f)
				points.append(a.lerp(b,f*(1.-snap))+bend)
			strand.points=points
	var start=LOOP+Vector2(214,-178)*(1.-enter)+Vector2(43,12+breathe*3.6)
	fingers.position=start.lerp(grip+Vector2(-23,8),touch)
	fingers.scale=Vector2.ONE*.86
	fingers.rotation=-.04+sin(seconds*1.9)*.012+.095*tension+.17*fly
	palm_shadow.transform=fingers.transform
	palm_shadow.position+=Vector2(12,31+23*tension)
