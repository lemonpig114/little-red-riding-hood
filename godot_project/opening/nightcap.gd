extends Node3D
# A marionette for the lantern projection. Measurements are in stage pixels;
# the mesh builder flips the drafting Y axis before baking each moving part.
var sleeper=Node3D.new()
var skull=Node3D.new()
var ear=Node3D.new()
var jaw=Node3D.new()
var forelimb=Node3D.new()
var vertices=PackedVector3Array()
var colors=PackedColorArray()
var triangles=PackedInt32Array()
var shade=ShaderMaterial.new()
var random=RandomNumberGenerator.new()

func r(a,b):return random.randf_range(a,b)
func at(x,y,z):return Vector3(x,-y,z)
func ring(start,n):
	for i in n:
		var a=start+i
		var b=start+(i+1)%n
		triangles.append_array(PackedInt32Array([a-n,a,b,a-n,b,b-n]))

# Spine stations (x, y, radius in profile, depth). Noncircular rings
# describe the bridge of the nose, flared lips and narrow wrist.
func loft(path,z,dye,pleats=0.,vertical=false,n=40):
	for j in path.size():
		var p=path[j]
		var base=vertices.size()
		for i in n:
			var a=TAU*i/n
			var ridge=.65*sin(13.*a+j*.28)+.35*sin(21.*a-j*.36)
			var v=cos(a)*(p[2]+pleats*ridge)
			var depth=sin(a)*(p[3]+pleats*ridge)
			vertices.append(at(p[0]+(v if vertical else 0.),p[1]+(0. if vertical else v),z+depth))
			var c=Color(p[4] if p.size()>4 else dye)
			colors.append(c.darkened(clampf(.11+.08*cos(a)+r(-.05,.05)-ridge*pleats*.03,0.,.48)))
		if j>0:ring(base,n)

func oval(x,y,z,rx,ry,rz,dye,n=20):
	var path=[]
	for i in n+1:
		var a=PI*i/n
		path.append([x-rx*cos(a),y,ry*sin(a),rz*sin(a)])
	loft(path,z,dye,0.,false,n)

func surface(parent,label,layer=1):
	var m=MeshInstance3D.new()
	m.name=label
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in vertices.size():
		st.set_color(colors[j])
		st.add_vertex(parent.to_local(vertices[j]))
	for i in triangles:st.add_index(i)
	st.generate_normals()
	m.mesh=st.commit()
	m.material_override=shade
	m.layers=layer
	parent.add_child(m)
	vertices.clear()
	colors.clear()
	triangles.clear()

