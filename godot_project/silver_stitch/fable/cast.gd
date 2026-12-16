extends Node2D
# Node units are the original player's unscaled physics pixels. The camera always
# projects the same live rig. Camera motion never overwrites a bone transform.
const Cue=preload("res://silver_stitch/fable/guide.gd")
var player=Sprite2D.new()
var basket=Sprite2D.new()
var twig=Node2D.new()
var girl
var stick_angle:=0.
var basket_left:=false

func build(stage)->void:
	player.texture=stage.get_texture()
	player.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	player.centered=false
	player.position=-Cue.ANCHOR/Cue.RASTER
	player.scale=Vector2.ONE/Cue.RASTER
	add_child(player)
	basket.texture=preload("res://assets/silver_stitch/basket.png")
	basket.modulate=Color("ead6be")
	basket.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(basket)
	add_child(twig)
	for data in [
			[[Vector2(1,18),Vector2(0,-32),Vector2(4,-62),Vector2(1,-83),Vector2(5,-125)],4.35],
			[[Vector2(2,-52),Vector2(-11,-68),Vector2(-16,-85)],2.95],
			[[Vector2(3,-94),Vector2(17,-117)],2.43]]:
		for edge in [true,false]:
			var l=Line2D.new()
			twig.add_child(l)
			l.points=PackedVector2Array(data[0])
			l.position=Vector2.ZERO if edge else Vector2(.4,0)
			l.antialiased=true
			l.width=data[1] if edge else data[1]*.48
			l.width_curve=Curve.new()
			l.width_curve.add_point(Vector2(0,1))
			l.width_curve.add_point(Vector2(1,.39))
			l.default_color=Color("402027") if edge else Color("a5774b")

func project(view,feet:Vector3,body_scale:float)->void:
	position=view.frame(feet)
	scale=Vector2.ONE*view.ppm(feet.z)*Cue.UNIT*body_scale

func road(view,feet:Vector3,t:float,sec:float)->void:
	project(view,feet,1.)
	twig.hide()
	player.modulate=Color("f8eada").lerp(Color("c2c5e0"),smoothstep(-.5,1.68,feet.x))
	basket.show()
	var drop=smoothstep(.21,1.26,t)
	var knuckle=girl.hand_point()
	var rest=(view.frame(Cue.BASKET)-position)/scale.x
	var sway=-.11*sin(sec*10.)*minf(1.,absf(girl.velocity.x)/370.)*(1.-drop)
	basket.rotation=sway
	basket.position=(knuckle+Vector2(0,31).rotated(sway)).lerp(rest,drop)
	basket.scale=Vector2.ONE*.054
	basket.modulate=Color("f6e3c6")
	basket_left=drop>=1.
	view.set_piece.shade.visible=basket_left

func memory(view,feet:Vector3,t:float)->void:
	project(view,feet,Cue.SIZE)
	player.modulate=Color("ffefd7")
	basket.hide()
	twig.show()
	var up=smoothstep(Cue.UP,Cue.UP+1.59,t)
	var swing=smoothstep(Cue.CALL,Cue.CALL+.42,t)
	var hug=Cue.gate(t,Cue.CALL+1.58,Cue.CALL+3.48,Cue.EMBRACE+.62,Cue.FOLD+.23)
	stick_angle=1.17-.624*up+1.24*swing-.48*hug-2.48*smoothstep(Cue.FOLD-.3,Cue.FOLD+1.61,t)
	twig.position=girl.hand_point()
	twig.rotation=stick_angle+.015*sin(4.1*t)
