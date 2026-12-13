extends "res://silver_stitch/garden.gd"
# Reuse the field study's mesh builder. A projecting gable, sill and gallery
# put the occluding beams at different depths from the plaster and glass.
const INK=Color("392f37")
const BEAM=Color("614e4a")
const LIME=Color("c9b69e")
const SLATE=Color("4a4651")

func _ready()->void:
	# Base builder initialises an unused free-standing prop for the old study.
	butterfly.free()
	rng.seed=4217
	material.shader=preload("res://courtyard/limewash.gdshader")
	box(Vector3(0,-.9,-2.1),6.3,4.22,4.2,LIME)
	for i in 5:
		var start=-3.19
		while start<3.12:
			var w=minf(3.21-start,r(.29,.75))
			box(Vector3(start+w*.5,-.44+i*.189,.05),w-.012,.182,r(.13,.24),Color("736460")*r(.78,1.32))
			start+=w
	for x in [-3.08,-2.53,-.65,1.06,2.99]:
		plank(Vector3(x,-.23,.10),Vector3(x+r(-.08,.08),3.36,.10),.098,BEAM)
	for y in [.49,2.82,3.21]:
		box(Vector3(0,y,.10),6.36,.11,.15,BEAM)
	for i in [-1,1]:
		for j in 7:
			var y=3.26+j*.454
			var width=3.16-j*.433
			quad(Vector3(0,y,0),Vector3(i*width,y,0),Vector3(i*(width-.43),y+.464,0),Vector3(0,y+.464,0),LIME*.94)
		var crest=Vector3(.12,6.58,.44)
		var eave=Vector3(i*3.76,3.04,.44)
		var middle=crest.lerp(eave,.64)-Vector3.UP*.21
		for pair in [[crest,middle],[middle,eave]]:
			var a:Vector3=pair[0]
			var b:Vector3=pair[1]
			var z=Vector3.FORWARD*5.15
			quad(a,b,b+z,a+z,SLATE)
			plank(a,b,.132,INK)
			plank(a+Vector3.BACK*.105,b+Vector3.BACK*.105,.061,BEAM*1.3)
			for j in 10:
				var q=a.lerp(b,j*.1)
				quad(q,q+z,q+z+Vector3.UP*.048,q+Vector3.UP*.048,SLATE*r(.76,1.22))
		for j in 6:
			var base=Vector3(i*(1.14+.31*j),3.22,.05)
			plank(base,base+Vector3.UP*(1.89-.29*j),.054,BEAM)
		plank(Vector3(i*3.05,2.01,.14),Vector3(i*2.45,2.89,.14),.073,BEAM)
		plank(Vector3(i*.67,3.26,.1),Vector3(i*1.82,4.42,.1),.073,BEAM)
		plank(Vector3(i*3.51,3.01,.47),Vector3(i*3.51,2.65,.47),.04,INK)
	box(Vector3(-2.,3.8,-2.6),.57,2.95,.68,Color("77615a"))
	for y in [6.48,6.73]:box(Vector3(-2.,y,-2.6),.72,.11,.88,INK)
	window(Vector3(-1.63,1.04,.19),1.22,1.41)
	window(Vector3(2.04,1.03,.19),1.18,1.38)
	window(Vector3(.06,3.72,.16),1.22,1.43)
	door()
	for z in [-.12,-1.9,-3.65]:
		plank(Vector3(3.16,.04,z),Vector3(3.16,3.2,z),.088,BEAM)
	for k in 3:
		box(Vector3(3.13,.21+k*1.33,-2.),.18,.103,4.,BEAM)
	for k in 12:
		plank(Vector3(3.15,2.71,-.33*k),Vector3(3.74,3.08,-.33*k),.072,BEAM)
	box(Vector3(3.19,1.05,-1.09),.098,1.27,1.23,INK)
	for j in 4:
		box(Vector3(3.25,1.11,-.70-j*.26),.035,1.16,.235,Color("bc896b")*r(.86,1.22))
	box(Vector3(3.28,1.78,-1.09),.039,.054,1.17,INK)
	box(Vector3(3.25,.97,-1.09),.32,.093,1.45,BEAM)
	bake("The house")

func window(p:Vector3,w:float,h:float)->void:
	box(p,w,h,.18,INK)
	box(p+Vector3(0,.068,.12),w-.16,h-.137,.074,Color("dfa773"))
	for i in range(-5,6):
		for f in [-1,1]:
			var x=i*.326
			var lo=maxf(.06,(-w*.46-x)*1.45)
			var hi=minf(h-.06,(w*.46-x)*1.45)
			if hi>lo:
				plank(p+Vector3(f*(lo/1.45+x),lo,.17),p+Vector3(f*(hi/1.45+x),hi,.17),.012,BEAM)
	box(p+Vector3(0,0,.19),.065,h,.07,BEAM)
	box(p+Vector3(0,h*.68,.18),w,.052,.071,BEAM)
	box(p+Vector3(0,-.09,.10),w+.27,.098,.44,BEAM)
	box(p+Vector3(0,h,.08),w+.18,.11,.31,BEAM)
	for i in [-1,1]:
		var a=p+Vector3(i*(w*.5+.19),0,0)
		for j in 3:
			box(a+Vector3(.112*(j-1),0,.04),.104,h,.08,Color("565e5f")*r(.8,1.18))
		for y in [.19,h-.22]:box(a+Vector3(0,y,.11),.38,.067,.05,INK)

func door()->void:
	var center=Vector3(.20,0,.19)
	box(center,1.52,2.37,.2,INK)
	for j in range(-5,6):
		var x=.116*j
		var h=1.82+sqrt(.44-x*x)
		box(center+Vector3(x,-.1,.13),.112,h,.105,Color("485658")*r(.88,1.15))
	for i in 17:
		var a=PI*i/17.
		var b=a+.179
		var start=center+Vector3(0,1.73,.25)
		var u=Vector3(cos(a),sin(a),0)
		var v=Vector3(cos(b),sin(b),0)
		quad(start+u*.642,start+u*.817,start+v*.817,start+v*.642,Color("968071")*r(.82,1.18))
	for i in [-1,1]:
		for j in 8:
			box(center+Vector3(i*.735,j*.216,.19),.18,.207,.135,Color("827062")*r(.8,1.24))
	for y in [.4,1.62]:
		box(center+Vector3(-.39,y,.23),.50,.051,.045,INK)
	rod(center+Vector3(.45,1.,.18),center+Vector3(.45,1.,.32),.055,.074,Color("d59b58"))
	box(center+Vector3(0,-.08,.39),1.83,.12,.6,Color("8b7972"))
