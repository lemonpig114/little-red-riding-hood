extends CanvasLayer

# 3-beat cinematic death choreography into the pocket watch rewind:
#   Beat 0 (0.00 - 0.14s): Hard freeze + hairline watch-crystal cracks + vacuum audio crack
#   Beat 1 (0.14 - 0.72s): Slow-mo (0.20x -> 0.58x) famed-blade shatter burst, radial refraction &
#                          chromatic shockwave, painterly crimson blood, lush hall reverb
#   Beat 2 (0.72 - 2.28s): Weighted kneel-down & wool cloak settle while shards & reverb linger past 2.25s,
#                          bridging smoothly via quiet watch ticks into bed_watch.gd (latch + turn_back)
const Watch=preload("res://opening/bed_watch.gd")
const Collapse=preload("death_pose.gd")
const Embers=preload("death_embers.gd")
const FREEZE=.14
const NIGHT=2.28
const BRIDGE_AT=.72
const DEATH_SFX={
	"crack":["res://valley/sfx/death_crack.wav",-2.8],
	"shatter_burst":["res://valley/sfx/death_shatter_burst.wav",-2.4],
	"knee1_stone":["res://valley/sfx/death_knee1_stone.wav",-5.5],
	"knee1_earth":["res://valley/sfx/death_knee1_earth.wav",-5.5],
	"knee1_grass":["res://valley/sfx/death_knee1_grass.wav",-5.5],
	"knee1_wood":["res://valley/sfx/death_knee1_wood.wav",-5.5],
	"knee2":["res://valley/sfx/death_knee2.wav",-6.0],
	"bridge":["res://valley/sfx/death_night_bridge.wav",-4.8],
}
var pose
var grounded:bool=false
var age:float=0.
var real_age:float=0.
var pose_age:float=0.
var fall_time:float=0.
var start_camera:Vector2
var start_zoom:Vector2
var ash:Node2D
var surroundings={}
var watch=Watch.new()
var curtain=ColorRect.new()
var players={}
var death_players={}
var death_surface:String="stone"
var _hit_dir:float=-1.
var _was_grounded=true
var _cued_burst=false
var _cued_bridge=false
var _cued_knee1=false
var _cued_knee2=false
var sfx_log=[]
var active=false
var elapsed=0.
var reveal=0.

func _ready():
	layer=86
	hide()
	curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	watch.rewind_hour=24.
	add_child(watch)
	watch.add_tracks(self,players)
	_setup_death_audio()

func _exit_tree():
	_stop_all_audio()
	_clear_paper_fx(get_parent())

func _setup_death_audio():
	var bus_name:=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
	for key in DEATH_SFX:
		var spec:Array=DEATH_SFX[key]
		var path:String=spec[0]
		var st:AudioStream=null
		if ResourceLoader.exists(path):
			st=ResourceLoader.load(path) as AudioStream
		if st==null:
			var abs_p:=ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_p):
				st=AudioStreamWAV.load_from_file(abs_p)
		var p:=AudioStreamPlayer.new()
		p.stream=st
		p.bus=bus_name
		p.volume_db=float(spec[1])
		add_child(p)
		death_players[key]=p

func _stop_all_audio():
	for p in players.values():
		if is_instance_valid(p):p.stop()
	for p in death_players.values():
		if is_instance_valid(p):p.stop()

func _clear_paper_fx(v):
	if v==null or not ("paper" in v) or v.paper==null:return
	v.paper.set_shader_parameter("death_center",Vector2(.5,.5))
	v.paper.set_shader_parameter("death_freeze",0.)
	v.paper.set_shader_parameter("death_wave",0.)
	v.paper.set_shader_parameter("death_chroma",0.)
	v.paper.set_shader_parameter("death_drain",0.)

func _pick_surface(v,h)->String:
	if v!=null and v.interact!=null:
		var s:String=v.interact.surface_at(h) if grounded else v.interact.last_surface
		if s in ["stone","earth","grass","wood"]:return s
	return "stone" if (v!=null and v.cave) else "earth"

func _knee2_pitch()->float:
	match death_surface:
		"earth":return .95
		"grass":return 1.04
		"wood":return .93
		_:return 1.0

func _play_death(key:String,db_override:=INF,pitch:=1.0):
	var p:AudioStreamPlayer=death_players.get(key)
	if not is_instance_valid(p) or p.stream==null:return
	p.volume_db=float(DEATH_SFX[key][1]) if is_inf(db_override) else db_override
	p.pitch_scale=pitch
	p.play()
	sfx_log.append([age,key])

func _time_scale(rt:float)->float:
	if rt<FREEZE:return 0.
	if rt<BRIDGE_AT:return lerpf(.20,.58,smoothstep(FREEZE,BRIDGE_AT,rt))
	return lerpf(.58,.94,smoothstep(BRIDGE_AT,1.55,rt))

