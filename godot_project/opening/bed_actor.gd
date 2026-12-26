extends Node2D
const BED=Vector2(973,268)
const ORIGIN=Vector2(983,244)
var model=preload("nightcap.gd").new()
var heat=1.
var clock=0.
var bonnet_pass
var screen
var quilt
var main_pass
var paw_pass

func camera_pass(layer):
	var view=SubViewport.new()
	view.size=Vector2i(1080,720)
	view.transparent_bg=true
	view.gui_disable_input=true
	view.positional_shadow_atlas_size=0
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.world_3d=World3D.new() if layer==1 else main_pass.world_3d
	add_child(view)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=360.
	cam.position=Vector3(270,-180,600)
	cam.far=1100.
	cam.cull_mask=layer
	view.add_child(cam)
	return view

func picture(tex,point,ink=null):
	var piece=Sprite2D.new()
	piece.texture=tex
	piece.centered=false
	piece.position=point
	piece.scale=Vector2.ONE*.5
	if ink:
		piece.material=ShaderMaterial.new()
		piece.material.shader=ink
	add_child(piece)
	return piece

func build():
	main_pass=camera_pass(1)
	main_pass.add_child(model)
	model.build()
	paw_pass=camera_pass(2)
	bonnet_pass=camera_pass(4)
	screen=picture(main_pass.get_texture(),ORIGIN,preload("bed_curtain.gdshader"))
	screen.material.set_shader_parameter("sleeper",bonnet_pass.get_texture())
	screen.material.set_shader_parameter("paw",paw_pass.get_texture())
	quilt=picture(preload("bed/cover.png"),BED,preload("bed_paint.gdshader"))
	quilt.modulate=Color("dcc1bc")

func rest():
	bonnet_pass.render_target_update_mode=SubViewport.UPDATE_DISABLED
	main_pass.render_target_update_mode=SubViewport.UPDATE_DISABLED
	paw_pass.render_target_update_mode=SubViewport.UPDATE_DISABLED

func move(seconds,t,wick):
	clock=seconds
	var stir=smoothstep(1.13,1.60,t)*(1.-.31*smoothstep(3.72,4.95,t))*(1.-smoothstep(16.,18.,t))
	var eye=smoothstep(5.66,6.82,t)*(1.-smoothstep(9.03,10.1,t))
	var grip=smoothstep(10.34,11.45,t)*(1.-smoothstep(14.96,15.86,t))
	var turn=smoothstep(15.72,18.94,t)
	var coil=smoothstep(19.03,19.85,t)*(1.-smoothstep(19.85,20.05,t))
	var emerge=smoothstep(19.84,20.13,t)
	var rush=smoothstep(20.12,20.49,t)
	var leap=.54*emerge+.46*rush
	var breath=sin(clock*2.14)
	heat=(1.+.05*sin(clock*16.)+.033*sin(clock*21.))*smoothstep(.23,.45,t)*(1.-smoothstep(20.43,20.56,t))
	var mat=screen.material
	mat.set_shader_parameter("clock",seconds)
	mat.set_shader_parameter("eye",eye)
	mat.set_shader_parameter("light",heat)
	mat.set_shader_parameter("turn",turn)
	mat.set_shader_parameter("grip",grip)
	mat.set_shader_parameter("stir",stir)
	mat.set_shader_parameter("drift",(wick-Vector2(1022.,465.))*.072)
	mat.set_shader_parameter("tug",.64*sin(grip*PI)+leap)
	mat.set_shader_parameter("surge",leap)
	if t<0.:
		rest()
		return
	main_pass.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	bonnet_pass.render_target_update_mode=SubViewport.UPDATE_ALWAYS if turn<1. else SubViewport.UPDATE_DISABLED
	paw_pass.render_target_update_mode=SubViewport.UPDATE_ALWAYS if grip>0. else SubViewport.UPDATE_DISABLED
	model.sleeper.rotation.z=.21-.20*eye+.015*breath
	model.sleeper.position.y=-172.+breath*2.+8.*eye
	model.ear.rotation.z=.78*(1.-stir)*(1.-turn)-.21*sin(PI*stir)
	model.skull.rotation.z=.05+.10*turn+.012*breath+.14*coil-.24*emerge-.15*rush
	model.skull.rotation.y=-1.32*(1.-turn)
	model.skull.position=Vector3(286.+32.*coil-8.*emerge,-164.+14.*turn+breath*2.-14.*coil,0.)
	model.jaw.rotation.z=.10*turn+.35*smoothstep(18.66,19.1,t)-.17*coil+.31*emerge-.28*rush
	model.reach(grip,smoothstep(12.35,14.43,t),t)

func _draw():
	for i in 24:
		draw_set_transform(Vector2(1243,714),0.,Vector2(1.,.097))
		draw_circle(Vector2.ZERO,281.+i*2.,Color(.034,.018,.055,.047))
	draw_set_transform(Vector2.ZERO)
