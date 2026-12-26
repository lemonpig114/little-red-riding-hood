extends Node2D

# Paint the same world-space foot line that the physical route uses. Dawn
# and Room 0 each instance this mesh, with only the parent origin shifted.
# No collision, camera, scene assets or per-physics work live in this node.
const SOIL=preload("spur_soil.gdshader")
const TOP=Color("bd9e6e")
const TOP_LIGHT=Color("d2ba86")
const WORN=Color("ac895e")
const CLAY=Color("78694e")
const HUMUS=Color("686744")
const SHALE=Color("52614d")
const ROOT=Color("5f5240")
const MOSS=Color("75804b")

var ground=PackedVector2Array()
var vertices=PackedVector2Array()
var pigment=PackedColorArray()
var chance=RandomNumberGenerator.new()
var mesh_node:MeshInstance2D
var herbs=preload("spur_herbs.gd").new()
var lo=0.
var hi=1.
var step_until=14610.
var fade_left=74.
var fade_right=0.
var join=0.
var grounded=false

func configure(profile:PackedVector2Array,opts:Dictionary={}):
	assert(profile.size()>=2)
	ground=profile.duplicate()
	lo=ground[0].x
	hi=ground[-1].x
	assert(hi>lo)
	step_until=float(opts.get("step_until",14610.))
	fade_left=float(opts.get("left_fade",74.))
	fade_right=float(opts.get("right_fade",0.))
	grounded=bool(opts.get("grounded",false))
	join=float(opts.get("join_tolerance",166.)) if grounded else 0.
	chance.seed=int(opts.get("seed",2370617))
	vertices.resize(0)
	pigment.resize(0)
	var stamps=subdivide()
	earth(stamps)
	if grounded:
		var stage=chance.state
		seams_in_stone()
		chance.state=stage
	bank_pockets()
	shale()
	worn_steps()
	dust()
	perches()
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_COLOR]=pigment
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if mesh_node==null:
		mesh_node=MeshInstance2D.new()
		mesh_node.name="SpurSoil"
		var material=ShaderMaterial.new()
		material.shader=SOIL
		mesh_node.material=material
		add_child(mesh_node)
	mesh_node.mesh=mesh
	vertices.clear()
	pigment.clear()
	var road=Sprite2D.new()
	road.texture=preload("art/spur_postroad.png")
	road.centered=false
	road.position=Vector2(14144,-420)
	add_child(road)
	herbs.build(self)
	add_child(herbs)

func floor_y(x:float)->float:
	for i in range(1,ground.size()):
		var a=ground[i-1]
		var b=ground[i]
		if x<=b.x:
			return lerpf(a.y,b.y,clampf((x-a.x)/maxf(.001,b.x-a.x),0.,1.))
	return ground[-1].y

func subdivide()->PackedFloat32Array:
	var xs=PackedFloat32Array([lo])
	for i in range(1,ground.size()):
		var a=ground[i-1]
		var b=ground[i]
		var n=maxi(1,ceili((b.x-a.x)/19.))
		for j in range(1,n+1):xs.append(lerpf(a.x,b.x,float(j)/n))
	# Room0 starts at the last y of the physical profile and continues
	# horizontally. Texture alone overlaps that existing collision.
	if join>0.:
		var n=maxi(1,ceili(join/23.))
		for j in range(1,n+1):xs.append(hi+join*float(j)/n)
	return xs

func faded(p:Vector2,ink:Color):
	var a=1.
	if fade_left>0.:
		a*=smoothstep(lo,lo+fade_left,p.x)
	if fade_right>0.:
		a*=1.-smoothstep(hi-fade_right,hi,p.x)
	elif join>0.:
		a*=1.-smoothstep(hi-59.,hi+join,p.x)
	return Color(ink,ink.a*a)

func tri(a:Vector2,b:Vector2,c:Vector2,ca:Color,cb:Color,cc:Color):
	if absf((b-a).cross(c-a))<.025:return
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	pigment.append(faded(a,ca))
	pigment.append(faded(b,cb))
	pigment.append(faded(c,cc))

func quad(a:Vector2,b:Vector2,c:Vector2,d:Vector2,upper:Color,lower:Color):
	tri(a,b,c,upper,upper,lower)
	tri(a,c,d,upper,lower,lower)

func polygon(points:PackedVector2Array,ink:Color):
	var indices=Geometry2D.triangulate_polygon(points)
	for i in range(0,indices.size(),3):
		tri(points[indices[i]],points[indices[i+1]],points[indices[i+2]],ink,ink,ink)