func _screen_uv_of(v,world_pos:Vector2)->Vector2:
	var vp_node:=get_viewport()
	if vp_node==null:return Vector2(.5,.5)
	var vp:Vector2=vp_node.get_visible_rect().size
	if vp.x<=1. or vp.y<=1.:return Vector2(.5,.5)
	var cam_center:Vector2=v.camera.position+v.camera.offset
	var rel:Vector2=(world_pos-cam_center)*v.camera.zoom
	return (rel/vp+Vector2(.5,.5)).clamp(Vector2(.10,.12),Vector2(.90,.88))

func begin(from_dir:float=0.):
	var v=get_parent()
	var h=v.hero
	start_camera=v.camera.position+v.camera.offset
	start_zoom=v.camera.zoom
	v.camera.offset=Vector2.ZERO
	h.modulate.a=1.
	h.velocity=Vector2(0.,clampf(h.velocity.y,-120.,950.))
	h.collision_mask=3
	grounded=h.is_on_floor() or h.test_move(h.global_transform,Vector2(0.,5.))
	_was_grounded=grounded
	_hit_dir=signf(from_dir) if absf(from_dir)>.01 else -float(h._facing)
	fall_time=0.
	age=0.
	real_age=0.
	pose_age=0.
	_cued_burst=false
	_cued_bridge=false
	_cued_knee1=false
	_cued_knee2=false
	sfx_log.clear()
	death_surface=_pick_surface(v,h)
	pose=Collapse.new()
	pose.begin(v)
	for layer in v.world.get_children():
		if layer is CanvasItem and layer!=h:surroundings[layer]=layer.modulate
	var floor_world_y:float=h.position.y if grounded else float(v.floor_at(h.position.x))
	ash=Embers.new()
	ash.z_index=0
	v.world.add_child(ash)
	ash.setup(h.position,floor_world_y-h.position.y,_hit_dir)
	active=true
	elapsed=0.
	reveal=0.
	curtain.color=Color.TRANSPARENT
	watch.hide()
	watch.update_beat(2,0.,0.)
	_clear_paper_fx(v)
	v.paper.set_shader_parameter("death_center",_screen_uv_of(v,h.position+Vector2(0.,-108.)))
	v.paper.set_shader_parameter("death_freeze",1.)
	_stop_all_audio()
	_play_death("crack")
	show()

func _play(key):
	players[key].play()

