extends Node2D
## Yard coordinates in pixels. The loose edge of the heavy sheet lags the
## breeze. The caller supplies the narrative gust, including its release.
const LINE=834.
var cloth=[]
var line=preload("laundry.gd").new()

func height(x:float)->float:
	return -363.+24.*sin(PI*x/LINE)-7.*x/LINE

func post(x:float):
	var tilt=-6. if x<1. else 3.
	var toe=Vector2(x,0)
	var top=Vector2(x+tilt,height(x)-25.)
	for l in [[0.,23.,"482d2b"],[-2.,17.,"81503a"],[-6.,7.,"a96a40"],[-9.,2.,"e2a15d"]]:
		var d=Vector2(l[0],0.)
		line.stroke([toe+d,top+d],l[2],l[1])
	line.stroke([top+Vector2(-9,-6),top+Vector2(6,-8)],"df9756",5.)
	var rng=RandomNumberGenerator.new()
	rng.seed=3128+int(x)
	for i in 32:
		var q=toe.lerp(top,rng.randf_range(.09,.87))+Vector2(rng.randf_range(-8.,6.),0.)
		line.stroke([q,q+Vector2(.6,-rng.randf_range(4.,22.))],["492a255f","fec78b41"][i%2],rng.randf_range(1.,2.6))
	var knot=Vector2(x+tilt,height(x))
	for i in 4:
		var a=knot+Vector2(-12.,-5.+4.*i)
		var b=a+Vector2(24.,(i-2.)*1.6)
		line.stroke([a,b],"38232a",5.)
		line.stroke([a-Vector2.DOWN,b-Vector2.DOWN],"ba8459",2.)
	line.stroke([knot+Vector2(10,4),knot+Vector2(15,18),knot+Vector2(12,32)],"6f422b",3.)

func pin(x:float,angle:float):
	var p=Vector2(x,height(x))
	var down=Vector2.DOWN.rotated(angle)
	var side=down.orthogonal()
	line.stroke([p-down*11.,p+down*11.],"462725",7.)
	line.stroke([p-down*11.-side,p+down*10.-side],"c17841",5.)
	line.stroke([p-down*10.-side*2.,p+down*6.-side*2.],"f7c77c",1.7)
	line.stroke([p-side*3.,p+side*3.],"694134",3.)

func build():
	add_child(line)
	for i in 2:
		var rope=[]
		for j in 101:
			var x=LINE*j*.01
			rope.append(Vector2(x,height(x)-i))
		line.stroke(rope,["432424","daa56e"][i],[4.,1.45][i])
	post(0.)
	post(LINE)
	for spec in [[74.,132.,163.],[254.,165.,113.],[480.,335.,285.]]:
		var size=Vector2(spec[1],spec[2])
		var tex=PlaceholderTexture2D.new()
		tex.size=size
		var panel=preload("wind_grid.gd").new()
		panel.setup(tex,Vector2(0,-360),Rect2(Vector2.ZERO,size),4,preload("granny_linen.gdshader"))
		panel.position.x=spec[0]
		panel.material.set_shader_parameter("span",size)
		panel.material.set_shader_parameter("left",spec[0])
		panel.material.set_shader_parameter("kind",float(cloth.size()))
		panel.material.set_shader_parameter("linen",preload("res://assets/courtyard/linen.png"))
		cloth.append(panel.material)
		line.add_child(panel)
		pin(spec[0]+8.,-.12)
		pin(spec[0]+size.x-8.,.14)
	if not cloth.is_empty():stir(0.,0.)

func stir(seconds:float, gust:float):
	for mat in cloth:
		mat.set_shader_parameter("seconds",seconds)
		mat.set_shader_parameter("gust",clampf(gust,0.,1.))