func disk(p:Vector2,w:float,h:float,ink:Color):
	var old=p+Vector2(w,0.)
	for i in range(1,10):
		var q=p+Vector2.from_angle(i*TAU/9.)*Vector2(w,h)
		tri(p,old,q,ink,ink,ink)
		old=q

func shift(x:float)->float:
	return sin(x*.039)*3.7+sin(x*.083)*1.4+cos(x*.017)*5.4

func bank(x:float)->Vector2:
	var u=(x-lo)/(hi-lo)
	return Vector2(-47.-17.*sin(u*PI)+shift(x),30.+shift(x+.3)*1.03)

func earth(xs:PackedFloat32Array):
	for i in range(1,xs.size()):
		var x=xs[i-1]
		var q=xs[i]
		var p=Vector2(x,floor_y(x))
		var r=Vector2(q,floor_y(q))
		var a=bank(x)
		var b=bank(q)
		var valley=smoothstep(0.,.99,(.5*(x+q)-lo)/(hi-lo))
		var meadow=smoothstep(hi-144.,hi+125.,(x+q)*.5) if grounded else 0.
		var tone=sin(x*.0195)*.075+cos(x*.047)*.035
		var skin=TOP.lerp(Color("a79968"),valley*.5).lerp(Color("858456"),meadow*.65).lightened(tone)
		var sun=TOP_LIGHT.lerp(Color("b69f6e"),valley*.54).lerp(Color("a5a467"),meadow*.68).lightened(tone)
		var hill=HUMUS.lerp(Color("859054"),valley*.5).lightened(tone*.6)
		var footing=SHALE.lerp(Color("456044"),valley*.17)
		# A crest, a sun-dusted path precisely at y(), and a weathered cut
		# below it. The dark underside fractures into the land beneath.
		quad(p+Vector2(0,a.x-8.),r+Vector2(0,b.x-8.),r+Vector2(0,-19.),p+Vector2(0,-19.),Color(hill,.14),hill)
		quad(p+Vector2(0,a.x+3.),r+Vector2(0,b.x+3.),r+Vector2(0,-14.),p+Vector2(0,-14.),hill,sun)
		quad(p+Vector2(0,-14.),r+Vector2(0,-14.),r+Vector2(0,14.),p+Vector2(0,14.),sun,skin)
		quad(p+Vector2(0,14.),r+Vector2(0,14.),r+Vector2(0,b.y),p+Vector2(0,a.y),skin,WORN)
		quad(p+Vector2(0,a.y),r+Vector2(0,b.y),r+Vector2(0,b.y+34.),p+Vector2(0,a.y+34.),WORN,CLAY)
		var wa=114.+24.*sin(x*.014)+23.*cos(x*.032)
		var wb=114.+24.*sin(q*.014)+23.*cos(q*.032)
		quad(p+Vector2(0,a.y+34.),r+Vector2(0,b.y+34.),r+Vector2(0,wb),p+Vector2(0,wa),CLAY,footing)
		if not grounded:
			quad(p+Vector2(0,wa),r+Vector2(0,wb),r+Vector2(0,wb+74.),p+Vector2(0,wa+74.),footing,Color(footing.darkened(.38),0.))
			continue
		# Ground does not evaporate below the dark lip: this shared solid
		# section carries down to bedrock in the same world-space slope.
		var dpa=wa+73.+21.*sin(x*.013)+14.*cos(x*.027)
		var dpb=wb+73.+21.*sin(q*.013)+14.*cos(q*.027)
		var dqa=wa+185.+29.*sin(x*.0098)+14.*cos(x*.025)
		var dqb=wb+185.+29.*sin(q*.0098)+14.*cos(q*.025)
		var dra=wa+334.+39.*sin(x*.0089)+24.*cos(x*.015)
		var drb=wb+334.+39.*sin(q*.0089)+24.*cos(q*.015)
		var grey=Color("596353").lightened(tone*.43)
		var blue=Color("3f5050").lerp(Color("46534c"),valley*.38).lightened(tone*.36)
		var root_earth=Color("263638").lightened(tone*.26)
		quad(p+Vector2(0,wa),r+Vector2(0,wb),r+Vector2(0,dpb),p+Vector2(0,dpa),footing,grey)
		quad(p+Vector2(0,dpa),r+Vector2(0,dpb),r+Vector2(0,dqb),p+Vector2(0,dqa),grey,blue)
		quad(p+Vector2(0,dqa),r+Vector2(0,dqb),r+Vector2(0,drb),p+Vector2(0,dra),blue,root_earth)
		quad(p+Vector2(0,dra),r+Vector2(0,drb),r+Vector2(0,drb+280.),p+Vector2(0,dra+280.),root_earth,root_earth.darkened(.32))
		# Beyond the lowest on-camera edge, keep the mountain closed.
		var bedrock=root_earth.darkened(.32)
		quad(p+Vector2(0,dra+280.),r+Vector2(0,drb+280.),r+Vector2(0,drb+540.),p+Vector2(0,dra+540.),bedrock,bedrock)

