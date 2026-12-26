extends RefCounted
# V6 source controls: delayed neck/head, two independent 3D pinnae, jaw.
# The stage director never chooses locomotion, dialogue progress or camera.
const DATA=preload("wolf_act_track.gd")
const GREET=preload("wolf_greeting_track.gd")
const HALF=Vector2(378.,247.)
const FIELD_COLS=37
const FIELD_ROWS=20
const CACHE_SIZE=44
var focus=Vector2.ZERO
var eye_target=Vector2.ZERO
var neck_target=Vector2.ZERO
var iris=Vector2.ZERO
var head_turn=0.
var wait_aim=0.
var hears=false
var hear_clock=0.
var reconsider=0.
var last_direction=0
var clock=0.
var event=""
var mouth=0.
var turn_index=0
var actual=""
var eye_gain=0.
var weights=PackedFloat32Array([0.,0.,0.,0.,0.,0.])
var decoded={}
var channels=[]
var cached_recent=[]
var crown=Vector2.ZERO
var muzzle=Vector2.ZERO
var tail_gain=1.0
var last_request=""
var talk_cursor=0.0
var idle_cursor=0.0
var meter=OS.get_cmdline_user_args().has("wolfperf-metrics")
var timing={"lead":[],"portrait":[],"project":[]}


func _rise(lo:float,hi:float,t:float)->float:
	return smoothstep(lo,hi,t)


func _pulse(a:float,b:float,c:float,t:float)->float:
	return _rise(a,b,t)*(1.-_rise(b,c,t))


func roof(s)->Vector2:
	# The painted roof at x=1313,y~552 on the registered bank plane;
	# apply that plane's actual parallax and scale, not a world guess.
	if not s.fork.hill.backdrop.is_empty():
		return s.fork.hill.backdrop[0][0].to_global(Vector2(1313.,550.))
	return Vector2(13988.,-444.)


