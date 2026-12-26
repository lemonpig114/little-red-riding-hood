extends RefCounted

# A quick pounce flares once. The longer windup takes a breath before the
# final flare. Use simulation time so attack cues freeze during hit stop.
static func rise(t:float,twice:bool)->float:
	var light=smoothstep(.06,.54,t)*(.76+.24*smoothstep(.64,.87,t))
	if twice:
		light+=.32*smoothstep(.12,.32,t)*(1.-smoothstep(.32,.50,t))
		light-=.31*smoothstep(.35,.54,t)*(1.-smoothstep(.54,.76,t))
	return light

static func release(elapsed:float)->float:
	return 1.-smoothstep(0.,.07,elapsed)