func seams_in_stone():
	var x=lo+58.
	while x<hi+join-20.:
		var depth=chance.randf_range(116.,240.)
		var p=Vector2(x,floor_y(x)+depth)
		var w=chance.randf_range(59.,131.)
		var h=chance.randf_range(34.,83.)
		var f=chance.randf_range(45.,76.)
		var rock=Color("56605a").lerp(Color("646854"),chance.randf_range(.12,.77))
		var a=p+Vector2(-w*.91,h*.24)
		var b=p+Vector2(-w*.45,-h*.46)
		var c=p+Vector2(w*.36,-h*.61)
		var d=p+Vector2(w*.91,-h*.23)
		var e=p+Vector2(w*.77,h*1.3)
		var z=p+Vector2(-w*.29-f*.12,h*1.43)
		var t=p+Vector2(-w*.50,h*.52)
		var m=p+Vector2(w*.27,h*.12)
		tri(a,b,t,Color(rock.darkened(.15),.12),Color(rock.lightened(.06),.57),Color(rock,.62))
		tri(b,c,m,Color(rock.lightened(.06),.57),Color(rock.lightened(.13),.82),Color(rock,.69))
		tri(c,d,m,Color(rock.lightened(.13),.82),Color(rock.lightened(.04),.57),Color(rock,.69))
		tri(b,m,t,Color(rock.lightened(.06),.57),Color(rock,.69),Color(rock,.62))
		tri(m,d,e,Color(rock,.69),Color(rock.lightened(.04),.57),Color(rock.darkened(.25),.26))
		tri(t,m,z,Color(rock,.62),Color(rock,.69),Color(rock.darkened(.28),.06))
		tri(e,z,m,Color(rock.darkened(.25),.26),Color(rock.darkened(.28),.06),Color(rock,.69))
		var vein=b.lerp(c,.17)
		var tip=b.lerp(c,.69)
		tri(vein,tip,tip+Vector2(3.,2.5),Color(rock.lightened(.27),.31),
			Color(rock.lightened(.24),.40),Color(rock,.10))
		x+=chance.randf_range(58.,143.)

func soft_disk(p:Vector2,w:float,h:float,ink:Color):
	var old=p+Vector2(w,0.)
	for j in range(1,11):
		var q=p+Vector2.from_angle(j*TAU/10.)*Vector2(w,h)
		tri(p,old,q,ink,Color(ink,0.),Color(ink,0.))
		old=q

func bank_pockets():
	# Three low shale shelves and the runouts between them. They touch
	# the cut of the path and sink into the hillside, not into open sky.
	for u in [.15,.30,.45,.62,.73,.87]:
		var center=lerpf(lo,hi,u)
		var broad=64.+21.*cos(u*18.3)
		var tone=Color("536147").lerp(Color("74805a"),u*.5)
		var p=Vector2(center,floor_y(center))
		for j in range(-1,2):
			var x=center+j*broad*.69
			var bank_y=floor_y(x)
			var a=Vector2(x-broad*.85,bank_y+44.+abs(j)*11.)
			var b=Vector2(x+broad*.54,bank_y+40.+abs(j)*8.)
			var c=Vector2(x+broad*.87,bank_y+127.+8.*cos(u*24.))
			var d=Vector2(x-broad*.49,bank_y+142.-abs(j)*10.)
			var mid=Vector2(x+.13*broad,bank_y+81.)
			tri(a,b,mid,Color(tone,.04),Color(tone,.21),Color(tone,.82))
			tri(b,c,mid,Color(tone,.21),Color(tone,.0),Color(tone,.82))
			tri(c,d,mid,Color(tone,.0),Color(tone,.0),Color(tone,.82))
			tri(d,a,mid,Color(tone,.0),Color(tone,.04),Color(tone,.82))
		var y0=p.y+40.+sin(u*11.)*4.
		soft_disk(Vector2(p.x,y0),broad*1.20,23.,Color(MOSS,.57))
		for j in range(5):
			var off=(j-2)*broad*.38+14.*sin(j*.7+u*12.)
			var yy=floor_y(p.x+off)
			soft_disk(Vector2(p.x+off,yy-32.+6.*sin(j)),18.+4.*cos(j+u),5.,Color(MOSS,.45))
