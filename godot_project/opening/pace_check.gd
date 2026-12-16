extends SceneTree
# Continuous and interrupted inputs through the actual first-act entrance.
var args=OS.get_cmdline_user_args()
var interrupted="tap" in args
func _initialize():
	run.call_deferred()

func run():
	assert(change_scene_to_file("res://opening/dawn.tscn")==OK)
	while not current_scene:await process_frame
	var s=current_scene
	var h=s.hero
	var f=s.fork
	var w=s.stranger
	var ordinary=[[11735.,11830.],[12240.,12330.],[12800.,12890.],[13620.,13710.],[14190.,14280.]]
	var marks=[9300.,10220.,12400.,13710.]
	var duration=[50,6,92,21]
	var held=0
	var n=0
	var seen={}
	var examined={}
	var dips={}
	var subtitles=[]
	var elapsed=0.
	var last=-1
	var was_pos=h.position.x
	var clipped=0
	var errors=[]
	var high=0.
	# Shift should keep its own pace both before and during the meeting.
	var pace=preload("story_pace.gd")
	for x in [3500.,8600.,10000.,12800.]:
		if absf(pace.walking(.48,x)-.48)>.001 or absf(pace.walking(-.48,x)+.48)>.001:
			errors.append("manual Shift ceiling")
	var low=INF
	var roof=0.
	var facing_race=false
	var standing={}
	Input.action_press("move_right")
	for i in 9500:
		await physics_frame
		var x=h.position.x
		if interrupted and n<marks.size() and x>=marks[n] and held==0:
			held=int(duration[n])
			Input.action_release("move_right")
		if held>0:
			held-=1
			if held==0:
				n+=1
				Input.action_press("move_right")
		if f.line!=last:
			if last!=-1 and s.time-elapsed+.001<f.STORY[last][1]:errors.append("truncated "+str(last))
			if f.line!=last+1:errors.append("missed subtitle "+str(f.line))
			subtitles.append(f.line)
			elapsed=s.time
			last=f.line
		var v=(x-was_pos)*60.
		was_pos=x
		for j in ordinary.size():
			if x<ordinary[j][0] or x>=ordinary[j][1]:continue
			examined[j]=examined.get(j,0)+1
			if v<96.:
				dips[j]=dips.get(j,0)+1
			if v>96.:
				high=maxf(high,v)
				low=minf(low,v)
				if h.anim_player.current_animation!="run" or absf(h.anim_player.speed_scale-absf(h.velocity.x)/h.move_speed)>.001:clipped+=1
		if f.line==3:roof=maxf(roof,f.point)
		if f.line in [6,7,8,9] and h._facing<0:facing_race=true
		if h.is_on_floor() and v<1.:
			for anchor in [11420.,13280.,13910.,14410.]:
				if absf(x-anchor)<3.:standing[anchor]=true
		if h.position.x>=s.END-1. and h.velocity.x==0.:break
	Input.action_release("move_right")
	if examined.size()!=ordinary.size() or not dips.is_empty() or clipped!=0:
		errors.append("ordinary dialogue changed gameplay pace or gait")
	if not (w.sniffed and f.departed and f.passed and f.line==f.LAST and subtitles.size()==f.STORY.size() and roof>.98 and facing_race and standing.size()==4 and h.position.x>=s.END-1.):
		errors.append("story marks, gesture, camera leg or encounter missed")
	if interrupted and n!=marks.size():errors.append("input/resume")
	print("Pace ",args," stationary marks ",standing.keys()," normal ranges ",examined," low frames ",dips," x speed range ",low,"..",high,
		" gait errors ",clipped," roof ",roof," race faces wolf ",facing_race," caption count ",subtitles.size()," resumes ",n," sniff / jump ",w.sniffed,"/",f.passed,
		" route t=",s.time," errors ",errors)
	s.birds.stop()
	s.foot.stop()
	unload_current_scene()
	for i in 6:await process_frame
	quit(0 if errors.is_empty() else 1)