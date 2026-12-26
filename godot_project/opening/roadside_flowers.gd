extends "res://valley/wildflowers.gd"

# The nodding bells must follow the bent stem. Fixed seven-unit spacing
# used to put the lowest blossom below ground on the shortest plants.
func stalk(h,kind):
	if kind!=1:
		super.stalk(h,kind)
		return
	# Keep exactly the same random draws as wildflowers.stalk so all other
	# plants, including the four pickups, retain their authored placement.
	var lean=rng.randf_range(-.44,.44)
	var green=Color("47542e").lerp(Color("99953d"),rng.randf())
	var side=rng.randf_range(-12.,12.)
	var stem=PackedVector2Array([base])
	for i in range(1,7):
		var t=i/6.
		var p=base+Vector2(h*lean*t+side*sin(t*PI),-h*t)
		var prev=stem[i-1]
		var w=Vector2(1.35-.62*t,0.)
		tri(prev-w,prev+w,p+w,green)
		tri(prev-w,p-w,p+w,green)
		if i<=3:blade(p,Vector2((-1 if i%2 else 1)*h*.19,-h*.18),3.6,green)
		stem.append(p)
	var size=clampf(h/46.,.24,1.)
	for i in 4:
		var index=6.-42.*i*size/h
		var j=mini(5,floori(index))
		var p=stem[j].lerp(stem[j+1],index-j)
		var k=1 if i%2 else -1
		var q=p+Vector2(k*(5+i),6)*size
		var ink=Color("7978aa").lerp(Color("c2c0ed"),rng.randf())
		var left=q+Vector2(-5,2)*size
		var right=q+Vector2(5,2)*size
		tri(p,left,right,ink)
		tri(left,q+Vector2(3,-1)*size,q+Vector2(k,5)*size,ink.lightened(.22))