func lead(s,w,dt:float)->void:
	var start:=Time.get_ticks_usec() if meter else 0
	clock+=dt
	var h=s.hero
	var x:float=h.position.x
	var flow:float=h.velocity.x
	var wx:float=w.shadow.position.x if w.wolf.visible else w.WAIT_X
	var face:Vector2=h.bone_head.global_position+Vector2(clampf(flow*.095,-28.,28.),-4.)
	var wish:=face
	var old_direction:int=last_direction
	if absf(flow)>65.:
		last_direction=1 if flow>0. else -1
	if old_direction!=0 and last_direction!=old_direction and x<w.LEAVE+40.:
		reconsider=.215
	reconsider=maxf(0.,reconsider-dt)
	var near_ear:=.025*sin(clock*2.7)
	var far_ear:=.026*sin(clock*1.9+1.1)
	var register:=0.0
	var reach:=0.0
	var tail_goal:=1.0
	var extra_pitch:=0.0
	var ear_react:=0.0
	var wait:bool=w.progress<=w.LEAVE and x<=w.LEAVE+1.0 and not w.done
	mouth=0.
	if wait:
		var hearing:bool=x>=w.WAIT_X-1120. and x<w.LEAVE+60.
		if hearing and not hears:
			hears=true
			hear_clock=0.
		elif not hearing and x<w.WAIT_X-1280.:
			hears=false
		hear_clock+=dt
		# Sound pivots the near auricle, then the iris finds the child.
		# The head lags that by ~.12 s and catches up through the neck.
		near_ear+=.72*_pulse(.0,.095,.47,hear_clock) if hears else 0.
		far_ear+=.43*_pulse(.075,.20,.66,hear_clock) if hears else 0.
		var x_delta:=face.x-(wx+96.)
		var target:=0.
		if hears:
			target=(1.-_rise(-281.,112.,x_delta))*_rise(.14,.92,hear_clock)
		if reconsider>0.:
			target=head_turn
			event="second_listen"
			near_ear+=.22
		else:
			event="listens" if not hears or hear_clock<.42 else ("rear_look" if x_delta< -217. else "look_down")
		tail_goal=1.-.72*_rise(.31,1.22,hear_clock) if hears else .86
		var aligned:=_rise(w.LEAVE-117.,w.LEAVE-16.,x)
		target*=1.-aligned
		head_turn=move_toward(head_turn,lerpf(head_turn,target,1.-exp(-8.5*dt)),dt*1.58)
		turn_index=clampi(roundi(head_turn*28.),0,28)
		register=aligned
		if aligned>.55: event="weight_before_step"
		if s.morning.active:mouth=s.morning.mouth()
		elif s.cue==11:
			var t:float=s.cue_age
			mouth=.64*_pulse(.12,.25,.43,t)+.67*_pulse(.44,.59,.79,t)+.44*_pulse(.79,.91,1.08,t)
			if mouth>.09: event="greeting"
	else:
		head_turn=move_toward(head_turn,0.,dt*1.6)
		event="listens_in_stride" if absf(flow)>48. else "holds_gaze"
		if w.meeting and not w.done:
			if w.sniff>0. and w.sniff<2.:
				# Local actual handle/rim from the painted basket. Preserve
				# the deep authored sniff pose; avoid dipping into the cape.
				var basket:Vector2=s.basket.to_global(Vector2(0.,-68.))
				var seeks:float=_rise(0.,.57,w.sniff)*(1.-_rise(1.55,1.98,w.sniff))
				wish=face.lerp(basket,seeks)
				reach=.87*_rise(.38,.89,w.sniff)*(1.-_rise(1.18,1.54,w.sniff))
				near_ear+=.21*_pulse(.22,.43,1.17,w.sniff)
				event="basket"
			elif s.cue==17 or s.cue==19:
				event="cake_reply" if s.cue==17 else "answer"
				wish=face+Vector2(-3.,-2.)
			elif s.cue==18:
				event="wine_reaction"
				ear_react=.46*_pulse(.28,.51,1.15,s.cue_age)
				extra_pitch=-.09*_pulse(.55,.79,1.4,s.cue_age)
		elif w.done:
			var line:int=s.fork.line
			var age:float=s.fork.age
			if line in [2,3]:
				var a:float=_rise(.22,.80,age) if line==2 else 1.-_rise(1.78,2.58,age)
				wish=face.lerp(roof(s),a)
				event="roof" if a>.20 else "listens_in_stride"
				extra_pitch-=.22*a
				ear_react=.16*a
			if line==4:
				var glance:=_pulse(.61,1.17,1.90,age)
				wish=face.lerp(Vector2(14186.,s.spur.height(14530.)-7.),glance)
				extra_pitch=.28*glance
				event="checks_gap" if glance>.10 else "answers_after_roof"
			if line==8:
				event="race_invite"
				extra_pitch=-.13*_pulse(.55,.91,1.49,age)
			if line==9:
				event="four_legs"
				ear_react=.53*_pulse(.37,.66,1.20,age)
			if line==14 and age>1.6 or s.fork.flight>=0.:
				var a:=_rise(1.57,2.56,age) if s.fork.flight<0. else 1.
				wish=face.lerp(Vector2(14530.,s.spur.height(14530.)-8.),a)
				event="looks_at_landing" if s.fork.flight<0. else "authored_leap"
				extra_pitch=.18*a
		if event=="listens_in_stride":
			# Unequal intervals. The look down the path is before the next
			# footfall, not a head nod repeated on every gait phase.
			var f:=fposmod(clock+.27*sin(clock*.68),5.87)
			var scan:=_pulse(2.10,2.36,2.86,f)*_rise(9200.,9780.,wx)
			if scan>.05:
				wish=face.lerp(Vector2(wx+315.,s.floor_at(wx+195.)-51.),scan*.78)
				event="checks_path"
	near_ear+=ear_react
	far_ear+=ear_react*.39
	if focus==Vector2.ZERO:
		focus=face
		eye_target=face
		neck_target=face
	if not (wait and hears and hear_clock<.090):
		focus=focus.lerp(wish,1.-exp(-dt*(8.9 if reconsider>0. else 18.)))
	eye_target=eye_target.lerp(focus,1.-exp(-dt*17.))
	neck_target=neck_target.lerp(focus,1.-exp(-dt*5.35))
	var head_y:float=w.wolf.position.y-78.*absf(w.wolf.scale.y) if w.wolf.visible else w.ridge(wx)-150.
	var distance:=maxf(93.,absf(neck_target.x-wx)+37.)
	var pitch:=clampf(atan2(neck_target.y-head_y,distance)*.78+extra_pitch,-.68,.62)
	if wait:
		pitch=clampf(pitch*.52+register*.16,-.04,.38)
	if event=="basket":
		pitch=clampf(pitch*.12,-.08,.08)
	var yaw:=.14+_rise(45.,232.,absf(neck_target.x-wx))*.15
	if event in ["roof","checks_gap","looks_at_landing"]:
		yaw=-.24
	if event=="basket":
		yaw=.06
	if wait:
		yaw=.09+register*.14
	weights[0]=lerpf(weights[0],pitch,1.-exp(-dt*10.2))
	weights[1]=lerpf(weights[1],yaw,1.-exp(-dt*8.4))
	weights[2]=lerpf(weights[2],clampf(near_ear,-.12,.82),1.-exp(-dt*24.))
	weights[3]=lerpf(weights[3],clampf(far_ear,-.10,.56),1.-exp(-dt*18.))
	var speak:=0.
	if event=="cake_reply" or event=="answer":
		speak=.12*_pulse(.08,.29,.65,s.cue_age)
	weights[4]=lerpf(weights[4],speak,1.-exp(-dt*13.))
	weights[5]=lerpf(weights[5],reach,1.-exp(-dt*12.))
	tail_gain=move_toward(tail_gain,tail_goal,dt*1.15)
	if meter:timing["lead"].append(Time.get_ticks_usec()-start)




