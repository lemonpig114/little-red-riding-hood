extends "res://scripts/blood_fx_manager.gd"

# The original painter works in training-room coordinates. Keep its particle
# simulation local, with a separate instance per seamless bridge world.
const SIZE=.54
var deck_min:float
var deck_max:float
var valley
const Ink=preload("ink_bloom.gd")
var blooms:Array[Ink]=[]
var cuts:Array[Dictionary]=[]
var landings:Array[Dictionary]=[]
var slope:=false
var thump:=AudioStreamPlayer.new()
var detail=Node2D.new()
var mist_clock:=0.

func _ready()->void:
	super._ready()
	remove_from_group("blood_fx_manager")
	z_index=-1
	_burst_mat.set_shader_parameter("clip_below",to_global(Vector2(0,FLOOR_SURFACE_Y)).y)
	process_mode=Node.PROCESS_MODE_PAUSABLE
	_mist_mat.set_shader_parameter("erosion_strength",.22)
	_mist_mat.set_shader_parameter("flow_time",0.)
	_mist_mat.set_shader_parameter("floor_y",to_global(Vector2(0,FLOOR_SURFACE_Y)).y)
	_mist_layer.z_index=-1
	detail.z_index=49
	add_child(detail)
	thump.bus=&"SFX"
	thump.stream=preload("sfx/death_knee1_grass.wav") if slope else preload("sfx/death_knee1_wood.wav")
	add_child(thump)
	detail.draw.connect(_draw_details)

func place_on_bridge(game,encounter=1,contact_x=0.):
	valley=game
	name="BridgeBlood"
	scale=Vector2.ONE*SIZE
	# Keep sub-pixel droplet vertices close to zero for triangulation.
	position=Vector2(game.Portal.EDGE+1320.,game.Portal.DECK_Y-FLOOR_SURFACE_Y*SIZE)
	deck_min=(game.Portal.EDGE-position.x)/SIZE
	deck_max=(game.Portal.BRIDGE_END-position.x)/SIZE
	if encounter==2:
		name="SlopeBlood"
		slope=true
		position=game.point(contact_x)-Vector2(0,FLOOR_SURFACE_Y*SIZE)
		deck_min=(game.Portal.BRIDGE_END-position.x)/SIZE
		deck_max=(game.Portal.PASS_WIDTH-position.x)/SIZE
	elif encounter==3:
		name="RootBlood"
		var span=game.portal.roots.deck
		position=Vector2((span.x+span.y)*.5,span.z-FLOOR_SURFACE_Y*SIZE)
		deck_min=(span.x-position.x)/SIZE
		deck_max=(span.y-position.x)/SIZE
	game.world.add_child(self)

# All flight paths are in the original blood painter's units. No reference
# to the attacker or victim survives contact, even if P replaces the rabbit.
func strike(pos:Vector2,facing:int,angle:float,heavy:bool,power:float,fatal:bool):
	var axis=Vector2.from_angle(deg_to_rad(angle))
	axis.x*=facing
	if cuts.size()>=8:cuts.pop_front()
	cuts.append({"pos":pos,"axis":axis,"age":0.,"life":.095,"heavy":heavy,"fatal":fatal})
	detail.queue_redraw()
	_spawn_impact_sprite(pos,facing,axis,(.32 if heavy else .25)*power,.114 if heavy else .092)
	_spawn_crimson_micro_particles(pos,facing,axis,heavy,power*(.56 if fatal else .67))
	for i in (7 if fatal else 4):
		var ray=axis.rotated(facing*_rng.randf_range(-.89,.22))
		_add_jet(pos,ray*_rng.randf_range(770.,1520.),_rng.randf_range(2.3,4.9)*power,.013)
	_scatter(pos,Ink.BLOOM if fatal else Ink.WOUND,facing,angle,heavy)
	# Mist blooms behind the sprite, after the silver contact has receded.
	for i in (2 if fatal else 1):
		if _delayed.size()>=10:_delayed.pop_front()
		_delayed.append({"delay":(.096+i*.048) if fatal else .065,
			"fn":_veil.bind(pos,axis.rotated(-facing*(.17+i*.36)),i==1,fatal,heavy)})

func _scatter(pos:Vector2,mode:int,facing:int,angle:float,heavy:bool):
	if blooms.size()>=6:blooms.pop_front().queue_free()
	var ink=Ink.new()
	ink.scale=Vector2.ONE/SIZE
	ink.position=pos
	var floor_y=valley.floor_at(to_global(pos).x) if slope else position.y+FLOOR_SURFACE_Y*SIZE
	ink.setup(mode,facing,angle,heavy,floor_y-to_global(pos).y,_rng.randf_range(0.,TAU))
	blooms.append(ink)
	add_child(ink)

func _veil(pos:Vector2,axis:Vector2,outer:bool,fatal:bool,heavy:bool):
	if _mist_textures.is_empty():return
	if _air_mists.size()>=6:_air_mists.pop_front()
	var size=(1.09 if outer else .84) if fatal else (.46 if heavy else .33)
	var tint=Color("990d29") if outer else Color("630925")
	tint.a=(.51 if outer else .69) if fatal else (.48 if heavy else .29)
	_air_mists.append({"tex_idx":_rng.randi_range(0,_mist_textures.size()-1),
		"pos":pos+axis*(156. if outer else 82.),"vel":axis*(645. if outer else 352.)+Vector2.UP*152.,
		"s0":size*.41,"s1":size,"stretch":1.91 if outer else 1.46,
		"rot":axis.angle(),"rot_vel":_rng.randf_range(-.58,.58),"flip_y":-1. if outer else 1.,
		"drag":4.2,"color":tint,"age":0.,"life":(.57 if outer else .36) if fatal else .25})