func shale():
	# The stones borrow a little warmth from the nearby clay. Staggered
	# fracture faces accompany the slope, without a repeating block wall.
	var x=lo+18.
	while x<hi-11.:
		var grade=(x-lo)/(hi-lo)
		var y=floor_y(x)+chance.randf_range(42.,93.)+shift(x)
		var w=chance.randf_range(27.,74.)
		var h=chance.randf_range(17.,52.)
		var green=chance.randf_range(.08,.66)
		var stone=CLAY.lerp(SHALE,green).lerp(Color("626746"),grade*.3)
		var lean=chance.randf_range(-.18,.24)*h
		var a=Vector2(x-w,y+3.)
		var b=Vector2(x-.65*w,y-h*.35)
		var c=Vector2(x+w*.36,y-h*.52)
		var d=Vector2(x+w,y+h*.06)
		var e=Vector2(x+w*.61+lean,y+h*.72)
		var f=Vector2(x-w*.46+lean,y+h*.61)
		var mid=Vector2(x+w*.28,y+h*.18)
		soft_disk(Vector2(x+2.,y+h*.53),w*1.28,h*.34,Color(stone.darkened(.43),.75))
		polygon(PackedVector2Array([a,b,c,d,e,f]),Color(stone.darkened(.21),.77))
		polygon(PackedVector2Array([a,b,c,d,mid,Vector2(x-w*.29,y+h*.33)]),Color(stone.lightened(chance.randf_range(.02,.16)),.83))
		tri(b,c,mid,Color(stone.lightened(.22),.76),Color(stone.lightened(.19),.76),Color(stone,.84))
		tri(mid,d,e,Color(stone.darkened(.10),.91),Color(stone,.9),Color(stone.darkened(.28),.8))
		if chance.randf()<.71:
			var v0=b.lerp(c,.22)
			var v1=b.lerp(c,.71)
			var ochre=MOSS.lerp(TOP,.16)
			tri(v0+Vector2(0,-2.),v1+Vector2(0,-3.),v1+Vector2(-5.,4.),Color(ochre,.7),Color(ochre,.76),Color(stone,.33))
		for j in range(3):
			var t=chance.randf_range(.18,.64)
			var v0=Vector2(x-w*(.64-.41*t),y+h*(t-.25))
			var v1=v0+Vector2(w*chance.randf_range(.17,.37),-h*chance.randf_range(.03,.17))
			tri(v0,v1,v1+Vector2(-1.6,2.3),Color(stone.lightened(.17),.35),Color(stone.lightened(.27),.45),Color(stone.darkened(.02),.14))
		x+=chance.randf_range(54.,127.)

func worn_steps():
	var x=lo+22.
	while x<minf(hi-20.,step_until):
		var w=chance.randf_range(29.,54.)
		var hx=minf(step_until-1.,x+w)
		var lx=maxf(lo+4.,x-w)
		var h=chance.randf_range(10.,26.)
		if hx-lx<12.:break
		var y1=floor_y(lx)
		var y2=floor_y(hx)
		var stone=Color("ac9d7d").lerp(Color("aa9473"),chance.randf())
		var a=Vector2(lx,y1-2.+chance.randf_range(-2.,2.))
		var b=Vector2(lx+8.,y1-14.)
		var c=Vector2(hx-7.,y2-12.)
		var d=Vector2(hx,y2-1.)
		var e=Vector2(hx-6.,y2+h*.67)
		var f=Vector2(lx+3.,y1+h)
		polygon(PackedVector2Array([a,b,c,d,e,f]),stone.darkened(.34))
		polygon(PackedVector2Array([a,b,c,d,Vector2(hx-17.,y2+4.),Vector2(lx+7.,y1+6.)]),stone)
		tri(b,c,Vector2(.54*lx+.46*hx,lerpf(y1,y2,.46)+4.),stone.lightened(.17),stone.lightened(.12),stone)
		for j in chance.randi_range(4,7):
			var q=chance.randf_range(lx+6.,hx-4.)
			var t=Vector2(q,floor_y(q)+chance.randf_range(-9.,5.))
			disk(t,chance.randf_range(2.5,7.6),chance.randf_range(.7,1.5),stone.lightened(chance.randf_range(-.20,.19)))
		x+=chance.randf_range(64.,112.)

