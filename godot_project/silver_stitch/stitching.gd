extends "res://silver_stitch/insert.gd"
var needle=Node2D.new()
var floss=Line2D.new()
var old_hand:Sprite2D
var trail=Line2D.new()

func _ready()->void:
	super()
	veil.hide()
	old_hand=stamp(PALM,cut,TIP)
	old_hand.modulate=Color("e3bc95")
	cut.add_child(needle)
	var pin=Polygon2D.new()
	pin.polygon=PackedVector2Array([Vector2(0,0),Vector2(-4,-171),Vector2(0,-181),Vector2(4,-171)])
	pin.color=Color("fff6cd")
	needle.add_child(pin)
	for line in [floss,trail]:
		line.width=3.6
		line.default_color=Color("fff1c6")
		line.antialiased=true
		cut.add_child(line)

func sew(t:float,clock:float)->void:
	# Identical loop coordinates across the cut from childhood to the worn lining.
	var today=smoothstep(32.,34.,t)
	var pull=smoothstep(36.1,40.,t)
	var age=1.-today if t>10. else 0.
	var alpha=smoothstep(2.48,3.21,t)*(1.-smoothstep(6.,7.,t))+smoothstep(24.2,25.45,t)*(1.-smoothstep(39.,40.2,t))
	closeup((t-2.96)*.49,clock,pull*.81,alpha)
	if not cut.visible:return
	backing.modulate=Color.WHITE.lerp(Color(1.19,.88,.69),age)
	var progress=smoothstep(25.,29.7,t)
	var sewing=age*(1.-smoothstep(30.,31.8,t))
	var press=smoothstep(3.6,4.32,t)*(1.-smoothstep(4.52,5.33,t))
	for i in layers.size():
		var s=layers[i]
		s.material.set_shader_parameter("sewn",progress if t>10. else 1.)
		s.scale.y*=1.-.033*press
	fingers.position+=Vector2(-49,0)*press
	fingers.modulate.a=1.-sewing
	palm_shadow.modulate.a=.46*(1.-sewing)
	var point=layers[2].transform*Vector2(0.,-1560.*(1.-progress))
	var beat=.5-.5*cos(10.*(t-25.))
	needle.position=point+Vector2(-52,-82)*beat+Vector2(-230,-280)*(1.-sewing)
	needle.rotation=-.52+.11*beat
	old_hand.position=needle.position+Vector2(-48,-92)
	old_hand.rotation=-.76
	old_hand.scale=Vector2.ONE*1.18
	for n in [old_hand,needle,floss]:n.modulate.a=sewing
	floss.points=PackedVector2Array([point,point+Vector2(-77,12)*beat,needle.transform*Vector2(0,-170)])
	trail.visible=pull>.03 and pull<.99
	if trail.visible:
		var a=LOOP
		var b=layers[2].position
		trail.clear_points()
		for j in 40:
			var u=j/39.
			trail.add_point(a.lerp(b,u)+Vector2(115,204)*sin(PI*u)*sin(PI*pull))
