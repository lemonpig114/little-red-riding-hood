extends Node2D
var t:=0.
var day_x:=960.
var camera:Camera3D
var motes:Array[Vector3]=[]
func _ready()->void:
	var rng=RandomNumberGenerator.new()
	rng.seed=1832
	for i in 116:
		motes.append(Vector3(rng.randf_range(-6,6),rng.randf_range(.1,4.6),rng.randf_range(-2,2.7)))

func _draw()->void:
	for i in motes.size():
		var p=motes[i]
		p+=Vector3(.28*sin(i+t*.54),.17*sin(3*i+t),.13*cos(t+i))
		var pt=camera.unproject_position(p)/scale
		var shine=pow(.5+.5*sin(2.8*i+t*1.72),2.)
		var fire=p.x>-.08
		var c=Color('fff0a3') if fire else Color('fff4be')
		var r=(.85+float(i%4)*.36)*(1.+.24*p.z)
		if fire:
			draw_circle(pt,r*6,Color(c,.052*shine),true,-1,true)
			draw_circle(pt,r*2.3,Color(c,.15*shine),true,-1,true)
		draw_circle(pt,r,Color(c,shine*(.95 if fire else .57)),true,-1,true)