func dust():
	# Thin debris follows depressions in the tread. Most of the path is
	# left open, with the harder chips clustering against the two lips.
	var n=roundi((hi-lo)*.189)
	for i in n:
		var x=chance.randf_range(lo,hi)
		var y=floor_y(x)
		var t=chance.randf()
		var deep=(chance.randf()<.34)
		var shift_y=chance.randf_range(-27.,34.)
		if deep:shift_y=chance.randf_range(50.,125.)
		var p=Vector2(x,y+shift_y)
		var w=chance.randf_range(1.4,7.5)*(1.38 if t>.78 else 1.)
		var h=chance.randf_range(.65,2.65)
		var ink=TOP_LIGHT.lerp(CLAY,t) if not deep else HUMUS.lerp(SHALE,t)
		var dip=(floor_y(x+w)-floor_y(x))
		var aa=Vector2(-w,h)
		var b=Vector2(-.3*w,-h)
		var c=Vector2(.83*w,-h*.73+dip)
		var d=Vector2(w,h*.74+dip)
		quad(p+aa,p+b,p+c,p+d,Color(ink,.49),Color(ink.darkened(.12),.50))

func twig(a:Vector2,b:Vector2,wide:float,ink:Color):
	var normal=(b-a).normalized().orthogonal()
	quad(a-normal*wide,a+normal*wide,b+normal*wide*.23,b-normal*wide*.23,ink,ink.lightened(.13))

func leaf(a:Vector2,v:Vector2,w:float,ink:Color):
	var bias=v.normalized().orthogonal()*w
	var b=a+v*.47
	var c=a+v*.74
	var tip=a+v
	tri(a,b+bias,tip,ink.darkened(.10),ink,ink.lightened(.10))
	tri(a,tip,c-bias*.82,ink.darkened(.20),ink.lightened(.05),ink.darkened(.08))

func perch(p:Vector2,d:float,scale:float,tone:Color):
	# Sedge and bramble leaves, short enough not to obscure the feet.
	for j in chance.randi_range(3,6):
		var u=chance.randf_range(-1.,1.)
		var a=p+Vector2(u*7.,chance.randf_range(-3.,4.))
		var h=chance.randf_range(11.,26.)*scale*(1.-.26*absf(u))
		var fan=Vector2(h*(.45*u+d*.61),-h)
		var b=a+fan*.60
		var c=b+Vector2(fan.x*.63,fan.y*.30)
		var w=chance.randf_range(1.1,2.4)
		var shade=tone.lightened(chance.randf_range(-.19,.20))
		twig(a,b,w*.74,shade)
		leaf(b,c-b,w,shade)
		if j%2==0:
			leaf(a+fan*.34,Vector2(h*-.52*d,-h*.24),w*1.19,shade.darkened(.06))

func perches():
	var x=lo+31.
	while x<hi-21.:
		var far=chance.randf()<.56
		var wobble=shift(x-17.-9.*sin(x*.02))
		var t=floor_y(x)+wobble
		var y=t+chance.randf_range(-53.,-35.) if far else t+chance.randf_range(33.,54.)
		var p=Vector2(x,y)
		var d=chance.randf_range(-.8,.8)
		var green=Color("647749").lerp(Color("9b9d58"),chance.randf_range(.10,.79))
		for j in chance.randi_range(2,4):
			var a=p+Vector2(chance.randf_range(-15.,15.),chance.randf_range(-7.,6.))
			perch(a,d,chance.randf_range(.63,1.23),green)
		if (not far) and chance.randf()<.51:
			var slope=Vector2(chance.randf_range(18.,37.),chance.randf_range(20.,48.))
			var b=p+slope
			var c=b+Vector2(chance.randf_range(18.,31.),chance.randf_range(12.,24.))
			twig(p+Vector2(-14.,-2.),b,chance.randf_range(2.8,5.2),ROOT)
			twig(b,c,2.8,ROOT.darkened(.12))
			twig(b,b+Vector2(10.,22.),1.7,ROOT)
		x+=chance.randf_range(79.,184.)

