extends Sprite2D

# All dimensions here are in the original basket painting's texels.
const HALF=Vector2(627,627)
const PAINT=preload("picnic.gdshader")
var cake=Sprite2D.new()
var bottle=Sprite2D.new()
var previous_x=0.
var previous_y=0.
var supported=true
var jump_age=1.
var bounce_age=1.
var impact=0.
var lean=0.
var lean_speed=0.
var stride_weight=0.
var cake_lift=0.
var bottle_lift=0.

func _ready():
	texture=preload("res://assets/silver_stitch/basket.png")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material=ShaderMaterial.new()
	material.shader=PAINT
	for prop in [bottle,cake]:
		prop.material=ShaderMaterial.new()
		prop.material.shader=PAINT
		prop.material.set_shader_parameter("food",true)
		add_child(prop)
	bottle.texture=preload("art/picnic_bottle.png")
	cake.texture=preload("art/picnic_cake.png")
	cake.scale=Vector2.ONE*.93
	# Trace the near wicker, embroidery, left handle and daisies. The props
	# pass in front of the back lining and behind this lip during their arcs.
	var front=Polygon2D.new()
	var edge=PackedVector2Array([
		Vector2(138,500),Vector2(234,500),Vector2(237,351),Vector2(275,255),
		Vector2(390,147),Vector2(343,300),Vector2(315,416),Vector2(320,535),
		Vector2(361,583),Vector2(347,554),Vector2(365,539),Vector2(391,570),
		Vector2(423,555),Vector2(391,541),Vector2(408,529),Vector2(427,544),
		Vector2(424,521),Vector2(440,517),Vector2(453,547),Vector2(477,527),
		Vector2(490,546),Vector2(471,556),Vector2(505,560),Vector2(498,582),
		Vector2(470,578),Vector2(488,602),Vector2(508,606),Vector2(547,581),
		Vector2(621,562),Vector2(686,557),Vector2(785,562),Vector2(842,546),
		Vector2(918,498),Vector2(1010,520),Vector2(1110,552),Vector2(1050,929),Vector2(224,929)])
	front.texture=texture
	front.uv=edge
	front.polygon=edge
	front.position=-HALF
	front.material=material
	add_child(front)

func arc(age,duration):
	var u=clampf(age/duration,0.,1.)
	return 4.*u*(1.-u)

func move_contents(h,dt,phase):
	var vx=h.velocity.x/h.move_speed
	var floor_now=h.is_on_floor()
	if supported and not floor_now and h.velocity.y<-.6*absf(h.jump_velocity):
		jump_age=-.048
	if floor_now and not supported:
		impact=smoothstep(220.,950.,previous_y)
		bounce_age=0.
		jump_age=1.
	supported=floor_now
	jump_age+=dt
	bounce_age+=dt
	previous_y=h.velocity.y
	lean_speed-=clampf(vx-previous_x,-1.,1.)*2.05
	previous_x=vx
	lean_speed+=dt*(-154.*lean-11.*lean_speed)
	lean=clampf(lean+dt*lean_speed,-.18,.18)
	stride_weight=lerpf(stride_weight,absf(vx) if supported else 0.,1.-exp(-dt*12.))
	var beat=sin(phase*2.-.7)
	var bob=maxf(0.,beat)*stride_weight
	var fly=arc(jump_age,.46)
	var hop=arc(jump_age-.037,.30)
	cake_lift=138.*fly+40.*impact*arc(bounce_age,.21)+24.*bob
	bottle_lift=61.*hop+17.*impact*arc(bounce_age-.024,.16)+9.*bob
	var rock=lean+.066*sin(phase-.75)*stride_weight
	bottle.rotation=.31+rock+.107*hop-.07*impact*arc(bounce_age,.24)
	bottle.position=Vector2(791.+rock*141.+hop*21.,456.-bottle_lift)-HALF
	cake.rotation=-.065-.14*fly+.52*rock+.05*bob
	cake.position=Vector2(493.+lean*92.-15.*fly,441.-cake_lift)-HALF

