extends Node2D

# Loose coverts use the bird's baked feather rotation, at a much smaller
# scale than the projectile and with no red wake. A burst belongs to the
# scene, so it can outlive both a hidden bird and a room refresh.
const Shot=preload("crow_shot.gd")
var valley
var born:=0.
var age:=0.
var lifetime:=0.
var vanes:Array[Dictionary]=[]

func release(g,at:Vector2,side:int,angle:float,heavy:bool,fatal:bool,landing:bool):
	valley=g
	born=g.time
	position=at
	z_index=31
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var count=6 if landing else (10 if fatal else (5 if heavy else 3))
	for i in count+(8 if landing else 0):
		var chip=i>=count
		var k=fposmod((i+1)*.618034+absf(at.x)*.013,1.)
		var spin=1. if i%2==0 else -1.
		var delay=.24+.15*k if chip else .014*float(i%4)
		var duration=.38+.19*k if chip else .68+.43*k
		var size=(.28+.21*k) if i%3==0 else (.12+.15*k)
		var offset=Vector2(spin*(6.+k*29.),-13.*k)
		var speed=(470.+360.*k)*(1.28 if heavy else 1.)
		var velocity=Vector2.from_angle(angle*.55-.43+spin*(.27+.92*k))*speed
		velocity.x*=side
		velocity.y-=105.
		if landing:
			offset=Vector2(spin*(9.+k*57.),-12.-k*(56. if chip else 13.))
			velocity=Vector2((110.+355.*k)*spin+side*84.,-195.-159.*k)
			size*=.74
		if chip:
			size=.045+.084*k
			velocity=Vector2(spin*87.+side*74.,-198.-114.*k)
		vanes.append({"offset":offset,"velocity":velocity,"size":size,
			"phase":k*TAU,"spin":spin,"delay":delay,"duration":duration})
		lifetime=maxf(lifetime,delay+duration)
	g.world.add_child(self)

func _process(_dt):
	# The same simulation clock as the bird respects hitstop, maps, Q and
	# the player's rewind. Stop scheduling draws when that clock is frozen.
	var now:float=valley.time-born
	if now==age:return
	age=now
	if age>=lifetime:queue_free()
	else:queue_redraw()

func _draw():
	var tint=Color.WHITE.lerp(Color(.75,.80,.95),smoothstep(.50,.75,valley.daylight_loss))
	for f in vanes:
		var t:float=age-f.delay
		if t<=0. or t>=f.duration:continue
		var phase:float=f.phase
		var drag=1.-exp(-4.2*t)
		var flutter=phase+8.*t
		var p:Vector2=f.offset+f.velocity*(drag/4.2)
		p.y+=285.*(t-drag/4.2)
		p.x+=19.*drag*sin(flutter)
		var y:float=valley.floor_at(position.x+p.x)-position.y-12.*f.size
		var settle=smoothstep(y-28.,y,p.y)
		p.y=minf(p.y,y)
		var roll:float=phase+f.spin*(8.*drag+2.2*t)
		var rot:float=phase+f.spin*drag*3.75+.62*sin(flutter)
		rot=lerp_angle(rot,roundf(rot/PI)*PI,settle)
		var frame=posmod(roundi(roll*Shot.ROLL_FRAMES/TAU),Shot.ROLL_FRAMES)
		var cell=Vector2(frame%Shot.ROLL_COLUMNS,floori(float(frame)/Shot.ROLL_COLUMNS))
		tint.a=smoothstep(0.,.042,t)*(1.-smoothstep(.61,1.,t/f.duration))
		draw_set_transform(p,rot,Vector2.ONE*f.size)
		draw_texture_rect_region(Shot.ROLL,Shot.VANE_RECT,Rect2(cell*Shot.CELL,Shot.CELL),tint)
	draw_set_transform(Vector2.ZERO)
