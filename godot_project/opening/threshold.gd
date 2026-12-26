extends Node2D
## Last bend. Motion and distance tell the story even if the player releases D.
const DOOR=26980.
const END=DOOR-80.
const PERCH=[24755.,24816.]
var corner=preload("yard_corner.gd").new()
var visit=0.
var narration=-1.
var flight=-1.
var wind
var rustle
var seconds=0.

func build(s):
	name="HazelGate"
	s.art("threshold_lane",24900,-220,-3)
	s.tree("birch",25140,.97,-12)
	s.fence(24860,4)
	s.fence(28160,2)
	var shade=Polygon2D.new()
	shade.position=Vector2(DOOR,190)
	shade.z_index=-2
	shade.z_as_relative=false
	shade.polygon=PackedVector2Array([Vector2(-1180,-116),Vector2(1060,-116),Vector2(1060,84),Vector2(-1180,84)])
	shade.material=ShaderMaterial.new()
	shade.material.shader=preload("porch_shade.gdshader")
	add_child(shade)
	add_child(corner)
	corner.build()
	wind=AudioStreamPlayer.new()
	wind.stream=preload("res://assets/silver_stitch/wind.wav")
	wind.bus=&"Ambience" if AudioServer.get_bus_index(&"Ambience")>=0 else &"Master"
	wind.volume_db=-25.
	add_child(wind)
	rustle=AudioStreamPlayer.new()
	rustle.stream=preload("res://assets/audio/candidates/dash/02_cloth_light.wav")
	rustle.bus=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
	rustle.pitch_scale=.68
	rustle.volume_db=-24.
	add_child(rustle)
	z_index=-10

func frame(s,target):
	var x=s.hero.position.x
	var yard=smoothstep(25000.,26460.,x)
	var near=smoothstep(26460.,END,x)
	s.cam.zoom*=1.-.255*yard+.045*near
	return target+Vector2(58.*yard+208.*smoothstep(25700.,END,x),-135.*yard+41.*near)

func advance(s,dt):
	var x=s.hero.position.x
	if s.travel.snap:
		flight=5. if x>PERCH[0] else -1.
		visit=0.
		narration=-1.
		wind.stop()
		rustle.stop()
	visible=s.cam.position.x>22650.
	corner.sync(s,seconds)
	if not visible:return
	seconds+=dt
	if flight<0. and x>=24540.:
		flight=0.
		rustle.play()
	if flight>=0. and flight<5.:flight+=dt
	if x<25500. or flight<5. or s.travel.snap:queue_redraw()
	if x<25700.:
		if visit>0.:wind.stop()
		visit=0.
		narration=-1.
	if x>=26160. and visit==0.:
		visit=.001
		wind.play()
	if visit>0.:visit+=dt
	if visit<=0. or x<26100.:return
	var call=visit-.46
	if call>=0. and call<1.55:
		s.captions.text="小红帽　“外婆？”"
		s.captions.modulate.a=smoothstep(0.,.18,call)*(1.-smoothstep(1.24,1.55,call))
	if call>=1.98 and x>26700. and narration<0.:narration=0.
	if narration>=0.:narration+=dt
	if narration>=0. and narration<3.77:
		s.captions.text="奇怪的是，今天，外婆家的门竟然开着。"
		s.captions.modulate.a=smoothstep(0.,.28,narration)*(1.-smoothstep(3.37,3.77,narration))

func _draw():
	for i in 2:
		var t=maxf(0.,flight-i*.31)
		if t>3.5:continue
		var start=Vector2(PERCH[i],-119.)
		var p=start+Vector2(323.*t+43.*sin(3.*t),-242.*t+35.*sin(t*5.))
		var beat=sin(32.*t+i*.35)
		var ink=Color("34242c")
		draw_set_transform(p,-.22*smoothstep(0.,.24,t),Vector2.ONE*(1.-t*.16))
		if t==0.:
			for j in [-1,1]:draw_line(Vector2(3*j,0),Vector2(3*j-1,-7),ink,1.7)
		draw_colored_polygon(PackedVector2Array([Vector2(-6,-9),Vector2(-26,-15),Vector2(-22,-10),Vector2(-7,-6)]),ink)
		draw_circle(Vector2(0,-11),10.,ink)
		draw_circle(Vector2(3,-9),7.,Color("dc7940"))
		var head=Vector2(6,-19+sin(seconds*6.+i)*1.4)
		draw_circle(head,7.,ink)
		draw_circle(head+Vector2(2,-2),1.3,Color("ffe1a1"))
		draw_colored_polygon(PackedVector2Array([head+Vector2(5,0),head+Vector2(13,2),head+Vector2(5,3)]),Color("d69d60"))
		var tip=Vector2(-15,-9) if t==0. else Vector2(-13,-17+beat*26.)
		draw_colored_polygon(PackedVector2Array([Vector2(2,-14),Vector2(-5,-18),tip,Vector2(-7,-6)]),Color("594042"))
		draw_line(Vector2(-3,-16),tip,Color("c49263"),1.6)
	draw_set_transform(Vector2.ZERO)

