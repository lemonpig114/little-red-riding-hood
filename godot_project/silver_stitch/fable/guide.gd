extends RefCounted
# All intervals in seconds. Real-time walks and the first attack wait have no deadline.
const WOLF_END := 9.35
const CATCH := 0.0
const RELEASE := 3.65
const SMOOTH := 7.35
const TRACK := 10.48
const MATCH := 13.64
const YARD := 17.55
const PEEK := YARD + 3.2
const UP := PEEK + 3.38
const CALL := UP + 3.66
const EMBRACE := CALL + 3.98
const FOLD := EMBRACE + 3.65
const SEW := FOLD + 7.72
const TOO_SMALL := SEW + 5.6
const TRY := TOO_SMALL + 3.35
const KEEP := TRY + 3.4
const LAST := KEEP + 2.22
const YEARS := LAST + 3.8
const RETURN := YEARS + 3.4
const LIFT := RETURN + 4.18
const SILVER := LIFT + 2.67
const WORD := SILVER + 5.05
const READY := WORD + 2.8
const RELEASE_END := 5.75
const LINES := [
	[TRACK+.11, MATCH-.25, "小红帽", "外婆……"],
	[YARD+.18, PEEK-.1, "小红帽（幼时）", "外婆？"],
	[PEEK+.04, UP-.12, "外婆", "哎呀，外婆叫床单吃掉啦。"],
	[UP+.06, CALL-.74, "小红帽", "我来！"],
	[CALL+1.22, EMBRACE-.09, "外婆", "谢谢你，小骑士。"],
	[EMBRACE+.05, FOLD-.06, "外婆", "小骑士，借我两只手，帮我叠一下。"],
	[FOLD+.06, FOLD+3.61, "小红帽", "那我的剑呢？裙子又没有口袋。"],
	[FOLD+3.79, SEW-.26, "外婆", "那就让床单等一会儿。"],
	[SEW+.46, TOO_SMALL-1., "外婆", "来，伸根手指给我。"],
	[TOO_SMALL+.05, TRY-.08, "小红帽", "这么小，连树枝都放不下。"],
	[TRY+.02, KEEP-.04, "外婆", "那，试试它的影子。"],
	[SILVER+.18, SILVER+2.69, "小红帽", "外婆。"],
	[WORD+.02, READY-.15, "小红帽", "我来。"]
]

const UNIT := .0070125
const ANCHOR := Vector2(1024,1200)
const RASTER := 2.32
const PORT := Vector2i(2048,1664)
const MARK := -1.415
const BASKET := Vector3(-2.49, .221, .15)
const TIP := Vector3(-.62, 1.14, .08)
const CHILD_X := -.86
const CHILD_Y := 0.0
const SIZE := .79
const CHILD := Vector3(CHILD_X,CHILD_Y,0)
# Physics and the visible path are generated from the same knots.
const PROFILE := [Vector2(-9,.43),Vector2(-6.35,.43),Vector2(-5.41,.17),
	Vector2(-4.89,.17),Vector2(-4.22,0),Vector2(2.06,0),Vector2(3.05,.24),
	Vector2(4.28,.24),Vector2(5.17,.48),Vector2(7.9,.48)]

static func ground(x:float)->float:
	for i in range(1,PROFILE.size()):
		var l:Vector2=PROFILE[i-1]
		var r:Vector2=PROFILE[i]
		if x<=r.x:return lerpf(l.y,r.y,clampf(inverse_lerp(l.x,r.x,x),0.,1.))
	return PROFILE[-1].y

static func gate(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))
