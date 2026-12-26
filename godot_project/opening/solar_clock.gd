extends RefCounted

# Local apparent solar hours, early June. Heading is virtual scenery yaw,
# clockwise from north. The 2D gameplay camera never rolls or turns.
const ROUTE=[
	[0.,7.,164.],[1120.,8.,172.],[4580.,9.5,180.],[7360.,11.,180.],
	[8120.,11.4,180.],[11240.,12.5,180.],[14220.,14.,195.],
	[16985.,16.,230.],[18580.,17.15,256.],[19240.,17.55,274.],
	[20530.,18.23,285.3],[21550.,18.65,289.],[22450.,18.86,289.],[23650.,19.08,289.],[26900.,19.42,289.]]
var hour=7.
var heading=PI
var world_to_sun=Vector3.UP
var view_to_sun=Vector3.UP
var disc=Vector2.ZERO
var cast=Vector2.ZERO
var ray=Vector2.DOWN
var sunlight=1.
var last_x=-INF

func sample(x:float):
	if last_x==x:return
	last_x=x
	for i in range(1,ROUTE.size()):
		var a=ROUTE[i-1]
		var b=ROUTE[i]
		var t=clampf(inverse_lerp(a[0],b[0],x),0.,1.)
		hour=lerpf(a[1],b[1],t)
		heading=deg_to_rad(lerpf(a[2],b[2],t))
		if x<=b[0]:break
	var lat=deg_to_rad(48.)
	var dec=deg_to_rad(22.5)
	var ha=deg_to_rad((hour-12.)*15.)
	var east=-cos(dec)*sin(ha)
	var up=sin(lat)*sin(dec)+cos(lat)*cos(dec)*cos(ha)
	var north=cos(lat)*sin(dec)-sin(lat)*cos(dec)*cos(ha)
	world_to_sun=Vector3(east,up,-north)
	view_to_sun=world_to_sun.rotated(Vector3.UP,heading)
	var forward=-view_to_sun.z
	var right=view_to_sun.x
	# Perspective sky in view heights. A source behind the viewer is offscreen.
	# Horizontal lead puts the optical axis through the walking lane.
	disc=Vector2(-.177,-.154)+Vector2(right,-up)*(1.095/maxf(.001,forward))
	if forward<=0.:disc=Vector2(10.,-10.)
	sunlight=smoothstep(-.004,.085,up)
	ray=Vector2(-right,up).normalized()
	# Compress long shadows uniformly to fit the shallow illustrated stage.
	# Only depth is foreshortened. Keep the original unit vectors for 3D.
	var length_scale=1./sqrt(up*up+.115*(1.-up*up))
	var depth=lerpf(.082,.215,smoothstep(.25,.85,up))
	cast=Vector2(-right,depth*forward)*length_scale
