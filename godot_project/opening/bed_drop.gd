extends Node2D
# The hand lets go once. The centre of mass follows a parabola under gravity.
var origin := Vector2.ZERO
var flower_origin := Vector2.ZERO
var loose := false
var petals := false
var age := 0.
var dye := Color("ffeac1")
const DROP = 20.04
const FLOOR_HIT = 20.43

func reset():
	loose = false
	petals = false
	age = 0.
	queue_redraw()

func fall(t,light,bloom):
	if t < DROP: return
	if not loose:
		origin = light.position
		loose = true
		petals = is_instance_valid(bloom)
		if petals:
			flower_origin = bloom.position
			for leaf in bloom.get_children():
				if leaf is Polygon2D:
					dye = leaf.color
					break
	age = t-DROP
	var u = clampf(age/(FLOOR_HIT-DROP),0.,1.)
	var rebound = maxf(0.,age-(FLOOR_HIT-DROP))
	var height = 722.-origin.y
	var swing = 1.42*u + .25*sin(PI*u)
	var hop = 12.*maxf(0.,sin(minf(rebound/.23,1.)*PI))
	light.rotation = swing + .48*smoothstep(0.,.14,rebound)
	light.position = origin+Vector2(99.*u+rebound*31.,height*u*u-66.*u*(1.-u)-hop)
	if petals:
		var f = minf(1.,age/.56)
		bloom.position = flower_origin+Vector2(122.*f, (750.-flower_origin.y)*f*f-44.*sin(PI*f))
		bloom.rotation = f*3.4
		bloom.z_index = 48
	queue_redraw()

func _draw():
	if not petals: return
	for i in 9:
		var u = maxf((age-.009*i)*2.3,0.)
		var phi = i*2.39996
		var glide = 1.-exp(-2.2*u)
		var x = (91.+cos(phi)*119.)*glide + 17.*sin(u*4.3+phi)*glide
		var y = (50.+i*3.)*u*u-(83.+sin(phi)*70.)*glide
		var p = flower_origin+Vector2(x,y)
		p.y = minf(p.y,747.+i)
		draw_set_transform(p,phi+u*(1.7+.37*i),Vector2(.32+.68*absf(cos(phi+u*4.4)),1.))
		draw_colored_polygon(PackedVector2Array([Vector2(0,5),Vector2(-4,0),Vector2(-3,-5),Vector2(0,-4),Vector2(3,-5),Vector2(4,0)]),dye.lightened(.18))
		draw_line(Vector2(0,4),Vector2(1,-3),Color(1,.9,.66,.6),.7,true)
	draw_set_transform(Vector2.ZERO)
