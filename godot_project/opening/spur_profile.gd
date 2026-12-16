extends RefCounted
# One world-space section for the departure, both physics worlds, and both
# painted sides of the handover. Godot +Y is downhill. The far end is exactly
# Room 0 ground height, down 483 units from the crest of the old stair.
const PROFILE=[
	Vector2(14145,-65),Vector2(14348,-121),Vector2(14470,-155),
	Vector2(14610,-155),Vector2(14730,-145),Vector2(14852,-110),
	Vector2(14990,-59),Vector2(15138,0),Vector2(15306,70),
	Vector2(15459,134),Vector2(15607,198),Vector2(15779,259),
	Vector2(15920,302),Vector2(16085,328),Vector2(16280,328)]
const ORIGIN=Vector2(16280,328)
const JOIN=14348.
const SEAM=14990.
const WOLF_EDGE=15108.
const RETURN=14278.

static func height(x:float)->float:
	for i in range(1,PROFILE.size()):
		var a:Vector2=PROFILE[i-1]
		var b:Vector2=PROFILE[i]
		if x<=b.x:return lerpf(a.y,b.y,clampf((x-a.x)/(b.x-a.x),0.,1.))
	return PROFILE[-1].y

static func local_profile()->PackedVector2Array:
	var out=PackedVector2Array()
	for p in PROFILE:out.append(p-ORIGIN)
	return out
