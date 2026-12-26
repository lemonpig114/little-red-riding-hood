extends RefCounted

# Y-up. The camera sees east on the left, as on the first morning road.
# Keep canopy_projection's horizontal and depth slopes equal to -xz/y.
static func angles(loss:float)->Vector3:
	var dawn=Vector3(-54.4,234.1,0.)
	var noon=Vector3(-76.,180.,0.)
	var sunset=Vector3(-16.,123.,0.)
	var moon=Vector3(-55.,221.,0.)
	if loss<=.25:return dawn.lerp(noon,smoothstep(0.,.25,loss))
	if loss<=.50:return noon.lerp(sunset,smoothstep(.25,.50,loss))
	return sunset.lerp(moon,smoothstep(.50,.75,loss))
