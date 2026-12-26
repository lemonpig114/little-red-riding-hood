extends RefCounted

const COST:=100
const CAPACITY:=2*COST
const COMMIT:=1.20
const DURATION:=1.55
const RELEASE_START:=COMMIT-.16

var charge:=0
var elapsed:=0.
var active:=false
var airborne:=false
var entry_vy:=0.

# The dial and the sky share one travel curve. Until the last few ticks
# it only hints at the new hour. The chime lands exactly at the stop.
static func rewind_fraction(t:float)->float:
	var snap_back:=smoothstep(RELEASE_START,COMMIT,t)
	return .36*smoothstep(0.,COMMIT,t)+.64*snap_back*snap_back

func world_step(dt:float)->float:
	if not active:return dt
	var t=elapsed+.5*dt
	var rate=1.-.24*smoothstep(0.,.30,t)-.22*smoothstep(.65,1.11,t)
	return dt*lerpf(rate,1.,smoothstep(COMMIT-.025,DURATION,t))

func strike(v,heavy:bool,killed:bool):
	var gain:=20 if heavy else 10
	if killed:gain+=50 if v.room in v.A.ELITE else 20
	var before:=charge
	charge=mini(charge+gain,CAPACITY)
	if before<COST and charge>=COST:
		v.say("发条已上紧　·　按 Q 回拨一格生命",2.2)
	elif before<CAPACITY and charge==CAPACITY:
		v.say("发条已满　·　可回拨两次，每次按一下 Q",2.2)

func cancel():
	elapsed=0.
	active=false
	airborne=false

func begin(v):
	var h=v.hero
	if active or v.hp<=0 or v.hp>=v.max_hp() \
			or h._is_attacking or h._is_dashing or h._charge_ready \
			or h._hitstop_timer>0. or h._hit_recoil_timer>0. or v.thorn_stagger>0. \
			or v.ledge.is_active() or v.vine_climb.is_active():return
	if charge<COST:
		v.say("发条尚未上紧　·　命中敌人可以上弦",1.5)
		return
	# The controller also consumes buffered actions during idle frames.
	h._jump_buffer_timer=0.
	h._dash_buffer_timer=0.
	h._attack_buffer_timer=0.
	airborne=not h.is_on_floor()
	entry_vy=clampf(h.velocity.y,-530.,440.)
	h.velocity.x=clampf(h.velocity.x,-160.,160.) if airborne else 0.
	if airborne:h._air_stall_timer=0.
	v.refresh_hold=-1.
	active=true
	elapsed=0.
	v.mend.begin()

func perform(h,dt:float):
	if not airborne:
		h.perform(dt)
		return
	# Preserve take-off momentum. A small dip anticipates the upward pulse.
	# Integrate through move_and_slide so platforms and ceilings still count.
	var t=elapsed+.5*dt
	var carry=entry_vy*pow(1.-smoothstep(0.,.115,t),2.)
	var lift=-23.*sin(PI*clampf((t-.115)/.76,0.,1.))
	var tuck=27.*sin(PI*clampf((t-.875)/.265,0.,1.))
	var pulse=-77.*sin(PI*clampf((t-1.14)/.20,0.,1.))
	h.velocity.y=carry+lift+tuck+pulse+91.*smoothstep(1.34,DURATION,t)
	if h.velocity.y>0. and t<.115 and h.test_move(h.global_transform,Vector2.DOWN*h.velocity.y*dt):
		h.velocity.y=0.
	# Gravity is suppressed for just this move, never across a hit or respawn.
	var gravity=h.gravity_scale
	h.gravity_scale=0.
	h.perform(dt)
	h.gravity_scale=gravity
	if h.is_on_floor():airborne=false
	elif h.is_on_ceiling():entry_vy=0.

func step(v,dt:float):
	var previous:=elapsed
	elapsed=minf(elapsed+dt,DURATION)
	if is_equal_approx(elapsed,COMMIT):elapsed=COMMIT
	if is_equal_approx(elapsed,DURATION):elapsed=DURATION
	# The chime, resource cost and heal share a single frame. Recovery still
	# owns the controls, but a hit after the chime cannot undo the transfer.
	if previous<COMMIT and elapsed>=COMMIT:
		charge-=COST
		v.hp+=1
	v.mend.pose(elapsed)
	if elapsed>=DURATION:cancel()
