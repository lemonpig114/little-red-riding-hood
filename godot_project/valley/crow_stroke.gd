extends RefCounted

# Quadratic brush stroke with a tapered, fading tail. Build in local space.
static func sweep(layer:Node2D,a:Vector2,b:Vector2,bend:float,width:float,ink:Color):
	if ink.a<.012 or a.distance_squared_to(b)<16.:return
	var normal=a.direction_to(b).orthogonal()
	var edge=PackedVector2Array()
	var wash=PackedColorArray()
	for i in 22:
		var u=float(i if i<=10 else 21-i)*.1
		var center=a.lerp(b,u)+normal*(bend*4.*u*(1.-u))
		var radius=.085+width*sin(PI*u)*(.93-.33*u)
		edge.append(center+normal*radius*(1. if i<=10 else -1.))
		wash.append(Color(ink,ink.a*(1.-u*.84)))
	layer.draw_polygon(edge,wash)