func plate_index(clip:String,i:float,dt:float)->float:
	var prev:=str(last_request)
	last_request=clip
	if clip=="talk":
		if prev!="talk" or i<int(talk_cursor)-8:
			talk_cursor=0.
			var current:=meta()
			if current.size()>=18:
				var dist:=INF
				var p:=Vector2(current[14],current[15])
				var j:=Vector2(current[16],current[17])
				for k in 12:
					var a:Array=DATA.META["talk%02d"%k]
					var v:=p.distance_squared_to(Vector2(a[14],a[15]))+.28*j.distance_squared_to(Vector2(a[16],a[17]))
					if v<dist:
						dist=v
						talk_cursor=float(k)
		else:
			talk_cursor=move_toward(talk_cursor,float(i),dt*42.)
		return clampf(talk_cursor,0.,95.)
	if clip=="idle":
		var m:=meta()
		if prev!="idle" and m.size()>=18:
			# Match the actual displayed muzzle/jaw, not a phase in a
			# second unrelated idle loop when a word finishes.
			var best:=INF
			var last:=Vector2(m[14],m[15])
			var jaw:=Vector2(m[16],m[17])
			for j in 18:
				var a:Array=DATA.META["idle%02d"%j]
				var d:=last.distance_squared_to(Vector2(a[14],a[15]))+.24*jaw.distance_squared_to(Vector2(a[16],a[17]))
				if d<best:
					best=d
					idle_cursor=float(j)
		elif prev=="idle":
			idle_cursor=fposmod(idle_cursor+6.*dt,18.)
		return idle_cursor
	return i


func _get_fields(plate:String)->Array:
	if decoded.has(plate):
		cached_recent.erase(plate)
		cached_recent.append(plate)
		return decoded[plate]
	if not DATA.PLATES.has(plate):
		return []
	var n:int=DATA.INDICES.size()
	var bytes:=Marshalls.base64_to_raw(DATA.PLATES[plate]).decompress(n*DATA.CHANNELS*2,FileAccess.COMPRESSION_DEFLATE)
	var output:Array=[]
	for c in DATA.CHANNELS:
		var v:=PackedVector2Array()
		v.resize(n)
		for i in n:
			var k:=i*DATA.CHANNELS*2+c*2
			v[i]=Vector2(bytes.decode_s8(k),bytes.decode_s8(k+1))*.25
		output.append(v)
	decoded[plate]=output
	cached_recent.append(plate)
	if cached_recent.size()>CACHE_SIZE:decoded.erase(cached_recent.pop_front())
	return output


func sniff_index(plate:String)->int:
	if plate.begins_with("wolfsmell"):
		return DATA.SNIFF_BETWEEN[int(plate.right(2))]
	return int(plate.right(2))


func apply(out:PackedVector2Array,plate:String)->void:
	if channels.is_empty() or plate!=actual:
		return
	var start:=Time.get_ticks_usec() if meter else 0
	# One small head/ear/upper-chest window on the existing projected mesh.
	var n:int=DATA.INDICES.size()
	var w0:float=weights[0]
	var w1:float=weights[1]
	var w2:float=weights[2]
	var w3:float=weights[3]
	var w4:float=weights[4]
	var w5:float=weights[5] if channels.size()>5 else 0.
	var a0:PackedVector2Array=channels[0]
	var a1:PackedVector2Array=channels[1]
	var a2:PackedVector2Array=channels[2]
	var a3:PackedVector2Array=channels[3]
	var a4:PackedVector2Array=channels[4]
	var a5:PackedVector2Array=channels[5] if w5!=0. else PackedVector2Array()
	for i in n:
		out[DATA.INDICES[i]]+=a0[i]*w0+a1[i]*w1+a2[i]*w2+a3[i]*w3+a4[i]*w4
		if w5!=0.:out[DATA.INDICES[i]]+=a5[i]*w5
	if meter:timing["project"].append(Time.get_ticks_usec()-start)