func build():
	random.seed=92251
	shade.shader=preload("nightcap.gdshader")
	add_child(skull)
	skull.position=at(289,164,0)
	skull.add_child(jaw)
	jaw.global_position=at(220,193,0)
	skull.add_child(ear)
	ear.global_position=at(249,100,33)
	add_child(forelimb)
	forelimb.position=at(245,245,115)
	loft([[73,195,2,2],[83,194,12,15],[108,192,17,24],[142,184,21,28],[172,169,30,36],
		[186,150,44,49],[205,145,59,60],[234,144,72,70],[265,144,75,77],[302,154,67,67],[335,176,38,42],[346,178,1,1]],0,"54444a")
	oval(79,189,0,13,11,18,"170f17")
	for i in 240:
		var x=r(218.,316.)
		var a=r(.1,PI-.1)
		var y=148.+(x-238.)*.25+cos(a)*64.
		var z=sin(a)*64.
		loft([[x,y,4,3],[x+10.,y+4.,5,4],[x+r(17.,35.),y+r(4.,24.),0,0]],z,"655459" if i%3 else "897271",0.,false,5)
	# Dark tilted almond, iris and reflected wick.
	oval(201,141,62,18,10,9,"17101b")
	oval(198,142,71,7,5.8,3,"e98627")
	oval(196,143,75,4.2,5.8,2,"140e18")
	oval(194,140,78,1.65,1.6,1.8,"fffdd2")
	loft([[176,136,0,0],[198,130,6,7],[222,120,4,4],[244,121,0,0]],69,"302327")
	for j in 4:
		loft([[98+j*2,196+j*2,0,0],[142,201+j*3,.6,.6],[195,188+j*5,0,0]],37,"caaa88",0.,false,5)
	loft([[192,108,27,20],[181,70,18,16],[164,30,1,1]],-34,"392632",0.,true)
	loft([[225,97,1,1],[259,98,39,41],[291,105,64,76],[327,110,65,87],[359,128,58,70],[380,143,30,36],[382,145,0,0]],-9,"d5b495",5.,false,104)
	# Ruched border with a double red running stitch and scalloped lace.
	for i in 46:
		var u=i/45.
		var x=205.+139.*u
		var y=92.-17.*sin(PI*u)+51.*u*u+3.*sin(u*36.)
		var z=51.+34.*sin(PI*u)
		oval(x,y,z,7,12+3*sin(u*54.),6,"ebd0aa",10)
		oval(x,y+5,z+6,2.6,1.6,1.3,"993428",8)
		oval(x,y-4,z+6,2.2,1.4,1.3,"993428",8)
	# Two long canines and smaller incisors remain legible in silhouette.
	for j in 6:
		var x=103.+j*14.
		var h=24. if j==1 else (17. if j==4 else 9.)
		loft([[x,199,5,4],[x+1,203,4,3],[x+4,201+h,0,0]],17,"f6d996",0.,true,10)
	surface(skull,"HoodAndMuzzle")
	loft([[245,101,30,23],[246,76,27,19],[249,49,18,14],[255,24,8,6],[260,12,1,1]],39,"49353a",0.,true)
	loft([[248,81,13,4],[249,49,10,5],[258,21,0,0]],54,"98664f",0.,true)
	surface(ear,"ListeningEar")
	loft([[83,209,0,0],[95,212,6,12],[126,211,10,20],[167,205,13,26],[207,196,21,36],[235,193,0,0]],0,"968076")
	for k in 6:
		loft([[101+k*15,206,4,4],[102+k*15,194+(k%3)*2,0,0]],17,"d0ad83",0.,true,9)
	surface(jaw,"Whisper")
	loft([[216,175,1,1],[266,163,40,43],[303,185,66,69],[351,207,79,87],[392,228,84,89],[433,252,58,42],[469,277,0,0]],-21,"55424b",3.)
	loft([[157,307,0,0],[220,284,58,60],[295,253,69,77],[344,235,81,91],[409,226,78,77],[458,256,70,60],[495,268,0,0]],-34,"b09181",6.,false,96)
	surface(self,"Shoulders")
	# A flared cuff and five articulated digits. Leave air between the tips.
	loft([[187,218,20,19],[208,214,23,26],[230,212,34,32],[264,220,41,41],
		[299,239,44,43],[366,268,48,42],[406,289,31,31],[440,315,0,0]],110,"ddbb98",4.,false,88)
	loft([[131,211,0,0],[143,209,25,18],[159,211,29,22],[180,216,21,17],
		[195,217,15,14],[217,217,16,16]],114,"51424a")
	for j in 22:
		var a=TAU*j/22.
		oval(197.,215.+cos(a)*25,110.+sin(a)*25,11,6,6,"edcca6",10)
	surface(forelimb,"CuffAndPalm",2)
	for i in 5:
		var joint=Node3D.new()
		forelimb.add_child(joint)
		var x=[151.,144.,146.,153.,176.][i]
		var y=[192.,204.,218.,230.,225.][i]
		var z=99.+i*10.
		var n=[37.,44.,39.,30.,26.][i]
		joint.global_position=at(x,y,z)
		loft([[x-n-4,y,0,0],[x-n,y,5,5],[x-n+7,y,7,7],[x-4,y,8.,9.],[x+11,y+2.,0,0]],z,"644746",0.,false,13)
		surface(joint,"Knuckle",2)
		var tip=Node3D.new()
		joint.add_child(tip)
		tip.global_position=at(x-n,y,z)
		var left=x-n
		loft([[left-28,y+10,0,0],[left-22,y+4,3,4],[left-15,y+1,5.,5.],[left-9,y,6.,6.],[left,y,6.,6.],[left+5,y,0,0]],z,"463237",0.,false,14)
		surface(tip,"CurvedNail",2)
		fingers.append([joint,tip])

	# Match the old portrait: raised bun, wisps at the brow, low wire spectacles,
	# short chin, ruffled collar and unequal shoulders under the shawl.
	add_child(sleeper)
	sleeper.position=at(289,164,0)
	loft([[280,60,1,1],[273,78,46,46],[270,94,60,51],[268,112,65,55],
		[267,127,64,57],[267,134,60,58],[266,139,57,59],
		[260,150,59,58],[254,159,65,52],[253,163,62,50],[259,166,55,50],
		[257,172,54,48],[257,175,49,47],[255,179,50,47],[257,183,45,43],
		[255,192,42,39],[250,198,31,32],[249,200,18,23],[252,201,0,0]],0,"594754",0.,true)
	oval(292,112,0,79,67,75,"ecd8ad",36)
	oval(352,60,0,39,39,39,"efd1a4",28)
	for j in 12:
		var angle=j*TAU/12.
		oval(352.+29.*cos(angle),60.+29.*sin(angle),0.,12,12,13,"e0b092",12)
	for i in 13:
		var a=3.6+i*.19
		oval(286.+73.*cos(a),114.+58.*sin(a),20.,17.,14.,17.,"d7b09e",14)
	loft([[232,65,2,2],[216,78,10,6],[200,89,7,6],[190,106,5,5],[189,119,2,2],[194,125,0,0]],20,"98705d",0.,true)
	loft([[348,86,8,6],[366,115,9,7],[359,151,11,11],[337,172,6,5],[326,195,0,0]],12,"855b49",0.,true)
	for j in 34:
		var a=TAU*j/34.
		oval(192.+14.*cos(a),143.+14.*sin(a),55.,2.55,2.55,2.55,"c59863",7)
	loft([[188,131,2,2],[209,133,2,2],[262,125,2,2]],54,"b8986a",0.,false,8)
	surface(sleeper,"HairAndSpectacles",4)
	loft([[288,149,22,21],[293,180,33,33],[294,211,30,33],[303,221,50,45],
		[323,233,84,62],[343,249,115,70],[352,282,136,86],[361,368,153,88]],-9,"654334",1.,true,54)
	for j in 12:
		oval(253.+j*8.,222.-j*2.,37.,7.,8.,6.,"e8d3b4",9)
	oval(276,246,42,52,21,16,"e8d3b4")
	surface(self,"LinenShoulders",4)

var fingers=[]

func reach(grip,clench,t):
	forelimb.position=Vector3(407.-180.*grip+12.*clench,-244.+19.*grip-8.*clench,115.)
	forelimb.rotation.z=.18-.02*grip-.21*clench
	for i in fingers.size():
		var flex=smoothstep(.09*i,.65+.08*i,clench)
		var fan=[-.61,-.23,.14,.48,1.14][i]
		fingers[i][0].rotation.z=fan+.06*sin(t*3.+i*.48)+(.57 if i<4 else -.48)*flex
		fingers[i][1].rotation.z=(.12+.93*flex) if i<4 else -.71*flex
