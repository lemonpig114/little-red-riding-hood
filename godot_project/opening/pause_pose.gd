extends RefCounted
# A pose-space layer, independent of the story clocks. Never takes over root,
# shadow or sprite sorting. The shape is projected from the skinned V6 rig.
const TRACK=preload("pause_track.gd")
const WAIT=[2.17,5.08,3.46,6.21,4.32,5.73,3.24,6.61,4.58]
const PATCHES={"stride01":Vector2(424,0),"brake01":Vector2(424,1),"stride06":Vector2(174,2),
	"stride13":Vector2(424,3),"stride14":Vector2(424,4),"stride19":Vector2(174,5)}
const CONTACT_ATLAS_PATH="res://opening/art/wolf_contact.png"
var atlas:Texture2D
var patch=Vector2(-1,-1)

var settle=0.
var age=0.
var eyelid=0.
var blink_left=WAIT[0]
var next_blink=0
var idle_time=0.
var swing=0.
var tail_time=0.
var sampled_contact={}
var sampled_tail={}
var last_texture:Texture2D
var landed_plate:Texture2D
var last_moving:Texture2D
var width=0
var points=0

func build(base, first_row):
	# The runtime and the exporter have the same regular mesh. Store just
	# the interior vertex offsets; the four padded edges remain fixed.
	width=TRACK.X.size()+2
	points=base.size()
	for key in TRACK.PLATES:
		var bytes=Marshalls.base64_to_raw(TRACK.PLATES[key]).decompress(TRACK.X.size()*TRACK.Y.size()*4,FileAccess.COMPRESSION_DEFLATE)
		var legs=PackedVector2Array()
		var tail=PackedVector2Array()
		legs.resize(points)
		tail.resize(points)
		var k=0
		for j in TRACK.Y.size():
			for i in TRACK.X.size():
				var n=(j+first_row)*width+i+1
				legs[n]=Vector2(bytes.decode_s8(k),bytes.decode_s8(k+1))*.25
				tail[n]=Vector2(bytes.decode_s8(k+2),bytes.decode_s8(k+3))*.25
				k+=4
		sampled_contact[key]=legs
		sampled_tail[key]=tail

func follow(sprite,choice,dx,dt):
	var still=absf(dx)<.001
	var blocked=choice.begins_with("rest") or choice.begins_with("bound") or (choice.begins_with("wait") and choice!="wait00")
	age=age+dt if still and not blocked else 0.
	var on_foot=not blocked and choice.left(4) in ["stri","brak"]
	# The fork director can request idle as soon as she releases D. Finish
	# planting the actual stride that was visible, not a shuffled stand.
	if not still:
		landed_plate=null
		last_moving=sprite.texture if on_foot else null
	elif not choice.begins_with("idle"):
		landed_plate=null
		if not on_foot:last_moving=null
	elif last_moving:
		landed_plate=last_moving
	var src=sprite.texture if not landed_plate else landed_plate
	var clip=src.resource_path.get_file().get_basename()
	var should_plant=(on_foot or landed_plate!=null) and age>.015
	settle=0. if blocked else move_toward(settle,1. if should_plant else 0.,dt*(3.7 if should_plant else 5.5))
	swing=0. if blocked else move_toward(swing,1. if age>.15 else 0.,2.25*dt)
	tail_time+=dt*(1. if swing>0. else 0.)
	idle_time=age
	var progress=0.
	if age> .75 and not is_authored_blink(clip) and (TRACK.EYES.has(clip) or clip.begins_with("wolfwatch")):
		blink_left-=dt
		if blink_left<0.:
			progress=-blink_left
			if progress>=.19:
				next_blink=(next_blink+1)%WAIT.size()
				blink_left=WAIT[next_blink]
				progress=0.
	elif blink_left<0.:
		blink_left=1.2
	eyelid=smoothstep(0.,.061,progress)*(1.-smoothstep(.087,.185,progress))
	var mat=sprite.material
	mat.set_shader_parameter("idle_blink",eyelid)
	if eyelid>0. and TRACK.EYES.has(clip):
		var e=TRACK.EYES[clip]
		mat.set_shader_parameter("lid_center",Vector2(e[0],e[1]))
		mat.set_shader_parameter("lid_u",Vector2(e[2],e[3]))
		mat.set_shader_parameter("lid_v",Vector2(e[4],e[5]))
	patch=PATCHES.get(clip,Vector2(-1,-1))
	if patch.y>=0. and settle>0.:
		if not atlas and ResourceLoader.exists(CONTACT_ATLAS_PATH):
			atlas=load(CONTACT_ATLAS_PATH)
			mat.set_shader_parameter("contact_atlas",atlas)
		mat.set_shader_parameter("contact_patch",Vector3(patch.x,patch.y,smoothstep(0.,1.,settle)) if atlas else Vector3(0,-1,0))
	else:
		mat.set_shader_parameter("contact_patch",Vector3(0,-1,0))
	last_texture=src
	return clip

func is_authored_blink(clip):
	var n=int(clip.right(2))
	return (clip.begins_with("talk") and n in [14,15,16,53,54]) or (clip.begins_with("listen") and n in [7,8,35])

func offsets(clip,base,out,tail_gain:=1.):
	if clip.begins_with("bound") or clip.begins_with("rest") or (clip.begins_with("wait") and clip!="wait00"):return
	var contact=sampled_contact.get(clip)
	var coords=sampled_tail.get(clip,sampled_tail.get("idle00"))
	var supported=clip.begins_with("stride") or clip.begins_with("brake")
	var sway=tail_time
	var s=smoothstep(0.,1.,settle) if supported else 0.
	if s==0. and swing==0.:return
	for i in out.size():
		var px=base[i]+Vector2(378,247)
		var unpatch=1.
		if atlas and patch.y>=0.:
			var u=px.x-patch.x
			unpatch=1.-smoothstep(0.,24.,px.y-280.)*smoothstep(0.,12.,u)*(1.-smoothstep(226.,238.,u))
		if s>0.:out[i]+=contact[i]*s*unpatch
		if swing==0. or not coords:continue
		if coords[i]==Vector2.ZERO:continue
		var p=base[i]+Vector2(378,247)
		# Vary the pulse and let the tip lag. Different period to breathing.
		var delay=.008*(p.y-190.)
		var w=(.24*sin(sway*1.72-delay)+.13*sin(sway*.77-delay*1.37)+.04*sin(sway*2.52-delay))*swing*tail_gain
		out[i]+=coords[i]*w
