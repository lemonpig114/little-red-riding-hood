extends "res://silver_stitch/fable/walkway.gd"
# Both playable strips share a physical metre scale. The U bend meets the road at 0 and 16.
const R=5.
const ARC=PI*R*.5
const END=24.+2.*ARC+6.
const GATE=9.5
const MAIN=[Vector2(-19,.48),Vector2(-12,.48),Vector2(-8,0),Vector2(4,0),Vector2(7,.54),Vector2(9,.54),Vector2(12,0),Vector2(23,0)]
const WOOD=[Vector2(0,0),Vector2(4,0),Vector2(6,.38),Vector2(11,.38),Vector2(15,1.01),Vector2(18,.32),Vector2(19.85,.32),Vector2(21.15,-.44),Vector2(24.55,-.44),Vector2(25.85,.32),Vector2(30,.32),Vector2(34,.86),Vector2(39,0),Vector2(END,0)]
var trail=false


static func point(t:float,side:bool)->Vector3:
	if not side:
		return Vector3(t,0,1.65*sin(t*.29)*smoothstep(1.,7.,absf(t))*(1.-smoothstep(-9.,-4.,t)+smoothstep(16.,22.,t)))
	if t<12.:return Vector3(0,0,-t)
	if t<12.+ARC:
		var a=(t-12.)/R
		return Vector3(R-R*cos(a),0,-12.-R*sin(a))
	if t<18.+ARC:return Vector3(R+t-12.-ARC,0,-17.)
	if t<18.+2.*ARC:
		var a=(t-18.-ARC)/R
		return Vector3(11.+R*sin(a),0,-12.-R*cos(a))
	return Vector3(16,0,t-END)

static func heading(t:float,side:bool)->float:
	var v=point(t+.05,side)-point(t-.05,side)
	return atan2(-v.z,v.x)

static func height(t,side):
	var row=WOOD if side else MAIN
	for j in range(1,row.size()):
		var l=row[j-1]
		var h=row[j]
		if t<=h.x:return lerpf(l.y,h.y,clampf((t-l.x)/(h.x-l.x),0,1))
	return row[-1].y

static func place(t,side):
	return point(t,side)+Vector3.UP*height(t,side)

func _ready():
	size=Cue.PORT
	world_2d=World2D.new()
	transparent_bg=true
	disable_3d=true
	render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(actors)
	for side in [false,true]:
		var row=WOOD if side else MAIN
		var bit=2 if side else 1
		for j in range(1,row.size()):segment(row[j-1],row[j]).collision_layer=bit
		for x in [row[0].x,row[-1].x]:
			segment(Vector2(x,-2),Vector2(x,7)).collision_layer=bit
	stop_bar=segment(Vector2(GATE-1.13,-1),Vector2(GATE-1.13,6))
	reset()

func reset():
	super()
	stop_bar.collision_layer=2
	switch(false,-15.5)

func switch(side,t):
	trail=side
	girl.collision_mask=2 if side else 1
	girl.position=Vector2(t,-height(t,side))/Cue.UNIT
	girl.velocity=Vector2.ZERO
	track()

func world():
	var p=feet()
	return point(p.x,trail)+Vector3.UP*p.y
