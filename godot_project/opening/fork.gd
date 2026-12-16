extends RefCounted

# Blocking in physical x, minimum reading time, displayed text. Equal marks
# mean a conversation at rest. No wall clock catch-up after a detour.
const STORY=[
	[11780.,2.85,"狼　“你外婆住得远吗？”"],
	[12280.,3.15,"小红帽　“从村口走，要半个钟头呢。”"],
	[12840.,2.55,"小红帽　“瞧，对岸那个红屋顶！”"],
	[13280.,3.75,"小红帽　“三棵大橡树底下，围着榛树篱笆的那一间。”"],
	[13280.,2.55,"狼　“哦，原来是那里。”"],
	[13660.,3.35,"狼　“那么近，你却要绕这么大一个圈子？”"],
	[13910.,2.55,"小红帽　“妈妈说，要走大路。”"],
	[13910.,2.55,"狼　“嗯，你妈妈说得对。”"],
	[13910.,3.25,"狼　“咱们比一比，看谁先到你外婆家？”"],
	[13910.,2.45,"小红帽　“可是你有四条腿呀！”"],
	[13910.,2.75,"狼　“那我就让你先走一会儿。”"],
	[14230.,2.8,"狼　“小红帽，你听，鸟儿唱得多好。”"],
	[14410.,2.95,"狼　“你只顾赶路，连花开了都没瞧见。”"],
	[14410.,3.6,"狼　“外婆躺在床上，好久没见过这些花了吧？”"],
	[14410.,3.85,"小红帽　“……对呀！要是她一睁眼，枕边就有一束花……”"]]
const PICKED="她摘了一朵，又看见前面还有更漂亮的一朵。"
const STAIRS=preload("fork_profile.gd").STAIRS
const LAUNCH=14000.
const LAND=14530.
const LAST=14
const PACE=preload("story_pace.gd")
const ROOF_MARK=13280.
const RACE_MARK=13910.
const FLOWER_MARK=14410.
var hill=preload("flower_hill.gd").new()
var line=-1
var age=0.
var voice=-1.
var flight=-1.
var passed=false
var departed=false
var point=0.
var gait=0.
var want_pick=false
var last_mark=11420.
var start_out=0.

func build(s):
	s.add_child(hill)
	hill.build(s)

func movement_mark():
	# Captions are allowed to queue without touching movement. Only physically
	# staged turns and the beginning of the leap have an arrival mark.
	if line<4:return ROOF_MARK
	if line<10:return RACE_MARK
	return FLOWER_MARK

func pace(s,axis,dt):
	if not s.stranger.done:return axis
	var h=s.hero
	var x=h.position.x
	var walking=PACE.walking(axis,x)
	if line==LAST and age>=STORY[line][1] and (flight>=0. or x>=14340.):
		if flight<0.:flight=0.
		flight+=dt
		hill.offer(s)
		if want_pick:hill.pick(s)
		want_pick=false
		if hill.gather!=-1:return 0.
		var leaving=lerpf(.08,1.,smoothstep(0.,.69,flight))
		# Release at the flower/leap cue, not at every caption. Shift continues
		# to set a lower ceiling; the optional E pickup keeps its old handling.
		return signf(axis)*minf(absf(axis),leaving)
	want_pick=false
	var mark=movement_mark()
	if mark!=last_mark:
		if x>=last_mark-12.:start_out=0.
		last_mark=mark
	start_out=minf(PACE.START,start_out+dt)
	if axis<=0.:return walking
	if mark==RACE_MARK and x>=mark-1. and h.is_on_floor() and line in [6,7,8,9]:
		h._set_facing(-1)
	return PACE.approach(PACE.set_out(walking,start_out),x,mark,dt,h.move_speed)

func locked(s):
	return hill.gather!=-1 or (s.stranger.done and flight<0. and s.hero.position.x>=movement_mark()-16.)


func gesture(s,dt):
	var h=s.hero
	var point_to_roof=h._facing==1 and h.is_on_floor() and h.position.x>12800. and (line==2 or (line==3 and age<2.45))
	point=move_toward(point,1. if point_to_roof else 0.,dt*2.14)
	if point>0.:
		var w=smoothstep(0.,1.,point)
		h.bone_head.rotation-=.17*w
		s.carry.free_hand(h,h.shoulder(false)+Vector2(83,-34),w)
	if hill.gather!=-1:
		hill.touch(s,dt)
		if hill.picked==1 and voice<0.:voice=0.

func frame(s,target):
	var x=s.hero.position.x
	var open=smoothstep(12000.,13270.,x)*(1.-smoothstep(13350.,13900.,x))
	var race=smoothstep(13400.,13870.,x)*(1.-smoothstep(13930.,14400.,x))
	var hill_view=smoothstep(13950.,14410.,x)*(1.-smoothstep(17800.,19050.,x))
	s.cam.zoom*=1.-.21*open-.16*hill_view+.07*race
	target+=Vector2(157.,-72.)*open+Vector2(-189.,22.)*race+Vector2(94.,-52.)*hill_view
	# Look ahead for someone who stopped, never drag the moving player
	# backwards during the leap. Release gradually as the copse hides him.
	if flight>=0. and flight<8.:
		var hold=smoothstep(0.,1.45,flight)*(1.-smoothstep(5.2,8.,flight))
		var follow=minf(14458.+flight*194.,x+641.)
		target.x=lerpf(target.x,maxf(target.x,follow),hold)
	return target

