extends Node2D
# All pivots are in the original texture's pixel space.
const CONTACTS=preload("watch_teeth.gd").CONTACTS
const PIVOT=Vector2(624.,746.)
const LEAD=.94
const END=5.36
const DURATION=LEAD+END+.10
const DAWN=Color("ffe1b0")
const REVEAL=1.5
const CUES={"latch":-8,"clock":-10,"turn_back":-3,"passage":-4}
var beats=0
var pulse=0.
var time=-1.
var rush=0.
var depth=ColorRect.new()
var face=Node2D.new()
var glass=[]
var hands=[]
var rewind_hour:=19.5
var trail=[]
var dust=[]
var tick=0
var strength=0.

func add_tracks(host,players):
	for key in CUES:
		var p=AudioStreamPlayer.new()
		var file=key if key=="turn_back" else "real_"+key
		p.stream=load("res://opening/bed_audio/"+file+".wav")
		var bus_name=&"Music" if key=="turn_back" else &"SFX"
		p.bus=bus_name if AudioServer.get_bus_index(bus_name)>=0 else &"Master"
		p.volume_db=CUES[key]
		host.add_child(p)
		players[key]=p

func advance(seconds,dt,play_cue:Callable):
	if seconds<LEAD and seconds+dt>=LEAD:
		for key in CUES:play_cue.call(key)
	return seconds+dt

static func dawn_color(remaining):
	return Color(DAWN,smoothstep(0.,REVEAL,remaining))

func pointer(needle,width,length,tail,color):
	var body=Polygon2D.new()
	body.color=Color(color)
	body.antialiased=true
	body.polygon=PackedVector2Array([Vector2(-width*.46,tail),Vector2(-width*.63,3),
		Vector2(-width*.27,-length*.57),Vector2(-width,-length*.72),Vector2(0,-length),
		Vector2(width,-length*.72),Vector2(width*.27,-length*.57),Vector2(width*.63,3),Vector2(width*.46,tail)])
	needle.add_child(body)

func _ready():
	var rng=RandomNumberGenerator.new()
	rng.seed=718
	for i in 179:dust.append(Vector3(rng.randf_range(0.,TAU),rng.randf(),rng.randf_range(.4,1.4)))
	depth.position=Vector2(-800,-450)
	depth.size=Vector2(1600,900)
	depth.mouse_filter=Control.MOUSE_FILTER_IGNORE
	depth.material=ShaderMaterial.new()
	depth.material.shader=preload("watch_depth.gdshader")
	add_child(depth)
	depth.hide()
	add_child(face)
	for j in 3:
		var plate=Sprite2D.new()
		plate.texture=preload("bed/briar_watch.png")
		plate.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		plate.centered=false
		plate.offset=-PIVOT
		plate.material=ShaderMaterial.new()
		plate.material.shader=preload("watch_glass.gdshader")
		plate.material.set_shader_parameter("ghost",1. if j<2 else 0.)
		face.add_child(plate)
		glass.append(plate)
	for i in 3:
		var pin=Node2D.new()
		face.add_child(pin)
		if i<2:
			pointer(pin,19.-6*i,188.+65.*i,47.,"171113")
			pointer(pin,7.-2*i,152.+60.*i,24.,"76502c")
		else:
			pointer(pin,7.,310.,83.,"561920")
			pointer(pin,3.5,306.,72.,"e4e8ea")
		hands.append(pin)
	for i in 5:
		var blur=Node2D.new()
		face.add_child(blur)
		pointer(blur,5.,308.,83.,"4a0c0e")
		trail.append(blur)
	var pivot=Node2D.new()
	face.add_child(pivot)
	pivot.draw.connect(func():
		pivot.draw_circle(Vector2.ZERO,20.,Color("271313"))
		pivot.draw_circle(Vector2.ZERO,13.,Color("96602b"))
		pivot.draw_circle(Vector2(-3,-3),6.,Color("e2b779")))
	face.hide()

func update_beat(count,age,seconds):
	var size=get_viewport_rect().size
	position=size*.5
	scale=Vector2.ONE*minf(size.x/1600.,size.y/900.)
	if seconds<0. or seconds<time+LEAD-.001:tick=0
	beats=count
	pulse=age
	# Let the still watch surface after the knock, before the movement engages.
	time=seconds-LEAD
	depth.visible=seconds>=.38
	if depth.visible:
		depth.scale=Vector2.ONE*maxf(size.x/1600.,size.y/900.)/scale.x
		depth.position=-depth.size*depth.scale*.5
		depth.material.set_shader_parameter("age",maxf(time,0.))
	if not depth.visible:
		tick=0
		face.hide()
		queue_redraw()
		return
	face.show()
	var turn=smoothstep(.32,4.58,time)
	rush=smoothstep(.99,4.52,time)*(1.-smoothstep(4.56,4.80,time))
	strength=smoothstep(.38,LEAD+.47,seconds)*(1.-smoothstep(4.54,4.99,time))
	var jump=sin(time*47.)*rush
	face.position=Vector2(jump*3.,41.-19.*turn+2.*sin(time*29.)*rush)
	face.scale=Vector2.ONE*(.354+.091*turn+1.24*pow(smoothstep(4.51,5.12,time),2.))
	face.rotation=-.066*cos(2.51*time)*exp(-maxf(0.,time)*.4)+.008*jump
	face.modulate.a=strength
	for i in 3:
		var g=glass[i]
		g.material.set_shader_parameter("age",time)
		g.material.set_shader_parameter("rush",rush)
		if i<2:
			g.scale=Vector2.ONE*(1.+rush*(.19+.21*i))
			g.rotation=rush*(.14 if i==0 else -.16)
			g.modulate.a=.105*rush*strength
	while tick<CONTACTS.size() and time>=CONTACTS[tick]:tick+=1
	var snap=0. if tick==0 else exp(-65.*(time-CONTACTS[tick-1]))
	var teeth=tick-snap
	var sweep=smoothstep(.0,1.,teeth/CONTACTS.size())
	# The bedroom starts at 19:30. Valley deaths start at midnight.
	var hour=lerpf(rewind_hour,8.,sweep)
	hands[0].rotation=TAU*hour/12.
	hands[1].rotation=TAU*(hour-floorf(rewind_hour))
	# Reach XII, hold through the latch, then let the recorded escapement take over.
	hands[2].rotation=TAU*(-.085*(1.-smoothstep(-.40,-.015,time))-teeth/60.-sweep*3.)
	for i in trail.size():
		trail[i].rotation=hands[2].rotation+(.07+.052*rush)*(1+i)
		trail[i].modulate.a=rush*.28/(i+1.)
	queue_redraw()

func _draw():
	if beats==0:return
	if pulse<1.06:
		var u=pulse/1.06
		draw_arc(Vector2.ZERO,14.+u*125.,0.,TAU,96,Color(.86,.64,.45,.51*(1.-u)),2.,true)
	if time<=0.:return
	var flight=smoothstep(4.48,5.11,time)
	for v in dust:
		var a=v.x-time*.03-rush*v.z*.84
		var r=155.+fposmod(v.y*740.+time*25.+rush*245.+flight*830.,740.)
		var col=Color(.99,.76,.42,.68*strength*v.z*(1.-smoothstep(390.,820.,r)))
		draw_line(Vector2.from_angle(a)*r,Vector2.from_angle(a+.016*rush)*(r+1.8+(39.*rush+113.*flight)*v.z),col,v.z,true)
