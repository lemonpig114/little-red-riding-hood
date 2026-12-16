extends RefCounted
# One conversational pace across the forest and beside the wolf. Keep manual
# Shift walking (which already asks for 48%), backing away and short taps.
const TALK=0.60
const IN=8320.
const SETTLED=8760.
const START=.42

static func walking(axis:float,x:float)->float:
	var pace=lerpf(1.,TALK,smoothstep(IN,SETTLED,x))
	return signf(axis)*minf(absf(axis),pace)

static func approach(axis:float,x:float,mark:float,dt:float,speed:float)->float:
	if axis<=0.:return axis
	var remaining=mark-x
	if remaining<=1.:return 0.
	# Brake to a planted stop only at story marks with a landing/gesture.
	# Small terminal trim keeps the actor at the real interaction/camera mark.
	var cap=sqrt(2.*340.*maxf(0.,remaining))/speed
	return minf(axis,minf(cap,remaining/(speed*dt)))

static func set_out(axis:float,t:float)->float:
	return axis*lerpf(.18,1.,smoothstep(0.,START,t))