func _field_nearest(pt:Vector2)->Vector2:
	if channels.is_empty() or pt.x<70 or pt.x>434 or pt.y<43 or pt.y>294:return Vector2.ZERO
	var row:=clampi(roundi((pt.y-44.)/18.) if pt.y<162 else 7+roundi((pt.y-172.)/10.),0,FIELD_ROWS-1)
	var col:=clampi(roundi((pt.x-72.)/10.),0,FIELD_COLS-1)
	var i:=row*FIELD_COLS+col
	var delta:=Vector2.ZERO
	for k in DATA.CHANNELS:
		delta+=channels[k][i]*weights[k]
	return delta


func portrait(sprite:Sprite2D,plate:String,blink:float)->void:
	var start:=Time.get_ticks_usec() if meter else 0
	if actual!=plate:
		actual=plate
		channels=_get_fields(plate)
	var mat:ShaderMaterial=sprite.material
	var values:Array=DATA.META.get(plate,[])
	var shift:=Vector2.ZERO
	var far_shift:=Vector2.ZERO
	var secondary_blink:=0.0
	eye_gain=0.
	if values.size()>=26 and not plate.begins_with("bound"):
		var uv:=Vector2(values[0],values[1])
		var far:=Vector2(values[7],values[8])
		var dest:=sprite.to_local(eye_target)
		iris=uv+_field_nearest(uv)
		muzzle=Vector2(values[14],values[15])+_field_nearest(Vector2(values[14],values[15]))
		crown=uv
		eye_gain=maxf(values[6],values[13])
		var delta:Vector2=dest-(iris-HALF)
		var delta2:=dest-(far+_field_nearest(far)-HALF)
		var hold:=.62 if event=="basket" else 1.
		shift=Vector2(1.72,1.15)*delta.normalized()*values[6]*hold*minf(1.,delta.length()/22.)
		far_shift=Vector2(1.28,.96)*delta2.normalized()*values[13]*hold*minf(1.,delta2.length()/22.)
		mat.set_shader_parameter("iris_center",uv)
		mat.set_shader_parameter("iris_basis",Vector4(values[2],values[3],values[4],values[5]))
		mat.set_shader_parameter("other_iris",far)
		mat.set_shader_parameter("other_basis",Vector4(values[9],values[10],values[11],values[12]))
		if blink>.001:
			var i:=0 if values[6]>=values[13] else 7
			mat.set_shader_parameter("idle_blink",blink*eye_gain)
			mat.set_shader_parameter("lid_center",Vector2(values[i],values[i+1]))
			mat.set_shader_parameter("lid_u",Vector2(values[i+2],values[i+3]))
			mat.set_shader_parameter("lid_v",Vector2(values[i+4],values[i+5]))
			var j:=7-i
			secondary_blink=blink*float(values[j+6])
			mat.set_shader_parameter("other_lid_center",Vector2(values[j],values[j+1]))
			mat.set_shader_parameter("other_lid_u",Vector2(values[j+2],values[j+3]))
			mat.set_shader_parameter("other_lid_v",Vector2(values[j+4],values[j+5]))
	else:
		iris=Vector2.ZERO
		mat.set_shader_parameter("idle_blink",0.)
	mat.set_shader_parameter("other_blink",secondary_blink)
	mat.set_shader_parameter("gaze_shift",shift)
	mat.set_shader_parameter("other_shift",far_shift)
	var patch:=Vector4(0.,0.,-1.,0.)
	if plate.begins_with("wolfwatch") and mouth>.002:
		var i:=int(plate.right(2))
		var at:Vector2=GREET.ORIGINS[i]
		patch=Vector4(at.x,at.y,float(i),mouth)
	mat.set_shader_parameter("greeting_patch",patch)
	if meter:timing["portrait"].append(Time.get_ticks_usec()-start)


func has_mesh()->bool:
	# Active flight uses the original full V6 frames unwarped.
	return not channels.is_empty() and not actual.begins_with("bound")


func meta()->Array:
	return DATA.META.get(actual,[])



func report() -> void:
	if not meter:return
	for key in timing:
		var values:Array=timing[key]
		if not values.is_empty():
			values.sort()
			var h:=clampi(int(values.size()*.95),0,values.size()-1)
			print("WOLF_CPU ",key," usec p50=",values[values.size()/2]," p95=",values[h]," max=",values[-1]," n=",values.size())