func _night(v,dt:float):
	var h=v.hero
	real_age+=dt
	var frozen:bool=real_age<FREEZE
	var scale:float=_time_scale(real_age)
	var sim_dt:float=dt*scale

	# Beat 1 trigger: shatter explosion right as the 0.14s freeze releases!
	if not frozen and not _cued_burst:
		_cued_burst=true
		_play_death("shatter_burst")
		if is_instance_valid(ash):
			ash.position=h.position
			var fy:float=h.position.y if grounded else float(v.floor_at(h.position.x))
			ash.floor_y=fy-ash.position.y
			ash.trigger_burst()

	# Airborne fall runs under slow-mo once freeze releases
	if not grounded:
		if frozen:
			age+=dt
		else:
			fall_time+=sim_dt
			h.velocity.y=minf(2200.,h.velocity.y+3300.*sim_dt)
			var contact=h.move_and_collide(Vector2(0.,h.velocity.y*sim_dt))
			grounded=contact!=null and contact.get_normal().y<-.35
			if not grounded and (fall_time>1.3 or h.position.y>1800.):
				h.position=v.last_safe
				grounded=true
	if grounded:
		if not _was_grounded:
			_was_grounded=true
			death_surface=_pick_surface(v,h)
			_play_death("knee1_"+death_surface,-9.0,.88)
		h.velocity=Vector2.ZERO
		age+=dt
		if not frozen:
			pose_age+=sim_dt
			pose.apply_pose(v,pose_age)
		if not _cued_bridge and age>=BRIDGE_AT:
			_cued_bridge=true
			_play_death("bridge")
		if not _cued_knee1 and pose_age>=Collapse.FIRST_KNEE:
			_cued_knee1=true
			_play_death("knee1_"+death_surface)
		if not _cued_knee2 and pose_age>=Collapse.BOTH_KNEES:
			_cued_knee2=true
			_play_death("knee2",-6.0,_knee2_pitch())

	# Camera choreography: freeze tremor -> punch-out shatter kick -> intimate slow-mo zoom-in
	var t_cam:=maxf(0.,age-FREEZE)+minf(fall_time,.35)*.42
	var push:=smoothstep(.02,1.92,t_cam)
	var punch_out:=sin(PI*smoothstep(FREEZE,FREEZE+.20,real_age))*.055
	var freeze_lean:=.06*smoothstep(0.,FREEZE,real_age) if frozen else 0.
	v.camera.zoom=start_zoom*(1.+.76*push+freeze_lean-punch_out)
	var shake:=Vector2.ZERO
	if frozen:
		shake=Vector2(sin(real_age*185.)*3.8,cos(real_age*150.)*2.8)
	elif real_age<FREEZE+.30:
		var decay:float=1.-smoothstep(FREEZE,FREEZE+.30,real_age)
		var bt:float=real_age-FREEZE
		shake=Vector2(sin(bt*142.)*9.5+_hit_dir*5.5*decay,cos(bt*118.)*6.5)*decay*decay
	var target_cam:=start_camera.lerp(h.position+Vector2(0.,-110.),push)
	if not grounded:
		target_cam.y=lerpf(start_camera.y,h.position.y-215.,smoothstep(.0,.42,fall_time))
	v.camera.position=target_cam+shake

	v.time+=sim_dt
	if v.portal:
		v.portal.follow(v.camera.position,sim_dt)
		if v.interact:
			v.portal.lamp.rotation+=v.interact.lamp_ang
			v.portal.sync_lantern()

	# Keep the enemy frozen during Beat 0, then dissolve swiftly (including alpha!) as the shockwave sweeps outward
	var env_t:=maxf(0.,age-FREEZE)+minf(fall_time,.35)*.42
	for layer in surroundings:
		if not is_instance_valid(layer):continue
		var is_mob:bool=layer in v.mobs
		var fade:=0. if frozen else (smoothstep(.0,.56,env_t) if is_mob else smoothstep(.02,1.58,env_t))
		layer.modulate=surroundings[layer]*Color(1.-fade,1.-fade,1.-fade,1.-fade if is_mob else 1.)

	# Step watercolor shatter, blood ribbons/mist/droplets, and embers
	if is_instance_valid(ash):
		if frozen:
			ash.position=h.position
		ash.hero_offset=h.position-ash.position
		var local_fy:float=(h.position.y if grounded else float(v.floor_at(h.position.x)))-ash.position.y
		ash.step_fx(dt,sim_dt,real_age,pose_age,local_fy)

	# Drive screen-space paper.gdshader refraction, chromatic dispersion & selective-red drain
	var uv_center:=_screen_uv_of(v,h.position+Vector2(0.,-108.))
	var fz:=smoothstep(0.,.035,real_age)*(1.-smoothstep(FREEZE,FREEZE+.12,real_age))
	var wave:=clampf((real_age-FREEZE)/.78,0.,1.)
	# Strong crisp chromatic burst on shatter + delicate lingering prism edge aura past 2.25s!
	var burst_ca:=smoothstep(FREEZE-.02,FREEZE+.03,real_age)*(1.-smoothstep(FREEZE+.18,FREEZE+.88,real_age))
	var linger_ca:=smoothstep(FREEZE,FREEZE+.22,real_age)*.34*(1.-smoothstep(NIGHT-.18,NIGHT,age))
	var chroma:=clampf(burst_ca*.92+linger_ca,0.,1.)
	var drain:=smoothstep(.02,.52,real_age)*(1.-smoothstep(NIGHT-.16,NIGHT,age))
	v.paper.set_shader_parameter("death_center",uv_center)
	v.paper.set_shader_parameter("death_freeze",fz)
	v.paper.set_shader_parameter("death_wave",wave)
	v.paper.set_shader_parameter("death_chroma",chroma)
	v.paper.set_shader_parameter("death_drain",drain)

	# Keep lingering shards & prism haze visible right through 2.25s before full blackout
	curtain.color=Color(Color.BLACK,smoothstep(NIGHT-.42,NIGHT-.03,age))
	if age>=NIGHT:
		_clear_paper_fx(v)
		pose=null
		surroundings.clear()
		if is_instance_valid(ash):ash.queue_free()
		watch.show()

func advance(dt)->bool:
	if not active:
		if reveal>0.:
			reveal=maxf(0.,reveal-dt)
			curtain.color=Watch.dawn_color(reveal)
			if reveal==0.:hide()
		return false
	if age<NIGHT:
		_night(get_parent(),dt)
		return false
	elapsed=watch.advance(elapsed,dt,_play)
	curtain.color=Color.BLACK
	watch.update_beat(2,elapsed,elapsed)
	if elapsed<Watch.DURATION:return false
	_stop_all_audio()
	var v=get_parent()
	_clear_paper_fx(v)
	v.camera.zoom=start_zoom
	watch.hide()
	active=false
	reveal=Watch.REVEAL
	curtain.color=Watch.dawn_color(reveal)
	return true
