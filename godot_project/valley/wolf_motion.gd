extends Sprite2D
# One cycle covers 5.1 Blender units, projected onto the horizontal axis.
const UNIT = 756.0 / 19.9 * .99743
var clips := {}

func clip_sources():
	return [["walk",24,"walk"],["settle",12,"settle"],["idle",18,"idle"]]

func _ready():
	material=preload("wolf.tres")
	for entry in clip_sources():
		var frames:Array[Texture2D]=[]
		for i in entry[1]:
			var path="res://valley/wolf/%s%02d.png"%[entry[2],i]
			var tex=load(path) as Texture2D
			assert(tex and tex.get_width()==756,path)
			frames.append(tex)
		clips[entry[0]]=frames
	sample(0,Vector2.ZERO)

# Position from an absolute landing point to avoid accumulating timing drift.
func sample(t:float,landing:Vector2,cycles:int=3):
	var f=maxi(0,floori(t*24.0+.00001))
	var remaining=cycles*24-f
	var distance=0.
	if remaining>0:
		texture=clips.walk[f%24]
		distance=1.05+5.1*remaining/24.
	elif remaining> -12:
		texture=clips.settle[-remaining]
		distance=1.05*pow(1.+remaining/12.,2.45)
	else:
		texture=clips.idle[floori((-remaining-12)/4.)%18]
	position=landing+Vector2(distance*UNIT*scale.x,-190.*scale.y)