func captions(s,dt):
	age+=dt
	var x=s.hero.position.x
	var next=line+1
	if next<=LAST and x>=STORY[next][0]-2. and (line<0 or age>=STORY[line][1]):
		line=next
		age=0.
		s.captions.text=STORY[line][2]
	if line<0:return
	var duration=STORY[line][1]
	var t=age
	if voice>=0.:
		voice+=dt
		duration=4.35
		t=voice
		s.captions.text=PICKED
	s.captions.modulate.a=smoothstep(0.,.23,t)*(1.-smoothstep(duration-.34,duration,t))
	if t>duration:s.captions.text=""
	if hill.near>=0:s.hint.text="E　采花"
	elif x>s.END-60.:s.hint.text="鲜花  ·  试演至此      R  重演"

func path(x):
	for i in range(1,STAIRS.size()):
		var a=STAIRS[i-1]
		var b=STAIRS[i]
		if x<=b[0]:return remap(x,a[0],b[0],a[1],b[1])
	return STAIRS[-1][1]

func wolf_x(x):
	# Close the gap after the basket. Stay behind her red silhouette at the
	# race mark, then take only a few steps while she approaches the flowers.
	return minf(LAUNCH,x-205.-54.*smoothstep(11420.,13260.,x)-151.*smoothstep(13910.,14410.,x))

func pose(s,w):
	# Called only after sniffing. Reuse the actual V6 sprite, shadow, talk-
	# track eye coordinates and prefetch queue instead of creating a second wolf.
	var x=wolf_x(w.progress)
	var old=w.previous_x
	var k=.63
	var y=s.floor_at(x)-6.
	var slope=atan2(s.floor_at(x+100.)-s.floor_at(x-100.),200.)
	var clip="idle"
	var index=int(fmod(s.time,3.)*6.)
	var depth=0.
	var arc=0.
	var gaze=s.hero.bone_head.global_position
	var active=flight>=0.
	if active:
		var t=clampf((flight-7./24.)/(18./24.),0.,1.)
		x=lerpf(LAUNCH,LAND,t)
		depth=smoothstep(0.,1.,t)
		y=lerpf(8.,s.spur.height(LAND),t)
		arc=4.*t*(1.-t)*176.
		slope=-.25*sin(TAU*t)
		k=lerpf(.63,.46,depth)
		clip="bound"
		index=clampi(int(flight*24.),0,31)
		var run=maxf(0.,flight-32./24.)
		if run>0.:
			# Fully land on the same stairs the player reaches through the rail.
			# Ease off the landing and run across the gap in the rock rib.
			var d=run*291.-58.*(1.-exp(-run*3.4))
			x=LAND+d
			y=s.spur.height(x)
			slope=atan2(s.spur.height(x+68.)-s.spur.height(x-68.),136.)
			k=lerpf(.46,.385,smoothstep(LAND,s.spur.HIDDEN_X,x))
			if x>=s.spur.HIDDEN_X:
				departed=true
				w.wolf.hide()
				w.shadow.hide()
				return
			gait+=maxf(0.,x-old)/(w.STEP*k)
			clip="brake" if d<19. else "stride"
			index=clampi(11-int(d*12./19.),0,11) if d<19. else int((gait-.215)*24.+240.)%24
		passed=passed or t>=1.
	elif x-old>.08:
		var d=x-(w.STOP-205.)
		var brake=minf(absf(x-wolf_x(13280.)),minf(absf(x-wolf_x(13910.)),LAUNCH-x))
		w.gait+=maxf(0.,x-old)/(w.STEP*k)
		clip="stride"
		index=int(w.gait*24.)%24
		if d<25. or brake<25.:
			clip="brake"
			index=clampi(11-int(minf(d,brake)*12./25.),0,11)
	elif line==4 and age>1.38:
		# Dip the muzzle towards the gap after the eye movement, then lift
		# it before rejoining the road. Only the opening of the sniff clip.
		clip="listen"
		index=roundi(16.*sin(PI*clampf((age-1.38)/1.17,0.,1.)))
	elif line>=0 and age<STORY[line][1] and STORY[line][2].begins_with("狼"):
		clip="talk"
		index=clampi(int(95.*age/STORY[line][1]),0,95)
		if line==4 and age>1.05:
			gaze=Vector2(14250.,-46.)
		if line in [12,13]:gaze=Vector2(14750.,-62.)
	elif line==3:
		clip="talk"
		index=clampi(int(13.*age),0,13)
		gaze=Vector2(14030.,-438.)
	elif line==14 and age>1.85:
		clip="listen"
		index=mini(47,int((age-1.85)*24.))
	w.previous_x=x
	var filename=w.frame_path(clip,index)
	if not w.cached.has(filename):return
	var wolf=w.wolf
	wolf.texture=w.cached[filename]
	wolf.visible=true
	wolf.z_index=-20 if depth>=.5 else -1
	wolf.scale=Vector2(-k,k)
	wolf.rotation=slope
	wolf.position=Vector2(x,y-arc)+Vector2(0,-190.*k).rotated(slope)
	w.shadow.visible=true
	w.shadow.position=Vector2(x,y)
	w.shadow.rotation=slope if arc<1. else -.2
	w.shadow.scale=Vector2.ONE*k*(1.-.0034*arc)
	w.shadow.z_index=wolf.z_index-1
	w.shadow.modulate.a=1.-.005*arc
	wolf.modulate=Color.WHITE.lerp(Color("b4bfa5"),smoothstep(14750.,s.spur.HIDDEN_X,x))
	var shift=Vector2.ZERO
	if clip=="talk":
		var iris=w.EYES.POS[index]
		var aim=wolf.to_local(gaze)-(iris-wolf.texture.get_size()*.5)
		wolf.material.set_shader_parameter("iris_center",iris)
		if not index in [14,15,16,53,54]:shift=aim.normalized()*Vector2(1.45,1.25)
	wolf.material.set_shader_parameter("gaze_shift",shift)