func touch_down(pos:Vector2,facing:int,heavy:bool):
	_scatter(pos-Vector2(0,44./SIZE),Ink.ASH,facing,0.,heavy)
	thump.pitch_scale=(.83 if heavy else .94)*(.94 if slope else 1.)
	thump.volume_db=-4. if heavy else -6.
	thump.play()
	if landings.size()>=5:landings.pop_front()
	landings.append({"pos":pos,"dir":facing,"age":0.,"life":.58,"weight":1.4 if heavy else 1.})
	for i in (6 if heavy else 3):
		_add_jet(pos+Vector2.UP*4.,Vector2(facing*_rng.randf_range(-95.,340.),-_rng.randf_range(55.,155.)),2.1,.017)

func _process(delta:float):
	if valley.map:return
	var dt=minf(.05,delta)
	super._process(dt)
	mist_clock+=dt
	if not _air_mists.is_empty():_mist_mat.set_shader_parameter("flow_time",mist_clock)
	if not cuts.is_empty() or not landings.is_empty():detail.queue_redraw()
	for k in range(blooms.size()-1,-1,-1):
		if blooms[k].advance(dt):blooms.remove_at(k)
	for group in [cuts,landings]:
		for i in range(group.size()-1,-1,-1):
			var item=group[i]
			# Cut to silver during the stop. Hold its core until the blade
			# moves again, even for the longer charged finisher.
			if item.has("axis") and item.age<=.031 and valley.hero._hitstop_timer>0.:
				item.age=minf(.031,item.age+dt)
			else:item.age+=dt
			if item.age>=item.life:group.remove_at(i)

func _stroke(a:Vector2,b:Vector2,width:float,color:Color):
	var side=(b-a).orthogonal().normalized()*width
	var joint=a.lerp(b,.36)
	detail.draw_colored_polygon(PackedVector2Array([a,joint+side,b,joint-side]),color)

func _contact(cut):
	var u=smoothstep(.032,cut.life,cut.age)
	var gain=(1.14 if cut.heavy else 1.)*(1.2 if cut.fatal else 1.)
	var reach=(327. if cut.heavy else 284.)*(1.13 if cut.fatal else 1.)
	var w=6.4*gain*(1.-u)
	if w<.15:return
	var silver=Color(1.,.997,.95,1.-u)
	detail.draw_set_transform(cut.pos,cut.axis.angle())
	var tail=Vector2(reach*(-.43+u*.79),0)
	var tip=Vector2(reach*(.99+.19*u),0)
	# Soft fringes surround a single sharp core. They stay off the hero.
	for i in range(4,0,-1):
		_stroke(tail,tip,w*(1.+i*1.24),Color(.73,.86,1.,.068*(1.-u)))
	_stroke(tail,tip,w*1.64,Color(.77,.90,1.,.66*(1.-u)))
	_stroke(tail,tip,w,silver)
	var push=1.-exp(-cut.age*24.)
	for i in (7 if cut.fatal else 4):
		var ray=Vector2.from_angle([-.46,.24,-.18,2.73,.86,-1.18,3.68][i])
		var d=(.54+.39*sin(i*3.8+1.))*gain
		var base=ray*(15.+push*82.*d)
		_stroke(base,base+ray*(d*147.+30.),w*(.51 if i<3 else .35),silver)

func _draw_details():
	for cut in cuts:_contact(cut)
	detail.draw_set_transform(Vector2.ZERO)
	for event in landings:
		var u=event.age/event.life
		for i in 13:
			var drift=1.-exp(-u*5.)
			var x=sin(i*7.9)*90.+event.dir*46.
			var h=13.+fmod(i*47.,49.)
			var p=event.pos+Vector2(x*drift*event.weight,-4.-h*4.*u*(1.-u))
			if i<9:
				detail.draw_circle(Vector2(p.x,event.pos.y-4.-h*drift*.29),drift*14.,Color(.73,.59,.48,.15*(1.-u)),true,-1.,true)
			else:
				detail.draw_line(p,p+Vector2.from_angle(i+u*5.)*6.,Color(.84,.75,.68,.68*(1.-u*u)),2.3,true)

func _stamp_wall(_tex:Texture2D,_pose:Transform2D,_pivot:Vector2)->void:
	pass

func _add_floor_splatter(x:float,y:float,impact:Vector2,splat_scale:float,_curb:bool)->void:
	if x>=deck_min and x<=deck_max:
		if slope:
			var road=valley.floor_at(position.x+x*SIZE)
			# Only stain the local patch. Never project onto another ledge.
			if absf(road-position.y-y*SIZE)>22.:return
			var old_count=_floor_stains.size()
			super._add_floor_splatter(x,y,impact,splat_scale,false)
			if _floor_stains.size()>old_count or (not _floor_stains.is_empty() and _floor_stains.back().pos.x==x):
				_floor_stains.back().pos.y=(road-position.y+2.)/SIZE
			return
		super._add_floor_splatter(x,y,impact,splat_scale,false)
